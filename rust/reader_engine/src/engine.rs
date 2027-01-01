use crate::{
    avif,
    raster::{self, ALL, Plan},
    scheduler::{Job, LOADS, Queue, ReadGuard, Staged},
    sorting::PageOrder,
    *,
};
use anyhow::{Context, Result, ensure};
use std::{
    collections::VecDeque,
    path::{Path, PathBuf},
    sync::{
        Condvar, Mutex,
        atomic::{AtomicU64, Ordering},
    },
    time::Instant,
};
use wulfperl::{
    page_load_scheduler::{FsPageLoadContract, FsPageLoadPriority},
    reader_source::ReaderSource,
    rosier_adapter::{MediaPage, MediaSource, PageDecodeRoute, RosierMediaBackend},
};

static NEXT: AtomicU64 = AtomicU64::new(1);

#[derive(Clone, Copy, Debug, Default, PartialEq, Eq)]
pub struct CacheStats {
    pub full_page: Option<usize>,
    pub full_bytes: usize,
    pub scaled_bytes: usize,
    pub prefetched_page: Option<usize>,
    pub encoded_bytes: usize,
    pub plane_bytes: usize,
    pub plane_pixels: usize,
    pub prefetch_hits: u64,
}

#[derive(Debug, Clone, Copy)]
pub struct Budget {
    pub cache_bytes: usize,
    pub whole_max: u32,
    pub full_bytes: usize,
}
impl Budget {
    pub fn for_memory(bytes: u64) -> Self {
        if bytes <= 4 << 30 {
            Self {
                cache_bytes: 24 << 20,
                whole_max: 4096,
                full_bytes: 96 << 20,
            }
        } else if bytes <= 8 << 30 {
            Self {
                cache_bytes: 64 << 20,
                whole_max: 6144,
                full_bytes: 256 << 20,
            }
        } else {
            Self {
                cache_bytes: 96 << 20,
                whole_max: WHOLE_MAX,
                full_bytes: 512 << 20,
            }
        }
    }
}
impl Default for Budget {
    fn default() -> Self {
        Self::for_memory(if cfg!(any(target_os = "android", target_os = "ios")) {
            4 << 30
        } else {
            16 << 30
        })
    }
}

#[derive(Default)]
struct Cache {
    full: Option<(usize, Arc<PagePixels>)>,
    // The current 8K layer often exceeds the entire prefetch LRU.
    active: Option<(usize, Arc<PagePixels>)>,
    base: VecDeque<(usize, Arc<PagePixels>)>,
    used: usize,
}
impl Cache {
    fn remove(&mut self, page: usize) {
        if let Some(pos) = self.base.iter().position(|x| x.0 == page) {
            self.used -= self.base.remove(pos).unwrap().1.byte_len();
        }
    }
    fn store(&mut self, page: usize, base: Arc<PagePixels>, max: usize) {
        if base.byte_len() > max {
            return;
        }
        self.remove(page);
        while self.used + base.byte_len() > max {
            let Some((_, old)) = self.base.pop_front() else {
                break;
            };
            self.used -= old.byte_len();
        }
        self.used += base.byte_len();
        self.base.push_back((page, base));
    }
    fn get(&mut self, page: usize) -> Option<Arc<PagePixels>> {
        if let Some((index, pixels)) = &self.active
            && *index == page
        {
            return Some(pixels.clone());
        }
        let pos = self.base.iter().position(|x| x.0 == page)?;
        let hit = self.base.remove(pos)?;
        let pixels = hit.1.clone();
        self.base.push_back(hit);
        Some(pixels)
    }
}

