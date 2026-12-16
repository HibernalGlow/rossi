import 'package:auto_route/auto_route.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/config/router/router.gr.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/icons/icons.dart';
import 'package:zephyr/widgets/expressive/expressive_shape.dart';
import 'package:zephyr/widgets/motion/expressive_motion.dart';
import 'package:venire_design_system/venire_design_system.dart';
import 'package:zephyr/workspace/mobile/mobile_workspace_motion.dart';
import 'package:zephyr/workspace/model/history_insights.dart';
import 'package:zephyr/workspace/model/history_week_heatline.dart';
import 'package:zephyr/workspace/widgets/cards/expressive_widgets.dart';
import 'package:zephyr/workspace/widgets/cards/history_insights_window.dart';
import 'package:zephyr/workspace/widgets/insights/insight_components.dart';

/// 模块 C：非对称 Bento 阅读洞察卡 + 可点选 12 周热力条。
///
/// 复用同源数据窗口 [HistoryInsightsWindow] 与纯函数统计，
/// 数值接入 [InsightSpringValue] 弹簧插值，热力条支持点击任意一格查看当日次数。
class MobileInsightsBento extends StatelessWidget {
  const MobileInsightsBento({super.key, required this.downloadCount});

  final int downloadCount;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        MobileSectionHeader(
          title: t.workspace.readingInsights,
          subtitle: t.workspace.last12Weeks,
          actionLabel: t.workspace.openDetail,
          onAction: () =>
              context.pushRoute(const WorkspaceMobileInsightsRoute()),
        ),
        Container(
          decoration: BoxDecoration(
            color: scheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(26),
            border: Border.all(
              color: scheme.outlineVariant.withValues(alpha: 0.22),
              width: 0.6,
            ),
          ),
          padding: const EdgeInsets.all(12),
          child: HistoryInsightsWindow(
            skeletonHeight: 162,
            builder: (context, events) => Column(
              children: [
                _AsymmetricStatBento(
                  events: events,
                  downloadCount: downloadCount,
                ),
                const SizedBox(height: 10),
                _InteractiveHeatline(events: events),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _AsymmetricStatBento extends StatelessWidget {
  const _AsymmetricStatBento({
    required this.events,
    required this.downloadCount,
  });

  final List<HistoryInsightEvent> events;
  final int downloadCount;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final streak = buildReadingStreak(events);
    final trend = buildDailyTrend(events);
    final readingNow = events.map((e) => e.comicId).toSet().length;
    final todayCount = trend.days.last.count;

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            flex: 11,
            child: VenireElasticPress(
              enabled: ExpressiveMotion.isElasticPressEnabled(context),
              child: GestureDetector(
                onTap: () {
                  HapticFeedback.selectionClick();
                  context.pushRoute(const WorkspaceMobileInsightsRoute());
                },
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: scheme.secondaryContainer,
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(22),
                      topRight: Radius.circular(22),
                      bottomLeft: Radius.circular(22),
                      bottomRight: Radius.circular(8),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              t.workspace.streakReading,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: scheme.onSecondaryContainer.withValues(
                                  alpha: 0.82,
                                ),
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const ExpressiveShapeBadge(
                            icon: AppGlyphs.fire,
                            shape: ExpressiveButtonShape.sunny,
                            size: 30,
                            glyphSize: 16,
                            tone: ExpressiveTone.primary,
                            active: true,
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      _SpringCountLabel(
                        value: streak.currentStreak,
                        unit: t.workspace.dayUnit,
                        style: theme.textTheme.headlineMedium?.copyWith(
                          color: scheme.onSecondaryContainer,
                          fontWeight: FontWeight.w800,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                        unitColor: scheme.onSecondaryContainer.withValues(
                          alpha: 0.75,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${t.workspace.longestStreak} ${streak.longestStreak} ${t.workspace.dayUnit}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: scheme.onSecondaryContainer.withValues(
                            alpha: 0.72,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            flex: 9,
            child: Column(
              children: [
                Expanded(
                  child: _CompactMetricTile(
                    label: t.workspace.todayReading,
                    value: todayCount,
                    unit: t.workspace.visitUnit,
                    icon: AppGlyphs.clock,
                    shape: ExpressiveButtonShape.cookie6Sided,
                    tone: ExpressiveTone.primary,
                  ),
                ),
                const SizedBox(height: 9),
                Expanded(
                  child: _CompactMetricTile(
                    label: t.workspace.recentReading,
                    value: readingNow,
                    unit: t.workspace.bookUnit,
                    icon: AppGlyphs.openBook,
                    shape: ExpressiveButtonShape.clover4Leaf,
                    tone: ExpressiveTone.tertiary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CompactMetricTile extends StatelessWidget {
  const _CompactMetricTile({
    required this.label,
    required this.value,
    required this.unit,
    required this.icon,
    required this.shape,
    required this.tone,
  });

  final String label;
  final int value;
  final String unit;
  final Glyph icon;
  final ExpressiveButtonShape shape;
  final ExpressiveTone tone;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                _SpringCountLabel(
                  value: value,
                  unit: unit,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: scheme.onSurface,
                    fontWeight: FontWeight.w800,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                  unitColor: scheme.onSurfaceVariant,
                ),
              ],
            ),
          ),
          ExpressiveShapeBadge(
            icon: icon,
            shape: shape,
            size: 28,
            glyphSize: 14,
            tone: tone,
          ),
        ],
      ),
    );
  }
}

class _SpringCountLabel extends StatelessWidget {
  const _SpringCountLabel({
    required this.value,
    required this.unit,
    required this.style,
    required this.unitColor,
  });

  final int value;
  final String unit;
  final TextStyle? style;
  final Color unitColor;

  @override
  Widget build(BuildContext context) {
    final target = value <= 0 ? 0.0 : 1.0;
    return InsightSpringValue(
      value: target,
      builder: (progress) {
        final shown = (value * progress).round();
        return RichText(
          text: TextSpan(
            style: style,
            children: [
              TextSpan(text: '$shown'),
              TextSpan(
                text: ' $unit',
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: unitColor,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// 可交互 12 周热力条：点击任意一格高亮并显示当日日期与阅读次数。
class _InteractiveHeatline extends StatefulWidget {
  const _InteractiveHeatline({required this.events});

  final List<HistoryInsightEvent> events;

  @override
  State<_InteractiveHeatline> createState() => _InteractiveHeatlineState();
}

class _InteractiveHeatlineState extends State<_InteractiveHeatline> {
  int? _selectedIndex;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final now = DateTime.now();
    final heatline = buildWeekHeatline(widget.events, now: now);
    final totalDays = heatline.counts.length;
    final activeIndex = (_selectedIndex ?? (totalDays - 1)).clamp(
      0,
      totalDays - 1,
    );
    final activeCount = heatline.counts[activeIndex];
    final daysAgo = totalDays - 1 - activeIndex;
    final date = now.subtract(Duration(days: daysAgo));
    final dayText = daysAgo == 0
        ? t.workspace.todayLabel
        : daysAgo == 1
        ? t.workspace.yesterdayLabel
        : '${date.month}/${date.day}';

    final levels = [
      scheme.surfaceContainerHighest,
      scheme.primary.withValues(alpha: 0.25),
      scheme.primary.withValues(alpha: 0.50),
      scheme.primary.withValues(alpha: 0.75),
      scheme.primary,
    ];

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
      decoration: BoxDecoration(
        color: scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  t.workspace.readingHeat,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              AnimatedSwitcher(
                duration: ExpressiveMotion.duration(
                  context,
                  ExpressiveMotion.effectDuration,
                ),
                child: Text(
                  '$dayText · $activeCount ${t.workspace.visitUnit}',
                  key: ValueKey('$activeIndex:$activeCount'),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.primary,
                    fontWeight: FontWeight.w800,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 24,
            child: Row(
              children: [
                for (var index = 0; index < totalDays; index++)
                  Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() => _selectedIndex = index);
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 0.6),
                        child: AnimatedScale(
                          duration: ExpressiveMotion.duration(
                            context,
                            ExpressiveMotion.effectDuration,
                          ),
                          scale: index == activeIndex ? 1.18 : 1.0,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: levels[heatline.levelAt(index)],
                              borderRadius: BorderRadius.circular(2),
                              border: index == activeIndex
                                  ? Border.all(
                                      color: scheme.onSurface,
                                      width: 1.0,
                                    )
                                  : null,
                            ),
                            child: const SizedBox.expand(),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
