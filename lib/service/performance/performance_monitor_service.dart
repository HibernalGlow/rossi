import 'dart:async';
import 'dart:collection';
import 'dart:io';
import 'dart:ui' show FrameTiming;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter/scheduler.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/service/performance/performance_analyzer.dart';
import 'package:zephyr/service/performance/performance_metrics.dart';
import 'package:zephyr/src/rust/api/memory.dart' as rust_memory;
import 'package:zephyr/util/storage/manage_cache.dart';

/// 全局性能监控服务：
/// - 启动后低开销挂接帧耗时回调与网络请求埋点；
/// - 仅在监控页面打开且未暂停时开启 1 秒周期采样（离开自动停表，无后台常驻开销）；
/// - 聚合帧率、进程 RSS、Flutter 图片缓存、Rust 内存跟踪器、磁盘缓存与网络延迟，
///   并通过 [PerformanceAnalyzer] 生成健康评分、预警与可执行优化建议。
class PerformanceMonitorService {
  PerformanceMonitorService._();

  static final PerformanceMonitorService instance =
      PerformanceMonitorService._();

  static const int _maxFrameWindow = 120;
  static const int _maxChartHistory = 60;
  static const int _maxNetworkLatencyWindow = 80;
  static const int _maxNetworkChartHistory = 40;
  static const int _maxAnomalyRecords = 10;
  static const double _jankThresholdMs = 16.67;
  static const double _severeJankThresholdMs = 33.33;
  static const int _slowRequestThresholdMs = 2000;

  final DateTime _startedAt = DateTime.now();

  /// 当前最新聚合快照，供 UI 监听。
  final ValueNotifier<PerformanceSnapshot> snapshot =
      ValueNotifier<PerformanceSnapshot>(
        PerformanceSnapshot(
          healthScore: 100,
          overallSeverity: PerformanceSeverity.healthy,
          sampledAt: DateTime.now(),
          uptime: Duration.zero,
          frame: FrameMetricsSnapshot.empty,
          memory: MemoryMetricsSnapshot.empty,
          cache: CacheMetricsSnapshot.empty,
          network: NetworkMetricsSnapshot.empty,
          diagnostics: const <PerformanceDiagnosticItem>[],
        ),
      );

  /// 是否暂停周期采样。
  final ValueNotifier<bool> paused = ValueNotifier<bool>(false);

  bool _frameObserverAttached = false;
  int _activeSubscribers = 0;
  Timer? _samplingTimer;
  bool _samplingInFlight = false;

  // 帧耗时环形缓冲
  final ListQueue<double> _buildMsWindow = ListQueue<double>();
  final ListQueue<double> _rasterMsWindow = ListQueue<double>();
  final ListQueue<double> _totalMsWindow = ListQueue<double>();
  final ListQueue<double> _fpsHistory = ListQueue<double>();
  final ListQueue<double> _frameTimeHistoryMs = ListQueue<double>();
  int _totalSampledFrames = 0;
  int _jankFrameCount = 0;
  int _severeJankCount = 0;
  double _worstFrameMs = 0;
  double _recentFps = 0;

  // 内存历史
  final ListQueue<double> _rssHistoryMb = ListQueue<double>();
  bool _rustAvailable = false;
  int _rustAllocatedBytes = 0;
  int _rustPeakBytes = 0;
  int _rustAllocationCount = 0;
  int _rustDeallocationCount = 0;
  Map<String, int> _rustTaggedAllocations = const <String, int>{};

  // 磁盘缓存快照
  CacheMetricsSnapshot _cacheSnapshot = CacheMetricsSnapshot.empty;

  // 网络统计
  final ListQueue<double> _networkLatencyWindow = ListQueue<double>();
  final ListQueue<double> _networkChartHistory = ListQueue<double>();
  final ListQueue<NetworkAnomalyRecord> _networkAnomalies =
      ListQueue<NetworkAnomalyRecord>();
  int _totalRequests = 0;
  int _successCount = 0;
  int _errorCount = 0;
  int _slowRequestCount = 0;
  double _lastLatencyMs = 0;
  int _totalTransferredBytes = 0;

  bool get _isMobilePlatform =>
      !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  /// 挂接 Flutter 帧渲染耗时回调（幂等，可在应用启动期调用）。
  void attachFrameObserver() {
    if (_frameObserverAttached) return;
    _frameObserverAttached = true;
    SchedulerBinding.instance.addTimingsCallback(_onFrameTimings);
  }

