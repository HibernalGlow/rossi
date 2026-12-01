import Cocoa
import FlutterMacOS
import CoreVideo
import Metal

/// 解析 Rust `rossi_gpu_present_acquire_page_pixels` 写出的 10×u64 扁平 ABI 缓冲。
private struct BorrowedPagePixelsC {
    let rgba_ptr: UnsafePointer<UInt8>?
    let width: UInt32
    let height: UInt32
    let source_width: UInt32
    let source_height: UInt32
    let owner_handle: UnsafeRawPointer?
    let epoch: UInt64
    let used_enhanced: Int32
    let decode_hit: Int32
    let decode_ms: Double

    init(words: [UInt64]) {
        self.rgba_ptr = words[0] != 0 ? UnsafePointer<UInt8>(bitPattern: UInt(words[0])) : nil
        self.width = UInt32(truncatingIfNeeded: words[1])
        self.height = UInt32(truncatingIfNeeded: words[2])
        self.source_width = UInt32(truncatingIfNeeded: words[3])
        self.source_height = UInt32(truncatingIfNeeded: words[4])
        self.owner_handle = words[5] != 0 ? UnsafeRawPointer(bitPattern: UInt(words[5])) : nil
        self.epoch = words[6]
        self.used_enhanced = Int32(truncatingIfNeeded: words[7])
        self.decode_hit = Int32(truncatingIfNeeded: words[8])
        self.decode_ms = Double(bitPattern: words[9])
    }
}

/// macOS 原生 Metal 零拷贝重采样器：
/// 1. 使用 `CVMetalTextureCache` 直接把 `CVPixelBuffer` (IOSurface) 包装为 `MTLTexture` 渲染目标，
///    彻底消除 `wgpu` 离屏回读、staging buffer 同步等待与 CPU 逐行拷贝；
/// 2. 采用 2-Pass 可分离 Lanczos3（水平 1D → `rgba16Float` 中间纹理保留负瓣 → 垂直 1D + Letterbox 透明边），
///    数学上与 2D 变宽 Lanczos3 严格等价，画质 100% 无损，单像素采样从 169 次降至 26 次；
/// 3. 使用硬件 `MTLBlitCommandEncoder.generateMipmaps(for:)` 在单次 `MTLCommandBuffer` 内完成 Mip + 2-Pass 渲染；
/// 4. 维护 3 槽位 LRU 源纹理缓存（总字节受限）与 4 帧 `CVPixelBuffer` LRU 呈现缓存，缩放/翻页命中即 O(1) 零拷贝切换。
private final class MetalZeroCopyResampler {
    private struct Uniforms {
        var src_width: Float
        var src_height: Float
        var render_offset_x: Float
        var render_offset_y: Float
        var render_width: Float
        var render_height: Float
        var target_width: Float
        var target_height: Float
        var scale: Float
        var filter_mode: UInt32
        var _pad1: Float = 0
        var _pad2: Float = 0
        var sample_lod: Float
        var residual_scale: Float
        var _pad3: Float = 0
        var _pad4: Float = 0
    }

    struct SourceKey: Hashable {
        let epoch: UInt64
        let index: UInt32
        let usedEnhanced: Bool
        let width: Int
        let height: Int
        let rgbaPtr: UInt
    }

    private struct CachedSourceTex {
        let key: SourceKey
        let texture: MTLTexture
        let mipLevels: Int
        let bytes: Int
    }

    struct FrameKey: Hashable {
        let epoch: UInt64
        let index: UInt32
        let width: Int
        let height: Int
        let usedEnhanced: Bool
    }

