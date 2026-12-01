#!/usr/bin/env swift
import Foundation
import Metal
import CoreVideo

// Rossi macOS Apple Silicon 实机性能与无损画质基准测试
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
            acc += srcTex.read(uint2(sx, sy), lod) * w;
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
    if (px < min_x || px >= max_x || py < min_y || py >= max_y) return float4(0.0f);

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
    var _pad1: Float = 0
    var _pad2: Float = 0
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

let pipe2D = try makePipeline(frag: "fs_lanczos_2d", format: .bgra8Unorm)
let pipeH = try makePipeline(frag: "fs_lanczos_h", format: .rgba16Float)
let pipeV = try makePipeline(frag: "fs_lanczos_v", format: .bgra8Unorm)

let sw = 9504, sh = 6336
let tw = 2940, th = 1608
let scale = min(Float(tw) / Float(sw), Float(th) / Float(sh))
let renderW = max(1, min(tw, Int((Float(sw) * scale).rounded())))
let renderH = max(1, min(th, Int((Float(sh) * scale).rounded())))
let offsetX = (tw - renderW) / 2
let offsetY = (th - renderH) / 2
let sampleLod = floor(log2(1.0 / scale))
let residualScale = min(1.0, scale * pow(2.0, sampleLod))
let mipShift = Int(sampleLod)
let mipW = max(1, sw >> mipShift)
let mipH = max(1, sh >> mipShift)
let mipCount = mipShift + 1

var uniforms = Uniforms(
    src_width: Float(mipW), src_height: Float(mipH),
    render_offset_x: Float(offsetX), render_offset_y: Float(offsetY),
    render_width: Float(renderW), render_height: Float(renderH),
    target_width: Float(tw), target_height: Float(th),
    scale: scale, filter_mode: 1,
    sample_lod: sampleLod, residual_scale: residualScale
)

var rgba = [UInt8](repeating: 255, count: sw * sh * 4)
for y in 0..<sh {
    let row = y * sw * 4
    for x in 0..<sw {
        let v: UInt8 = x < sw / 2 ? UInt8(x % 251) : UInt8(255 - (x % 251))
        let i = row + x * 4
        rgba[i] = v; rgba[i+1] = v; rgba[i+2] = v
    }
}

let srcDesc = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba8Unorm, width: sw, height: sh, mipmapped: false)
srcDesc.mipmapLevelCount = mipCount
srcDesc.usage = [.shaderRead]
srcDesc.storageMode = .shared
let srcTex = device.makeTexture(descriptor: srcDesc)!

let midDesc = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba16Float, width: renderW, height: mipH, mipmapped: false)
midDesc.usage = [.renderTarget, .shaderRead]
midDesc.storageMode = .private
let midTex = device.makeTexture(descriptor: midDesc)!

let offscreenDesc = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: tw, height: th, mipmapped: false)
offscreenDesc.usage = [.renderTarget, .shaderRead]
offscreenDesc.storageMode = .shared
let offscreenTex = device.makeTexture(descriptor: offscreenDesc)!

var pool: CVPixelBufferPool?
CVPixelBufferPoolCreate(kCFAllocatorDefault, [kCVPixelBufferPoolMinimumBufferCountKey: 2] as CFDictionary, [
    kCVPixelBufferPixelFormatTypeKey: kCVPixelFormatType_32BGRA,
    kCVPixelBufferWidthKey: tw,
    kCVPixelBufferHeightKey: th,
    kCVPixelBufferIOSurfacePropertiesKey: [:] as [String: Any],
    kCVPixelBufferMetalCompatibilityKey: true
] as CFDictionary, &pool)

var texCache: CVMetalTextureCache?
CVMetalTextureCacheCreate(kCFAllocatorDefault, nil, device, nil, &texCache)

func allocCVBuffer() -> CVPixelBuffer {
    var pb: CVPixelBuffer?
    CVPixelBufferPoolCreatePixelBuffer(kCFAllocatorDefault, pool!, &pb)
    return pb!
}

func makeMetalTex(from pb: CVPixelBuffer) -> (CVMetalTexture, MTLTexture) {
    var cvTex: CVMetalTexture?
    CVMetalTextureCacheCreateTextureFromImage(kCFAllocatorDefault, texCache!, pb, nil, .bgra8Unorm, tw, th, 0, &cvTex)
    return (cvTex!, CVMetalTextureGetTexture(cvTex!)!)
}

func nowMs() -> Double { Double(DispatchTime.now().uptimeNanoseconds) / 1_000_000.0 }

let tUp0 = nowMs()
rgba.withUnsafeBytes { ptr in
    srcTex.replace(region: MTLRegionMake2D(0, 0, sw, sh), mipmapLevel: 0, withBytes: ptr.baseAddress!, bytesPerRow: sw * 4)
}
let tUp1 = nowMs()
let cbMip = queue.makeCommandBuffer()!
let blit = cbMip.makeBlitCommandEncoder()!
blit.generateMipmaps(for: srcTex)
blit.endEncoding()
cbMip.commit()
cbMip.waitUntilCompleted()
let tMip1 = nowMs()
print(String(format: "Upload 9504x6336 RGBA8 (241 MB): %.2f ms | Hardware generateMipmaps (%d levels): %.2f ms", tUp1 - tUp0, mipCount, tMip1 - tUp1))

