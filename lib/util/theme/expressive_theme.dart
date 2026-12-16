import 'package:flutter/material.dart' as flutter;
import 'package:material_ui/material_ui.dart';
import 'package:venire_design_system/venire_design_system.dart';
import 'package:zephyr/util/theme/expressive_theme_controller.dart';
import 'package:zephyr/widgets/expressive/expressive_shape.dart';

/// 将 Rossi 的 Material 3 Expressive [ColorScheme] 映射为 [CalmColors] 扩展令牌。
///
/// 这样在默认 Expressive 主题下，所有上游 CalmUI 基础组件（CalmButton / CalmDialog /
/// CalmCard / CalmEmptyState / CalmTextField 等）都能零割裂跟随 Rossi 色板与主题色。
CalmColors calmColorsFromExpressiveScheme(
  ColorScheme scheme, {
  bool isAMOLED = false,
  CalmDensity density = CalmDensity.compact,
}) {
  final isDark = scheme.brightness == Brightness.dark;
  final bg = isDark && isAMOLED ? Colors.black : scheme.surface;
  final surface = isDark && isAMOLED
      ? const Color(0xFF101216)
      : scheme.surfaceContainerLow;
  final surface2 = isDark && isAMOLED
      ? const Color(0xFF181B21)
      : scheme.surfaceContainerHigh;
  final hoverOverlay = isDark
      ? Colors.white.withValues(alpha: 0.06)
      : scheme.onSurface.withValues(alpha: 0.05);
  return CalmColors(
    bg: bg,
    surface: surface,
    surface2: surface2,
    surfaceHover: Color.alphaBlend(hoverOverlay, surface2),
    border: scheme.outlineVariant.withValues(alpha: isDark ? 0.35 : 0.45),
    borderStrong: scheme.outline.withValues(alpha: isDark ? 0.50 : 0.45),
    text: scheme.onSurface,
    text2: scheme.onSurfaceVariant,
    text3: scheme.onSurfaceVariant.withValues(alpha: 0.72),
    accent: scheme.primary,
    accentFg: scheme.onPrimary,
    accentSoft: scheme.primaryContainer.withValues(alpha: isDark ? 0.45 : 0.65),
    accentBorder: scheme.primary.withValues(alpha: 0.35),
    success: isDark ? const Color(0xFF4ADE80) : const Color(0xFF10B981),
    successSoft: (isDark ? const Color(0xFF4ADE80) : const Color(0xFF10B981))
        .withValues(alpha: isDark ? 0.16 : 0.12),
    warning: isDark ? const Color(0xFFFBBF24) : const Color(0xFFD97706),
    warningSoft: (isDark ? const Color(0xFFFBBF24) : const Color(0xFFF59E0B))
        .withValues(alpha: 0.16),
    danger: scheme.error,
    dangerSoft: scheme.errorContainer.withValues(alpha: isDark ? 0.35 : 0.60),
    shadowColor: scheme.shadow,
    density: density,
  );
}

/// 将当前激活的 [Theme]（`material_ui`）色板同步为 `flutter.Theme` 的 [CalmColors] 扩展，
/// 挂在 [MaterialUiCompatibilityBridge] 内部，使 `context.calm` 在所有主题/AMOLED/暗色模式下
/// 都能准确读取到当前主题色板。
class CalmColorsThemeBridge extends StatelessWidget {
  const CalmColorsThemeBridge({
    super.key,
    required this.child,
    this.isAMOLED = false,
  });

  final Widget child;
  final bool isAMOLED;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final flutterTheme = flutter.Theme.of(context);
    final calmColors = calmColorsFromExpressiveScheme(
      scheme,
      isAMOLED: isAMOLED,
    );
    final mergedExtensions = flutterTheme.extensions.values
        .where((ext) => ext is! CalmColors)
        .followedBy([calmColors])
        .toList();
    return flutter.Theme(
      data: flutterTheme.copyWith(extensions: mergedExtensions),
      child: child,
    );
  }
}