enum Pages {
    Listed(Vec<(Arc<MediaSource>, MediaPage)>),
    Local(Arc<ReaderSource>),
}
struct Entry {
    size_hint: Option<u64>,
    decode_route: PageDecodeRoute,
}
impl Pages {
    fn len(&self) -> usize {
        match self {
            Self::Listed(pages) => pages.len(),
            Self::Local(book) => book.len(),
        }
    }
    fn name(&self, page: usize) -> Option<&str> {
        match self {
            Self::Listed(pages) => Some(&pages.get(page)?.1.display_name),
            Self::Local(book) => book.name(page),
        }
    }
    fn entry(&self, page: usize) -> Result<Entry> {
        match self {
            Self::Listed(pages) => {
                let (_, e) = pages.get(page).context("invalid page")?;
                Ok(Entry {
                    size_hint: e.size_hint,
                    decode_route: e.decode_route,
                })
            }
            Self::Local(book) => {
                let name = book.name(page).context("invalid page")?;
                let decode_route = match wulfperl::decode_support(name) {
                    Some(wulfperl::DecodeSupport::Core) => PageDecodeRoute::Core,
                    _ => PageDecodeRoute::ShellOnly,
                };
                Ok(Entry {
                    size_hint: book.size_hint(page),
                    decode_route,
                })
            }
        }
    }
    fn read(&self, page: usize, limit: Option<usize>) -> Result<Option<Vec<u8>>> {
        match self {
            Self::Listed(pages) => {
                let (source, entry) = pages.get(page).context("invalid page")?;
                Ok(Some(
                    RosierMediaBackend::new().read_page_bytes(source, entry)?,
                ))
            }
            Self::Local(book) => match limit {
                Some(n) => book.read_bounded(page, n as u64),
                None => Ok(Some(book.page_bytes(page)?)),
            },
        }
    }
}

struct Book {
    id: u64,
    pages: Pages,
    budget: Budget,
    queue: Mutex<Queue>,
    changed: Condvar,
    cache: Mutex<Cache>,
    foreground: Mutex<()>,
}

