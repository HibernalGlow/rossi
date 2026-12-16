import 'package:material_ui/material_ui.dart';
import 'package:venire_design_system/venire_design_system.dart';
import 'package:zephyr/config/global/global_setting.dart'
    show eInkInstantRoutes;
import 'package:zephyr/widgets/motion/motion_level.dart';

export 'package:zephyr/widgets/motion/motion_level.dart';

/// 把用户选择的动效等级透传给整棵 Widget 树，切换设置时自动触发相关控件更新。
@immutable
class MotionLevelScope extends InheritedWidget {
  const MotionLevelScope({
    super.key,
    required this.level,
    required super.child,
  });

  final MotionLevel level;

  static MotionLevel? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<MotionLevelScope>()?.level;

  @override
  bool updateShouldNotify(covariant MotionLevelScope oldWidget) =>
      oldWidget.level != level;
}

/// Rossi [MotionLevel] 与 `venire_design_system` [VenireMotionTier] 的双向映射。
VenireMotionTier toVenireMotionTier(MotionLevel level) => switch (level) {
  MotionLevel.off => VenireMotionTier.off,
  MotionLevel.reduced => VenireMotionTier.reduced,
  MotionLevel.standard => VenireMotionTier.standard,
  MotionLevel.full => VenireMotionTier.rich,
};

MotionLevel fromVenireMotionTier(VenireMotionTier tier) => switch (tier) {
  VenireMotionTier.off => MotionLevel.off,
  VenireMotionTier.reduced => MotionLevel.reduced,
  VenireMotionTier.standard => MotionLevel.standard,
  VenireMotionTier.rich => MotionLevel.full,
};

/// 接入 `venire_design_system` 的统一动效门面：
/// - 空间曲线与时长直接消费 [VenireMotion]（临界阻尼、零过冲）；
/// - 动效档位优先跟随宿主 [VenireMotionScope]，回退本地 [MotionLevelScope] 与系统无障碍设置。
abstract final class ExpressiveMotion {
  static const spatialDuration = VenireMotion.navMorphTransition;
  static const exitDuration = VenireMotion.fastEffects;
  static const effectDuration = VenireMotion.fastEffects;

  /// 直接复用 Venire Design System 的临界阻尼零过冲弹簧曲线。
  static Curve get spatialCurve => VenireMotion.standardSpatialCurve;

  /// 解析当前上下文最终生效的动效等级。
  static MotionLevel levelOf(BuildContext context) {
    if (eInkInstantRoutes || MediaQuery.disableAnimationsOf(context)) {
      return MotionLevel.off;
    }
    final local = MotionLevelScope.maybeOf(context);
    if (local != null) return local;
    final hostTier = VenireMotionScope.maybeOf(context);
    if (hostTier != null) return fromVenireMotionTier(hostTier);
    return activeMotionLevel;
  }

  /// 解析当前上下文对应的 [VenireMotionTier]。
  static VenireMotionTier tierOf(BuildContext context) =>
      toVenireMotionTier(levelOf(context));

  /// 解析语义角色对应的 [VenireMotionSpec]，并对齐本地 [MotionLevel]。
  static VenireMotionSpec roleOf(BuildContext context, VenireMotionRole role) {
    final spec = VenireMotionRegistry.resolve(context, role);
    final level = levelOf(context);
    final tier = toVenireMotionTier(level);
    if (spec.tier == tier) return spec;
    if (tier.isOff) {
      return VenireMotionSpec(
        role: role,
        tier: VenireMotionTier.off,
        spring: VenireMotion.defaultSpatial,
        duration: Duration.zero,
        curve: Curves.linear,
        enableSpatialTransform: false,
        enableSharedFlight: false,
        staggerStep: Duration.zero,
      );
    }
    final isReduced = tier == VenireMotionTier.reduced;
    return VenireMotionSpec(
      role: role,
      tier: tier,
      spring: spec.spring,
      duration: tier.resolveDuration(spec.duration),
      curve: isReduced ? Curves.easeOut : spec.curve,
      enableSpatialTransform: !isReduced && spec.enableSpatialTransform,
      enableSharedFlight: tier == VenireMotionTier.rich && spec.enableSharedFlight,
      staggerStep: isReduced ? Duration.zero : spec.staggerStep,
      slideDistance: spec.slideDistance,
      exitScale: spec.exitScale,
      enterScale: spec.enterScale,
      parallaxExitFactor: spec.parallaxExitFactor,
    );
  }

  /// 当前是否允许播放任何动画（非 off）。
  static bool isAnimated(BuildContext context) => !levelOf(context).isOff;

  /// 当前是否允许物理弹簧。
  static bool isSpringEnabled(BuildContext context) =>
      levelOf(context).allowsSpring;

  /// 当前是否允许按钮/磁贴的弹性按压形变。
  static bool isElasticPressEnabled(BuildContext context) =>
      levelOf(context).allowsElasticPress;

  /// 当前是否允许悬停反馈动效（普通淡入淡出，不含弹簧追踪/果冻弹跳）。
  static bool isHoverMotionEnabled(BuildContext context) =>
      !levelOf(context).isOff;

  /// 当前是否允许形状连续形变（Morph）。
  static bool isShapeMorphEnabled(BuildContext context) =>
      levelOf(context).allowsShapeMorph;

  /// 当前是否允许离屏模糊转场。
  static bool isBlurTransitionEnabled(BuildContext context) =>
      levelOf(context).allowsBlurTransitions;

  /// 按当前动效等级通过 [VenireMotionTier.resolveDuration] 缩放动画时长。
  static Duration duration(BuildContext context, Duration base) =>
      tierOf(context).resolveDuration(base);

  /// 按当前动效等级返回空间过渡曲线。
  static Curve spatialCurveOf(BuildContext context) =>
      levelOf(context).allowsSpring
          ? VenireMotion.standardSpatialCurve
          : Curves.easeOut;
}

/// 区域从触发处下方展开，关闭时同时收回高度与透明度。
/// 使用 ClipRect + axisAlignment:-1.0 避免列表内展开/收起时的裁切跳变。
class ExpressiveReveal extends StatelessWidget {
  const ExpressiveReveal({
    super.key,
    required this.visible,
    required this.child,
  });

  final bool visible;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final level = ExpressiveMotion.levelOf(context);
    if (level.isOff) {
      return visible ? child : const SizedBox.shrink();
    }
    final curve = ExpressiveMotion.spatialCurveOf(context);
    return AnimatedSwitcher(
      duration: ExpressiveMotion.duration(
        context,
        ExpressiveMotion.spatialDuration,
      ),
      reverseDuration: ExpressiveMotion.duration(
        context,
        ExpressiveMotion.exitDuration,
      ),
      layoutBuilder: (current, previous) => Stack(
        alignment: Alignment.topCenter,
        children: [...previous, ?current],
      ),
      transitionBuilder: (child, animation) => ClipRect(
        child: SizeTransition(
          sizeFactor: animation.drive(CurveTween(curve: curve)),
          axisAlignment: -1.0,
          child: FadeTransition(
            opacity: animation.drive(
              CurveTween(curve: const Interval(.1, 1, curve: Curves.easeOut)),
            ),
            child: level.allowsSpring
                ? SlideTransition(
                    position: animation.drive(
                      Tween(
                        begin: const Offset(0, -.04),
                        end: Offset.zero,
                      ).chain(CurveTween(curve: curve)),
                    ),
                    child: child,
                  )
                : child,
          ),
        ),
      ),
      child: visible
          ? KeyedSubtree(key: const ValueKey('revealed'), child: child)
          : const SizedBox.shrink(key: ValueKey('collapsed')),
    );
  }
}
