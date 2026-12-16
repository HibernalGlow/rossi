import Flutter
import UIKit
import Darwin
import AVFoundation
import MediaPlayer

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private let memoryChannelName = "memory_monitor"
  private let freyaChannelName = "com.hibernalglow.freya/store"
  private let freyaAppGroupId = "group.com.hibernalglow.freya"
  private var memoryChannel: FlutterMethodChannel?
  private var freyaChannel: FlutterMethodChannel?
  private let iosBackgroundChannelName = "zephyr/ios_background"
  private var iosBackgroundChannel: FlutterMethodChannel?
  private var backgroundKeepAlivePlayer: AVAudioPlayer?
  private var isBackgroundKeepAliveActive = false

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    setupMemoryChannel(pluginRegistry: engineBridge.pluginRegistry)
    setupFreyaChannel(pluginRegistry: engineBridge.pluginRegistry)
    setupIosBackgroundChannel(pluginRegistry: engineBridge.pluginRegistry)
  }

  private func setupFreyaChannel(pluginRegistry: FlutterPluginRegistry) {
    if freyaChannel != nil {
      return
    }
    guard let registrar = pluginRegistry.registrar(forPlugin: freyaChannelName) else {
      return
    }
    let channel = FlutterMethodChannel(
      name: freyaChannelName,
      binaryMessenger: registrar.messenger()
    )
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self = self else {
        result(FlutterError(code: "DEALLOCATED", message: "AppDelegate deallocated", details: nil))
        return
      }
      if call.method == "getPlatformFreyaContext" {
        let groupUrl = FileManager.default.containerURL(
          forSecurityApplicationGroupIdentifier: self.freyaAppGroupId
        )
        let freyaRoot = groupUrl?.appendingPathComponent(".freya").path
        let appSupport = FileManager.default.urls(
          for: .applicationSupportDirectory,
          in: .userDomainMask
        ).first?.path
        result([
          "freyaRoot": freyaRoot as Any,
          "appPrivateRoot": appSupport as Any,
          "hasStoragePermission": groupUrl != nil,
        ])
      } else {
        result(FlutterMethodNotImplemented)
      }
    }
    freyaChannel = channel
  }

  private func setupMemoryChannel(pluginRegistry: FlutterPluginRegistry) {
    if memoryChannel != nil {
      return
    }

    guard let registrar = pluginRegistry.registrar(forPlugin: memoryChannelName) else {
      return
    }

    let channel = FlutterMethodChannel(
      name: memoryChannelName,
      binaryMessenger: registrar.messenger()
    )

    let handler: FlutterMethodCallHandler = { [weak self] call, result in
      guard let self = self else {
        result(FlutterError(code: "DEALLOCATED", message: "AppDelegate deallocated", details: nil))
        return
      }

      switch call.method {
      case "getMemoryInfo":
        result(self.getMemoryInfo())
      case "getDartMemoryInfo":
        result(self.getDartMemoryInfo())
      default:
        result(FlutterMethodNotImplemented)
      }
    }

    channel.setMethodCallHandler(handler)

    memoryChannel = channel
  }

  private func setupIosBackgroundChannel(pluginRegistry: FlutterPluginRegistry) {
    if iosBackgroundChannel != nil {
      return
    }

    guard let registrar = pluginRegistry.registrar(forPlugin: "ios_background_keep_alive") else {
      return
    }

    let channel = FlutterMethodChannel(
      name: iosBackgroundChannelName,
      binaryMessenger: registrar.messenger()
    )

    let handler: FlutterMethodCallHandler = { [weak self] call, result in
      guard let self = self else {
        result(false)
        return
      }

      switch call.method {
      case "start":
        result(self.startBackgroundKeepAlive())
      case "stop":
        result(self.stopBackgroundKeepAlive())
      default:
        result(FlutterMethodNotImplemented)
      }
    }

    channel.setMethodCallHandler(handler)
    iosBackgroundChannel = channel

    _ = NotificationCenter.default.addObserver(
      forName: AVAudioSession.interruptionNotification,
      object: nil,
      queue: .main
    ) { [weak self] notification in
      self?.handleAudioInterruption(notification)
    }
  }

  /// 播放无声音频维持进程；必须在 App 前台调用（iOS 不允许后台激活音频会话）。
  private func startBackgroundKeepAlive() -> Bool {
    do {
      let session = AVAudioSession.sharedInstance()
      try session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
      try session.setActive(true)
      MPNowPlayingInfoCenter.default().nowPlayingInfo = nil

      if let player = backgroundKeepAlivePlayer {
        if !player.isPlaying {
          player.volume = 0
          player.play()
        }
        isBackgroundKeepAliveActive = true
        return true
      }

      let player = try AVAudioPlayer(data: makeSilentWavData())
      player.numberOfLoops = -1
      player.volume = 0
      player.prepareToPlay()
      guard player.play() else {
        NSLog("BREEZE_IOS_BACKGROUND play returned false")
        return false
      }
      backgroundKeepAlivePlayer = player
      isBackgroundKeepAliveActive = true
      NSLog("BREEZE_IOS_BACKGROUND started")
      return true
    } catch {
      NSLog("BREEZE_IOS_BACKGROUND start failed: \(error)")
      isBackgroundKeepAliveActive = false
      return false
    }
  }

  private func stopBackgroundKeepAlive() -> Bool {
    backgroundKeepAlivePlayer?.stop()
    backgroundKeepAlivePlayer = nil
    isBackgroundKeepAliveActive = false
    MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
    do {
      try AVAudioSession.sharedInstance().setActive(
        false,
        options: [.notifyOthersOnDeactivation]
      )
    } catch {
      NSLog("BREEZE_IOS_BACKGROUND stop failed: \(error)")
    }
    return true
  }

  private func handleAudioInterruption(_ notification: Notification) {
    guard isBackgroundKeepAliveActive else {
      return
    }
    guard let typeValue =
      notification.userInfo?[AVAudioSessionInterruptionTypeKey] as? NSNumber,
      let type = AVAudioSession.InterruptionType(rawValue: typeValue.uintValue)
    else {
      return
    }

    guard type == .ended else {
      return
    }

    let optionsValue =
      (notification.userInfo?[AVAudioSessionInterruptionOptionKey] as? NSNumber)?.uintValue ?? 0
    let options = AVAudioSession.InterruptionOptions(rawValue: optionsValue)
    if options.contains(.shouldResume) {
      _ = startBackgroundKeepAlive()
    }
  }

  /// 生成 8kHz/16bit/单声道静音 WAV，避免额外资源文件与 Xcode 工程改动。
  private func makeSilentWavData(
    seconds: Double = 1.0,
    sampleRate: Int = 8000
  ) -> Data {
    let sampleCount = max(1, Int(Double(sampleRate) * seconds))
    let bytesPerSample = 2
    let dataSize = sampleCount * bytesPerSample
    var data = Data()

    func appendASCII(_ value: String) {
      data.append(value.data(using: .ascii) ?? Data())
    }

    func appendUInt32(_ value: UInt32) {
      var little = value.littleEndian
      withUnsafeBytes(of: &little) { data.append(contentsOf: $0) }
    }

    func appendUInt16(_ value: UInt16) {
      var little = value.littleEndian
      withUnsafeBytes(of: &little) { data.append(contentsOf: $0) }
    }

    appendASCII("RIFF")
    appendUInt32(UInt32(36 + dataSize))
    appendASCII("WAVE")
    appendASCII("fmt ")
    appendUInt32(16)
    appendUInt16(1)
    appendUInt16(1)
    appendUInt32(UInt32(sampleRate))
    appendUInt32(UInt32(sampleRate * bytesPerSample))
    appendUInt16(UInt16(bytesPerSample))
    appendUInt16(16)
    appendASCII("data")
    appendUInt32(UInt32(dataSize))
    data.append(Data(count: dataSize))
    return data
  }

  private func getMemoryInfo() -> [String: Any] {
    let process = getProcessMemoryUsage()
    let totalMemory = ProcessInfo.processInfo.physicalMemory
    let availableMemory = getAvailableMemory()

    return [
      "totalMemory": toInt64(totalMemory),
      "availableMemory": toInt64(availableMemory),
      "nativeHeapSize": toInt64(process.virtualSize),
      "nativeHeapAllocatedSize": toInt64(process.residentSize),
      "nativeHeapFreeSize": 0,
    ]
  }

  private func getDartMemoryInfo() -> [String: Any] {
    let process = getProcessMemoryUsage()
    let totalMemory = ProcessInfo.processInfo.physicalMemory
    let usedMemory = process.residentSize
    let freeMemory = totalMemory > usedMemory ? totalMemory - usedMemory : 0

    return [
      "dartHeapUsed": toInt64(usedMemory),
      "dartHeapCapacity": toInt64(totalMemory),
      "dartHeapCommitted": toInt64(usedMemory),
      "externalMemory": toInt64(usedMemory),
      "maxMemory": toInt64(totalMemory),
      "totalMemory": toInt64(totalMemory),
      "freeMemory": toInt64(freeMemory),
      "usedMemory": toInt64(usedMemory),
      "nativeHeapSize": toInt64(process.virtualSize),
      "nativeHeapAllocated": toInt64(process.residentSize),
      "nativeHeapFree": 0,
      "processRss": toInt64(process.residentSize),
    ]
  }

  private func getAvailableMemory() -> UInt64 {
    var pageSize: vm_size_t = 0
    host_page_size(mach_host_self(), &pageSize)

    var vmStat = vm_statistics64()
    var count = mach_msg_type_number_t(
      MemoryLayout<vm_statistics64_data_t>.size / MemoryLayout<integer_t>.size
    )

    let result: kern_return_t = withUnsafeMutablePointer(to: &vmStat) { pointer in
      pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { reboundPointer in
        host_statistics64(mach_host_self(), HOST_VM_INFO64, reboundPointer, &count)
      }
    }

    if result != KERN_SUCCESS {
      return 0
    }

    let freePages = UInt64(vmStat.free_count)
    let inactivePages = UInt64(vmStat.inactive_count)
    let speculativePages = UInt64(vmStat.speculative_count)
    return (freePages + inactivePages + speculativePages) * UInt64(pageSize)
  }

  private func getProcessMemoryUsage() -> (residentSize: UInt64, virtualSize: UInt64) {
    var info = mach_task_basic_info()
    var count = mach_msg_type_number_t(
      MemoryLayout<mach_task_basic_info_data_t>.size / MemoryLayout<natural_t>.size
    )

    let result: kern_return_t = withUnsafeMutablePointer(to: &info) { pointer in
      pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { reboundPointer in
        task_info(mach_task_self_, task_flavor_t(MACH_TASK_BASIC_INFO), reboundPointer, &count)
      }
    }

    if result != KERN_SUCCESS {
      return (0, 0)
    }

    return (
      UInt64(info.resident_size),
      UInt64(info.virtual_size)
    )
  }

  private func toInt64(_ value: UInt64) -> Int64 {
    if value > UInt64(Int64.max) {
      return Int64.max
    }
    return Int64(value)
  }
}
