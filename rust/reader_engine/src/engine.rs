use crate::{
    avif,
    raster::{self, ALL, Plan},
    scheduler::{Job, LOADS, Queue, ReadGuard},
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

struct Book {
    id: u64,
    pages: Vec<(Arc<MediaSource>, MediaPage)>,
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
        ensure!(
            (1..=WHOLE_MAX).contains(&budget.whole_max),
            "invalid whole_max"
        );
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
        ensure!(!pages.is_empty(), "no readable images");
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
            prefetched_page: q.encoded.as_ref().map(|p| p.0),
            encoded_bytes: q.encoded.as_ref().map_or(0, |p| p.1.capacity()),
            prefetch_hits: q.hits,
        }
    }
    pub fn page_name(&self, page: usize) -> Option<&str> {
        self.0.pages.get(page).map(|p| p.1.display_name.as_str())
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
    // Warm one encoded page only. Do not launch a second decoder for a
    // 60 MP original or rasterize a PDF on the speculative worker.
    fn read_ahead(&self, job: &Job) -> Result<()> {
        let Some(page) = job.next else { return Ok(()) };
        let (source, entry) = &self.pages[page];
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
            return Ok(());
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
            return Ok(());
        }
        let mut bytes = RosierMediaBackend::new().read_page_bytes(source, entry)?;
        if job.stop.load(Ordering::Acquire) || bytes.len() > max {
            return Ok(());
        }
        if bytes.capacity() > max {
            bytes.shrink_to_fit()
        }
        let mut q = self.queue.lock().unwrap();
        if q.prefetch_stop
            .as_ref()
            .is_some_and(|stop| Arc::ptr_eq(stop, &job.stop))
            && !q.closed
            && !job.stop.load(Ordering::Acquire)
            && bytes.capacity() <= room()
        {
            q.encoded = Some((page, bytes));
        }
        Ok(())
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
                let _ = self.read_ahead(&job);
                let mut q = self.queue.lock().unwrap();
                if q.prefetch_stop
                    .as_ref()
                    .is_some_and(|stop| Arc::ptr_eq(stop, &job.stop))
                {
                    q.prefetch_stop = None;
                }
            } else {
                let result = self.decode(&job);
                self.queue.lock().unwrap().finish(job, result);
                self.changed.notify_all();
            }
        }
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
            let (source, entry) = &self.pages[page];
            ensure!(
                !matches!(
                    entry.decode_route,
                    PageDecodeRoute::ShellOnly | PageDecodeRoute::UnsupportedVideo
                ),
                "unsupported reader format"
            );
            let cached = self.queue.lock().unwrap().take_encoded(page);
            let _guard = ReadGuard::acquire(
                cached.as_ref().map(|b| b.len() as u64).or(entry.size_hint),
                stop,
            )?;
            let bytes = if let Some(data) = cached {
                data
            } else {
                let start = Instant::now();
                let data = RosierMediaBackend::new().read_page_bytes(source, entry)?;
                timings.read_us = start.elapsed().as_micros() as u64;
                data
            };
            check()?;
            let decoded = if let Some(p) = avif::preview(&bytes, *view, limit, stop, &mut timings)?
            {
                p
            } else {
                let start = Instant::now();
                let p = wulfperl::decode_rgba(&bytes)?;
                timings.decode_us = start.elapsed().as_micros() as u64;
                p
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
                if queue.encoded.as_ref().is_some_and(|(_, bytes)| {
                    bytes.capacity() > self.budget.cache_bytes.saturating_sub(cache.used)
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
        let (source, entry) = book.pages.get(page).context("invalid SR page")?;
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
            if let Some((p, bytes)) = &queue.encoded
                && *p == page
            {
                return Ok(Input::Encoded(bytes.clone()));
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
            RosierMediaBackend::new().read_page_bytes(source, entry)?,
        ))
    }
}
