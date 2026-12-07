import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:path_parsing/path_parsing.dart';
import 'package:zephyr/service/app_icon/app_icon_controller.dart';

/// 源自 `poc/mask-upright.svg` 的品牌面具矢量路径（`fill-rule="evenodd"`，含双尖角与眼部镂空）。
const String kBrandMaskSvgPath =
    'M 69.89,412.80 '
    'C 52.57,402.92 38.15,384.62 33.10,350.38 '
    'C 25.84,301.47 46.33,259.52 82.49,228.78 '
    'C 108.48,203.59 142.40,185.60 172.80,185.60 '
    'L 403.36,185.60 '
    'L 496.51,32.00 '
    'L 578.98,185.60 '
    'L 675.42,32.00 '
    'C 711.57,127.45 743.51,205.32 761.88,274.57 '
    'C 778.08,326.72 756.63,375.63 730.08,412.80 '
    'Z '
    'M 429.13,237.41 '
    'L 537.20,323.82 '
    'C 534.10,342.39 525.06,355.78 507.11,361.76 '
    'C 474.06,373.93 444.97,363.73 428.51,336.24 '
    'C 417.77,318.50 416.70,277.09 429.13,237.41 '
    'Z '
    'M 591.75,329.47 '
    'L 696.56,246.02 '
    'C 707.80,274.26 708.70,310.21 693.80,338.80 '
    'C 680.41,364.35 655.99,378.17 633.01,372.73 '
    'C 615.68,368.42 602.28,351.78 591.75,329.47 '
    'Z';

/// 跟随全局 MD3 Expressive 主题色动态着色的品牌图标组件。
///
/// 两种样式：
/// - [RossiAppIconStyle.wolf]（默认）：直接绘制 `poc/mask-upright.svg` 的矢量面具
///   与超椭圆（squircle）底板，替代静态位图 `asset/image/app-icon.png`；
/// - [RossiAppIconStyle.expressive]：绘制 `poc/rossi-expressive.svg` 的倾斜漫画页
///   与破框呼喊气泡（见 [ExpressiveBrandAppIconPainter]）。
///
/// 两种样式都**只消费宿主 `ColorScheme` 角色**，不写死任何品牌色值，因此会随
/// 动态取色 / 种子色 / 明暗模式实时同步。
///
/// [styleOverride] 为 null 时跟随 [AppIconController.effectiveInternalIcon]
/// 实时切换，调用方（更多页、关于页）无需改动即可响应设置里的改动。
class BrandAppIcon extends StatelessWidget {
  const BrandAppIcon({
    super.key,
    this.size = 88,
    this.foregroundColor,
    this.backgroundColor,
    this.borderColor,
    this.cornerRadiusRatio = 0.28,
    this.maskWidthRatio = 0.86,
    this.styleOverride,
  });

  final double size;

  /// 面具本体颜色，默认取 `colorScheme.primary`（仅 wolf 样式使用）。
  final Color? foregroundColor;

  /// 超椭圆底板颜色，默认取 `colorScheme.primaryContainer`（仅 wolf 样式使用）。
  final Color? backgroundColor;

  /// 底板描边颜色，默认取 `colorScheme.primary` 的低透明描边。
  final Color? borderColor;

  /// 超椭圆圆角占边长比例。
  final double cornerRadiusRatio;

  /// 面具宽度占底板边长比例（对齐 `script/build_app_icon.py` 的构图重心）。
  final double maskWidthRatio;

  /// 强制指定样式；null 时跟随 [AppIconController]。
  final RossiAppIconStyle? styleOverride;

  @override
  Widget build(BuildContext context) {
    final override = styleOverride;
    if (override != null) {
      return _buildIcon(context, override);
    }
    return ListenableBuilder(
      listenable: AppIconController.instance,
      builder: (context, _) =>
          _buildIcon(context, AppIconController.instance.effectiveInternalIcon),
    );
  }

  Widget _buildIcon(BuildContext context, RossiAppIconStyle style) {
    final scheme = Theme.of(context).colorScheme;
    final resolvedBorder =
        borderColor ?? scheme.primary.withValues(alpha: 0.24);

    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: style == RossiAppIconStyle.expressive
            ? ExpressiveBrandAppIconPainter(
                scheme: scheme,
                borderColor: resolvedBorder,
                cornerRadiusRatio: cornerRadiusRatio,
              )
            : BrandAppIconPainter(
                foregroundColor: foregroundColor ?? scheme.primary,
                backgroundColor: backgroundColor ?? scheme.primaryContainer,
                borderColor: resolvedBorder,
                cornerRadiusRatio: cornerRadiusRatio,
                maskWidthRatio: maskWidthRatio,
              ),
      ),
    );
  }
}