  /// 订阅实时采样（监控页进入时调用）。
  void acquireLiveSampling({CacheSettingState? cacheSetting}) {
    attachFrameObserver();
    _activeSubscribers++;
    if (cacheSetting != null) {
      _applyCacheSettingMeta(cacheSetting);
    }
    _ensureTimerState();
    unawaited(sampleNow());
    if (_cacheSnapshot.measuredAt == null && !_cacheSnapshot.measuring) {
      unawaited(refreshCacheSizes(cacheSetting: cacheSetting));
    }
  }

  /// 释放实时采样订阅（监控页退出时调用）。
  void releaseLiveSampling() {
    if (_activeSubscribers > 0) {
      _activeSubscribers--;
    }
    _ensureTimerState();
  }

  /// 暂停或恢复周期采样。
  void setPaused(bool value) {
    if (paused.value == value) return;
    paused.value = value;
    _ensureTimerState();
    if (!value && _activeSubscribers > 0) {
      unawaited(sampleNow());
    }
  }

  void _ensureTimerState() {
    final shouldRun = _activeSubscribers > 0 && !paused.value;
    if (shouldRun) {
      _samplingTimer ??= Timer.periodic(
        const Duration(seconds: 1),
        (_) => unawaited(sampleNow()),
      );
    } else {
      _samplingTimer?.cancel();
      _samplingTimer = null;
    }
  }

  void _onFrameTimings(List<FrameTiming> timings) {
    if (timings.isEmpty) return;

    double batchTotalMs = 0;
    for (final timing in timings) {
      final buildMs = timing.buildDuration.inMicroseconds / 1000.0;
      final rasterMs = timing.rasterDuration.inMicroseconds / 1000.0;
      final totalMs = timing.totalSpan.inMicroseconds / 1000.0;

      _pushBounded(_buildMsWindow, buildMs, _maxFrameWindow);
      _pushBounded(_rasterMsWindow, rasterMs, _maxFrameWindow);
      _pushBounded(_totalMsWindow, totalMs, _maxFrameWindow);

      _totalSampledFrames++;
      if (totalMs > _jankThresholdMs) {
        _jankFrameCount++;
      }
      if (totalMs > _severeJankThresholdMs) {
        _severeJankCount++;
      }
      if (totalMs > _worstFrameMs) {
        _worstFrameMs = totalMs;
      }
      batchTotalMs += totalMs;
    }

    final avgBatchMs = batchTotalMs / timings.length;
    if (avgBatchMs > 0) {
      final instantFps = (1000.0 / avgBatchMs).clamp(1.0, 120.0);
      _recentFps = _recentFps == 0
          ? instantFps
          : (_recentFps * 0.7 + instantFps * 0.3);
    }
  }

  /// 记录一次 HTTP 请求的耗时与结果（由 WindHttp 调用）。
  void recordNetworkRequest({
    required String url,
    required String method,
    required int durationMs,
    int? statusCode,
    int transferredBytes = 0,
    bool isError = false,
  }) {
    final safeDuration = durationMs < 0 ? 0 : durationMs;
    _totalRequests++;
    if (isError) {
      _errorCount++;
    } else {
      _successCount++;
    }
    if (safeDuration >= _slowRequestThresholdMs) {
      _slowRequestCount++;
    }
    _lastLatencyMs = safeDuration.toDouble();
    if (transferredBytes > 0) {
      _totalTransferredBytes += transferredBytes;
    }

    _pushBounded(
      _networkLatencyWindow,
      safeDuration.toDouble(),
      _maxNetworkLatencyWindow,
    );
    _pushBounded(
      _networkChartHistory,
      safeDuration.toDouble(),
      _maxNetworkChartHistory,
    );

    if (isError || safeDuration >= _slowRequestThresholdMs) {
      final uri = Uri.tryParse(url);
      final host = uri != null && uri.host.isNotEmpty ? uri.host : url;
      final path = uri != null && uri.path.isNotEmpty ? uri.path : '/';
      _pushBounded(
        _networkAnomalies,
        NetworkAnomalyRecord(
          host: host,
          path: path,
          method: method.toUpperCase(),
          durationMs: safeDuration,
          isError: isError,
          statusCode: statusCode,
          timestamp: DateTime.now(),
        ),
        _maxAnomalyRecords,
      );
    }
  }

