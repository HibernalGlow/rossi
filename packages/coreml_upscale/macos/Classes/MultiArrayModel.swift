import Accelerate
import CoreML

// SDK 26.2（GitHub macOS runner 的 Xcode 26.3）里 `Float16` 类型存在，但没有 `Float16(_: Float)`
// 构造 —— CI 在 `Float16(value)` 这行稳定报 "argument passed to call that takes no arguments"，
// 而抬最低系统版本（12.0/15.0）与 `Swift.Float16` 限定都改不了它。
// 这里直接写 IEEE 754 half 位型（round-to-nearest-even，溢出饱和成 ±inf），
// 与 stdlib `Float16(v).bitPattern` 对拍过 250012 个样本（含 ±inf、次规格数、±70000 随机），0 处不一致。
@inline(__always) func rossiFloatToHalfBits(_ value: Float) -> UInt16 {
    let f = value.bitPattern
    let sign = UInt16((f >> 16) & 0x8000)
    let exp = Int32((f >> 23) & 0xFF) - 127 + 15
    let frac = f & 0x007F_FFFF
    if value.isNaN { return sign | 0x7E00 | UInt16((frac >> 13) & 0x01FF) }
    if exp <= 0 {
        if exp < -10 { return sign }
        let m = frac | 0x0080_0000
        let shift = UInt32(14 - exp)
        var half = m >> shift
        let roundBit = (m >> (shift - 1)) & 1
        let sticky = (m & ((1 << (shift - 1)) - 1)) != 0
        if roundBit == 1 && (sticky || (half & 1) == 1) { half += 1 }
        return sign | UInt16(half & 0x3FFF)
    }
    if exp >= 31 { return sign | 0x7C00 }
    var half = UInt32(exp << 10) | (frac >> 13)
    let roundBit = (frac >> 12) & 1
    let sticky = (frac & 0x0FFF) != 0
    if roundBit == 1 && (sticky || (half & 1) == 1) { half += 1 }
    return sign | UInt16(half & 0x7FFF)
}


// 读取侧同样不能依赖 stdlib 的 Float16 —— SDK 26.2 里它被标成 'Float16' is unavailable in macOS。
// 与 stdlib `Float(Float16(bitPattern:))` 穷举对拍 65536 个位型，0 处不一致（含次规格数、±inf、NaN）。
@inline(__always) func rossiHalfBitsToFloat(_ h: UInt16) -> Float {
    let sign = UInt32(h & 0x8000) << 16
    let exp = UInt32((h >> 10) & 0x1F)
    let frac = UInt32(h & 0x03FF)
    if exp == 0 {
        if frac == 0 { return Float(bitPattern: sign) }
        var e: UInt32 = 0
        var m = frac
        while (m & 0x0400) == 0 { m <<= 1; e += 1 }
        let normFrac = (m & 0x03FF) << 13
        let biased = 127 - 14 - e
        return Float(bitPattern: sign | (biased << 23) | normFrac)
    }
    if exp == 31 { return Float(bitPattern: sign | 0x7F800000 | (frac << 13)) }
    return Float(bitPattern: sign | ((exp + 112) << 23) | (frac << 13))
}

class MultiArrayModel: ImageProcessingModel {
    private let mlmodel: MLModel
    private let inputName: String
    private let outputName: String
    private let shape: [NSNumber]
    private let blockSize: Int
    private let shrinkSize: Int
    private let scale: Int
    private let outputCrop: Int
    private let inputBias: Float

    required init(model: MLModel, config: [String: Any]) {
        self.mlmodel = model
        self.inputName = (config["inputName"] as? String) ?? "input"
        self.outputName = (config["outputName"] as? String) ?? "output"
        self.blockSize = (config["blockSize"] as? Int) ?? 256
        self.shrinkSize = (config["shrinkSize"] as? Int) ?? 0
        self.scale = (config["scale"] as? Int) ?? 2
        self.outputCrop = (config["outputCrop"] as? Int) ?? 0
        self.inputBias = (config["inputBias"] as? NSNumber)?.floatValue ?? 0.00196078411
        if let customShape = config["shape"] as? [Int] {
            self.shape = customShape.map { NSNumber(value: $0) }
        } else {
            self.shape = [1, 3, NSNumber(value: blockSize), NSNumber(value: blockSize)]
        }
    }

    func process(_ image: CGImage) async throws -> CGImage {
        try await process(image, cancelled: { false })
    }

