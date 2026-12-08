part of 'package:zephyr/workspace/widgets/library_view/editorial/library_editorial_canvas.dart';

/// 展墙与插件页的恢复入口，共用已有的条目偏移和虚拟列表。
extension LibraryCanvasViewport on LibraryEditorialCanvasState {
  bool jumpToEntry(String key) {
    if (!_presentation.editorial || !_scroll.hasClients) return false;
    final offset = _entryOffsets[key];
    if (offset == null) return false;
    _scroll.jumpTo(offset.clamp(0.0, _scroll.position.maxScrollExtent));
    return true;
  }

  /// 变高展墙的阅读跟随：先定位远处页，再按实际渲染框居中。
  void revealEntry(String key) {
    var remaining = 5;
    void position(Duration _) {
      if (!mounted || !_scroll.hasClients || remaining-- <= 0) return;
      final renderObject = _anchors['tile:$key']?.currentContext
          ?.findRenderObject();
      if (renderObject != null && renderObject.attached) {
        final viewport = RenderAbstractViewport.maybeOf(renderObject);
        if (viewport != null) {
          // 只滚当前展墙自己的纵向 ScrollController，严禁调用 Scrollable.ensureVisible：
          // 后者会经 showOnScreen 向上冒泡到外层横向泳道条带，导致阅读器按方向键翻页时
          // 整条工作台被劫持跳到页面导航面板。
          final target = viewport
              .getOffsetToReveal(renderObject, 0.5)
              .offset
              .clamp(0.0, _scroll.position.maxScrollExtent)
              .toDouble();
          final duration = ExpressiveMotion.duration(
            context,
            const Duration(milliseconds: 260),
          );
          if (duration == Duration.zero) {
            _scroll.jumpTo(target);
          } else {
            _scroll.animateTo(
              target,
              duration: duration,
              curve: Curves.easeOutCubic,
            );
          }
          return;
        }
      }
      final top = _entryOffsets[key];
      if (top == null) return;
      final offset =
          top +
          (_entryHeights[key] ?? 200) / 2 -
          _scroll.position.viewportDimension / 2;
      _scroll.jumpTo(offset.clamp(0.0, _scroll.position.maxScrollExtent));
      WidgetsBinding.instance.addPostFrameCallback(position);
      WidgetsBinding.instance.scheduleFrame();
    }

    WidgetsBinding.instance.addPostFrameCallback(position);
    WidgetsBinding.instance.scheduleFrame();
  }
}
