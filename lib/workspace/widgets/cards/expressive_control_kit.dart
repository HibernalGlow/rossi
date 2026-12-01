import 'package:flutter/services.dart';
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart'
    hide RoundedPolygon, CornerRounding, MaterialShapes, Morph;
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/config/global/theme_shape.dart';
import 'package:zephyr/icons/icons.dart';
import 'package:zephyr/widgets/expressive/expressive_blob.dart';
import 'package:zephyr/widgets/expressive/expressive_shape.dart';
import 'package:zephyr/widgets/motion/expressive_motion.dart';
import 'package:zephyr/widgets/spring_lens/elastic_press.dart';
import 'package:zephyr/workspace/widgets/cards/expressive_widgets.dart';

/// 控制面板与设置卡共用的 **MD3 Expressive 语义容器与多态徽章套件**。
///
/// 遵循 Material 3 Expressive（参考 Ptilo / Rhythm）核心纪律：
/// 1. **容器靠色彩层级与干净圆角分层**：不在卡片、横幅或开关磁贴的边角叠加杂乱贴片或描边框；
/// 2. **有机多边形仅用于焦点徽章 ([ExpressiveShapeBadge])**：按语义角色与风格档位受约束抽取，
///    静态态直接走单位路径缓存，零额外 Ticker/Morph 开销；
/// 3. **动效全量接入 [ExpressiveMotion]**：随动效等级平滑降级。

/// 适合做焦点图标徽章的柔和 M3 Expressive 形状池（剔除尖锐/杂乱锯齿轮廓）。
const List<ExpressiveButtonShape> kExpressiveBadgeShapes = [
  ExpressiveButtonShape.cookie4Sided,
  ExpressiveButtonShape.cookie6Sided,
  ExpressiveButtonShape.cookie7Sided,
  ExpressiveButtonShape.cookie9Sided,
  ExpressiveButtonShape.clover4Leaf,
  ExpressiveButtonShape.clover8Leaf,
  ExpressiveButtonShape.flower,
  ExpressiveButtonShape.puffy,
  ExpressiveButtonShape.softBurst,
  ExpressiveButtonShape.sunny,
  ExpressiveButtonShape.gem,
  ExpressiveButtonShape.arch,
];

/// 按稳定种子挑选一枚柔和的 M3E 徽章形状。
ExpressiveButtonShape expressiveShapeForSeed(int seed) =>
    kExpressiveBadgeShapes[seed.abs() % kExpressiveBadgeShapes.length];

/// 按稳定标识挑选色档（在 primary / secondary / tertiary 之间错落轮转）。
ExpressiveTone expressiveAccentToneForSeed(int seed) {
  const tones = [
    ExpressiveTone.primary,
    ExpressiveTone.secondary,
    ExpressiveTone.tertiary,
  ];
  return tones[(seed.abs() >> 3) % tones.length];
}

/// 多态几何图标座：按当前 [ExpressiveShapeStyle] 决定形态，
/// 并在动效允许时随 [active] 状态在静止轮廓与激活轮廓之间平滑形变。
class ExpressiveShapeBadge extends StatelessWidget {
  const ExpressiveShapeBadge({
    super.key,
    required this.icon,
    this.shape,
    this.seed,
    this.role = ExpressiveShapeRole.iconBadge,
    this.size = 38,
    this.glyphSize,
    this.tone = ExpressiveTone.primary,
    this.active = false,
    this.color,
    this.foreground,
  });

  final Glyph icon;
  final ExpressiveButtonShape? shape;
  final int? seed;
  final ExpressiveShapeRole role;
  final double size;
  final double? glyphSize;
  final ExpressiveTone tone;
  final bool active;
  final Color? color;
  final Color? foreground;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tones = expressiveToneColors(scheme, tone);
    final effectiveSeed = seed ?? icon.hashCode;
    final style = themeShapeStyle(context);
    final baseShape = switch (style) {
      ExpressiveShapeStyle.minimal => ExpressiveButtonShape.roundedSquare,
      ExpressiveShapeStyle.balanced => role.resolve(
        effectiveSeed,
        style: ExpressiveShapeStyle.balanced,
      ),
      ExpressiveShapeStyle.expressive =>
        shape ?? role.resolve(effectiveSeed, style: style),
    };

