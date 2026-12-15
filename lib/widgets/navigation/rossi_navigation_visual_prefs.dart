import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:venire_design_system/venire_design_system.dart';
import 'package:zephyr/widgets/navigation/navigation_entries.dart';

/// 轻量持久化的 Rossi 导航视觉偏好（层叠系统形状、EnergyUI 家族色、底栏风格）。
///
/// 独立于 Freezed `NavigationSettingState`，避免跨子模块改动生成文件，
/// 同时与 `VenireNavigationCustomizationDialog` / `VenireSidebar` /
/// `VenireFloatingNavigation` 保持 1:1 契约一致。
class RossiNavigationVisualPrefs extends ChangeNotifier {
  RossiNavigationVisualPrefs._();

  static final RossiNavigationVisualPrefs instance =
      RossiNavigationVisualPrefs._();

  static const _kLayeredIconsKey = 'rossi.nav.layeredIcons.v1';
  static const _kLayersKey = 'rossi.nav.layers.v1';
  static const _kDockStyleKey = 'rossi.nav.dockStyle.v1';
  static const _kDockLabelModeKey = 'rossi.nav.dockLabelMode.v1';

  bool _loaded = false;
  bool _layeredIcons = true;
  Map<String, VenireNavigationLayers> _customLayers = const {};
  VenireDockStyle _dockStyle = VenireDockStyle.expressiveFloating;
  VenireDockLabelMode _dockLabelMode = VenireDockLabelMode.selectedOnly;

  bool get layeredIcons => _layeredIcons;
  Map<String, VenireNavigationLayers> get customLayers => _customLayers;
  VenireDockStyle get dockStyle => _dockStyle;
  VenireDockLabelMode get dockLabelMode => _dockLabelMode;

  Future<void> ensureLoaded() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final storedLayered = prefs.getBool(_kLayeredIconsKey);
      if (storedLayered != null) {
        _layeredIcons = storedLayered;
      }
      final rawLayers = prefs.getString(_kLayersKey);
      if (rawLayers != null && rawLayers.isNotEmpty) {
        final decoded = jsonDecode(rawLayers);
        _customLayers = VenireNavigationLayers.decode(decoded);
      }
      final rawStyle = prefs.getString(_kDockStyleKey);
      if (rawStyle != null) {
        for (final s in VenireDockStyle.values) {
          if (s.name == rawStyle) {
            _dockStyle = s;
            break;
          }
        }
      }
      final rawLabelMode = prefs.getString(_kDockLabelModeKey);
      if (rawLabelMode != null) {
        for (final m in VenireDockLabelMode.values) {
          if (m.name == rawLabelMode) {
            _dockLabelMode = m;
            break;
          }
        }
      }
      notifyListeners();
    } catch (_) {
      // 无 SharedPreferences 环境（如纯组件单测）静默使用内存默认值。
    }
  }

  VenireNavigationLayers defaultLayersFor(NavigationEntryId id) {
    return VenireNavigationLayers.forId('rossi.${id.name}').copyWith(
      overlap: true,
      randomOnSelect: true,
    );
  }

  Map<String, VenireNavigationLayers> resolvedLayersMap(
    Iterable<NavigationEntryId> entries,
  ) {
    return {
      for (final id in entries)
        id.name: _customLayers[id.name] ?? defaultLayersFor(id),
    };
  }

  void updateFromDraft({
    required bool layeredIcons,
    required Map<String, VenireNavigationLayers> layers,
  }) {
    final cleaned = <String, VenireNavigationLayers>{};
    for (final entry in layers.entries) {
      cleaned[entry.key] = entry.value;
    }
    _layeredIcons = layeredIcons;
    _customLayers = Map.unmodifiable(cleaned);
    notifyListeners();
    unawaited(_persistVisuals());
  }

  void setDockStyle(VenireDockStyle style) {
    if (_dockStyle == style) return;
    _dockStyle = style;
    notifyListeners();
    unawaited(_persistDock());
  }

  void setDockLabelMode(VenireDockLabelMode mode) {
    if (_dockLabelMode == mode) return;
    _dockLabelMode = mode;
    notifyListeners();
    unawaited(_persistDock());
  }

  Future<void> _persistVisuals() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_kLayeredIconsKey, _layeredIcons);
      final encoded = {
        for (final entry in _customLayers.entries)
          entry.key: entry.value.toJson(),
      };
      await prefs.setString(_kLayersKey, jsonEncode(encoded));
    } catch (_) {}
  }

  Future<void> _persistDock() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kDockStyleKey, _dockStyle.name);
      await prefs.setString(_kDockLabelModeKey, _dockLabelMode.name);
    } catch (_) {}
  }
}

/// 为每个 Rossi 导航条目分配稳定的 EnergyUI 色彩家族。
VenireEnergyAccentFamily energyFamilyForRossiEntry(NavigationEntryId id) =>
    switch (id) {
      NavigationEntryId.pluginHome => VenireEnergyAccentFamily.blue,
      NavigationEntryId.pluginCloudFavorite => VenireEnergyAccentFamily.cyan,
      NavigationEntryId.bookshelf => VenireEnergyAccentFamily.green,
      NavigationEntryId.discover => VenireEnergyAccentFamily.yellow,
      NavigationEntryId.more => VenireEnergyAccentFamily.violet,
      NavigationEntryId.workspace => VenireEnergyAccentFamily.cyan,
      NavigationEntryId.openLocalComic => VenireEnergyAccentFamily.green,
      NavigationEntryId.gpuPresent => VenireEnergyAccentFamily.red,
      NavigationEntryId.search => VenireEnergyAccentFamily.blue,
      NavigationEntryId.customizeNavigation => VenireEnergyAccentFamily.violet,
    };
