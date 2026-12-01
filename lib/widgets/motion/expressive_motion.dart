import 'package:material_ui/material_ui.dart';
import 'package:zephyr/config/global/global_setting.dart'
    show eInkInstantRoutes;
import 'package:zephyr/widgets/motion/motion_level.dart';
import 'package:zephyr/widgets/navigation/spring_curve.dart';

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

/// 尺寸变化用临界阻尼收敛弹簧（无过冲，防止圆角/高度插值变负），
/// 透明度用独立有界曲线；同时统一尊重全局 [MotionLevel]、墨水屏与系统减少动画设置。
abstract final class ExpressiveMotion {
  static const spatialDuration = Duration(milliseconds: 260);
  static const exitDuration = Duration(milliseconds: 160);
  static const effectDuration = Duration(milliseconds: 140);

  /// 临界阻尼弹簧（dampingRatio = 1.0，参考 PtiloExpressiveMotionScheme）：
  /// 保持敏捷跟手感，同时彻底杜绝过冲导致的负圆角与多余尾帧重绘。
  static final spatialCurve = SpringCurve(
    SpringDescription.withDampingRatio(mass: 1, stiffness: 460, ratio: 1.0),
    seconds: .26,
  );

  /// 解析当前上下文最终生效的动效等级。
  static MotionLevel levelOf(BuildContext context) {
    if (eInkInstantRoutes || MediaQuery.disableAnimationsOf(context)) {
      return MotionLevel.off;
    }
    return MotionLevelScope.maybeOf(context) ?? activeMotionLevel;
  }

  /// 当前是否允许播放任何动画（非 off）。
  static bool isAnimated(BuildContext context) => !levelOf(context).isOff;

  /// 当前是否允许物理弹簧。
  static bool isSpringEnabled(BuildContext context) =>
      levelOf(context).allowsSpring;

  /// 当前是否允许按钮/磁贴的弹性按压形变。
  static bool isElasticPressEnabled(BuildContext context) =>
      levelOf(context).allowsElasticPress;

  /// 当前是否允许高开销悬停特效（气泡追踪 / 果冻悬停 / 视差）。
  static bool isHoverMotionEnabled(BuildContext context) =>
      levelOf(context).allowsHoverEffects;

  /// 当前是否允许形状连续形变（Morph）。
  static bool isShapeMorphEnabled(BuildContext context) =>
      levelOf(context).allowsShapeMorph;

  /// 当前是否允许离屏模糊转场。
  static bool isBlurTransitionEnabled(BuildContext context) =>
      levelOf(context).allowsBlurTransitions;

  /// 按当前动效等级缩放动画时长：
  /// - `off`：Duration.zero
  /// - `reduced`：缩短为 55%（短促轻量）
  /// - `standard` / `full`：原始时长
  static Duration duration(BuildContext context, Duration base) {
    return switch (levelOf(context)) {
      MotionLevel.off => Duration.zero,
      MotionLevel.reduced => Duration(
        milliseconds: (base.inMilliseconds * 0.55).round(),
      ),
      MotionLevel.standard || MotionLevel.full => base,
    };
  }

  /// 按当前动效等级返回空间过渡曲线。
  static Curve spatialCurveOf(BuildContext context) =>
      levelOf(context).allowsSpring ? spatialCurve : Curves.easeOutCubic;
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