    final fill =
        color ??
        (active
            ? switch (tone) {
                ExpressiveTone.primary => scheme.primary,
                ExpressiveTone.secondary => scheme.secondary,
                ExpressiveTone.tertiary => scheme.tertiary,
                ExpressiveTone.warning => scheme.error,
                _ => scheme.primaryContainer,
              }
            : tones.container);
    final fg =
        foreground ??
        (active
            ? switch (tone) {
                ExpressiveTone.primary => scheme.onPrimary,
                ExpressiveTone.secondary => scheme.onSecondary,
                ExpressiveTone.tertiary => scheme.onTertiary,
                ExpressiveTone.warning => scheme.onError,
                _ => scheme.onPrimaryContainer,
              }
            : tones.onContainer);

    final glyph = Center(
      child: GlyphIcon(
        icon,
        size: glyphSize ?? (size * .52).roundToDouble(),
        color: fg,
      ),
    );

    // 极简风格：直接用干净的超椭圆圆角，无多边形路径开销。
    if (style == ExpressiveShapeStyle.minimal) {
      return SizedBox(
        width: size,
        height: size,
        child: DecoratedBox(
          decoration: ShapeDecoration(
            color: fill,
            shape: RoundedSuperellipseBorder(
              borderRadius: BorderRadius.circular(size * (active ? .32 : .28)),
            ),
          ),
          child: glyph,
        ),
      );
    }

    final morphEnabled = ExpressiveMotion.isShapeMorphEnabled(context);
    if (!morphEnabled) {
      final staticTarget = active ? baseShape.pressedShape : baseShape;
      return SizedBox(
        width: size,
        height: size,
        child: DecoratedBox(
          decoration: ShapeDecoration(
            color: fill,
            shape: ExpressiveMorphBorder.staticShape(staticTarget),
          ),
          child: glyph,
        ),
      );
    }

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: active ? 1.0 : 0.0),
      duration: ExpressiveMotion.duration(
        context,
        ExpressiveMotion.spatialDuration,
      ),
      curve: ExpressiveMotion.spatialCurveOf(context),
      builder: (context, progress, child) {
        return SizedBox(
          width: size,
          height: size,
          child: DecoratedBox(
            decoration: ShapeDecoration(
              color: fill,
              shape: ExpressiveMorphBorder(
                from: baseShape,
                to: baseShape.pressedShape,
                progress: progress,
              ),
            ),
            child: child,
          ),
        );
      },
      child: glyph,
    );
  }
}

/// 干净的 MD3 Expressive 容器底板。
///
/// 依靠 `ColorScheme` 的 tonal 容器色层级与统一圆角令牌建立层次，
/// 不在边角叠加任何装饰性多边形贴片或描边线框；底色直接落在 [Material] 上，
/// 确保内部 `ListTile` / `InkWell` 的水波与裁剪干净无遮挡。
class ExpressivePatchBackdrop extends StatelessWidget {
  const ExpressivePatchBackdrop({
    super.key,
    required this.seed,
    required this.child,
    this.tone = ExpressiveTone.neutral,
    this.active = false,
    this.intensity = 1.0,
    this.borderRadius = ExpressiveShapeTokens.radiusLg,
    this.padding = EdgeInsets.zero,
    this.borderSide,
    this.onTap,
  });

  final int seed;
  final Widget child;
  final ExpressiveTone tone;
  final bool active;

  /// 兼容保留字段（不再用于绘制装饰贴片）。
  final double intensity;
  final BorderRadius borderRadius;
  final EdgeInsetsGeometry padding;
  final BorderSide? borderSide;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final baseTones = expressiveToneColors(scheme, tone);

    final accentStroke = switch (tone) {
      ExpressiveTone.primary => scheme.primary,
      ExpressiveTone.secondary => scheme.secondary,
      ExpressiveTone.tertiary => scheme.tertiary,
      ExpressiveTone.warning => scheme.error,
      _ => scheme.outlineVariant,
    };

    final effectiveBorder =
        borderSide ??
        (active &&
                tone != ExpressiveTone.neutral &&
                tone != ExpressiveTone.sunken
            ? BorderSide(
                color: accentStroke.withValues(alpha: .35),
                width: 1.0,
              )
            : BorderSide(
                color: scheme.outlineVariant.withValues(alpha: .22),
                width: 0.5,
              ));

