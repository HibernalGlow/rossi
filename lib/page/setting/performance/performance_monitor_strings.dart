import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/service/performance/performance_metrics.dart';

/// 性能监控中心双语文案（随 slang 当前语言实时切换，无需触发全量 codegen）。
class PerformanceStrings {
  const PerformanceStrings(this.isZh);

  factory PerformanceStrings.current() =>
      PerformanceStrings(LocaleSettings.currentLocale == AppLocale.zhCn);

  final bool isZh;

  String get title => isZh ? '性能监控中心' : 'Performance Monitor';
  String get entrySubtitle =>
      isZh ? '帧率 · 内存 · 缓存 · 预警与优化' : 'FPS · Memory · Cache · Alerts & Tips';
  String get pageDescription => isZh
      ? '实时观测应用帧率、内存占用、图片与磁盘缓存及网络延迟，自动识别瓶颈并给出优化建议。'
      : 'Monitor live frame rate, memory usage, image & disk caches, and network latency with automated alerts and optimization tips.';

  // 分组标题（供侧栏子树与 Scroll Spy 使用）
  String get sectionOverview => isZh ? '整体健康概览' : 'Overall Health';
  String get sectionDiagnostics => isZh ? '预警与优化建议' : 'Alerts & Optimization';
  String get sectionFrame => isZh ? '帧率与渲染耗时' : 'Frame Rate & Rendering';
  String get sectionMemory => isZh ? '内存与图片缓存' : 'Memory & Image Cache';
  String get sectionDiskCache => isZh ? '磁盘缓存分布' : 'Disk Cache Breakdown';
  String get sectionNetwork => isZh ? '网络与图源延迟' : 'Network & Source Latency';

  // 顶部动作
  String get pauseSampling => isZh ? '暂停采样' : 'Pause';
  String get resumeSampling => isZh ? '恢复采样' : 'Resume';
  String get refreshNow => isZh ? '立即刷新' : 'Refresh';
  String get copyReport => isZh ? '复制诊断报告' : 'Copy report';
  String get resetStats => isZh ? '重置会话统计' : 'Reset session';
  String get reportCopied => isZh ? '诊断报告已复制到剪贴板' : 'Diagnostic report copied';
  String get statsResetDone => isZh ? '已重置本次会话统计' : 'Session metrics reset';
  String get rustStatsResetDone =>
      isZh ? '已重置 Rust 内存统计' : 'Rust memory stats reset';
  String get rustStatsResetFailed =>
      isZh ? 'Rust 内存统计不可用' : 'Rust memory tracker unavailable';

  String imageCacheCleared(String freed) =>
      isZh ? '已释放内存图片缓存（$freed）' : 'Cleared in-memory image cache ($freed)';

  // 状态文案
  String severityLabel(PerformanceSeverity severity) => switch (severity) {
    PerformanceSeverity.healthy => isZh ? '运行流畅' : 'Healthy',
    PerformanceSeverity.info => isZh ? '有优化空间' : 'Tips Available',
    PerformanceSeverity.warning => isZh ? '性能预警' : 'Warning',
    PerformanceSeverity.critical => isZh ? '严重预警' : 'Critical Alert',
  };

  String severityShort(PerformanceSeverity severity) => switch (severity) {
    PerformanceSeverity.healthy => isZh ? '正常' : 'OK',
    PerformanceSeverity.info => isZh ? '建议' : 'Tip',
    PerformanceSeverity.warning => isZh ? '预警' : 'Warn',
    PerformanceSeverity.critical => isZh ? '严重' : 'Critical',
  };

  String get healthScoreLabel => isZh ? '健康评分' : 'Health Score';
  String get uptimeLabel => isZh ? '运行时长' : 'Uptime';
  String get samplingLive => isZh ? '每秒实时采样中' : 'Sampling every 1s';
  String get samplingPaused => isZh ? '已暂停采样' : 'Sampling paused';
  String alertCountBadge(int count) => isZh ? '$count 项预警' : '$count alerts';
  String get noAlertsBadge => isZh ? '无异常预警' : 'No alerts';

  // KPI 卡片
  String get kpiFps => isZh ? '实时帧率' : 'Frame Rate';
  String get kpiMemory => isZh ? '进程内存' : 'Process RSS';
  String get kpiDiskCache => isZh ? '磁盘缓存' : 'Disk Cache';
  String get kpiNetwork => isZh ? '网络延迟' : 'Net Latency';