/// Owns page descriptors and two sleeping workers. Drop cancels without
/// joining a running codec on the presentation thread.
pub struct BookHandle(Arc<Book>);
impl BookHandle {
    pub fn open(path: impl AsRef<Path>) -> Result<Self> {
        Self::open_files(vec![path.as_ref().to_owned()])
    }
    pub fn open_files(paths: Vec<PathBuf>) -> Result<Self> {
        Self::with_budget(paths, Budget::default())
    }
    pub fn with_budget(paths: Vec<PathBuf>, budget: Budget) -> Result<Self> {
        let backend = RosierMediaBackend::new();
        let mut pages = vec![];
        for path in paths {
            let source = Arc::new(MediaSource::from_path(path));
            pages.extend(
                backend
                    .list_pages(&source)?
                    .into_iter()
                    .map(|p| (source.clone(), p)),
            );
        }
        Self::start(Pages::Listed(pages), budget)
    }
    /// Share the exact archive member order and existing ZIP directory
    /// with the viewport, thumbnail worker and enhancement input.
    pub fn from_index(source: Arc<ReaderSource>, budget: Budget) -> Result<Self> {
        Self::start(Pages::Local(source), budget)
    }
    fn start(pages: Pages, budget: Budget) -> Result<Self> {
        ensure!(
            (1..=WHOLE_MAX).contains(&budget.whole_max),
            "invalid whole_max"
        );
        ensure!(pages.len() > 0, "no readable images");
        let handle = Self(Arc::new(Book {
            id: NEXT.fetch_add(1, Ordering::Relaxed),
            pages,
            budget,
            queue: Mutex::default(),
            changed: Condvar::new(),
            cache: Mutex::default(),
            foreground: Mutex::default(),
        }));
        for ahead in [false, true] {
            let book = handle.0.clone();
            std::thread::Builder::new()
                .name(
                    if ahead {
                        "reader-prefetch"
                    } else {
                        "reader-view"
                    }
                    .into(),
                )
                .spawn(move || book.worker(ahead))?;
        }
        Ok(handle)
    }
    pub fn page_count(&self) -> usize {
        self.0.pages.len()
    }
    pub fn cache_stats(&self) -> CacheStats {
        let q = self.0.queue.lock().unwrap();
        let cache = self.0.cache.lock().unwrap();
        CacheStats {
            full_page: cache.full.as_ref().map(|p| p.0),
            full_bytes: cache.full.as_ref().map_or(0, |p| p.1.byte_len()),
            scaled_bytes: cache.used + cache.active.as_ref().map_or(0, |p| p.1.byte_len()),
            prefetched_page: q.encoded.as_ref().map(|p| p.page),
            encoded_bytes: q.encoded.as_ref().map_or(0, |p| p.bytes.capacity()),
            plane_bytes: q
                .encoded
                .as_ref()
                .and_then(|p| p.planes.as_ref())
                .map_or(0, avif::Planes::bytes),
            plane_pixels: q
                .encoded
                .as_ref()
                .and_then(|p| p.planes.as_ref())
                .map_or(0, |p| p.0.width() as usize * p.0.height() as usize),
            prefetch_hits: q.hits,
        }
    }
    pub fn page_name(&self, page: usize) -> Option<&str> {
        self.0.pages.name(page)
    }
    fn begin(&self, view: ViewState, enqueue: bool, order: Option<&PageOrder>) -> Result<Job> {
        ensure!(view.page < self.page_count(), "page out of range");
        ensure!(
            view.width > 0
                && view.height > 0
                && view.width as u64 * view.height as u64 <= raster::MOST
                && view.zoom.is_finite()
                && view.zoom > 0.
                && raster::valid(view.visible),
            "invalid view"
        );
        let mut q = self.0.queue.lock().unwrap();
        let job = q.begin(view, order, self.page_count());
        if q.prefetch_stop.is_none() {
            LOADS.supersede_waiting_for_latest_seek(self.0.id);
        }
        let mut cache = self.0.cache.lock().unwrap();
        if cache.full.as_ref().is_some_and(|x| x.0 != view.page) {
            cache.full = None
        }
        if cache.active.as_ref().is_some_and(|x| x.0 != view.page) {
            cache.active = None
        }
        if enqueue {
            q.pending = Some(job.clone());
            self.0.changed.notify_all();
        }
        Ok(job)
    }
    pub fn request(&self, view: ViewState) -> Result<u64> {
        Ok(self.begin(view, true, None)?.epoch)
    }
    pub fn try_recv(&self) -> Option<Result<FrameSet>> {
        self.0.queue.lock().unwrap().ready.take()
    }
    pub fn cancel(&self, epoch: u64) {
        let mut q = self.0.queue.lock().unwrap();
        if q.epoch == epoch {
            q.cancel(epoch);
            LOADS.supersede_waiting_for_latest_seek(self.0.id);
            let mut cache = self.0.cache.lock().unwrap();
            cache.full = None;
            cache.active = None;
        }
    }
    pub fn render(&self, view: ViewState) -> Result<FrameSet> {
        self.render_source(view, None)
    }
    /// A caller that owns both the presentation cache and the reading order
    /// needs no parallel pixel cache, detail crop or implicit next-page read.
    pub fn render_base(&self, view: ViewState, edge: u32) -> Result<(BasePixels, Timings)> {
        ensure!((128..=WHOLE_MAX).contains(&edge), "invalid tile edge");
        let job = self.begin(view, false, None)?;
        let _serial = self.0.foreground.lock().unwrap();
        let ticket = LOADS.request(
            self.0.id,
            view.page,
            FsPageLoadPriority::High,
            FsPageLoadContract::Sequential,
            None,
            job.epoch,
        );
        let _permit = ticket.waiter().acquire_cancellable().context("cancelled")?;
        let mut timings = Timings::default();
        let pixels = self.0.decode_page(&job, Some(edge), &mut timings)?;
        let limit = self.0.budget.whole_max;
        let stop = &job.stop;
        let pixels = match pixels {
            BasePixels::Rgba(mut p) => {
                let start = Instant::now();
                let plan = Plan::new(view, (p.source_width, p.source_height), limit);
                if (p.width, p.height) != plan.base {
                    p = raster::cut_with_stop(&p, ALL, plan.base, false, stop)?;
                }
                if let Some(size) = plan.crisp {
                    p = raster::crisp(&p, size, stop)?;
                }
                timings.resize_us += start.elapsed().as_micros() as u64;
                BasePixels::Rgba(p)
            }
            tiles => tiles,
        };
        ensure!(
            self.0.queue.lock().unwrap().epoch == job.epoch,
            "superseded"
        );
        Ok((pixels, timings))
    }

