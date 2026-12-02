import 'package:flutter_test/flutter_test.dart';
import 'package:zephyr/service/performance/performance_analyzer.dart';
import 'package:zephyr/service/performance/performance_metrics.dart';
import 'package:zephyr/service/performance/performance_monitor_service.dart';
import 'package:zephyr/util/storage/manage_cache.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('PerformanceAnalyzer', () {
    test('returns healthy 100 score when all metrics are within budget', () {
      final result = PerformanceAnalyzer.analyze(
        frame: const FrameMetricsSnapshot(
          currentFps: 60,
          avgBuildMs: 4.2,
          avgRasterMs: 5.1,
          avgTotalMs: 9.3,
          p95TotalMs: 13.8,
          worstFrameMs: 15.9,
          totalSampledFrames: 120,
          jankFrameCount: 2,
          severeJankCount: 0,
          fpsHistory: [60, 60],
          frameTimeHistoryMs: [9.3, 9.1],
        ),
        memory: const MemoryMetricsSnapshot(
          processRssBytes: 240 * 1024 * 1024,
          maxRssBytes: 280 * 1024 * 1024,
          imageCacheCurrentBytes: 40 * 1024 * 1024,
          imageCacheMaxBytes: 100 * 1024 * 1024,
          imageCacheCount: 45,
          imageCacheMaxCount: 200,
          liveImageCount: 10,
          pendingImageCount: 0,
          rustAvailable: true,
          rustAllocatedBytes: 32 * 1024 * 1024,
          rustPeakBytes: 64 * 1024 * 1024,
          rustAllocationCount: 100,
          rustDeallocationCount: 95,
          rustTaggedAllocations: {'decode': 16 * 1024 * 1024},
          rssHistoryMb: [240],
        ),
        cache: CacheMetricsSnapshot(
          sizes: const CacheCategorySizes(
            totalBytes: 200 * 1024 * 1024,
            readerImageProcessingBytes: 80 * 1024 * 1024,
            comicPagesBytes: 100 * 1024 * 1024,
            mimageCatalogBytes: 20 * 1024 * 1024,
            videoPostersBytes: 0,
            otherBytes: 0,
          ),
          cacheSizeLimitBytes: 1024 * 1024 * 1024,
          readerImageLimitBytes: 2 * 1024 * 1024 * 1024,
          autoCleanCache: true,
          autoCleanReaderImage: true,
          measuring: false,
          measuredAt: DateTime(2026, 11, 28),
        ),
        network: const NetworkMetricsSnapshot(
          totalRequests: 20,
          successCount: 20,
          errorCount: 0,
          slowRequestCount: 0,
          avgLatencyMs: 220,
          p95LatencyMs: 480,
          lastLatencyMs: 180,
          totalTransferredBytes: 4 * 1024 * 1024,
          recentLatenciesMs: [200, 220],
          recentAnomalies: [],
        ),
        isMobilePlatform: false,
      );

      expect(result.healthScore, 100);
      expect(result.overallSeverity, PerformanceSeverity.healthy);
      expect(result.diagnostics, hasLength(1));
      expect(result.diagnostics.first.id, 'system.healthy');
    });

    test(
      'flags critical alerts for severe jank, high RSS, and network errors',
      () {
        final result = PerformanceAnalyzer.analyze(
          frame: const FrameMetricsSnapshot(
            currentFps: 28,
            avgBuildMs: 18,
            avgRasterMs: 20,
            avgTotalMs: 38,
            p95TotalMs: 45,
            worstFrameMs: 80,
            totalSampledFrames: 60,
            jankFrameCount: 30,
            severeJankCount: 15,
            fpsHistory: [28],
            frameTimeHistoryMs: [38],
          ),
          memory: const MemoryMetricsSnapshot(
            processRssBytes: 1600 * 1024 * 1024,
            maxRssBytes: 1700 * 1024 * 1024,
            imageCacheCurrentBytes: 95 * 1024 * 1024,
            imageCacheMaxBytes: 100 * 1024 * 1024,
            imageCacheCount: 190,
            imageCacheMaxCount: 200,
            liveImageCount: 20,
            pendingImageCount: 4,
            rustAvailable: true,
            rustAllocatedBytes: 300 * 1024 * 1024,
            rustPeakBytes: 320 * 1024 * 1024,
            rustAllocationCount: 500,
            rustDeallocationCount: 400,
            rustTaggedAllocations: {},
            rssHistoryMb: [1600],
          ),
          cache: CacheMetricsSnapshot(
            sizes: const CacheCategorySizes(
              totalBytes: 1200 * 1024 * 1024,
              readerImageProcessingBytes: 700 * 1024 * 1024,
              comicPagesBytes: 500 * 1024 * 1024,
              mimageCatalogBytes: 0,
              videoPostersBytes: 0,
              otherBytes: 0,
            ),
            cacheSizeLimitBytes: 1024 * 1024 * 1024,
            readerImageLimitBytes: 2 * 1024 * 1024 * 1024,
            autoCleanCache: true,
            autoCleanReaderImage: false,
            measuring: false,
            measuredAt: DateTime(2026, 11, 28),
          ),
          network: const NetworkMetricsSnapshot(
            totalRequests: 10,
            successCount: 5,
            errorCount: 5,
            slowRequestCount: 3,
            avgLatencyMs: 2500,
            p95LatencyMs: 4200,
            lastLatencyMs: 3000,
            totalTransferredBytes: 1024 * 1024,
            recentLatenciesMs: [2500],
            recentAnomalies: [],
          ),
          isMobilePlatform: false,
        );

        expect(result.overallSeverity, PerformanceSeverity.critical);
        expect(result.healthScore, lessThan(40));
        final ids = result.diagnostics.map((d) => d.id).toList();
        expect(ids, contains('frame.critical_jank'));
        expect(ids, contains('memory.rss_critical'));
        expect(ids, contains('image_cache.high_usage'));
        expect(ids, contains('rust.memory_high'));
        expect(ids, contains('disk_cache.exceeded'));
        expect(ids, contains('network.high_error_rate'));
        // 严重等级排序优先
        expect(result.diagnostics.first.severity, PerformanceSeverity.critical);
      },
    );
  });

  group('PerformanceMonitorService', () {
    test('records network metrics and builds diagnostic report', () async {
      final service = PerformanceMonitorService.instance;
      await service.resetSessionMetrics();
      service.recordNetworkRequest(
        url: 'https://example.com/api/comics',
        method: 'GET',
        durationMs: 2450,
        statusCode: 502,
        transferredBytes: 4096,
        isError: true,
      );
      await service.sampleNow();

      final snap = service.snapshot.value;
      expect(snap.network.totalRequests, 1);
      expect(snap.network.errorCount, 1);
      expect(snap.network.slowRequestCount, 1);
      expect(snap.network.recentAnomalies, hasLength(1));
      expect(snap.network.recentAnomalies.first.host, 'example.com');

      final report = service.buildDiagnosticReport(isZh: true);
      expect(report, contains('Rossi 性能监控诊断报告'));
      expect(report, contains('健康评分'));
    });
  });
}
