import 'package:zephyr/util/storage/manage_cache.dart';

/// 诊断严重等级。
enum PerformanceSeverity { healthy, info, warning, critical }

/// 诊断所属维度。
enum PerformanceCategory {
  frame,
  memory,
  imageCache,
  rustMemory,
  diskCache,
  network,
}

/// 预警卡片支持的一键快捷操作。
enum PerformanceQuickAction {
  clearImageCache,
  openCacheSettings,
  resetRustMemoryStats,
  resetSessionMetrics,
}

/// 帧率与渲染管线指标快照。
class FrameMetricsSnapshot {
  const FrameMetricsSnapshot({
    required this.currentFps,
    required this.avgBuildMs,
    required this.avgRasterMs,
    required this.avgTotalMs,
    required this.p95TotalMs,
    required this.worstFrameMs,
    required this.totalSampledFrames,
    required this.jankFrameCount,
    required this.severeJankCount,
    required this.fpsHistory,
    required this.frameTimeHistoryMs,
  });

  static const empty = FrameMetricsSnapshot(
    currentFps: 0,
    avgBuildMs: 0,
    avgRasterMs: 0,
    avgTotalMs: 0,
    p95TotalMs: 0,
    worstFrameMs: 0,
    totalSampledFrames: 0,
    jankFrameCount: 0,
    severeJankCount: 0,
    fpsHistory: <double>[],
    frameTimeHistoryMs: <double>[],
  );

  final double currentFps;
  final double avgBuildMs;
  final double avgRasterMs;
  final double avgTotalMs;
  final double p95TotalMs;
  final double worstFrameMs;
  final int totalSampledFrames;
  final int jankFrameCount;
  final int severeJankCount;
  final List<double> fpsHistory;
  final List<double> frameTimeHistoryMs;

  double get jankRate =>
      totalSampledFrames <= 0 ? 0 : jankFrameCount / totalSampledFrames;

  double get severeJankRate =>
      totalSampledFrames <= 0 ? 0 : severeJankCount / totalSampledFrames;

  bool get hasSamples => totalSampledFrames > 0;
}

/// 进程、图片缓存与 Rust 侧内存快照。
class MemoryMetricsSnapshot {
  const MemoryMetricsSnapshot({
    required this.processRssBytes,
    required this.maxRssBytes,
    required this.imageCacheCurrentBytes,
    required this.imageCacheMaxBytes,
    required this.imageCacheCount,
    required this.imageCacheMaxCount,
    required this.liveImageCount,
    required this.pendingImageCount,
    required this.rustAvailable,
    required this.rustAllocatedBytes,
    required this.rustPeakBytes,
    required this.rustAllocationCount,
    required this.rustDeallocationCount,
    required this.rustTaggedAllocations,
    required this.rssHistoryMb,
  });

  static const empty = MemoryMetricsSnapshot(
    processRssBytes: 0,
    maxRssBytes: 0,
    imageCacheCurrentBytes: 0,
    imageCacheMaxBytes: 0,
    imageCacheCount: 0,
    imageCacheMaxCount: 0,
    liveImageCount: 0,
    pendingImageCount: 0,
    rustAvailable: false,
    rustAllocatedBytes: 0,
    rustPeakBytes: 0,
    rustAllocationCount: 0,
    rustDeallocationCount: 0,
    rustTaggedAllocations: <String, int>{},
    rssHistoryMb: <double>[],
  );

  final int processRssBytes;
  final int maxRssBytes;
  final int imageCacheCurrentBytes;
  final int imageCacheMaxBytes;
  final int imageCacheCount;
  final int imageCacheMaxCount;
  final int liveImageCount;
  final int pendingImageCount;
  final bool rustAvailable;
  final int rustAllocatedBytes;
  final int rustPeakBytes;
  final int rustAllocationCount;
  final int rustDeallocationCount;
  final Map<String, int> rustTaggedAllocations;
  final List<double> rssHistoryMb;

  double get imageCacheBytesRatio =>
      imageCacheMaxBytes <= 0 ? 0 : imageCacheCurrentBytes / imageCacheMaxBytes;

  double get imageCacheCountRatio =>
      imageCacheMaxCount <= 0 ? 0 : imageCacheCount / imageCacheMaxCount;
}

/// 磁盘缓存指标快照。
class CacheMetricsSnapshot {
  const CacheMetricsSnapshot({
    required this.sizes,
    required this.cacheSizeLimitBytes,
    required this.readerImageLimitBytes,
    required this.autoCleanCache,
    required this.autoCleanReaderImage,
    required this.measuring,
    this.measuredAt,
  });

  static const empty = CacheMetricsSnapshot(
    sizes: CacheCategorySizes.empty,
    cacheSizeLimitBytes: 1073741824,
    readerImageLimitBytes: 2147483648,
    autoCleanCache: true,
    autoCleanReaderImage: true,
    measuring: false,
  );