    /// Stage one source-selected neighbour on the caller's background lane.
    /// Probe the same encoded bytes that a later render will take by ownership.
    /// Return the hint and whether to spend the optional full-image budget
    /// on native AVIF planes. A skipped read does not advance the viewport.
    pub fn preload_encoded<T>(
        &self,
        page: usize,
        inspect: impl FnOnce(&[u8]) -> (T, bool),
    ) -> Result<Option<T>> {
        ensure!(page < self.page_count(), "page out of range");
        let job = {
            let mut q = self.0.queue.lock().unwrap();
            let Some(mut job) = q.current.clone() else {
                return Ok(None);
            };
            if q.closed || q.prefetch_stop.is_some() || job.stop.load(Ordering::Acquire) {
                return Ok(None);
            }
            // Drop the previous prediction before the decoder allocates new planes.
            q.encoded = None;
            job.next = Some(page);
            job.stop = Arc::default();
            q.prefetch_stop = Some(job.stop.clone());
            job
        };
        let result = self.0.read_ahead(&job, inspect);
        self.0.finish_prefetch(&job);
        result
    }

    pub(crate) fn render_source(
        &self,
        view: ViewState,
        order: Option<&PageOrder>,
    ) -> Result<FrameSet> {
        let job = self.begin(view, false, order)?;
        let frame = self.0.decode(&job)?;
        let mut q = self.0.queue.lock().unwrap();
        ensure!(q.epoch == job.epoch, "superseded");
        q.schedule(job);
        self.0.changed.notify_all();
        Ok(frame)
    }
    pub fn trim_memory(&self) {
        let mut q = self.0.queue.lock().unwrap();
        let epoch = q.epoch;
        q.cancel(epoch);
        LOADS.supersede_waiting_for_latest_seek(self.0.id);
        *self.0.cache.lock().unwrap() = Cache::default()
    }
}
impl Drop for BookHandle {
    fn drop(&mut self) {
        let mut q = self.0.queue.lock().unwrap();
        q.closed = true;
        let epoch = q.epoch;
        q.cancel(epoch);
        LOADS.supersede_waiting_for_latest_seek(self.0.id);
        self.0.changed.notify_all();
    }
}
impl Book {
    // The automatic worker stages bytes only. A caller with its own
    // serialized decode lane can opt into one set of native planes.
    fn read_ahead<T>(
        &self,
        job: &Job,
        inspect: impl FnOnce(&[u8]) -> (T, bool),
    ) -> Result<Option<T>> {
        let Some(page) = job.next else {
            return Ok(None);
        };
        let entry = self.pages.entry(page)?;
        let room = || {
            self.budget
                .cache_bytes
                .saturating_sub(self.cache.lock().unwrap().used)
                .min(16 << 20)
        };
        let max = room();
        if max == 0
            || entry.size_hint.is_some_and(|n| n > max as u64)
            || !matches!(
                entry.decode_route,
                PageDecodeRoute::Core
                    | PageDecodeRoute::WulfperlAvif
                    | PageDecodeRoute::WulfperlJxl
            )
            || job.stop.load(Ordering::Acquire)
        {
            return Ok(None);
        }
        let ticket = LOADS.request(
            self.id,
            page,
            FsPageLoadPriority::Normal,
            FsPageLoadContract::Sequential,
            None,
            job.epoch,
        );
        let _permit = ticket.waiter().acquire_cancellable().context("cancelled")?;
        let _guard = ReadGuard::acquire(entry.size_hint, &job.stop)?;
        if job.stop.load(Ordering::Acquire) {
            return Ok(None);
        }
        let Some(mut bytes) = self.pages.read(page, Some(max))? else {
            return Ok(None);
        };
        if job.stop.load(Ordering::Acquire) || bytes.len() > max {
            return Ok(None);
        }
        if bytes.capacity() > max {
            bytes.shrink_to_fit()
        }
        let (hint, prepare) = inspect(&bytes);
        let budget = self.budget.full_bytes;
        // A zero frame-size limit disables the decoder's limit.
        let planes = if prepare && budget >= 3 && !job.stop.load(Ordering::Acquire) {
            let max = (budget / 3).min(64_000_000) as u32;
            avif::decode(&bytes, max, &job.stop)
                .ok()
                .flatten()
                .filter(|p| p.bytes() <= budget)
        } else {
            None
        };
        let mut q = self.queue.lock().unwrap();
        if q.prefetch_stop
            .as_ref()
            .is_some_and(|stop| Arc::ptr_eq(stop, &job.stop))
            && !q.closed
            && !job.stop.load(Ordering::Acquire)
            && bytes.capacity() <= room()
        {
            q.encoded = Some(Staged {
                page,
                bytes,
                planes,
            });
            return Ok(Some(hint));
        }
        Ok(None)
    }
    fn finish_prefetch(&self, job: &Job) {
        let mut q = self.queue.lock().unwrap();
        if q.prefetch_stop
            .as_ref()
            .is_some_and(|stop| Arc::ptr_eq(stop, &job.stop))
        {
            q.prefetch_stop = None;
        }
    }
    fn worker(&self, ahead: bool) {
        loop {
            let job = {
                let mut q = self.queue.lock().unwrap();
                loop {
                    if q.closed {
                        return;
                    }
                    if let Some(job) = if ahead {
                        q.ahead.take()
                    } else {
                        q.pending.take()
                    } {
                        break job;
                    }
                    q = self.changed.wait(q).unwrap();
                }
            };
            if ahead {
                let _ = self.read_ahead(&job, |_| ((), false));
                self.finish_prefetch(&job);
            } else {
                let result = self.decode(&job);
                self.queue.lock().unwrap().finish(job, result);
                self.changed.notify_all();
            }
        }
    }

