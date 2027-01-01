//! Wulfperl owns decode admission and prefetch ordering. One pending viewport
//! replaces the previous one (Rosier viewer::detail_busy / detail_again).
use crate::sorting::PageOrder;
use crate::{FrameSet, ViewState};
use anyhow::{Result, ensure};
use std::sync::{
    Arc, Condvar, LazyLock, Mutex,
    atomic::{AtomicBool, Ordering},
};
use wulfperl::page_load_scheduler::FsPageLoadScheduler;

pub(crate) static LOADS: LazyLock<FsPageLoadScheduler> = LazyLock::new(FsPageLoadScheduler::new);
pub const READ_BUDGET: u64 = 512 << 20;
static BYTES: Mutex<u64> = Mutex::new(0);
static ROOM: Condvar = Condvar::new();

pub(crate) struct ReadGuard(u64);
impl ReadGuard {
    pub fn acquire(size: Option<u64>, stop: &AtomicBool) -> Result<Self> {
        let amount = size.unwrap_or(64 << 20).clamp(1, READ_BUDGET);
        let mut used = BYTES.lock().unwrap();
        while *used + amount > READ_BUDGET {
            ensure!(!stop.load(Ordering::Relaxed), "cancelled");
            used = ROOM
                .wait_timeout(used, std::time::Duration::from_millis(20))
                .unwrap()
                .0;
        }
        ensure!(!stop.load(Ordering::Relaxed), "cancelled");
        *used += amount;
        Ok(Self(amount))
    }
}
impl Drop for ReadGuard {
    fn drop(&mut self) {
        *BYTES.lock().unwrap() -= self.0;
        ROOM.notify_all()
    }
}

#[derive(Clone)]
pub(crate) struct Job {
    pub epoch: u64,
    pub view: ViewState,
    pub stop: Arc<AtomicBool>,
    pub forward: bool,
    pub next: Option<usize>,
}

pub(crate) struct Staged {
    pub page: usize,
    pub bytes: Vec<u8>,
    pub planes: Option<crate::avif::Planes>,
}

#[derive(Default)]
pub(crate) struct Queue {
    pub current: Option<Job>,
    pub pending: Option<Job>,
    pub ready: Option<Result<FrameSet>>,
    pub ahead: Option<Job>,
    pub prefetch_stop: Option<Arc<AtomicBool>>,
    pub epoch: u64,
    pub closed: bool,
    pub encoded: Option<Staged>,
    pub hits: u64,
}
impl Queue {
    pub fn begin(&mut self, view: ViewState, order: Option<&PageOrder>, count: usize) -> Job {
        let position = |page| order.and_then(|o| o.position_of(page)).unwrap_or(page);
        let mut stop = Arc::new(AtomicBool::new(false));
        let mut forward = true;
        let mut previous_target = None;
        if let Some(old) = self.current.take() {
            if old.view.page == view.page {
                stop = old.stop;
                forward = old.forward;
                previous_target = old.next;
            } else {
                old.stop.store(true, Ordering::Release);
                forward = position(old.view.page) < position(view.page);
            }
        }
        let next = prefetch(position(view.page), count, forward, 1, 1)
            .first()
            .copied()
            .map(|i| order.and_then(|o| o.source_index(i)).unwrap_or(i));
        if next.is_some() && next == previous_target && view.zoom <= 1. {
            // A pan supersedes the presentation request, not its I/O.
            self.pending = None;
            self.ready = None;
        } else {
            self.clear();
        }
        if self
            .encoded
            .as_ref()
            .is_some_and(|p| p.page != view.page && Some(p.page) != next)
        {
            self.encoded = None;
        }
        self.epoch += 1;
        let job = Job {
            view,
            epoch: self.epoch,
            stop,
            forward,
            next,
        };
        self.current = Some(job.clone());
        job
    }
    fn clear(&mut self) {
        if let Some(stop) = self.prefetch_stop.take() {
            stop.store(true, Ordering::Release);
        }
        self.ahead = None;
        self.pending = None;
        self.ready = None;
    }
    pub fn cancel(&mut self, epoch: u64) {
        if self.epoch != epoch {
            return;
        }
        if let Some(job) = self.current.take() {
            job.stop.store(true, Ordering::Release)
        }
        self.clear();
        self.encoded = None;
        self.epoch += 1;
    }
    pub fn schedule(&mut self, job: Job) {
        if self.closed
            || job.epoch != self.epoch
            || job.next.is_none()
            || job.view.zoom > 1.
            || self.prefetch_stop.is_some()
        {
            return;
        }
        if self
            .encoded
            .as_ref()
            .is_some_and(|p| Some(p.page) == job.next)
        {
            return;
        }
        let stop = Arc::new(AtomicBool::new(false));
        self.prefetch_stop = Some(stop.clone());
        self.ahead = Some(Job { stop, ..job });
    }
    pub fn take_encoded(&mut self, page: usize) -> Option<Staged> {
        if self.encoded.as_ref()?.page != page {
            return None;
        }
        self.hits += 1;
        self.encoded.take()
    }
    pub fn finish(&mut self, job: Job, frame: Result<FrameSet>) {
        if job.epoch != self.epoch || self.closed {
            return;
        }
        if frame.is_ok() {
            self.schedule(job);
        }
        self.ready = Some(frame);
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn pan_keeps_one_read_but_reversal_cancels_before_dispatch() {
        let mut queue = Queue::default();
        let first = queue.begin(ViewState::new(1, 300, 400), None, 3);
        queue.schedule(first);
        let read = queue.ahead.as_ref().unwrap().clone();
        assert_eq!(read.next, Some(2));
        let pan = queue.begin(ViewState::new(1, 400, 300), None, 3);
        queue.schedule(pan);
        assert!(Arc::ptr_eq(&queue.ahead.as_ref().unwrap().stop, &read.stop));
        let back = queue.begin(ViewState::new(0, 400, 300), None, 3);
        assert!(read.stop.load(Ordering::Acquire));
        assert!(queue.ahead.is_none());
        assert_eq!(back.next, None);
    }
    #[test]
    fn detail_busy_keeps_one_pending_and_discards_stale_completion() {
        let mut queue = Queue::default();
        let old = queue.begin(ViewState::new(0, 400, 700), None, 2);
        for width in [500, 700] {
            let next = queue.begin(ViewState::new(0, width, 400), None, 2);
            queue.pending = Some(next);
        }
        assert!(!old.stop.load(Ordering::Relaxed));
        queue.finish(old.clone(), Err(anyhow::anyhow!("old")));
        assert!(queue.ready.is_none());
        assert_eq!(queue.pending.as_ref().unwrap().view.width, 700);
        let new = queue.begin(ViewState::new(1, 700, 400), None, 2);
        assert!(old.stop.load(Ordering::Relaxed));
        queue.cancel(new.epoch);
        queue.finish(new, Err(anyhow::anyhow!("cancelled")));
        assert!(queue.ready.is_none());
    }
}

/// Directional only, bounded by the estimated cost of a viewport-sized page.
pub fn prefetch(
    page: usize,
    len: usize,
    forward: bool,
    viewport_bytes: usize,
    budget: usize,
) -> Vec<usize> {
    let n = (budget / viewport_bytes.max(1)).min(8);
    if page >= len {
        return vec![];
    }
    let (f, b) = if forward { (n, 0) } else { (0, n) };
    wulfperl::prefetch_policy::interleaved_prefetch_positions(page, len, f, b)
}
