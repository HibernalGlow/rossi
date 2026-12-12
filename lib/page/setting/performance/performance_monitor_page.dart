import 'dart:async';

import 'package:auto_route/auto_route.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/config/router/router.gr.dart';
import 'package:zephyr/icons/icons.dart';
import 'package:zephyr/page/setting/common/setting_detail_scope.dart';
import 'package:zephyr/page/setting/common/setting_ui.dart';
import 'package:zephyr/page/setting/performance/performance_monitor_strings.dart';
import 'package:zephyr/page/setting/performance/widgets/performance_charts.dart';
import 'package:zephyr/service/performance/performance_metrics.dart';
import 'package:zephyr/service/performance/performance_monitor_service.dart';
import 'package:zephyr/widgets/toast.dart';

import 'package:venire_design_system/venire_design_system.dart' show M3ELoadingIndicator, M3EProgressIndicator;

/// 设置页内嵌 / 独立路由的「性能监控中心」页面。
class PerformanceMonitorPage extends StatefulWidget {
  const PerformanceMonitorPage({super.key});

  /// 供 `SettingBrowser` 侧栏子树与搜索直达使用的静态分组声明。
  static List<SettingSectionSpec> buildSectionSpecs() {
    final s = PerformanceStrings.current();
    return [
      SettingSectionSpec(
        id: 'performance.overview',
        title: s.sectionOverview,
        icon: AppGlyphs.speed,
        keywords: const ['健康评分', 'FPS', 'RSS', 'overview', 'health', 'score'],
      ),
      SettingSectionSpec(
        id: 'performance.diagnostics',
        title: s.sectionDiagnostics,
        icon: AppGlyphs.warning,
        keywords: const ['预警', '优化', '建议', 'alert', 'warning', 'optimization'],
      ),
      SettingSectionSpec(
        id: 'performance.frame',
        title: s.sectionFrame,
        icon: AppGlyphs.trend,
        keywords: const ['帧率', '掉帧', '卡顿', 'jank', 'frame', 'render'],
      ),
      SettingSectionSpec(
        id: 'performance.memory',
        title: s.sectionMemory,
        icon: AppGlyphs.memory,
        keywords: const ['内存', 'RSS', 'ImageCache', 'Rust', 'memory'],
      ),
      SettingSectionSpec(
        id: 'performance.disk_cache',
        title: s.sectionDiskCache,
        icon: AppGlyphs.storage,
        keywords: const ['磁盘缓存', '超分缓存', 'cache', 'storage'],
      ),
      SettingSectionSpec(
        id: 'performance.network',
        title: s.sectionNetwork,
        icon: AppGlyphs.networkCheck,
        keywords: const ['网络', '延迟', '慢请求', 'network', 'latency'],
      ),
    ];
  }

  @override
  State<PerformanceMonitorPage> createState() => _PerformanceMonitorPageState();
}

class _PerformanceMonitorPageState extends State<PerformanceMonitorPage> {
  final PerformanceMonitorService _service = PerformanceMonitorService.instance;

  @override
  void initState() {
    super.initState();
    final cacheSetting = context.read<GlobalSettingCubit>().state.cacheSetting;
    _service.acquireLiveSampling(cacheSetting: cacheSetting);
  }

  @override
  void dispose() {
    _service.releaseLiveSampling();
    super.dispose();
  }

  Future<void> _handleQuickAction(
    PerformanceQuickAction action,
    PerformanceStrings s,
  ) async {
    switch (action) {
      case PerformanceQuickAction.clearImageCache:
        final freed = await _service.clearMemoryImageCache();
        if (!mounted) return;
        showSuccessToast(s.imageCacheCleared(formatPerfBytes(freed)));
      case PerformanceQuickAction.openCacheSettings:
        if (!mounted) return;
        await context.pushRoute(const CacheSettingRoute());
        if (!mounted) return;
        final setting = context.read<GlobalSettingCubit>().state.cacheSetting;
        unawaited(_service.refreshCacheSizes(cacheSetting: setting));
      case PerformanceQuickAction.resetRustMemoryStats:
        final ok = await _service.resetRustStats();
        if (!mounted) return;
        showSuccessToast(ok ? s.rustStatsResetDone : s.rustStatsResetFailed);
      case PerformanceQuickAction.resetSessionMetrics:
        await _service.resetSessionMetrics();
        if (!mounted) return;
        showSuccessToast(s.statsResetDone);
    }
  }