    // 阅读器换页时停止供块。让两个流排空，确保双缓冲、预测槽和借用的
    // 取消句柄都在返回前释放，不直接取消 detached 消费任务。
    func process(_ image: CGImage, cancelled: @escaping @Sendable () -> Bool) async throws -> CGImage {
        if cancelled() { throw CancellationError() }
        let width = image.width
        let height = image.height
        let outWidth = width * scale
        let outHeight = height * scale
        var input = Data(count: width * height * 4)
        try input.withUnsafeMutableBytes { (bytes: UnsafeMutableRawBufferPointer) in
            guard let context = CGContext(data: bytes.baseAddress, width: width, height: height,
                bitsPerComponent: 8, bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else {
                throw CoreMLUpscaleError.processingFailed("无法创建输入画布")
            }
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        }
        guard let output = NSMutableData(length: outWidth * outHeight * 4) else {
            throw CoreMLUpscaleError.processingFailed("无法创建输出画布")
        }
        try await processRGBA(input, width: width, height: height,
            output: UnsafeMutableRawBufferPointer(start: output.mutableBytes, count: output.length),
            cancelled: cancelled)
        let format = CGBitmapInfo.byteOrder32Big.rawValue | CGImageAlphaInfo.noneSkipLast.rawValue
        guard let provider = CGDataProvider(data: output as CFData),
              let result = CGImage(width: outWidth, height: outHeight, bitsPerComponent: 8,
                bitsPerPixel: 32, bytesPerRow: outWidth * 4, space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGBitmapInfo(rawValue: format), provider: provider, decode: nil,
                shouldInterpolate: true, intent: .defaultIntent) else {
            throw CoreMLUpscaleError.processingFailed("无法创建输出图像")
        }
        return result
    }

    // 调用方持有互不重叠的输入和输出直至返回。只写 RGB，保留第四通道给宿主。
    // 取消后仍排空两个流，确保生产任务不再访问借用的输入。
    func processRGBA(_ input: Data, width: Int, height: Int, output: UnsafeMutableRawBufferPointer,
                     cancelled: @escaping @Sendable () -> Bool) async throws {
        if cancelled() { throw CancellationError() }
        guard width > 0, height > 0, scale > 0, shrinkSize >= 0, shrinkSize < blockSize / 2,
              outputCrop >= 0, shape.map({ $0.intValue }) == [1, 3, blockSize, blockSize],
              input.count / 4 / width >= height, output.count / 4 / width / scale / scale >= height,
              let destination = output.baseAddress?.assumingMemoryBound(to: UInt8.self) else {
            throw CoreMLUpscaleError.invalidInput("RGBA 尺寸或缓冲区不匹配")
        }
        let inputType = mlmodel.modelDescription.inputDescriptionsByName[inputName]?
            .multiArrayConstraint?.dataType ?? .float32
        guard inputType == .float32 || inputType == .float16 else {
            throw CoreMLUpscaleError.processingFailed(
                "输入张量既不是 float32 也不是 float16，无法按 NCHW 逐块拼接"
            )
        }
        let channels = 4
        let contentBlockSize = self.blockSize - shrinkSize * 2
        let outScale = scale
        let paddedWidth = ((width + contentBlockSize - 1) / contentBlockSize) * contentBlockSize
        let paddedHeight = ((height + contentBlockSize - 1) / contentBlockSize) * contentBlockSize
        let outWidth = width * outScale
        let outHeight = height * outScale
        let outBlockSize = contentBlockSize * outScale

        // set up pool of buffers
        // 输入准备与预测只需双缓冲，不按 CPU 核数预分配。
        let poolSize = 2
        let blockAndShrink = contentBlockSize + 2 * shrinkSize
        var bufferPool: [MLMultiArray] = (0..<poolSize).compactMap { _ in
            try? MLMultiArray(shape: shape, dataType: inputType)
        }
        guard bufferPool.count == poolSize else {
            throw CoreMLUpscaleError.processingFailed(
                "无法分配 \(poolSize) 个 \(blockAndShrink)×\(blockAndShrink) 输入张量（内存不足）"
            )
        }
        let bufferSemaphore = DispatchSemaphore(value: poolSize)
        let bufferPoolLock = NSLock()

        func getBuffer() -> MLMultiArray {
            bufferSemaphore.wait()
            bufferPoolLock.lock()
            let buffer = bufferPool.removeLast()
            bufferPoolLock.unlock()
            return buffer
        }

        func returnBuffer(_ buffer: MLMultiArray) {
            bufferPoolLock.lock()
            bufferPool.append(buffer)
            bufferPoolLock.unlock()
            bufferSemaphore.signal()
        }

        // 只预计算两轴的镜像下标和 256 项归一化表，按块填充双缓冲张量。
        let xs = Self.reflectedOffsets(width, paddedWidth, shrinkSize, 4)
        let ys = Self.reflectedOffsets(height, paddedHeight, shrinkSize, width * 4)
        let normalized = Self.normalization(inputBias)

        // calculate image block rects over the padded canvas
        let rects = calculateRects(width: paddedWidth, height: paddedHeight, blockSize: contentBlockSize)

        /// 坏块必须能报出**位置**，否则用户只知道「这张图失败了」，
        /// 分不清是模型问题、内存问题还是某一块的数值翻车。
        func blockLabel(_ index: Int) -> String {
            let rect = rects[index]
            return "第 \(index) 块 (x=\(Int(rect.origin.x)) y=\(Int(rect.origin.y)) 边长 \(Int(rect.width)))"
        }

        // feed expanded image data into blocks of MLMultiArrays
        let multiArrayStream = AsyncStream<(Int, MLMultiArray)> { continuation in

            Task.detached {
                for (i, rect) in rects.enumerated() {
                    let x = Int(rect.origin.x)
                    let y = Int(rect.origin.y)
                    let multi = getBuffer()
                    if cancelled() {
                        returnBuffer(multi)
                        break
                    }
                    let floatPtr = multi.dataPointer.assumingMemoryBound(to: Float32.self)
                    let halfPtr = multi.dataPointer.assumingMemoryBound(to: UInt16.self)
                    let inChannelStride = multi.strides[1].intValue
                    let inRowStride = multi.strides[2].intValue
                    input.withUnsafeBytes { (bytes: UnsafeRawBufferPointer) in
                        let rgba = bytes.baseAddress!.assumingMemoryBound(to: UInt8.self)
                        for row in 0..<blockAndShrink {
                            let source = rgba.advanced(by: ys[y + row])
                            for col in 0..<blockAndShrink {
                                let pixel = source.advanced(by: xs[x + col])
                                let base = row * inRowStride + col
                                for channel in 0..<3 {
                                    let value = normalized[Int(pixel[channel])]
                                    let target = base + inChannelStride * channel
                                    if inputType == .float16 {
                                        halfPtr[target] = rossiFloatToHalfBits(value)
                                    } else {
                                        floatPtr[target] = value
                                    }
                                }
                            }
                        }
                    }
                    continuation.yield((i, multi))
                }
                continuation.finish()
            }
        }

        // 限制尚未拼接的预测输出，4× 每块很大，不能无限积压张量。
        let predictionSlots = PredictionSlots()

        // feed image block arrays into the model
        // 三元组的第三项是「这块为什么坏了」，只带第一条原因就够，坏块一旦确立整图作废。
        let predictionStream = AsyncStream<(Int, MLMultiArray?, String?)> { [inputName, outputName] continuation in
            Task.detached {
                for await (i, multi) in multiArrayStream {
                    if cancelled() {
                        returnBuffer(multi)
                        continue
                    }
                    await predictionSlots.acquire()
                    // 失败不能把输入张量冒充输出，否则 2x/4x 拼接会越界。
                    var prediction: MLMultiArray?
                    var failure: String?
                    do {
                        prediction = try self.mlmodel.prediction(
                            inputName: inputName,
                            outputName: outputName,
                            input: multi
                        )
                        if prediction == nil {
                            failure = "输出特征里没有 \(outputName) 这个张量"
                        }
                    } catch {
                        failure = "\(error)"
                    }
                    continuation.yield((i, prediction, failure.map { "\(blockLabel(i)) 推理失败：\($0)" }))
                    returnBuffer(multi)
                }
                continuation.finish()
            }
        }

        // 顺序消费预测，直接逐行写入 RGBA；避免整块复制、每块/通道分配
        // 多个临时数组，以及任务组并发修改 Swift Array 的数据竞争。
        var multiplied = [Float32](repeating: 0, count: outBlockSize)
        var clipped = [Float32](repeating: 0, count: outBlockSize)
        var multiplier: Float32 = 255
        var minimum: Float32 = 0
        var maximum: Float32 = 255
        var failed = false
        var firstFailure: String?
        var received = 0
        for await (i, output, message) in predictionStream {
            received += 1
            guard let prediction = output else {
                firstFailure = firstFailure ?? (message ?? "\(blockLabel(i)) 没有输出张量")
                failed = true
                await predictionSlots.release()
                continue
            }
            guard prediction.dataType == .float32 || prediction.dataType == .float16 else {
                firstFailure = firstFailure ??
                    "\(blockLabel(i)) 输出张量类型不是 float32/float16，无法按 NCHW 逐行拼接"
                failed = true
                await predictionSlots.release()
                continue
            }
            let shape = prediction.shape.map { $0.intValue }
            let strides = prediction.strides.map { $0.intValue }
            // 存储字节数要趁读之前取：它是容量判据的唯一可信上界，见
            // `blockLayoutRejection` 里为什么不能用 `count`。
            var storageBytes: Int?
            if #available(macOS 12.3, iOS 15.4, *) {
                var bytes = 0
                prediction.withUnsafeBytes { bytes = $0.count }
                storageBytes = bytes
            }
            if let rejection = Self.blockLayoutRejection(
                shape: shape,
                strides: strides,
                storageBytes: storageBytes,
                // 上面已限定类型只能是 float32/float16；这里判 float32 而不是 float16，
                // 免得给 iOS 15 的 `.float16` 可用性报错再添一条。
                bytesPerElement: prediction.dataType == .float32 ? 4 : 2,
                outBlockSize: outBlockSize,
                outputCrop: outputCrop
            ) {
                firstFailure = firstFailure ?? "\(blockLabel(i)) \(rejection)"
                failed = true
                await predictionSlots.release()
                continue
            }
            let rect = rects[i]
            let originX = Int(rect.origin.x) * outScale
            let originY = Int(rect.origin.y) * outScale
            let data = prediction.dataPointer.assumingMemoryBound(to: Float32.self)
            let halfData = prediction.dataPointer.assumingMemoryBound(to: UInt16.self)
            let channelStride = strides[1]
            let rowStride = strides[2]
            let pixelStride = strides[3]
            // 右下边缘只写原图范围，省去补边画布和整页裁切复制。
            let columns = min(outBlockSize, outWidth - originX)
            let rows = min(outBlockSize, outHeight - originY)
            for channel in 0..<3 {
                for y in 0..<rows {
                    let sourceOffset = channel * channelStride + (y + outputCrop) * rowStride + outputCrop * pixelStride
                    let source = data.advanced(by: sourceOffset)
                    let target = destination.advanced(by:
                        ((originY + y) * outWidth + originX) * channels + channel)
                    if prediction.dataType == .float16 {
                        for x in 0..<columns {
                            multiplied[x] = rossiHalfBitsToFloat(halfData[sourceOffset + x * pixelStride]) * multiplier
                        }
                    } else {
                        vDSP_vsmul(source, vDSP_Stride(pixelStride), &multiplier,
                                   &multiplied, 1, vDSP_Length(columns))
                    }
                    // 平方和只用于判 NaN/Inf：正常块的值域是 0…255 的几千项平方和，
                    // 远不到浮点上限，所以结果一旦非有限，就是这一行真的坏了。
                    // 不做这步的话 NaN 会被 vclip/vfixu8 静默变成 0，坏块以纯黑的样子
                    // 「成功」落盘，再被超分缓存永久复用。
                    var energy: Float32 = 0
                    vDSP_svesq(&multiplied, 1, &energy, vDSP_Length(columns))
                    if !energy.isFinite {
                        failed = true
                        firstFailure = firstFailure ??
                            "\(blockLabel(i)) 通道 \(channel) 行 \(y) 出现 NaN/Inf，判定为坏块"
                    }
                    vDSP_vclip(&multiplied, 1, &minimum, &maximum,
                               &clipped, 1, vDSP_Length(columns))
                    vDSP_vfixu8(&clipped, 1, target, vDSP_Stride(channels),
                                vDSP_Length(columns))
                }
            }
            await predictionSlots.release()
        }
        if cancelled() { throw CancellationError() }
        // 缺块不报错的话，缺的那几块会以纯黑留在零初始化的画布上出图。
        if !failed && received != rects.count {
            failed = true
            firstFailure = "只收到 \(received)/\(rects.count) 个分块输出，缺的块会留成黑块，判定失败"
        }
        if failed {
            throw CoreMLUpscaleError.processingFailed(firstFailure ?? "分块拼接失败")
        }
    }