class BrandAppIconPainter extends CustomPainter {
  const BrandAppIconPainter({
    required this.foregroundColor,
    required this.backgroundColor,
    required this.borderColor,
    this.cornerRadiusRatio = 0.28,
    this.maskWidthRatio = 0.86,
  });

  final Color foregroundColor;
  final Color backgroundColor;
  final Color borderColor;
  final double cornerRadiusRatio;
  final double maskWidthRatio;

  static Path? _cachedMaskPath;
  static Rect? _cachedMaskBounds;

  static (Path, Rect) _ensureMaskPath() {
    if (_cachedMaskPath != null && _cachedMaskBounds != null) {
      return (_cachedMaskPath!, _cachedMaskBounds!);
    }
    final writer = _SvgPathWriter();
    writeSvgPathDataToPath(kBrandMaskSvgPath, writer);
    final path = writer.path..fillType = PathFillType.evenOdd;
    final bounds = path.getBounds();
    _cachedMaskPath = path;
    _cachedMaskBounds = bounds;
    return (path, bounds);
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final side = size.shortestSide;
    final rect = Offset.zero & size;
    final radius = Radius.circular(side * cornerRadiusRatio);
    final superellipse = RSuperellipse.fromRectAndRadius(rect, radius);

    // 1. 动态主题色超椭圆底板
    canvas.drawRSuperellipse(superellipse, Paint()..color = backgroundColor);

    // 2. 柔和容器描边
    if (borderColor.a > 0) {
      canvas.drawRSuperellipse(
        superellipse,
        Paint()
          ..color = borderColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
    }

    // 3. 居中绘制 `poc/mask-upright.svg` 面具（保留 2% 视觉重心下移以平衡顶部尖角）
    final (maskPath, bounds) = _ensureMaskPath();
    if (bounds.width <= 0 || bounds.height <= 0) return;

    final scale = (side * maskWidthRatio) / bounds.width;
    final tx = size.width / 2 - scale * bounds.center.dx;
    final ty = size.height / 2 + side * 0.02 - scale * bounds.center.dy;

    canvas.save();
    canvas.clipRSuperellipse(superellipse);
    canvas.translate(tx, ty);
    canvas.scale(scale, scale);
    canvas.drawPath(
      maskPath,
      Paint()
        ..color = foregroundColor
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(BrandAppIconPainter oldDelegate) =>
      foregroundColor != oldDelegate.foregroundColor ||
      backgroundColor != oldDelegate.backgroundColor ||
      borderColor != oldDelegate.borderColor ||
      cornerRadiusRatio != oldDelegate.cornerRadiusRatio ||
      maskWidthRatio != oldDelegate.maskWidthRatio;
}

class _SvgPathWriter implements PathProxy {
  final Path path = Path();

  @override
  void moveTo(double x, double y) => path.moveTo(x, y);

  @override
  void lineTo(double x, double y) => path.lineTo(x, y);

  @override
  void cubicTo(
    double x1,
    double y1,
    double x2,
    double y2,
    double x3,
    double y3,
  ) => path.cubicTo(x1, y1, x2, y2, x3, y3);

  @override
  void close() => path.close();
}

/// 「新的 Expressive」品牌图标画法（1:1 对齐 `poc/rossi-expressive.svg` 的
/// 1024×1024 几何，由 `tools/branding/gen_rossi_icon_svg.py` 生成）。
///
/// 颜色**全部**取自传入的 [ColorScheme] 角色，不写死设计稿里的钴蓝 / 墨红 /
/// 麦色 / 墨黑，因此与 wolf 样式一样跟随动态取色与明暗模式：
///
/// | 图层 | 设计稿 | ColorScheme 角色 |
/// |---|---|---|
/// | 底板径向渐变 | 钴蓝三段 | `primaryContainer` → `primary` → `primary` 压暗 |
/// | 9 瓣光晕 | 白 10% | `onPrimary` 10% |
/// | 漫画页 | 白→浅蓝灰 | `surface` → `surfaceContainerHigh` |
/// | 页投影 | 深蓝 55% | 压暗 `primary` 55% |
/// | 顶部斜切格 | 墨黑 | `onSurface` |
/// | 红色胶囊 / 呼喊气泡 | 墨红 | `error` |
/// | 气泡与页投影 | 深红 | 压暗 `error` |
/// | 麦色曲奇格 | 麦色 | `tertiaryContainer` |
/// | 钴蓝圆格 | 钴蓝 | `tertiary` |
/// | 气泡四芒星 | 雪白 | `onError` |
class ExpressiveBrandAppIconPainter extends CustomPainter {
  const ExpressiveBrandAppIconPainter({
    required this.scheme,
    required this.borderColor,
    this.cornerRadiusRatio = 0.28,
  });

  final ColorScheme scheme;
  final Color borderColor;
  final double cornerRadiusRatio;

  /// 设计稿坐标系边长。
  static const double _design = 1024;

  static _ExpressivePaths? _cachedPaths;

  static _ExpressivePaths _ensurePaths() => _cachedPaths ??= _ExpressivePaths();

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final side = size.shortestSide;
    final rect = Offset.zero & size;
    final superellipse = RSuperellipse.fromRectAndRadius(
      rect,
      Radius.circular(side * cornerRadiusRatio),
    );

    final paths = _ensurePaths();
    final scale = side / _design;

    canvas.save();
    canvas.clipRSuperellipse(superellipse);
    canvas.scale(scale, scale);

    final isDark = scheme.brightness == Brightness.dark;

    // 1. 底板：径向渐变（浅色用 primary、深色用 primaryContainer 保持深场稳重不发白）
    final fieldMid = isDark ? scheme.primaryContainer : scheme.primary;
    final fieldLight = Color.lerp(
      fieldMid,
      isDark ? scheme.primary : scheme.primaryContainer,
      0.36,
    )!;
    final fieldDark = Color.lerp(fieldMid, scheme.shadow, 0.50)!;
    canvas.drawRect(
      Rect.fromLTWH(0, 0, _design, _design),
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.18, -0.30),
          radius: 0.80,
          colors: [fieldLight, fieldMid, fieldDark],
          stops: const [0, 0.55, 1],
        ).createShader(const Rect.fromLTWH(0, 0, _design, _design)),
    );

    // 2. 9 瓣 cookie 光晕
    final haloColor = isDark ? scheme.onPrimaryContainer : scheme.onPrimary;
    canvas.drawPath(
      paths.backdrop,
      Paint()..color = haloColor.withValues(alpha: 0.12),
    );

    // 3. 倾斜漫画页（浅色/深色均保持明亮纸面 + 深墨顶格 + 高对比分格）
    final pageTop = isDark
        ? scheme.onPrimaryContainer
        : scheme.surfaceContainerLowest;
    final pageBottom = Color.lerp(pageTop, scheme.primaryContainer, 0.16)!;
    final topPanelColor = isDark
        ? scheme.surfaceContainerLowest
        : scheme.onSurface;
    final accentColor = isDark ? scheme.errorContainer : scheme.error;
    final cookieColor = isDark ? scheme.tertiary : scheme.tertiaryContainer;
    final circleColor = isDark ? scheme.inversePrimary : scheme.tertiary;

    canvas.save();
    canvas.translate(488, 548);
    canvas.rotate(-7 * math.pi / 180);
    canvas.drawRRect(
      paths.pageShadow,
      Paint()..color = fieldDark.withValues(alpha: 0.55),
    );
    canvas.drawRRect(
      paths.page,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [pageTop, pageBottom],
        ).createShader(paths.page.outerRect),
    );
    canvas.drawPath(paths.topPanel, Paint()..color = topPanelColor);
    canvas.drawRRect(paths.pill, Paint()..color = accentColor);
    canvas.drawPath(paths.cookie, Paint()..color = cookieColor);
    canvas.drawCircle(
      const Offset(110, 190),
      78,
      Paint()..color = circleColor,
    );
    canvas.restore();

