// 主题「形状」维度的载体：面板基准圆角 + Expressive 形状系统风格。

import 'package:flutter/widgets.dart';
import 'package:zephyr/widgets/motion/motion_level.dart';

/// 没有导入主题（或主题没给 `--radius`）时的面板基准圆角。
const double kDefaultPanelRadius = 16;

/// 把主题的形状参数带进 widget 树，挂在 `MaterialApp.builder` 的最外层。
@immutable
class ThemeShapeScope extends InheritedWidget {
  const ThemeShapeScope({
    super.key,
    required this.radius,
    this.style = ExpressiveShapeStyle.expressive,
    required super.child,
  });

  /// 面板基准圆角（px）。
  final double radius;

  /// MD3 Expressive 形状系统风格档位。
  final ExpressiveShapeStyle style;

  static ThemeShapeScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ThemeShapeScope>();

  @override
  bool updateShouldNotify(covariant ThemeShapeScope oldWidget) =>
      oldWidget.radius != radius || oldWidget.style != style;
}

/// 当前主题的面板基准圆角。
double themeRadius(
  BuildContext? context, {
  double fallback = kDefaultPanelRadius,
}) {
  if (context == null) return fallback;
  return ThemeShapeScope.maybeOf(context)?.radius ?? fallback;
}

/// 当前生效的 MD3 Expressive 形状系统风格档位。
ExpressiveShapeStyle themeShapeStyle(BuildContext? context) {
  if (context == null) return activeExpressiveShapeStyle;
  return ThemeShapeScope.maybeOf(context)?.style ?? activeExpressiveShapeStyle;
}
