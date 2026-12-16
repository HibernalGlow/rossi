//! 进程级计算与内存预算协调器（Compute & Memory Budget Gate）。
//!
//! 漫画阅读时存在多条并发算力与重内存路径：
//! - 交互式翻页解码（`LocalPageLoadPriority::High` / GPU 呈现器前台 `show`）
//! - 后台 ONNX 超分 / 降噪（按 tile 迭代）
//! - 后台 OCR 检测、逐框识别与 LaMa 擦字
//!
//! 本模块提供三类轻量协作机制：
//! 1. **算力让步闸门**：交互式高优解码持有 [`begin_interactive_decode`] 守卫，
//!    后台重负载任务在 tile / 文本框边界调用 [`yield_if_interactive_busy`] 短暂让步；
//! 2. **macOS 内存水位探测**：通过 Mach `host_statistics64` 零依赖读取本机可用物理内存，
//!    供预超分 / 预翻译决定是否暂停后台预取，防止 16 GB Mac 高负载下触发 Swap 卡死；
//! 3. **重型 AI 会话互斥**：在低内存预算环境下（例如 16 GB Mac），超分与 OCR 会话
//!    通过 [`claim_ai_workload`] 互斥驻留，切换前先回收另一侧会话。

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
        let (next_guard, timeout) =
            g.cv.wait_timeout(guard, remaining)
                .unwrap_or_else(|e| e.into_inner());
        guard = next_guard;
        if timeout.timed_out() {
            break;
        }
    }
    yielded
}

// ---------------------------------------------------------------------------
// 内存水位探测与重型 AI 会话互斥（Mac 16 GB 低内存防卡死）
// ---------------------------------------------------------------------------

const MIB: u64 = 1024 * 1024;
const GIB: u64 = 1024 * MIB;

/// 系统物理内存压力分档。
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum MemoryPressureLevel {
    /// 内存充裕，允许正常缓存与后台预取。
    Normal,
    /// 内存偏紧（如 16 GB Mac 日常占用 >80%），启用单槽/会话互斥与短 TTL。
    Tight,
    /// 临界压力（可用物理内存 < 1.4 GB 或占用 ≥ 90%），应暂停后台预超分与预翻译。
    Critical,
}

/// 本机物理内存快照。
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct MemorySnapshot {
    pub total_bytes: u64,
    pub available_bytes: u64,
    pub used_ratio: f32,
    pub level: MemoryPressureLevel,
}

impl MemorySnapshot {
    fn from_totals(total_bytes: u64, available_bytes: u64) -> Self {
        let avail = available_bytes.min(total_bytes);
        let used_ratio = if total_bytes == 0 {
            0.0
        } else {
            (total_bytes.saturating_sub(avail)) as f32 / total_bytes as f32
        };
        let level = if avail < 1400 * MIB || used_ratio >= 0.90 {
            MemoryPressureLevel::Critical
        } else if avail < 3 * GIB || used_ratio >= 0.80 {
            MemoryPressureLevel::Tight
        } else {
            MemoryPressureLevel::Normal
        };
        Self {
            total_bytes,
            available_bytes: avail,
            used_ratio,
            level,
        }
    }
}

/// 读取当前本机内存压力快照（macOS 走 Mach `host_statistics64`，微秒级无外部依赖）。
pub fn memory_pressure_snapshot() -> Option<MemorySnapshot> {
    #[cfg(target_os = "macos")]
    {
        macos_memory_snapshot()
    }
    #[cfg(not(target_os = "macos"))]
    {
        None
    }
}

/// 当前是否处于低内存预算模式：
/// - macOS 且总内存 ≤ 18 GB（覆盖 8/16 GB Mac）直接视为低内存预算；
/// - 或任意时刻可用物理内存 < 3 GB / 占用率 ≥ 80%。
pub fn is_low_memory_budget() -> bool {
    let Some(snap) = memory_pressure_snapshot() else {
        return false;
    };
    snap.total_bytes <= 18 * GIB || snap.level != MemoryPressureLevel::Normal
}

/// 当前是否应暂停后台预超分 / 预翻译，仅保障当前页交互与显示。
pub fn should_pause_background_prefetch() -> bool {
    memory_pressure_snapshot()
        .map(|s| s.level == MemoryPressureLevel::Critical)
        .unwrap_or(false)
}

