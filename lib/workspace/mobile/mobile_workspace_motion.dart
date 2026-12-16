import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/config/global/global_setting.dart'
    show eInkInstantRoutes;
import 'package:zephyr/icons/icons.dart';
import 'package:zephyr/widgets/expressive/expressive_shape.dart';
import 'package:zephyr/widgets/motion/action_bubble.dart';
import 'package:zephyr/widgets/motion/expressive_motion.dart';
import 'package:venire_design_system/venire_design_system.dart';
import 'package:zephyr/workspace/widgets/cards/expressive_widgets.dart';

/// 移动端工作台通用的 **MD3 Expressive 动效与交互原语**。
///
/// 统一遵循 Rossi 的 [ExpressiveMotion] 等级与墨水屏瞬间直达口径：
/// - 仅在首次挂载时播放轻量错峰入场，滚动时不重复触发、不抢触控帧率；
/// - 非对称圆角 Bento 磁贴内置 [ActionBubbleTarget] + [VenireElasticPress]；
/// - 多页签切换使用连通式 Expressive 胶囊轨（[MobileConnectedPillTabs]）；
/// - 移动详情/工具配置优先采用居中悬浮卡片（[showMobileFloatingWorkbenchDialog]）。

/// 首次挂载时的轻量错峰入场动画（淡入 + 轻微上浮）。
///
/// 动效关闭或墨水屏模式下零开销直出 [child]。
class MobileStaggeredEntrance extends StatefulWidget {
  const MobileStaggeredEntrance({
    super.key,
    required this.index,
    required this.child,
  });

  final int index;
  final Widget child;

  @override
  State<MobileStaggeredEntrance> createState() =>
      _MobileStaggeredEntranceState();
}

class _MobileStaggeredEntranceState extends State<MobileStaggeredEntrance>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;
  Animation<double>? _fade;
  Animation<Offset>? _slide;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (!ExpressiveMotion.isAnimated(context)) return;

    final baseDuration = ExpressiveMotion.duration(
      context,
      const Duration(milliseconds: 300),
    );
    final delayMs = (widget.index.clamp(0, 6) * 42);
    final total = Duration(milliseconds: baseDuration.inMilliseconds + delayMs);
    final startFrac = total.inMilliseconds == 0
        ? 0.0
        : (delayMs / total.inMilliseconds).clamp(0.0, 0.75);
    final curve = Interval(
      startFrac,
      1.0,
      curve: ExpressiveMotion.spatialCurveOf(context),
    );

    final controller = AnimationController(vsync: this, duration: total);
    _controller = controller;
    _fade = CurvedAnimation(
      parent: controller,
      curve: Interval(startFrac, 1.0, curve: Curves.easeOut),
    );
    _slide = Tween<Offset>(
      begin: const Offset(0, 0.045),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: controller, curve: curve));
    controller.forward();
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final fade = _fade;
    final slide = _slide;
    if (fade == null || slide == null) return widget.child;
    return FadeTransition(
      opacity: fade,
      child: SlideTransition(position: slide, child: widget.child),
    );
  }
}

