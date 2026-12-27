// 使用真实消息编解码、GPU 呈现库和 Metal。测试注册表收到通知时立即取帧。
// 参数为同一组页面的渐进 JXL 和 AVIF 包、页数、轮数。路径不写入输出。
// 设置 ROSSI_GPU_PRESENT_DYLIB。编译时加入 Runner/GpuPresent*.swift 及 FlutterMacOS.framework。
import Cocoa
import FlutterMacOS

private final class Harness: NSObject, FlutterTextureRegistry, FlutterBinaryMessenger {
    var handler: FlutterBinaryMessageHandler?
    weak var texture: FlutterTexture?
    var samples: [(Double, UInt64)] = []
    var start = DispatchTime.now().uptimeNanoseconds

    func register(_ texture: FlutterTexture) -> Int64 {
        self.texture = texture
        return 1
    }
    func unregisterTexture(_ textureId: Int64) {}
    func textureFrameAvailable(_ textureId: Int64) {
        precondition(Thread.isMainThread && textureId == 1)
        let frame = texture!.copyPixelBuffer()!.takeRetainedValue()
        let elapsed = Double(DispatchTime.now().uptimeNanoseconds - start) / 1e6
        precondition(CVPixelBufferGetWidth(frame) == 1600 && CVPixelBufferGetHeight(frame) == 1200)
        CVPixelBufferLockBaseAddress(frame, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(frame, .readOnly) }
        let strideBytes = CVPixelBufferGetBytesPerRow(frame)
        let base = CVPixelBufferGetBaseAddress(frame)!
        var sum: UInt64 = 0
        for y in stride(from: 200, to: 1000, by: 41) {
            for x in stride(from: 560, to: 1040, by: 33) {
                sum = sum &* 31 &+ UInt64(base.load(fromByteOffset: y * strideBytes + 4 * x, as: UInt32.self))
            }
        }
        samples.append((elapsed, sum))
    }

    func send(onChannel channel: String, message: Data?) {}
    func send(onChannel channel: String, message: Data?, binaryReply callback: FlutterBinaryReply?) {}
    func cleanUpConnection(_ connection: FlutterBinaryMessengerConnection) {}
    func setMessageHandlerOnChannel(_ channel: String, binaryMessageHandler handler: FlutterBinaryMessageHandler?) -> FlutterBinaryMessengerConnection {
        self.handler = handler
        return 1
    }

    @discardableResult
    func call(_ name: String, _ args: [String: Any] = [:]) -> Any {
        let codec = FlutterStandardMethodCodec.sharedInstance()
        let message = codec.encode(FlutterMethodCall(methodName: name, arguments: args))
        var reply: Any?
        handler!(message) { data in
            DispatchQueue.main.async {
                precondition(reply == nil, "duplicate result")
                reply = codec.decodeEnvelope(data!)
            }
        }
        let deadline = Date().addingTimeInterval(20)
        while reply == nil && Date() < deadline {
            RunLoop.main.run(until: Date().addingTimeInterval(0.001))
        }
        precondition(reply != nil && !(reply is FlutterError), "channel failed: \(name)")
        return reply!
    }

    func stats() -> [String: Any] {
        let value = call("stats") as! [String: Any]
        let json = value["probe"] as! String
        return try! JSONSerialization.jsonObject(with: Data(json.utf8)) as! [String: Any]
    }

    func measure(path: String, index: Int, progressive: Bool, round: Int) {
        call("open", ["path": path])
        samples.removeAll()
        start = DispatchTime.now().uptimeNanoseconds
        call("show", ["index": index])
        let probe = stats()
        precondition(probe["metalZeroCopy"] as? Bool == true)
        precondition(probe["jxlRefinementFailures"] as? Int == 0)
        precondition(samples.count == (progressive ? 2 : 1))
        if progressive { precondition(samples[0].1 != samples[1].1) }
        let first = samples.first!.0
        let last = samples.last!
        samples.removeAll()
        start = DispatchTime.now().uptimeNanoseconds
        call("show", ["index": index])
        let hot = stats()
        precondition(samples.count == 1 && samples[0].1 == last.1)
        precondition(hot["metalFrameCacheHit"] as? Bool == true)
        print("\(round),\(index),\(progressive ? "JXL" : "AVIF"),\(first),\(last.0),\(samples[0].0)")
        fflush(stdout)
    }
}

@main
struct ProgressiveTests {
    static func main() {
        let args = CommandLine.arguments
        precondition(args.count == 5)
        let h = Harness()
        let bridge = GpuPresentBridgeMac(textureRegistry: h, binaryMessenger: h)
        defer { withExtendedLifetime(bridge) {} }
        let dims = ["width": 1600, "height": 1200]
        let deadline = Date().addingTimeInterval(20)
        while (h.call("tryInit", dims) as! [String: Any])["state"] as? String == "loading" {
            precondition(Date() < deadline)
            Thread.sleep(forTimeInterval: 0.01)
        }
        h.call("setPrefetch", ["enabled": false])
        print("round,index,format,first_ms,full_ms,hot_ms")
        for round in 0..<Int(args[4])! {
            for i in 0..<Int(args[3])! {
                for j in 0..<2 {
                    let progressive = (i + j + round).isMultiple(of: 2)
                    autoreleasepool {
                        h.measure(path: args[progressive ? 1 : 2], index: i, progressive: progressive, round: round)
                    }
                }
            }
        }
        // 对照冷解的最终像素。预取不能换掉当前页，翻过去只发布一张完整帧。
        for path in [args[1], args[2]] {
            let target = Int(args[3])! >= 2 ? 1 : 0
            h.call("open", ["path": path])
            h.samples.removeAll()
            h.call("show", ["index": target])
            _ = h.stats()
            let full = h.samples.last!.1

            h.call("open", ["path": path])
            if target > 0 {
                h.call("show", ["index": 0])
                _ = h.stats()
            }
            h.samples.removeAll()
            h.call("prepare", ["index": target])
            precondition(h.samples.isEmpty)
            h.start = DispatchTime.now().uptimeNanoseconds
            h.call("show", ["index": target])
            let prepared = h.stats()
            precondition(h.samples.count == 1 && h.samples[0].1 == full)
            precondition(prepared["metalFrameCacheHit"] as? Bool == true)
            print("prepared,\(target),\(path == args[1] ? "JXL" : "AVIF"),\(h.samples[0].0)")
        }

        if Int(args[3])! >= 2 {
            h.call("open", ["path": args[1]])
            h.samples.removeAll()
            h.call("show", ["index": 0])
            h.call("show", ["index": 1])
            let switched = h.stats()
            precondition(h.samples.count == 3 && switched["framePageIndex"] as? Int == 1)
        }
        // 首次呈现后立即换书，过期高清帧不得再发布。
        h.call("open", ["path": args[1]])
        h.samples.removeAll()
        h.call("show", ["index": 0])
        h.call("open", ["path": args[2]])
        h.call("show", ["index": 0])
        _ = h.stats()
        precondition(h.samples.count == 2)
    }
}