/// Material 3 Expressive 统一色板生成入口。
///
/// 支持全部 8 种 [ExpressivePaletteStyle]（默认 `tonalSpot`）与 `contrastLevel`（-1.0..1.0），
/// 1:1 对齐 Ptilo 的动态配色架构。
ColorScheme expressiveColorSchemeFromSeed({
  required Color seedColor,
  required Brightness brightness,
  ExpressivePaletteStyle? paletteStyle,
  double? contrastLevel,
}) {
  final controller = ExpressiveThemeController.instance;
  final effectiveStyle = paletteStyle ?? controller.paletteStyle;
  final effectiveContrast = (contrastLevel ?? controller.contrastLevel).clamp(
    -1.0,
    1.0,
  );
  return ColorScheme.fromSeed(
    seedColor: seedColor,
    brightness: brightness,
    dynamicSchemeVariant: effectiveStyle.variant,
    contrastLevel: effectiveContrast,
  );
}

/// 为 Material 3 Expressive 强化标题与标签字重对比，保持正文可读性。
TextTheme applyExpressiveTypography(TextTheme base) {
  return base.copyWith(
    displaySmall: base.displaySmall?.copyWith(
      fontWeight: FontWeight.w700,
      letterSpacing: -0.25,
    ),
    headlineLarge: base.headlineLarge?.copyWith(
      fontWeight: FontWeight.w700,
      letterSpacing: -0.2,
    ),
    headlineMedium: base.headlineMedium?.copyWith(
      fontWeight: FontWeight.w700,
      letterSpacing: -0.15,
    ),
    headlineSmall: base.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
    titleLarge: base.titleLarge?.copyWith(fontWeight: FontWeight.w700),
    titleMedium: base.titleMedium?.copyWith(fontWeight: FontWeight.w600),
    labelLarge: base.labelLarge?.copyWith(
      fontWeight: FontWeight.w600,
      letterSpacing: 0.1,
    ),
  );
}

/// 按当前激活的界面设计语言构建应用级 [ThemeData]：
/// - 默认 [AppUiThemeStyle.expressive]：Rossi MD3 Expressive 主题 + 同步桥接的 [CalmColors] 扩展；
/// - 可选 [AppUiThemeStyle.energy]：直接复用 `venire_design_system` 的 [VenireEnergyTheme.buildThemeData] + 桥接 [CalmColors]；
/// - 可选 [AppUiThemeStyle.calm]：上游原版 [CalmTheme.build]。
ThemeData buildAppThemeData({
  required ColorScheme expressiveColorScheme,
  required Color calmSeedColor,
  required TextTheme Function(TextTheme) textThemeTransform,
  required bool eInkEnabled,
  bool isAMOLED = false,
  AppUiThemeStyle? uiThemeStyle,
  bool useResolvedColorScheme = false,
}) {
  final effectiveStyle =
      uiThemeStyle ?? ExpressiveThemeController.instance.uiThemeStyle;
  final brightness = expressiveColorScheme.brightness;
  if (effectiveStyle == AppUiThemeStyle.energy) {
    final energyFlutter = VenireEnergyTheme.buildThemeData(
      brightness: brightness,
      amoledBlack: isAMOLED,
    );
    final energyScheme = toMaterialUiColorScheme(energyFlutter.colorScheme);
    final baseTheme = brightness == Brightness.dark
        ? ThemeData.dark()
        : ThemeData.light();
    final built = buildExpressiveThemeData(
      colorScheme: energyScheme,
      textTheme: textThemeTransform(baseTheme.textTheme),
      primaryTextTheme: textThemeTransform(baseTheme.primaryTextTheme),
      eInkEnabled: eInkEnabled,
      isAMOLED: isAMOLED,
    );
    final isDark = brightness == Brightness.dark;
    return built.copyWith(
      scaffoldBackgroundColor: energyScheme.surface,
      cardColor: isDark ? const Color(0xFF0A0B0E) : Colors.white,
      cardTheme: built.cardTheme.copyWith(
        color: isDark ? const Color(0xFF0A0B0E) : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: ExpressiveShapeTokens.radiusLg,
          side: BorderSide(color: energyScheme.outlineVariant),
        ),
      ),
      dialogTheme: built.dialogTheme.copyWith(
        backgroundColor: isDark ? const Color(0xFF101216) : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: ExpressiveShapeTokens.radiusHero,
          side: BorderSide(color: energyScheme.outlineVariant),
        ),
      ),
    );
  }
  if (effectiveStyle == AppUiThemeStyle.calm) {
    return toMaterialUiThemeData(
      CalmTheme.build(
        brightness: brightness,
        seedColor: calmSeedColor,
        isAmoled: isAMOLED,
        colorScheme: useResolvedColorScheme
            ? fromMaterialUiColorScheme(expressiveColorScheme)
            : null,
        colors: useResolvedColorScheme
            ? calmColorsFromExpressiveScheme(
                expressiveColorScheme,
                isAMOLED: isAMOLED,
              )
            : null,
        textThemeTransform: (base) => fromMaterialUiTextTheme(
          textThemeTransform(toMaterialUiTextTheme(base)),
        ),
      ),
    );
  }
  final baseTheme = brightness == Brightness.dark
      ? ThemeData.dark()
      : ThemeData.light();
  return buildExpressiveThemeData(
    colorScheme: expressiveColorScheme,
    textTheme: textThemeTransform(baseTheme.textTheme),
    primaryTextTheme: textThemeTransform(baseTheme.primaryTextTheme),
    eInkEnabled: eInkEnabled,
    isAMOLED: isAMOLED,
  );
}