  Future<void> _copyReport(PerformanceStrings s) async {
    final text = _service.buildDiagnosticReport(isZh: s.isZh);
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    showSuccessToast(s.reportCopied);
  }

  @override
  Widget build(BuildContext context) {
    final s = PerformanceStrings.current();
    final cacheSetting = context.select<GlobalSettingCubit, CacheSettingState>(
      (cubit) => cubit.state.cacheSetting,
    );

    return ValueListenableBuilder<bool>(
      valueListenable: _service.paused,
      builder: (context, isPaused, _) {
        return SettingPageShell(
          title: s.title,
          description: s.pageDescription,
          pageId: 'performance',
          sections: PerformanceMonitorPage.buildSectionSpecs(),
          actions: [
            IconButton(
              tooltip: isPaused ? s.resumeSampling : s.pauseSampling,
              icon: GlyphIcon(
                isPaused ? AppGlyphs.playCircle : AppGlyphs.pauseCircle,
                size: 20,
              ),
              onPressed: () => _service.setPaused(!isPaused),
            ),
            IconButton(
              tooltip: s.refreshNow,
              icon: const GlyphIcon(AppGlyphs.refresh, size: 20),
              onPressed: () {
                unawaited(_service.sampleNow(cacheSetting: cacheSetting));
                unawaited(
                  _service.refreshCacheSizes(cacheSetting: cacheSetting),
                );
              },
            ),
            IconButton(
              tooltip: s.copyReport,
              icon: const GlyphIcon(AppGlyphs.copy, size: 20),
              onPressed: () => unawaited(_copyReport(s)),
            ),
            IconButton(
              tooltip: s.resetStats,
              icon: const GlyphIcon(AppGlyphs.reset, size: 20),
              onPressed: () => _handleQuickAction(
                PerformanceQuickAction.resetSessionMetrics,
                s,
              ),
            ),
          ],
          child: ValueListenableBuilder<PerformanceSnapshot>(
            valueListenable: _service.snapshot,
            builder: (context, snap, _) {
              return ListView(
                padding: kSettingPagePadding,
                children: [
                  // 1. 整体健康概览
                  SettingSectionCard(
                    sectionId: 'performance.overview',
                    title: s.sectionOverview,
                    icon: AppGlyphs.speed,
                    children: [
                      _OverviewHeroTile(
                        snapshot: snap,
                        isPaused: isPaused,
                        strings: s,
                        onTogglePause: () => _service.setPaused(!isPaused),
                      ),
                      _KpiGridTile(snapshot: snap, strings: s),
                    ],
                  ),

                  // 2. 预警与优化建议
                  SettingSectionCard(
                    sectionId: 'performance.diagnostics',
                    title: s.sectionDiagnostics,
                    icon: AppGlyphs.warning,
                    children: [
                      for (final item in snap.diagnostics)
                        _DiagnosticItemTile(
                          item: item,
                          strings: s,
                          onAction: item.quickAction == null
                              ? null
                              : () => _handleQuickAction(item.quickAction!, s),
                        ),
                    ],
                  ),

                  // 3. 帧率与渲染耗时
                  SettingSectionCard(
                    sectionId: 'performance.frame',
                    title: s.sectionFrame,
                    icon: AppGlyphs.trend,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
                        child: Column(
                          children: [
                            PerformanceSparklineChart(
                              title: s.fpsChartTitle,
                              values: snap.frame.fpsHistory,
                              unit: 'FPS',
                              lineColor: Theme.of(context).colorScheme.primary,
                              emptyHint: s.frameNoSamples,
                              minY: 0,
                              maxY: 65,
                              warningThreshold: 45,
                              warningLabel: '45 FPS',
                            ),
                            const SizedBox(height: 12),
                            PerformanceSparklineChart(
                              title: s.frameTimeChartTitle,
                              values: snap.frame.frameTimeHistoryMs,
                              unit: 'ms',
                              lineColor: Theme.of(context).colorScheme.tertiary,
                              emptyHint: s.frameNoSamples,
                              minY: 0,
                              warningThreshold: 16.67,
                              warningLabel: '16.7ms',
                            ),
                          ],
                        ),
                      ),
                      _MetricPairTile(
                        icon: AppGlyphs.cpu,
                        title: '${s.frameBuild} / ${s.frameRaster}',
                        value: snap.frame.hasSamples
                            ? '${snap.frame.avgBuildMs.toStringAsFixed(1)} ms / ${snap.frame.avgRasterMs.toStringAsFixed(1)} ms'
                            : '—',
                      ),
                      _MetricPairTile(
                        icon: AppGlyphs.clock,
                        title: '${s.frameP95} / ${s.frameWorst}',
                        value: snap.frame.hasSamples
                            ? '${snap.frame.p95TotalMs.toStringAsFixed(1)} ms / ${snap.frame.worstFrameMs.toStringAsFixed(1)} ms'
                            : '—',
                      ),
                      _MetricPairTile(
                        icon: AppGlyphs.warning,
                        title: '${s.frameJankRate} · ${s.frameSevereJank}',
                        value: snap.frame.hasSamples
                            ? '${(snap.frame.jankRate * 100).toStringAsFixed(1)}% (${snap.frame.jankFrameCount}) · ${snap.frame.severeJankCount}'
                            : '—',
                      ),
                    ],
                  ),

                  // 4. 内存与图片缓存
                  SettingSectionCard(
                    sectionId: 'performance.memory',
                    title: s.sectionMemory,
                    icon: AppGlyphs.memory,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
                        child: PerformanceSparklineChart(
                          title: s.rssChartTitle,
                          values: snap.memory.rssHistoryMb,
                          unit: 'MB',
                          lineColor: Theme.of(context).colorScheme.secondary,
                          minY: 0,
                        ),
                      ),
                      _MetricPairTile(
                        icon: AppGlyphs.memory,
                        title: '${s.rssCurrent} / ${s.rssPeak}',
                        value:
                            '${formatPerfBytes(snap.memory.processRssBytes)} / ${formatPerfBytes(snap.memory.maxRssBytes)}',
                      ),
                      _ImageCacheUsageTile(
                        memory: snap.memory,
                        strings: s,
                        onClear: () => _handleQuickAction(
                          PerformanceQuickAction.clearImageCache,
                          s,
                        ),
                      ),
                      _RustMemoryTile(
                        memory: snap.memory,
                        strings: s,
                        onReset: snap.memory.rustAvailable
                            ? () => _handleQuickAction(
                                PerformanceQuickAction.resetRustMemoryStats,
                                s,
                              )
                            : null,
                      ),
                    ],
                  ),

                  // 5. 磁盘缓存分布
                  SettingSectionCard(
                    sectionId: 'performance.disk_cache',
                    title: s.sectionDiskCache,
                    icon: AppGlyphs.storage,
                    children: [
                      _DiskCacheOverviewTile(
                        cache: snap.cache,
                        strings: s,
                        onRescan: () => unawaited(
                          _service.refreshCacheSizes(
                            cacheSetting: cacheSetting,
                          ),
                        ),
                        onOpenCacheSettings: () => _handleQuickAction(
                          PerformanceQuickAction.openCacheSettings,
                          s,
                        ),
                      ),
                    ],
                  ),

                  // 6. 网络与图源延迟
                  SettingSectionCard(
                    sectionId: 'performance.network',
                    title: s.sectionNetwork,
                    icon: AppGlyphs.networkCheck,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
                        child: PerformanceSparklineChart(
                          title: s.networkChartTitle,
                          values: snap.network.recentLatenciesMs,
                          unit: 'ms',
                          lineColor: Theme.of(context).colorScheme.primary,
                          emptyHint: s.netNoRequests,
                          minY: 0,
                          warningThreshold: 2000,
                          warningLabel: '2000ms',
                        ),
                      ),
                      _MetricPairTile(
                        icon: AppGlyphs.wifi,
                        title: '${s.netTotalRequests} (${s.netSuccessError})',
                        value:
                            '${snap.network.totalRequests} (${snap.network.successCount} / ${snap.network.errorCount})',
                      ),
                      _MetricPairTile(
                        icon: AppGlyphs.clock,
                        title: '${s.netAvgP95} · ${s.netSlowCount}',
                        value: snap.network.totalRequests > 0
                            ? '${snap.network.avgLatencyMs.toStringAsFixed(0)} / ${snap.network.p95LatencyMs.toStringAsFixed(0)} ms · ${snap.network.slowRequestCount}'
                            : '—',
                      ),
                      _MetricPairTile(
                        icon: AppGlyphs.dataUsage,
                        title: s.netTransferred,
                        value: formatPerfBytes(
                          snap.network.totalTransferredBytes,
                        ),
                      ),
                      if (snap.network.recentAnomalies.isNotEmpty)
                        _NetworkAnomaliesTile(
                          anomalies: snap.network.recentAnomalies,
                          strings: s,
                        ),
                    ],
                  ),
                  const SizedBox(height: 32),
                ],
              );
            },
          ),
        );
      },
    );
  }
}

