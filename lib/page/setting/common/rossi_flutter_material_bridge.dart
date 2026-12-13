// ignore: deprecated_member_use
import 'package:flutter/material.dart' as fm;
import 'package:material_ui/material_ui.dart' as mui;
import 'package:flutter/widgets.dart';

/// 将 `package:material_ui` 的主题与材质上下文无损桥接到 `package:flutter/material.dart`，
/// 确保共享的 `venire_settings_kit` 与 `venire_design_system` 组件（如 `VenireSettingsLivePreview`、
/// `VenireSidebar`、`VenireSettingSearchBar`）在 Rossi 的 `material_ui` 应用与测试中
/// 始终拥有正确的 `ThemeData`、`Material` 祖先与 `MaterialLocalizations`。
class RossiFlutterMaterialBridge extends StatelessWidget {
  const RossiFlutterMaterialBridge({super.key, required this.child});

  final Widget child;

  static fm.ColorScheme _bridgeColorScheme(mui.ColorScheme s) {
    return fm.ColorScheme(
      brightness: s.brightness,
      primary: s.primary,
      onPrimary: s.onPrimary,
      primaryContainer: s.primaryContainer,
      onPrimaryContainer: s.onPrimaryContainer,
      primaryFixed: s.primaryFixed,
      primaryFixedDim: s.primaryFixedDim,
      onPrimaryFixed: s.onPrimaryFixed,
      onPrimaryFixedVariant: s.onPrimaryFixedVariant,
      secondary: s.secondary,
      onSecondary: s.onSecondary,
      secondaryContainer: s.secondaryContainer,
      onSecondaryContainer: s.onSecondaryContainer,
      secondaryFixed: s.secondaryFixed,
      secondaryFixedDim: s.secondaryFixedDim,
      onSecondaryFixed: s.onSecondaryFixed,
      onSecondaryFixedVariant: s.onSecondaryFixedVariant,
      tertiary: s.tertiary,
      onTertiary: s.onTertiary,
      tertiaryContainer: s.tertiaryContainer,
      onTertiaryContainer: s.onTertiaryContainer,
      tertiaryFixed: s.tertiaryFixed,
      tertiaryFixedDim: s.tertiaryFixedDim,
      onTertiaryFixed: s.onTertiaryFixed,
      onTertiaryFixedVariant: s.onTertiaryFixedVariant,
      error: s.error,
      onError: s.onError,
      errorContainer: s.errorContainer,
      onErrorContainer: s.onErrorContainer,
      surface: s.surface,
      onSurface: s.onSurface,
      surfaceDim: s.surfaceDim,
      surfaceBright: s.surfaceBright,
      surfaceContainerLowest: s.surfaceContainerLowest,
      surfaceContainerLow: s.surfaceContainerLow,
      surfaceContainer: s.surfaceContainer,
      surfaceContainerHigh: s.surfaceContainerHigh,
      surfaceContainerHighest: s.surfaceContainerHighest,
      onSurfaceVariant: s.onSurfaceVariant,
      outline: s.outline,
      outlineVariant: s.outlineVariant,
      shadow: s.shadow,
      scrim: s.scrim,
      inverseSurface: s.inverseSurface,
      onInverseSurface: s.onInverseSurface,
      inversePrimary: s.inversePrimary,
      surfaceTint: s.surfaceTint,
    );
  }

  @override
  Widget build(BuildContext context) {
    final muiTheme = mui.Theme.of(context);
    final fmScheme = _bridgeColorScheme(muiTheme.colorScheme);
    final fmTheme = fm.ThemeData(
      useMaterial3: true,
      colorScheme: fmScheme,
      brightness: fmScheme.brightness,
    );

    Widget content = fm.Theme(
      data: fmTheme,
      child: fm.Material(type: fm.MaterialType.transparency, child: child),
    );

    final hasFmLocalizations =
        Localizations.of<fm.MaterialLocalizations>(
          context,
          fm.MaterialLocalizations,
        ) !=
        null;
    if (!hasFmLocalizations) {
      content = Localizations.override(
        context: context,
        delegates: const [fm.DefaultMaterialLocalizations.delegate],
        child: content,
      );
    }
    return content;
  }
}
