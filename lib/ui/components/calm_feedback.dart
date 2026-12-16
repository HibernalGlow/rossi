import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/ui/components/calm_button.dart';
import 'package:zephyr/ui/components/calm_scroll.dart';
import 'package:zephyr/ui/theme/calm_theme.dart';

enum CalmTone { info, success, warning, danger }

/// 页面内语义横幅（低干扰柔和底色 + 左侧图标 + 可选右侧操作）。
class CalmStatusBanner extends StatelessWidget {
  const CalmStatusBanner({
    super.key,
    required this.title,
    this.tone = CalmTone.info,
    this.trailing,
  });

  final String title;
  final CalmTone tone;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final c = context.calm;
    final m = context.calmMetrics;
    final (bg, fg, icon) = switch (tone) {
      CalmTone.info => (c.accentSoft, c.accent, Icons.info_outline_rounded),
      CalmTone.success => (
        c.successSoft,
        c.success,
        Icons.check_circle_outline_rounded,
      ),
      CalmTone.warning => (
        c.warningSoft,
        c.warning,
        Icons.warning_amber_rounded,
      ),
      CalmTone.danger => (c.dangerSoft, c.danger, Icons.error_outline_rounded),
    };

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: 13,
        vertical: m.isPhone ? 11 : 9,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(13),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Icon(
            icon,
            size: m.isPhone
                ? 19
                : (m.mode == CalmLayoutMode.tablet ? 17.5 : 16),
            color: fg,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                fontSize: m.bodyCompact,
                fontWeight: FontWeight.w500,
                color: fg,
              ),
            ),
          ),
          if (trailing != null) ...[const SizedBox(width: 8), trailing!],
        ],
      ),
    );
  }
}

/// 顶部通知 Toast 卡片：严格垂直居中 + 内收圆头 3px 左侧色条 + 标题与详细内容。
class CalmToastCard extends StatelessWidget {
  const CalmToastCard({
    super.key,
    required this.title,
    this.description,
    this.tone = CalmTone.info,
    this.actionLabel,
    this.onAction,
    this.onDismiss,
  });

  final String title;
  final String? description;
  final CalmTone tone;
  final String? actionLabel;
  final VoidCallback? onAction;
  final VoidCallback? onDismiss;

