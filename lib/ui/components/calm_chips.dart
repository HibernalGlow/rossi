import 'package:zephyr/ui/components/calm_button.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/ui/theme/calm_theme.dart';

/// 将外部选中值同步到 TabBar 与 TabBarView 共用的控制器。
class CalmControlledTabs extends StatefulWidget {
  const CalmControlledTabs({
    super.key,
    required this.length,
    required this.index,
    required this.builder,
  });
  final int length;
  final int index;
  final Widget Function(BuildContext, TabController) builder;
  @override
  State<CalmControlledTabs> createState() => _CalmControlledTabsState();
}

class _CalmControlledTabsState extends State<CalmControlledTabs>
    with TickerProviderStateMixin {
  TabController _createController() => TabController(
    length: widget.length,
    initialIndex: widget.index.clamp(0, widget.length - 1),
    animationDuration: MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : kTabScrollDuration,
    vsync: this,
  );
  late TabController _controller = _createController();

  @override
  void didUpdateWidget(CalmControlledTabs oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.length != widget.length) {
      _controller.dispose();
      _controller = _createController();
    } else if (widget.index >= 0 &&
        widget.index < widget.length &&
        _controller.index != widget.index) {
      _controller.animateTo(
        widget.index,
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : null,
      );
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _controller);
}

class CalmSegmentedTabBar<T> extends StatelessWidget {
  const CalmSegmentedTabBar({
    super.key,
    required this.options,
    this.controller,
    this.onChanged,
    this.hasSelection = true,
  });
  final List<({T value, String label, IconData? icon})> options;
  final TabController? controller;
  final ValueChanged<T>? onChanged;
  final bool hasSelection;

