import 'dart:async';

import 'package:flutter/gestures.dart'
    show PointerDownEvent, PointerEvent, kPrimaryButton;
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/ui/components/calm_chips.dart';
import 'package:zephyr/ui/components/calm_scroll.dart';
import 'package:zephyr/ui/components/nav_frames.dart';
import 'package:zephyr/ui/theme/calm_theme.dart';

/// 五端统一导航项模型（手机底栏 / 平板 Rail / 桌面侧栏共用）。
class CalmNavItem {
  const CalmNavItem({
    required this.label,
    required this.icon,
    this.activeIcon,
    this.badgeCount,
    this.shortcut,
  });

  final String label;
  final IconData icon;
  final IconData? activeIcon;
  final int? badgeCount;
  final String? shortcut;
}

/// 手机端轻盈底部导航栏（胶囊选中高亮 + 右上角微徽章）。
class CalmBottomNavBar extends StatelessWidget {
  const CalmBottomNavBar({
    super.key,
    required this.items,
    required this.currentIndex,
    required this.onChanged,
    this.borderRadius,
  });

  final List<CalmNavItem> items;
  final int currentIndex;
  final ValueChanged<int> onChanged;
  final BorderRadius? borderRadius;

  @override
  Widget build(BuildContext context) {
    final c = context.calm;
    return Container(
      padding: const EdgeInsets.fromLTRB(6, 6, 6, 8),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: borderRadius,
        border: borderRadius != null
            ? Border.all(color: c.border)
            : Border(top: BorderSide(color: c.border)),
      ),
      child: Row(
        children: [
          for (var i = 0; i < items.length; i++)
            Expanded(
              child: _BottomNavCell(
                item: items[i],
                active: i == currentIndex,
                onTap: () => onChanged(i),
              ),
            ),
        ],
      ),
    );
  }
}

class _BottomNavCell extends StatelessWidget {
  const _BottomNavCell({
    required this.item,
    required this.active,
    required this.onTap,
    this.isRail = false,
    this.iconBuilder,
  });

  final CalmNavItem item;
  final bool active;
  final VoidCallback onTap;
  final bool isRail;
  final Widget Function(double size, Color color)? iconBuilder;

