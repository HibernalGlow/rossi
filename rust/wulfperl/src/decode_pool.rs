//! 前台与预取共享一个有上限的池，避免混排时每种格式再占一组核心。
use std::sync::OnceLock;

pub(super) fn pool() -> &'static rayon::ThreadPool {
    static POOL: OnceLock<rayon::ThreadPool> = OnceLock::new();
    POOL.get_or_init(|| {
        // 桌面交互给 UI / 呈现留两个逻辑核心，单次并行最多 8 个工作线程。
        let threads = std::thread::available_parallelism()
            .map(|n| {
                #[cfg(target_os = "macos")]
                {
                    n.get().saturating_sub(2).clamp(1, 8)
                }
                #[cfg(not(target_os = "macos"))]
                {
                    (n.get() / 2).clamp(2, 4)
                }
            })
            .unwrap_or(2);
        rayon::ThreadPoolBuilder::new()
            .num_threads(threads)
            .thread_name(|i| format!("rossi-decode-{i}"))
            .build()
            .expect("build reader decode pool")
    })
}
