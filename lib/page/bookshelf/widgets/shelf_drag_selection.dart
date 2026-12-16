import 'dart:async';
import 'dart:math' show max, min;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

Rect? _globalBounds(BuildContext context) {
  final renderObject = context.findRenderObject();
  if (renderObject is! RenderBox || !renderObject.hasSize) return null;
  return renderObject.localToGlobal(Offset.zero) & renderObject.size;
}

/// 直接命中当前网格，菜单遮在上方时也能拖选下面的卡片。
class _DragIndex {
  const _DragIndex(this.index);
  final int index;
}

class ShelfDragSelection<T> extends StatefulWidget {
  const ShelfDragSelection({
    super.key,
    required this.ids,
    required this.selectionMode,
    required this.controller,
    required this.selected,
    required this.onChanged,
    required this.child,
  });

  final List<T> ids;
  final bool selectionMode;
  final ScrollController controller;
  final Set<T> Function() selected;
  final ValueChanged<Set<T>> onChanged;
  final Widget child;

  @override
  ShelfDragSelectionState<T> createState() => ShelfDragSelectionState<T>();
}

/// 从右上角勾选区可以纵向起手，其余区域的纵向手势仍交给滚动列表。
class ShelfDragItem extends StatelessWidget {
  const ShelfDragItem({super.key, required this.index, required this.child});
  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final drag = context.findAncestorStateOfType<ShelfDragSelectionState>();
    return MetaData(
      metaData: _DragIndex(index),
      child: Stack(
        fit: StackFit.passthrough,
        clipBehavior: Clip.none,
        children: [
          child,
          if (drag != null && drag.widget.selectionMode)
            Positioned(
              top: 0,
              right: 0,
              width: 48,
              height: 48,
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                excludeFromSemantics: true,
                onVerticalDragStart: (_) => drag._begin(),
              ),
            ),
        ],
      ),
    );
  }
}

class ShelfDragSelectionState<T> extends State<ShelfDragSelection<T>> {
  int? _pointer;
  Offset _start = Offset.zero;
  Offset _position = Offset.zero;
  int? _anchor;
  int? _last;
  late Set<T> _initial;
  Timer? _timer;

  void dragFromMenu(T id, Offset? position) {
    if (position == null) {
      _reset();
      return;
    }
    _position = position;
    if (_anchor == null) {
      final index = widget.ids.indexOf(id);
      if (index < 0) return;
      _anchor = index;
      _initial = widget.selected();
    }
    _extend();
  }

  int? _hit(Offset position) {
    final box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return null;
    final result = BoxHitTestResult();
    box.hitTest(result, position: box.globalToLocal(position));
    for (final hit in result.path) {
      final target = hit.target;
      if (target is RenderMetaData && target.metaData is _DragIndex) {
        return (target.metaData as _DragIndex).index;
      }
    }
    return null;
  }

  void _begin() {
    _anchor = _hit(_start);
    if (_anchor == null) return;
    _initial = widget.selected();
    _extend();
  }

  void _extend() {
    final anchor = _anchor;
    if (anchor == null || anchor >= widget.ids.length) return;
    final view = _globalBounds(context);
    if (view == null) return;
    final dy = _position.dy;
    final edge = dy < view.top + 56
        ? dy - view.top - 56
        : dy > view.bottom - 88
        ? dy - view.bottom + 88
        : 0.0;
    if (edge == 0 || view.height < 150) {
      _timer?.cancel();
      _timer = null;
    } else {
      _timer ??= Timer.periodic(const Duration(milliseconds: 16), (_) {
        if (!widget.controller.hasClients) return;
        final scroll = widget.controller.position;
        final speed = (_position.dy < view.center.dy
            ? _position.dy - view.top - 56
            : _position.dy - view.bottom + 88);
        final next = (scroll.pixels + (speed * .23).clamp(-18.0, 18.0))
            .clamp(scroll.minScrollExtent, scroll.maxScrollExtent)
            .toDouble();
        if (next != scroll.pixels) scroll.jumpTo(next);
        _extend();
      });
    }
    final index =
        _hit(
          Offset(
            _position.dx,
            dy.clamp(view.top + 1, view.bottom - 1).toDouble(),
          ),
        ) ??
        _last ??
        anchor;
    if (index == _last || index >= widget.ids.length) return;
    _last = index;
    // 每次在手势起点的快照上应用区间，回拖时恢复原选中状态。
    final selected = {..._initial};
    final range = widget.ids.getRange(
      min(anchor, index),
      max(anchor, index) + 1,
    );
    if (_initial.contains(widget.ids[anchor])) {
      selected.removeAll(range);
    } else {
      selected.addAll(range);
    }
    widget.onChanged(selected);
  }

  @override
  void didUpdateWidget(ShelfDragSelection<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.controller != oldWidget.controller ||
        (oldWidget.selectionMode && !widget.selectionMode)) {
      _reset();
    }
  }

  void _reset() {
    _timer?.cancel();
    _timer = null;
    _pointer = _anchor = _last = null;
  }

  @override
  void dispose() {
    _reset();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: (event) {
      if (_pointer != null) return;
      _pointer = event.pointer;
      _start = _position = event.position;
    },
    onPointerMove: (event) {
      if (event.pointer != _pointer) return;
      _position = event.position;
      if (_anchor != null) _extend();
    },
    onPointerUp: (event) {
      if (event.pointer != _pointer) return;
      _reset();
    },
    onPointerCancel: (event) {
      if (event.pointer == _pointer) _reset();
    },
    child: GestureDetector(
      onHorizontalDragStart: widget.selectionMode ? (_) => _begin() : null,
      child: widget.child,
    ),
  );
}