/// 进程内共享的重型 AI 会话类别。
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum AiWorkload {
    SuperResolution,
    Ocr,
}

struct EvictionHooks {
    sr: Option<fn()>,
    ocr: Option<fn()>,
}

static EVICTION_HOOKS: OnceLock<Mutex<EvictionHooks>> = OnceLock::new();

fn hooks() -> &'static Mutex<EvictionHooks> {
    EVICTION_HOOKS.get_or_init(|| {
        Mutex::new(EvictionHooks {
            sr: None,
            ocr: None,
        })
    })
}

/// 注册某类重型 AI 会话的回收回调（由 `mimage_onnx` 与 `ocr_sessions` 各自注册）。
pub fn register_eviction_hook(workload: AiWorkload, hook: fn()) {
    let mut guard = hooks().lock().unwrap_or_else(|e| e.into_inner());
    match workload {
        AiWorkload::SuperResolution => guard.sr = Some(hook),
        AiWorkload::Ocr => guard.ocr = Some(hook),
    }
}

/// 声明即将加载/运行某类重型 AI 推理：
/// 在低内存预算环境下，自动先驱逐另一类重型会话，避免超分与 OCR 同时常驻撑爆内存。
pub fn claim_ai_workload(workload: AiWorkload) {
    if !is_low_memory_budget() {
        return;
    }
    claim_ai_workload_force_evict(workload);
}

/// 无条件触发另一类重型会话的回收回调（供低内存分支及单元测试复用）。
pub fn claim_ai_workload_force_evict(workload: AiWorkload) {
    let other_hook = {
        let guard = hooks().lock().unwrap_or_else(|e| e.into_inner());
        match workload {
            AiWorkload::SuperResolution => guard.ocr,
            AiWorkload::Ocr => guard.sr,
        }
    };
    if let Some(evict) = other_hook {
        evict();
    }
}