    // 4. 右上破框呼喊气泡（强调色 + 始终明亮星芒）
    final bubbleDark = Color.lerp(accentColor, scheme.shadow, 0.45)!;
    final sparkleColor = isDark ? scheme.onErrorContainer : scheme.onError;
    canvas.save();
    canvas.translate(748, 296);
    canvas.rotate(8 * math.pi / 180);
    canvas.save();
    canvas.translate(0, 14);
    canvas.drawPath(paths.tail, Paint()..color = bubbleDark);
    canvas.drawPath(paths.burst, Paint()..color = bubbleDark);
    canvas.restore();
    canvas.drawPath(paths.tail, Paint()..color = accentColor);
    canvas.drawPath(paths.burst, Paint()..color = accentColor);
    canvas.drawPath(paths.sparkle, Paint()..color = sparkleColor);
    canvas.restore();

    canvas.restore();

    // 5. 柔和超椭圆外描边（与 wolf 样式同一套描边口径）
    if (borderColor.a > 0) {
      canvas.drawRSuperellipse(
        superellipse,
        Paint()
          ..color = borderColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
    }
  }

  @override
  bool shouldRepaint(ExpressiveBrandAppIconPainter oldDelegate) =>
      scheme != oldDelegate.scheme ||
      borderColor != oldDelegate.borderColor ||
      cornerRadiusRatio != oldDelegate.cornerRadiusRatio;
}