    private static func reflectedOffsets(_ length: Int, _ padded: Int, _ border: Int, _ stride: Int) -> [Int] {
        let period = max(1, 2 * (length - 1))
        return (0..<(padded + 2 * border)).map { i in
            let offset = abs(i - border) % period
            return min(offset, period - offset) * stride
        }
    }

    private static func normalization(_ bias: Float) -> [Float] {
        let values = (0...255).map { UInt8($0) }
        var floats = [Float](repeating: 0, count: 256)
        var normalized = [Float](repeating: 0, count: 256)
        var scale: Float = 1 / 255
        var eta = bias
        vDSP_vfltu8(values, 1, &floats, 1, 256)
        vDSP_vsmsa(&floats, 1, &scale, &eta, &normalized, 1, 256)

        return normalized
    }

    /// 拼接前的输出张量布局校验：`nil` = 可以按 NCHW 逐行读，否则是拒绝原因。
    ///
    /// 容量判据必须用**真实存储字节数**，不能用 `count`：`count` 是逻辑元素数
    /// （shape 乘积，头文件里写死的定义），而 CoreML 给输出行做 64 字节对齐分配，
    /// 行尾 padding 让存储大于 count —— 实测 RealCUGAN 2× 的 float32 输出
    /// shape [1,3,312,312]、strides 299520/99840/320/1、count 292032，存储却有
    /// 299520 个元素。拿 count 当上界，每一块都会被误判成「越界拼接」。
    ///
    /// `storageBytes` 为 nil（macOS 12.3 / iOS 15.4 以下没有 `withUnsafeBytes`）时，
    /// 只校验形状与 strides 顺序 —— 那两条保证每个取样点都落在 shape 之内，
    /// 但「存储够不够」这层就测不了了。
    static func blockLayoutRejection(
        shape: [Int],
        strides: [Int],
        storageBytes: Int?,
        bytesPerElement: Int,
        outBlockSize: Int,
        outputCrop: Int
    ) -> String? {
        guard shape.count == 4, strides.count == 4 else {
            return "输出张量不是 4 维 NCHW（shape \(shape)）"
        }
        guard shape[1] >= 3,
              shape[2] >= outBlockSize + 2 * outputCrop,
              shape[3] >= outBlockSize + 2 * outputCrop else {
            return "输出张量形状 \(shape) 不符合 \(outBlockSize)×\(outBlockSize) 拼接要求"
        }
        let channelStride = strides[1]
        let rowStride = strides[2]
        let pixelStride = strides[3]
        // strides 是拼接读地址的唯一依据。除了全为正，还得是 NCHW 行主序：
        // 只有单调递减的 strides 配 NCHW 下标，取样点才都落在 shape 之内。
        guard channelStride > rowStride, rowStride > pixelStride, pixelStride > 0 else {
            return "输出 strides（\(channelStride)/\(rowStride)/\(pixelStride)）不是 NCHW 行主序"
        }
        let requiredElements =
            2 * channelStride
            + (outBlockSize - 1 + outputCrop) * rowStride
            + (outputCrop + outBlockSize - 1) * pixelStride
            + 1
        if let storageBytes, storageBytes < requiredElements * bytesPerElement {
            return "输出存储只有 \(storageBytes) 字节，按 strides 需要 \(requiredElements * bytesPerElement)，拒绝越界拼接"
        }
        return nil
    }