  @override
  Widget build(BuildContext context) {
    final c = context.calm;
    final m = context.calmMetrics;
    final iconBoxSize = m.isPhone
        ? 36.0
        : (m.mode == CalmLayoutMode.tablet ? 34.0 : 32.0);
    final (accent, soft, icon) = switch (tone) {
      CalmTone.info => (c.accent, c.accentSoft, Icons.info_outline_rounded),
      CalmTone.success => (
        c.success,
        c.successSoft,
        Icons.check_circle_outline_rounded,
      ),
      CalmTone.warning => (
        c.warning,
        c.warningSoft,
        Icons.warning_amber_rounded,
      ),
      CalmTone.danger => (c.danger, c.dangerSoft, Icons.highlight_off_rounded),
    };

    return Material(
      color: Colors.transparent,
      child: Container(
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: c.borderStrong),
          boxShadow: c.shadowMd,
        ),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // 严格内收且垂直对称的 3px 圆头色条，永远不会被圆角裁切
              Padding(
                padding: const EdgeInsets.only(left: 6, top: 12, bottom: 12),
                child: Container(
                  width: 3,
                  constraints: const BoxConstraints(minHeight: 24),
                  decoration: BoxDecoration(
                    color: accent,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(10, 11, 10, 11),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Container(
                        width: iconBoxSize,
                        height: iconBoxSize,
                        decoration: BoxDecoration(
                          color: soft,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        alignment: Alignment.center,
                        child: Icon(
                          icon,
                          size: iconBoxSize * 0.53,
                          color: accent,
                        ),
                      ),
                      const SizedBox(width: 11),
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              style: TextStyle(
                                fontSize: m.bodyLarge,
                                fontWeight: FontWeight.w600,
                                color: c.text,
                                height: 1.3,
                              ),
                            ),
                            if (description != null &&
                                description!.isNotEmpty) ...[
                              const SizedBox(height: 2),
                              Text(
                                description!,
                                style: TextStyle(
                                  fontSize: m.label,
                                  color: c.text2,
                                  height: 1.35,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      if (actionLabel != null && onAction != null) ...[
                        const SizedBox(width: 8),
                        CalmButton(
                          label: actionLabel!,
                          variant: CalmButtonVariant.tonal,
                          size: CalmButtonSize.xs,
                          onPressed: () {
                            onAction!();
                            onDismiss?.call();
                          },
                        ),
                      ],
                      if (onDismiss != null) ...[
                        const SizedBox(width: 4),
                        MouseRegion(
                          cursor: SystemMouseCursors.click,
                          child: GestureDetector(
                            onTap: onDismiss,
                            child: Container(
                              width: m.isPhone ? 30 : 26,
                              height: m.isPhone ? 30 : 26,
                              decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                              ),
                              alignment: Alignment.center,
                              child: Icon(
                                Icons.close_rounded,
                                size: m.isPhone ? 17 : 15,
                                color: c.text3,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 顶部悬浮 Toast 工具：桌面右上角 / 手机顶部居中平滑滑入与渐隐退出。
///
/// 支持多条通知纵向堆叠展示（最多同时显示 4 条，超出时旧通知平滑退场），
/// 并支持左右或向上滑动手动划掉通知，悬停或拖拽时自动暂停倒计时。
class CalmToast {
  CalmToast._();

  static const int _maxVisibleToasts = 4;

  static final List<_CalmToastItem> _items = [];
  static OverlayEntry? _hostEntry;
  static OverlayState? _hostOverlay;
  static GlobalKey<_CalmToastHostState>? _hostKey;
  static int _nextId = 0;

  static void show(
    BuildContext context, {
    required String title,
    String? description,
    CalmTone tone = CalmTone.info,
    String? actionLabel,
    VoidCallback? onAction,
    Duration duration = const Duration(seconds: 4),
  }) {
    final overlay = Overlay.of(context);
    if (_hostOverlay != null &&
        (!_hostOverlay!.mounted || _hostOverlay != overlay)) {
      _resetHost(removeEntry: true);
    }

    final item = _CalmToastItem(
      id: ++_nextId,
      title: title,
      description: description,
      tone: tone,
      actionLabel: actionLabel,
      onAction: onAction,
      duration: duration,
    );
    _items.add(item);

    // 限制同时可见的活跃通知数量，超出时先优雅退场最早的一条。
    final active = _items.where((e) => !e.dismissing).toList();
    if (active.length > _maxVisibleToasts) {
      final overflow = active.length - _maxVisibleToasts;
      for (var i = 0; i < overflow; i++) {
        final oldest = active[i];
        final state = oldest.key.currentState;
        if (state != null && state.mounted) {
          state.dismiss();
        } else {
          _items.remove(oldest);
        }
      }
    }

    // 防止极端高频连续触发时已退场列表无限堆积。
    if (_items.length > _maxVisibleToasts + 4) {
      _items.removeRange(0, _items.length - (_maxVisibleToasts + 4));
    }

    if (_hostEntry == null || _hostOverlay != overlay) {
      _removeHostEntry();
      final key = GlobalKey<_CalmToastHostState>();
      final entry = OverlayEntry(builder: (_) => _CalmToastHost(key: key));
      _hostKey = key;
      _hostEntry = entry;
      _hostOverlay = overlay;
      overlay.insert(entry);
    } else {
      _hostKey?.currentState?._refresh();
    }
  }

  static void dismiss({bool immediate = false}) {
    if (immediate) {
      _resetHost(removeEntry: true);
      return;
    }

    for (final item in List<_CalmToastItem>.of(_items)) {
      final state = item.key.currentState;
      if (state != null && state.mounted) {
        state.dismiss();
      } else {
        _items.remove(item);
      }
    }
    if (_items.isEmpty) {
      _removeHostEntry();
    } else {
      _hostKey?.currentState?._refresh();
    }
  }

  static void _removeItem(_CalmToastItem item) {
    _items.remove(item);
    if (_items.isEmpty) {
      _removeHostEntry();
    } else {
      _hostKey?.currentState?._refresh();
    }
  }

  static void _removeHostEntry() {
    final entry = _hostEntry;
    _hostEntry = null;
    _hostOverlay = null;
    _hostKey = null;
    if (entry != null && entry.mounted) {
      entry.remove();
    }
  }

  static void _resetHost({required bool removeEntry}) {
    _items.clear();
    if (removeEntry) {
      _removeHostEntry();
    } else {
      _hostEntry = null;
      _hostOverlay = null;
      _hostKey = null;
    }
  }
}

class _CalmToastItem {
  _CalmToastItem({
    required this.id,
    required this.title,
    this.description,
    required this.tone,
    this.actionLabel,
    this.onAction,
    required this.duration,
  });

  final int id;
  final String title;
  final String? description;
  final CalmTone tone;
  final String? actionLabel;
  final VoidCallback? onAction;
  final Duration duration;
  bool dismissing = false;
  final GlobalKey<_CalmToastItemViewState> key = GlobalKey();
}

class _CalmToastHost extends StatefulWidget {
  const _CalmToastHost({super.key});

  @override
  State<_CalmToastHost> createState() => _CalmToastHostState();
}

class _CalmToastHostState extends State<_CalmToastHost> {
  void _refresh() {
    if (!mounted) return;
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() {});
      });
    } else {
      setState(() {});
    }
  }

  @override
  void dispose() {
    if (CalmToast._hostKey == widget.key) {
      CalmToast._resetHost(removeEntry: false);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;
    final isWide = MediaQuery.sizeOf(context).width >= 600;
    final items = List<_CalmToastItem>.of(CalmToast._items);

    return Positioned(
      top: topInset + (isWide ? 56 : 12),
      right: isWide ? 16 : 12,
      left: isWide ? null : 12,
      child: Align(
        alignment: isWide ? Alignment.topRight : Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 368),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < items.length; i++)
                _CalmToastItemView(
                  key: items[i].key,
                  item: items[i],
                  slideFromRight: isWide,
                  bottomSpacing: i < items.length - 1 ? 8 : 0,
                  onDismissed: () => CalmToast._removeItem(items[i]),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CalmToastItemView extends StatefulWidget {
  const _CalmToastItemView({
    super.key,
    required this.item,
    required this.slideFromRight,
    required this.bottomSpacing,
    required this.onDismissed,
  });

  final _CalmToastItem item;
  final bool slideFromRight;
  final double bottomSpacing;
  final VoidCallback onDismissed;

  @override
  State<_CalmToastItemView> createState() => _CalmToastItemViewState();
}

class _CalmToastItemViewState extends State<_CalmToastItemView>
    with TickerProviderStateMixin {
  late final AnimationController _enterCtrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 280),
    reverseDuration: const Duration(milliseconds: 200),
  );
  late final AnimationController _dragCtrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 200),
  );
  late final AnimationController _collapseCtrl = AnimationController(
    vsync: this,
    value: 1.0,
    duration: const Duration(milliseconds: 160),
  );

  Timer? _timer;
  late Duration _remaining = widget.item.duration;
  DateTime? _timerStartedAt;

  bool _hovered = false;
  bool _dragging = false;
  bool _dismissing = false;
  bool _useDragAnim = false;

  Offset _dragOffset = Offset.zero;
  Offset _dragAnimBegin = Offset.zero;
  Offset _dragAnimEnd = Offset.zero;
  double _dragFadeBegin = 1.0;
  double _dragFadeEnd = 1.0;
  double _cardWidth = 340.0;
  double _cardHeight = 72.0;

  @override
  void initState() {
    super.initState();
    _enterCtrl.forward();
    _startTimer();
  }

  void _startTimer() {
    if (_dismissing || _hovered || _dragging) return;
    _timer?.cancel();
    if (_remaining <= Duration.zero) {
      dismiss();
      return;
    }
    _timerStartedAt = DateTime.now();
    _timer = Timer(_remaining, dismiss);
  }

  void _pauseTimer() {
    _timer?.cancel();
    _timer = null;
    if (_timerStartedAt != null) {
      final elapsed = DateTime.now().difference(_timerStartedAt!);
      final next = _remaining - elapsed;
      _remaining = next.isNegative ? Duration.zero : next;
      _timerStartedAt = null;
    }
  }

  void _measureCardSize() {
    final box = context.findRenderObject() as RenderBox?;
    if (box != null && box.hasSize) {
      _cardWidth = box.size.width;
      _cardHeight = math.max(48.0, box.size.height - widget.bottomSpacing);
    }
  }

  double _currentDragOpacity() {
    final hFade = (_dragOffset.dx.abs() / (_cardWidth * 0.85)).clamp(0.0, 0.8);
    final vFade = _dragOffset.dy < 0
        ? ((-_dragOffset.dy) / 96.0).clamp(0.0, 0.8)
        : 0.0;
    return (1.0 - math.max(hFade, vFade)).clamp(0.2, 1.0);
  }

  void _onDragStart(DragStartDetails _) {
    if (_dismissing) return;
    _measureCardSize();
    _pauseTimer();
    if (_useDragAnim) {
      final t = Curves.easeOutCubic.transform(_dragCtrl.value);
      _dragOffset = Offset.lerp(_dragAnimBegin, _dragAnimEnd, t)!;
      _useDragAnim = false;
      _dragCtrl.stop();
    }
    _dragging = true;
  }

  void _onHorizontalDragUpdate(DragUpdateDetails details) {
    if (_dismissing) return;
    setState(() {
      _dragOffset = Offset(_dragOffset.dx + details.delta.dx, _dragOffset.dy);
    });
  }

  void _onVerticalDragUpdate(DragUpdateDetails details) {
    if (_dismissing) return;
    final dy = _dragOffset.dy;
    final delta = details.delta.dy;
    final double nextDy;
    if (dy + delta <= 0) {
      nextDy = dy + delta;
    } else if (delta > 0 && dy >= 0) {
      // 向下拖动时给轻量阻尼回弹，仅支持向上或左右划掉。
      nextDy = (dy + delta * 0.2).clamp(0.0, 12.0);
    } else {
      nextDy = (dy + delta).clamp(0.0, 12.0);
    }
    setState(() {
      _dragOffset = Offset(_dragOffset.dx, nextDy);
    });
  }

  void _onHorizontalDragEnd(DragEndDetails details) {
    if (_dismissing) return;
    final vx = details.velocity.pixelsPerSecond.dx;
    final threshold = math.min(_cardWidth * 0.28, 84.0);
    final fastFlick = vx.abs() > 320 && _dragOffset.dx * vx >= 0;
    if (_dragOffset.dx.abs() >= threshold || fastFlick) {
      final dir = _dragOffset.dx != 0
          ? _dragOffset.dx.sign
          : (vx != 0 ? vx.sign : 1.0);
      _dismissBySwipe(Offset(dir * (_cardWidth + 32), _dragOffset.dy));
    } else {
      _snapBack();
    }
  }

  void _onVerticalDragEnd(DragEndDetails details) {
    if (_dismissing) return;
    final vy = details.velocity.pixelsPerSecond.dy;
    final fastUpFlick = vy < -280 && _dragOffset.dy <= 0;
    if (_dragOffset.dy <= -28 || fastUpFlick) {
      _dismissBySwipe(Offset(_dragOffset.dx, -(_cardHeight + 28)));
    } else {
      _snapBack();
    }
  }

  void _onDragCancel() {
    if (_dismissing) return;
    _snapBack();
  }

  Future<void> _snapBack() async {
    _dragging = false;
    if (_dismissing || !mounted) return;
    setState(() {
      _useDragAnim = true;
      _dragAnimBegin = _dragOffset;
      _dragAnimEnd = Offset.zero;
      _dragFadeBegin = _currentDragOpacity();
      _dragFadeEnd = 1.0;
    });
    _dragCtrl.duration = const Duration(milliseconds: 200);
    try {
      await _dragCtrl.forward(from: 0.0);
    } catch (_) {
      return;
    }
    if (mounted && !_dismissing) {
      setState(() {
        _useDragAnim = false;
        _dragOffset = Offset.zero;
      });
      if (_remaining < const Duration(milliseconds: 600)) {
        _remaining = const Duration(milliseconds: 600);
      }
      _startTimer();
    }
  }

  Future<void> _dismissBySwipe(Offset targetOffset) async {
    if (_dismissing || !mounted) return;
    _dismissing = true;
    widget.item.dismissing = true;
    _dragging = false;
    _timer?.cancel();
    _timer = null;

    setState(() {
      _useDragAnim = true;
      _dragAnimBegin = _dragOffset;
      _dragAnimEnd = targetOffset;
      _dragFadeBegin = _currentDragOpacity();
      _dragFadeEnd = 0.0;
    });

    _dragCtrl.duration = const Duration(milliseconds: 160);
    try {
      await _dragCtrl.forward(from: 0.0);
      if (!mounted) return;
      await _collapseCtrl.animateTo(0.0, curve: Curves.easeOutCubic);
    } catch (_) {
      // 控制器在动画中途释放时安全忽略。
    }
    if (mounted) {
      widget.onDismissed();
    }
  }

  Future<void> dismiss() async {
    if (_dismissing || !mounted) return;
    _dismissing = true;
    widget.item.dismissing = true;
    _timer?.cancel();
    _timer = null;
    try {
      await _enterCtrl.reverse();
      if (!mounted) return;
      await _collapseCtrl.animateTo(0.0, curve: Curves.easeOutCubic);
    } catch (_) {
      // 控制器在动画中途释放时安全忽略。
    }
    if (mounted) {
      widget.onDismissed();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _enterCtrl.dispose();
    _dragCtrl.dispose();
    _collapseCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final content = Padding(
      padding: EdgeInsets.only(bottom: widget.bottomSpacing),
      child: MouseRegion(
        onEnter: (_) {
          _hovered = true;
          _pauseTimer();
        },
        onExit: (_) {
          _hovered = false;
          if (!_dragging && !_dismissing) {
            if (_remaining < const Duration(milliseconds: 600)) {
              _remaining = const Duration(milliseconds: 600);
            }
            _startTimer();
          }
        },
        child: GestureDetector(
          behavior: HitTestBehavior.translucent,
          onHorizontalDragStart: _onDragStart,
          onHorizontalDragUpdate: _onHorizontalDragUpdate,
          onHorizontalDragEnd: _onHorizontalDragEnd,
          onHorizontalDragCancel: _onDragCancel,
          onVerticalDragStart: _onDragStart,
          onVerticalDragUpdate: _onVerticalDragUpdate,
          onVerticalDragEnd: _onVerticalDragEnd,
          onVerticalDragCancel: _onDragCancel,
          child: AnimatedBuilder(
            animation: _dragCtrl,
            builder: (context, child) {
              final Offset offset;
              final double dragOpacity;
              if (_useDragAnim) {
                final t = Curves.easeOutCubic.transform(_dragCtrl.value);
                offset = Offset.lerp(_dragAnimBegin, _dragAnimEnd, t)!;
                dragOpacity =
                    _dragFadeBegin + (_dragFadeEnd - _dragFadeBegin) * t;
              } else {
                offset = _dragOffset;
                dragOpacity = _currentDragOpacity();
              }
              return Transform.translate(
                offset: offset,
                child: Opacity(opacity: dragOpacity, child: child),
              );
            },
            child: _ToastSlideIn(
              controller: _enterCtrl,
              slideFromRight: widget.slideFromRight,
              child: CalmToastCard(
                title: widget.item.title,
                description: widget.item.description,
                tone: widget.item.tone,
                actionLabel: widget.item.actionLabel,
                onAction: widget.item.onAction,
                onDismiss: dismiss,
              ),
            ),
          ),
        ),
      ),
    );

    return AnimatedBuilder(
      animation: _collapseCtrl,
      builder: (context, child) {
        // 仅在退场折叠阶段裁剪，避免正常展示时裁切卡片阴影。
        if (_collapseCtrl.value >= 1.0) {
          return child!;
        }
        return ClipRect(
          child: Align(
            alignment: Alignment.topCenter,
            heightFactor: _collapseCtrl.value,
            child: child,
          ),
        );
      },
      child: content,
    );
  }
}

class _ToastSlideIn extends StatelessWidget {
  const _ToastSlideIn({
    required this.controller,
    required this.child,
    required this.slideFromRight,
  });

  final AnimationController controller;
  final Widget child;
  final bool slideFromRight;

  @override
  Widget build(BuildContext context) {
    final curve = CurvedAnimation(
      parent: controller,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    final beginOffset = slideFromRight
        ? const Offset(0.28, 0)
        : const Offset(0, -0.55);
    return FadeTransition(
      opacity: curve,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: beginOffset,
          end: Offset.zero,
        ).animate(curve),
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.94, end: 1.0).animate(curve),
          alignment: slideFromRight ? Alignment.topRight : Alignment.topCenter,
          child: child,
        ),
      ),
    );
  }
}

/// 基础弹窗容器（桌面居中圆角卡片 / 手机底部带抓手滑出，头部严格居中对齐）。
class CalmDialogSurface extends StatelessWidget {
  const CalmDialogSurface({
    super.key,
    required this.title,
    required this.body,
    this.subtitle,
    this.icon,
    this.badge,
    this.tone = CalmTone.info,
    this.actions = const [],
    this.onClose,
    this.isBottomSheet = false,
  });

  final String title;
  final String? subtitle;
  final IconData? icon;
  final String? badge;
  final CalmTone tone;
  final Widget body;
  final List<Widget> actions;
  final VoidCallback? onClose;
  final bool isBottomSheet;

  @override
  Widget build(BuildContext context) {
    final c = context.calm;
    final m = context.calmMetrics;
    final badgeFontSize = m.isMobile ? m.badge : 10.0;
    final (iconBg, iconFg) = switch (tone) {
      CalmTone.danger => (c.dangerSoft, c.danger),
      CalmTone.warning => (c.warningSoft, c.warning),
      CalmTone.success => (c.successSoft, c.success),
      CalmTone.info => (c.accentSoft, c.accent),
    };

    final radius = isBottomSheet
        ? const BorderRadius.vertical(top: Radius.circular(24))
        : BorderRadius.circular(20);
    final bottomInset = isBottomSheet
        ? MediaQuery.paddingOf(context).bottom
        : 0.0;

    return Container(
      padding: actions.isEmpty ? EdgeInsets.only(bottom: bottomInset) : null,
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: radius,
        boxShadow: c.shadowMd,
      ),
      foregroundDecoration: BoxDecoration(
        borderRadius: radius,
        border: Border.all(color: c.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (isBottomSheet)
            Center(
              child: Container(
                margin: const EdgeInsets.only(top: 10),
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: c.borderStrong,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 14, 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                if (icon != null) ...[
                  Container(
                    width: m.isPhone ? 38 : 34,
                    height: m.isPhone ? 38 : 34,
                    decoration: BoxDecoration(
                      color: iconBg,
                      borderRadius: BorderRadius.circular(11),
                    ),
                    alignment: Alignment.center,
                    child: Icon(icon, size: m.isPhone ? 20 : 18, color: iconFg),
                  ),
                  const SizedBox(width: 11),
                ],
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Flexible(
                            child: Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: m.appBarTitle,
                                fontWeight: FontWeight.w600,
                                color: c.text,
                                height: 1.25,
                              ),
                            ),
                          ),
                          if (badge != null) ...[
                            const SizedBox(width: 8),
                            Container(
                              constraints: BoxConstraints(
                                minHeight: m.isPhone ? 22 : 18,
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: c.accentSoft,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                badge!,
                                textHeightBehavior: kCalmTextHeightBehavior,
                                strutStyle: calmStrut(badgeFontSize),
                                style: TextStyle(
                                  fontSize: badgeFontSize,
                                  fontWeight: FontWeight.w600,
                                  color: c.accent,
                                  height: 1.2,
                                  leadingDistribution:
                                      TextLeadingDistribution.even,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      if (subtitle != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          subtitle!,
                          style: TextStyle(
                            fontSize: m.label,
                            color: c.text3,
                            height: 1.3,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (onClose != null) ...[
                  const SizedBox(width: 6),
                  CalmIconButton(icon: Icons.close_rounded, onPressed: onClose),
                ],
              ],
            ),
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 4, 18, 16),
              child: DefaultTextStyle.merge(
                style: TextStyle(fontSize: m.body, color: c.text, height: 1.45),
                child: body,
              ),
            ).withWindowsWheel(),
          ),
          if (actions.isNotEmpty)
            Container(
              width: double.infinity,
              color: c.bg.withValues(alpha: 0.65),
              padding: EdgeInsets.fromLTRB(16, 10, 16, 12 + bottomInset),
              // Wrap 而非 Row：窄屏下多个长按钮文案会自动换行，不会横向溢出。
              child: Wrap(
                alignment: WrapAlignment.end,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: actions,
              ),
            ),
        ],
      ),
    );
  }
}

/// 统一自适应弹窗入口：窄屏手机底部弹出，平板与桌面端居中卡片弹出。
///
/// [barrierDismissible] 为 false 时不显示右上角关闭叉，点击遮罩也不关闭；
/// [preventPop] 为 true 时会拦截系统返回手势，适用于不可中断的加载弹窗。
///
/// 返回的 Future 在弹窗**完全退场**后才完成：路由的 `push` future 在 `pop()`
/// 瞬间就完成，此时退场动画（约 150~200ms）仍在跑、弹窗子树还在重建，
/// 调用方若在这里 `controller.dispose()` 就会撞上
/// `A TextEditingController was used after being disposed.`。
/// 这里改为 push 后再等 [TransitionRoute.completed]（在 overlayEntries 全部
/// unmount 之后才完成），让所有调用方 `await showCalmDialog(...)` 之后立刻
/// 释放 controller 都是安全的。
Future<T?> showCalmDialog<T>(
  BuildContext context, {
  required String title,
  required WidgetBuilder bodyBuilder,
  String? subtitle,
  IconData? icon,
  String? badge,
  CalmTone tone = CalmTone.info,
  List<Widget> Function(BuildContext dialogContext)? actionsBuilder,
  double maxWidth = 420,
  bool barrierDismissible = true,
  bool preventPop = false,
}) {
  return showCalmPanelDialog<T>(
    context: context,
    maxWidth: maxWidth,
    barrierDismissible: barrierDismissible,
    builder: (ctx, isBottomSheet) {
      final surface = CalmDialogSurface(
        title: title,
        subtitle: subtitle,
        icon: icon,
        badge: badge,
        tone: tone,
        isBottomSheet: isBottomSheet,
        onClose: barrierDismissible ? () => Navigator.of(ctx).pop() : null,
        body: bodyBuilder(ctx),
        actions: actionsBuilder?.call(ctx) ?? const [],
      );
      if (!preventPop) return surface;
      return PopScope(canPop: false, child: surface);
    },
  );
}

/// 普通弹窗和自带状态的面板共用同一路由：手机从底部滑入，宽屏居中显示。
Future<T?> showCalmPanelDialog<T>({
  required BuildContext context,
  required Widget Function(BuildContext context, bool isBottomSheet) builder,
  double maxWidth = 420,
  bool barrierDismissible = true,
}) async {
  final isPhone = MediaQuery.sizeOf(context).width < 600;
  // 弹层及其遮罩需要覆盖整个窗口，包括标签页导航器外的底栏。
  final navigator = Navigator.of(context, rootNavigator: true);
  // 跨 Navigator 边界也要把主题与 CalmColors 一起带进弹窗子树。
  final themes = InheritedTheme.capture(from: context, to: navigator.context);
  final localizations = MaterialLocalizations.of(context);

  final TransitionRoute<T> route;
  if (isPhone) {
    route = ModalBottomSheetRoute<T>(
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      isDismissible: barrierDismissible,
      enableDrag: barrierDismissible,
      capturedThemes: themes,
      barrierLabel: localizations.scrimLabel,
      barrierOnTapHint: localizations.scrimOnTapHint(
        localizations.bottomSheetLabel,
      ),
      modalBarrierColor: Theme.of(context).bottomSheetTheme.modalBarrierColor,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
        child: builder(ctx, isPhone),
      ),
    );
  } else {
    route = DialogRoute<T>(
      context: context,
      barrierDismissible: barrierDismissible,
      barrierColor: context.calm.shadowColor.withValues(alpha: 0.28),
      themes: themes,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        elevation: 0,
        insetPadding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child: builder(ctx, isPhone),
        ),
      ),
    );
  }

  final result = await navigator.push<T>(route);
  // push 的 future 在 pop() 瞬间完成，completed 在路由 dispose（子树已
  // unmount）后才完成，这里必须等它，否则调用方的 controller.dispose() 会
  // 撞上退场动画期间的 CalmTextField 重建。
  await route.completed;
  return result;
}

/// 自适应抽屉：手机底部滑出 BottomSheet，平板与桌面右侧滑出 SideSheet。
Future<T?> showCalmSheet<T>(
  BuildContext context, {
  required String title,
  required WidgetBuilder builder,
  double desktopWidth = 340,
}) {
  final isPhone = MediaQuery.sizeOf(context).width < 600;
  if (isPhone) {
    return showModalBottomSheet<T>(
      context: context,
      useRootNavigator: true,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
        child: CalmDialogSurface(
          title: title,
          isBottomSheet: true,
          onClose: () => Navigator.of(ctx).pop(),
          body: builder(ctx),
        ),
      ),
    );
  }

  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'close',
    barrierColor: context.calm.shadowColor.withValues(alpha: 0.26),
    transitionDuration: const Duration(milliseconds: 220),
    pageBuilder: (ctx, _, _) => Align(
      alignment: Alignment.centerRight,
      child: Material(
        color: Colors.transparent,
        child: Container(
          width: desktopWidth,
          height: double.infinity,
          decoration: BoxDecoration(
            color: ctx.calm.surface,
            boxShadow: ctx.calm.shadowMd,
          ),
          child: SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 14, 12, 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          style: TextStyle(
                            fontSize: ctx.calmMetrics.appBarTitle,
                            fontWeight: FontWeight.w600,
                            color: ctx.calm.text,
                          ),
                        ),
                      ),
                      CalmIconButton(
                        icon: Icons.close_rounded,
                        onPressed: () => Navigator.of(ctx).pop(),
                      ),
                    ],
                  ),
                ),
                Divider(height: 1, color: ctx.calm.border),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(18),
                    child: DefaultTextStyle.merge(
                      style: TextStyle(
                        fontSize: ctx.calmMetrics.body,
                        color: ctx.calm.text,
                        height: 1.45,
                      ),
                      child: builder(ctx),
                    ),
                  ).withWindowsWheel(),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
    transitionBuilder: (_, anim, _, child) {
      final curved = CurvedAnimation(parent: anim, curve: Curves.easeOutCubic);
      return SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(1, 0),
          end: Offset.zero,
        ).animate(curved),
        child: child,
      );
    },
  );
}