  final CacheCategorySizes sizes;
  final int cacheSizeLimitBytes;
  final int readerImageLimitBytes;
  final bool autoCleanCache;
  final bool autoCleanReaderImage;
  final bool measuring;
  final DateTime? measuredAt;

  double get totalUsageRatio =>
      cacheSizeLimitBytes <= 0 ? 0 : sizes.totalBytes / cacheSizeLimitBytes;

  double get readerImageUsageRatio => readerImageLimitBytes <= 0
      ? 0
      : sizes.readerImageProcessingBytes / readerImageLimitBytes;
}

/// 慢请求或失败请求记录。
class NetworkAnomalyRecord {
  const NetworkAnomalyRecord({
    required this.host,
    required this.path,
    required this.method,
    required this.durationMs,
    required this.isError,
    required this.timestamp,
    this.statusCode,
  });

  final String host;
  final String path;
  final String method;
  final int durationMs;
  final bool isError;
  final int? statusCode;
  final DateTime timestamp;
}

/// 网络请求统计快照。
class NetworkMetricsSnapshot {
  const NetworkMetricsSnapshot({
    required this.totalRequests,
    required this.successCount,
    required this.errorCount,
    required this.slowRequestCount,
    required this.avgLatencyMs,
    required this.p95LatencyMs,
    required this.lastLatencyMs,
    required this.totalTransferredBytes,
    required this.recentLatenciesMs,
    required this.recentAnomalies,
  });

  static const empty = NetworkMetricsSnapshot(
    totalRequests: 0,
    successCount: 0,
    errorCount: 0,
    slowRequestCount: 0,
    avgLatencyMs: 0,
    p95LatencyMs: 0,
    lastLatencyMs: 0,
    totalTransferredBytes: 0,
    recentLatenciesMs: <double>[],
    recentAnomalies: <NetworkAnomalyRecord>[],
  );

  final int totalRequests;
  final int successCount;
  final int errorCount;
  final int slowRequestCount;
  final double avgLatencyMs;
  final double p95LatencyMs;
  final double lastLatencyMs;
  final int totalTransferredBytes;
  final List<double> recentLatenciesMs;
  final List<NetworkAnomalyRecord> recentAnomalies;

  double get errorRate => totalRequests <= 0 ? 0 : errorCount / totalRequests;

  double get slowRate =>
      totalRequests <= 0 ? 0 : slowRequestCount / totalRequests;
}

/// 单条预警或优化建议。
class PerformanceDiagnosticItem {
  const PerformanceDiagnosticItem({
    required this.id,
    required this.severity,
    required this.category,
    required this.metricBadge,
    required this.titleZh,
    required this.titleEn,
    required this.descriptionZh,
    required this.descriptionEn,
    required this.suggestionZh,
    required this.suggestionEn,
    this.quickAction,
  });

  final String id;
  final PerformanceSeverity severity;
  final PerformanceCategory category;
  final String metricBadge;
  final String titleZh;
  final String titleEn;
  final String descriptionZh;
  final String descriptionEn;
  final String suggestionZh;
  final String suggestionEn;
  final PerformanceQuickAction? quickAction;
}

/// 性能监控中心完整聚合快照。
class PerformanceSnapshot {
  const PerformanceSnapshot({
    required this.healthScore,
    required this.overallSeverity,
    required this.sampledAt,
    required this.uptime,
    required this.frame,
    required this.memory,
    required this.cache,
    required this.network,
    required this.diagnostics,
  });

  final int healthScore;
  final PerformanceSeverity overallSeverity;
  final DateTime sampledAt;
  final Duration uptime;
  final FrameMetricsSnapshot frame;
  final MemoryMetricsSnapshot memory;
  final CacheMetricsSnapshot cache;
  final NetworkMetricsSnapshot network;
  final List<PerformanceDiagnosticItem> diagnostics;

  int get warningOrCriticalCount => diagnostics
      .where(
        (d) =>
            d.severity == PerformanceSeverity.warning ||
            d.severity == PerformanceSeverity.critical,
      )
      .length;
}

/// 字节数格式化工具。
String formatPerfBytes(int bytes) {
  if (bytes < 0) return 'N/A';
  if (bytes < 1024) return '$bytes B';
  const kb = 1024;
  const mb = 1024 * 1024;
  const gb = 1024 * 1024 * 1024;
  if (bytes >= gb) {
    return '${(bytes / gb).toStringAsFixed(2)} GB';
  }
  if (bytes >= mb) {
    return '${(bytes / mb).toStringAsFixed(1)} MB';
  }
  return '${(bytes / kb).toStringAsFixed(1)} KB';
}