    // calculate the rects for the image blocks
    private func calculateRects(width: Int, height: Int, blockSize: Int) -> [CGRect] {
        var rects: [CGRect] = []
        let numW = width / blockSize
        let numH = height / blockSize

        // With padded dimensions this always produces a regular non-overlapping grid.
        for i in 0..<numW {
            for j in 0..<numH {
                rects.append(CGRect(x: i * blockSize, y: j * blockSize, width: blockSize, height: blockSize))
            }
        }
        return rects
    }
}

private class MLInput: MLFeatureProvider {
    var input: MLMultiArray
    var featureNames: Set<String>

    func featureValue(for featureName: String) -> MLFeatureValue? {
        MLFeatureValue(multiArray: input)
    }

    init(name: String, input: MLMultiArray) {
        self.input = input
        self.featureNames = [name]
    }
}

private extension MLModel {
    func prediction(inputName: String, outputName: String, input: MLMultiArray) throws -> MLMultiArray? {
        let inputProvider = MLInput(name: inputName, input: input)
        let outFeatures = try self.prediction(from: inputProvider)
        return outFeatures.featureValue(for: outputName)?.multiArrayValue
    }
}

/// 推理可领先拼接最多两块，挂起生产任务而不阻塞 Swift 协作线程。
private actor PredictionSlots {
    private var available = 2
    private var waiting: [CheckedContinuation<Void, Never>] = []

    func acquire() async {
        if available > 0 {
            available -= 1
        } else {
            await withCheckedContinuation { waiting.append($0) }
        }
    }

    func release() {
        if waiting.isEmpty {
            available += 1
        } else {
            waiting.removeFirst().resume()
        }
    }
}