/// 轻盈空状态占位。
class CalmEmptyState extends StatelessWidget {
  const CalmEmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.action,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final c = context.calm;
    final m = context.calmMetrics;
    final iconCircle = m.isPhone
        ? 44.0
        : (m.mode == CalmLayoutMode.tablet ? 42.0 : 38.0);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 22),
      decoration: BoxDecoration(
        color: c.bg,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: iconCircle,
            height: iconCircle,
            decoration: BoxDecoration(
              color: c.surface,
              shape: BoxShape.circle,
              boxShadow: c.shadowSm,
            ),
            alignment: Alignment.center,
            child: Icon(icon, size: iconCircle * 0.48, color: c.text3),
          ),
          const SizedBox(height: 10),
          Text(
            title,
            style: TextStyle(
              fontSize: m.bodyLarge,
              fontWeight: FontWeight.w600,
              color: c.text,
            ),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 4),
            Text(
              subtitle!,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: m.caption, color: c.text3),
            ),
          ],
          if (action != null) ...[const SizedBox(height: 12), action!],
        ],
      ),
    );
  }
}

/// 友好错误态组件：带一键复制错误详情 + 主次双按钮（如去登录 / 重试）。
class CalmErrorState extends StatelessWidget {
  const CalmErrorState({
    super.key,
    required this.title,
    required this.errorDetail,
    this.subtitle,
    this.primaryLabel,
    this.onPrimary,
    this.onRetry,
    this.retrying = false,
    this.onCopied,
    this.retryLabel = '刷新重试',
    this.errorDetailMaxLines = 1,
  });