#[cfg(target_os = "macos")]
fn macos_memory_snapshot() -> Option<MemorySnapshot> {
    use std::ffi::c_void;
    use std::mem::size_of;

    const HOST_VM_INFO64: i32 = 4;
    const KERN_SUCCESS: i32 = 0;

    #[repr(C)]
    #[derive(Default)]
    struct VmStatistics64 {
        free_count: u32,
        active_count: u32,
        inactive_count: u32,
        wire_count: u32,
        zero_fill_count: u64,
        reactivations: u64,
        pageins: u64,
        pageouts: u64,
        faults: u64,
        cow_faults: u64,
        lookups: u64,
        hits: u64,
        purges: u32,
        purgeable_count: u32,
        speculative_count: u32,
        decompressions: u64,
        compressions: u64,
        swapins: u64,
        swapouts: u64,
        compressor_page_count: u32,
        throttled_count: u32,
        external_page_count: u32,
        internal_page_count: u32,
        total_uncompressed_pages_in_compressor: u64,
    }

    unsafe extern "C" {
        fn mach_host_self() -> u32;
        fn host_page_size(host: u32, out_page_size: *mut usize) -> i32;
        fn host_statistics64(
            host_priv: u32,
            flavor: i32,
            host_info_out: *mut i32,
            host_info_out_cnt: *mut u32,
        ) -> i32;
        fn sysctlbyname(
            name: *const std::ffi::c_char,
            oldp: *mut c_void,
            oldlenp: *mut usize,
            newp: *const c_void,
            newlen: usize,
        ) -> i32;
    }

    let mut total_bytes: u64 = 0;
    let mut total_len = size_of::<u64>();
    let name = c"hw.memsize";
    let rc_sys = unsafe {
        sysctlbyname(
            name.as_ptr(),
            (&mut total_bytes as *mut u64).cast::<c_void>(),
            &mut total_len,
            std::ptr::null(),
            0,
        )
    };
    if rc_sys != 0 || total_bytes == 0 {
        return None;
    }

    let host = unsafe { mach_host_self() };
    let mut page_size: usize = 0;
    if unsafe { host_page_size(host, &mut page_size) } != KERN_SUCCESS || page_size == 0 {
        return None;
    }

    let mut vm = VmStatistics64::default();
    let mut count = (size_of::<VmStatistics64>() / size_of::<i32>()) as u32;
    let rc_vm = unsafe {
        host_statistics64(
            host,
            HOST_VM_INFO64,
            (&mut vm as *mut VmStatistics64).cast::<i32>(),
            &mut count,
        )
    };
    if rc_vm != KERN_SUCCESS {
        return None;
    }

    let ps = page_size as u64;
    let non_reclaimable = (vm.wire_count as u64)
        .saturating_add(vm.internal_page_count as u64)
        .saturating_add(vm.compressor_page_count as u64)
        .saturating_mul(ps);
    let reclaimable_sum = (vm.free_count as u64)
        .saturating_add(vm.purgeable_count as u64)
        .saturating_add(vm.inactive_count as u64)
        .saturating_mul(ps);
    let available = total_bytes
        .saturating_sub(non_reclaimable)
        .min(reclaimable_sum);

    Some(MemorySnapshot::from_totals(total_bytes, available))
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::sync::{Mutex, MutexGuard};
    use std::thread;

    /// 「交互式解码进行中」是进程级的全局状态，下面两个用例都会读写它。
    /// 不串行的话，并行跑测试时 `begin_interactive_decode` 会串进另一个用例，
    /// 让 `fast_path_does_not_yield_when_idle` 偶发失败（实测并行必挂、单线程全过）。
    static INTERACTIVE_FLAG_LOCK: Mutex<()> = Mutex::new(());

    fn lock_interactive_flag() -> MutexGuard<'static, ()> {
        INTERACTIVE_FLAG_LOCK
            .lock()
            .unwrap_or_else(|e| e.into_inner())
    }

    #[test]
    fn fast_path_does_not_yield_when_idle() {
        let _serial = lock_interactive_flag();
        assert!(!interactive_decode_active());
        assert!(!yield_if_interactive_busy(Duration::from_millis(20)));
    }

    #[test]
    fn background_yields_until_interactive_guard_drops() {
        let _serial = lock_interactive_flag();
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

    #[test]
    fn memory_pressure_thresholds_classify_16gb_scenarios() {
        let total = 16 * GIB;
        let normal = MemorySnapshot::from_totals(total, 5 * GIB);
        assert_eq!(normal.level, MemoryPressureLevel::Normal);

        let tight = MemorySnapshot::from_totals(total, 2500 * MIB);
        assert_eq!(tight.level, MemoryPressureLevel::Tight);

        let critical = MemorySnapshot::from_totals(total, 1200 * MIB);
        assert_eq!(critical.level, MemoryPressureLevel::Critical);
    }

    #[test]
    fn workload_eviction_hook_evicts_counterpart() {
        static OCR_EVICTED: AtomicUsize = AtomicUsize::new(0);
        static SR_EVICTED: AtomicUsize = AtomicUsize::new(0);
        fn evict_ocr() {
            OCR_EVICTED.fetch_add(1, Ordering::SeqCst);
        }
        fn evict_sr() {
            SR_EVICTED.fetch_add(1, Ordering::SeqCst);
        }
        register_eviction_hook(AiWorkload::Ocr, evict_ocr);
        register_eviction_hook(AiWorkload::SuperResolution, evict_sr);

        let before_ocr = OCR_EVICTED.load(Ordering::SeqCst);
        claim_ai_workload_force_evict(AiWorkload::SuperResolution);
        assert_eq!(OCR_EVICTED.load(Ordering::SeqCst), before_ocr + 1);

        let before_sr = SR_EVICTED.load(Ordering::SeqCst);
        claim_ai_workload_force_evict(AiWorkload::Ocr);
        assert_eq!(SR_EVICTED.load(Ordering::SeqCst), before_sr + 1);
    }

    #[cfg(target_os = "macos")]
    #[test]
    fn macos_memory_snapshot_returns_valid_totals() {
        let snap = memory_pressure_snapshot().expect("macOS 应能读到内存快照");
        assert!(snap.total_bytes >= 4 * GIB);
        assert!(snap.available_bytes <= snap.total_bytes);
        assert!((0.0..=1.0).contains(&snap.used_ratio));
    }
}
