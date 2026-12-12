import Cocoa
import FlutterMacOS
import Darwin

@main
class AppDelegate: FlutterAppDelegate {
  private var activity: NSObjectProtocol?
  private var launchLockFD: Int32 = -1
  private var openIntentChannel: FlutterMethodChannel?
  private var pendingOpenPaths: [String] = []
  private var dartAcceptsOpenPaths = false

  override func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
    return false
  }

  override func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
    if !flag {
      for window in NSApp.windows {
        if window.isMiniaturized {
          window.deminiaturize(self)
        } else if !window.isVisible {
          window.setIsVisible(true)
        }
        window.makeKeyAndOrderFront(self)
      }
      NSApp.activate(ignoringOtherApps: true)
    }
    return true
  }

  override func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
    return true
  }

  // MARK: - 访达「打开方式 → Rossi」

  /// 与 `lib/service/open_intent/open_intents.dart` 里那条通道同名。
  private static let openIntentChannelName = "com.breeze.macos/openIntent"

  /// Finder 把选中的文件 / 文件夹交给应用的回调（一次可以选中多个）。
  ///
  /// 为什么不读 `ProcessInfo.arguments`：访达不通过命令行递路径，它发的是 `odoc`
  /// Apple event，命令行里什么都没有。
  ///
  /// `super` 必须留着：`FlutterAppDelegate` 这一层会把该回调转发给注册了的插件。
  override func application(_ application: NSApplication, open urls: [URL]) {
    enqueueOpenPaths(urls.map { $0.path })
    super.application(application, open: urls)
  }

  private func enqueueOpenPaths(_ paths: [String]) {
    let usable = paths.filter { !$0.isEmpty }
    guard !usable.isEmpty else { return }
    pendingOpenPaths.append(contentsOf: usable)
    attachOpenIntentChannelIfNeeded()
    flushOpenPaths()
  }

  /// 只在 Dart 侧确认在听了之后主动推；推不出去就留在队列里等它来取
  /// （`takePending`）。队列不是保险丝 —— Dart 的 `main()` 本来就跑在这条回调之后。
  private func flushOpenPaths() {
    guard dartAcceptsOpenPaths, let channel = openIntentChannel else { return }
    guard !pendingOpenPaths.isEmpty else { return }
    let paths = pendingOpenPaths
    pendingOpenPaths = []
    channel.invokeMethod("openPaths", arguments: paths)
  }

  private func attachOpenIntentChannelIfNeeded() {
    guard openIntentChannel == nil else { return }
    // mainWindow 可能还未就绪，回退到遍历所有 window（与上面那条判据同源）。
    let candidate = NSApp.mainWindow?.contentViewController
      ?? NSApp.windows.first(where: { $0.contentViewController is FlutterViewController })?.contentViewController
    guard let controller = candidate as? FlutterViewController else { return }

    let channel = FlutterMethodChannel(
      name: AppDelegate.openIntentChannelName,
      binaryMessenger: controller.engine.binaryMessenger
    )
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self = self else {
        result(nil)
        return
      }
      switch call.method {
      case "takePending":
        let paths = self.pendingOpenPaths
        self.pendingOpenPaths = []
        self.dartAcceptsOpenPaths = true
        result(paths)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
    openIntentChannel = channel
  }

  override func applicationDidFinishLaunching(_ notification: Notification) {
    if launchLockFD == -1 {
      // 单实例锁必须跟着安装标识走：Breeze（com.zephyr.breeze）与 Rossi
      // （com.hibernalglow.rossi）要能同时开着。写死旧目录时，任何一个实例在跑，
      // 另一个就会静默 `NSApp.terminate`——rc=0、无输出、无日志，很像「启动崩溃」。
      let identity = Bundle.main.bundleIdentifier ?? "com.hibernalglow.rossi"
      let lockPath = (NSHomeDirectory() as NSString)
        .appendingPathComponent("Library/Application Support/\(identity)/.launch.lock")
      let fileManager = FileManager.default
      let lockDir = (lockPath as NSString).deletingLastPathComponent

      if !fileManager.fileExists(atPath: lockDir) {
        try? fileManager.createDirectory(
          atPath: lockDir,
          withIntermediateDirectories: true,
          attributes: nil
        )
      }

      launchLockFD = open(lockPath, O_CREAT | O_RDWR, S_IRUSR | S_IWUSR)
      if launchLockFD == -1 || flock(launchLockFD, LOCK_EX | LOCK_NB) != 0 {
        let runningApps = NSRunningApplication.runningApplications(withBundleIdentifier: Bundle.main.bundleIdentifier ?? "")
        for app in runningApps where app.processIdentifier != getpid() {
          app.activate(options: [.activateIgnoringOtherApps, .activateAllWindows])
          break
        }
        if launchLockFD != -1 {
          close(launchLockFD)
          launchLockFD = -1
        }
        NSApp.terminate(nil)
        return
      }
    }

    #if DEBUG
    (NSApp as? VenireHmrApplication)?.installHmrMenu(in: NSApp.mainMenu)
    #endif

    // mainWindow 可能还未就绪，回退到遍历所有 window
    guard let controller = (NSApp.mainWindow?.contentViewController
        ?? NSApp.windows.first(where: { $0.contentViewController is FlutterViewController })?.contentViewController) as? FlutterViewController else {
      super.applicationDidFinishLaunching(notification)
      return
    }
    let channel = FlutterMethodChannel(name: "com.breeze.macos/activity", binaryMessenger: controller.engine.binaryMessenger)

    channel.setMethodCallHandler { [weak self] (call: FlutterMethodCall, result: @escaping FlutterResult) in
      switch call.method {
      case "startActivity":
        self?.startActivity(result: result)
      case "stopActivity":
        self?.stopActivity(result: result)
      default:
        result(FlutterMethodNotImplemented)
      }
    }

    // FlutterAppDelegate 在部分 macOS/Flutter 组合下并未实现该 selector，
    // 直接 super 调用会触发 unrecognized selector 崩溃。
    let launchSelector = #selector(
      NSApplicationDelegate.applicationDidFinishLaunching(_:)
    )
    if FlutterAppDelegate.instancesRespond(to: launchSelector) {
      super.applicationDidFinishLaunching(notification)
    }
  }

  private func startActivity(result: @escaping FlutterResult) {
    if activity == nil {
      activity = ProcessInfo.processInfo.beginActivity(
        options: [
          .userInitiated,
          .idleSystemSleepDisabled,
          .suddenTerminationDisabled
        ],
        reason: "正在后台同步/下载漫画"
      )
    }
    result(true)
  }

  private func stopActivity(result: @escaping FlutterResult) {
    if let activity = activity {
      ProcessInfo.processInfo.endActivity(activity)
      self.activity = nil
    }
    result(true)
  }
}