class _OverviewHeroTile extends StatelessWidget {
  const _OverviewHeroTile({
    required this.snapshot,
    required this.isPaused,
    required this.strings,
    required this.onTogglePause,
  });

  final PerformanceSnapshot snapshot;
  final bool isPaused;
  final PerformanceStrings strings;
  final VoidCallback onTogglePause;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final accent = severityAccentColor(scheme, snapshot.overallSeverity);
    final container = severityContainerColor(scheme, snapshot.overallSeverity);
    final alertCount = snapshot.warningOrCriticalCount;

    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          HealthScoreGauge(
            score: snapshot.healthScore,
            severity: snapshot.overallSeverity,
            label: strings.healthScoreLabel,
          ),
          const SizedBox(width: 18),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: ShapeDecoration(
                        color: container,
                        shape: const StadiumBorder(),
                      ),
                      child: Text(
                        strings.severityLabel(snapshot.overallSeverity),
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: accent,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: ShapeDecoration(
                        color: scheme.surfaceContainerHigh,
                        shape: const StadiumBorder(),
                      ),
                      child: Text(
                        alertCount > 0
                            ? strings.alertCountBadge(alertCount)
                            : strings.noAlertsBadge,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: alertCount > 0
                              ? scheme.error
                              : scheme.onSurfaceVariant,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  '${strings.uptimeLabel}: ${_formatUptime(snapshot.uptime)}',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurface,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: onTogglePause,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: isPaused ? scheme.outline : accent,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        isPaused
                            ? strings.samplingPaused
                            : strings.samplingLive,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static String _formatUptime(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes.remainder(60);
    final s = d.inSeconds.remainder(60);
    if (h > 0) return '${h}h ${m}m ${s}s';
    if (m > 0) return '${m}m ${s}s';
    return '${s}s';
  }
}

class _KpiGridTile extends StatelessWidget {
  const _KpiGridTile({required this.snapshot, required this.strings});

  final PerformanceSnapshot snapshot;
  final PerformanceStrings strings;

  @override
  Widget build(BuildContext context) {
    final fpsText = snapshot.frame.hasSamples
        ? '${snapshot.frame.currentFps.toStringAsFixed(0)} FPS'
        : '—';
    final rssText = snapshot.memory.processRssBytes > 0
        ? formatPerfBytes(snapshot.memory.processRssBytes)
        : '—';
    final diskText = snapshot.cache.measuring
        ? '...'
        : formatPerfBytes(snapshot.cache.sizes.totalBytes);
    final netText = snapshot.network.totalRequests > 0
        ? '${snapshot.network.avgLatencyMs.toStringAsFixed(0)} ms'
        : '—';

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final columns = constraints.maxWidth >= 520 ? 4 : 2;
          final gap = 10.0;
          final itemWidth =
              (constraints.maxWidth - gap * (columns - 1)) / columns;

          return Wrap(
            spacing: gap,
            runSpacing: gap,
            children: [
              _KpiMiniCard(
                width: itemWidth,
                icon: AppGlyphs.speed,
                label: strings.kpiFps,
                value: fpsText,
              ),
              _KpiMiniCard(
                width: itemWidth,
                icon: AppGlyphs.memory,
                label: strings.kpiMemory,
                value: rssText,
              ),
              _KpiMiniCard(
                width: itemWidth,
                icon: AppGlyphs.storage,
                label: strings.kpiDiskCache,
                value: diskText,
              ),
              _KpiMiniCard(
                width: itemWidth,
                icon: AppGlyphs.networkCheck,
                label: strings.kpiNetwork,
                value: netText,
              ),
            ],
          );
        },
      ),
    );
  }
}

