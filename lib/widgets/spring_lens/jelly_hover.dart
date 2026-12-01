// 悬停时的果冻回弹 —— 仅在 [MotionLevel.full] 下启用，其余档位零开销透传。

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/widgets/motion/expressive_motion.dart';
import 'package:zephyr/widgets/spring_lens/spring_lens_value.dart';

/// 把子树悬停时的形变量算出来交回给 [builder]。
class JellyHover extends StatefulWidget {
  const JellyHover({
    super.key,
    required this.builder,
    this.strength = JellyHover.hoverScale,
    this.enabled = true,
  });

  static const double hoverScale = LensMetrics.pressGrowth / 2;

  final Widget Function(BuildContext context, double swellX, double swellY)
  builder;

  final double strength;

  final bool enabled;

  @override
  State<JellyHover> createState() => _JellyHoverState();
}

class _JellyHoverState extends State<JellyHover> with TickerProviderStateMixin {
  SpringLensValue? _x;
  SpringLensValue? _y;
  Listenable? _motion;
  bool _hovered = false;

  void _ensureSprings() {
    if (_motion != null) return;
    _x = SpringLensValue(this, 0);
    _y = SpringLensValue(this, 0);
    _motion = Listenable.merge([_x!, _y!]);
  }

  @override
  void dispose() {
    _x?.dispose();
    _y?.dispose();
    super.dispose();
  }

  void _setHovered(bool hovered) {
    if (!widget.enabled || _hovered == hovered) return;
    _hovered = hovered;
    final wasUninitialized = _motion == null;
    _ensureSprings();
    if (hovered) {
      _x!.springTo(1, LensMetrics.hover);
      _y!.springTo(1, LensMetrics.settle);
    } else {
      _x!.springTo(0, LensMetrics.settle);
      _y!.springTo(0, LensMetrics.settle);
    }
    if (wasUninitialized && mounted) {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final active =
        widget.enabled && ExpressiveMotion.isHoverMotionEnabled(context);
    if (!active) {
      return widget.builder(context, 0, 0);
    }
    final s = widget.strength;
    return MouseRegion(
      opaque: false,
      onEnter: _handleEnter,
      onExit: _handleExit,
      child: _motion == null
          ? widget.builder(context, 0, 0)
          : AnimatedBuilder(
              animation: _motion!,
              builder: (context, _) => Transform(
                transform: Matrix4.diagonal3Values(
                  1 + _x!.value * s,
                  1 + _y!.value * s,
                  1,
                ),
                alignment: Alignment.center,
                transformHitTests: false,
                child: widget.builder(context, _x!.value, _y!.value),
              ),
            ),
    );
  }

  void _handleEnter(PointerEnterEvent event) {
    if (event.kind == PointerDeviceKind.touch) return;
    _setHovered(true);
  }

  void _handleExit(PointerExitEvent event) {
    if (event.kind == PointerDeviceKind.touch) return;
    _setHovered(false);
  }
}
