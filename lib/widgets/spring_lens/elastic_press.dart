// 按下时**跟着手指走**的物理形变 —— 全应用按钮共用的那一份。
//
// 性能优化：
// 1. 接入全局 [ExpressiveMotion.isElasticPressEnabled]：`reduced` / `off` 档位下直接
//    透传 child，不挂载 Listener / AnimatedBuilder / RenderPressTransform；
// 2. 即使在 `standard` / `full` 档位下，也将原先每颗按钮急切分配的 3 根 Ticker 合并为
//    **单根懒创建 Ticker**，未按下时零 Ticker 分配，按下时单次回调同时步进 lift/pullX/pullY。

import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/widgets/motion/expressive_motion.dart';
import 'package:zephyr/widgets/spring_lens/spring_lens_value.dart';

/// 按下时鼓起来、跟着手指被拽走、松手弹回。
class ElasticPress extends StatefulWidget {
  const ElasticPress({super.key, this.enabled = true, required this.child});

  /// 关掉 `IconButton` / `FilledButton` 的水波纹与按压高亮。
  static const buttonStyle = ButtonStyle(
    splashFactory: NoSplash.splashFactory,
    overlayColor: WidgetStateMapper<Color?>({
      WidgetState.pressed: Colors.transparent,
    }),
  );

  final bool enabled;
  final Widget child;

  @override
  State<ElasticPress> createState() => _ElasticPressState();
}

/// 轻量单轴弹簧状态，由 [_ElasticPressState] 的单根 Ticker 统一驱动。
class _AxisSpring {
  double value = 0;
  double _target = 0;
  SpringSimulation? _sim;
  double _start = 0;

  bool get isActive => _sim != null;

  void springTo(double target, SpringDescription desc, double now) {
    if ((value - target).abs() < 1e-4 && _sim == null) return;
    final velocity = _sim?.dx(now - _start) ?? 0;
    _sim = SpringSimulation(desc, value, target, velocity);
    _target = target;
    _start = now;
  }

  void step(double now) {
    final sim = _sim;
    if (sim == null) return;
    final t = now - _start;
    if (sim.isDone(t)) {
      value = _target;
      _sim = null;
    } else {
      value = sim.x(t);
    }
  }

  void reset() {
    _sim = null;
    value = 0;
    _target = 0;
  }
}

class _ElasticPressState extends State<ElasticPress>
    with SingleTickerProviderStateMixin {
  Ticker? _ticker;
  final _AxisSpring _lift = _AxisSpring();
  final _AxisSpring _pullX = _AxisSpring();
  final _AxisSpring _pullY = _AxisSpring();
  final ChangeNotifier _repaint = ChangeNotifier();

  double _now = 0;
  int? _pointer;
  Offset _origin = Offset.zero;
  bool _allowPull = true;

  void _ensureTicker() {
    final ticker = _ticker ??= createTicker(_onTick);
    if (!ticker.isActive) {
      _now = 0;
      ticker.start();
    }
  }

  void _onTick(Duration elapsed) {
    _now = elapsed.inMicroseconds / Duration.microsecondsPerSecond;
    _lift.step(_now);
    _pullX.step(_now);
    _pullY.step(_now);
    if (!_lift.isActive && !_pullX.isActive && !_pullY.isActive) {
      _ticker?.stop();
    }
    // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
    _repaint.notifyListeners();
  }

  @override
  void dispose() {
    _ticker?.dispose();
    _repaint.dispose();
    super.dispose();
  }

  void _handlePointerDown(PointerDownEvent event) {
    if (!widget.enabled ||
        _pointer != null ||
        event.buttons & kPrimaryButton == 0) {
      return;
    }
    _pointer = event.pointer;
    _origin = event.localPosition;
    _ensureTicker();
    _lift.springTo(1, LensMetrics.press, _now);
  }

  void _handlePointerMove(PointerMoveEvent event) {
    if (event.pointer != _pointer || !_allowPull) return;
    final pull = event.localPosition - _origin;
    // 触控滑动超过触摸阈值时立刻让位给滚动手势，避免列表滑动时条目被拉扯卡顿。
    if (event.kind == PointerDeviceKind.touch &&
        pull.distanceSquared > kTouchSlop * kTouchSlop) {
      _handlePointerEnd(event);
      return;
    }
    final size = context.size;
    if (size == null || size.isEmpty) return;
    final limit = size.shortestSide * LensMetrics.pullLimit;
    _ensureTicker();
    _pullX.springTo(rubberBand(pull.dx, limit), LensMetrics.track, _now);
    _pullY.springTo(rubberBand(pull.dy, limit), LensMetrics.track, _now);
  }

  void _handlePointerEnd(PointerEvent event) {
    if (event.pointer != _pointer) return;
    _pointer = null;
    _ensureTicker();
    _lift.springTo(0, LensMetrics.settle, _now);
    if (_pullX.value != 0 || _pullX.isActive) {
      _pullX.springTo(0, LensMetrics.settle, _now);
    }
    if (_pullY.value != 0 || _pullY.isActive) {
      _pullY.springTo(0, LensMetrics.settle, _now);
    }
  }

  @override
  Widget build(BuildContext context) {
    final level = ExpressiveMotion.levelOf(context);
    // 禁用态也要保留 PressTransform（值为 0），让「按不动」与「没装在树上」可区分；
    // 是否真的鼓由 widget.enabled 在指针回调里再判。
    final active = level.allowsElasticPress;
    // 标准档也允许跟手；只有关闭动效时才完全不做拖拽形变。
    _allowPull = level != MotionLevel.off;
    if (!active) {
      if (_ticker?.isActive == true) {
        _ticker?.stop();
        _lift.reset();
        _pullX.reset();
        _pullY.reset();
      }
      return widget.child;
    }
    return Listener(
      behavior: HitTestBehavior.deferToChild,
      onPointerDown: _handlePointerDown,
      onPointerMove: _allowPull ? _handlePointerMove : null,
      onPointerUp: _handlePointerEnd,
      onPointerCancel: _handlePointerEnd,
      child: AnimatedBuilder(
        animation: _repaint,
        builder: (_, child) => PressTransform(
          lift: _lift.value,
          pull: Offset(_pullX.value, _pullY.value),
          child: child,
        ),
        child: widget.child,
      ),
    );
  }
}