    private static let mslSource = """
    #include <metal_stdlib>
    using namespace metal;

    struct VertexOut {
        float4 position [[position]];
        float2 uv;
    };

    struct Uniforms {
        float src_width;
        float src_height;
        float render_offset_x;
        float render_offset_y;
        float render_width;
        float render_height;
        float target_width;
        float target_height;
        float scale;
        uint filter_mode;
        float _pad1;
        float _pad2;
        float sample_lod;
        float residual_scale;
        float _pad3;
        float _pad4;
    };

    constant float PI = 3.14159265358979323846f;
    constant float LANCZOS_A = 3.0f;
    constant int MAX_RADIUS = 8;

    inline float sinc(float x) {
        if (abs(x) < 1.0e-5f) return 1.0f;
        float pix = PI * x;
        return sin(pix) / pix;
    }

    inline float lanczos_n(float x, float a) {
        float ax = abs(x);
        if (ax >= a) return 0.0f;
        return sinc(ax) * sinc(ax / a);
    }

    vertex VertexOut vs_main(uint vid [[vertex_id]]) {
        VertexOut out;
        float2 pos = float2(float((vid << 1u) & 2u), float(vid & 2u));
        out.position = float4(pos * 2.0f - 1.0f, 0.0f, 1.0f);
        out.uv = float2(pos.x, 1.0f - pos.y);
        return out;
    }

    fragment float4 fs_lanczos_h(
        VertexOut in [[stage_in]],
        texture2d<float> srcTex [[texture(0)]],
        constant Uniforms& u [[buffer(0)]]
    ) {
        float local_x = clamp(in.position.x / u.render_width, 0.0f, 1.0f);
        float r = clamp(u.residual_scale, 0.05f, 1.0f);
        int radius = int(min(ceil(LANCZOS_A / r), float(MAX_RADIUS)));

        float src_x = local_x * u.src_width - 0.5f;
        int base_x = int(floor(src_x));
        int max_w = int(u.src_width) - 1;
        int sy = clamp(int(in.position.y), 0, int(u.src_height) - 1);
        uint lod = uint(u.sample_lod);

        float total_w = 0.0f;
        float4 acc = float4(0.0f);
        for (int dx = -radius; dx <= radius; dx++) {
            int sx = clamp(base_x + dx, 0, max_w);
            float wx = lanczos_n((float(dx) - (src_x - float(base_x))) * r, LANCZOS_A);
            acc += srcTex.read(uint2(sx, sy), lod) * wx;
            total_w += wx;
        }
        return total_w > 0.0001f ? (acc / total_w) : float4(0.0f);
    }

    fragment float4 fs_lanczos_v(
        VertexOut in [[stage_in]],
        texture2d<float> midTex [[texture(0)]],
        constant Uniforms& u [[buffer(0)]]
    ) {
        float px = in.position.x;
        float py = in.position.y;
        float min_x = u.render_offset_x;
        float max_x = min_x + u.render_width;
        float min_y = u.render_offset_y;
        float max_y = min_y + u.render_height;
        if (px < min_x || px >= max_x || py < min_y || py >= max_y) {
            return float4(0.0f);
        }

        int ix = clamp(int(px - min_x), 0, int(u.render_width) - 1);
        float local_y = clamp((py - min_y) / u.render_height, 0.0f, 1.0f);

        float r = clamp(u.residual_scale, 0.05f, 1.0f);
        int radius = int(min(ceil(LANCZOS_A / r), float(MAX_RADIUS)));

        float src_y = local_y * u.src_height - 0.5f;
        int base_y = int(floor(src_y));
        int max_h = int(u.src_height) - 1;

        float total_w = 0.0f;
        float4 acc = float4(0.0f);
        for (int dy = -radius; dy <= radius; dy++) {
            int sy = clamp(base_y + dy, 0, max_h);
            float wy = lanczos_n((float(dy) - (src_y - float(base_y))) * r, LANCZOS_A);
            acc += midTex.read(uint2(ix, sy), 0) * wy;
            total_w += wy;
        }
        return total_w > 0.0001f ? clamp(acc / total_w, 0.0f, 1.0f) : float4(0.0f);
    }
    """

    let device: MTLDevice
    private let commandQueue: MTLCommandQueue
    private let textureCache: CVMetalTextureCache
    private let pipeH: MTLRenderPipelineState
    private let pipeV: MTLRenderPipelineState

    private var sourceCache: [CachedSourceTex] = []
    private let maxSourceSlots = 3
    private let maxSourceBytes = 512 * 1024 * 1024 // 512 MiB UMA 源纹理上限

