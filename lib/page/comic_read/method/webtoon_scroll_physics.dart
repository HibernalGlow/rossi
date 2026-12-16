import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:zephyr/provider/local_preference_provider.dart';

/// 限制条漫模式下的惯性滑动速度与滑行距离，并屏蔽连划速度叠加。
///
/// 保持跟手拖动（[applyPhysicsToUserOffset]）与边缘拉取/回弹
/// （[applyBoundaryConditions] 及 `position.outOfRange` 场景）完全交给父级
/// 物理（如 `EasyRefresh` 的 `_ERScrollPhysics`），只收敛列表内部松手后的
/// fling 初速度、最大速度上限与减速阻尼。
class WebtoonDampedScrollPhysics extends ScrollPhysics {
  const WebtoonDampedScrollPhysics({required this.speedPercent, super.parent});

  final int speedPercent;

  int get normalizedSpeedPercent =>
      normalizeWebtoonScrollSpeedPercent(speedPercent);

  double get _factor => normalizedSpeedPercent / 100.0;

  double get _cappedMaxFlingVelocity =>
      800.0 + (kMaxFlingVelocity - 800.0) * _factor;

  double get _constantDeceleration => 1400.0 + (1.0 - _factor) * 1000.0;

  @override
  WebtoonDampedScrollPhysics applyTo(ScrollPhysics? ancestor) {
    return WebtoonDampedScrollPhysics(
      speedPercent: speedPercent,
      parent: buildParent(ancestor),
    );
  }

  // Flutter 3.50 新增了 ScrollPhysics.shouldUpdate（@mustCallSuper），
  // 但 OHOS fork(3.47) 没有该方法，不能调用 super.shouldUpdate(old) 或标 @override。
  // 这里手动实现与基类等价的判断，保证两端都可编译且 3.50 参数变更能热更新。
  // ignore: annotate_overrides, must_call_super
  bool shouldUpdate(covariant WebtoonDampedScrollPhysics old) {
    if (identical(this, old)) return false;
    if (normalizedSpeedPercent != old.normalizedSpeedPercent) return true;
    if (old.runtimeType != runtimeType) return true;
    if (parent?.runtimeType != old.parent?.runtimeType) return true;
    return false;
  }

  @override
  double carriedMomentum(double existingVelocity) => 0.0;

  @override
  double get maxFlingVelocity =>
      math.min(super.maxFlingVelocity, _cappedMaxFlingVelocity);

  @override
  Simulation? createBallisticSimulation(
    ScrollMetrics position,
    double velocity,
  ) {
    if (position.outOfRange) {
      return super.createBallisticSimulation(position, velocity);
    }

    final scaledVelocity = (velocity * _factor)
        .clamp(-_cappedMaxFlingVelocity, _cappedMaxFlingVelocity)
        .toDouble();
    final parentSimulation = super.createBallisticSimulation(
      position,
      scaledVelocity,
    );
    if (parentSimulation is! BouncingScrollSimulation) {
      return parentSimulation;
    }

    final effectiveVelocity = parentSimulation.dx(0);
    if (effectiveVelocity.abs() < toleranceFor(position).velocity) {
      return parentSimulation;
    }

    return BouncingScrollSimulation(
      spring: parentSimulation.spring,
      position: position.pixels,
      velocity: effectiveVelocity,
      leadingExtent: parentSimulation.leadingExtent,
      trailingExtent: parentSimulation.trailingExtent,
      tolerance: parentSimulation.tolerance,
      constantDeceleration: _constantDeceleration,
    );
  }
}
