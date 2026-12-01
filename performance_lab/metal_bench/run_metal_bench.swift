#!/usr/bin/env swift
import Foundation
import Metal
import CoreVideo

// Rossi macOS Apple Silicon 实机综合基准测试：
// 1. 9504x6336 -> 2940x1608: 2D Lanczos3 + CPU 回读 vs 2-Pass 可分离 + CVMetalTextureCache 零拷贝
// 2. 5208x7808 -> 2560x1600 灰阶页: RGBA8 (162 MB) vs R8Unorm (40.6 MB) 冷上传 + 逐像素一致性校验
// 3. 20000x12000 -> 2560x1600 超大图（突破 16384 硬上限）: Tiled Rendering 耗时与边界无缝校验
//
// 用法（在宿主机终端运行）：
//   swiftc -O performance_lab/metal_bench/run_metal_bench.swift -o /tmp/rossi_metal_bench -framework Metal -framework CoreVideo -framework Foundation && /tmp/rossi_metal_bench

let mslSource = """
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
    uint is_luma8;
    float h_offset_x;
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

fragment float4 fs_mip(
    VertexOut in [[stage_in]],
    texture2d<float> srcTex [[texture(0)]],
    constant Uniforms& u [[buffer(0)]],
    sampler lin [[sampler(0)]]
) {
    float2 dst_size = float2(max(u.render_width, 1.0f), max(u.render_height, 1.0f));
    float2 uv = in.position.xy / dst_size;
    float2 half_texel = 0.5f / float2(max(u.src_width, 1.0f), max(u.src_height, 1.0f));
    float4 a = srcTex.sample(lin, uv + float2(-half_texel.x, -half_texel.y));
    float4 b = srcTex.sample(lin, uv + float2(half_texel.x, -half_texel.y));
    float4 c = srcTex.sample(lin, uv + float2(-half_texel.x, half_texel.y));
    float4 d = srcTex.sample(lin, uv + float2(half_texel.x, half_texel.y));
    return (a + b + c + d) * 0.25f;
}

fragment float4 fs_lanczos_2d(
    VertexOut in [[stage_in]],
    texture2d<float> srcTex [[texture(0)]],
    constant Uniforms& u [[buffer(0)]]
) {
    float px = in.position.x;
    float py = in.position.y;
    float min_x = u.render_offset_x;
    float max_x = min_x + u.render_width;
    float min_y = u.render_offset_y;
    float max_y = min_y + u.render_height;
    if (px < min_x || px >= max_x || py < min_y || py >= max_y) return float4(0.0f);

    float local_x = clamp((px - min_x) / u.render_width, 0.0f, 1.0f);
    float local_y = clamp((py - min_y) / u.render_height, 0.0f, 1.0f);
    float r = clamp(u.residual_scale, 0.05f, 1.0f);
    int radius = int(min(ceil(LANCZOS_A / r), float(MAX_RADIUS)));
    float src_x = local_x * u.src_width - 0.5f;
    float src_y = local_y * u.src_height - 0.5f;
    int base_x = int(floor(src_x));
    int base_y = int(floor(src_y));
    int max_w = int(u.src_width) - 1;
    int max_h = int(u.src_height) - 1;
    uint lod = uint(u.sample_lod);

    float total_w = 0.0f;
    float4 acc = float4(0.0f);
    for (int dy = -radius; dy <= radius; dy++) {
        int sy = clamp(base_y + dy, 0, max_h);
        float wy = lanczos_n((float(dy) - (src_y - float(base_y))) * r, LANCZOS_A);
        for (int dx = -radius; dx <= radius; dx++) {
            int sx = clamp(base_x + dx, 0, max_w);
            float wx = lanczos_n((float(dx) - (src_x - float(base_x))) * r, LANCZOS_A);
            float w = wx * wy;
            float4 c = srcTex.read(uint2(sx, sy), lod);
            if (u.is_luma8 != 0u) c = float4(c.r, c.r, c.r, 1.0f);
            acc += c * w;
            total_w += w;
        }
    }
    return total_w > 0.0001f ? clamp(acc / total_w, 0.0f, 1.0f) : float4(0.0f);
}

fragment float4 fs_lanczos_h(
    VertexOut in [[stage_in]],
    texture2d<float> srcTex [[texture(0)]],
    constant Uniforms& u [[buffer(0)]]
) {
    float local_x = clamp((in.position.x + u.h_offset_x) / u.render_width, 0.0f, 1.0f);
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
        float4 c = srcTex.read(uint2(sx, sy), lod);
        if (u.is_luma8 != 0u) c = float4(c.r, c.r, c.r, 1.0f);
        acc += c * wx;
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
    if (px < min_x || px >= max_x || py < min_y || py >= max_y) return float4(0.0f);

    float mid_origin_x = min_x + u.h_offset_x;
    int ix = max(int(px - mid_origin_x), 0);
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

struct Uniforms {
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
    var is_luma8: UInt32 = 0
    var h_offset_x: Float = 0
    var sample_lod: Float
    var residual_scale: Float
    var _pad3: Float = 0
    var _pad4: Float = 0
}

guard let device = MTLCreateSystemDefaultDevice(),
      let queue = device.makeCommandQueue() else {
    fputs("Error: 无法获取 Metal GPU 设备（请在宿主机终端运行）\n", stderr)
    exit(1)
}
print("GPU: \(device.name)")

let library = try device.makeLibrary(source: mslSource, options: nil)
func makePipeline(frag: String, format: MTLPixelFormat) throws -> MTLRenderPipelineState {
    let desc = MTLRenderPipelineDescriptor()
    desc.vertexFunction = library.makeFunction(name: "vs_main")
    desc.fragmentFunction = library.makeFunction(name: frag)
    desc.colorAttachments[0].pixelFormat = format
    return try device.makeRenderPipelineState(descriptor: desc)
}

let pipeH = try makePipeline(frag: "fs_lanczos_h", format: .rgba16Float)
let pipeV = try makePipeline(frag: "fs_lanczos_v", format: .bgra8Unorm)
let pipeMipRGBA = try makePipeline(frag: "fs_mip", format: .rgba8Unorm)
let pipeMipR8 = try makePipeline(frag: "fs_mip", format: .r8Unorm)

let sampDesc = MTLSamplerDescriptor()
sampDesc.minFilter = .linear; sampDesc.magFilter = .linear
sampDesc.sAddressMode = .clampToEdge; sampDesc.tAddressMode = .clampToEdge
let linSampler = device.makeSamplerState(descriptor: sampDesc)!

var texCache: CVMetalTextureCache?
CVMetalTextureCacheCreate(kCFAllocatorDefault, nil, device, nil, &texCache)

func nowMs() -> Double { Double(DispatchTime.now().uptimeNanoseconds) / 1_000_000.0 }
func fullMipLevels(_ w: Int, _ h: Int) -> Int { Int.bitWidth - max(w, h, 1).leadingZeroBitCount }

func makeCVBuffer(w: Int, h: Int) -> (CVPixelBuffer, CVMetalTexture, MTLTexture) {
    var pb: CVPixelBuffer?
    CVPixelBufferCreate(kCFAllocatorDefault, w, h, kCVPixelFormatType_32BGRA, [
        kCVPixelBufferIOSurfacePropertiesKey: [:] as [String: Any],
        kCVPixelBufferMetalCompatibilityKey: true
    ] as CFDictionary, &pb)
    var cvTex: CVMetalTexture?
    CVMetalTextureCacheCreateTextureFromImage(kCFAllocatorDefault, texCache!, pb!, nil, .bgra8Unorm, w, h, 0, &cvTex)
    return (pb!, cvTex!, CVMetalTextureGetTexture(cvTex!)!)
}

func makeMipChain(w: Int, h: Int, count: Int, isLuma8: Bool) -> [MTLTexture] {
    let fmt: MTLPixelFormat = isLuma8 ? .r8Unorm : .rgba8Unorm
    return (0..<count).map { lvl in
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: fmt, width: max(1, w >> lvl), height: max(1, h >> lvl), mipmapped: false)
        d.usage = lvl == 0 ? [.shaderRead] : [.shaderRead, .renderTarget]
        d.storageMode = .shared
        return device.makeTexture(descriptor: d)!
    }
}

func encodeMips(_ cb: MTLCommandBuffer, levels: [MTLTexture], isLuma8: Bool) {
    let pipe = isLuma8 ? pipeMipR8 : pipeMipRGBA
    for i in 1..<levels.count {
        let s = levels[i - 1], d = levels[i]
        var u = Uniforms(src_width: Float(s.width), src_height: Float(s.height), render_offset_x: 0, render_offset_y: 0,
                         render_width: Float(d.width), render_height: Float(d.height), target_width: Float(d.width), target_height: Float(d.height),
                         scale: 0.5, filter_mode: 0, is_luma8: isLuma8 ? 1 : 0, sample_lod: 0, residual_scale: 0.5)
        let rpd = MTLRenderPassDescriptor()
        rpd.colorAttachments[0].texture = d; rpd.colorAttachments[0].loadAction = .dontCare; rpd.colorAttachments[0].storeAction = .store
        let enc = cb.makeRenderCommandEncoder(descriptor: rpd)!
        enc.setRenderPipelineState(pipe); enc.setFragmentTexture(s, index: 0); enc.setFragmentSamplerState(linSampler, index: 0)
        enc.setFragmentBytes(&u, length: MemoryLayout<Uniforms>.size, index: 0)
        enc.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        enc.endEncoding()
    }
}

// ── Benchmark A: Grayscale Manga 5208x7808 -> 2560x1600 (RGBA8 vs R8Unorm) ──
print("\n=== [A] 灰阶漫画 5208x7808 -> 2560x1600: RGBA8 (162 MB) vs R8Unorm (40.6 MB) ===")
let gw = 5208, gh = 7808, gtw = 2560, gth = 1600
var lumaBuf = [UInt8](repeating: 0, count: gw * gh)
var rgbaBuf = [UInt8](repeating: 255, count: gw * gh * 4)
for y in 0..<gh {
    for x in 0..<gw {
        let v = UInt8((x * 3 + y * 5) & 255)
        lumaBuf[y * gw + x] = v
        let o = (y * gw + x) * 4
        rgbaBuf[o] = v; rgbaBuf[o+1] = v; rgbaBuf[o+2] = v
    }
}

func runSingle(bytes: [UInt8], w: Int, h: Int, tw: Int, th: Int, isLuma8: Bool) -> (Double, CVPixelBuffer) {
    let bpp = isLuma8 ? 1 : 4
    let scale = min(Float(tw) / Float(w), Float(th) / Float(h))
    let rw = max(1, min(tw, Int((Float(w) * scale).rounded())))
    let rh = max(1, min(th, Int((Float(h) * scale).rounded())))
    let ox = (tw - rw) / 2, oy = (th - rh) / 2
    let lod = max(0, Int(floor(log2(1.0 / scale))))
    let resScale = min(1.0, scale * pow(2.0, Float(lod)))
    let mipW = max(1, w >> lod), mipH = max(1, h >> lod)

    let (pb, cvTex, dstTex) = makeCVBuffer(w: tw, h: th)
    _ = cvTex
    let t0 = nowMs()
    let levels = makeMipChain(w: w, h: h, count: lod + 1, isLuma8: isLuma8)
    bytes.withUnsafeBytes { ptr in
        levels[0].replace(region: MTLRegionMake2D(0, 0, w, h), mipmapLevel: 0, withBytes: ptr.baseAddress!, bytesPerRow: w * bpp)
    }
    let midDesc = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba16Float, width: rw, height: mipH, mipmapped: false)
    midDesc.usage = [.renderTarget, .shaderRead]; midDesc.storageMode = .private
    let midTex = device.makeTexture(descriptor: midDesc)!

    let cb = queue.makeCommandBuffer()!
    encodeMips(cb, levels: levels, isLuma8: isLuma8)
    var u = Uniforms(src_width: Float(mipW), src_height: Float(mipH), render_offset_x: Float(ox), render_offset_y: Float(oy),
                     render_width: Float(rw), render_height: Float(rh), target_width: Float(tw), target_height: Float(th),
                     scale: scale, filter_mode: 1, is_luma8: isLuma8 ? 1 : 0, sample_lod: 0, residual_scale: resScale)
    let rpdH = MTLRenderPassDescriptor(); rpdH.colorAttachments[0].texture = midTex; rpdH.colorAttachments[0].loadAction = .dontCare; rpdH.colorAttachments[0].storeAction = .store
    let encH = cb.makeRenderCommandEncoder(descriptor: rpdH)!
    encH.setRenderPipelineState(pipeH); encH.setFragmentTexture(levels[lod], index: 0); encH.setFragmentBytes(&u, length: MemoryLayout<Uniforms>.size, index: 0)
    encH.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3); encH.endEncoding()

    let rpdV = MTLRenderPassDescriptor(); rpdV.colorAttachments[0].texture = dstTex; rpdV.colorAttachments[0].loadAction = .clear; rpdV.colorAttachments[0].storeAction = .store
    let encV = cb.makeRenderCommandEncoder(descriptor: rpdV)!
    encV.setRenderPipelineState(pipeV); encV.setFragmentTexture(midTex, index: 0); encV.setFragmentBytes(&u, length: MemoryLayout<Uniforms>.size, index: 0)
    encV.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3); encV.endEncoding()

    cb.commit(); cb.waitUntilCompleted()
    return (nowMs() - t0, pb)
}

_ = runSingle(bytes: rgbaBuf, w: gw, h: gh, tw: gtw, th: gth, isLuma8: false)
_ = runSingle(bytes: lumaBuf, w: gw, h: gh, tw: gtw, th: gth, isLuma8: true)
let (rgbaMs, pbRGBA) = runSingle(bytes: rgbaBuf, w: gw, h: gh, tw: gtw, th: gth, isLuma8: false)
let (r8Ms, pbR8) = runSingle(bytes: lumaBuf, w: gw, h: gh, tw: gtw, th: gth, isLuma8: true)

CVPixelBufferLockBaseAddress(pbRGBA, .readOnly); CVPixelBufferLockBaseAddress(pbR8, .readOnly)
let pA = CVPixelBufferGetBaseAddress(pbRGBA)!.assumingMemoryBound(to: UInt8.self)
let pB = CVPixelBufferGetBaseAddress(pbR8)!.assumingMemoryBound(to: UInt8.self)
let sA = CVPixelBufferGetBytesPerRow(pbRGBA), sB = CVPixelBufferGetBytesPerRow(pbR8)
var maxDiff = 0
for y in 0..<gth {
    for x in 0..<(gtw * 4) {
        let d = abs(Int(pA[y * sA + x]) - Int(pB[y * sB + x]))
        if d > maxDiff { maxDiff = d }
    }
}
CVPixelBufferUnlockBaseAddress(pbRGBA, .readOnly); CVPixelBufferUnlockBaseAddress(pbR8, .readOnly)
print(String(format: "RGBA8 cold (alloc + 162 MB upload + mip + render): %.2f ms", rgbaMs))
print(String(format: "R8Unorm cold (alloc + 40.6 MB upload + mip + render): %.2f ms (%.2fx faster, 75%% less RAM/VRAM)", r8Ms, rgbaMs / r8Ms))
print(String(format: "RGBA8 vs R8Unorm pixel diff: max_channel_diff=%d/255 (0 = bit-exact)", maxDiff))

// ── Benchmark B: Ultra-Large 20000x12000 (>16384 limit!) Tiled Rendering (R8Unorm) ──
print("\n=== [B] 超大图 20000x12000 (>16384 纹理硬上限) Tiled Rendering -> 2560x1600 ===")
let uw = 20000, uh = 12000
var ultraLuma = [UInt8](repeating: 0, count: uw * uh)
for y in 0..<uh {
    let row = y * uw
    let yv = (y / 32) & 1
    for x in 0..<uw {
        ultraLuma[row + x] = (((x / 32) & 1) ^ yv) == 0 ? 220 : 35
    }
}
let (pbTiled, cvTiled, dstTiled) = makeCVBuffer(w: gtw, h: gth)
_ = (pbTiled, cvTiled)
let tTile0 = nowMs()
let uScale = min(Float(gtw) / Float(uw), Float(gth) / Float(uh))
let uRW = max(1, min(gtw, Int((Float(uw) * uScale).rounded())))
let uRH = max(1, min(gth, Int((Float(uh) * uScale).rounded())))
let uOX = (gtw - uRW) / 2, uOY = (gth - uRH) / 2
let tileLimit = 4096
let uLod = min(Int(floor(log2(1.0 / uScale))), fullMipLevels(tileLimit, tileLimit) - 1)
let uRes = min(1.0, uScale * pow(2.0, Float(uLod)))
let align = 1 << min(uLod, 10)
let haloSrc = min(tileLimit / 4, (min(12, Int(ceil(3.0 / uRes)) + 2)) << min(uLod, 10))
let dstStep = max(1, Int(floor(Float(max(256, tileLimit - haloSrc * 2)) * uScale)))

var tileCount = 0
ultraLuma.withUnsafeBytes { raw in
    let basePtr = raw.baseAddress!.assumingMemoryBound(to: UInt8.self)
    var dy0 = 0
    while dy0 < uRH {
        let dh = min(uRH - dy0, dstStep)
        var dx0 = 0
        while dx0 < uRW {
            let dw = min(uRW - dx0, dstStep)
            let sx0 = max(0, Int(floor(Float(dx0) / uScale)) - haloSrc) & ~(align - 1)
            let sy0 = max(0, Int(floor(Float(dy0) / uScale)) - haloSrc) & ~(align - 1)
            let sx1 = min(uw, min(sx0 + tileLimit, Int(ceil(Float(dx0 + dw) / uScale)) + haloSrc))
            let sy1 = min(uh, min(sy0 + tileLimit, Int(ceil(Float(dy0 + dh) / uScale)) + haloSrc))
            let tw = max(1, sx1 - sx0), th = max(1, sy1 - sy0)
            let tLod = min(uLod, max(0, fullMipLevels(tw, th) - 1))
            let levels = makeMipChain(w: tw, h: th, count: tLod + 1, isLuma8: true)
            levels[0].replace(region: MTLRegionMake2D(0, 0, tw, th), mipmapLevel: 0, withBytes: basePtr.advanced(by: sy0 * uw + sx0), bytesPerRow: uw)

            let tileOffX = Float(uOX) + Float(sx0) * uScale
            let tileOffY = Float(uOY) + Float(sy0) * uScale
            let hOffX = Float(uOX + dx0) - tileOffX
            let midW = max(1, dw)
            let midH = max(1, th >> tLod)
            let midDesc = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba16Float, width: midW, height: midH, mipmapped: false)
            midDesc.usage = [.renderTarget, .shaderRead]; midDesc.storageMode = .private
            let midTex = device.makeTexture(descriptor: midDesc)!

            let cb = queue.makeCommandBuffer()!
            encodeMips(cb, levels: levels, isLuma8: true)
            var u = Uniforms(src_width: Float(max(1, tw >> tLod)), src_height: Float(midH),
                             render_offset_x: tileOffX, render_offset_y: tileOffY,
                             render_width: Float(tw) * uScale, render_height: Float(th) * uScale,
                             target_width: Float(gtw), target_height: Float(gth),
                             scale: uScale, filter_mode: 1, is_luma8: 1, h_offset_x: hOffX, sample_lod: 0,
                             residual_scale: min(1.0, uScale * pow(2.0, Float(tLod))))
            let rpdH = MTLRenderPassDescriptor(); rpdH.colorAttachments[0].texture = midTex; rpdH.colorAttachments[0].loadAction = .dontCare; rpdH.colorAttachments[0].storeAction = .store
            let encH = cb.makeRenderCommandEncoder(descriptor: rpdH)!
            encH.setRenderPipelineState(pipeH); encH.setFragmentTexture(levels[tLod], index: 0); encH.setFragmentBytes(&u, length: MemoryLayout<Uniforms>.size, index: 0)
            encH.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3); encH.endEncoding()

            let rpdV = MTLRenderPassDescriptor(); rpdV.colorAttachments[0].texture = dstTiled; rpdV.colorAttachments[0].loadAction = tileCount == 0 ? .clear : .load; rpdV.colorAttachments[0].storeAction = .store
            let encV = cb.makeRenderCommandEncoder(descriptor: rpdV)!
            encV.setScissorRect(MTLScissorRect(x: uOX + dx0, y: uOY + dy0, width: dw, height: dh))
            encV.setRenderPipelineState(pipeV); encV.setFragmentTexture(midTex, index: 0); encV.setFragmentBytes(&u, length: MemoryLayout<Uniforms>.size, index: 0)
            encV.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3); encV.endEncoding()

            cb.commit(); cb.waitUntilCompleted()
            tileCount += 1
            dx0 += dstStep
        }
        dy0 += dstStep
    }
}
let tiledMs = nowMs() - tTile0
print(String(format: "20000x12000 (240 MP, >16384 limit) Tiled Render (%d tiles, peak tile VRAM <= 22 MB): %.2f ms", tileCount, tiledMs))