/// 构建全局一致的 Material 3 Expressive [ThemeData]（明暗两套共用同一套规范）。
///
/// 核心原则：
/// - 用 `surfaceContainerLowest` → `surfaceContainerHighest` 色阶建立层级，而非重投影或粗线框；
/// - 形状分级严格对齐 [ExpressiveShapeTokens]（卡片 20dp、弹窗/底部表单 28dp、按钮/胶囊全圆角）；
/// - 兼容墨水屏（去水波纹）与 AMOLED 纯黑底。
ThemeData buildExpressiveThemeData({
  required ColorScheme colorScheme,
  required TextTheme textTheme,
  required TextTheme primaryTextTheme,
  required bool eInkEnabled,
  bool isAMOLED = false,
}) {
  final isDark = colorScheme.brightness == Brightness.dark;
  final expressiveTextTheme = applyExpressiveTypography(textTheme);
  final expressivePrimaryTextTheme = applyExpressiveTypography(
    primaryTextTheme,
  );
  final scaffoldBg = isDark && isAMOLED ? Colors.black : colorScheme.surface;

  return ThemeData(
    useMaterial3: true,
    brightness: colorScheme.brightness,
    splashFactory: eInkEnabled ? NoSplash.splashFactory : null,
    primaryColor: colorScheme.primary,
    colorScheme: colorScheme,
    scaffoldBackgroundColor: scaffoldBg,
    cardColor: colorScheme.surfaceContainerLow,
    canvasColor: colorScheme.surfaceContainer,
    textTheme: expressiveTextTheme,
    primaryTextTheme: expressivePrimaryTextTheme,
    appBarTheme: AppBarTheme(
      backgroundColor: scaffoldBg,
      foregroundColor: colorScheme.onSurface,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      elevation: 0,
      titleTextStyle: expressiveTextTheme.titleLarge?.copyWith(
        color: colorScheme.onSurface,
        fontWeight: FontWeight.w700,
      ),
    ),
    cardTheme: CardThemeData(
      color: colorScheme.surfaceContainerLow,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: const RoundedRectangleBorder(
        borderRadius: ExpressiveShapeTokens.radiusLg,
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: colorScheme.surfaceContainerHigh,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: const RoundedRectangleBorder(
        borderRadius: ExpressiveShapeTokens.radiusHero,
      ),
      titleTextStyle: expressiveTextTheme.headlineSmall?.copyWith(
        color: colorScheme.onSurface,
        fontWeight: FontWeight.w700,
      ),
      contentTextStyle: expressiveTextTheme.bodyMedium?.copyWith(
        color: colorScheme.onSurfaceVariant,
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: colorScheme.surfaceContainerLow,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      showDragHandle: true,
      dragHandleColor: colorScheme.outlineVariant,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(ExpressiveShapeTokens.hero),
        ),
      ),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: colorScheme.surfaceContainerHigh,
      surfaceTintColor: Colors.transparent,
      elevation: 3,
      shape: const RoundedRectangleBorder(
        borderRadius: ExpressiveShapeTokens.radiusLg,
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: colorScheme.surfaceContainerLow,
      selectedColor: colorScheme.secondaryContainer,
      disabledColor: colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
      side: BorderSide(
        color: colorScheme.outlineVariant.withValues(alpha: 0.55),
      ),
      shape: const StadiumBorder(),
      labelStyle: expressiveTextTheme.labelLarge?.copyWith(
        color: colorScheme.onSurfaceVariant,
      ),
      secondaryLabelStyle: expressiveTextTheme.labelLarge?.copyWith(
        color: colorScheme.onSecondaryContainer,
        fontWeight: FontWeight.w700,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: const StadiumBorder(),
        minimumSize: const Size(0, 44),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        textStyle: expressiveTextTheme.labelLarge,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        shape: const StadiumBorder(),
        minimumSize: const Size(0, 44),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        side: BorderSide(color: colorScheme.outline),
        textStyle: expressiveTextTheme.labelLarge,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        shape: const StadiumBorder(),
        minimumSize: const Size(0, 40),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        textStyle: expressiveTextTheme.labelLarge,
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        shape: const WidgetStatePropertyAll(StadiumBorder()),
        side: WidgetStatePropertyAll(
          BorderSide(color: colorScheme.outlineVariant),
        ),
        backgroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return colorScheme.secondaryContainer;
          }
          return colorScheme.surfaceContainerLow;
        }),
        foregroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return colorScheme.onSecondaryContainer;
          }
          return colorScheme.onSurfaceVariant;
        }),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: colorScheme.surfaceContainerHigh,
      border: const OutlineInputBorder(
        borderRadius: ExpressiveShapeTokens.radiusMd,
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: ExpressiveShapeTokens.radiusMd,
        borderSide: BorderSide(
          color: colorScheme.outlineVariant.withValues(alpha: 0.35),
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: ExpressiveShapeTokens.radiusMd,
        borderSide: BorderSide(color: colorScheme.primary, width: 1.5),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: colorScheme.inverseSurface,
      contentTextStyle: expressiveTextTheme.bodyMedium?.copyWith(
        color: colorScheme.onInverseSurface,
      ),
      shape: const RoundedRectangleBorder(
        borderRadius: ExpressiveShapeTokens.radiusMd,
      ),
    ),
    dividerTheme: DividerThemeData(
      color: colorScheme.outlineVariant.withValues(alpha: 0.45),
      thickness: 0.5,
      space: 1,
    ),
    tabBarTheme: TabBarThemeData(
      dividerColor: Colors.transparent,
      indicatorSize: TabBarIndicatorSize.tab,
      labelStyle: expressiveTextTheme.titleSmall?.copyWith(
        fontWeight: FontWeight.w700,
      ),
      unselectedLabelStyle: expressiveTextTheme.titleSmall?.copyWith(
        fontWeight: FontWeight.w500,
      ),
    ),
    navigationRailTheme: NavigationRailThemeData(
      backgroundColor: scaffoldBg,
      indicatorColor: colorScheme.secondaryContainer,
      indicatorShape: const StadiumBorder(),
      selectedIconTheme: IconThemeData(color: colorScheme.onSecondaryContainer),
      unselectedIconTheme: IconThemeData(color: colorScheme.onSurfaceVariant),
      selectedLabelTextStyle: expressiveTextTheme.labelMedium?.copyWith(
        color: colorScheme.onSurface,
        fontWeight: FontWeight.w700,
      ),
      unselectedLabelTextStyle: expressiveTextTheme.labelMedium?.copyWith(
        color: colorScheme.onSurfaceVariant,
      ),
    ),
  );
}
