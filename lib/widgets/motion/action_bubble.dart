import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:material_ui/material_ui.dart';
import 'package:venire_design_system/venire_design_system.dart';
import 'package:zephyr/widgets/motion/expressive_motion.dart';

/// 轻量悬停作用域标记：不再维护跨目标弹簧滑行气泡，保留作用域标记以兼容既有调用方。
class ActionBubbleRegion extends StatelessWidget {
  const ActionBubbleRegion({super.key, required this.child});

  final Widget child;

  static bool contains(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_ActionBubbleRegionMarker>() !=
      null;

  @override
  Widget build(BuildContext context) =>
      _ActionBubbleRegionMarker(child: child);
}

class _ActionBubbleRegionMarker extends InheritedWidget {
  const _ActionBubbleRegionMarker({required super.child});

  @override
  bool updateShouldNotify(covariant _ActionBubbleRegionMarker oldWidget) =>
      false;
}

/// 单个交互目标的普通悬停/焦点淡入淡出高亮，接入 `venire_design_system`
/// [VenireMotionRole.microEffect]（无跨目标弹簧滚动/滑行特效）。
class ActionBubbleTarget extends StatefulWidget {
  const ActionBubbleTarget({
    super.key,
    required this.child,
    this.enabled = true,
    this.observeFocus = true,
    this.rectAt,
    this.corner = VenireShapes.medium,
  });

  final Widget child;
  final bool enabled;

  /// 外层组件已经管理键盘焦点时，不额外插入焦点节点。
  final bool observeFocus;
  final double corner;

  /// 多个子项共用一个入口时，按指针位置返回对应子项的局部静止矩形。
  final Rect Function(Offset position, Size size)? rectAt;

  @override
  State<ActionBubbleTarget> createState() => _ActionBubbleTargetState();
}

class _ActionBubbleTargetState extends State<ActionBubbleTarget> {
  bool _hovered = false;
  bool _focused = false;
  Rect? _localRect;

  bool get _active => _hovered || _focused;

  void _updateHover(bool hovered, {Offset? globalPosition}) {
    Rect? nextRect = _localRect;
    if (!hovered) {
      nextRect = null;
    } else if (widget.rectAt != null && globalPosition != null) {
      final box = context.findRenderObject();
      if (box is RenderBox && box.hasSize) {
        nextRect = widget.rectAt!(box.globalToLocal(globalPosition), box.size);
      }
    }
    if (_hovered == hovered && _localRect == nextRect) return;
    setState(() {
      _hovered = hovered;
      _localRect = nextRect;
    });
  }

  void _updateFocus(bool focused) {
    if (_focused == focused) return;
    setState(() {
      _focused = focused;
      if (!focused && !_hovered) _localRect = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) return widget.child;

    final spec = ExpressiveMotion.roleOf(
      context,
      VenireMotionRole.microEffect,
    );
    final highlightColor = Theme.of(
      context,
    ).colorScheme.onSurface.withValues(alpha: 0.08);
    final shape = RoundedSuperellipseBorder(
      borderRadius: BorderRadius.circular(widget.corner.clamp(0, 1000)),
    );

    final overlay = IgnorePointer(
      child: AnimatedOpacity(
        opacity: _active ? 1.0 : 0.0,
        duration: spec.duration,
        curve: spec.curve,
        child: DecoratedBox(
          decoration: ShapeDecoration(color: highlightColor, shape: shape),
          child: const SizedBox.expand(),
        ),
      ),
    );

    final rect = _localRect;
    final decorated = Stack(
      fit: StackFit.passthrough,
      children: [
        widget.child,
        if (widget.rectAt != null)
          if (rect != null)
            Positioned.fromRect(rect: rect, child: overlay)
          else
            const SizedBox.shrink()
        else
          Positioned.fill(child: overlay),
      ],
    );

    final withMouse = MouseRegion(
      opaque: false,
      onEnter: (event) {
        if (event.kind == PointerDeviceKind.touch) return;
        _updateHover(true, globalPosition: event.position);
      },
      onHover: (event) {
        if (event.kind == PointerDeviceKind.touch) return;
        _updateHover(true, globalPosition: event.position);
      },
      onExit: (_) => _updateHover(false),
      child: decorated,
    );

    if (!widget.observeFocus) return withMouse;
    return Focus(
      canRequestFocus: false,
      onFocusChange: _updateFocus,
      child: withMouse,
    );
  }
}