class _KpiMiniCard extends StatelessWidget {
  const _KpiMiniCard({
    required this.width,
    required this.icon,
    required this.label,
    required this.value,
  });

  final double width;
  final Glyph icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return SizedBox(
      width: width,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                GlyphIcon(icon, size: 15, color: scheme.primary),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DiagnosticItemTile extends StatelessWidget {
  const _DiagnosticItemTile({
    required this.item,
    required this.strings,
    this.onAction,
  });

  final PerformanceDiagnosticItem item;
  final PerformanceStrings strings;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final accent = severityAccentColor(scheme, item.severity);
    final container = severityContainerColor(scheme, item.severity);
    final isZh = strings.isZh;

    final icon = switch (item.severity) {
      PerformanceSeverity.healthy => AppGlyphs.checkCircle,
      PerformanceSeverity.info => AppGlyphs.info,
      PerformanceSeverity.warning => AppGlyphs.warning,
      PerformanceSeverity.critical => AppGlyphs.error,
    };

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: container,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Center(child: GlyphIcon(icon, size: 20, color: accent)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        isZh ? item.titleZh : item.titleEn,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: ShapeDecoration(
                        color: container,
                        shape: const StadiumBorder(),
                      ),
                      child: Text(
                        item.metricBadge,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: accent,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  isZh ? item.descriptionZh : item.descriptionEn,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '${strings.optimizationTipPrefix}${isZh ? item.suggestionZh : item.suggestionEn}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurface,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                if (item.quickAction != null && onAction != null) ...[
                  const SizedBox(height: 10),
                  FilledButton.tonal(
                    onPressed: onAction,
                    child: Text(strings.actionLabel(item.quickAction!)),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MetricPairTile extends StatelessWidget {
  const _MetricPairTile({
    required this.icon,
    required this.title,
    required this.value,
  });

  final Glyph icon;
  final String title;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListTile(
      leading: GlyphIcon(icon, size: 20),
      title: Text(title, style: theme.textTheme.bodyMedium),
      trailing: Text(
        value,
        style: theme.textTheme.bodyMedium?.copyWith(
          fontWeight: FontWeight.w700,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}

class _ImageCacheUsageTile extends StatelessWidget {
  const _ImageCacheUsageTile({
    required this.memory,
    required this.strings,
    required this.onClear,
  });

  final MemoryMetricsSnapshot memory;
  final PerformanceStrings strings;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final ratio = memory.imageCacheBytesRatio.clamp(0.0, 1.0);
    final barColor = ratio >= 0.85 ? scheme.error : scheme.primary;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              GlyphIcon(AppGlyphs.photos, size: 20, color: scheme.primary),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      strings.imageCacheUsage,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      '${formatPerfBytes(memory.imageCacheCurrentBytes)} / '
                      '${formatPerfBytes(memory.imageCacheMaxBytes)} · '
                      '${memory.imageCacheCount}/${memory.imageCacheMaxCount}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              FilledButton.tonalIcon(
                onPressed: onClear,
                icon: const GlyphIcon(AppGlyphs.broom, size: 16),
                label: Text(strings.clearImageCacheBtn),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: M3EProgressIndicator.linear(value: ratio, strokeWidth: 8, color: barColor, trackColor: scheme.surfaceContainerHighest),
          ),
          const SizedBox(height: 6),
          Text(
            '${strings.imageCacheLivePending}: ${memory.liveImageCount} / ${memory.pendingImageCount}',
            style: theme.textTheme.labelSmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _RustMemoryTile extends StatelessWidget {
  const _RustMemoryTile({
    required this.memory,
    required this.strings,
    this.onReset,
  });

  final MemoryMetricsSnapshot memory;
  final PerformanceStrings strings;
  final VoidCallback? onReset;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    if (!memory.rustAvailable) {
      return ListTile(
        leading: const GlyphIcon(AppGlyphs.code, size: 20),
        title: Text(strings.rustMemoryTitle),
        subtitle: Text(strings.rustUnavailable),
      );
    }

    final sortedTags = memory.rustTaggedAllocations.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              GlyphIcon(AppGlyphs.code, size: 20, color: scheme.primary),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      strings.rustMemoryTitle,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      '${strings.rustAllocated}: ${formatPerfBytes(memory.rustAllocatedBytes)} · '
                      '${strings.rustPeak}: ${formatPerfBytes(memory.rustPeakBytes)}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    Text(
                      '${strings.rustAllocPairs}: ${memory.rustAllocationCount} / ${memory.rustDeallocationCount}',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              if (onReset != null)
                IconButton(
                  tooltip: strings.actionLabel(
                    PerformanceQuickAction.resetRustMemoryStats,
                  ),
                  icon: const GlyphIcon(AppGlyphs.reset, size: 18),
                  onPressed: onReset,
                ),
            ],
          ),
          if (sortedTags.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              strings.rustTaggedTitle,
              style: theme.textTheme.labelSmall?.copyWith(
                color: scheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                for (final entry in sortedTags.take(8))
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: ShapeDecoration(
                      color: scheme.surfaceContainerHigh,
                      shape: const StadiumBorder(),
                    ),
                    child: Text(
                      '${entry.key}: ${formatPerfBytes(entry.value)}',
                      style: theme.textTheme.labelSmall,
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _DiskCacheOverviewTile extends StatelessWidget {
  const _DiskCacheOverviewTile({
    required this.cache,
    required this.strings,
    required this.onRescan,
    required this.onOpenCacheSettings,
  });

  final CacheMetricsSnapshot cache;
  final PerformanceStrings strings;
  final VoidCallback onRescan;
  final VoidCallback onOpenCacheSettings;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final sizes = cache.sizes;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      cache.measuring
                          ? strings.diskCacheScanning
                          : '${strings.diskCacheTotal}: ${formatPerfBytes(sizes.totalBytes)}',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${strings.diskCacheLimit}: ${formatPerfBytes(cache.cacheSizeLimitBytes)} '
                      '(${(cache.totalUsageRatio * 100).toStringAsFixed(0)}%)',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: cache.totalUsageRatio >= 0.85
                            ? scheme.error
                            : scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              if (cache.measuring)
                const SizedBox(
                  width: 20,
                  height: 20,
                  child: M3ELoadingIndicator(size: 20),
                )
              else
                IconButton(
                  tooltip: strings.diskCacheRescan,
                  icon: const GlyphIcon(AppGlyphs.refresh, size: 18),
                  onPressed: onRescan,
                ),
              const SizedBox(width: 4),
              FilledButton.tonal(
                onPressed: onOpenCacheSettings,
                child: Text(strings.openCacheSettings),
              ),
            ],
          ),
          const SizedBox(height: 14),
          SegmentedUsageBar(
            segments: [
              (
                label: strings.catImageProcessing,
                bytes: sizes.readerImageProcessingBytes,
                color: scheme.primary,
              ),
              (
                label: strings.catComicPages,
                bytes: sizes.comicPagesBytes,
                color: scheme.tertiary,
              ),
              (
                label: strings.catThumbnails,
                bytes: sizes.mimageCatalogBytes,
                color: scheme.secondary,
              ),
              (
                label: strings.catVideoPosters,
                bytes: sizes.videoPostersBytes,
                color: const Color(0xFFD97706),
              ),
              (
                label: strings.catOther,
                bytes: sizes.otherBytes,
                color: scheme.outline,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _NetworkAnomaliesTile extends StatelessWidget {
  const _NetworkAnomaliesTile({required this.anomalies, required this.strings});

  final List<NetworkAnomalyRecord> anomalies;
  final PerformanceStrings strings;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            strings.netRecentAnomalies,
            style: theme.textTheme.labelMedium?.copyWith(
              color: scheme.onSurfaceVariant,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          for (final rec in anomalies.take(6))
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: rec.isError
                          ? scheme.errorContainer
                          : const Color(0xFFD97706).withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      rec.statusCode != null
                          ? '${rec.statusCode}'
                          : (rec.isError ? 'ERR' : 'SLOW'),
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: rec.isError
                            ? scheme.onErrorContainer
                            : const Color(0xFFD97706),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '${rec.method} ${rec.host}${rec.path}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${rec.durationMs} ms',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      fontFeatures: const [FontFeature.tabularFigures()],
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