  final String title;
  final String? subtitle;
  final String errorDetail;
  final String? primaryLabel;
  final VoidCallback? onPrimary;
  final VoidCallback? onRetry;
  final bool retrying;
  final VoidCallback? onCopied;

  /// 重试按钮文案；调用方用自己的 i18n 词条覆盖。
  final String retryLabel;

  /// 错误详情单行截断行数（页内错误态给 1 行，整页错误态可给多行）。
  final int errorDetailMaxLines;

  @override
  Widget build(BuildContext context) {
    final c = context.calm;
    final m = context.calmMetrics;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: c.bg,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: m.isPhone ? 34 : 30,
                height: m.isPhone ? 34 : 30,
                decoration: BoxDecoration(
                  color: c.warningSoft,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Icon(
                  Icons.wifi_off_rounded,
                  size: m.isPhone ? 17 : 15,
                  color: c.warning,
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: m.bodyLarge,
                        fontWeight: FontWeight.w600,
                        color: c.text,
                      ),
                    ),
                    if (subtitle != null)
                      Text(
                        subtitle!,
                        style: TextStyle(fontSize: m.micro, color: c.text3),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: c.surface,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    errorDetail,
                    maxLines: errorDetailMaxLines,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: m.caption,
                      fontFamily: 'monospace',
                      color: c.text2,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: GestureDetector(
                    onTap: () {
                      Clipboard.setData(ClipboardData(text: errorDetail));
                      onCopied?.call();
                    },
                    child: Icon(
                      Icons.copy_rounded,
                      size: m.isPhone ? 16 : 13.5,
                      color: c.text3,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              if (primaryLabel != null && onPrimary != null)
                CalmButton(
                  label: primaryLabel!,
                  variant: CalmButtonVariant.primary,
                  size: CalmButtonSize.xs,
                  onPressed: onPrimary,
                ),
              if (onRetry != null)
                CalmButton(
                  label: retryLabel,
                  loading: retrying,
                  icon: Icons.refresh_rounded,
                  variant: CalmButtonVariant.secondary,
                  size: CalmButtonSize.xs,
                  onPressed: onRetry,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// 轻盈脉冲骨架占位块。
class CalmSkeletonBox extends StatefulWidget {
  const CalmSkeletonBox({
    super.key,
    this.width,
    required this.height,
    this.radius = 8,
  });

  final double? width;
  final double height;
  final double radius;

  @override
  State<CalmSkeletonBox> createState() => _CalmSkeletonBoxState();
}

class _CalmSkeletonBoxState extends State<CalmSkeletonBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.calm;
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (_, _) => Container(
        width: widget.width,
        height: widget.height,
        decoration: BoxDecoration(
          color: Color.lerp(c.surface2, c.surfaceHover, _ctrl.value),
          borderRadius: BorderRadius.circular(widget.radius),
        ),
      ),
    );
  }
}

/// 轻盈环形加载指示器（可带右侧短提示文案）。
class CalmLoading extends StatelessWidget {
  const CalmLoading({super.key, this.label, this.size = 18});

  final String? label;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.calm;
    final m = context.calmMetrics;
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        SizedBox(
          width: size,
          height: size,
          child: CircularProgressIndicator(
            strokeWidth: 2.2,
            strokeCap: StrokeCap.round,
            color: c.accent,
            backgroundColor: c.accentSoft,
          ),
        ),
        if (label != null && label!.isNotEmpty) ...[
          const SizedBox(width: 9),
          Text(
            label!,
            textHeightBehavior: kCalmTextHeightBehavior,
            strutStyle: calmStrut(m.bodyCompact),
            style: TextStyle(
              fontSize: m.bodyCompact,
              color: c.text2,
              height: 1.2,
              leadingDistribution: TextLeadingDistribution.even,
            ),
          ),
        ],
      ],
    );
  }
}