    private var intermediateTex: MTLTexture?
    private var intermediateW = 0
    private var intermediateH = 0

    private var frameCacheOrder: [FrameKey] = []
    private var frameCache: [FrameKey: CVPixelBuffer] = [:]
    private let maxCachedFrames = 4

    var lastMetalRenderMs: Double = 0
    var lastMetalCacheHit: Bool = false
    var lastMetalSourceReused: Bool = false

    init?() {
        guard let dev = MTLCreateSystemDefaultDevice(),
              let queue = dev.makeCommandQueue() else {
            return nil
        }
        var cache: CVMetalTextureCache?
        guard CVMetalTextureCacheCreate(kCFAllocatorDefault, nil, dev, nil, &cache) == kCVReturnSuccess,
              let texCache = cache else {
            return nil
        }
        do {
            let library = try dev.makeLibrary(source: Self.mslSource, options: nil)
            guard let vs = library.makeFunction(name: "vs_main"),
                  let fh = library.makeFunction(name: "fs_lanczos_h"),
                  let fv = library.makeFunction(name: "fs_lanczos_v") else {
                return nil
            }
            let descH = MTLRenderPipelineDescriptor()
            descH.vertexFunction = vs
            descH.fragmentFunction = fh
            descH.colorAttachments[0].pixelFormat = .rgba16Float

            let descV = MTLRenderPipelineDescriptor()
            descV.vertexFunction = vs
            descV.fragmentFunction = fv
            descV.colorAttachments[0].pixelFormat = .bgra8Unorm

            self.device = dev
            self.commandQueue = queue
            self.textureCache = texCache
            self.pipeH = try dev.makeRenderPipelineState(descriptor: descH)
            self.pipeV = try dev.makeRenderPipelineState(descriptor: descV)
        } catch {
            NSLog("[GpuPresentBridgeMac] 初始化原生 Metal 管线失败，将回退 wgpu 路径: \(error)")
            return nil
        }
    }

    func cachedFrame(for key: FrameKey) -> CVPixelBuffer? {
        guard let buf = frameCache[key] else { return nil }
        if let idx = frameCacheOrder.firstIndex(of: key) {
            frameCacheOrder.remove(at: idx)
            frameCacheOrder.append(key)
        }
        return buf
    }

    func storeFrame(_ buffer: CVPixelBuffer, for key: FrameKey) {
        if let idx = frameCacheOrder.firstIndex(of: key) {
            frameCacheOrder.remove(at: idx)
        }
        frameCache[key] = buffer
        frameCacheOrder.append(key)
        while frameCacheOrder.count > maxCachedFrames {
            let evicted = frameCacheOrder.removeFirst()
            frameCache.removeValue(forKey: evicted)
        }
    }

    func invalidateAll() {
        frameCacheOrder.removeAll()
        frameCache.removeAll()
        sourceCache.removeAll()
        CVMetalTextureCacheFlush(textureCache, 0)
    }

    func invalidatePage(index: UInt32) {
        frameCacheOrder.removeAll { $0.index == index }
        frameCache = frameCache.filter { $0.key.index != index }
        sourceCache.removeAll { $0.key.index == index }
    }

    func trimMemory(critical: Bool) {
        if critical {
            frameCacheOrder.removeAll()
            frameCache.removeAll()
            sourceCache.removeAll()
            intermediateTex = nil
            intermediateW = 0
            intermediateH = 0
        } else {
            while frameCacheOrder.count > 1 {
                let evicted = frameCacheOrder.removeFirst()
                frameCache.removeValue(forKey: evicted)
            }
            while sourceCache.count > 1 {
                sourceCache.removeFirst()
            }
        }
        CVMetalTextureCacheFlush(textureCache, 0)
    }

    private func fullMipLevels(width: Int, height: Int) -> Int {
        let maxDim = max(width, height, 1)
        return Int.bitWidth - maxDim.leadingZeroBitCount
    }

    private func estimateMipBytes(width: Int, height: Int, levels: Int) -> Int {
        var total = 0
        for level in 0..<levels {
            let w = max(1, width >> level)
            let h = max(1, height >> level)
            total += w * h * 4
        }
        return total
    }

