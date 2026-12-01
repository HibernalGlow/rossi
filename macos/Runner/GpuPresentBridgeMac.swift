import Cocoa
import FlutterMacOS
import CoreVideo

/// Rossi macOS GPU 上屏桥（wgpu 回读到 IOSurface 支撑的外部纹理）。
///
/// 实现了 `FlutterTexture` 协议，并对外承接 `rossi/gpu_present` MethodChannel，
/// 与 Windows 端 C++ 实现完全对齐：
/// 1. tryInit(width, height) -> state, textureId
/// 2. open(path) -> pageCount
/// 3. show(index) -> bool
/// 4. setPrefetch(enabled) -> bool
/// 5. stats() -> map
class GpuPresentBridgeMac: NSObject, FlutterTexture {
    private weak var textureRegistry: FlutterTextureRegistry?
    private var textureId: Int64 = -1
    private var presenter: UnsafeMutableRawPointer?

    private var targetWidth: Int = 100
    private var targetHeight: Int = 100
    private var bufferPool: CVPixelBufferPool?
    private var currentPixelBuffer: CVPixelBuffer?
    private let bufferLock = NSLock()

    private let workerQueue = GpuPresentWorkScheduler()
    private var lastShowQueueWaitMs: Double = 0
    private var lastShowBridgeMs: Double = 0
    private var isDisposed = false

    // FFI 函数指针
    private typealias FnCreate = @convention(c) (UInt32, UInt32, UnsafeMutablePointer<UInt8>?, Int) -> UnsafeMutableRawPointer?
    private typealias FnStatus = @convention(c) (UnsafeMutableRawPointer?, UnsafeMutablePointer<UInt8>?, Int) -> Int32
    private typealias FnOpen = @convention(c) (UnsafeMutableRawPointer?, UnsafePointer<UInt8>?, Int, UnsafeMutablePointer<UInt8>?, Int) -> Int32
    private typealias FnShowIntoBuffer = @convention(c) (UnsafeMutableRawPointer?, UInt32, UnsafeMutablePointer<UInt8>?, Int, UInt32, UInt32, UnsafeMutablePointer<UInt8>?, Int) -> Int32
    private typealias FnPrepare = @convention(c) (UnsafeMutableRawPointer?, UInt32, UInt32, UInt32, UnsafeMutablePointer<UInt8>?, Int) -> Int32
    private typealias FnResize = @convention(c) (UnsafeMutableRawPointer?, UInt32, UInt32, UnsafeMutablePointer<UInt8>?, Int) -> Int32
    private typealias FnSetPrefetch = @convention(c) (UnsafeMutableRawPointer?, Int32) -> Int32
    private typealias FnSetOriginalPreview = @convention(c) (UnsafeMutableRawPointer?, Int32) -> Int32
    private typealias FnSetEnhancedImage = @convention(c) (UnsafeMutableRawPointer?, UInt32, UnsafePointer<UInt8>?, Int, UInt32, UInt32, UnsafeMutablePointer<UInt8>?, Int) -> Int32
    private typealias FnGeneration = @convention(c) (UnsafeMutableRawPointer?) -> UInt64
    private typealias FnStats = @convention(c) (UnsafeMutableRawPointer?, UnsafeMutablePointer<UInt8>?, Int) -> Int32
    private typealias FnDestroy = @convention(c) (UnsafeMutableRawPointer?) -> Void

    private var fnCreate: FnCreate?
    private var fnStatus: FnStatus?
    private var fnOpen: FnOpen?
    private var fnShowIntoBuffer: FnShowIntoBuffer?
    private var fnPrepare: FnPrepare?
    private var fnResize: FnResize?
    private var fnSetPrefetch: FnSetPrefetch?
    private var fnSetOriginalPreview: FnSetOriginalPreview?
    private var fnSetEnhancedImage: FnSetEnhancedImage?
    private var fnGeneration: FnGeneration?
    private var fnStats: FnStats?
    private var fnDestroy: FnDestroy?

    init(textureRegistry: FlutterTextureRegistry, binaryMessenger: FlutterBinaryMessenger) {
        self.textureRegistry = textureRegistry
        super.init()

        loadSymbols()
        let channel = FlutterMethodChannel(name: "rossi/gpu_present", binaryMessenger: binaryMessenger)
        channel.setMethodCallHandler { [weak self] (call: FlutterMethodCall, result: @escaping FlutterResult) in
            self?.handleMethodCall(call, result: result)
        }
    }