/// 移动端 Bento 区块小标题。
class MobileSectionHeader extends StatelessWidget {
  const MobileSectionHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String? subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Text(
            title,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w800,
              letterSpacing: 0.1,
            ),
          ),
          if (subtitle != null && subtitle!.isNotEmpty) ...[
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                subtitle!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
          ] else
            const Spacer(),
          if (actionLabel != null && onAction != null)
            VenireElasticPress(
              enabled: ExpressiveMotion.isElasticPressEnabled(context),
              child: InkWell(
                onTap: () {
                  HapticFeedback.selectionClick();
                  onAction!();
                },
                borderRadius: BorderRadius.circular(99),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        actionLabel!,
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: scheme.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(width: 2),
                      GlyphIcon(
                        AppGlyphs.chevronForward,
                        size: 15,
                        color: scheme.primary,
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// 非对称圆角 MD3 Expressive Bento 磁贴：带多态几何图标座、容器 tonal 分层与弹性按压。
class MobileExpressiveBentoTile extends StatelessWidget {
  const MobileExpressiveBentoTile({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.shape,
    required this.tone,
    required this.borderRadius,
    required this.onTap,
    this.seed,
    this.badgeTrailing,
    this.active = false,
  });

  final String title;
  final String subtitle;
  final Glyph icon;
  final ExpressiveButtonShape shape;
  final ExpressiveTone tone;
  final BorderRadius borderRadius;
  final VoidCallback onTap;
  final int? seed;
  final Widget? badgeTrailing;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final animate = ExpressiveMotion.isAnimated(context);
    final containerColor = active
        ? expressiveToneColors(scheme, tone).container
        : scheme.surfaceContainerLow;
    final fgColor = active
        ? expressiveToneColors(scheme, tone).onContainer
        : scheme.onSurface;
    final subColor = active
        ? fgColor.withValues(alpha: 0.78)
        : scheme.onSurfaceVariant;

    final card = AnimatedContainer(
      duration: animate
          ? ExpressiveMotion.duration(context, ExpressiveMotion.effectDuration)
          : Duration.zero,
      curve: Curves.easeOutCubic,
      decoration: BoxDecoration(
        color: containerColor,
        borderRadius: borderRadius,
        border: Border.all(
          color: scheme.outlineVariant.withValues(alpha: active ? 0.35 : 0.22),
          width: 0.6,
        ),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          borderRadius: borderRadius,
          splashFactory: NoSplash.splashFactory,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            child: Row(
              children: [
                ExpressiveShapeBadge(
                  icon: icon,
                  shape: shape,
                  seed: seed ?? title.hashCode,
                  size: 40,
                  glyphSize: 19,
                  tone: tone,
                  active: active,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: fgColor,
                          fontWeight: FontWeight.w800,
                          fontSize: 13.5,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: subColor,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
                if (badgeTrailing != null) ...[
                  const SizedBox(width: 6),
                  badgeTrailing!,
                ],
              ],
            ),
          ),
        ),
      ),
    );

    return ActionBubbleTarget(
      enabled: !eInkInstantRoutes,
      corner: 20,
      child: VenireElasticPress(
        enabled: ExpressiveMotion.isElasticPressEnabled(context),
        child: card,
      ),
    );
  }
}

/// 连通式 MD3 Expressive 分段胶囊切换轨（用于多页签切换，如阅读器内三页签工作台）。
class MobileConnectedPillTabs extends StatelessWidget {
  const MobileConnectedPillTabs({
    super.key,
    required this.labels,
    required this.selectedIndex,
    required this.onSelected,
    this.icons,
  });

  final List<String> labels;
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final List<Glyph>? icons;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final count = labels.length;
    if (count == 0) return const SizedBox.shrink();
    final safeIndex = selectedIndex.clamp(0, count - 1);
    final duration = ExpressiveMotion.duration(
      context,
      ExpressiveMotion.spatialDuration,
    );
    final curve = ExpressiveMotion.spatialCurveOf(context);

    return Container(
      height: 42,
      padding: const EdgeInsets.all(3),
      decoration: ShapeDecoration(
        color: scheme.surfaceContainerHighest,
        shape: const StadiumBorder(),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final itemWidth = constraints.maxWidth / count;
          return Stack(
            children: [
              AnimatedPositioned(
                duration: duration,
                curve: curve,
                left: safeIndex * itemWidth,
                top: 0,
                bottom: 0,
                width: itemWidth,
                child: DecoratedBox(
                  decoration: ShapeDecoration(
                    color: scheme.primary,
                    shape: const StadiumBorder(),
                  ),
                ),
              ),
              Row(
                children: [
                  for (var i = 0; i < count; i++)
                    Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () {
                          if (i != safeIndex) {
                            HapticFeedback.selectionClick();
                            onSelected(i);
                          }
                        },
                        child: Center(
                          child: AnimatedDefaultTextStyle(
                            duration: ExpressiveMotion.duration(
                              context,
                              ExpressiveMotion.effectDuration,
                            ),
                            style:
                                (theme.textTheme.labelLarge ??
                                        const TextStyle(fontSize: 12.5))
                                    .copyWith(
                                      fontSize: 12.5,
                                      fontWeight: i == safeIndex
                                          ? FontWeight.w800
                                          : FontWeight.w600,
                                      color: i == safeIndex
                                          ? scheme.onPrimary
                                          : scheme.onSurfaceVariant,
                                    ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (icons != null && i < icons!.length) ...[
                                  GlyphIcon(
                                    icons![i],
                                    size: 14,
                                    color: i == safeIndex
                                        ? scheme.onPrimary
                                        : scheme.onSurfaceVariant,
                                  ),
                                  const SizedBox(width: 5),
                                ],
                                Flexible(
                                  child: Text(
                                    labels[i],
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

/// 居中悬浮 MD3 Expressive 卡片弹窗（取代厚重 BottomSheet，弹簧缩放入场）。
Future<T?> showMobileFloatingWorkbenchDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  double maxWidth = 440,
  double maxHeightFactor = 0.80,
}) {
  final duration = ExpressiveMotion.duration(
    context,
    ExpressiveMotion.spatialDuration,
  );
  final curve = ExpressiveMotion.spatialCurveOf(context);

  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: true,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    barrierColor: Colors.black.withValues(alpha: 0.48),
    transitionDuration: duration == Duration.zero
        ? const Duration(milliseconds: 1)
        : duration,
    pageBuilder: (dialogContext, _, _) {
      final size = MediaQuery.sizeOf(dialogContext);
      return SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: maxWidth,
                maxHeight: size.height * maxHeightFactor,
              ),
              child: Material(
                color: Theme.of(dialogContext).colorScheme.surfaceContainerLow,
                elevation: 8,
                shadowColor: Colors.black.withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(28),
                clipBehavior: Clip.antiAlias,
                child: builder(dialogContext),
              ),
            ),
          ),
        ),
      );
    },
    transitionBuilder: (dialogContext, animation, _, child) {
      if (!ExpressiveMotion.isAnimated(dialogContext)) return child;
      final curved = CurvedAnimation(parent: animation, curve: curve);
      return FadeTransition(
        opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.92, end: 1.0).animate(curved),
          child: child,
        ),
      );
    },
  );
}
