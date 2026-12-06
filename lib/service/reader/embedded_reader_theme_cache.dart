import 'package:flutter/material.dart' as flutter show ColorScheme, ThemeMode;
import 'package:material_ui/material_ui.dart';
import 'package:venire_design_system/venire_design_system.dart'
    show VenireColorScope, toMaterialUiColorScheme;
import 'package:zephyr/util/theme/expressive_theme.dart';

/// 嵌入式 Rossi 阅读器的外部配色与主题缓存（ADR-0015）。
///
/// 为什么需要单独缓存配色与已编译的 `ThemeData`：
/// 1. 宿主（如 Ptilo）只需在启动、主题切换或首次打开阅读器时传入一次配色，
///    后续即使在脱离 `VenireColorScope` 的独立路由或不传配色参数的情况下再次打开阅读器，
///    也能直接复用已缓存的色板，避免每次调用都显式传递整套 `ColorScheme`；
/// 2. `buildAppThemeData` 会构造完整的排版、组件样式与 MD3E 扩展，每次 `build` 重复执行
///    会明显拖慢阅读器打开首帧；按色板指纹与墨水屏状态缓存编译产物后，二次打开可 O(1) 命中。
final class EmbeddedReaderThemeCache {
  EmbeddedReaderThemeCache._();

  static final EmbeddedReaderThemeCache instance = EmbeddedReaderThemeCache._();

  flutter.ColorScheme? _lightScheme;
  flutter.ColorScheme? _darkScheme;
  flutter.ColorScheme? _overrideScheme;
  flutter.ThemeMode? _themeMode;

  int? _cachedKey;
  ThemeData? _cachedThemeData;

  bool get hasCachedPalette =>
      _overrideScheme != null || _lightScheme != null || _darkScheme != null;

  /// 更新并缓存外部传入的配色方案。
  ///
  /// - 传入 [lightScheme]/[darkScheme] 时会同时保留双模式色板，随系统或宿主暗色模式自动切换；
  /// - 仅传入单一 [colorScheme] 时按当前调用方色板覆盖，直至下次显式更新或宿主色板变更。
  void cachePalette({
    flutter.ColorScheme? colorScheme,
    flutter.ColorScheme? lightScheme,
    flutter.ColorScheme? darkScheme,
    flutter.ThemeMode? themeMode,
  }) {
    var changed = false;
    if (lightScheme != null && lightScheme != _lightScheme) {
      _lightScheme = lightScheme;
      _overrideScheme = null;
      changed = true;
    }
    if (darkScheme != null && darkScheme != _darkScheme) {
      _darkScheme = darkScheme;
      _overrideScheme = null;
      changed = true;
    }
    if (colorScheme != null && colorScheme != _overrideScheme) {
      _overrideScheme = colorScheme;
      if (colorScheme.brightness == Brightness.dark) {
        _darkScheme ??= colorScheme;
      } else {
        _lightScheme ??= colorScheme;
      }
      changed = true;
    }
    if (themeMode != null && themeMode != _themeMode) {
      _themeMode = themeMode;
      changed = true;
    }
    if (changed) {
      _cachedKey = null;
      _cachedThemeData = null;
    }
  }

  /// 清空缓存（供测试或重置主题使用）。
  void clear() {
    _lightScheme = null;
    _darkScheme = null;
    _overrideScheme = null;
    _themeMode = null;
    _cachedKey = null;
    _cachedThemeData = null;
  }

  /// 解析当前应生效的 `ThemeData` 并命中或写入缓存。
  ///
  /// 优先级：显式传入的 [incomingColorScheme] > 当前上下文中的 `VenireColorScope` >
  /// 历史缓存的色板（因此后续调用方无需每次重复传参）。
  ThemeData? resolveThemeData(
    BuildContext context, {
    flutter.ColorScheme? incomingColorScheme,
    required bool eInkEnabled,
  }) {
    if (incomingColorScheme != null) {
      cachePalette(colorScheme: incomingColorScheme);
    } else {
      final host = VenireColorScope.maybeOf(context);
      if (host != null) {
        cachePalette(
          lightScheme: host.colors.light,
          darkScheme: host.colors.dark,
          themeMode: host.themeMode,
        );
      }
    }

    final resolved = _selectScheme(context);
    if (resolved == null) return null;

    final key = Object.hash(
      resolved.brightness,
      resolved.primary.toARGB32(),
      resolved.secondary.toARGB32(),
      resolved.tertiary.toARGB32(),
      resolved.surface.toARGB32(),
      resolved.surfaceContainerLow.toARGB32(),
      resolved.surfaceContainerHigh.toARGB32(),
      resolved.secondaryContainer.toARGB32(),
      eInkEnabled,
    );
    if (_cachedKey == key && _cachedThemeData != null) {
      return _cachedThemeData;
    }

    final built = buildAppThemeData(
      expressiveColorScheme: toMaterialUiColorScheme(resolved),
      calmSeedColor: resolved.primary,
      textThemeTransform: (theme) => theme,
      eInkEnabled: eInkEnabled,
      useResolvedColorScheme: true,
    );
    _cachedKey = key;
    _cachedThemeData = built;
    return built;
  }

  flutter.ColorScheme? _selectScheme(BuildContext context) {
    if (_overrideScheme != null) return _overrideScheme;
    if (_lightScheme == null && _darkScheme == null) return null;
    final mode = _themeMode ?? flutter.ThemeMode.system;
    final dark = switch (mode) {
      flutter.ThemeMode.dark => true,
      flutter.ThemeMode.light => false,
      flutter.ThemeMode.system =>
        MediaQuery.platformBrightnessOf(context) == Brightness.dark,
    };
    return dark ? (_darkScheme ?? _lightScheme) : (_lightScheme ?? _darkScheme);
  }
}