enum CalmBottomLoaderStatus { loading, error, noMore }

/// 分页列表通用底部状态条（加载中 / 加载失败点击重试 / 已全部加载）。
class CalmBottomLoader extends StatelessWidget {
  const CalmBottomLoader({
    super.key,
    required this.status,
    this.loadingText = '正在加载更多…',
    this.errorText = '加载失败',
    this.noMoreText = '已经到底啦',
    this.onRetry,
  });

  final CalmBottomLoaderStatus status;
  final String loadingText;
  final String errorText;
  final String noMoreText;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final c = context.calm;
    final m = context.calmMetrics;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Center(
        child: switch (status) {
          CalmBottomLoaderStatus.loading => CalmLoading(
            label: loadingText,
            size: m.isPhone ? 18 : 16,
          ),
          CalmBottomLoaderStatus.error => Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.error_outline_rounded,
                size: m.isPhone ? 17 : 15,
                color: c.danger,
              ),
              const SizedBox(width: 6),
              Text(
                errorText,
                style: TextStyle(fontSize: m.bodyCompact, color: c.text2),
              ),
              if (onRetry != null) ...[
                const SizedBox(width: 8),
                CalmButton(
                  label: '重试',
                  size: CalmButtonSize.xs,
                  variant: CalmButtonVariant.tonal,
                  onPressed: onRetry,
                ),
              ],
            ],
          ),
          CalmBottomLoaderStatus.noMore => Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(width: 24, height: 1, color: c.borderStrong),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Text(
                  noMoreText,
                  style: TextStyle(fontSize: m.caption, color: c.text3),
                ),
              ),
              Container(width: 24, height: 1, color: c.borderStrong),
            ],
          ),
        },
      ),
    );
  }
}
