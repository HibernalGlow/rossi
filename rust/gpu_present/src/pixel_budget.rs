//! Task 4.10 · In-flight pixel byte-budget & RAII [`PixelPermit`] limiter.
//!
//! Adapted in spirit from Lumia (`iFence/Lumia@7940a919`, `crates/lumia-core/src/image/large/worker.rs`, MIT)
//! with zero external crate dependencies so it can be dropped directly into
//! `vendor/rossi/rust/wulfperl` or `vendor/rossi/rust/gpu_present` alongside
//! `FsPageLoadScheduler` without creating a second task queue.

use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::{Arc, Condvar, Mutex};

/// Default in-flight pixel byte budget (16 MiB reference baseline; override per device).
pub const DEFAULT_IN_FLIGHT_PIXEL_BUDGET_BYTES: usize = 16 * 1024 * 1024;

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum PixelBudgetError {
    /// A single request exceeds the total budget; caller should tile or fall back to preview.
    ExceedsBudget { requested: usize, limit: usize },
    /// Non-blocking acquire failed because current in-flight bytes would exceed the budget.
    Exhausted {
        in_flight: usize,
        requested: usize,
        limit: usize,
    },
    /// Blocked acquire was cancelled via the shared `FsPageLoadTicket` cancel token.
    Cancelled,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Default)]
pub struct PixelBudgetStats {
    pub limit_bytes: usize,
    pub in_flight_bytes: usize,
    pub peak_in_flight_bytes: usize,
    pub active_permits: usize,
    pub total_acquired: u64,
    pub total_rejected_over_limit: u64,
    pub total_cancelled: u64,
}

struct BudgetState {
    in_flight_bytes: usize,
    peak_in_flight_bytes: usize,
    active_permits: usize,
    total_acquired: u64,
    total_rejected_over_limit: u64,
    total_cancelled: u64,
}

struct BudgetInner {
    limit_bytes: usize,
    state: Mutex<BudgetState>,
    cvar: Condvar,
}

/// Thread-safe in-flight pixel byte budget.
#[derive(Clone)]
pub struct PixelBudget {
    inner: Arc<BudgetInner>,
}

/// RAII byte permit; automatically returns reserved bytes on drop (including panics/errors).
#[derive(Debug)]
pub struct PixelPermit {
    inner: Arc<BudgetInner>,
    bytes: usize,
}

impl std::fmt::Debug for BudgetInner {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        f.debug_struct("BudgetInner")
            .field("limit_bytes", &self.limit_bytes)
            .finish()
    }
}

/// Computes exact aligned pixel buffer bytes using actual row stride and pixel format.
///
/// `row_align` should be `1` for tightly packed CPU RGBA8/Luma8 buffers or `256`
/// for `wgpu` staging/readback buffers (`COPY_BYTES_PER_ROW_ALIGNMENT`).
pub fn calculate_buffer_bytes(
    width: u32,
    height: u32,
    bytes_per_pixel: u32,
    row_align: u32,
) -> Option<usize> {
    if width == 0 || height == 0 || bytes_per_pixel == 0 {
        return Some(0);
    }
    let align = row_align.max(1) as usize;
    let raw_row = (width as usize).checked_mul(bytes_per_pixel as usize)?;
    let aligned_row = raw_row.div_ceil(align).checked_mul(align)?;
    aligned_row.checked_mul(height as usize)
}

impl PixelBudget {
    pub fn new(limit_bytes: usize) -> Self {
        Self {
            inner: Arc::new(BudgetInner {
                limit_bytes,
                state: Mutex::new(BudgetState {
                    in_flight_bytes: 0,
                    peak_in_flight_bytes: 0,
                    active_permits: 0,
                    total_acquired: 0,
                    total_rejected_over_limit: 0,
                    total_cancelled: 0,
                }),
                cvar: Condvar::new(),
            }),
        }
    }

    pub fn limit_bytes(&self) -> usize {
        self.inner.limit_bytes
    }