  @override
  Widget build(BuildContext context) {
    final c = context.calm;
    final m = context.calmMetrics;
    final badge = item.badgeCount;
    final isMobileRail = isRail && m.isMobile;
    final isMobileBottom = !isRail && m.isMobile;
    final pillWidth = isMobileRail ? 58.0 : (isMobileBottom ? 56.0 : 46.0);
    final pillHeight = isMobileRail ? 34.0 : (isMobileBottom ? 32.0 : 26.0);
    final iconSize = isMobileRail ? 24.0 : (isMobileBottom ? 22.0 : 18.0);
    final iconColor = active ? c.accent : c.text3;
    final labelFontSize = m.navLabel;
    final badgeFontSize = m.navBadge;
    final badgeHeight = m.isMobile ? 18.0 : 15.0;
    final iconLabelGap = isMobileRail ? 4.0 : 3.0;
    final cellVerticalPadding = isMobileRail ? 6.0 : 0.0;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          width: isRail ? double.infinity : null,
          padding: cellVerticalPadding > 0
              ? EdgeInsets.symmetric(vertical: cellVerticalPadding)
              : null,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    width: pillWidth,
                    height: pillHeight,
                    decoration: BoxDecoration(
                      color: active
                          ? c.accentSoft
                          : c.accentSoft.withValues(alpha: 0),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    alignment: Alignment.center,
                    child:
                        iconBuilder?.call(iconSize, iconColor) ??
                        Icon(
                          active ? (item.activeIcon ?? item.icon) : item.icon,
                          size: iconSize,
                          color: iconColor,
                        ),
                  ),
                  if (badge != null && badge > 0)
                    Positioned(
                      right: -2,
                      top: -3,
                      child: Container(
                        constraints: BoxConstraints(
                          minWidth: badgeHeight,
                          minHeight: badgeHeight,
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: c.accent,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          badge > 99 ? '99+' : '$badge',
                          textHeightBehavior: kCalmTextHeightBehavior,
                          strutStyle: calmStrut(badgeFontSize),
                          style: TextStyle(
                            fontSize: badgeFontSize,
                            fontWeight: FontWeight.w700,
                            color: c.accentFg,
                            height: 1.2,
                            leadingDistribution: TextLeadingDistribution.even,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              SizedBox(height: iconLabelGap),
              Text(
                item.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textHeightBehavior: kCalmTextHeightBehavior,
                strutStyle: calmStrut(labelFontSize),
                style: TextStyle(
                  fontSize: labelFontSize,
                  fontWeight: active ? FontWeight.w600 : FontWeight.w400,
                  color: active ? c.accent : c.text3,
                  height: 1.2,
                  leadingDistribution: TextLeadingDistribution.even,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 桌面主导航沿用原有胶囊和整行点击区域，按压只缩放图标。
class _DesktopNavCell extends StatefulWidget {
  const _DesktopNavCell({
    super.key,
    required this.item,
    required this.active,
    required this.instant,
    required this.onTap,
  });

  final CalmNavItem item;
  final bool active;
  final bool instant;
  final VoidCallback onTap;

  @override
  State<_DesktopNavCell> createState() => _DesktopNavCellState();
}

class _DesktopNavCellState extends State<_DesktopNavCell>
    with SingleTickerProviderStateMixin {
  late final _animation = AnimationController(
    vsync: this,
    duration: NavFrames.duration,
    value: widget.active ? 1 : 0,
  );
  int? _pointer;
  Timer? _timer;
  bool _pressed = false;
  bool _cancelled = false;
  bool _handoff = false;

  @override
  void didUpdateWidget(_DesktopNavCell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.instant || !widget.active) {
      _animation.value = widget.active ? 1 : 0;
    } else if (!oldWidget.active) {
      _animation.forward(from: _handoff ? NavFrames.afterHold : 0);
    }
  }

  void _down(PointerDownEvent event) {
    if (event.buttons != kPrimaryButton || _pointer != null) return;
    _pointer = event.pointer;
    _cancelled = false;
    _handoff = false;
    if (widget.instant) return;
    if (widget.active) {
      setState(() => _pressed = true);
    } else {
      _timer = Timer(NavFrames.hold, () => setState(() => _pressed = true));
    }
  }

  void _move(PointerEvent event) {
    if (event.pointer != _pointer || _cancelled) return;
    if (!(Offset.zero & context.size!).contains(event.localPosition)) {
      _cancelled = true;
      _timer?.cancel();
      if (_pressed) setState(() => _pressed = false);
    }
  }

  void _end(PointerEvent event, {bool cancel = false}) {
    if (event.pointer != _pointer) return;
    if (!cancel) _move(event);
    _timer?.cancel();
    _pointer = null;
    _handoff = !cancel && !_cancelled && _pressed && !widget.active;
    if (_pressed) setState(() => _pressed = false);
    scheduleMicrotask(() {
      if (_pointer == null) _cancelled = false;
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _animation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    return Listener(
      onPointerDown: _down,
      onPointerMove: _move,
      onPointerUp: _end,
      onPointerCancel: (event) => _end(event, cancel: true),
      child: _BottomNavCell(
        item: item,
        active: widget.active,
        isRail: true,
        onTap: () {
          if (!_cancelled) widget.onTap();
        },
        iconBuilder: (size, color) => AnimatedScale(
          scale: _pressed && !widget.instant ? .9 : 1,
          duration: widget.instant || _handoff
              ? Duration.zero
              : Duration(milliseconds: _pressed ? 75 : 130),
          curve: const Cubic(.22, .65, .28, 1),
          child: RepaintBoundary(
            child: NavFrameIcon(
              icon: item.icon,
              fallback: widget.active
                  ? (item.activeIcon ?? item.icon)
                  : item.icon,
              animation: _animation,
              size: size,
              color: color,
            ),
          ),
        ),
      ),
    );
  }
}

/// 左侧轻盈导航轨（桌面端 64px、平板/移动端 80px 宽）。
///
/// [fullHeight] 为 true 时铺满宿主管高、只留右侧 1px 分割线（应用侧边栏）；
/// 默认仍是浮空胶囊卡片，供独立预览与弹窗内嵌使用。
class CalmNavRail extends StatelessWidget {
  const CalmNavRail({
    super.key,
    required this.items,
    required this.currentIndex,
    required this.onChanged,
    this.fullHeight = false,
    this.instant = false,
    this.footer,
    this.borderRadius,
  });

  final List<CalmNavItem> items;
  final int currentIndex;
  final ValueChanged<int> onChanged;

  /// 铺满可用高度（占满左侧一列），而不是内容自适应的浮空卡片。
  final bool fullHeight;
  final bool instant;

  /// 固定在底部的内容（如搜索按钮）。
  final Widget? footer;

  /// 自定义圆角；为 null 时浮动模式为 16，铺满模式为直角。
  final BorderRadius? borderRadius;

  @override
  Widget build(BuildContext context) {
    final c = context.calm;
    final m = context.calmMetrics;
    final isMobile = m.isMobile;
    final railWidth = isMobile ? 80.0 : 64.0;
    final desktop = !isMobile || CalmMetrics.isDesktopPlatform;
    final reducedMotion = instant || MediaQuery.disableAnimationsOf(context);
    final verticalPadding = isMobile ? 12.0 : 8.0;
    final itemSpacing = isMobile ? 10.0 : 6.0;
    final radius =
        borderRadius ?? (fullHeight ? null : BorderRadius.circular(16));
    // 铺满模式下侧栏贴合屏幕边缘，需避开状态栏、底栏与左侧刘海/挖孔安全区，
    // 同时保留底色与分割线延伸到边缘。
    final safePadding = fullHeight
        ? MediaQuery.paddingOf(context)
        : EdgeInsets.zero;
    final cells = <Widget>[
      for (var i = 0; i < items.length; i++) ...[
        if (i > 0) SizedBox(height: itemSpacing),
        if (desktop && NavFrames.icons.contains(items[i].icon))
          _DesktopNavCell(
            key: ValueKey(items[i].icon),
            item: items[i],
            active: i == currentIndex,
            instant: reducedMotion,
            onTap: () => onChanged(i),
          )
        else
          _BottomNavCell(
            item: items[i],
            active: i == currentIndex,
            isRail: true,
            onTap: () => onChanged(i),
          ),
      ],
    ];
    final content = Column(
      mainAxisSize: fullHeight ? MainAxisSize.max : MainAxisSize.min,
      children: [
        // 铺满模式：窗口很矮时导航项自身可滚动，底部的 footer 始终可见。
        if (fullHeight)
          Expanded(
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, children: cells),
            ).withWindowsWheel(),
          )
        else
          ...cells,
        if (footer != null) ...[SizedBox(height: itemSpacing), footer!],
      ],
    );
    return Container(
      width: railWidth + safePadding.left,
      padding: EdgeInsets.fromLTRB(
        6 + safePadding.left,
        verticalPadding + safePadding.top,
        6,
        verticalPadding + safePadding.bottom,
      ),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: radius,
        border: fullHeight && radius == null
            ? Border(right: BorderSide(color: c.border))
            : Border.all(color: c.border),
      ),
      child: fullHeight
          ? MediaQuery.removePadding(
              context: context,
              removeLeft: true,
              removeTop: true,
              removeBottom: true,
              child: content,
            )
          : content,
    );
  }
}

/// 桌面端侧边栏导航项（带徽章或快捷键提示）。
class CalmSidebarItem extends StatefulWidget {
  const CalmSidebarItem({
    super.key,
    required this.item,
    required this.active,
    required this.onTap,
  });

  final CalmNavItem item;
  final bool active;
  final VoidCallback onTap;

  @override
  State<CalmSidebarItem> createState() => _CalmSidebarItemState();
}

class _CalmSidebarItemState extends State<CalmSidebarItem> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final c = context.calm;
    final m = context.calmMetrics;
    final badge = widget.item.badgeCount;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          constraints: BoxConstraints(minHeight: m.inputHeight),
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
          decoration: BoxDecoration(
            color: widget.active
                ? c.accentSoft
                : _hovered
                ? c.surface2
                : c.surface2.withValues(alpha: 0),
            borderRadius: BorderRadius.circular(11),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Icon(
                widget.active
                    ? (widget.item.activeIcon ?? widget.item.icon)
                    : widget.item.icon,
                size: m.isPhone
                    ? 19
                    : (m.mode == CalmLayoutMode.tablet ? 17.5 : 16.5),
                color: widget.active ? c.accent : c.text2,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  widget.item.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textHeightBehavior: kCalmTextHeightBehavior,
                  strutStyle: calmStrut(m.bodyLarge),
                  style: TextStyle(
                    fontSize: m.bodyLarge,
                    fontWeight: widget.active
                        ? FontWeight.w600
                        : FontWeight.w400,
                    color: widget.active ? c.accent : c.text,
                    height: 1.2,
                    leadingDistribution: TextLeadingDistribution.even,
                  ),
                ),
              ),
              if (badge != null && badge > 0)
                CalmBadge(
                  label: badge > 99 ? '99+' : '$badge',
                  tone: widget.active
                      ? CalmBadgeTone.accent
                      : CalmBadgeTone.tonal,
                )
              else if (widget.item.shortcut != null)
                Text(
                  widget.item.shortcut!,
                  style: TextStyle(fontSize: m.micro, color: c.text3),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 与 [TabBarView] 共享 [TabController] 的下划线标签栏。
///
/// 首页插件分类、书架「收藏 / 历史 / 下载」共用，避免两处顶栏 tab 样式各自维护：
/// 主色下划线 + 选中文字加粗，横向滚动、贴左对齐。
class CalmUnderlineTabBar extends StatelessWidget {
  const CalmUnderlineTabBar({
    super.key,
    required this.controller,
    required this.labels,
    this.height = 46,
    this.labelPadding = const EdgeInsets.symmetric(horizontal: 11),
    this.padding = EdgeInsets.zero,
  });

  final TabController controller;
  final List<String> labels;
  final double height;
  final EdgeInsetsGeometry labelPadding;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final c = context.calm;
    final m = context.calmMetrics;
    final labelStyle = TextStyle(
      fontSize: m.bodyLarge,
      fontWeight: FontWeight.w600,
      color: c.text,
      height: 1.2,
      leadingDistribution: TextLeadingDistribution.even,
    );
    final unselectedStyle = TextStyle(
      fontSize: m.bodyLarge,
      fontWeight: FontWeight.w500,
      color: c.text3,
      height: 1.2,
      leadingDistribution: TextLeadingDistribution.even,
    );
    return SizedBox(
      height: height,
      child: TabBar(
        controller: controller,
        isScrollable: true,
        tabAlignment: TabAlignment.start,
        dividerHeight: 0,
        indicatorSize: TabBarIndicatorSize.label,
        indicator: UnderlineTabIndicator(
          borderSide: BorderSide(width: 3, color: c.accent),
          borderRadius: BorderRadius.circular(1.5),
          insets: const EdgeInsets.only(bottom: 2),
        ),
        splashFactory: NoSplash.splashFactory,
        overlayColor: WidgetStatePropertyAll(
          c.accentSoft.withValues(alpha: 0.35),
        ),
        labelColor: c.text,
        unselectedLabelColor: c.text3,
        labelStyle: labelStyle,
        unselectedLabelStyle: unselectedStyle,
        labelPadding: labelPadding,
        padding: padding,
        tabs: [
          for (final label in labels)
            Tab(
              height: height,
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textHeightBehavior: kCalmTextHeightBehavior,
                strutStyle: calmStrut(m.bodyLarge),
              ),
            ),
        ],
      ),
    );
  }
}

/// 下划线轻盈标签栏（用于浏览页「图源 / 扩展 / 迁移」等二级分栏）。
class CalmUnderlineTabs<T> extends StatelessWidget {
  const CalmUnderlineTabs({
    super.key,
    required this.items,
    required this.value,
    required this.onChanged,
  });

  final List<({T value, String label, int? count})> items;
  final T value;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.calm;
    return Container(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: c.border)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) const SizedBox(width: 18),
            _UnderlineTabCell(
              label: items[i].label,
              count: items[i].count,
              active: items[i].value == value,
              onTap: () => onChanged(items[i].value),
            ),
          ],
        ],
      ),
    );
  }
}

