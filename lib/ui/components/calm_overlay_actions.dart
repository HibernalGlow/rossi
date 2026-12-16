import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/ui/components/calm_button.dart';
import 'package:zephyr/ui/components/calm_scroll.dart';
import 'package:zephyr/ui/theme/calm_theme.dart';

/// 上下文弹出菜单项（支持图标、快捷键、分割线与危险态）。
class CalmPopupMenuEntry<T> {
  const CalmPopupMenuEntry.item({
    required T this.value,
    required String this.label,
    this.icon,
    this.shortcut,
    this.onDrag,
    this.danger = false,
  }) : isDivider = false;

  const CalmPopupMenuEntry.divider()
    : value = null,
      label = null,
      icon = null,
      shortcut = null,
      onDrag = null,
      danger = false,
      isDivider = true;

  final T? value;
  final String? label;
  final IconData? icon;
  final String? shortcut;
  final bool danger;
  final bool isDivider;

  /// 拖动菜单项时传递全局坐标，结束或取消时传 null。
  final ValueChanged<Offset?>? onDrag;
}

double _estimateMenuHeight<T>(
  List<CalmPopupMenuEntry<T>> entries,
  CalmMetrics metrics,
) {
  double height = 14;
  for (final e in entries) {
    height += e.isDivider ? 9 : metrics.menuRowHeight;
  }
  return height;
}

/// 按菜单项内容动态测量合适宽度（图标 + 文案 + 快捷键 + 呼吸余量），避免固定宽导致大面积留白。
double _measureMenuWidth<T>(
  BuildContext context,
  List<CalmPopupMenuEntry<T>> entries, {
  double minWidth = 132,
  double maxWidth = 260,
}) {
  final textDirection = Directionality.of(context);
  final textScaler = MediaQuery.textScalerOf(context);
  final baseStyle = DefaultTextStyle.of(context).style;
  final m = context.calmMetrics;
  final iconSize = m.isPhone
      ? 20.0
      : (m.mode == CalmLayoutMode.tablet ? 18.0 : 15.0);
  final shortcutFontSize = m.isMobile ? 12.0 : 10.0;

  double maxRowWidth = 0;
  for (final entry in entries) {
    if (entry.isDivider) continue;

    final labelPainter = TextPainter(
      text: TextSpan(
        text: entry.label ?? '',
        style: baseStyle.copyWith(
          fontSize: m.bodyCompact,
          fontWeight: entry.danger ? FontWeight.w500 : FontWeight.w400,
        ),
      ),
      maxLines: 1,
      textDirection: textDirection,
      textScaler: textScaler,
    )..layout();

    // 行内边距(20) + 面板内边距(12) + 面板边框(2) + 右侧呼吸留白(14)
    double rowWidth = 48 + labelPainter.width;
    if (entry.icon != null) {
      rowWidth += iconSize + 9;
    }
    if (entry.shortcut != null && entry.shortcut!.isNotEmpty) {
      final shortcutPainter = TextPainter(
        text: TextSpan(
          text: entry.shortcut!,
          style: baseStyle.copyWith(fontSize: shortcutFontSize),
        ),
        maxLines: 1,
        textDirection: textDirection,
        textScaler: textScaler,
      )..layout();
      rowWidth += 12 + shortcutPainter.width;
    }
    if (rowWidth > maxRowWidth) {
      maxRowWidth = rowWidth;
    }
  }

  return maxRowWidth.ceilToDouble().clamp(minWidth, maxWidth).toDouble();
}