    Widget body = Padding(padding: padding, child: child);
    if (onTap != null) {
      body = InkWell(
        onTap: onTap,
        borderRadius: borderRadius,
        child: body,
      );
    }

    return Material(
      color: baseTones.container,
      animationDuration: ExpressiveMotion.duration(
        context,
        ExpressiveMotion.effectDuration,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: borderRadius,
        side: effectiveBorder,
      ),
      clipBehavior: Clip.antiAlias,
      child: body,
    );
  }
}

/// 控制面板小组件顶部的 **MD3 Expressive 语义横幅**。
class ExpressiveHeroBanner extends StatelessWidget {
  const ExpressiveHeroBanner({
    super.key,
    required this.seed,
    required this.icon,
    required this.title,
    this.subtitle,
    this.shape,
    this.tone = ExpressiveTone.secondary,
    this.active = false,
    this.pills = const [],
    this.trailing,
  });

  final int seed;
  final Glyph icon;
  final String title;
  final String? subtitle;
  final ExpressiveButtonShape? shape;
  final ExpressiveTone tone;
  final bool active;
  final List<Widget> pills;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final tones = expressiveToneColors(scheme, tone);

    return ExpressivePatchBackdrop(
      seed: seed,
      tone: tone,
      active: active,
      borderRadius: ExpressiveShapeTokens.radiusLg,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              ExpressiveShapeBadge(
                icon: icon,
                shape: shape,
                seed: seed,
                role: ExpressiveShapeRole.heroDecor,
                size: 40,
                tone: tone == ExpressiveTone.primary
                    ? ExpressiveTone.tertiary
                    : ExpressiveTone.primary,
                active: active,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: tones.onContainer,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (subtitle != null && subtitle!.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle!,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: tones.onContainer.withValues(alpha: .80),
                          height: 1.25,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (trailing != null) ...[const SizedBox(width: 8), trailing!],
            ],
          ),
          if (pills.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(spacing: 6, runSpacing: 6, children: pills),
          ],
        ],
      ),
    );
  }
}

/// 响应式 **MD3 Expressive 开关磁贴**。
class ExpressiveToggleTile extends StatelessWidget {
  const ExpressiveToggleTile({
    super.key,
    required this.title,
    required this.value,
    required this.onChanged,
    required this.icon,
    this.subtitle,
    this.shape,
    this.activeTone = ExpressiveTone.primary,
    this.seed,
    this.disabled = false,
  });

  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;
  final Glyph icon;
  final ExpressiveButtonShape? shape;
  final ExpressiveTone activeTone;
  final int? seed;
  final bool disabled;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final tileSeed = seed ?? expressiveBlobSeed(title);
    final effectiveTone = value ? activeTone : ExpressiveTone.sunken;
    final tones = expressiveToneColors(scheme, effectiveTone);
    final animate = !disabled && !eInkInstantRoutes;

    final card = ExpressivePatchBackdrop(
      seed: tileSeed,
      tone: effectiveTone,
      active: value,
      borderRadius: value
          ? ExpressiveShapeTokens.radiusLg
          : ExpressiveShapeTokens.radiusMd,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      onTap: disabled
          ? null
          : () {
              HapticFeedback.selectionClick();
              onChanged(!value);
            },
      child: Row(
        children: [
          ExpressiveShapeBadge(
            icon: icon,
            shape: shape,
            seed: tileSeed,
            role: ExpressiveShapeRole.iconBadge,
            size: 36,
            tone: activeTone,
            active: value,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: value ? FontWeight.w700 : FontWeight.w600,
                    color: tones.onContainer,
                    fontSize: 12.5,
                  ),
                ),
                if (subtitle != null && subtitle!.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: value
                          ? tones.onContainer.withValues(alpha: .80)
                          : scheme.onSurfaceVariant,
                      fontSize: 11,
                      height: 1.25,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          M3ESwitch(
            semanticLabel: title,
            value: value,
            selectedIcon: const Icon(Icons.check, size: 16),
            onChanged: disabled
                ? null
                : (next) {
                    HapticFeedback.selectionClick();
                    onChanged(next);
                  },
          ),
        ],
      ),
    );

    if (disabled) {
      return Opacity(opacity: 0.55, child: card);
    }

    return ElasticPress(enabled: animate, child: card);
  }
}
