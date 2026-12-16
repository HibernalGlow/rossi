/// 客户端运行模式：纯本地（Standalone）还是完整 C/S（连 `breeze-server`）。
///
/// 注：因精力问题，Web 瘦客户端与服务端（`breeze-server`）C/S 模式目前暂停推进，
/// 现有代码暂作保留。
///
/// 这份配置只存 `SharedPreferences`，**不能**放进 SQLite：它必须在
/// `Database.open` 之前就能读出来，否则连「该打开本地库还是远端库」都不知道。
///
/// - Web（浏览器）没有本地 SQLite / QuickJS，模式恒为 [AppClientMode.server]；
/// - 原生默认 [AppClientMode.local]，用户可以在设置里切到 [AppClientMode.server]
///   并填写 `serverUrl`。
library;

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zephyr/network/server/server_endpoint.dart';
import 'package:zephyr/util/platform/platform_compat.dart';

/// `SharedPreferences` 中保存运行模式的键。
const String kAppClientModePreferenceKey = 'breeze_app_client_mode';

/// `SharedPreferences` 中保存服务器地址的键（Web / 原生共用）。
const String kServerUrlPreferenceKey = 'breeze_server_url';

/// 客户端运行模式。
enum AppClientMode {
  /// 纯本地：SQLite + 本地 QuickJS 插件运行时。
  local,

  /// 完整 C/S：数据在 `breeze-server`，插件执行也走服务端。
  server;

  static AppClientMode fromStorage(String? raw) {
    return raw == 'server' ? AppClientMode.server : AppClientMode.local;
  }

  String get storageValue => name;

  bool get isServer => this == AppClientMode.server;
}

/// 解析当前生效的模式：Web 恒为 [AppClientMode.server]，原生按保存值。
///
/// 单独抽成纯函数，方便在不依赖平台标志的测试里直接断言。
AppClientMode resolveAppClientMode({
  required bool isWeb,
  required AppClientMode stored,
}) => isWeb ? AppClientMode.server : stored;

/// 判断设置页是否应该展示 C/S 模式与服务端下载入口。
///
/// 因精力问题，Web / 服务端 C/S 模式目前暂停推进：
/// 原生非开发模式（release / profile）暂不对普通用户开放 C/S 入口；
/// 开发模式（`kDebugMode`）、Web 端自身以及已经处于服务端模式时保留入口。
bool shouldExposeClientServerEntry({
  required bool isDebug,
  required bool isWeb,
  required bool isServerMode,
}) => isDebug || isWeb || isServerMode;

/// 一份已解析的本地配置。
class AppClientSetting {
  const AppClientSetting({
    this.mode = AppClientMode.local,
    this.serverUrl = '',
  });

  final AppClientMode mode;
  final String serverUrl;

  bool get isServer => mode == AppClientMode.server;
  bool get hasServerUrl => serverUrl.trim().isNotEmpty;

  AppClientSetting copyWith({AppClientMode? mode, String? serverUrl}) {
    return AppClientSetting(
      mode: mode ?? this.mode,
      serverUrl: serverUrl ?? this.serverUrl,
    );
  }

  @override
  String toString() => 'AppClientSetting(mode: $mode, serverUrl: $serverUrl)';

  @override
  bool operator ==(Object other) =>
      other is AppClientSetting &&
      other.mode == mode &&
      other.serverUrl == serverUrl;

  @override
  int get hashCode => Object.hash(mode, serverUrl);
}

/// 运行时配置的进程级缓存 + `SharedPreferences` 持久化。
///
/// 启动流程：`main()` 里 `await AppClientModeStore.load()` → 之后
/// [AppClientModeStore.isServerMode] 决定打开本地库还是 `RemoteDatabase`。
class AppClientModeStore {
  AppClientModeStore._();

  static AppClientSetting _current = const AppClientSetting();
  static bool _loaded = false;

  /// 上次 `load()` / `save()` 得到的结果。
  static AppClientSetting get current => _current;

  /// 是否已经读过配置（测试与调试页可以据此提示「需重启」）。
  static bool get isLoaded => _loaded;

  /// 当前生效的模式：Web 恒为 [AppClientMode.server]。
  static AppClientMode get mode =>
      resolveAppClientMode(isWeb: isWeb, stored: _current.mode);

  /// 是否处于完整 C/S 模式（Web 与原生 server 模式都为 true）。
  static bool get isServerMode => mode == AppClientMode.server;

  /// 是否纯本地模式。
  static bool get isLocalMode => !isServerMode;

  /// 当前生效的服务器地址（已规范化；未配置时为空串）。
  static String get serverUrl => normalizeServerUrl(_current.serverUrl);

  /// 从 `SharedPreferences` 读取配置并写入进程缓存。
  ///
  /// Web 上不落盘模式（浏览器永远只能 C/S），但地址照常读。
  static Future<AppClientSetting> load() async {
    var mode = AppClientMode.local;
    var serverUrl = '';
    try {
      final prefs = await SharedPreferences.getInstance();
      mode = AppClientMode.fromStorage(
        prefs.getString(kAppClientModePreferenceKey),
      );
      serverUrl = normalizeServerUrl(
        prefs.getString(kServerUrlPreferenceKey) ?? '',
      );
    } catch (_) {
      // 读不到偏好时保持默认值，不让启动失败。
    }
    _current = AppClientSetting(mode: mode, serverUrl: serverUrl);
    _loaded = true;
    return _current;
  }

  /// 保存配置（地址自动规范化，空地址等于清除）；返回落盘后的结果。
  static Future<AppClientSetting> save(AppClientSetting setting) async {
    final normalizedUrl = normalizeServerUrl(setting.serverUrl);
    final next = AppClientSetting(mode: setting.mode, serverUrl: normalizedUrl);
    final prefs = await SharedPreferences.getInstance();
    if (isWeb || next.mode == AppClientMode.server) {
      await prefs.setString(kAppClientModePreferenceKey, next.mode.name);
    } else {
      await prefs.remove(kAppClientModePreferenceKey);
    }
    if (normalizedUrl.isEmpty) {
      await prefs.remove(kServerUrlPreferenceKey);
    } else {
      await prefs.setString(kServerUrlPreferenceKey, normalizedUrl);
    }
    _current = next;
    _loaded = true;
    return _current;
  }

  /// 只改模式，保留已保存的地址。
  static Future<AppClientSetting> switchMode(AppClientMode next) {
    return save(_current.copyWith(mode: next));
  }

  /// 只改地址，保留模式。
  static Future<AppClientSetting> saveServerUrl(String raw) {
    return save(_current.copyWith(serverUrl: normalizeServerUrl(raw)));
  }

  /// 测试注入：直接设置缓存，不落盘。
  @visibleForTesting
  static void debugOverride({AppClientMode? mode, String? serverUrl}) {
    _current = AppClientSetting(
      mode: mode ?? _current.mode,
      serverUrl: serverUrl == null
          ? _current.serverUrl
          : normalizeServerUrl(serverUrl),
    );
    _loaded = true;
  }

  /// 测试清理：恢复默认值。
  @visibleForTesting
  static void debugReset() {
    _current = const AppClientSetting();
    _loaded = false;
  }
}