/// 统一计算弹出菜单坐标，确保在任意屏幕边缘自动贴边避让与上下翻转。
({
  double left,
  double top,
  double width,
  double maxHeight,
  bool alignRight,
  bool openUp,
})
_computeMenuGeometry({
  required Size overlaySize,
  required EdgeInsets safePadding,
  required Rect anchorRect,
  required double desiredWidth,
  required double estimatedHeight,
  double gap = 6,
  double margin = 10,
}) {
  final minLeft = safePadding.left + margin;
  final maxRight = overlaySize.width - safePadding.right - margin;
  final availableWidth = math.max(120.0, maxRight - minLeft);
  final width = math.min(desiredWidth, availableWidth);

  final fitsLeftAligned = anchorRect.left + width <= maxRight;
  final alignRight = !fitsLeftAligned;
  final rawLeft = alignRight ? anchorRect.right - width : anchorRect.left;
  final left = rawLeft
      .clamp(minLeft, math.max(minLeft, maxRight - width))
      .toDouble();

  final minTop = safePadding.top + margin;
  final maxBottom = overlaySize.height - safePadding.bottom - margin;
  final belowStart = anchorRect.bottom + gap;
  final spaceBelow = math.max(0.0, maxBottom - belowStart);
  final spaceAbove = math.max(0.0, anchorRect.top - gap - minTop);

  final openUp = estimatedHeight > spaceBelow && spaceAbove > spaceBelow;
  final maxHeight = math.max(80.0, openUp ? spaceAbove : spaceBelow);
  final effectiveHeight = math.min(estimatedHeight, maxHeight);
  final rawTop = openUp ? anchorRect.top - gap - effectiveHeight : belowStart;
  final top = rawTop
      .clamp(minTop, math.max(minTop, maxBottom - effectiveHeight))
      .toDouble();

  return (
    left: left,
    top: top,
    width: width,
    maxHeight: maxHeight,
    alignRight: alignRight,
    openUp: openUp,
  );
}

// 每个根 Overlay 同时只保留一个长按 / 右键菜单。
final _dismissContextMenu = Expando<VoidCallback>();

/// 在任意全局坐标处弹出轻盈右键/上下文菜单（自动避让屏幕边缘，桌面端右键书架/文件夹/章节必备）。
Future<T?> showCalmContextMenu<T>(
  BuildContext context, {
  required Offset globalPosition,
  required List<CalmPopupMenuEntry<T>> entries,
  double? menuWidth,
}) {
  final overlay = Overlay.of(context, rootOverlay: true);
  final overlayBox = overlay.context.findRenderObject() as RenderBox?;
  final overlaySize = overlayBox?.size ?? MediaQuery.sizeOf(context);
  final localPos = overlayBox != null
      ? overlayBox.globalToLocal(globalPosition)
      : globalPosition;
  final padding = MediaQuery.paddingOf(context);
  final c = context.calm;
  final m = context.calmMetrics;
  final desiredWidth = menuWidth ?? _measureMenuWidth(context, entries);

  final geo = _computeMenuGeometry(
    overlaySize: overlaySize,
    safePadding: padding,
    anchorRect: Rect.fromLTWH(localPos.dx, localPos.dy, 0, 0),
    desiredWidth: desiredWidth,
    estimatedHeight: _estimateMenuHeight(entries, m),
    gap: 0,
  );

  final completer = Completer<T?>();
  late OverlayEntry overlayEntry;

  void finish([T? result]) {
    if (!completer.isCompleted) {
      completer.complete(result);
    }
  }

  var removed = false;
  void remove() {
    if (removed) return;
    removed = true;
    _dismissContextMenu[overlay] = null;
    overlayEntry.remove();
    overlayEntry.dispose();
    finish();
  }

  overlayEntry = OverlayEntry(
    builder: (_) => _CalmMenuPopupOverlay<T>(
      left: geo.left,
      top: geo.top,
      width: geo.width,
      maxHeight: geo.maxHeight,
      scaleAlignment: Alignment(
        geo.alignRight ? 1.0 : -1.0,
        geo.openUp ? 1.0 : -1.0,
      ),
      calm: c,
      metrics: m,
      entries: entries,
      onSelected: (value) => finish(value),
      onDismissed: remove,
    ),
  );

  _dismissContextMenu[overlay]?.call();
  _dismissContextMenu[overlay] = remove;
  overlay.insert(overlayEntry);
  return completer.future;
}

/// 轻盈动作弹出菜单（锚定触发按钮，自动按内容测宽并避让屏幕左右与上下边缘）。
class CalmPopupMenuButton<T> extends StatefulWidget {
  const CalmPopupMenuButton({
    super.key,
    required this.entries,
    required this.onSelected,
    this.child,
    this.icon,
    this.menuWidth,
  }) : assert((child == null) != (icon == null));

  final List<CalmPopupMenuEntry<T>> entries;
  final ValueChanged<T> onSelected;
  final Widget? child;
  final IconData? icon;
  final double? menuWidth;

  @override
  State<CalmPopupMenuButton<T>> createState() => _CalmPopupMenuButtonState<T>();
}

