import Cocoa
import FlutterMacOS
import CoreVideo
import Metal

/// Rust 在取页调用返回前同步回调一次。不可在回调里重入 presenter。
private final class PagePreview {
    typealias Callback = @convention(c) (UnsafeMutableRawPointer?, UnsafePointer<UInt64>?, Int) -> Void
    let draw: (BorrowedPagePixelsC) -> Void
    init(_ draw: @escaping (BorrowedPagePixelsC) -> Void) { self.draw = draw }

    static let receive: Callback = { context, words, count in
        guard let context = context, let words = words, count == 11, words[5] == 0 else { return }
        let sink = Unmanaged<PagePreview>.fromOpaque(context).takeUnretainedValue()
        sink.draw(BorrowedPagePixelsC(words: Array(UnsafeBufferPointer(start: words, count: count))))
    }
}

/// Rossi macOS GPU 上屏桥（优先原生 Metal `CVMetalTextureCache` 零拷贝直写 IOSurface，不可用时无缝回退 wgpu）。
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
    private let metalResampler: MetalZeroCopyResampler? = MetalZeroCopyResampler()
    private var memoryPressureSource: DispatchSourceMemoryPressure?
    private var lastShowQueueWaitMs: Double = 0
    private var lastShowBridgeMs: Double = 0
    private var lastPreviewMs: Double?
    private var previewsPublished: UInt64 = 0
    private var refinementFailures: UInt64 = 0
    private var displayRequest: UInt64 = 0 // bufferLock
    private var isDisposed = false

    // FFI 函数指针
    private typealias FnCreate = @convention(c) (UInt32, UInt32, UnsafeMutablePointer<UInt8>?, Int) -> UnsafeMutableRawPointer?
    private typealias FnStatus = @convention(c) (UnsafeMutableRawPointer?, UnsafeMutablePointer<UInt8>?, Int) -> Int32
    private typealias FnOpen = @convention(c) (UnsafeMutableRawPointer?, UnsafePointer<UInt8>?, Int, UnsafeMutablePointer<UInt8>?, Int) -> Int32
    private typealias FnShowIntoBuffer = @convention(c) (UnsafeMutableRawPointer?, UInt32, UnsafeMutablePointer<UInt8>?, Int, UInt32, UInt32, UnsafeMutablePointer<UInt8>?, Int) -> Int32
    private typealias FnAcquirePagePixels = @convention(c) (UnsafeMutableRawPointer?, UInt32, UInt32, UInt32, Int32, UnsafeMutablePointer<UInt64>?, Int, UnsafeMutablePointer<UInt8>?, Int) -> Int32
    private typealias FnReleasePagePixels = @convention(c) (UnsafeRawPointer?) -> Void
    private typealias FnTrimMemory = @convention(c) (UnsafeMutableRawPointer?, Int32) -> Int32
    private typealias FnPrepare = @convention(c) (UnsafeMutableRawPointer?, UInt32, UInt32, UInt32, UnsafeMutablePointer<UInt8>?, Int) -> Int32
    private typealias FnResize = @convention(c) (UnsafeMutableRawPointer?, UInt32, UInt32, UnsafeMutablePointer<UInt8>?, Int) -> Int32
    private typealias FnSetPrefetch = @convention(c) (UnsafeMutableRawPointer?, Int32) -> Int32
    private typealias FnSetResampleConfig = @convention(c) (UnsafeMutableRawPointer?, Int32, Int32, Int32) -> Int32
    private typealias FnSetOriginalPreview = @convention(c) (UnsafeMutableRawPointer?, Int32) -> Int32
    private typealias FnSetEnhancedImage = @convention(c) (UnsafeMutableRawPointer?, UInt32, UnsafePointer<UInt8>?, Int, UInt32, UInt32, UnsafeMutablePointer<UInt8>?, Int) -> Int32
    private typealias FnGeneration = @convention(c) (UnsafeMutableRawPointer?) -> UInt64
    private typealias FnStats = @convention(c) (UnsafeMutableRawPointer?, UnsafeMutablePointer<UInt8>?, Int) -> Int32
    private typealias FnDestroy = @convention(c) (UnsafeMutableRawPointer?) -> Void

    private var fnCreate: FnCreate?
    private var fnStatus: FnStatus?
    private var fnOpen: FnOpen?
    private var fnShowIntoBuffer: FnShowIntoBuffer?
    private typealias FnProgressive = @convention(c) (
        UnsafeMutableRawPointer?, UInt32, UInt32, UInt32, Int32,
        UnsafeMutablePointer<UInt64>?, Int, UnsafeMutablePointer<UInt8>?, Int,
        PagePreview.Callback, UnsafeMutableRawPointer?
    ) -> Int32
    private var fnProgressive: FnProgressive?
    private var fnAcquirePagePixels: FnAcquirePagePixels?
    private var fnReleasePagePixels: FnReleasePagePixels?
    private var fnTrimMemory: FnTrimMemory?
    private var fnPrepare: FnPrepare?
    private var fnResize: FnResize?
    private var fnSetPrefetch: FnSetPrefetch?
    private var fnSetResampleConfig: FnSetResampleConfig?
    private var fnSetOriginalPreview: FnSetOriginalPreview?
    private var fnSetEnhancedImage: FnSetEnhancedImage?
    private var fnGeneration: FnGeneration?
    private var fnStats: FnStats?
    private var fnDestroy: FnDestroy?

    init(textureRegistry: FlutterTextureRegistry, binaryMessenger: FlutterBinaryMessenger) {
        self.textureRegistry = textureRegistry
        super.init()

        loadSymbols()
        setupMemoryPressureMonitor()
        let channel = FlutterMethodChannel(name: "rossi/gpu_present", binaryMessenger: binaryMessenger)
        channel.setMethodCallHandler { [weak self] (call: FlutterMethodCall, result: @escaping FlutterResult) in
            self?.handleMethodCall(call, result: result)
        }
    }

    deinit {
        isDisposed = true
        memoryPressureSource?.cancel()
        memoryPressureSource = nil
        if textureId >= 0 {
            textureRegistry?.unregisterTexture(textureId)
        }
        // 串行销毁 presenter：避免 deinit 与 workerQueue 上正在执行的 FFI 调用产生释放后使用竞态。
        if let pres = presenter, let destroy = fnDestroy {
            let queue = workerQueue
            queue.async(kind: .ordered) { _ in
                destroy(pres)
            }
        }
    }

    // MARK: - macOS 系统内存压力监听
    private func setupMemoryPressureMonitor() {
        let source = DispatchSource.makeMemoryPressureSource(
            eventMask: [.warning, .critical],
            queue: DispatchQueue.global(qos: .utility)
        )
        source.setEventHandler { [weak self] in
            guard let self = self, !self.isDisposed else { return }
            let event = source.data
            let isCritical = event.contains(.critical)
            let level: Int32 = isCritical ? 2 : 1
            NSLog("[GpuPresentBridgeMac] 收到 macOS 内存压力信号 (critical=\(isCritical))，自动释放非当前页缓存")
            self.workerQueue.async(kind: .ordered) { [weak self] _ in
                guard let self = self, !self.isDisposed else { return }
                self.metalResampler?.trimMemory(critical: isCritical)
                self.bufferLock.lock()
                if let pool = self.bufferPool {
                    CVPixelBufferPoolFlush(pool, .excessBuffers)
                }
                self.bufferLock.unlock()
                if let pres = self.presenter, let trim = self.fnTrimMemory {
                    _ = trim(pres, level)
                }
            }
        }
        source.resume()
        self.memoryPressureSource = source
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
        fnProgressive = unsafeBitCast(
            dlsym(h, "rossi_gpu_present_acquire_page_pixels_progressive"), to: FnProgressive?.self
        )
        fnAcquirePagePixels = unsafeBitCast(dlsym(h, "rossi_gpu_present_acquire_page_pixels"), to: FnAcquirePagePixels?.self)
        fnReleasePagePixels = unsafeBitCast(dlsym(h, "rossi_gpu_present_release_page_pixels"), to: FnReleasePagePixels?.self)
        fnTrimMemory = unsafeBitCast(dlsym(h, "rossi_gpu_present_trim_memory"), to: FnTrimMemory?.self)
        fnPrepare = unsafeBitCast(dlsym(h, "rossi_gpu_present_prepare"), to: FnPrepare?.self)
        fnResize = unsafeBitCast(dlsym(h, "rossi_gpu_present_resize"), to: FnResize?.self)
        fnSetPrefetch = unsafeBitCast(dlsym(h, "rossi_gpu_present_set_prefetch"), to: FnSetPrefetch?.self)
        fnSetResampleConfig = unsafeBitCast(dlsym(h, "rossi_gpu_present_set_resample_config"), to: FnSetResampleConfig?.self)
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
                workerQueue.async(kind: .ordered) { _ in
                    _ = setPrefetch(pres, enabled ? 1 : 0)
                    result(true)
                }
            } else {
                result(false)
            }

        case "setResampleConfig":
            guard let args = call.arguments as? [String: Any] else {
                result(FlutterError(code: "bad-arguments", message: "setResampleConfig 需要参数字典", details: nil))
                return
            }
            let filterMode = (args["filterMode"] as? Int) ?? 1
            let linearLightMipmaps = (args["linearLightMipmaps"] as? Bool) ?? false
            let lumaGammaX100 = (args["lumaGammaX100"] as? Int) ?? 0
            let gammaFloat: Float = lumaGammaX100 > 0 ? Float(lumaGammaX100) / 100.0 : 0.0
            workerQueue.async(kind: .ordered) { [weak self] _ in
                guard let self = self, !self.isDisposed else { return }
                self.metalResampler?.setResampleConfig(
                    filterMode: UInt32(max(1, filterMode)),
                    linearLightMipmaps: linearLightMipmaps,
                    lumaTrcGamma: gammaFloat
                )
                var accepted = self.metalResampler != nil
                if let pres = self.presenter, let setCfg = self.fnSetResampleConfig {
                    if setCfg(pres, Int32(filterMode), linearLightMipmaps ? 1 : 0, Int32(lumaGammaX100)) == 0 {
                        accepted = true
                    }
                }
                result(accepted)
            }

        case "setOriginalPreview":
            guard let args = call.arguments as? [String: Any],
                  let active = args["active"] as? Bool else {
                result(FlutterError(code: "bad-arguments", message: "setOriginalPreview 需要 active", details: nil))
                return
            }
            if let pres = presenter, let setOrig = fnSetOriginalPreview {
                workerQueue.async(kind: .ordered) { _ in
                    _ = setOrig(pres, active ? 1 : 0)
                    result(true)
                }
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
            "adapter": metalResampler != nil ? "Apple Silicon (Metal Zero-Copy)" : "Apple Silicon (Metal UMA)",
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
        let adapterName = metalResampler != nil ? "Apple Silicon (Metal Zero-Copy)" : "Apple Silicon (Metal UMA)"
        switch s {
        case 1: // Ready
            result([
                "ok": true,
                "state": "ready",
                "textureId": textureId,
                "width": targetWidth,
                "height": targetHeight,
                "adapter": adapterName,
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
                "adapter": adapterName,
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

        displayRequest &+= 1
        targetWidth = max(1, width)
        targetHeight = max(1, height)

        let poolAttributes: [CFString: Any] = [
            kCVPixelBufferPoolMinimumBufferCountKey: 4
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

    @discardableResult
    private func nextDisplayRequest() -> UInt64 {
        bufferLock.lock()
        defer { bufferLock.unlock() }
        displayRequest &+= 1
        return displayRequest
    }

    private func isCurrent(_ request: UInt64) -> Bool {
        bufferLock.lock()
        defer { bufferLock.unlock() }
        return request == displayRequest
    }

    private func handleOpen(path: String, result: @escaping FlutterResult) {
        guard let pres = presenter, let open = fnOpen else {
            result(FlutterError(code: "not-ready", message: "呈现器尚未就绪", details: nil))
            return
        }

        nextDisplayRequest()
        workerQueue.async { [weak self] _ in
            guard let self = self, !self.isDisposed else { return }
            self.metalResampler?.invalidateAll()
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

    private func publishPixelBuffer(
        _ buffer: CVPixelBuffer, index: UInt32, requestedAt: UInt64, request: UInt64
    ) -> Bool {
        bufferLock.lock()
        guard displayRequest == request else {
            bufferLock.unlock()
            return false
        }
        currentPixelBuffer = buffer
        currentDisplayedIndex = index
        let serial = frameTracker.publish(
            index: index, requestedAt: requestedAt,
            at: DispatchTime.now().uptimeNanoseconds
        )
        bufferLock.unlock()

        if textureId >= 0 {
            let tid = textureId
            DispatchQueue.main.async { [weak self] in
                guard let self = self, !self.isDisposed, let registry = self.textureRegistry,
                      self.isCurrent(request), self.frameTracker.notify(serial: serial, at: DispatchTime.now().uptimeNanoseconds) else { return }
                registry.textureFrameAvailable(tid)
            }
        }
        return true
    }

    private func handleShow(index: UInt32, result: @escaping FlutterResult) {
        guard let pres = presenter, let showInto = fnShowIntoBuffer, let pool = bufferPool else {
            result(FlutterError(code: "not-ready", message: "呈现器或缓冲池尚未就绪", details: nil))
            return
        }

        let width = targetWidth
        let height = targetHeight
        let request = nextDisplayRequest()
        let requestedAt = DispatchTime.now().uptimeNanoseconds

        workerQueue.async(kind: .display) { [weak self] waitMs in
            guard let self = self, !self.isDisposed else { return }
            let startedAt = DispatchTime.now().uptimeNanoseconds
            self.lastShowQueueWaitMs = waitMs
            self.lastPreviewMs = nil
            var replied = false
            func finish(_ value: Any) {
                guard !replied else {
                    if value is FlutterError {
                        self.refinementFailures &+= 1
                        NSLog("[GpuPresentBridgeMac] 高清帧未完成 index=%u", index)
                    }
                    return
                }
                replied = true
                result(value)
            }
            func publish(_ buffer: CVPixelBuffer, preview: Bool = false) {
                guard self.publishPixelBuffer(buffer, index: index, requestedAt: requestedAt, request: request) else {
                    if !replied { finish(FlutterError(code: "superseded", message: "呈现请求已替换", details: nil)) }
                    return
                }
                if preview {
                    self.previewsPublished &+= 1
                    self.lastPreviewMs = Double(DispatchTime.now().uptimeNanoseconds - requestedAt) / 1_000_000
                }
                finish(true)
            }
            guard self.isCurrent(request) else {
                finish(FlutterError(code: "superseded", message: "呈现请求已替换", details: nil))
                return
            }

            // 优先路径：原生 Metal + CVMetalTextureCache 零拷贝直写 CVPixelBuffer
            if let metal = self.metalResampler,
               let acquire = self.fnAcquirePagePixels,
               let release = self.fnReleasePagePixels {
                var words = [UInt64](repeating: 0, count: 11)
                var err = [UInt8](repeating: 0, count: 1024)
                let rc: Int32
                if let progressive = self.fnProgressive {
                    let sink = PagePreview { page in
                        guard self.isCurrent(request) else { return }
                        var pixelBuffer: CVPixelBuffer?
                        guard CVPixelBufferPoolCreatePixelBuffer(kCFAllocatorDefault, pool, &pixelBuffer) == kCVReturnSuccess,
                              let buffer = pixelBuffer,
                              metal.render(pixels: page, index: index, into: buffer, targetWidth: width, targetHeight: height)
                        else { return }
                        // 首帧即完成 show，让 Flutter 挂上纹理。高清帧只更新同一纹理。
                        publish(buffer, preview: true)
                    }
                    rc = withExtendedLifetime(sink) {
                        progressive(pres, index, UInt32(width), UInt32(height), 1,
                                    &words, words.count, &err, err.count,
                                    PagePreview.receive, Unmanaged.passUnretained(sink).toOpaque())
                    }
                } else {
                    rc = acquire(pres, index, UInt32(width), UInt32(height), 1, &words, words.count, &err, err.count)
                }
                if rc == 0 {
                    let borrowed = BorrowedPagePixelsC(words: words)
                    defer { release(borrowed.owner_handle) }
                    guard self.isCurrent(request) else {
                        if !replied { finish(FlutterError(code: "superseded", message: "呈现请求已替换", details: nil)) }
                        return
                    }
                    let frameKey = MetalZeroCopyResampler.FrameKey(
                        epoch: borrowed.epoch,
                        index: index,
                        width: width,
                        height: height,
                        usedEnhanced: borrowed.used_enhanced != 0
                    )
                    if let cachedBuffer = metal.cachedFrame(for: frameKey) {
                        metal.lastMetalCacheHit = true
                        metal.lastMetalRenderMs = 0
                        self.lastShowBridgeMs = Double(DispatchTime.now().uptimeNanoseconds - startedAt) / 1_000_000
                        publish(cachedBuffer)
                        return
                    }

                    var pixelBuffer: CVPixelBuffer?
                    if CVPixelBufferPoolCreatePixelBuffer(kCFAllocatorDefault, pool, &pixelBuffer) == kCVReturnSuccess,
                       let buffer = pixelBuffer,
                       metal.render(pixels: borrowed, index: index, into: buffer, targetWidth: width, targetHeight: height) {
                        metal.storeFrame(buffer, for: frameKey)
                        self.lastShowBridgeMs = Double(DispatchTime.now().uptimeNanoseconds - startedAt) / 1_000_000
                        publish(buffer)
                        return
                    }
                }
            }

            // 回退路径：wgpu 2-Pass Lanczos3 单次提交回读写入 CVPixelBuffer
            var pixelBuffer: CVPixelBuffer?
            let status = CVPixelBufferPoolCreatePixelBuffer(kCFAllocatorDefault, pool, &pixelBuffer)
            guard status == kCVReturnSuccess, let buffer = pixelBuffer else {
                finish(FlutterError(code: "buffer-alloc-failed", message: "创建 CVPixelBuffer 失败", details: nil))
                return
            }

            CVPixelBufferLockBaseAddress(buffer, [])
            let baseAddress = CVPixelBufferGetBaseAddress(buffer)?.assumingMemoryBound(to: UInt8.self)
            let bytesPerRow = CVPixelBufferGetBytesPerRow(buffer)

            var err = [UInt8](repeating: 0, count: 1024)
            let rc = showInto(pres, index, baseAddress, bytesPerRow, UInt32(width), UInt32(height), &err, err.count)
            CVPixelBufferUnlockBaseAddress(buffer, [])

            self.lastShowBridgeMs = Double(DispatchTime.now().uptimeNanoseconds - startedAt) / 1_000_000

            if rc == 0 {
                publish(buffer)
            } else {
                let msg = String(cString: err)
                NSLog("[GpuPresentBridgeMac] handleShow 失败 index=\(index), err=\(msg)")
                finish(FlutterError(code: "show-failed", message: msg.isEmpty ? "呈现失败" : msg, details: nil))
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
            self.metalResampler?.invalidatePage(index: index)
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
                result(true)
            } else {
                let msg = String(cString: err)
                NSLog("[GpuPresentBridgeMac] setEnhancedImage 失败 (rc=\(rc)): \(msg)")
                result(false)
            }
        }
    }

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
            // 若 Metal 零拷贝就绪且尺寸与当前池匹配，直接预渲染进 CVPixelBuffer LRU 缓存
            if let metal = self.metalResampler,
               let acquire = self.fnAcquirePagePixels,
               let release = self.fnReleasePagePixels,
               let pool = self.bufferPool,
               width == self.targetWidth,
               height == self.targetHeight {
                var words = [UInt64](repeating: 0, count: 11)
                var err = [UInt8](repeating: 0, count: 512)
                let rc = acquire(pres, index, UInt32(width), UInt32(height), 0, &words, words.count, &err, err.count)
                if rc == 0 {
                    let borrowed = BorrowedPagePixelsC(words: words)
                    defer { release(borrowed.owner_handle) }
                    let frameKey = MetalZeroCopyResampler.FrameKey(
                        epoch: borrowed.epoch,
                        index: index,
                        width: width,
                        height: height,
                        usedEnhanced: borrowed.used_enhanced != 0
                    )
                    if metal.cachedFrame(for: frameKey) != nil {
                        result(true)
                        return
                    }
                    var pixelBuffer: CVPixelBuffer?
                    if CVPixelBufferPoolCreatePixelBuffer(kCFAllocatorDefault, pool, &pixelBuffer) == kCVReturnSuccess,
                       let buffer = pixelBuffer,
                       metal.render(pixels: borrowed, index: index, into: buffer, targetWidth: width, targetHeight: height) {
                        metal.storeFrame(buffer, for: frameKey)
                        result(true)
                        return
                    }
                }
            }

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
        workerQueue.async { [weak self] _ in
            guard let self = self, !self.isDisposed else { return }
            var buf = [UInt8](repeating: 0, count: 4096)
            let written = stats(pres, &buf, buf.count)
            let rawJson = written > 0 ? String(cString: buf) : "{}"
            var probe = (rawJson.data(using: .utf8).flatMap {
                try? JSONSerialization.jsonObject(with: $0) as? [String: Any]
            }) ?? [:]
            probe["showQueueWaitMs"] = self.lastShowQueueWaitMs
            probe["showBridgeMs"] = self.lastShowBridgeMs
            probe["jxlPreviewsPublished"] = self.previewsPublished
            probe["jxlPreviewMs"] = self.lastPreviewMs
            probe["jxlRefinementFailures"] = self.refinementFailures
            if let metal = self.metalResampler {
                probe["metalZeroCopy"] = true
                probe["metalRenderMs"] = metal.lastMetalRenderMs
                probe["metalFrameCacheHit"] = metal.lastMetalCacheHit
                probe["metalSourceReused"] = metal.lastMetalSourceReused
                probe["metalTiled"] = metal.lastMetalTiled
                probe["metalLuma8"] = metal.lastMetalLuma8
            }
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
                "adapter": self.metalResampler != nil ? "Apple Silicon (Metal Zero-Copy)" : "Apple Silicon (Metal UMA)",
                "luidKnown": true,
                "framesMarked": frameStats["framesMarked"] ?? 0,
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