let pbBaseline = allocCVBuffer()
func runBaseline2D() -> Double {
    let t0 = nowMs()
    let cb = queue.makeCommandBuffer()!
    let rpd = MTLRenderPassDescriptor()
    rpd.colorAttachments[0].texture = offscreenTex
    rpd.colorAttachments[0].loadAction = .clear
    rpd.colorAttachments[0].storeAction = .store
    let enc = cb.makeRenderCommandEncoder(descriptor: rpd)!
    enc.setRenderPipelineState(pipe2D)
    enc.setFragmentTexture(srcTex, index: 0)
    enc.setFragmentBytes(&uniforms, length: MemoryLayout<Uniforms>.size, index: 0)
    enc.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
    enc.endEncoding()
    cb.commit()
    cb.waitUntilCompleted()

    CVPixelBufferLockBaseAddress(pbBaseline, [])
    let base = CVPixelBufferGetBaseAddress(pbBaseline)!
    let stride = CVPixelBufferGetBytesPerRow(pbBaseline)
    offscreenTex.getBytes(base, bytesPerRow: stride, from: MTLRegionMake2D(0, 0, tw, th), mipmapLevel: 0)
    CVPixelBufferUnlockBaseAddress(pbBaseline, [])
    return nowMs() - t0
}

let pbZeroCopy = allocCVBuffer()
func runZeroCopy2Pass() -> Double {
    let t0 = nowMs()
    let (cvTex, dstTex) = makeMetalTex(from: pbZeroCopy)
    _ = cvTex
    let cb = queue.makeCommandBuffer()!

    let rpdH = MTLRenderPassDescriptor()
    rpdH.colorAttachments[0].texture = midTex
    rpdH.colorAttachments[0].loadAction = .dontCare
    rpdH.colorAttachments[0].storeAction = .store
    let encH = cb.makeRenderCommandEncoder(descriptor: rpdH)!
    encH.setRenderPipelineState(pipeH)
    encH.setFragmentTexture(srcTex, index: 0)
    encH.setFragmentBytes(&uniforms, length: MemoryLayout<Uniforms>.size, index: 0)
    encH.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
    encH.endEncoding()

    let rpdV = MTLRenderPassDescriptor()
    rpdV.colorAttachments[0].texture = dstTex
    rpdV.colorAttachments[0].loadAction = .clear
    rpdV.colorAttachments[0].storeAction = .store
    let encV = cb.makeRenderCommandEncoder(descriptor: rpdV)!
    encV.setRenderPipelineState(pipeV)
    encV.setFragmentTexture(midTex, index: 0)
    encV.setFragmentBytes(&uniforms, length: MemoryLayout<Uniforms>.size, index: 0)
    encV.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
    encV.endEncoding()

    cb.commit()
    cb.waitUntilCompleted()
    return nowMs() - t0
}

_ = runBaseline2D()
_ = runZeroCopy2Pass()

var baseTimes: [Double] = []
var optTimes: [Double] = []
for _ in 0..<7 {
    baseTimes.append(runBaseline2D())
    optTimes.append(runZeroCopy2Pass())
}
baseTimes.sort()
optTimes.sort()
print(String(format: "Baseline  (2D 13x13 Lanczos3 + CPU readback copy)    median: %.2f ms (min %.2f ms)", baseTimes[3], baseTimes[0]))
print(String(format: "Optimized (2-Pass Separable + Zero-Copy CVPixelBuffer) median: %.2f ms (min %.2f ms)", optTimes[3], optTimes[0]))
print(String(format: "Speedup: %.2fx", baseTimes[3] / optTimes[3]))

CVPixelBufferLockBaseAddress(pbBaseline, .readOnly)
CVPixelBufferLockBaseAddress(pbZeroCopy, .readOnly)
let p1 = CVPixelBufferGetBaseAddress(pbBaseline)!.assumingMemoryBound(to: UInt8.self)
let p2 = CVPixelBufferGetBaseAddress(pbZeroCopy)!.assumingMemoryBound(to: UInt8.self)
let s1 = CVPixelBufferGetBytesPerRow(pbBaseline)
let s2 = CVPixelBufferGetBytesPerRow(pbZeroCopy)
var maxDiff = 0
var diffSum: UInt64 = 0
var count: UInt64 = 0
for y in 0..<th {
    for x in 0..<(tw * 4) {
        let d = abs(Int(p1[y * s1 + x]) - Int(p2[y * s2 + x]))
        if d > maxDiff { maxDiff = d }
        diffSum += UInt64(d)
        count += 1
    }
}
CVPixelBufferUnlockBaseAddress(pbBaseline, .readOnly)
CVPixelBufferUnlockBaseAddress(pbZeroCopy, .readOnly)
print(String(format: "Quality Fidelity (2D vs 2-Pass RGBA16Float): max_channel_diff=%d/255, mean_diff=%.5f/255", maxDiff, Double(diffSum) / Double(count)))
