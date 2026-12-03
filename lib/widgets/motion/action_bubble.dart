import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/widgets/control_shape.dart';
import 'package:zephyr/widgets/motion/expressive_motion.dart';
import 'package:zephyr/widgets/spring_lens/spring_lens_value.dart';

/// 工具按钮、搜索入口共用的瞬时悬停气泡反馈。
///
/// 性能优化：
/// - 仅在 [MotionLevel.full] 下启用；标准/精简/关闭档位直接透传 child，零开销；
/// - 6 路弹簧均采用 [SpringLensValue] 懒 Ticker，未悬停时零常驻 Ticker 分配。
/// 悬停气泡是否启用：标准档也启用；只有用户显式关闭动效才整块透传。
/// 系统级 `disableAnimations` 仍显示气泡，但按静止尺寸立即落位。
bool _actionBubbleEnabled(BuildContext context) =>
    ExpressiveMotion.levelOf(context) != MotionLevel.off ||
    MediaQuery.disableAnimationsOf(context);

class ActionBubbleRegion extends StatefulWidget {
  const ActionBubbleRegion({super.key, required this.child});
  final Widget child;

  static bool contains(BuildContext context) =>
      context.findAncestorStateOfType<_ActionBubbleRegionState>() != null;

  @override
  State<ActionBubbleRegion> createState() => _ActionBubbleRegionState();
}

class _ActionBubbleRegionState extends State<ActionBubbleRegion>
    with TickerProviderStateMixin {
  final _key = GlobalKey();
  SpringLensValue? _x;
  SpringLensValue? _y;
  SpringLensValue? _width;
  SpringLensValue? _height;
  SpringLensValue? _alpha;
  SpringLensValue? _corner;
  Listenable? _motion;
  _ActionBubbleTargetState? _hovered;
  _ActionBubbleTargetState? _focused;
  bool _positioned = false;
  bool _enabled = false;

  void _ensureSprings() {
    if (_motion != null) return;
    _x = SpringLensValue(this, 0);
    _y = SpringLensValue(this, 0);
    _width = SpringLensValue(this, 0);
    _height = SpringLensValue(this, 0);
    _alpha = SpringLensValue(this, 0);
    _corner = SpringLensValue(this, ControlShape.corner);
    _motion = Listenable.merge([
      _x!,
      _y!,
      _width!,
      _height!,
      _alpha!,
      _corner!,
    ]);
  }

  void show(
    _ActionBubbleTargetState target, {
    bool focus = false,
    Offset? point,
  }) {
    if (!_enabled) return;
    final wasUninitialized = _motion == null;
    _ensureSprings();
    if (focus) {
      _focused = target;
    } else {
      _hovered = target;
    }
    _move(target, point: point);
    if (wasUninitialized && mounted) {
      setState(() {});
    }
  }

  void _move(_ActionBubbleTargetState target, {Offset? point}) {
    final box = target.context.findRenderObject();
    final region = _key.currentContext?.findRenderObject();
    if (box is! RenderBox ||
        !box.hasSize ||
        region is! RenderBox ||
        !region.hasSize) {
      return;
    }
    var local = Offset.zero & box.size;
    if (point != null && target.widget.rectAt != null) {
      local = target.widget.rectAt!(box.globalToLocal(point), box.size);
    }
    final origin = region.globalToLocal(box.localToGlobal(local.topLeft));
    final rect = origin & local.size;
    final reduced = !ExpressiveMotion.levelOf(context).allowsSpring;
    void update(SpringLensValue value, double destination) {
      if (!_positioned || reduced) {
        value.jumpTo(destination);
      } else if (value.target != destination) {
        value.springTo(destination, LensMetrics.settle);
      }
    }

    update(_corner!, target.widget.corner);
    update(_x!, rect.center.dx);
    update(_y!, rect.center.dy);
    update(_width!, rect.width);
    update(_height!, rect.height);
    _positioned = true;
    if (reduced) {
      _alpha!.jumpTo(1);
    } else if (_alpha!.target != 1) {
      _alpha!.springTo(1, LensMetrics.track);
    }
  }

  void hide(_ActionBubbleTargetState target, {bool focus = false}) {
    if (focus && _focused == target) _focused = null;
    if (!focus && _hovered == target) _hovered = null;
    if (_alpha == null) return;
    final remaining = _hovered ?? _focused;
    if (remaining != null && remaining.mounted && _enabled) {
      _move(remaining);
    } else if (!_enabled) {
      _alpha!.jumpTo(0);
    } else {
      _alpha!.springTo(0, LensMetrics.track);
    }
  }

  void forget(_ActionBubbleTargetState target) {
    if (_hovered == target) _hovered = null;
    if (_focused == target) _focused = null;
    if (_hovered == null && _focused == null) {
      _alpha?.jumpTo(0);
    }
  }

  @override
  void dispose() {
    _x?.dispose();
    _y?.dispose();
    _width?.dispose();
    _height?.dispose();
    _alpha?.dispose();
    _corner?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final level = ExpressiveMotion.levelOf(context);
    // 标准档也保留悬停气泡；只有用户显式关掉动效才整块透传。系统级
    // `disableAnimations` 仍显示气泡，但按静止尺寸立即落位（见 _move）。
    _enabled =
        level != MotionLevel.off || MediaQuery.disableAnimationsOf(context);
    if (!_enabled || _motion == null) {
      if (!_enabled && (_alpha?.value ?? 0) != 0) {
        _alpha?.jumpTo(0);
      }
      return KeyedSubtree(key: _key, child: widget.child);
    }
    return CustomPaint(
      key: _key,
      foregroundPainter: ActionBubblePainter(
        motion: _motion!,
        rect: () => Rect.fromCenter(
          center: Offset(_x!.value, _y!.value),
          width: _width!.value.clamp(0, double.infinity),
          height: _height!.value.clamp(0, double.infinity),
        ),
        alpha: () => _alpha!.value.clamp(0, 1),
        color: Theme.of(context).colorScheme.primary,
        corner: () => _corner!.value,
      ),
      child: widget.child,
    );
  }
}