/// 列表筛选行里显示当前排序的胶囊按钮。
class CalmSortMenu<T> extends StatelessWidget {
  const CalmSortMenu({
    super.key,
    required this.label,
    required this.entries,
    required this.onSelected,
  });
  final String label;
  final List<CalmPopupMenuEntry<T>> entries;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    final c = context.calm;
    final m = context.calmMetrics;
    return CalmPopupMenuButton<T>(
      entries: entries,
      onSelected: onSelected,
      child: Container(
        constraints: BoxConstraints(
          minHeight: m.isMobile ? m.pillTabHeight : 28,
        ),
        padding: EdgeInsets.symmetric(horizontal: m.isMobile ? 12 : 10),
        decoration: BoxDecoration(
          color: c.surface2,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Icon(
              Icons.sort_rounded,
              size: m.isMobile ? 18 : 13,
              color: c.text3,
            ),
            const SizedBox(width: 5),
            Text(
              label,
              textHeightBehavior: kCalmTextHeightBehavior,
              strutStyle: calmStrut(m.caption),
              style: TextStyle(
                fontSize: m.caption,
                fontWeight: FontWeight.w500,
                color: c.text2,
                height: 1.2,
                leadingDistribution: TextLeadingDistribution.even,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CalmPopupMenuButtonState<T> extends State<CalmPopupMenuButton<T>> {
  final GlobalKey<_CalmMenuPopupOverlayState<T>> _overlayKey = GlobalKey();
  OverlayEntry? _entry;
  bool _open = false;

  void _removeEntryImmediately() {
    final entry = _entry;
    _entry = null;
    if (entry != null && entry.mounted) {
      entry.remove();
    }
    if (mounted && _open) {
      setState(() => _open = false);
    }
  }

  void _close() {
    final overlayState = _overlayKey.currentState;
    if (overlayState != null) {
      overlayState.dismiss();
    } else {
      _removeEntryImmediately();
    }
  }

  void _toggle() {
    if (_open) {
      _close();
      return;
    }
    final overlay = Overlay.of(context, rootOverlay: true);
    final overlayBox = overlay.context.findRenderObject() as RenderBox?;
    final box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;

    final overlaySize = overlayBox?.size ?? MediaQuery.sizeOf(context);
    final topLeft = box.localToGlobal(Offset.zero, ancestor: overlayBox);
    final anchorRect = topLeft & box.size;
    final padding = MediaQuery.paddingOf(context);
    final c = context.calm;
    final m = context.calmMetrics;

    final desiredWidth =
        widget.menuWidth ?? _measureMenuWidth(context, widget.entries);
    final geo = _computeMenuGeometry(
      overlaySize: overlaySize,
      safePadding: padding,
      anchorRect: anchorRect,
      desiredWidth: desiredWidth,
      estimatedHeight: _estimateMenuHeight(widget.entries, m),
      gap: 6,
    );

    _entry = OverlayEntry(
      builder: (_) => _CalmMenuPopupOverlay<T>(
        key: _overlayKey,
        left: geo.left,
        top: geo.top,
        width: geo.width,
        maxHeight: geo.maxHeight,
        scaleAlignment: Alignment(
          geo.alignRight ? 1.0 : -1.0,
          geo.openUp ? 1.0 : -1.0,
        ),
        calm: c,
        metrics: m,
        entries: widget.entries,
        onSelected: (value) {
          widget.onSelected(value);
        },
        onDismissed: _removeEntryImmediately,
      ),
    );
    overlay.insert(_entry!);
    setState(() => _open = true);
  }

  @override
  void dispose() {
    final entry = _entry;
    _entry = null;
    if (entry != null && entry.mounted) {
      entry.remove();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final icon = widget.icon;
    if (icon != null) return CalmIconButton(icon: icon, onPressed: _toggle);
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _toggle,
        child: CalmPressFeedback(child: widget.child!),
      ),
    );
  }
}

class _CalmMenuPopupOverlay<T> extends StatefulWidget {
  const _CalmMenuPopupOverlay({
    super.key,
    required this.left,
    required this.top,
    required this.width,
    required this.maxHeight,
    required this.scaleAlignment,
    required this.calm,
    required this.metrics,
    required this.entries,
    required this.onSelected,
    required this.onDismissed,
  });

  final double left;
  final double top;
  final double width;
  final double maxHeight;
  final Alignment scaleAlignment;
  final CalmColors calm;
  final CalmMetrics metrics;
  final List<CalmPopupMenuEntry<T>> entries;
  final ValueChanged<T> onSelected;
  final VoidCallback onDismissed;

  @override
  State<_CalmMenuPopupOverlay<T>> createState() =>
      _CalmMenuPopupOverlayState<T>();
}

/// Both anchored menus use the same timing, measured from their trigger corner.
class _MenuMotion {
  _MenuMotion(TickerProvider vsync, {bool initiallyOpen = false})
    : controller = AnimationController(
        vsync: vsync,
        value: initiallyOpen ? 1 : 0,
        duration: const Duration(milliseconds: 160),
        reverseDuration: const Duration(milliseconds: 110),
      );

  final AnimationController controller;
  late final _progress = CurvedAnimation(
    parent: controller,
    curve: Curves.easeOutCubic,
    reverseCurve: Curves.easeIn,
  );
  late final _scale = _progress.drive(Tween<double>(begin: 0.94, end: 1));

  Widget transition({required Alignment alignment, required Widget child}) =>
      FadeTransition(
        opacity: _progress,
        child: ScaleTransition(
          scale: _scale,
          alignment: alignment,
          child: child,
        ),
      );

  void dispose() {
    _progress.dispose();
    controller.dispose();
  }
}

class _CalmMenuPopupOverlayState<T> extends State<_CalmMenuPopupOverlay<T>>
    with SingleTickerProviderStateMixin {
  late final _motion = _MenuMotion(this);

  bool _closing = false;

  @override
  void initState() {
    super.initState();
    _motion.controller.forward();
  }

  Future<void> dismiss() async {
    if (_closing) return;
    _closing = true;
    try {
      await _motion.controller.reverse();
    } catch (_) {
      // 已被 dispose 时忽略。
    }
    if (mounted) {
      widget.onDismissed();
    }
  }

  bool _dragging = false;

  // 菜单退场后继续持有本次手势，直到松手再移除 OverlayEntry。
  void _drag(ValueChanged<Offset?> update, Offset? position) {
    if (position == null) {
      if (!_dragging) return;
      _dragging = false;
      unawaited(dismiss());
    } else if (!_dragging) {
      _dragging = true;
      _motion.controller.reverse();
    }
    update(position);
  }

  void _handleSelect(T value) {
    if (_closing) return;
    widget.onSelected(value);
    unawaited(dismiss());
  }

  @override
  void dispose() {
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.calm;
    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): dismiss},
      child: Focus(
        autofocus: true,
        child: Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: dismiss,
                onSecondaryTap: dismiss,
              ),
            ),
            Positioned(
              left: widget.left,
              top: widget.top,
              child: _motion.transition(
                alignment: widget.scaleAlignment,
                child: Material(
                  color: Colors.transparent,
                  child: Container(
                    width: widget.width,
                    constraints: BoxConstraints(maxHeight: widget.maxHeight),
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: c.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: c.border),
                      boxShadow: c.shadowMd,
                    ),
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (final entry in widget.entries)
                            if (entry.isDivider)
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 4,
                                ),
                                child: Divider(height: 1, color: c.border),
                              )
                            else
                              _MenuActionRow(
                                onDrag: entry.onDrag == null
                                    ? null
                                    : (position) =>
                                          _drag(entry.onDrag!, position),
                                label: entry.label!,
                                icon: entry.icon,
                                shortcut: entry.shortcut,
                                danger: entry.danger,
                                calm: c,
                                metrics: widget.metrics,
                                onTap: () => _handleSelect(entry.value as T),
                              ),
                        ],
                      ),
                    ).withWindowsWheel(),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MenuActionRow extends StatefulWidget {
  const _MenuActionRow({
    this.onDrag,
    required this.label,
    required this.danger,
    required this.calm,
    required this.metrics,
    required this.onTap,
    this.icon,
    this.shortcut,
  });

  final String label;
  final IconData? icon;
  final String? shortcut;
  final bool danger;
  final CalmColors calm;
  final CalmMetrics metrics;
  final VoidCallback onTap;
  final ValueChanged<Offset?>? onDrag;

  @override
  State<_MenuActionRow> createState() => _MenuActionRowState();
}

class _MenuActionRowState extends State<_MenuActionRow> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final c = widget.calm;
    final m = widget.metrics;
    final fg = widget.danger ? c.danger : c.text;
    final bg = _hovered
        ? (widget.danger ? c.dangerSoft : c.surface2)
        : Colors.transparent;
    final iconSize = m.isPhone
        ? 20.0
        : (m.mode == CalmLayoutMode.tablet ? 18.0 : 15.0);
    final shortcutFontSize = m.isMobile ? 12.0 : 10.0;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        onPanStart: widget.onDrag == null
            ? null
            : (d) => widget.onDrag!(d.globalPosition),
        onPanUpdate: widget.onDrag == null
            ? null
            : (d) => widget.onDrag!(d.globalPosition),
        onPanEnd: widget.onDrag == null ? null : (_) => widget.onDrag!(null),
        onPanCancel: widget.onDrag == null ? null : () => widget.onDrag!(null),
        child: Container(
          constraints: BoxConstraints(minHeight: m.menuRowHeight),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              if (widget.icon != null) ...[
                Icon(
                  widget.icon,
                  size: iconSize,
                  color: widget.danger ? c.danger : c.text2,
                ),
                const SizedBox(width: 9),
              ],
              Expanded(
                child: Text(
                  widget.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textHeightBehavior: kCalmTextHeightBehavior,
                  strutStyle: calmStrut(m.bodyCompact),
                  style: TextStyle(
                    fontSize: m.bodyCompact,
                    fontWeight: widget.danger
                        ? FontWeight.w500
                        : FontWeight.w400,
                    color: fg,
                    height: 1.2,
                    leadingDistribution: TextLeadingDistribution.even,
                  ),
                ),
              ),
              if (widget.shortcut != null) ...[
                const SizedBox(width: 8),
                Text(
                  widget.shortcut!,
                  style: TextStyle(fontSize: shortcutFontSize, color: c.text3),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// 放在 Stack 中，始终保留操作栏以便播放进入和退出动画。
class CalmBatchActionOverlay extends StatelessWidget {
  const CalmBatchActionOverlay({
    super.key,
    required this.visible,
    required this.child,
    this.maxWidth = 620,
    this.bottomInset,
  });
  final bool visible;
  final Widget child;
  final double maxWidth;

  /// 系统手势区之外的额外底部遮挡高度（如移动端悬浮底栏）。
  /// 为空时只避开 [MediaQuery.padding] 的底部安全区。
  final double? bottomInset;

  @override
  Widget build(BuildContext context) => Positioned(
    bottom:
        8 + math.max(MediaQuery.paddingOf(context).bottom, bottomInset ?? 0),
    left: 8,
    right: 8,
    child: IgnorePointer(
      ignoring: !visible,
      child: ExcludeFocus(
        excluding: !visible,
        child: AnimatedSlide(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          offset: visible ? Offset.zero : const Offset(0, 1),
          child: AnimatedOpacity(
            duration: const Duration(milliseconds: 160),
            opacity: visible ? 1 : 0,
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: maxWidth),
                child: child,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// 多选态底部悬浮批量操作胶囊栏。
///
/// 布局契约：**永远单行**。左侧选中计数、右侧关闭按钮固定可见，
/// 中间 [actions] 在剩余空间内横向滚动（触摸拖动 + 鼠标/触控板拖动 +
/// 鼠标滚轮纵向转横向），因此 320px 窄屏或长语种文案都不会把按钮挤成
/// 两行、也不会让关闭按钮被推出屏幕。可滚动方向上有内容时用一层很浅的
/// 边缘渐隐提示「还能继续拖」。
class CalmBatchActionBar extends StatefulWidget {
  const CalmBatchActionBar({
    super.key,
    required this.selectedCount,
    required this.actions,
    this.onClose,
    this.selectedLabel,
    this.closeTooltip,
    this.selectAllLabel,
    this.onSelectAll,
  });

  final int selectedCount;
  final String? closeTooltip;
  final String? selectAllLabel;
  final VoidCallback? onSelectAll;
  final List<Widget> actions;
  final VoidCallback? onClose;

  /// 自定义选中计数文案；为空时使用本地化的「已选 N 项」。
  final String? selectedLabel;

  @override
  State<CalmBatchActionBar> createState() => _CalmBatchActionBarState();
}

class _CalmBatchActionBarState extends State<CalmBatchActionBar> {
  /// 边缘渐隐宽度：够看出「还有内容」，又不至于吃掉按钮。
  static const double _edgeFadeExtent = 16;

  final ScrollController _controller = CalmScrollController();
  bool _canScrollBack = false;
  bool _canScrollForward = false;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_syncScrollAffordances);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _syncScrollAffordances();
    });
  }

  @override
  void didUpdateWidget(covariant CalmBatchActionBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.actions.length != widget.actions.length) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _syncScrollAffordances();
      });
    }
  }

  @override
  void dispose() {
    _controller.removeListener(_syncScrollAffordances);
    _controller.dispose();
    super.dispose();
  }

  /// 只在方向可用状态真正变化时才 setState，滚动过程本身不重建子树。
  void _syncScrollAffordances() {
    if (!mounted) return;
    var back = false;
    var forward = false;
    if (_controller.hasClients) {
      final position = _controller.position;
      back = position.pixels > position.minScrollExtent + 0.5;
      forward = position.pixels < position.maxScrollExtent - 0.5;
    }
    if (back == _canScrollBack && forward == _canScrollForward) return;
    setState(() {
      _canScrollBack = back;
      _canScrollForward = forward;
    });
  }

  /// 鼠标滚轮 / 触控板纵向滚动 -> 横向滚动。
  void _handlePointerSignal(PointerSignalEvent event) {
    if (event is! PointerScrollEvent) return;
    if (!_controller.hasClients) return;
    final position = _controller.position;
    if (position.maxScrollExtent <= position.minScrollExtent) return;
    final delta = event.scrollDelta.dy.abs() >= event.scrollDelta.dx.abs()
        ? event.scrollDelta.dy
        : event.scrollDelta.dx;
    if (delta == 0) return;
    final next = (position.pixels + delta).clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    if (next == position.pixels) return;
    CalmScrollController.recordWheelEvent(event);
    position.pointerScroll(delta);
    _syncScrollAffordances();
  }

  Widget _buildScrollable(BuildContext context) {
    final scrollable = NotificationListener<ScrollMetricsNotification>(
      // 窗口缩放、横竖屏切换或字号变化改变 maxScrollExtent 时自动刷新渐隐提示。
      onNotification: (_) {
        _syncScrollAffordances();
        return false;
      },
      child: ScrollConfiguration(
        // 桌面端默认不允许鼠标拖动滚动，胶囊栏必须两种输入都能拖。
        behavior: ScrollConfiguration.of(context).copyWith(
          dragDevices: const {
            PointerDeviceKind.touch,
            PointerDeviceKind.mouse,
            PointerDeviceKind.trackpad,
            PointerDeviceKind.stylus,
            PointerDeviceKind.invertedStylus,
          },
          scrollbars: false,
        ),
        child: SingleChildScrollView(
          controller: _controller,
          scrollDirection: Axis.horizontal,
          physics: const ClampingScrollPhysics(),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (widget.selectAllLabel != null) ...[
                CalmButton(
                  label: widget.selectAllLabel!,
                  variant: CalmButtonVariant.ghost,
                  size: CalmButtonSize.xs,
                  onPressed: widget.onSelectAll,
                ),
                const SizedBox(width: 6),
              ],
              for (var i = 0; i < widget.actions.length; i++) ...[
                if (i > 0) const SizedBox(width: 6),
                widget.actions[i],
              ],
            ],
          ),
        ),
      ),
    );
    return Listener(
      onPointerSignal: _handlePointerSignal,
      child: _buildEdgeFade(scrollable),
    );
  }

  Widget _buildEdgeFade(Widget child) {
    if (!_canScrollBack && !_canScrollForward) return child;
    return ShaderMask(
      blendMode: BlendMode.dstIn,
      shaderCallback: (rect) {
        // 渐隐宽度固定 16px：换算成 0..1 的 stop，宽按钮不会被整块吃掉。
        final fade = rect.width <= 0
            ? 0.0
            : (_edgeFadeExtent / rect.width).clamp(0.0, 0.5);
        return LinearGradient(
          colors: [
            _canScrollBack ? Colors.transparent : Colors.white,
            Colors.white,
            Colors.white,
            _canScrollForward ? Colors.transparent : Colors.white,
          ],
          stops: <double>[0.0, fade, 1.0 - fade, 1.0],
        ).createShader(rect);
      },
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.calm;
    final m = context.calmMetrics;
    final label =
        widget.selectedLabel ??
        t.common.selectedCount(count: widget.selectedCount);
    return LayoutBuilder(
      builder: (context, constraints) {
        // 极端情况下（无界宽度）用屏幕宽度兜底，保证 Flexible 仍有上界。
        final maxWidth = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;
        return ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child: Container(
            padding: const EdgeInsets.fromLTRB(12, 7, 8, 7),
            decoration: BoxDecoration(
              color: c.surface,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: c.borderStrong),
              boxShadow: c.shadowMd,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Text(
                    label,
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                    textHeightBehavior: kCalmTextHeightBehavior,
                    strutStyle: calmStrut(m.bodyCompact),
                    style: TextStyle(
                      fontSize: m.bodyCompact,
                      fontWeight: FontWeight.w600,
                      color: c.accent,
                      height: 1.2,
                      leadingDistribution: TextLeadingDistribution.even,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Container(width: 1, height: 16, color: c.borderStrong),
                ),
                Flexible(child: _buildScrollable(context)),
                if (widget.onClose != null) ...[
                  const SizedBox(width: 6),
                  CalmIconButton(
                    icon: Icons.close_rounded,
                    size: m.isPhone ? 30 : 26,
                    iconSize: m.isPhone ? 16 : 14,
                    tooltip: widget.closeTooltip,
                    onPressed: widget.onClose,
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

/// 轻盈胶囊悬浮按钮 & 可展开紧凑菜单卡（替代零散飘浮的小圆球 SpeedDial）。
///
/// 展开后点击外部空白处或按 Esc 均可自动收起，并阻止误触下方列表项。
class CalmSpeedDial extends StatefulWidget {
  const CalmSpeedDial({
    super.key,
    required this.actions,
    this.label = '快捷操作',
    this.initiallyOpen = false,
    this.alignLeft = false,
  });

  final List<({String label, IconData icon, VoidCallback onTap})> actions;
  final String label;
  final bool initiallyOpen;
  final bool alignLeft;

  @override
  State<CalmSpeedDial> createState() => _CalmSpeedDialState();
}

class _CalmSpeedDialState extends State<CalmSpeedDial>
    with SingleTickerProviderStateMixin {
  late bool _open = widget.initiallyOpen;

  late final _motion = _MenuMotion(this, initiallyOpen: _open);

  void _setOpen(bool open) {
    if (open == _open) return;
    setState(() => _open = open);
    if (open) {
      _motion.controller.forward();
    } else {
      _motion.controller.reverse();
    }
  }

  void _close() => _setOpen(false);

  @override
  void dispose() {
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.calm;
    final m = context.calmMetrics;
    final availableMax = math.max(120.0, MediaQuery.sizeOf(context).width - 32);
    final deckWidth = _measureMenuWidth<int>(
      context,
      [
        for (var i = 0; i < widget.actions.length; i++)
          CalmPopupMenuEntry<int>.item(
            value: i,
            label: widget.actions[i].label,
            icon: widget.actions[i].icon,
          ),
      ],
      minWidth: 120,
      maxWidth: math.min(240.0, availableMax),
    );
    return TapRegion(
      consumeOutsideTaps: _open,
      onTapOutside: (_) => _close(),
      child: CallbackShortcuts(
        bindings: _open
            ? {const SingleActivator(LogicalKeyboardKey.escape): _close}
            : const {},
        child: Focus(
          autofocus: _open,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: widget.alignLeft
                ? CrossAxisAlignment.start
                : CrossAxisAlignment.end,
            children: [
              AnimatedBuilder(
                animation: _motion.controller,
                builder: (_, child) => _motion.controller.isDismissed
                    ? const SizedBox.shrink()
                    : child!,
                child: IgnorePointer(
                  ignoring: !_open,
                  child: ExcludeFocus(
                    excluding: !_open,
                    child: _motion.transition(
                      alignment: widget.alignLeft
                          ? Alignment.bottomLeft
                          : Alignment.bottomRight,
                      child: Container(
                        width: deckWidth,
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: c.surface,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: c.border),
                          boxShadow: c.shadowMd,
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (final a in widget.actions)
                              _MenuActionRow(
                                label: a.label,
                                icon: a.icon,
                                danger: false,
                                calm: c,
                                metrics: m,
                                onTap: () {
                                  _close();
                                  a.onTap();
                                },
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              CalmButton(
                label: _open ? '收起' : widget.label,
                pressedScale: CalmPressFeedback.standardScale,
                icon: _open ? Icons.close_rounded : Icons.add_rounded,
                variant: CalmButtonVariant.primary,
                size: CalmButtonSize.md,
                onPressed: () => _setOpen(!_open),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