// Flutter 的 PlatformMenuBar 会整棵替换 mainMenu；启动时只插入一次会丢失。
// 在 AppKit 接收每一版菜单时添加调试项，不依赖 Dart 重建的时机。
@objc(VenireHmrApplication)
final class VenireHmrApplication: NSApplication {
  #if DEBUG
  override var mainMenu: NSMenu? {
    get { super.mainMenu }
    set {
      installHmrMenu(in: newValue)
      super.mainMenu = newValue
    }
  }

  fileprivate func installHmrMenu(in menu: NSMenu?) {
    guard let appMenu = menu?.items.first?.submenu,
          let aboutIndex = appMenu.items.firstIndex(where: {
            $0.action == #selector(orderFrontStandardAboutPanel(_:))
          }),
          !appMenu.items.contains(where: { $0.action == #selector(triggerHmrHotReload(_:)) }),
          detectFlutterHmrRunnerPid() != nil else { return }

    let reloadItem = NSMenuItem(
      title: "热重载",
      action: #selector(triggerHmrHotReload(_:)),
      keyEquivalent: "r"
    )
    reloadItem.keyEquivalentModifierMask = [.command]
    reloadItem.target = self

    let restartItem = NSMenuItem(
      title: "热重启",
      action: #selector(triggerHmrHotRestart(_:)),
      keyEquivalent: "r"
    )
    restartItem.keyEquivalentModifierMask = [.command, .shift]
    restartItem.target = self

    appMenu.insertItem(reloadItem, at: aboutIndex + 1)
    appMenu.insertItem(restartItem, at: aboutIndex + 2)
    let endIndex = aboutIndex + 3
    if endIndex < appMenu.items.count && !appMenu.items[endIndex].isSeparatorItem {
      appMenu.insertItem(NSMenuItem.separator(), at: endIndex)
    }
  }

  @objc private func triggerHmrHotReload(_ sender: NSMenuItem) {
    sendHmrSignal(SIGUSR1)
  }

  @objc private func triggerHmrHotRestart(_ sender: NSMenuItem) {
    sendHmrSignal(SIGUSR2)
  }

  private func sendHmrSignal(_ signal: Int32) {
    // 重查父进程，不向已退出会话的缓存 PID 发信号。Flutter 在应用就绪后才注册信号处理器。
    guard let pid = detectFlutterHmrRunnerPid() else { return }
    var process = kinfo_proc()
    var size = MemoryLayout<kinfo_proc>.size
    var mib: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_PID, pid]
    guard sysctl(&mib, UInt32(mib.count), &process, &size, nil, 0) == 0,
          size == MemoryLayout<kinfo_proc>.size,
          process.kp_proc.p_sigcatch & (sigset_t(1) << (signal - 1)) != 0 else { return }
    if kill(pid, signal) != 0 {
      NSLog("[HMR] 发送信号 %d 到 flutter_tools (pid=%d) 失败: errno=%d", signal, pid, errno)
    }
  }

  private func detectFlutterHmrRunnerPid() -> pid_t? {
    var currentPid = getppid()
    for _ in 0..<6 {
      guard currentPid > 1 else { break }
      if let args = readProcessArguments(pid: currentPid), isFlutterHmrCommand(args) {
        return currentPid
      }
      guard let parentPid = readParentPid(pid: currentPid), parentPid != currentPid else {
        break
      }
      currentPid = parentPid
    }
    return nil
  }

  private func isFlutterHmrCommand(_ args: [String]) -> Bool {
    let hasFlutterTools = args.contains {
      let path = $0 as NSString
      return path.lastPathComponent == "flutter_tools.snapshot"
        || $0.hasSuffix("/flutter_tools/bin/flutter_tools.dart")
    }
    guard hasFlutterTools else { return false }
    guard args.contains("run") else { return false }
    return Set(args).isDisjoint(with: ["--no-hot", "--no-resident", "--profile", "--release"])
  }

  private func readParentPid(pid: pid_t) -> pid_t? {
    var info = proc_bsdinfo()
    let size = MemoryLayout<proc_bsdinfo>.stride
    let ret = proc_pidinfo(pid, PROC_PIDTBSDINFO, 0, &info, Int32(size))
    guard ret == size else { return nil }
    return pid_t(info.pbi_ppid)
  }

  private func readProcessArguments(pid: pid_t) -> [String]? {
    var mib: [Int32] = [CTL_KERN, KERN_PROCARGS2, pid]
    var size: Int = 0
    guard sysctl(&mib, UInt32(mib.count), nil, &size, nil, 0) == 0,
          size > MemoryLayout<Int32>.size else {
      return nil
    }
    var buffer = [UInt8](repeating: 0, count: size)
    guard sysctl(&mib, UInt32(mib.count), &buffer, &size, nil, 0) == 0 else {
      return nil
    }
    guard size >= MemoryLayout<Int32>.size else { return nil }

    var argc: Int32 = 0
    withUnsafeMutableBytes(of: &argc) { dst in
      buffer.withUnsafeBytes { src in
        dst.copyMemory(from: UnsafeRawBufferPointer(rebasing: src.prefix(MemoryLayout<Int32>.size)))
      }
    }
    guard argc > 0 else { return nil }

    var index = MemoryLayout<Int32>.size
    while index < size && buffer[index] != 0 { index += 1 }
    while index < size && buffer[index] == 0 { index += 1 }

    var args: [String] = []
    while index < size && args.count < Int(argc) {
      let start = index
      while index < size && buffer[index] != 0 { index += 1 }
      args.append(String(decoding: buffer[start..<index], as: UTF8.self))
      index += 1
    }
    return args
  }
  #endif
}
