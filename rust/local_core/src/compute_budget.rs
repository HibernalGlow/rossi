//! 进程级计算预算协调器（Compute Budget Gate）。
//!
//! 漫画阅读时存在多条并发算力路径：
//! - 交互式翻页解码（`LocalPageLoadPriority::High` / GPU 呈现器前台 `show`）
//! - 后台 ONNX 超分 / 降噪（按 tile 迭代）
//! - 后台 OCR 检测与逐框识别
//!
//! 以前各模块各自使用独立线程池（`rquickjs` 全局池、Tokio 阻塞池、Rayon 全核），
//! 翻页时后台推理会与当前页解码争抢 CPU / ANE / GPU 带宽。
//!
//! 本模块提供极轻量的协作式让步闸门：
//! - 交互式高优解码通过 [`begin_interactive_decode`] 持有 RAII 守卫；
//! - 后台重负载任务在安全的粒度边界（超分 tile 之间、OCR 文本框之间）调用
//!   [`yield_if_interactive_busy`]，若当前有交互式解码在跑则短暂让步，
//!   既不中断推理会话，也不阻塞翻页关键路径。

use std::sync::atomic::{AtomicUsize, Ordering};
use std::sync::{Condvar, Mutex, OnceLock};
use std::time::{Duration, Instant};

struct GateState {
    active_interactive: AtomicUsize,
    mutex: Mutex<()>,
    cv: Condvar,
}

static GATE: OnceLock<GateState> = OnceLock::new();

fn gate() -> &'static GateState {
    GATE.get_or_init(|| GateState {
        active_interactive: AtomicUsize::new(0),
        mutex: Mutex::new(()),
        cv: Condvar::new(),
    })
}

/// 交互式高优解码的 RAII 守卫。Drop 时自动归还计数并唤醒等待中的后台任务。
pub struct InteractiveDecodeGuard {
    _private: (),
}

impl Drop for InteractiveDecodeGuard {
    fn drop(&mut self) {
        let g = gate();
        let prev = g.active_interactive.fetch_sub(1, Ordering::AcqRel);
        if prev == 1 {
            // 仅在最后一个交互式解码退出时唤醒等待者，避免无效惊群。
            let _lock = g.mutex.lock().unwrap_or_else(|e| e.into_inner());
            g.cv.notify_all();
        }
    }
}

/// 标记当前线程进入交互式高优解码阶段。
#[must_use]
pub fn begin_interactive_decode() -> InteractiveDecodeGuard {
    gate().active_interactive.fetch_add(1, Ordering::AcqRel);
    InteractiveDecodeGuard { _private: () }
}

/// 当前是否有交互式高优解码正在运行。
pub fn interactive_decode_active() -> bool {
    gate().active_interactive.load(Ordering::Acquire) > 0
}

/// 后台计算任务（超分 tile / OCR 识别框）在安全边界调用：
/// 若当前存在交互式高优解码，最多等待 `max_wait` 直到交互式解码退出。
///
/// 返回 `true` 表示确实发生了让步等待；无争抢时仅一次原子读（纳秒级，零锁开销）。
pub fn yield_if_interactive_busy(max_wait: Duration) -> bool {
    let g = gate();
    if g.active_interactive.load(Ordering::Acquire) == 0 || max_wait.is_zero() {
        return false;
    }
    let deadline = Instant::now() + max_wait;
    let mut guard = g.mutex.lock().unwrap_or_else(|e| e.into_inner());
    let mut yielded = false;
    while g.active_interactive.load(Ordering::Acquire) > 0 {
        let remaining = deadline.saturating_duration_since(Instant::now());
        if remaining.is_zero() {
            break;
        }
        yielded = true;
        let (next_guard, timeout) = g
            .cv
            .wait_timeout(guard, remaining)
            .unwrap_or_else(|e| e.into_inner());
        guard = next_guard;
        if timeout.timed_out() {
            break;
        }
    }
    yielded
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::thread;

    #[test]
    fn fast_path_does_not_yield_when_idle() {
        assert!(!interactive_decode_active());
        assert!(!yield_if_interactive_busy(Duration::from_millis(20)));
    }

    #[test]
    fn background_yields_until_interactive_guard_drops() {
        let guard = begin_interactive_decode();
        assert!(interactive_decode_active());

        let handle = thread::spawn(|| {
            let start = Instant::now();
            let yielded = yield_if_interactive_busy(Duration::from_millis(500));
            (yielded, start.elapsed())
        });

        thread::sleep(Duration::from_millis(30));
        drop(guard);

        let (yielded, elapsed) = handle.join().unwrap();
        assert!(yielded, "后台任务应当在交互式解码期间发生让步");
        assert!(
            elapsed < Duration::from_millis(400),
            "交互式守卫释放后应当迅速唤醒，实际耗时 {:?}",
            elapsed
        );
    }
}