class ActionBubblePainter extends CustomPainter {
  ActionBubblePainter({
    required Listenable motion,
    required this.rect,
    required this.alpha,
    required this.color,
    required this.corner,
  }) : super(repaint: motion);
  final Rect Function() rect;
  final double Function() alpha;
  final Color color;
  final double Function() corner;

  @override
  void paint(Canvas canvas, Size size) {
    if (alpha() <= 0) return;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect(), Radius.circular(corner().clamp(0, 1000))),
      Paint()..color = color.withValues(alpha: .10 * alpha()),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(ActionBubblePainter oldDelegate) =>
      oldDelegate.color != color;
}

class ActionBubbleTarget extends StatefulWidget {
  const ActionBubbleTarget({
    super.key,
    required this.child,
    this.enabled = true,
    this.observeFocus = true,
    this.rectAt,
    this.corner = ControlShape.corner,
  });
  final Widget child;
  final bool enabled;

  /// 外层组件已经管理键盘焦点时，不额外插入焦点节点。
  final bool observeFocus;
  final double corner;

  /// 多个页签共用一个入口时，按指针位置返回某一格的静止几何。
  final Rect Function(Offset position, Size size)? rectAt;

  @override
  State<ActionBubbleTarget> createState() => _ActionBubbleTargetState();
}

class _ActionBubbleTargetState extends State<ActionBubbleTarget> {
  _ActionBubbleRegionState? _region;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _region = _actionBubbleEnabled(context)
        ? context.findAncestorStateOfType<_ActionBubbleRegionState>()
        : null;
  }

  @override
  void deactivate() {
    _region?.forget(this);
    _region = null;
    super.deactivate();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled || !_actionBubbleEnabled(context) || _region == null) {
      return widget.child;
    }
    return MouseRegion(
      onEnter: (event) => _region?.show(this, point: event.position),
      onHover: (event) => _region?.show(this, point: event.position),
      onExit: (_) => _region?.hide(this),
      child: widget.observeFocus
          ? Focus(
              canRequestFocus: false,
              onFocusChange: (focused) {
                if (focused) {
                  _region?.show(this, focus: true);
                } else {
                  _region?.hide(this, focus: true);
                }
              },
              child: _pointerFeedback(),
            )
          : _pointerFeedback(),
    );
  }

  Widget _pointerFeedback() => Listener(
    onPointerDown: (event) {
      if (event.kind == PointerDeviceKind.touch) return;
      _region?.show(this, point: event.position);
    },
    onPointerUp: (event) {
      if (event.kind != PointerDeviceKind.mouse) _region?.hide(this);
    },
    onPointerCancel: (_) => _region?.hide(this),
    child: widget.child,
  );
}
