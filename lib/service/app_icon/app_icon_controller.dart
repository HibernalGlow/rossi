import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 系统图标（启动器 / Dock）可选样式。
///
/// [wolf] 是默认样式，对应 `poc/mask-upright.svg` 与既有的全部平台资产；
/// [expressive] 是「新的 Expressive」，对应 `poc/rossi-expressive.svg`
/// 与 `script/build_expressive_icon.py` 产出的 `*_expressive*` 资产。
enum RossiAppIconStyle {
  wolf('wolf'),
  expressive('expressive');

  const RossiAppIconStyle(this.key);

  /// 持久化与跨端桥接共用的稳定标识，不要改成 `name` 之外的东西。
  final String key;

  static RossiAppIconStyle fromKey(String? key) => values.firstWhere(
    (e) => e.key == key,
    orElse: () => RossiAppIconStyle.wolf,
  );
}

/// 应用内图标（内部 SVG / 矢量绘制）的可选模式。
enum RossiInternalIconMode {
  /// 跟随系统图标（[AppIconController.effectiveInternalIcon] 取系统值）。
  followSystem('follow_system'),
  wolf('wolf'),
  expressive('expressive');

  const RossiInternalIconMode(this.key);

  final String key;

  static RossiInternalIconMode fromKey(String? key) => values.firstWhere(
    (e) => e.key == key,
    orElse: () => RossiInternalIconMode.followSystem,
  );
}

/// 原生侧上报的当前系统图标状态。
@immutable
class SystemAppIconStatus {
  const SystemAppIconStatus({
    required this.supported,
    required this.activeIcon,
    this.requiresRestart = false,
    this.message,
  });

  /// 平台是否支持运行时切换系统图标。
  final bool supported;

  /// 原生侧当前实际生效的图标。
  final RossiAppIconStyle activeIcon;

  /// 切换后是否需要重启才能完全生效（macOS / Android 均为 false）。
  final bool requiresRestart;

  final String? message;
}

/// [AppIconController.setSystemIcon] 的结果。
@immutable
class SystemAppIconApplyResult {
  const SystemAppIconApplyResult({
    required this.applied,
    required this.activeIcon,
    this.requiresRestart = false,
    this.message,
  });

  final bool applied;
  final RossiAppIconStyle activeIcon;
  final bool requiresRestart;
  final String? message;
}

/// 系统图标平台桥接契约（便于单测替换）。
abstract interface class AppIconPlatformBridge {
  Future<SystemAppIconStatus> getStatus();

  Future<SystemAppIconApplyResult> setSystemIcon(RossiAppIconStyle style);
}

/// 默认实现：走 `com.hibernalglow.rossi/app_icon` MethodChannel。
///
/// 原生侧未注册（平台不支持 / 嵌入 Venire 时）会抛 `MissingPluginException`，
/// 这里统一降级为「不支持」而不是把异常抛给调用方。
class MethodChannelAppIconPlatformBridge implements AppIconPlatformBridge {
  const MethodChannelAppIconPlatformBridge();

  static const String channelName = 'com.hibernalglow.rossi/app_icon';

  static const MethodChannel _channel = MethodChannel(channelName);

  @override
  Future<SystemAppIconStatus> getStatus() async {
    try {
      final raw = await _channel.invokeMapMethod<String, Object?>('getStatus');
      if (raw == null) return _unsupported();
      return SystemAppIconStatus(
        supported: raw['supported'] == true,
        activeIcon: RossiAppIconStyle.fromKey(raw['activeIcon'] as String?),
        requiresRestart: raw['requiresRestart'] == true,
        message: raw['message'] as String?,
      );
    } on MissingPluginException {
      return _unsupported();
    } on PlatformException catch (e) {
      return SystemAppIconStatus(
        supported: false,
        activeIcon: RossiAppIconStyle.wolf,
        message: e.message,
      );
    }
  }

  @override
  Future<SystemAppIconApplyResult> setSystemIcon(
    RossiAppIconStyle style,
  ) async {
    try {
      final raw = await _channel.invokeMapMethod<String, Object?>(
        'setSystemIcon',
        <String, Object?>{'icon': style.key},
      );
      if (raw == null) return _failed(style, null);
      return SystemAppIconApplyResult(
        applied: raw['applied'] == true,
        activeIcon: RossiAppIconStyle.fromKey(raw['activeIcon'] as String?),
        requiresRestart: raw['requiresRestart'] == true,
        message: raw['message'] as String?,
      );
    } on MissingPluginException {
      return _failed(style, null);
    } on PlatformException catch (e) {
      return _failed(style, e.message);
    }
  }

  static SystemAppIconStatus _unsupported() => const SystemAppIconStatus(
    supported: false,
    activeIcon: RossiAppIconStyle.wolf,
  );

  static SystemAppIconApplyResult _failed(
    RossiAppIconStyle style,
    String? message,
  ) => SystemAppIconApplyResult(
    applied: false,
    activeIcon: style,
    message: message,
  );
}

/// 系统图标与应用内图标的统一控制器。
///
/// 两条线互相独立：系统图标只影响启动器 / Dock，应用内图标只影响
/// `BrandAppIcon` 那一类矢量绘制。默认「系统 = 小狼、应用内 = 跟随系统」，
/// 因此不改动任何设置时行为与改动前完全一致。
class AppIconController extends ChangeNotifier {
  AppIconController._();

  static final AppIconController instance = AppIconController._();

  static const _kSystemIcon = 'rossi.appIcon.system';
  static const _kInternalMode = 'rossi.appIcon.internalMode';