  @override
  Widget build(BuildContext context) {
    final c = context.calm;
    final m = context.calmMetrics;
    final tabs = controller ?? DefaultTabController.of(context);
    final radius = BorderRadius.circular(999);
    final horizontalPadding = m.isPhone ? 14.0 : 12.0;
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(color: c.surface2, borderRadius: radius),
      child: Material(
        type: MaterialType.transparency,
        child: TabBar(
          controller: tabs,
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          dividerHeight: 0,
          // 胶囊填满整格，不需要 TabBar 为底部下划线预留空间。
          indicatorWeight: 0,
          indicatorSize: TabBarIndicatorSize.tab,
          indicator: hasSelection
              ? BoxDecoration(
                  color: c.surface,
                  borderRadius: radius,
                  boxShadow: c.shadowSm,
                )
              : const BoxDecoration(),
          labelColor: hasSelection ? c.text : c.text2,
          unselectedLabelColor: c.text2,
          labelStyle: TextStyle(
            fontSize: m.label,
            fontWeight: hasSelection ? FontWeight.w600 : FontWeight.w400,
            height: 1.2,
          ),
          unselectedLabelStyle: TextStyle(
            fontSize: m.label,
            fontWeight: FontWeight.w400,
            height: 1.2,
          ),
          labelPadding: EdgeInsets.symmetric(
            horizontal: horizontalPadding,
            vertical: 1,
          ),
          splashBorderRadius: radius,
          onTap: onChanged == null ? null : (i) => onChanged!(options[i].value),
          tabs: [
            for (final (i, option) in options.indexed)
              ConstrainedBox(
                constraints: BoxConstraints(minHeight: m.chipHeight),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (option.icon case final icon?) ...[
                      AnimatedBuilder(
                        animation: tabs.animation!,
                        builder: (_, _) => Icon(
                          icon,
                          size: m.label + 2,
                          color: hasSelection
                              ? Color.lerp(
                                  c.accent,
                                  c.text2,
                                  (tabs.animation!.value - i).abs().clamp(0, 1),
                                )
                              : c.text2,
                        ),
                      ),
                      const SizedBox(width: 5),
                    ],
                    Text(
                      option.label,
                      maxLines: 1,
                      textHeightBehavior: kCalmTextHeightBehavior,
                      strutStyle: calmStrut(m.label),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

enum CalmBadgeTone { accent, tonal, neutral, success, warning, danger }

/// 严格垂直居中的胶囊徽章（支持等宽数字与可选前缀图标）。
class CalmBadge extends StatelessWidget {
  const CalmBadge({
    super.key,
    required this.label,
    this.tone = CalmBadgeTone.tonal,
    this.icon,
    this.dot = false,
  });

  final String label;
  final CalmBadgeTone tone;
  final IconData? icon;
  final bool dot;

  @override
  Widget build(BuildContext context) {
    final c = context.calm;
    final m = context.calmMetrics;
    final (bg, fg) = switch (tone) {
      CalmBadgeTone.accent => (c.accent, c.accentFg),
      CalmBadgeTone.tonal => (c.accentSoft, c.accent),
      CalmBadgeTone.neutral => (c.surface2, c.text2),
      CalmBadgeTone.success => (c.successSoft, c.success),
      CalmBadgeTone.warning => (c.warningSoft, c.warning),
      CalmBadgeTone.danger => (c.dangerSoft, c.danger),
    };

    return Container(
      constraints: BoxConstraints(minHeight: m.badgeHeight),
      padding: EdgeInsets.symmetric(horizontal: m.isPhone ? 9 : 8, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (dot) ...[
            Container(
              width: m.isPhone ? 6.5 : 6,
              height: m.isPhone ? 6.5 : 6,
              decoration: BoxDecoration(color: fg, shape: BoxShape.circle),
            ),
            const SizedBox(width: 5),
          ],
          if (icon != null) ...[
            Icon(icon, size: m.badge + 1, color: fg),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            textHeightBehavior: kCalmTextHeightBehavior,
            strutStyle: calmStrut(m.badge),
            style: TextStyle(
              fontSize: m.badge,
              fontWeight: FontWeight.w600,
              color: fg,
              height: 1.2,
              leadingDistribution: TextLeadingDistribution.even,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

/// 可多选胶囊筛选芯片。
class CalmFilterChip extends StatelessWidget {
  const CalmFilterChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onSelected,
  });

  final String label;
  final bool selected;
  final ValueChanged<bool> onSelected;

  @override
  Widget build(BuildContext context) {
    final c = context.calm;
    final m = context.calmMetrics;
    final button = MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: () => onSelected(!selected),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          constraints: BoxConstraints(minHeight: m.chipHeight),
          padding: EdgeInsets.symmetric(
            horizontal: m.isPhone ? 13 : 11,
            vertical: 4,
          ),
          decoration: BoxDecoration(
            color: selected ? c.accentSoft : c.surface2,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              if (selected) ...[
                Icon(Icons.check_rounded, size: m.label + 1.5, color: c.accent),
                const SizedBox(width: 4),
              ],
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textHeightBehavior: kCalmTextHeightBehavior,
                  strutStyle: calmStrut(m.label),
                  style: TextStyle(
                    fontSize: m.label,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                    color: selected ? c.accent : c.text2,
                    height: 1.2,
                    leadingDistribution: TextLeadingDistribution.even,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    return CalmPressFeedback(
      pressedScale: CalmPressFeedback.subtleScale,
      child: button,
    );
  }
}

/// 可移除标签芯片（用于搜索历史、屏蔽词、已激活条件展示）。
class CalmInputChip extends StatelessWidget {
  const CalmInputChip({
    super.key,
    required this.label,
    this.icon,
    this.onTap,
    this.onDeleted,
  });

  final String label;
  final IconData? icon;
  final VoidCallback? onTap;
  final VoidCallback? onDeleted;

  @override
  Widget build(BuildContext context) {
    final c = context.calm;
    final m = context.calmMetrics;
    final closeBox = m.isPhone ? 22.0 : 18.0;
    final button = MouseRegion(
      cursor: onTap != null
          ? SystemMouseCursors.click
          : SystemMouseCursors.basic,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          constraints: BoxConstraints(minHeight: m.chipHeight),
          padding: EdgeInsets.fromLTRB(
            m.isPhone ? 12 : 10,
            4,
            onDeleted != null ? 6 : (m.isPhone ? 12 : 10),
            4,
          ),
          decoration: BoxDecoration(
            color: c.surface2,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              if (icon != null) ...[
                Icon(icon, size: m.label + 1, color: c.text3),
                const SizedBox(width: 5),
              ],
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textHeightBehavior: kCalmTextHeightBehavior,
                  strutStyle: calmStrut(m.label),
                  style: TextStyle(
                    fontSize: m.label,
                    color: c.text,
                    height: 1.2,
                    leadingDistribution: TextLeadingDistribution.even,
                  ),
                ),
              ),
              if (onDeleted != null) ...[
                const SizedBox(width: 4),
                MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: GestureDetector(
                    onTap: onDeleted,
                    child: Container(
                      width: closeBox,
                      height: closeBox,
                      decoration: BoxDecoration(
                        color: c.surface.withValues(alpha: 0.75),
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: Icon(
                        Icons.close_rounded,
                        size: m.isPhone ? 13 : 11,
                        color: c.text2,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
    return CalmPressFeedback(
      enabled: onTap != null || onDeleted != null,
      pressedScale: CalmPressFeedback.subtleScale,
      child: button,
    );
  }
}

/// 轻盈胶囊分段控件（Segmented Control）。
class CalmSegmentedControl<T> extends StatelessWidget {
  const CalmSegmentedControl({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
  });

  final List<({T value, String label, IconData? icon})> options;
  final T value;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    if (options.isEmpty) return const SizedBox.shrink();
    final selectedIndex = options.indexWhere((option) => option.value == value);
    return CalmControlledTabs(
      length: options.length,
      index: selectedIndex,
      builder: (context, controller) => CalmSegmentedTabBar(
        options: options,
        controller: controller,
        hasSelection: selectedIndex >= 0,
        onChanged: onChanged,
      ),
    );
  }
}

/// 计数胶囊标签栏（Pill Tabs）。
class CalmPillTabs<T> extends StatelessWidget {
  const CalmPillTabs({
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
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) const SizedBox(width: 6),
            _PillTabItem(
              label: items[i].label,
              count: items[i].count,
              active: items[i].value == value,
              onTap: () => onChanged(items[i].value),
              calm: c,
            ),
          ],
        ],
      ),
    );
  }
}

class _PillTabItem extends StatelessWidget {
  const _PillTabItem({
    required this.label,
    required this.count,
    required this.active,
    required this.onTap,
    required this.calm,
  });

  final String label;
  final int? count;
  final bool active;
  final VoidCallback onTap;
  final CalmColors calm;

  @override
  Widget build(BuildContext context) {
    final m = context.calmMetrics;
    final labelColor = active ? calm.accent : calm.text2;
    final countColor = (active ? calm.accent : calm.text3).withValues(
      alpha: 0.85,
    );
    final button = MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          constraints: BoxConstraints(minHeight: m.pillTabHeight),
          padding: EdgeInsets.symmetric(
            horizontal: m.isPhone ? 14 : 12,
            vertical: 4,
          ),
          decoration: BoxDecoration(
            color: active
                ? calm.accentSoft
                : calm.accentSoft.withValues(alpha: 0),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: label,
                      style: TextStyle(
                        fontSize: m.bodyCompact,
                        fontWeight: active ? FontWeight.w600 : FontWeight.w400,
                        color: labelColor,
                        height: 1.2,
                        leadingDistribution: TextLeadingDistribution.even,
                      ),
                    ),
                    if (count != null)
                      TextSpan(
                        text: '  $count',
                        style: TextStyle(
                          fontSize: m.badge,
                          fontWeight: FontWeight.w500,
                          color: countColor,
                          height: 1.2,
                          leadingDistribution: TextLeadingDistribution.even,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                  ],
                ),
                textHeightBehavior: kCalmTextHeightBehavior,
                strutStyle: calmStrut(m.bodyCompact),
              ),
            ],
          ),
        ),
      ),
    );
    return CalmPressFeedback(
      pressedScale: CalmPressFeedback.subtleScale,
      child: button,
    );
  }
}