class _UnderlineTabCell extends StatelessWidget {
  const _UnderlineTabCell({
    required this.label,
    required this.count,
    required this.active,
    required this.onTap,
  });

  final String label;
  final int? count;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.calm;
    final m = context.calmMetrics;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: EdgeInsets.only(
                top: m.isPhone ? 8 : 6,
                bottom: m.isPhone ? 10 : 8,
              ),
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: label,
                      style: TextStyle(
                        fontSize: m.body,
                        fontWeight: active ? FontWeight.w600 : FontWeight.w400,
                        color: active ? c.accent : c.text2,
                        height: 1.2,
                        leadingDistribution: TextLeadingDistribution.even,
                      ),
                    ),
                    if (count != null)
                      TextSpan(
                        text: '  $count',
                        style: TextStyle(
                          fontSize: m.badge,
                          color: (active ? c.accent : c.text3).withValues(
                            alpha: 0.85,
                          ),
                          height: 1.2,
                          leadingDistribution: TextLeadingDistribution.even,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                  ],
                ),
                textHeightBehavior: kCalmTextHeightBehavior,
                strutStyle: calmStrut(m.body),
              ),
            ),
            AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOutCubic,
              height: 2.5,
              width: active ? 24 : 0,
              decoration: BoxDecoration(
                color: c.accent,
                borderRadius: BorderRadius.circular(999),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 轻盈面包屑路径（适用于文件夹层级、图源钻取）。
class CalmBreadcrumb extends StatelessWidget {
  const CalmBreadcrumb({super.key, required this.segments, this.onTapSegment});

  final List<String> segments;
  final ValueChanged<int>? onTapSegment;

  @override
  Widget build(BuildContext context) {
    final c = context.calm;
    final m = context.calmMetrics;
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 4,
      runSpacing: 4,
      children: [
        for (var i = 0; i < segments.length; i++) ...[
          if (i > 0)
            Icon(
              Icons.chevron_right_rounded,
              size: m.bodyCompact + 2,
              color: c.text3,
            ),
          MouseRegion(
            cursor: i < segments.length - 1 && onTapSegment != null
                ? SystemMouseCursors.click
                : SystemMouseCursors.basic,
            child: GestureDetector(
              onTap: i < segments.length - 1
                  ? () => onTapSegment?.call(i)
                  : null,
              child: Text(
                segments[i],
                textHeightBehavior: kCalmTextHeightBehavior,
                strutStyle: calmStrut(m.bodyCompact),
                style: TextStyle(
                  fontSize: m.bodyCompact,
                  fontWeight: i == segments.length - 1
                      ? FontWeight.w600
                      : FontWeight.w400,
                  color: i == segments.length - 1 ? c.text : c.text3,
                  height: 1.2,
                  leadingDistribution: TextLeadingDistribution.even,
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}