  /// 立即采样一次并刷新 [snapshot]。
  Future<void> sampleNow({CacheSettingState? cacheSetting}) async {
    if (_samplingInFlight) return;
    _samplingInFlight = true;
    try {
      if (cacheSetting != null) {
        _applyCacheSettingMeta(cacheSetting);
      }

      // 1. 进程 RSS
      int currentRss = 0;
      int maxRss = 0;
      if (!kIsWeb) {
        try {
          currentRss = ProcessInfo.currentRss;
          maxRss = ProcessInfo.maxRss;
        } catch (_) {
          // 忽略平台不支持情况
        }
      }
      if (currentRss > 0) {
        _pushBounded(
          _rssHistoryMb,
          currentRss / (1024 * 1024),
          _maxChartHistory,
        );
      }

      // 2. 帧率趋势点（每采样周期追加一点）
      final avgBuild = _average(_buildMsWindow);
      final avgRaster = _average(_rasterMsWindow);
      final avgTotal = _average(_totalMsWindow);
      final p95Total = _percentile(_totalMsWindow, 0.95);
      final effectiveFps = _recentFps > 0
          ? _recentFps
          : (avgTotal > 0 ? (1000.0 / avgTotal).clamp(1.0, 120.0) : 60.0);

      if (_totalSampledFrames > 0) {
        _pushBounded(_fpsHistory, effectiveFps, _maxChartHistory);
        _pushBounded(_frameTimeHistoryMs, avgTotal, _maxChartHistory);
      }

      // 3. Flutter 图片内存缓存
      final imageCache = PaintingBinding.instance.imageCache;

      // 4. Rust 内存跟踪器（若 Rust 尚未初始化或桥接不可用则静默降级）
      await _pollRustMemory();

      final frameSnapshot = FrameMetricsSnapshot(
        currentFps: _totalSampledFrames > 0 ? effectiveFps : 0,
        avgBuildMs: avgBuild,
        avgRasterMs: avgRaster,
        avgTotalMs: avgTotal,
        p95TotalMs: p95Total,
        worstFrameMs: _worstFrameMs,
        totalSampledFrames: _totalSampledFrames,
        jankFrameCount: _jankFrameCount,
        severeJankCount: _severeJankCount,
        fpsHistory: List<double>.unmodifiable(_fpsHistory),
        frameTimeHistoryMs: List<double>.unmodifiable(_frameTimeHistoryMs),
      );

      final memorySnapshot = MemoryMetricsSnapshot(
        processRssBytes: currentRss,
        maxRssBytes: maxRss,
        imageCacheCurrentBytes: imageCache.currentSizeBytes,
        imageCacheMaxBytes: imageCache.maximumSizeBytes,
        imageCacheCount: imageCache.currentSize,
        imageCacheMaxCount: imageCache.maximumSize,
        liveImageCount: imageCache.liveImageCount,
        pendingImageCount: imageCache.pendingImageCount,
        rustAvailable: _rustAvailable,
        rustAllocatedBytes: _rustAllocatedBytes,
        rustPeakBytes: _rustPeakBytes,
        rustAllocationCount: _rustAllocationCount,
        rustDeallocationCount: _rustDeallocationCount,
        rustTaggedAllocations: Map<String, int>.unmodifiable(
          _rustTaggedAllocations,
        ),
        rssHistoryMb: List<double>.unmodifiable(_rssHistoryMb),
      );

      final networkSnapshot = NetworkMetricsSnapshot(
        totalRequests: _totalRequests,
        successCount: _successCount,
        errorCount: _errorCount,
        slowRequestCount: _slowRequestCount,
        avgLatencyMs: _average(_networkLatencyWindow),
        p95LatencyMs: _percentile(_networkLatencyWindow, 0.95),
        lastLatencyMs: _lastLatencyMs,
        totalTransferredBytes: _totalTransferredBytes,
        recentLatenciesMs: List<double>.unmodifiable(_networkChartHistory),
        recentAnomalies: List<NetworkAnomalyRecord>.unmodifiable(
          _networkAnomalies.toList().reversed,
        ),
      );

      final analysis = PerformanceAnalyzer.analyze(
        frame: frameSnapshot,
        memory: memorySnapshot,
        cache: _cacheSnapshot,
        network: networkSnapshot,
        isMobilePlatform: _isMobilePlatform,
      );

      snapshot.value = PerformanceSnapshot(
        healthScore: analysis.healthScore,
        overallSeverity: analysis.overallSeverity,
        sampledAt: DateTime.now(),
        uptime: DateTime.now().difference(_startedAt),
        frame: frameSnapshot,
        memory: memorySnapshot,
        cache: _cacheSnapshot,
        network: networkSnapshot,
        diagnostics: analysis.diagnostics,
      );
    } finally {
      _samplingInFlight = false;
    }
  }

