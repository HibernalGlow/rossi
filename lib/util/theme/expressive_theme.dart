import 'package:material_ui/material_ui.dart';
import 'package:zephyr/util/theme/expressive_theme_controller.dart';
import 'package:zephyr/widgets/expressive/expressive_shape.dart';

/// Material 3 Expressive 统一色板生成入口。
///
/// 支持全部 8 种 [ExpressivePaletteStyle]（默认 `expressive`）与 `contrastLevel`（-1.0..1.0），
/// 1:1 对齐 Ptilo 的动态配色架构。
ColorScheme expressiveColorSchemeFromSeed({
  required Color seedColor,
  required Brightness brightness,
  ExpressivePaletteStyle? paletteStyle,
  double? contrastLevel,
}) {
  final controller = ExpressiveThemeController.instance;
  final effectiveStyle = paletteStyle ?? controller.paletteStyle;
  final effectiveContrast =
      (contrastLevel ?? controller.contrastLevel).clamp(-1.0, 1.0);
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
    headlineSmall: base.headlineSmall?.copyWith(
      fontWeight: FontWeight.w700,
    ),
    titleLarge: base.titleLarge?.copyWith(
      fontWeight: FontWeight.w700,
    ),
    titleMedium: base.titleMedium?.copyWith(
      fontWeight: FontWeight.w600,
    ),
    labelLarge: base.labelLarge?.copyWith(
      fontWeight: FontWeight.w600,
      letterSpacing: 0.1,
    ),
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
  final base = isDark ? ThemeData.dark() : ThemeData.light();
  final expressiveTextTheme = applyExpressiveTypography(textTheme);
  final expressivePrimaryTextTheme = applyExpressiveTypography(primaryTextTheme);
  final scaffoldBg = isDark && isAMOLED ? Colors.black : colorScheme.surface;

  return base.copyWith(
    useMaterial3: true,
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
