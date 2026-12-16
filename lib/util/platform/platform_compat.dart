/// 平台判定的唯一入口：原生与 Web（`dart2js` / `dart2wasm`）共用。
///
/// Web 上 `dart:io` 的 `Platform` 每次访问都会抛 `UnsupportedError`
/// （见 Dart SDK 的 `js_runtime/lib/io_patch.dart`），因此业务代码不要直接读
/// `Platform.isXxx`，统一用 [BreezePlatform]；需要 `dart:io` 才能拿到的系统
/// 信息放在 `platform_system_info_stub.dart` / `platform_system_info_io.dart`
/// 里按平台条件导入。
///
/// 判定依据是「进程实际运行的操作系统」（`dart:io` 的 `Platform.operatingSystem`），
/// 而不是 `defaultTargetPlatform`：后者会被 `flutter_test` 与部分宿主覆盖，
/// 拿它做平台分支会让「测试里跑的是 android」「桌面端被认成移动端」这类误判
/// 直接传导到路径策略等业务逻辑上。**所有 getter 都先用 [isWeb] 挡一层**，
/// Web 上不读 `dart:io`，也不会假装成任何原生平台。
library;

import 'package:flutter/foundation.dart';

import 'package:zephyr/util/platform/platform_system_info_io.dart'
    if (dart.library.js_interop) 'package:zephyr/util/platform/platform_system_info_stub.dart'
    as system_info;

/// 是否运行在 Web 上（`dart2js` 或 `dart2wasm`）。
const bool isWeb = kIsWeb;

/// 平台判定与系统信息。
abstract final class BreezePlatform {
  const BreezePlatform._();

  /// Web 客户端永远不是原生平台。
  static bool get isAndroid =>
      !isWeb && system_info.operatingSystem == 'android';

  static bool get isIOS => !isWeb && system_info.operatingSystem == 'ios';

  static bool get isWindows =>
      !isWeb && system_info.operatingSystem == 'windows';

  static bool get isMacOS => !isWeb && system_info.operatingSystem == 'macos';

  static bool get isLinux => !isWeb && system_info.operatingSystem == 'linux';

  static bool get isFuchsia =>
      !isWeb && system_info.operatingSystem == 'fuchsia';

  /// Android / iOS。
  static bool get isMobile => isAndroid || isIOS;

  /// Windows / macOS / Linux（不含 OHOS，见 [isOhos]）。
  static bool get isDesktop => isWindows || isMacOS || isLinux;

  /// 桌面端专属能力（窗口、托盘、标题栏）可以在当前平台启用。
  ///
  /// 与 [isDesktop] 同值，但语义更明确：Web 上为 false，调用方据此跳过
  /// `window_manager` / `tray_manager` 等原生插件。
  static bool get isDesktopWebSafe => isDesktop;

  /// OpenHarmony / HarmonyOS（Flutter OH fork，官方 Flutter 下恒为 false）。
  static bool get isOhos => system_info.operatingSystem == 'ohos';

  /// `BreezePlatform.operatingSystem`；Web 返回 `web`。
  static String get operatingSystem => system_info.operatingSystem;

  /// `BreezePlatform.operatingSystemVersion`；Web 返回空串。
  static String get operatingSystemVersion =>
      system_info.operatingSystemVersion;

  /// `BreezePlatform.environment`；Web 返回空 Map（浏览器没有环境变量）。
  static Map<String, String> get environment => system_info.environment;

  /// `BreezePlatform.pathSeparator`；Web 固定 `/`。
  static String get pathSeparator => system_info.pathSeparator;

  /// `BreezePlatform.numberOfProcessors`；Web 返回 1（无法拿到 CPU 核数）。
  static int get numberOfProcessors => system_info.numberOfProcessors;

  /// `BreezePlatform.resolvedExecutable`；Web 返回空串。
  static String get resolvedExecutable => system_info.resolvedExecutable;
}
