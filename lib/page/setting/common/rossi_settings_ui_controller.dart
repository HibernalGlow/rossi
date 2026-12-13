import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Rossi 设置页界面形态控制器（支持新版画布/连线/Bento 侧栏与老版经典设置共存，一键无缝切换）。
///
/// 采用 `SharedPreferences` 轻量持久化（与 `ExpressiveThemeController` 同口径），
/// 测试环境下自动安全回退到内存态默认值。
class RossiSettingsUiController extends ChangeNotifier {
  RossiSettingsUiController._();

  static final RossiSettingsUiController instance =
      RossiSettingsUiController._();

  static const _kUseLegacyUi = 'rossi.settings.useLegacyUi';
  static const _kSidebarCollapsed = 'rossi.settings.sidebarCollapsed';
  static const _kSidebarOrder = 'rossi.settings.sidebarOrder';

  bool _useLegacySettingsUi = false;
  bool _sidebarCollapsed = false;
  List<String> _sidebarOrder = const <String>[];
  bool _initialized = false;

  /// `false` = 新版设置 UI（Ptilo 同款 Bento 可折叠侧栏 + 实时预览连线 + 自由画布）；
  /// `true` = 一键回退到老版 Rossi 经典双栏树形设置 UI。
  bool get useLegacySettingsUi => _useLegacySettingsUi;

  /// 桌面/平板下新版设置侧栏是否收起为 `VenireSidebar` 图标轨。
  bool get sidebarCollapsed => _sidebarCollapsed;

  /// 用户自定义的收起态侧栏顺序（条目 ID 列表）。
  List<String> get sidebarOrder => _sidebarOrder;

  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      _useLegacySettingsUi = prefs.getBool(_kUseLegacyUi) ?? false;
      _sidebarCollapsed = prefs.getBool(_kSidebarCollapsed) ?? false;
      final rawOrder = prefs.getString(_kSidebarOrder);
      if (rawOrder != null && rawOrder.isNotEmpty) {
        final decoded = jsonDecode(rawOrder);
        if (decoded is List) {
          _sidebarOrder = decoded.whereType<String>().toList(growable: false);
        }
      }
      notifyListeners();
    } catch (_) {
      // 测试环境或无 SharedPreferences 实现时保持默认值。
    }
  }

  void setUseLegacySettingsUi(bool value) {
    if (_useLegacySettingsUi == value) return;
    _useLegacySettingsUi = value;
    _save((prefs) => prefs.setBool(_kUseLegacyUi, value));
    notifyListeners();
  }

  void toggleLegacySettingsUi() =>
      setUseLegacySettingsUi(!_useLegacySettingsUi);

  void setSidebarCollapsed(bool value) {
    if (_sidebarCollapsed == value) return;
    _sidebarCollapsed = value;
    _save((prefs) => prefs.setBool(_kSidebarCollapsed, value));
    notifyListeners();
  }

  void toggleSidebarCollapsed() => setSidebarCollapsed(!_sidebarCollapsed);

  void setSidebarOrder(List<String> order) {
    final next = List<String>.unmodifiable(order);
    if (listEquals(_sidebarOrder, next)) return;
    _sidebarOrder = next;
    _save((prefs) => prefs.setString(_kSidebarOrder, jsonEncode(next)));
    notifyListeners();
  }

  @visibleForTesting
  void resetForTest({
    bool useLegacySettingsUi = false,
    bool sidebarCollapsed = false,
    List<String> sidebarOrder = const <String>[],
  }) {
    _initialized = false;
    _useLegacySettingsUi = useLegacySettingsUi;
    _sidebarCollapsed = sidebarCollapsed;
    _sidebarOrder = List<String>.unmodifiable(sidebarOrder);
    notifyListeners();
  }

  void _save(Future<void> Function(SharedPreferences prefs) action) {
    unawaited(SharedPreferences.getInstance().then(action).catchError((_) {}));
  }
}