  // 帧率部分
  String get fpsChartTitle => isZh ? '实时 FPS 曲线' : 'Live FPS Trend';
  String get frameTimeChartTitle => isZh ? '平均帧耗时 (ms)' : 'Avg Frame Time (ms)';
  String get frameBuild => isZh ? 'UI 构建均值' : 'Avg Build';
  String get frameRaster => isZh ? '光栅化均值' : 'Avg Raster';
  String get frameP95 => isZh ? 'P95 帧耗时' : 'P95 Frame';
  String get frameWorst => isZh ? '最慢单帧' : 'Worst Frame';
  String get frameJankRate => isZh ? '掉帧率 (>16.7ms)' : 'Jank Rate (>16.7ms)';
  String get frameSevereJank =>
      isZh ? '严重卡顿 (>33.3ms)' : 'Severe Jank (>33.3ms)';
  String get frameNoSamples =>
      isZh ? '等待界面渲染采样…' : 'Waiting for frame samples…';

  // 内存部分
  String get rssChartTitle => isZh ? '进程 RSS 走势 (MB)' : 'Process RSS (MB)';
  String get rssCurrent => isZh ? '当前常驻内存 (RSS)' : 'Current RSS';
  String get rssPeak => isZh ? '进程内存峰值' : 'Peak RSS';
  String get imageCacheUsage => isZh ? 'Flutter 内存图片缓存' : 'Flutter ImageCache';
  String get imageCacheLivePending => isZh ? '活跃 / 待解码图片' : 'Live / Pending';
  String get clearImageCacheBtn => isZh ? '释放图片缓存' : 'Clear Image Cache';
  String get rustMemoryTitle => isZh ? 'Rust 核心层内存跟踪' : 'Rust Core Memory';
  String get rustAllocated => isZh ? '当前已分配' : 'Allocated';
  String get rustPeak => isZh ? '峰值分配' : 'Peak';
  String get rustAllocPairs => isZh ? '分配 / 释放次数' : 'Alloc / Free Count';
  String get rustUnavailable =>
      isZh ? '当前会话未检测到 Rust 内存统计' : 'Rust memory stats unavailable';
  String get rustTaggedTitle => isZh ? 'Rust 内存分类占用' : 'Rust Tagged Breakdown';

  // 磁盘缓存部分
  String get diskCacheTotal => isZh ? '磁盘缓存总计' : 'Total Disk Cache';
  String get diskCacheLimit => isZh ? '配置上限' : 'Configured Limit';
  String get diskCacheScanning => isZh ? '正在扫描磁盘缓存…' : 'Scanning disk cache…';
  String get diskCacheRescan => isZh ? '重新扫描' : 'Rescan';
  String get openCacheSettings => isZh ? '前往缓存设置' : 'Cache Settings';
  String get catImageProcessing => isZh ? '图片处理 (超分/降噪)' : 'Image Processing';
  String get catComicPages => isZh ? '漫画页缓存' : 'Comic Pages';
  String get catThumbnails => isZh ? '缩略图与目录' : 'Thumbnails & Catalog';
  String get catVideoPosters => isZh ? '视频封面海报' : 'Video Posters';
  String get catOther => isZh ? '其他缓存' : 'Other';

  // 网络部分
  String get networkChartTitle =>
      isZh ? '近期请求耗时 (ms)' : 'Recent Request Latency (ms)';
  String get netTotalRequests => isZh ? '总请求数' : 'Total Requests';
  String get netSuccessError => isZh ? '成功 / 失败' : 'Success / Error';
  String get netAvgP95 => isZh ? '平均 / P95 延迟' : 'Avg / P95 Latency';
  String get netTransferred => isZh ? '累计传输流量' : 'Transferred';
  String get netSlowCount => isZh ? '慢请求 (>2s)' : 'Slow (>2s)';
  String get netNoRequests =>
      isZh ? '本次运行尚未记录到网络请求' : 'No network requests recorded yet';
  String get netRecentAnomalies =>
      isZh ? '近期异常与慢请求' : 'Recent Slow / Failed Requests';

  // 诊断卡片动作
  String actionLabel(PerformanceQuickAction action) => switch (action) {
    PerformanceQuickAction.clearImageCache =>
      isZh ? '立即释放图片缓存' : 'Clear Image Cache',
    PerformanceQuickAction.openCacheSettings =>
      isZh ? '打开缓存设置' : 'Open Cache Settings',
    PerformanceQuickAction.resetRustMemoryStats =>
      isZh ? '重置 Rust 统计' : 'Reset Rust Stats',
    PerformanceQuickAction.resetSessionMetrics =>
      isZh ? '重置会话采样' : 'Reset Session',
  };

  String get optimizationTipPrefix => isZh ? '优化建议：' : 'Tip: ';
}
