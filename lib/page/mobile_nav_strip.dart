import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart'
    show PointerDownEvent, PointerEvent, kPrimaryButton;
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/ui/components/nav_frames.dart';
import 'package:venire_design_system/venire_design_system.dart' hide Cubic;

/// 手机导航共用一条指示器时间线，图标从松手时独立起播。
class MobileNavStrip extends StatefulWidget {
  const MobileNavStrip({
    super.key,
    required this.items,
    required this.currentIndex,
    required this.instant,
    required this.onTap,
    this.legacy = false,
  });

  final List<CalmNavItem> items;
  final int currentIndex;
  final bool instant;
  final bool legacy;
  final ValueChanged<int> onTap;

  @override
  State<MobileNavStrip> createState() => _MobileNavStripState();
}

class _MobileNavStripState extends State<MobileNavStrip>
    with TickerProviderStateMixin {
  static const inactive = AlwaysStoppedAnimation<double>(0);
  late final slide = AnimationController.unbounded(
    vsync: this,
    value: widget.currentIndex.toDouble(),
  );
  late final icon = AnimationController(
    vsync: this,
    duration: NavFrames.duration,
    value: 1,
  );
  Timer? _timer;
  int? _pointer, _down, _pressed, _skipIntro;
  bool _cancelled = false;
  bool _handoff = false;

  @override
  void didUpdateWidget(MobileNavStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.instant || oldWidget.items.length != widget.items.length) {
      slide.value = widget.currentIndex.toDouble();
      icon.value = 1;
      _skipIntro = null;
      return;
    }
    if (oldWidget.currentIndex == widget.currentIndex) return;

    final distance = (slide.value - widget.currentIndex).abs();
    final far = ((distance - 1) / 3).clamp(0.0, 1.0).toDouble();
    final frames = ((18 + 7 * far) * math.min(1.0, math.sqrt(distance)))
        .round();
    slide.animateTo(
      widget.currentIndex.toDouble(),
      duration: Duration(microseconds: (frames * 1000000 / 60).round()),
      curve: Cubic(.28 + .04 * far, 0, .22 + .06 * far, 1),
    );
    _handoff = _skipIntro == widget.currentIndex;
    icon.forward(from: _handoff ? NavFrames.afterHold : 0);
    _skipIntro = null;
  }

  @override
  void dispose() {
    _timer?.cancel();
    slide.dispose();
    icon.dispose();
    super.dispose();
  }

  int _index(double x, double width) {
    final i = (x / width * widget.items.length).floor();
    return Directionality.of(context) == TextDirection.rtl
        ? widget.items.length - 1 - i
        : i;
  }

  void _begin(PointerDownEvent event, double width) {
    if (_pointer != null || event.buttons != kPrimaryButton) return;
    final i = _index(event.localPosition.dx, width);
    _pointer = event.pointer;
    _down = i;
    _handoff = false;
    _skipIntro = null;
    _cancelled = false;
    if (widget.instant) return;
    if (i == widget.currentIndex) {
      setState(() => _pressed = i);
    } else {
      _timer = Timer(NavFrames.hold, () {
        if (mounted && !_cancelled) setState(() => _pressed = i);
      });
    }
  }

  void _move(PointerEvent event, double width, double height) {
    if (event.pointer != _pointer || _cancelled) return;
    final pos = event.localPosition;
    if (pos.dy < 0 || pos.dy >= height || _index(pos.dx, width) != _down) {
      _cancelled = true;
      _timer?.cancel();
      if (_pressed != null) setState(() => _pressed = null);
    }
  }

  void _end(PointerEvent event, {bool cancel = false}) {
    if (_pointer != event.pointer) return;
    _timer?.cancel();
    _pointer = null;
    if (cancel) _cancelled = true;
    if (!_cancelled && _pressed != widget.currentIndex) _skipIntro = _pressed;
    if (_pressed != null) setState(() => _pressed = null);
    // GestureDetector 和 BottomNavigationBar 在同一指针事件结束时分发 onTap。
    scheduleMicrotask(() {
      if (_pointer == null) {
        _down = null;
        _cancelled = false;
      }
    });
  }

  void _activate(int i) {
    if (_cancelled || (_down != null && _down != i)) return;
    widget.onTap(i);
  }

  Widget _icon(int i, [Color? color]) {
    final selected = i == widget.currentIndex;
    final item = widget.items[i];
    final down = _pressed == i;
    return AnimatedScale(
      key: ValueKey('nav-scale-$i'),
      scale: down ? .9 : 1,
      duration: widget.instant || (selected && _handoff)
          ? Duration.zero
          : Duration(milliseconds: down ? 75 : 130),
      curve: const Cubic(.22, .65, .28, 1),
      child: NavFrameIcon(
        icon: item.icon,
        fallback: selected ? (item.activeIcon ?? item.icon) : item.icon,
        animation: selected ? icon : inactive,
        size: widget.legacy ? 24 : 23,
        color: color,
      ),
    );
  }

  Widget _indicator(BuildContext context) {
    final c = context.calm;
    final flat = widget.legacy;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final n = widget.items.length;
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: slide,
        builder: (_, child) => Align(
          key: const ValueKey('mobile-indicator'),
          alignment: AlignmentDirectional(
            n <= 1 ? 0 : 2 * slide.value / (n - 1) - 1,
            flat ? -1 : 0,
          ),
          heightFactor: flat ? 1 : null,
          child: child,
        ),
        child: FractionallySizedBox(
          widthFactor: 1 / n,
          heightFactor: flat ? null : 1,
          child: Container(
            height: flat ? 4 : null,
            decoration: BoxDecoration(
              color: flat
                  ? c.accent
                  : c.accent.withValues(alpha: dark ? .22 : .13),
              borderRadius: BorderRadius.circular(flat ? 2 : 999),
            ),
          ),
        ),
      ),
    );
  }

  Widget _row(BuildContext context, {required bool overlay}) {
    final c = context.calm;
    final color = overlay ? c.accent : c.text;
    return Row(
      children: [
        for (var i = 0; i < widget.items.length; i++)
          Expanded(
            child: _FloatingNavCell(
              item: widget.items[i],
              selected: i == widget.currentIndex,
              color: color,
              icon: _icon(i, color),
              overlay: overlay,
              onTap: () => _activate(i),
            ),
          ),
      ],
    );
  }

  Widget _floating(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      _indicator(context),
      _row(context, overlay: false),
      // 只裁切前景，不重复玻璃模糊、语义节点或手势。
      IgnorePointer(
        child: ExcludeSemantics(
          child: ClipRRect(
            clipper: _PillClipper(
              slide,
              widget.items.length,
              Directionality.of(context),
            ),
            child: _row(context, overlay: true),
          ),
        ),
      ),
    ],
  );

  Widget _legacy(BuildContext context) {
    final c = context.calm;
    return ColoredBox(
      color: c.surface,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _indicator(context),
          BottomNavigationBar(
            type: BottomNavigationBarType.fixed,
            elevation: 0,
            backgroundColor: c.surface,
            selectedItemColor: c.accent,
            unselectedItemColor: c.text3,
            selectedFontSize: 12,
            unselectedFontSize: 12,
            currentIndex: widget.currentIndex,
            onTap: _activate,
            items: [
              for (var i = 0; i < widget.items.length; i++)
                BottomNavigationBarItem(
                  icon: _icon(i),
                  label: widget.items[i].label,
                ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final width = constraints.maxWidth;
      final height = widget.legacy
          ? kBottomNavigationBarHeight +
                4 +
                MediaQuery.paddingOf(context).bottom
          : constraints.maxHeight;
      return Listener(
        onPointerDown: (event) => _begin(event, width),
        onPointerMove: (event) => _move(event, width, height),
        onPointerUp: (event) {
          _move(event, width, height);
          _end(event);
        },
        onPointerCancel: (event) => _end(event, cancel: true),
        child: RepaintBoundary(
          child: widget.legacy ? _legacy(context) : _floating(context),
        ),
      );
    },
  );
}

class _PillClipper extends CustomClipper<RRect> {
  _PillClipper(this.slide, this.count, this.direction) : super(reclip: slide);
  final Animation<double> slide;
  final int count;
  final TextDirection direction;

  @override
  RRect getClip(Size size) {
    final width = size.width / count;
    final x = direction == TextDirection.rtl
        ? count - 1 - slide.value
        : slide.value;
    return RRect.fromRectAndRadius(
      Rect.fromLTWH(x * width, 0, width, size.height),
      Radius.circular(size.height / 2),
    );
  }

  @override
  bool shouldReclip(_PillClipper old) =>
      old.slide != slide || old.count != count || old.direction != direction;
}

class _FloatingNavCell extends StatelessWidget {
  const _FloatingNavCell({
    required this.item,
    required this.selected,
    required this.icon,
    required this.color,
    required this.overlay,
    required this.onTap,
  });

  final CalmNavItem item;
  final bool selected;
  final Widget icon;
  final Color color;
  final bool overlay;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.calm;
    final foregroundColor = color;
    final badge = item.badgeCount;
    const labelFontSize = 11.5;
    final labelStyle = DefaultTextStyle.of(context).style.merge(
      TextStyle(
        fontSize: labelFontSize,
        fontWeight: FontWeight.w500,
        color: foregroundColor,
        height: 1.2,
        leadingDistribution: TextLeadingDistribution.even,
      ),
    );

    final content = Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: 24,
              child: Center(
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    icon,
                    if (badge != null && badge > 0)
                      Positioned(
                        right: -8,
                        top: -4,
                        child: Container(
                          constraints: const BoxConstraints(
                            minWidth: 16,
                            minHeight: 16,
                          ),
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          decoration: BoxDecoration(
                            color: c.accent,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            badge > 99 ? '99+' : '$badge',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: c.accentFg,
                              height: 1.1,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 2),
            SizedBox(
              height: 15,
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: overlay
                      ? RichText(
                          text: TextSpan(text: item.label, style: labelStyle),
                          maxLines: 1,
                          softWrap: false,
                          textHeightBehavior: kCalmTextHeightBehavior,
                          strutStyle: calmStrut(labelFontSize),
                        )
                      : Text(
                          item.label,
                          style: labelStyle,
                          maxLines: 1,
                          softWrap: false,
                          textHeightBehavior: kCalmTextHeightBehavior,
                          strutStyle: calmStrut(labelFontSize),
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
    if (overlay) return content;
    return Semantics(
      button: true,
      selected: selected,
      label: item.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ExcludeSemantics(child: content),
      ),
    );
  }
}