  Future<void> _pollRustMemory() async {
    try {
      final info = await rust_memory.getRustMemoryInfo();
      _rustAvailable = true;
      _rustAllocatedBytes = info.totalAllocated.toInt();
      _rustPeakBytes = info.peakAllocated.toInt();
      _rustAllocationCount = info.allocationCount.toInt();
      _rustDeallocationCount = info.deallocationCount.toInt();
      final tagged = <String, int>{};
      for (final entry in info.taggedAllocations) {
        tagged[entry.tag] = entry.size.toInt();
      }
      _rustTaggedAllocations = tagged;
    } catch (_) {
      _rustAvailable = false;
    }
  }

  void _applyCacheSettingMeta(CacheSettingState setting) {
    _cacheSnapshot = CacheMetricsSnapshot(
      sizes: _cacheSnapshot.sizes,
      cacheSizeLimitBytes: setting.cacheSizeLimit,
      readerImageLimitBytes: setting.readerImageProcessingSizeLimit,
      autoCleanCache: setting.autoCleanCache,
      autoCleanReaderImage: setting.autoCleanReaderImageProcessing,
      measuring: _cacheSnapshot.measuring,
      measuredAt: _cacheSnapshot.measuredAt,
    );
  }

  /// 重新扫描磁盘各分类缓存占用。
  Future<void> refreshCacheSizes({CacheSettingState? cacheSetting}) async {
    if (cacheSetting != null) {
      _applyCacheSettingMeta(cacheSetting);
    }
    _cacheSnapshot = CacheMetricsSnapshot(
      sizes: _cacheSnapshot.sizes,
      cacheSizeLimitBytes: _cacheSnapshot.cacheSizeLimitBytes,
      readerImageLimitBytes: _cacheSnapshot.readerImageLimitBytes,
      autoCleanCache: _cacheSnapshot.autoCleanCache,
      autoCleanReaderImage: _cacheSnapshot.autoCleanReaderImage,
      measuring: true,
      measuredAt: _cacheSnapshot.measuredAt,
    );
    await sampleNow();

    try {
      final sizes = await calculateCacheCategorySizes();
      _cacheSnapshot = CacheMetricsSnapshot(
        sizes: sizes,
        cacheSizeLimitBytes: _cacheSnapshot.cacheSizeLimitBytes,
        readerImageLimitBytes: _cacheSnapshot.readerImageLimitBytes,
        autoCleanCache: _cacheSnapshot.autoCleanCache,
        autoCleanReaderImage: _cacheSnapshot.autoCleanReaderImage,
        measuring: false,
        measuredAt: DateTime.now(),
      );
    } catch (_) {
      _cacheSnapshot = CacheMetricsSnapshot(
        sizes: _cacheSnapshot.sizes,
        cacheSizeLimitBytes: _cacheSnapshot.cacheSizeLimitBytes,
        readerImageLimitBytes: _cacheSnapshot.readerImageLimitBytes,
        autoCleanCache: _cacheSnapshot.autoCleanCache,
        autoCleanReaderImage: _cacheSnapshot.autoCleanReaderImage,
        measuring: false,
        measuredAt: _cacheSnapshot.measuredAt,
      );
    }
    await sampleNow();
  }

  /// 一键释放 Flutter 内存图片缓存。
  Future<int> clearMemoryImageCache() async {
    final imageCache = PaintingBinding.instance.imageCache;
    final freedBytes = imageCache.currentSizeBytes;
    imageCache.clear();
    imageCache.clearLiveImages();
    await sampleNow();
    return freedBytes;
  }