    fn decode_page(
        &self,
        job: &Job,
        tile_edge: Option<u32>,
        timings: &mut Timings,
    ) -> Result<BasePixels> {
        let view = job.view;
        let page = view.page;
        let stop = &job.stop;
        ensure!(!stop.load(Ordering::Acquire), "cancelled");
        let entry = self.pages.entry(page)?;
        ensure!(
            !matches!(
                entry.decode_route,
                PageDecodeRoute::ShellOnly | PageDecodeRoute::UnsupportedVideo
            ),
            "unsupported reader format"
        );
        let cached = self.queue.lock().unwrap().take_encoded(page);
        let _guard = ReadGuard::acquire(
            cached
                .as_ref()
                .map(|b| b.bytes.len() as u64)
                .or(entry.size_hint),
            stop,
        )?;
        let (bytes, planes) = if let Some(data) = cached {
            (data.bytes, data.planes)
        } else {
            let start = Instant::now();
            let data = self.pages.read(page, None)?.context("missing page")?;
            timings.read_us = start.elapsed().as_micros() as u64;
            (data, None)
        };
        let limit = self.budget.whole_max;
        ensure!(!stop.load(Ordering::Acquire), "cancelled");
        let pixels = match avif::preview(&bytes, view, limit, tile_edge, stop, timings, planes)? {
            Some(pixels) => pixels,
            None => {
                let start = Instant::now();
                let pixels = wulfperl::decode_rgba(&bytes)?;
                timings.decode_us = start.elapsed().as_micros() as u64;
                BasePixels::Rgba(pixels)
            }
        };
        Ok(pixels)
    }