    pub fn stats(&self) -> PixelBudgetStats {
        let guard = self.inner.state.lock().unwrap_or_else(|e| e.into_inner());
        PixelBudgetStats {
            limit_bytes: self.inner.limit_bytes,
            in_flight_bytes: guard.in_flight_bytes,
            peak_in_flight_bytes: guard.peak_in_flight_bytes,
            active_permits: guard.active_permits,
            total_acquired: guard.total_acquired,
            total_rejected_over_limit: guard.total_rejected_over_limit,
            total_cancelled: guard.total_cancelled,
        }
    }

    /// Wakes all waiters blocked in [`Self::acquire_cancellable`] after a cancel token flips.
    pub fn notify_cancelled(&self) {
        let _guard = self.inner.state.lock().unwrap_or_else(|e| e.into_inner());
        self.inner.cvar.notify_all();
    }

    /// Attempts to reserve `bytes` immediately without blocking.
    pub fn try_acquire(&self, bytes: usize) -> Result<PixelPermit, PixelBudgetError> {
        let mut guard = self.inner.state.lock().unwrap_or_else(|e| e.into_inner());
        if bytes > self.inner.limit_bytes {
            guard.total_rejected_over_limit += 1;
            return Err(PixelBudgetError::ExceedsBudget {
                requested: bytes,
                limit: self.inner.limit_bytes,
            });
        }
        if guard.in_flight_bytes.saturating_add(bytes) > self.inner.limit_bytes {
            return Err(PixelBudgetError::Exhausted {
                in_flight: guard.in_flight_bytes,
                requested: bytes,
                limit: self.inner.limit_bytes,
            });
        }
        Self::commit_locked(&mut guard, bytes);
        Ok(PixelPermit {
            inner: Arc::clone(&self.inner),
            bytes,
        })
    }

    /// Blocks until `bytes` fit within the in-flight budget or `cancel` becomes `true`.
    pub fn acquire_cancellable(
        &self,
        bytes: usize,
        cancel: &AtomicBool,
    ) -> Result<PixelPermit, PixelBudgetError> {
        let mut guard = self.inner.state.lock().unwrap_or_else(|e| e.into_inner());
        if bytes > self.inner.limit_bytes {
            guard.total_rejected_over_limit += 1;
            return Err(PixelBudgetError::ExceedsBudget {
                requested: bytes,
                limit: self.inner.limit_bytes,
            });
        }
        loop {
            if cancel.load(Ordering::Acquire) {
                guard.total_cancelled += 1;
                return Err(PixelBudgetError::Cancelled);
            }
            if guard.in_flight_bytes.saturating_add(bytes) <= self.inner.limit_bytes {
                Self::commit_locked(&mut guard, bytes);
                return Ok(PixelPermit {
                    inner: Arc::clone(&self.inner),
                    bytes,
                });
            }
            guard = self
                .inner
                .cvar
                .wait(guard)
                .unwrap_or_else(|e| e.into_inner());
        }
    }

    fn commit_locked(state: &mut BudgetState, bytes: usize) {
        state.in_flight_bytes = state.in_flight_bytes.saturating_add(bytes);
        state.peak_in_flight_bytes = state.peak_in_flight_bytes.max(state.in_flight_bytes);
        state.active_permits += 1;
        state.total_acquired += 1;
    }
}

impl PixelPermit {
    pub fn bytes(&self) -> usize {
        self.bytes
    }

    /// Releases excess reserved bytes early if actual decoded output is smaller than estimated.
    pub fn shrink(&mut self, new_bytes: usize) {
        if new_bytes >= self.bytes {
            return;
        }
        let delta = self.bytes - new_bytes;
        self.bytes = new_bytes;
        let mut guard = self.inner.state.lock().unwrap_or_else(|e| e.into_inner());
        guard.in_flight_bytes = guard.in_flight_bytes.saturating_sub(delta);
        self.inner.cvar.notify_all();
    }
}

