import Foundation

/// 保持原生调用串行；翻页可越过未开始的邻页准备，但不能越过换书或缓存注入。
/// 已开始的任务会执行完毕，避免并发调用 FFI 或销毁仍在使用的 presenter。
///
/// 优化点：
/// 1. 同一 `(index, width, height)` 的 `.prepare` 自动去重，避免布局重算反复入队；
/// 2. 新 `.display`（翻页）到来时，自动裁剪同一边界前积压的过期 `.prepare`（保留最新 2 个），
///    防止快速连翻时旧邻页预取挤占后台算力与队列延迟。
final class GpuPresentWorkScheduler {
    enum Kind {
        case display
        case prepare
        case ordered
    }

    private struct Job {
        let kind: Kind
        let dedupKey: String?
        let enqueuedAt: UInt64
        let execute: (Double) -> Void
        let onDropped: (() -> Void)?
    }

    private static let maxPendingPrepares = 2

    private let worker = DispatchQueue(label: "rossi.gpu_present.mac.worker", qos: .userInitiated)
    private let lock = NSLock()
    private var pending: [Job] = []
    private var running = false

    /// waitMs 只计算 Swift 队列等待，不包括 Rust 渲染、引擎取帧或屏幕刷新。
    func async(
        kind: Kind = .ordered,
        dedupKey: String? = nil,
        onDropped: (() -> Void)? = nil,
        execute: @escaping (Double) -> Void
    ) {
        var droppedCallbacks: [() -> Void] = []

        lock.lock()
        if kind == .prepare, let key = dedupKey {
            // 同一目标已在队列中等待时直接合并，避免重复解码。
            if pending.contains(where: { $0.kind == .prepare && $0.dedupKey == key }) {
                lock.unlock()
                onDropped?()
                return
            }
        }

        pending.append(
            Job(
                kind: kind,
                dedupKey: dedupKey,
                enqueuedAt: DispatchTime.now().uptimeNanoseconds,
                execute: execute,
                onDropped: onDropped
            )
        )

        if kind == .display || kind == .prepare {
            // 裁剪边界前的过期 prepare 任务，避免快速翻页时积压。
            let boundary = pending.firstIndex { $0.kind == .ordered } ?? pending.endIndex
            var prepareIndices: [Int] = []
            for i in 0..<boundary where pending[i].kind == .prepare {
                prepareIndices.append(i)
            }
            let keepLimit = kind == .display ? 1 : Self.maxPendingPrepares
            if prepareIndices.count > keepLimit {
                let dropCount = prepareIndices.count - keepLimit
                for idx in prepareIndices.prefix(dropCount).reversed() {
                    let removed = pending.remove(at: idx)
                    if let cb = removed.onDropped {
                        droppedCallbacks.append(cb)
                    }
                }
            }
        }

        let needsDrain = !running
        running = true
        lock.unlock()

        for cb in droppedCallbacks {
            cb()
        }
        if needsDrain {
            worker.async { self.drain() }
        }
    }

    private func drain() {
        while true {
            lock.lock()
            guard !pending.isEmpty else {
                running = false
                lock.unlock()
                return
            }
            // ordered 是顺序边界：其前后的 show、open、注入不能互相穿越。
            let boundary = pending.firstIndex { $0.kind == .ordered } ?? pending.endIndex
            let index = pending[..<boundary].firstIndex { $0.kind == .display } ?? 0
            let job = pending.remove(at: index)
            lock.unlock()
            let waitMs = Double(DispatchTime.now().uptimeNanoseconds - job.enqueuedAt) / 1_000_000
            job.execute(waitMs)
        }
    }
}