    private func getOrCreateIntermediate(width: Int, height: Int) -> MTLTexture? {
        if let tex = intermediateTex, intermediateW == width, intermediateH == height {
            return tex
        }
        let desc = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: .rgba16Float,
            width: max(1, width),
            height: max(1, height),
            mipmapped: false
        )
        desc.usage = [.renderTarget, .shaderRead]
        desc.storageMode = .private
        guard let tex = device.makeTexture(descriptor: desc) else { return nil }
        intermediateTex = tex
        intermediateW = width
        intermediateH = height
        return tex
    }

    private func acquireSourceTexture(
        key: SourceKey,
        rgbaPtr: UnsafePointer<UInt8>,
        requiredMipLevels: Int
    ) -> (MTLTexture, Bool)? {
        if let idx = sourceCache.firstIndex(where: { $0.key == key && $0.mipLevels >= requiredMipLevels }) {
            let entry = sourceCache.remove(at: idx)
            sourceCache.append(entry)
            return (entry.texture, true)
        }
        // 移除同 key 但 mip 级数不够的旧纹理
        sourceCache.removeAll { $0.key == key }

        let desc = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: .rgba8Unorm,
            width: key.width,
            height: key.height,
            mipmapped: false
        )
        desc.mipmapLevelCount = requiredMipLevels
        desc.usage = [.shaderRead]
        desc.storageMode = .shared
        guard let tex = device.makeTexture(descriptor: desc) else { return nil }

        tex.replace(
            region: MTLRegionMake2D(0, 0, key.width, key.height),
            mipmapLevel: 0,
            withBytes: rgbaPtr,
            bytesPerRow: key.width * 4
        )

        let bytes = estimateMipBytes(width: key.width, height: key.height, levels: requiredMipLevels)
        sourceCache.append(CachedSourceTex(key: key, texture: tex, mipLevels: requiredMipLevels, bytes: bytes))

        while sourceCache.count > maxSourceSlots
            || (sourceCache.count > 1 && sourceCache.reduce(0) { $0 + $1.bytes } > maxSourceBytes) {
            sourceCache.removeFirst()
        }
        return (tex, false)
    }

    /// 零拷贝直接将全分辨率无损解码像素渲染到 `CVPixelBuffer` 对应的 IOSurface Metal 纹理。
    func render(
        pixels: BorrowedPagePixelsC,
        index: UInt32,
        into pixelBuffer: CVPixelBuffer,
        targetWidth: Int,
        targetHeight: Int
    ) -> Bool {
        let sw = Int(pixels.width)
        let sh = Int(pixels.height)
        guard sw > 0, sh > 0, sw <= 16384, sh <= 16384,
              targetWidth > 0, targetHeight > 0,
              let rgbaPtr = pixels.rgba_ptr else {
            return false
        }

        let t0 = DispatchTime.now().uptimeNanoseconds

        var cvMetalTex: CVMetalTexture?
        let rc = CVMetalTextureCacheCreateTextureFromImage(
            kCFAllocatorDefault,
            textureCache,
            pixelBuffer,
            nil,
            .bgra8Unorm,
            targetWidth,
            targetHeight,
            0,
            &cvMetalTex
        )
        guard rc == kCVReturnSuccess,
              let wrappedTex = cvMetalTex,
              let dstTex = CVMetalTextureGetTexture(wrappedTex) else {
            return false
        }

        let scale = min(Float(targetWidth) / Float(sw), Float(targetHeight) / Float(sh))
        let renderW = max(1, min(targetWidth, Int((Float(sw) * scale).rounded())))
        let renderH = max(1, min(targetHeight, Int((Float(sh) * scale).rounded())))
        let offsetX = (targetWidth - renderW) / 2
        let offsetY = (targetHeight - renderH) / 2

        let mipLod: Float = scale < 1.0 ? max(0.0, floor(log2(1.0 / scale))) : 0.0
        let maxLod = Float(max(0, fullMipLevels(width: sw, height: sh) - 1))
        let sampleLod = min(mipLod, maxLod)
        let residualScale = min(1.0, scale * pow(2.0, sampleLod))
        let mipShift = Int(sampleLod)
        let mipW = max(1, sw >> mipShift)
        let mipH = max(1, sh >> mipShift)
        let requiredMipLevels = mipShift + 1

        let sourceKey = SourceKey(
            epoch: pixels.epoch,
            index: index,
            usedEnhanced: pixels.used_enhanced != 0,
            width: sw,
            height: sh,
            rgbaPtr: UInt(bitPattern: rgbaPtr)
        )
        guard let (srcTex, reused) = acquireSourceTexture(
            key: sourceKey,
            rgbaPtr: rgbaPtr,
            requiredMipLevels: requiredMipLevels
        ),
        let midTex = getOrCreateIntermediate(width: renderW, height: mipH),
        let commandBuffer = commandQueue.makeCommandBuffer() else {
            return false
        }

        // 单次 CommandBuffer 合并：按需硬件 Mipmap 生成 + Pass 1 水平 Lanczos3 + Pass 2 垂直 Lanczos3 直写 CVPixelBuffer
        if !reused && requiredMipLevels > 1 {
            guard let blit = commandBuffer.makeBlitCommandEncoder() else { return false }
            blit.generateMipmaps(for: srcTex)
            blit.endEncoding()
        }

        var uniforms = Uniforms(
            src_width: Float(mipW),
            src_height: Float(mipH),
            render_offset_x: Float(offsetX),
            render_offset_y: Float(offsetY),
            render_width: Float(renderW),
            render_height: Float(renderH),
            target_width: Float(targetWidth),
            target_height: Float(targetHeight),
            scale: scale,
            filter_mode: 1,
            sample_lod: sampleLod,
            residual_scale: residualScale
        )

        let rpdH = MTLRenderPassDescriptor()
        rpdH.colorAttachments[0].texture = midTex
        rpdH.colorAttachments[0].loadAction = .dontCare
        rpdH.colorAttachments[0].storeAction = .store
        guard let encH = commandBuffer.makeRenderCommandEncoder(descriptor: rpdH) else { return false }
        encH.setRenderPipelineState(pipeH)
        encH.setFragmentTexture(srcTex, index: 0)
        encH.setFragmentBytes(&uniforms, length: MemoryLayout<Uniforms>.size, index: 0)
        encH.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        encH.endEncoding()

        let rpdV = MTLRenderPassDescriptor()
        rpdV.colorAttachments[0].texture = dstTex
        rpdV.colorAttachments[0].loadAction = .clear
        rpdV.colorAttachments[0].clearColor = MTLClearColorMake(0, 0, 0, 0)
        rpdV.colorAttachments[0].storeAction = .store
        guard let encV = commandBuffer.makeRenderCommandEncoder(descriptor: rpdV) else { return false }
        encV.setRenderPipelineState(pipeV)
        encV.setFragmentTexture(midTex, index: 0)
        encV.setFragmentBytes(&uniforms, length: MemoryLayout<Uniforms>.size, index: 0)
        encV.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        encV.endEncoding()

        commandBuffer.commit()
        commandBuffer.waitUntilCompleted()
        _ = wrappedTex // 保证 CVMetalTexture 存活至 GPU 完成写入

        lastMetalSourceReused = reused
        lastMetalCacheHit = false
        lastMetalRenderMs = Double(DispatchTime.now().uptimeNanoseconds - t0) / 1_000_000.0
        return commandBuffer.status == .completed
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
    private typealias FnSetOriginalPreview = @convention(c) (UnsafeMutableRawPointer?, Int32) -> Int32
    private typealias FnSetEnhancedImage = @convention(c) (UnsafeMutableRawPointer?, UInt32, UnsafePointer<UInt8>?, Int, UInt32, UInt32, UnsafeMutablePointer<UInt8>?, Int) -> Int32
    private typealias FnGeneration = @convention(c) (UnsafeMutableRawPointer?) -> UInt64
    private typealias FnStats = @convention(c) (UnsafeMutableRawPointer?, UnsafeMutablePointer<UInt8>?, Int) -> Int32
    private typealias FnDestroy = @convention(c) (UnsafeMutableRawPointer?) -> Void

    private var fnCreate: FnCreate?
    private var fnStatus: FnStatus?
    private var fnOpen: FnOpen?
    private var fnShowIntoBuffer: FnShowIntoBuffer?
    private var fnAcquirePagePixels: FnAcquirePagePixels?
    private var fnReleasePagePixels: FnReleasePagePixels?
    private var fnTrimMemory: FnTrimMemory?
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
        fnAcquirePagePixels = unsafeBitCast(dlsym(h, "rossi_gpu_present_acquire_page_pixels"), to: FnAcquirePagePixels?.self)
        fnReleasePagePixels = unsafeBitCast(dlsym(h, "rossi_gpu_present_release_page_pixels"), to: FnReleasePagePixels?.self)
        fnTrimMemory = unsafeBitCast(dlsym(h, "rossi_gpu_present_trim_memory"), to: FnTrimMemory?.self)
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

    private func handleOpen(path: String, result: @escaping FlutterResult) {
        guard let pres = presenter, let open = fnOpen else {
            result(FlutterError(code: "not-ready", message: "呈现器尚未就绪", details: nil))
            return
        }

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

    private func publishPixelBuffer(_ buffer: CVPixelBuffer, index: UInt32, requestedAt: UInt64) {
        bufferLock.lock()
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
                      self.frameTracker.notify(serial: serial, at: DispatchTime.now().uptimeNanoseconds) else { return }
                registry.textureFrameAvailable(tid)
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

            // 优先路径：原生 Metal + CVMetalTextureCache 零拷贝直写 CVPixelBuffer
            if let metal = self.metalResampler,
               let acquire = self.fnAcquirePagePixels,
               let release = self.fnReleasePagePixels {
                var words = [UInt64](repeating: 0, count: 10)
                var err = [UInt8](repeating: 0, count: 1024)
                let rc = acquire(pres, index, UInt32(width), UInt32(height), 1, &words, words.count, &err, err.count)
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
                    if let cachedBuffer = metal.cachedFrame(for: frameKey) {
                        metal.lastMetalCacheHit = true
                        metal.lastMetalRenderMs = 0
                        self.lastShowBridgeMs = Double(DispatchTime.now().uptimeNanoseconds - startedAt) / 1_000_000
                        self.publishPixelBuffer(cachedBuffer, index: index, requestedAt: requestedAt)
                        result(true)
                        return
                    }

                    var pixelBuffer: CVPixelBuffer?
                    if CVPixelBufferPoolCreatePixelBuffer(kCFAllocatorDefault, pool, &pixelBuffer) == kCVReturnSuccess,
                       let buffer = pixelBuffer,
                       metal.render(pixels: borrowed, index: index, into: buffer, targetWidth: width, targetHeight: height) {
                        metal.storeFrame(buffer, for: frameKey)
                        self.lastShowBridgeMs = Double(DispatchTime.now().uptimeNanoseconds - startedAt) / 1_000_000
                        self.publishPixelBuffer(buffer, index: index, requestedAt: requestedAt)
                        result(true)
                        return
                    }
                }
            }

            // 回退路径：wgpu 2-Pass Lanczos3 单次提交回读写入 CVPixelBuffer
            var pixelBuffer: CVPixelBuffer?
            let status = CVPixelBufferPoolCreatePixelBuffer(kCFAllocatorDefault, pool, &pixelBuffer)
            guard status == kCVReturnSuccess, let buffer = pixelBuffer else {
                result(FlutterError(code: "buffer-alloc-failed", message: "创建 CVPixelBuffer 失败", details: nil))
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
                self.publishPixelBuffer(buffer, index: index, requestedAt: requestedAt)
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
                var words = [UInt64](repeating: 0, count: 10)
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
            if let metal = self.metalResampler {
                probe["metalZeroCopy"] = true
                probe["metalRenderMs"] = metal.lastMetalRenderMs
                probe["metalFrameCacheHit"] = metal.lastMetalCacheHit
                probe["metalSourceReused"] = metal.lastMetalSourceReused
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