  AppIconPlatformBridge _bridge = const MethodChannelAppIconPlatformBridge();

  RossiAppIconStyle _systemIcon = RossiAppIconStyle.wolf;
  RossiInternalIconMode _internalIconMode = RossiInternalIconMode.followSystem;
  bool _systemIconSupported = false;
  bool _isUpdatingSystemIcon = false;
  bool _embeddedInVenire = false;
  bool _initialized = false;

  /// 系统图标（启动器 / Dock）当前样式。
  RossiAppIconStyle get systemIcon => _systemIcon;

  /// 应用内图标的用户选择（可能是「跟随系统」）。
  RossiInternalIconMode get internalIconMode => _internalIconMode;

  /// 应用内图标实际生效的样式。
  RossiAppIconStyle get effectiveInternalIcon => switch (_internalIconMode) {
    RossiInternalIconMode.followSystem => _systemIcon,
    RossiInternalIconMode.wolf => RossiAppIconStyle.wolf,
    RossiInternalIconMode.expressive => RossiAppIconStyle.expressive,
  };

  /// 当前平台是否支持运行时切换系统图标。
  bool get systemIconSupported => _systemIconSupported;

  bool get isUpdatingSystemIcon => _isUpdatingSystemIcon;

  /// 作为 Venire 聚合壳的模块运行时为 true：宿主拥有自己的系统图标，
  /// 只允许切换 Rossi 应用内图标。
  bool get embeddedInVenire => _embeddedInVenire;

  /// 系统图标是否可以被用户改动。
  bool get canChangeSystemIcon => !_embeddedInVenire && _systemIconSupported;

  /// 桌面系统托盘在系统图标变化后同步图标（由 `system_tray.dart` 注册）。
  void Function(RossiAppIconStyle style)? onSystemIconChanged;

  Future<void> init({required bool embeddedInVenire}) async {
    if (_initialized) return;
    _initialized = true;
    _embeddedInVenire = embeddedInVenire;

    try {
      final prefs = await SharedPreferences.getInstance();
      _systemIcon = RossiAppIconStyle.fromKey(prefs.getString(_kSystemIcon));
      _internalIconMode = RossiInternalIconMode.fromKey(
        prefs.getString(_kInternalMode),
      );
    } catch (_) {
      // 测试环境或无 SharedPreferences 实现时安全退回默认值。
    }

    if (_embeddedInVenire) {
      // 宿主壳有自己的一套系统图标，Rossi 不参与启动器 / Dock 图标切换。
      _systemIconSupported = false;
      notifyListeners();
      return;
    }

    final status = await _bridge.getStatus();
    _systemIconSupported = status.supported;
    if (status.supported) {
      // 以原生侧实际状态为准，避免本机记录与启动器 / Dock 真实图标不一致。
      _systemIcon = status.activeIcon;
      if (_systemIcon != RossiAppIconStyle.wolf) {
        unawaited(_persistSystemIcon(_systemIcon));
      }
    }
    notifyListeners();
  }

  /// 切换系统图标。平台不支持或处于嵌入态时返回 `applied: false` 且不改状态。
  Future<SystemAppIconApplyResult> setSystemIcon(
    RossiAppIconStyle style,
  ) async {
    if (!canChangeSystemIcon) {
      return SystemAppIconApplyResult(
        applied: false,
        activeIcon: _systemIcon,
        message: _embeddedInVenire ? 'embedded' : 'unsupported',
      );
    }
    if (_isUpdatingSystemIcon) {
      return SystemAppIconApplyResult(
        applied: false,
        activeIcon: _systemIcon,
        message: 'busy',
      );
    }

    _isUpdatingSystemIcon = true;
    notifyListeners();
    try {
      final result = await _bridge.setSystemIcon(style);
      if (result.applied) {
        _systemIcon = result.activeIcon;
        await _persistSystemIcon(_systemIcon);
        onSystemIconChanged?.call(_systemIcon);
      }
      return result;
    } finally {
      _isUpdatingSystemIcon = false;
      notifyListeners();
    }
  }

  /// 切换应用内图标模式（立即生效，与系统图标无关）。
  void setInternalIconMode(RossiInternalIconMode mode) {
    if (_internalIconMode == mode) return;
    _internalIconMode = mode;
    unawaited(_persistInternalMode(mode));
    notifyListeners();
  }

  Future<void> _persistSystemIcon(RossiAppIconStyle style) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kSystemIcon, style.key);
    } catch (_) {
      // 持久化失败不影响当次会话内已生效的图标。
    }
  }

  Future<void> _persistInternalMode(RossiInternalIconMode mode) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kInternalMode, mode.key);
    } catch (_) {
      // 同上。
    }
  }

  /// 单测隔离用：重置全部状态并可替换平台桥接。
  @visibleForTesting
  void debugResetForTest({
    AppIconPlatformBridge? bridge,
    RossiAppIconStyle systemIcon = RossiAppIconStyle.wolf,
    RossiInternalIconMode internalIconMode = RossiInternalIconMode.followSystem,
    bool systemIconSupported = true,
    bool embeddedInVenire = false,
  }) {
    _bridge = bridge ?? const MethodChannelAppIconPlatformBridge();
    _systemIcon = systemIcon;
    _internalIconMode = internalIconMode;
    _systemIconSupported = systemIconSupported;
    _embeddedInVenire = embeddedInVenire;
    _isUpdatingSystemIcon = false;
    _initialized = true;
    onSystemIconChanged = null;
    notifyListeners();
  }
}