    deinit {
        isDisposed = true
        if let pres = presenter, let destroy = fnDestroy {
            destroy(pres)
        }
        if textureId >= 0 {
            textureRegistry?.unregisterTexture(textureId)
        }
    }

    // MARK: - 动态加载符号
    private func loadSymbols() {
        var handle: UnsafeMutableRawPointer? = dlopen(nil, RTLD_NOW)
        if let h = handle, dlsym(h, "rossi_gpu_present_create") != nil {
            NSLog("[GpuPresentBridgeMac] 在当前进程中直接找到 rossi_gpu_present 符号")
        } else {
            handle = nil
            var candidates: [String] = []

            // 1. 环境变量优先（调试支持）
            if let envPath = ProcessInfo.processInfo.environment["ROSSI_GPU_PRESENT_DYLIB"], !envPath.isEmpty {
                candidates.append(envPath)
            }

            // 2. App Bundle Frameworks 目录
            if let frameworksPath = Bundle.main.privateFrameworksPath {
                candidates.append((frameworksPath as NSString).appendingPathComponent("librossi_gpu_present.dylib"))
            }
            candidates.append(Bundle.main.bundleURL.appendingPathComponent("Contents/Frameworks/librossi_gpu_present.dylib").path)
            if let exeURL = Bundle.main.executableURL {
                candidates.append(exeURL.deletingLastPathComponent().appendingPathComponent("librossi_gpu_present.dylib").path)
                candidates.append(exeURL.deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Frameworks/librossi_gpu_present.dylib").path)
            }

            // 3. 开发环境 target 路径
            let relativePaths = [
                "rust/target/release/librossi_gpu_present.dylib",
                "rust/target/debug/librossi_gpu_present.dylib",
                "../rust/target/release/librossi_gpu_present.dylib",
                "../rust/target/debug/librossi_gpu_present.dylib",
                "../../rust/target/release/librossi_gpu_present.dylib",
                "../../rust/target/debug/librossi_gpu_present.dylib"
            ]
            let cwd = FileManager.default.currentDirectoryPath
            for rel in relativePaths {
                candidates.append((cwd as NSString).appendingPathComponent(rel))
                candidates.append(rel)
            }

            for path in candidates {
                if FileManager.default.fileExists(atPath: path) {
                    if let h = dlopen(path, RTLD_NOW) {
                        if dlsym(h, "rossi_gpu_present_create") != nil {
                            handle = h
                            NSLog("[GpuPresentBridgeMac] 成功加载动态库: \(path)")
                            break
                        } else {
                            dlclose(h)
                        }
                    }
                }
            }
        }

        guard let h = handle else {
            let err = dlerror() != nil ? String(cString: dlerror()) : "未知原因"
            NSLog("[GpuPresentBridgeMac] 无法定位或打开 librossi_gpu_present.dylib: \(err)")
            return
        }

        fnCreate = unsafeBitCast(dlsym(h, "rossi_gpu_present_create"), to: FnCreate?.self)
        fnStatus = unsafeBitCast(dlsym(h, "rossi_gpu_present_status"), to: FnStatus?.self)
        fnOpen = unsafeBitCast(dlsym(h, "rossi_gpu_present_open"), to: FnOpen?.self)
        fnShowIntoBuffer = unsafeBitCast(dlsym(h, "rossi_gpu_present_show_into_buffer"), to: FnShowIntoBuffer?.self)
        fnPrepare = unsafeBitCast(dlsym(h, "rossi_gpu_present_prepare"), to: FnPrepare?.self)
        fnResize = unsafeBitCast(dlsym(h, "rossi_gpu_present_resize"), to: FnResize?.self)
        fnSetPrefetch = unsafeBitCast(dlsym(h, "rossi_gpu_present_set_prefetch"), to: FnSetPrefetch?.self)
        fnSetOriginalPreview = unsafeBitCast(dlsym(h, "rossi_gpu_present_set_original_preview"), to: FnSetOriginalPreview?.self)
        fnSetEnhancedImage = unsafeBitCast(dlsym(h, "rossi_gpu_present_set_enhanced_image"), to: FnSetEnhancedImage?.self)
        fnGeneration = unsafeBitCast(dlsym(h, "rossi_gpu_present_generation"), to: FnGeneration?.self)
        fnStats = unsafeBitCast(dlsym(h, "rossi_gpu_present_stats"), to: FnStats?.self)
        fnDestroy = unsafeBitCast(dlsym(h, "rossi_gpu_present_destroy"), to: FnDestroy?.self)
    }

    private let frameTracker = GpuPresentFrameTracker()
    private var currentPageCount: Int = 0
    private var currentDisplayedIndex: UInt32?

    // MARK: - FlutterTexture
    func copyPixelBuffer() -> Unmanaged<CVPixelBuffer>? {
        bufferLock.lock()
        defer { bufferLock.unlock() }
        guard let buffer = currentPixelBuffer else { return nil }
        frameTracker.acquire(at: DispatchTime.now().uptimeNanoseconds)
        return Unmanaged.passRetained(buffer)
    }

    // MARK: - MethodChannel 调度
    private func handleMethodCall(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        switch call.method {
        case "init", "tryInit":
            guard let args = call.arguments as? [String: Any],
                  let width = args["width"] as? Int,
                  let height = args["height"] as? Int else {
                result(FlutterError(code: "bad-arguments", message: "init 需要 width 和 height", details: nil))
                return
            }
            handleInit(width: width, height: height, result: result)

        case "status":
            handleStatus(result: result)

        case "open":
            guard let args = call.arguments as? [String: Any],
                  let path = args["path"] as? String else {
                result(FlutterError(code: "bad-arguments", message: "open 需要 path", details: nil))
                return
            }
            handleOpen(path: path, result: result)

        case "show":
            guard let args = call.arguments as? [String: Any],
                  let index = args["index"] as? Int else {
                result(FlutterError(code: "bad-arguments", message: "show 需要 index", details: nil))
                return
            }
            handleShow(index: UInt32(index), result: result)

        case "setPrefetch":
            guard let args = call.arguments as? [String: Any],
                  let enabled = args["enabled"] as? Bool else {
                result(FlutterError(code: "bad-arguments", message: "setPrefetch 需要 enabled", details: nil))
                return
            }
            if let pres = presenter, let setPrefetch = fnSetPrefetch {
                _ = setPrefetch(pres, enabled ? 1 : 0)
                result(true)
            } else {
                result(false)
            }

        case "setOriginalPreview":
            guard let args = call.arguments as? [String: Any],
                  let active = args["active"] as? Bool else {
                result(FlutterError(code: "bad-arguments", message: "setOriginalPreview 需要 active", details: nil))
                return
            }
            if let pres = presenter, let setOrig = fnSetOriginalPreview {
                _ = setOrig(pres, active ? 1 : 0)
                // 由 Dart 控制器在旁路切换完成后统一调用一次 show。这里再排队
                // 一次会造成重复提交，并与超分注入的 show 产生竞态。
                result(true)
            } else {
                result(false)
            }

        case "setEnhancedImage":
            guard let args = call.arguments as? [String: Any],
                  let index = args["index"] as? Int,
                  let path = args["path"] as? String else {
                result(FlutterError(code: "bad-arguments", message: "setEnhancedImage 需要 index 和 path", details: nil))
                return
            }
            let width = (args["width"] as? Int) ?? targetWidth
            let height = (args["height"] as? Int) ?? targetHeight
            handleSetEnhancedImage(index: UInt32(index), path: path, width: width, height: height, result: result)

        case "stats":
            handleStats(result: result)

        #if DEBUG
        case "debugFramePixel":
            // 集成测试读取提交给 Flutter 的真实缓冲区，避免仅靠缓存状态判断替换。
            bufferLock.lock()
            let frame = currentPixelBuffer
            bufferLock.unlock()
            guard let frame = frame else {
                result(nil)
                return
            }
            CVPixelBufferLockBaseAddress(frame, .readOnly)
            defer { CVPixelBufferUnlockBaseAddress(frame, .readOnly) }
            guard let base = CVPixelBufferGetBaseAddress(frame) else {
                result(nil)
                return
            }
            let offset = (CVPixelBufferGetHeight(frame) / 2) * CVPixelBufferGetBytesPerRow(frame)
                + (CVPixelBufferGetWidth(frame) / 2) * 4
            let pixel = base.advanced(by: offset).assumingMemoryBound(to: UInt8.self)
            result((0..<4).map { Int(pixel[$0]) })
        #endif

        case "prepare":
            guard let args = call.arguments as? [String: Any],
                  let index = args["index"] as? Int else {
                result(FlutterError(code: "bad-arguments", message: "prepare 需要 index", details: nil))
                return
            }
            let width = (args["width"] as? Int) ?? targetWidth
            let height = (args["height"] as? Int) ?? targetHeight
            handlePrepare(index: UInt32(index), width: width, height: height, result: result)

        default:
            result(FlutterMethodNotImplemented)
        }
    }

    private func handleStatus(result: @escaping FlutterResult) {
        let isDylibReady = fnCreate != nil
        var stateStr = "ready"
        var errorStr = ""

        if !isDylibReady {
            stateStr = "failed"
            errorStr = "底层 librossi_gpu_present 动态库未就绪"
        }

        result([
            "state": stateStr,
            "textureId": textureId,
            "width": targetWidth,
            "height": targetHeight,
            "adapter": "Apple Silicon (Metal UMA)",
            "luidKnown": true,
            "error": errorStr
        ])
    }

    private func handleInit(width: Int, height: Int, result: @escaping FlutterResult) {
        guard let create = fnCreate, let status = fnStatus else {
            result([
                "ok": false,
                "state": "failed",
                "error": "底层 dylib 符号未就绪"
            ])
            return
        }

        if presenter == nil {
            var err = [UInt8](repeating: 0, count: 1024)
            presenter = create(UInt32(width), UInt32(height), &err, err.count)
        }

        guard let pres = presenter else {
            result([
                "ok": false,
                "state": "failed",
                "error": "创建呈现器失败"
            ])
            return
        }

        if textureId < 0, let registry = textureRegistry {
            textureId = registry.register(self)
        }

        setupPixelBufferPool(width: width, height: height)

        var err = [UInt8](repeating: 0, count: 1024)
        let s = status(pres, &err, err.count)
        switch s {
        case 1: // Ready
            result([
                "ok": true,
                "state": "ready",
                "textureId": textureId,
                "width": targetWidth,
                "height": targetHeight,
                "adapter": "Apple Silicon (Metal UMA)",
                "luidKnown": true,
                "error": ""
            ])
        case 0: // Loading
            result([
                "ok": false,
                "state": "loading",
                "textureId": textureId,
                "width": targetWidth,
                "height": targetHeight,
                "adapter": "Apple Silicon (Metal UMA)",
                "luidKnown": true,
                "error": ""
            ])
        default:
            let errStr = String(cString: err)
            result([
                "ok": false,
                "state": "failed",
                "error": errStr.isEmpty ? "初始化失败" : errStr
            ])
        }
    }

    private func setupPixelBufferPool(width: Int, height: Int) {
        bufferLock.lock()
        defer { bufferLock.unlock() }

        if bufferPool != nil && targetWidth == width && targetHeight == height {
            return
        }

        targetWidth = max(1, width)
        targetHeight = max(1, height)

        let poolAttributes: [CFString: Any] = [
            kCVPixelBufferPoolMinimumBufferCountKey: 2
        ]
        let pixelBufferAttributes: [CFString: Any] = [
            kCVPixelBufferPixelFormatTypeKey: kCVPixelFormatType_32BGRA,
            kCVPixelBufferWidthKey: targetWidth,
            kCVPixelBufferHeightKey: targetHeight,
            kCVPixelBufferIOSurfacePropertiesKey: [:] as [String: Any],
            kCVPixelBufferMetalCompatibilityKey: true,
            kCVPixelBufferCGImageCompatibilityKey: true
        ]

        var newPool: CVPixelBufferPool?
        let status = CVPixelBufferPoolCreate(kCFAllocatorDefault, poolAttributes as CFDictionary, pixelBufferAttributes as CFDictionary, &newPool)
        if status == kCVReturnSuccess {
            bufferPool = newPool
        }
    }

    private func handleOpen(path: String, result: @escaping FlutterResult) {
        guard let pres = presenter, let open = fnOpen else {
            result(FlutterError(code: "not-ready", message: "呈现器尚未就绪", details: nil))
            return
        }

        workerQueue.async { [weak self] _ in
            guard let self = self, !self.isDisposed else { return }
            let pathUtf8 = Array(path.utf8)
            var err = [UInt8](repeating: 0, count: 1024)
            let count = open(pres, pathUtf8, pathUtf8.count, &err, err.count)

            if count >= 0 {
                self.currentPageCount = Int(count)
                result(["pageCount": Int(count)])
            } else {
                let msg = String(cString: err)
                result(FlutterError(code: "open-failed", message: msg, details: nil))
            }
        }
    }

    private func handleShow(index: UInt32, result: @escaping FlutterResult) {
        guard let pres = presenter, let showInto = fnShowIntoBuffer, let pool = bufferPool else {
            result(FlutterError(code: "not-ready", message: "呈现器或缓冲池尚未就绪", details: nil))
            return
        }

        let width = targetWidth
        let height = targetHeight
        let requestedAt = DispatchTime.now().uptimeNanoseconds

        workerQueue.async(kind: .display) { [weak self] waitMs in
            guard let self = self, !self.isDisposed else { return }
            let startedAt = DispatchTime.now().uptimeNanoseconds
            self.lastShowQueueWaitMs = waitMs

            var pixelBuffer: CVPixelBuffer?
            let status = CVPixelBufferPoolCreatePixelBuffer(kCFAllocatorDefault, pool, &pixelBuffer)
            guard status == kCVReturnSuccess, let buffer = pixelBuffer else {
                result(FlutterError(code: "buffer-alloc-failed", message: "创建 CVPixelBuffer 失败", details: nil))
                return
            }

            CVPixelBufferLockBaseAddress(buffer, [])
            let baseAddress = CVPixelBufferGetBaseAddress(buffer)?.assumingMemoryBound(to: UInt8.self)
            let bytesPerRow = CVPixelBufferGetBytesPerRow(buffer)

            // Rust 的首次渲染和缓存复制都会写满目标像素，并清零每行 Padding。
            // 成功返回后才能发布 buffer；失败时保留上一帧。这里无需再次整帧清零。

            var err = [UInt8](repeating: 0, count: 1024)
            let rc = showInto(pres, index, baseAddress, bytesPerRow, UInt32(width), UInt32(height), &err, err.count)
            CVPixelBufferUnlockBaseAddress(buffer, [])

            self.lastShowBridgeMs = Double(DispatchTime.now().uptimeNanoseconds - startedAt) / 1_000_000

            if rc == 0 {
                self.bufferLock.lock()
                self.currentPixelBuffer = buffer
                self.currentDisplayedIndex = index
                let serial = self.frameTracker.publish(
                    index: index, requestedAt: requestedAt,
                    at: DispatchTime.now().uptimeNanoseconds
                )
                self.bufferLock.unlock()

                // 通知 Flutter 引擎新帧到达（必须在主线程调度，确保事件泵送与 Metal 视图重绘）
                if self.textureId >= 0 {
                    let tid = self.textureId
                    DispatchQueue.main.async {
                        guard !self.isDisposed, let registry = self.textureRegistry,
                              self.frameTracker.notify(serial: serial, at: DispatchTime.now().uptimeNanoseconds) else { return }
                        registry.textureFrameAvailable(tid)
                    }
                }

                // 依据此前经验：直接在工作线程上应答，不绕道平台任务队列
                result(true)
            } else {
                let msg = String(cString: err)
                NSLog("[GpuPresentBridgeMac] handleShow 失败 index=\(index), err=\(msg)")
                result(FlutterError(code: "show-failed", message: msg.isEmpty ? "呈现失败" : msg, details: nil))
            }
        }
    }

    private func handleSetEnhancedImage(index: UInt32, path: String, width: Int, height: Int, result: @escaping FlutterResult) {
        guard let pres = presenter, let setEnhanced = fnSetEnhancedImage else {
            NSLog("[GpuPresentBridgeMac] setEnhancedImage 无法执行: presenter=\(String(describing: presenter)), fnSetEnhancedImage=\(String(describing: fnSetEnhancedImage))")
            result(false)
            return
        }
        workerQueue.async { [weak self] _ in
            guard let self = self, !self.isDisposed else { return }
            guard let pathData = path.data(using: .utf8) else {
                result(FlutterError(code: "bad-path", message: "路径无法转为 UTF-8", details: nil))
                return
            }

            var err = [UInt8](repeating: 0, count: 1024)
            let rc = pathData.withUnsafeBytes { rawBuffer -> Int32 in
                let ptr = rawBuffer.baseAddress?.assumingMemoryBound(to: UInt8.self)
                return setEnhanced(pres, index, ptr, pathData.count, UInt32(width), UInt32(height), &err, err.count)
            }

            if rc == 0 {
                let fileBytes = (try? FileManager.default.attributesOfItem(atPath: path)[.size] as? NSNumber)?.intValue ?? 0
                NSLog("[GpuPresentBridgeMac] setEnhancedImage 成功注入 index=\(index), path=\(path), fileBytes=\(fileBytes), currentDisplayed=\(String(describing: self.currentDisplayedIndex))")
                // 注入只更新缓存；Dart 确认当前页后统一调用 show，避免重画两次。
                result(true)
            } else {
                let msg = String(cString: err)
                NSLog("[GpuPresentBridgeMac] setEnhancedImage 失败 (rc=\(rc)): \(msg)")
                result(false)
            }
        }
    }

    /// 只预取某一页：解码 + 生成当前视口尺寸的预渲染帧，**不碰上屏缓冲区**。
    ///
    /// 与 `show` 保持串行，未开始的预取可被翻页优先执行，但**不通知引擎取帧**：它不改变正在显示的内容，
    /// 所以不调 `textureFrameAvailable`。位置在这里（而不是让 Dart 去 show 一下）
    /// 就是为了这个区别 —— 邻页 show 会抢走当前页的纹理，那是红黄闪的成因。
    private func handlePrepare(index: UInt32, width: Int, height: Int, result: @escaping FlutterResult) {
        guard let pres = presenter, let prepare = fnPrepare else {
            result(false)
            return
        }
        let dedupKey = "\(index):\(width)x\(height)"
        workerQueue.async(
            kind: .prepare,
            dedupKey: dedupKey,
            onDropped: { result(false) }
        ) { [weak self] _ in
            guard let self = self, !self.isDisposed else { return }
            var err = [UInt8](repeating: 0, count: 512)
            let rc = prepare(pres, index, UInt32(width), UInt32(height), &err, err.count)
            if rc != 0 {
                let msg = String(cString: err)
                NSLog("[GpuPresentBridgeMac] 预取第 %u 页失败: %@", index, msg)
            }
            result(rc == 0)
        }
    }

    private func handleStats(result: @escaping FlutterResult) {
        guard let pres = presenter, let stats = fnStats else {
            result([
                "ok": false,
                "state": "failed",
                "error": "呈现器尚未就绪"
            ])
            return
        }
        // show/setEnhanced 都在这条队列上执行。stats 也必须排队，否则 Dart
        // 在 show 的回调刚返回时读取到的是上一帧的 usedEnhanced。
        workerQueue.async { [weak self] _ in
            guard let self = self, !self.isDisposed else { return }
            var buf = [UInt8](repeating: 0, count: 4096)
            let written = stats(pres, &buf, buf.count)
            let rawJson = written > 0 ? String(cString: buf) : "{}"
            var probe = (rawJson.data(using: .utf8).flatMap {
                try? JSONSerialization.jsonObject(with: $0) as? [String: Any]
            }) ?? [:]
            // 这两个指标只到原生缓冲写入完成，不能当作实际屏幕呈现时间。
            probe["showQueueWaitMs"] = self.lastShowQueueWaitMs
            probe["showBridgeMs"] = self.lastShowBridgeMs
            let frameStats = self.frameTracker.snapshot()
            probe.merge(frameStats) { _, current in current }
            let jsonStr = (try? JSONSerialization.data(withJSONObject: probe))
                .flatMap { String(data: $0, encoding: .utf8) } ?? rawJson

            result([
                "ok": true,
                "state": "ready",
                "textureId": self.textureId,
                "width": self.targetWidth,
                "height": self.targetHeight,
                "adapter": "Apple Silicon (Metal UMA)",
                "luidKnown": true,
                "framesMarked": frameStats["framesMarked"] ?? 0,
                // 与 Windows 字段兼容；macOS 统计被引擎实际取过的不同帧。
                "handleOpened": frameStats["textureFramesAcquired"] ?? 0,
                "resizes": 0,
                "pageCount": self.currentPageCount,
                "showAsync": true,
                "showBusyRejected": 0,
                "probe": jsonStr
            ])
        }
    }
}