    fn decode(&self, job: &Job) -> Result<FrameSet> {
        let _serial = self.foreground.lock().unwrap();
        let Job {
            view, epoch, stop, ..
        } = job;
        let page = view.page;
        let check = || -> Result<()> {
            ensure!(!stop.load(Ordering::Acquire), "cancelled");
            Ok(())
        };
        check()?;
        let mut timings = Timings::default();
        let limit = self.budget.whole_max;
        let (mut base, mut full) = {
            let mut cache = self.cache.lock().unwrap();
            (
                cache.get(page),
                cache
                    .full
                    .as_ref()
                    .filter(|x| x.0 == page)
                    .map(|x| x.1.clone()),
            )
        };
        let mut plan = base
            .as_ref()
            .or(full.as_ref())
            .map(|p| Plan::new(*view, (p.source_width, p.source_height), limit));
        if let Some(ref p) = plan {
            base = base.filter(|b| (b.width, b.height) == p.base);
        }
        let need_full = plan.as_ref().is_some_and(|p| p.detail.is_some());
        let mut ticket = None;
        let mut permit = None;
        if full.is_none() && (base.is_none() || need_full) {
            ticket = Some(LOADS.request(
                self.id,
                page,
                FsPageLoadPriority::High,
                FsPageLoadContract::Sequential,
                None,
                *epoch,
            ));
            permit = Some(
                ticket
                    .as_ref()
                    .unwrap()
                    .waiter()
                    .acquire_cancellable()
                    .context("cancelled")?,
            );
            check()?;
            let BasePixels::Rgba(decoded) = self.decode_page(job, None, &mut timings)? else {
                unreachable!("tiled output requires a tile edge")
            };
            let size = (decoded.source_width, decoded.source_height);
            plan = Some(Plan::new(*view, size, limit));
            if (decoded.width, decoded.height) == size {
                full = Some(Arc::new(decoded))
            } else {
                base = Some(Arc::new(decoded))
            }
        }
        check()?;
        let start = Instant::now();
        let plan = plan.context("missing dimensions")?;
        let base = match base {
            Some(b) => b,
            None => {
                let src = full.as_ref().context("missing pixels")?;
                if (src.width, src.height) == plan.base {
                    src.clone()
                } else {
                    Arc::new(raster::cut_with_stop(src, ALL, plan.base, false, stop)?)
                }
            }
        };
        let source_size = (base.source_width, base.source_height);
        {
            let mut queue = self.queue.lock().unwrap();
            let mut cache = self.cache.lock().unwrap();
            check()?;
            if view.is_original() {
                // Keep exactly one active-page allocation, even when the
                // original exceeds the optional prefetch/detail budgets.
                cache.base.clear();
                cache.used = 0;
                cache.full = Some((page, base.clone()));
            } else {
                cache.store(page, base.clone(), self.budget.cache_bytes);
                if queue.encoded.as_ref().is_some_and(|p| {
                    p.bytes.capacity() > self.budget.cache_bytes.saturating_sub(cache.used)
                }) {
                    queue.encoded = None;
                }
            }
            cache.active = None;
            if plan.detail.is_some()
                && let Some(src) = &full
                && src.byte_len() <= self.budget.full_bytes
            {
                cache.full = Some((page, src.clone()));
                if base.byte_len() > self.budget.cache_bytes
                    && base.byte_len() <= self.budget.full_bytes - src.byte_len()
                {
                    cache.active = Some((page, base.clone()));
                }
            }
        }
        let detail = if let Some(size) = plan.detail {
            let src = full.as_ref().context("missing full resolution")?;
            Some(Detail {
                rect: view.visible,
                pixels: Arc::new(raster::cut_with_stop(
                    src,
                    view.visible,
                    size,
                    view.nearest,
                    stop,
                )?),
            })
        } else {
            None
        };
        let base = if let Some(size) = plan.crisp {
            Arc::new(raster::crisp(&base, size, stop)?)
        } else {
            base
        };
        check()?;
        if !view.is_original() {
            timings.resize_us += start.elapsed().as_micros() as u64;
        }
        drop(permit);
        drop(ticket);
        Ok(FrameSet {
            epoch: *epoch,
            page,
            base,
            detail,
            source_size,
            timings,
        })
    }
}

#[cfg(feature = "super-resolution")]
impl BookHandle {
    /// A background read must not advance the viewport epoch, evict the active
    /// page, or consume the next turn's encoded prefetch.
    pub fn enhancement_input(
        &self,
        page: usize,
        stop: &std::sync::atomic::AtomicBool,
    ) -> Result<super_resolution::Input> {
        use super_resolution::Input;
        let book = &self.0;
        let entry = book.pages.entry(page)?;
        {
            let cache = book.cache.lock().unwrap();
            for (index, pixels) in cache.active.iter().chain(&cache.full) {
                if *index == page
                    && (pixels.width, pixels.height) == (pixels.source_width, pixels.source_height)
                {
                    return Ok(Input::Pixels(pixels.clone()));
                }
            }
        }
        {
            let queue = book.queue.lock().unwrap();
            if let Some(p) = &queue.encoded
                && p.page == page
            {
                return Ok(Input::Encoded(p.bytes.clone()));
            }
        }
        ensure!(!stop.load(Ordering::Acquire), "superseded");
        ensure!(
            matches!(
                entry.decode_route,
                PageDecodeRoute::Core
                    | PageDecodeRoute::WulfperlAvif
                    | PageDecodeRoute::WulfperlJxl
            ),
            "unsupported SR page"
        );
        let _guard = ReadGuard::acquire(entry.size_hint, stop)?;
        Ok(Input::Encoded(
            book.pages.read(page, None)?.context("missing SR page")?,
        ))
    }
}