impl Drop for PixelPermit {
    fn drop(&mut self) {
        let mut guard = self.inner.state.lock().unwrap_or_else(|e| e.into_inner());
        guard.in_flight_bytes = guard.in_flight_bytes.saturating_sub(self.bytes);
        guard.active_permits = guard.active_permits.saturating_sub(1);
        self.inner.cvar.notify_all();
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::thread;
    use std::time::Duration;

    #[test]
    fn stride_calculation_handles_odd_1025x769_rgba_and_luma8() {
        // Tightly packed RGBA8: 1025 * 4 * 769 = 3,152,900
        assert_eq!(calculate_buffer_bytes(1025, 769, 4, 1), Some(3_152_900));
        // Tightly packed Luma8: 1025 * 1 * 769 = 788,225
        assert_eq!(calculate_buffer_bytes(1025, 769, 1, 1), Some(788_225));
        // wgpu 256-byte row alignment: ceil(4100 / 256) * 256 = 4352; 4352 * 769 = 3,346,688
        assert_eq!(calculate_buffer_bytes(1025, 769, 4, 256), Some(3_346_688));
    }

    #[test]
    fn over_budget_request_rejects_without_deadlock_or_leak() {
        let budget = PixelBudget::new(1024);
        assert_eq!(
            budget.try_acquire(2048).unwrap_err(),
            PixelBudgetError::ExceedsBudget {
                requested: 2048,
                limit: 1024
            }
        );
        let cancel = AtomicBool::new(false);
        assert_eq!(
            budget.acquire_cancellable(2048, &cancel).unwrap_err(),
            PixelBudgetError::ExceedsBudget {
                requested: 2048,
                limit: 1024
            }
        );
        let st = budget.stats();
        assert_eq!(st.in_flight_bytes, 0);
        assert_eq!(st.active_permits, 0);
        assert_eq!(st.total_rejected_over_limit, 2);
    }

    #[test]
    fn permit_releases_on_drop_and_unwind_panic() {
        let budget = PixelBudget::new(4096);
        let result = std::panic::catch_unwind(std::panic::AssertUnwindSafe(|| {
            let _p = budget.try_acquire(3000).unwrap();
            assert_eq!(budget.stats().in_flight_bytes, 3000);
            panic!("simulated decode failure");
        }));
        assert!(result.is_err());
        let st = budget.stats();
        assert_eq!(st.in_flight_bytes, 0);
        assert_eq!(st.active_permits, 0);
        assert_eq!(st.peak_in_flight_bytes, 3000);
    }

    #[test]
    fn shrink_and_drop_wake_blocked_waiter() {
        let budget = PixelBudget::new(1000);
        let mut p1 = budget.try_acquire(900).unwrap();
        let b2 = budget.clone();
        let handle = thread::spawn(move || {
            let cancel = AtomicBool::new(false);
            let p2 = b2.acquire_cancellable(500, &cancel).unwrap();
            assert_eq!(p2.bytes(), 500);
        });
        thread::sleep(Duration::from_millis(20));
        // Shrinking p1 from 900 -> 400 frees 500 bytes, waking p2 immediately.
        p1.shrink(400);
        handle.join().unwrap();
        drop(p1);
        assert_eq!(budget.stats().in_flight_bytes, 0);
        assert_eq!(budget.stats().active_permits, 0);
    }

    #[test]
    fn cancel_wakes_blocked_waiter_without_leaking_bytes() {
        let budget = PixelBudget::new(1000);
        let _hold = budget.try_acquire(1000).unwrap();
        let cancel = Arc::new(AtomicBool::new(false));
        let b2 = budget.clone();
        let c2 = Arc::clone(&cancel);
        let handle = thread::spawn(move || b2.acquire_cancellable(256, &c2));
        thread::sleep(Duration::from_millis(20));
        cancel.store(true, Ordering::Release);
        budget.notify_cancelled();
        assert_eq!(
            handle.join().unwrap().unwrap_err(),
            PixelBudgetError::Cancelled
        );
        drop(_hold);
        let st = budget.stats();
        assert_eq!(st.in_flight_bytes, 0);
        assert_eq!(st.active_permits, 0);
        assert_eq!(st.total_cancelled, 1);
    }
}