  /// 重置 Rust 内存统计计数器。
  Future<bool> resetRustStats() async {
    try {
      await rust_memory.resetRustMemoryStats();
      await sampleNow();
      return true;
    } catch (_) {
      return false;
    }
  }

  /// 重置本次会话的帧率与网络统计。
  Future<void> resetSessionMetrics() async {
    _buildMsWindow.clear();
    _rasterMsWindow.clear();
    _totalMsWindow.clear();
    _fpsHistory.clear();
    _frameTimeHistoryMs.clear();
    _totalSampledFrames = 0;
    _jankFrameCount = 0;
    _severeJankCount = 0;
    _worstFrameMs = 0;
    _recentFps = 0;

    _networkLatencyWindow.clear();
    _networkChartHistory.clear();
    _networkAnomalies.clear();
    _totalRequests = 0;
    _successCount = 0;
    _errorCount = 0;
    _slowRequestCount = 0;
    _lastLatencyMs = 0;
    _totalTransferredBytes = 0;

    await sampleNow();
  }

  /// 生成可一键复制的纯文本诊断报告。
  String buildDiagnosticReport({required bool isZh}) {
    final s = snapshot.value;
    final buf = StringBuffer();
    if (isZh) {
      buf.writeln('# Rossi 性能监控诊断报告');
      buf.writeln('采样时间: ${s.sampledAt.toIso8601String()}');
      buf.writeln('运行时长: ${_formatDuration(s.uptime)}');
      buf.writeln('健康评分: ${s.healthScore}/100 (${s.overallSeverity.name})');
      buf.writeln();
      buf.writeln('## 帧率与渲染');
      buf.writeln(
        '- FPS: ${s.frame.hasSamples ? s.frame.currentFps.toStringAsFixed(1) : 'N/A'} | '
        '平均帧耗时: ${s.frame.avgTotalMs.toStringAsFixed(1)} ms | '
        'P95: ${s.frame.p95TotalMs.toStringAsFixed(1)} ms | '
        '峰值: ${s.frame.worstFrameMs.toStringAsFixed(1)} ms',
      );
      buf.writeln(
        '- 掉帧率: ${(s.frame.jankRate * 100).toStringAsFixed(1)}% '
        '(${s.frame.jankFrameCount}/${s.frame.totalSampledFrames}, 严重 ${s.frame.severeJankCount})',
      );
      buf.writeln();
      buf.writeln('## 内存与缓存');
      buf.writeln(
        '- 进程 RSS: ${formatPerfBytes(s.memory.processRssBytes)} '
        '(峰值 ${formatPerfBytes(s.memory.maxRssBytes)})',
      );
      buf.writeln(
        '- Flutter 图片缓存: ${formatPerfBytes(s.memory.imageCacheCurrentBytes)} / '
        '${formatPerfBytes(s.memory.imageCacheMaxBytes)} '
        '(${s.memory.imageCacheCount}/${s.memory.imageCacheMaxCount})',
      );
      if (s.memory.rustAvailable) {
        buf.writeln(
          '- Rust 内存: ${formatPerfBytes(s.memory.rustAllocatedBytes)} '
          '(峰值 ${formatPerfBytes(s.memory.rustPeakBytes)})',
        );
      }
      buf.writeln(
        '- 磁盘缓存: ${formatPerfBytes(s.cache.sizes.totalBytes)} / '
        '${formatPerfBytes(s.cache.cacheSizeLimitBytes)}',
      );
      buf.writeln();
      buf.writeln('## 网络请求');
      buf.writeln(
        '- 总请求: ${s.network.totalRequests} | 成功: ${s.network.successCount} | '
        '失败: ${s.network.errorCount} | 慢请求: ${s.network.slowRequestCount}',
      );
      buf.writeln(
        '- 平均延迟: ${s.network.avgLatencyMs.toStringAsFixed(0)} ms | '
        'P95: ${s.network.p95LatencyMs.toStringAsFixed(0)} ms | '
        '传输量: ${formatPerfBytes(s.network.totalTransferredBytes)}',
      );
      buf.writeln();
      buf.writeln('## 诊断与优化建议');
      for (final d in s.diagnostics) {
        buf.writeln(
          '- [${d.severity.name.toUpperCase()}] ${d.titleZh} (${d.metricBadge})',
        );
        buf.writeln('  说明: ${d.descriptionZh}');
        buf.writeln('  建议: ${d.suggestionZh}');
      }
    } else {
      buf.writeln('# Rossi Performance Diagnostic Report');
      buf.writeln('Sampled at: ${s.sampledAt.toIso8601String()}');
      buf.writeln('Uptime: ${_formatDuration(s.uptime)}');
      buf.writeln(
        'Health Score: ${s.healthScore}/100 (${s.overallSeverity.name})',
      );
      buf.writeln();
      buf.writeln('## Frame & Rendering');
      buf.writeln(
        '- FPS: ${s.frame.hasSamples ? s.frame.currentFps.toStringAsFixed(1) : 'N/A'} | '
        'Avg: ${s.frame.avgTotalMs.toStringAsFixed(1)} ms | '
        'P95: ${s.frame.p95TotalMs.toStringAsFixed(1)} ms | '
        'Worst: ${s.frame.worstFrameMs.toStringAsFixed(1)} ms',
      );
      buf.writeln(
        '- Jank Rate: ${(s.frame.jankRate * 100).toStringAsFixed(1)}% '
        '(${s.frame.jankFrameCount}/${s.frame.totalSampledFrames}, severe ${s.frame.severeJankCount})',
      );
      buf.writeln();
      buf.writeln('## Memory & Cache');
      buf.writeln(
        '- Process RSS: ${formatPerfBytes(s.memory.processRssBytes)} '
        '(Peak ${formatPerfBytes(s.memory.maxRssBytes)})',
      );
      buf.writeln(
        '- Flutter ImageCache: ${formatPerfBytes(s.memory.imageCacheCurrentBytes)} / '
        '${formatPerfBytes(s.memory.imageCacheMaxBytes)} '
        '(${s.memory.imageCacheCount}/${s.memory.imageCacheMaxCount})',
      );
      if (s.memory.rustAvailable) {
        buf.writeln(
          '- Rust Memory: ${formatPerfBytes(s.memory.rustAllocatedBytes)} '
          '(Peak ${formatPerfBytes(s.memory.rustPeakBytes)})',
        );
      }
      buf.writeln(
        '- Disk Cache: ${formatPerfBytes(s.cache.sizes.totalBytes)} / '
        '${formatPerfBytes(s.cache.cacheSizeLimitBytes)}',
      );
      buf.writeln();
      buf.writeln('## Network');
      buf.writeln(
        '- Total: ${s.network.totalRequests} | OK: ${s.network.successCount} | '
        'Failed: ${s.network.errorCount} | Slow: ${s.network.slowRequestCount}',
      );
      buf.writeln(
        '- Avg Latency: ${s.network.avgLatencyMs.toStringAsFixed(0)} ms | '
        'P95: ${s.network.p95LatencyMs.toStringAsFixed(0)} ms | '
        'Transferred: ${formatPerfBytes(s.network.totalTransferredBytes)}',
      );
      buf.writeln();
      buf.writeln('## Diagnostics & Recommendations');
      for (final d in s.diagnostics) {
        buf.writeln(
          '- [${d.severity.name.toUpperCase()}] ${d.titleEn} (${d.metricBadge})',
        );
        buf.writeln('  Detail: ${d.descriptionEn}');
        buf.writeln('  Tip: ${d.suggestionEn}');
      }
    }
    return buf.toString();
  }

  static void _pushBounded<T>(ListQueue<T> queue, T item, int maxLength) {
    queue.addLast(item);
    while (queue.length > maxLength) {
      queue.removeFirst();
    }
  }

  static double _average(Iterable<double> values) {
    var count = 0;
    var sum = 0.0;
    for (final v in values) {
      sum += v;
      count++;
    }
    return count == 0 ? 0 : sum / count;
  }

  static double _percentile(Iterable<double> values, double p) {
    final sorted = values.toList()..sort();
    if (sorted.isEmpty) return 0;
    final idx = ((sorted.length - 1) * p).round().clamp(0, sorted.length - 1);
    return sorted[idx];
  }

  static String _formatDuration(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes.remainder(60);
    final s = d.inSeconds.remainder(60);
    if (h > 0) return '${h}h ${m}m ${s}s';
    if (m > 0) return '${m}m ${s}s';
    return '${s}s';
  }
}