/// 一次性解析并缓存的静态几何（与配色无关，跨帧复用）。
class _ExpressivePaths {
  _ExpressivePaths()
    : backdrop = _polar(512, 512, 384, 0.04, 9, -math.pi / 2),
      topPanel = _roundedPoly(
        const [Offset(-226, -288), Offset(226, -288), Offset(226, -110), Offset(-226, -54)],
        34,
      ),
      cookie = _polar(110, -20, 92, 0.07, 4, math.pi / 4),
      burst = _polar(0, 0, 150, 0.075, 12, -math.pi / 2),
      sparkle = _polar(0, 0, 70, 0.42, 4, 0),
      tail = Path()
        ..moveTo(-70, 92)
        ..lineTo(-128, 168)
        ..lineTo(-6, 128)
        ..close(),
      page = RRect.fromRectAndRadius(
        const Rect.fromLTWH(-268, -330, 536, 660),
        const Radius.circular(60),
      ),
      pageShadow = RRect.fromRectAndRadius(
        const Rect.fromLTWH(-268, -308, 536, 660),
        const Radius.circular(60),
      ),
      // 左红胶囊：两段半圆 + 直边，等价于一个全圆角矩形。
      pill = RRect.fromRectAndRadius(
        const Rect.fromLTRB(-226, -112, -20, 288),
        const Radius.circular(103),
      );

  final Path backdrop;
  final Path topPanel;
  final Path cookie;
  final Path burst;
  final Path sparkle;
  final Path tail;
  final RRect page;
  final RRect pageShadow;
  final RRect pill;

  /// `r = R * (1 + amp * cos(n * (t - phase)))` 的极坐标闭合曲线。
  static Path _polar(
    double cx,
    double cy,
    double radius,
    double amp,
    int lobes,
    double phase, {
    int steps = 720,
  }) {
    final path = Path();
    for (var i = 0; i < steps; i++) {
      final t = 2 * math.pi * i / steps;
      final r = radius * (1 + amp * math.cos(lobes * (t - phase)));
      final x = cx + r * math.cos(t);
      final y = cy + r * math.sin(t);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    path.close();
    return path;
  }

  /// 二次贝塞尔倒角的多边形。
  static Path _roundedPoly(List<Offset> points, double radius) {
    Offset toward(Offset from, Offset to) {
      final dx = to.dx - from.dx;
      final dy = to.dy - from.dy;
      final length = math.sqrt(dx * dx + dy * dy);
      if (length == 0) return from;
      return Offset(from.dx + dx / length * radius, from.dy + dy / length * radius);
    }

    final path = Path();
    for (var i = 0; i < points.length; i++) {
      final previous = points[(i - 1 + points.length) % points.length];
      final current = points[i];
      final next = points[(i + 1) % points.length];
      final a = toward(current, previous);
      final b = toward(current, next);
      if (i == 0) {
        path.moveTo(a.dx, a.dy);
      } else {
        path.lineTo(a.dx, a.dy);
      }
      path.quadraticBezierTo(current.dx, current.dy, b.dx, b.dy);
    }
    path.close();
    return path;
  }
}