/// 把 [ElasticPress] 的形变套给子树，并在这一层把按钮自己的水波纹关掉。
class ElasticButton extends StatelessWidget {
  const ElasticButton({super.key, this.enabled = true, required this.child});

  final bool enabled;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!ExpressiveMotion.isElasticPressEnabled(context)) return child;
    final theme = Theme.of(context);
    return ElasticPress(
      enabled: enabled,
      child: Theme(
        data: theme.copyWith(
          splashFactory: NoSplash.splashFactory,
          highlightColor: Colors.transparent,
        ),
        child: IconTheme(
          data: IconTheme.of(context),
          child: IconButtonTheme(
            data: IconButtonThemeData(
              style: ElasticPress.buttonStyle.merge(
                IconButtonTheme.of(context).style,
              ),
            ),
            child: FilledButtonTheme(
              data: FilledButtonThemeData(
                style: ElasticPress.buttonStyle.merge(
                  FilledButtonTheme.of(context).style,
                ),
              ),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

/// 只在 paint 层施加形变的自绘层。布局与命中测试始终按静止位置算。
class PressTransform extends SingleChildRenderObjectWidget {
  const PressTransform({
    super.key,
    required this.lift,
    required this.pull,
    super.child,
  });

  /// 按下程度（0..1）：鼓起多少。
  final double lift;

  /// 被手指拽走的量（像素）。
  final Offset pull;

  @override
  RenderObject createRenderObject(BuildContext context) {
    return RenderPressTransform(lift: lift, pull: pull);
  }

  @override
  void updateRenderObject(
    BuildContext context,
    RenderPressTransform renderObject,
  ) {
    renderObject
      ..lift = lift
      ..pull = pull;
  }
}

class RenderPressTransform extends RenderProxyBox {
  RenderPressTransform({required this._lift, required Offset pull})
    : _pull = pull;

  double _lift;
  Offset _pull;

  set lift(double value) {
    if (value == _lift) return;
    _lift = value;
    markNeedsPaint();
  }

  set pull(Offset value) {
    if (value == _pull) return;
    _pull = value;
    markNeedsPaint();
  }

  Matrix4 get _transform {
    final swell =
        1 +
        _lift *
            math.min(
              LensMetrics.pressGrowth * 2,
              LensMetrics.maxPressGrowth / size.longestSide,
            );
    final scaleX =
        swell * (1 + _pull.dx.abs() / size.width * LensMetrics.pullStretch);
    final scaleY =
        swell * (1 + _pull.dy.abs() / size.height * LensMetrics.pullStretch);
    final center = size.center(Offset.zero);
    return Matrix4.diagonal3Values(scaleX, scaleY, 1)..setTranslationRaw(
      center.dx * (1 - scaleX) + _pull.dx,
      center.dy * (1 - scaleY) + _pull.dy,
      0,
    );
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (child == null || size.isEmpty || (_lift == 0 && _pull == .zero)) {
      layer = null;
      super.paint(context, offset);
      return;
    }
    layer = context.pushTransform(
      needsCompositing,
      offset,
      _transform,
      super.paint,
      oldLayer: layer is TransformLayer ? layer as TransformLayer? : null,
    );
  }
}
