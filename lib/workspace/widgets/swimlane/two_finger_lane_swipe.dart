import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

/// Observes touch without entering the gesture arena. A parent drag recognizer
/// would compete with the lane's own scrolling and pinch-to-zoom before it
/// knew whether a second finger was even present.
class TwoFingerLaneSwipe extends StatefulWidget {
  const TwoFingerLaneSwipe({
    super.key,
    required this.onSwipe,
    required this.child,
  });

  /// A left swipe selects the next page (+1); a right swipe selects the previous.
  /// Return true only if a lane change was handled.
  final bool Function(int step) onSwipe;
  final Widget child;

  @override
  State<TwoFingerLaneSwipe> createState() => _TwoFingerLaneSwipeState();
}

class _TwoFingerLaneSwipeState extends State<TwoFingerLaneSwipe> {
  final _touches = <int, Offset>{};
  Map<int, Offset>? _start;
  bool _blocked = false;

  void _down(PointerDownEvent event) {
    if (event.kind != PointerDeviceKind.touch) return;
    if (_touches.isEmpty) {
      _start = null;
      _blocked = false;
    }
    _touches[event.pointer] = event.position;
    if (_touches.length == 2 && !_blocked) {
      // Measure from when both fingers are on the screen.
      _start = Map.of(_touches);
    } else if (_touches.length > 2) {
      _blocked = true;
    }
  }

  void _move(PointerMoveEvent event) {
    if (!_touches.containsKey(event.pointer)) return;
    _touches[event.pointer] = event.position;
    final start = _start;
    if (_blocked || start == null || _touches.length != 2) return;

    final [a, b] = [for (final id in start.keys) _touches[id]! - start[id]!];
    if (a.dx.abs() > kTouchSlop &&
        b.dx.abs() > kTouchSlop &&
        a.dx.sign != b.dx.sign) {
      _blocked = true; // An intentional pinch cannot turn into a lane swipe.
      return;
    }
    bool isHorizontal(Offset d) =>
        d.dx.abs() >= 48 && d.dx.abs() >= d.dy.abs() * 1.5;
    if (!isHorizontal(a) || !isHorizontal(b) || (a - b).distance > 24) {
      return;
    }

    _blocked = true;
    if (widget.onSwipe(a.dx < 0 ? 1 : -1)) {
      // The gesture now belongs to the workspace. Prevent the original lane
      // from also acting on the release (tap, swipe binding, scroll inertia).
      for (final id in _touches.keys.toList()) {
        GestureBinding.instance.cancelPointer(id);
      }
    }
  }

  void _end(PointerEvent event) {
    if (_touches.remove(event.pointer) == null) return;
    // Do not start a new gesture by replacing a finger before both lift.
    if (_start != null) _blocked = true;
  }

  @override
  Widget build(BuildContext context) => Listener(
    behavior: HitTestBehavior.translucent,
    onPointerDown: _down,
    onPointerMove: _move,
    onPointerUp: _end,
    onPointerCancel: _end,
    child: widget.child,
  );
}
