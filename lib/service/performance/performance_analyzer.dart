import 'package:zephyr/service/performance/performance_metrics.dart';

/// 性能健康评分与预警/优化建议诊断引擎（纯函数，便于单元测试）。
abstract final class PerformanceAnalyzer {
  static const int _mb = 1024 * 1024;

  /// 根据当前各项指标生成健康分（0-100）、总体等级与有序诊断建议列表。
  static ({
    int healthScore,
    PerformanceSeverity overallSeverity,
    List<PerformanceDiagnosticItem> diagnostics,
  })
  analyze({
    required FrameMetricsSnapshot frame,
    required MemoryMetricsSnapshot memory,
    required CacheMetricsSnapshot cache,
    required NetworkMetricsSnapshot network,
    required bool isMobilePlatform,
  }) {
    final items = <PerformanceDiagnosticItem>[];
    var score = 100;

    // 1. 帧率与渲染耗时诊断
    if (frame.totalSampledFrames >= 10) {
      if ((frame.currentFps > 0 && frame.currentFps < 35) ||
          frame.jankRate >= 0.25 ||
          frame.p95TotalMs >= 33.3) {
        score -= 28;
        items.add(
          PerformanceDiagnosticItem(
            id: 'frame.critical_jank',
            severity: PerformanceSeverity.critical,
            category: PerformanceCategory.frame,
            metricBadge:
                '${frame.currentFps.toStringAsFixed(0)} FPS · P95 ${frame.p95TotalMs.toStringAsFixed(1)}ms',
            titleZh: '界面渲染存在明显掉帧',
            titleEn: 'Severe frame drops detected',
            descriptionZh:
                '近期掉帧率 ${(frame.jankRate * 100).toStringAsFixed(1)}%，P95 帧耗时 ${frame.p95TotalMs.toStringAsFixed(1)} ms（严重卡顿 ${frame.severeJankCount} 帧）。',
            descriptionEn:
                'Recent jank rate is ${(frame.jankRate * 100).toStringAsFixed(1)}% with P95 frame time ${frame.p95TotalMs.toStringAsFixed(1)} ms (${frame.severeJankCount} severe jank frames).',
            suggestionZh: '建议降低图片超分并发数、适当减少阅读器预加载页数，或关闭部分高开销视觉特效（如液态玻璃与翻页动画）。',
            suggestionEn: 'Lower super-resolution concurrency, reduce reader preload count, or disable heavy visual effects such as liquid glass and page animations.',
            quickAction: PerformanceQuickAction.resetSessionMetrics,
          ),
        );
      } else if ((frame.currentFps > 0 && frame.currentFps < 50) ||
          frame.jankRate >= 0.10 ||
          frame.p95TotalMs >= 20.0) {
        score -= 14;
        items.add(
          PerformanceDiagnosticItem(
            id: 'frame.moderate_jank',
            severity: PerformanceSeverity.warning,
            category: PerformanceCategory.frame,
            metricBadge:
                '${frame.currentFps.toStringAsFixed(0)} FPS · 掉帧 ${(frame.jankRate * 100).toStringAsFixed(0)}%',
            titleZh: '渲染偶发卡顿',
            titleEn: 'Occasional frame jank',
            descriptionZh:
                '当前平均帧耗时 ${frame.avgTotalMs.toStringAsFixed(1)} ms（构建 ${frame.avgBuildMs.toStringAsFixed(1)} ms / 光栅 ${frame.avgRasterMs.toStringAsFixed(1)} ms），超出 16.6 ms 预算占比 ${(frame.jankRate * 100).toStringAsFixed(1)}%。',
            descriptionEn:
                'Average frame time is ${frame.avgTotalMs.toStringAsFixed(1)} ms (build ${frame.avgBuildMs.toStringAsFixed(1)} ms / raster ${frame.avgRasterMs.toStringAsFixed(1)} ms), with ${(frame.jankRate * 100).toStringAsFixed(1)}% over the 16.6 ms budget.',
            suggestionZh: '快速滚动长列表或同时解码高分辨率漫画页时易出现此现象；可减少预加载张数或在低功耗场景关闭自动超分。',
            suggestionEn: 'Often triggered during fast scrolling or high-resolution decoding; consider lowering preload count or pausing auto-upscaling.',
          ),
        );
      }
    }

    // 2. 进程常驻内存（RSS）诊断
    final rssWarnBytes = (isMobilePlatform ? 550 : 900) * _mb;
    final rssCriticalBytes = (isMobilePlatform ? 900 : 1500) * _mb;
    if (memory.processRssBytes >= rssCriticalBytes) {
      score -= 26;
      items.add(
        PerformanceDiagnosticItem(
          id: 'memory.rss_critical',
          severity: PerformanceSeverity.critical,
          category: PerformanceCategory.memory,
          metricBadge: formatPerfBytes(memory.processRssBytes),
          titleZh: '应用进程内存占用过高',
          titleEn: 'High process memory usage',
          descriptionZh:
              '当前进程常驻内存（RSS）已达 ${formatPerfBytes(memory.processRssBytes)}（峰值 ${formatPerfBytes(memory.maxRssBytes)}），存在系统回收或 OOM 风险。',
          descriptionEn:
              'Resident memory (RSS) reached ${formatPerfBytes(memory.processRssBytes)} (peak ${formatPerfBytes(memory.maxRssBytes)}), risking OS termination or OOM.',
          suggestionZh: '建议立即释放内存图片缓存，并在设置中开启「工作台盖住首页时休眠」以减少后台页面驻留内存。',
          suggestionEn: 'Clear the in-memory image cache now, and enable "Sleep home pages while workspace is open" to cut background memory retention.',
          quickAction: PerformanceQuickAction.clearImageCache,
        ),
      );
    } else if (memory.processRssBytes >= rssWarnBytes) {
      score -= 12;
      items.add(
        PerformanceDiagnosticItem(
          id: 'memory.rss_warning',
          severity: PerformanceSeverity.warning,
          category: PerformanceCategory.memory,
          metricBadge: formatPerfBytes(memory.processRssBytes),
          titleZh: '进程内存占用偏高',
          titleEn: 'Elevated process memory usage',
          descriptionZh:
              '当前进程 RSS 为 ${formatPerfBytes(memory.processRssBytes)}（峰值 ${formatPerfBytes(memory.maxRssBytes)}），长时间阅读高清大图或启用 AI 超分/OCR 时会持续抬升。',
          descriptionEn:
              'Process RSS is ${formatPerfBytes(memory.processRssBytes)} (peak ${formatPerfBytes(memory.maxRssBytes)}), which grows during high-res reading or AI upscaling/OCR.',
          suggestionZh: '可按需点击下方释放图片缓存，或在超分设置中调小分块大小（Tile Size）降低峰值占用。',
          suggestionEn: 'Release the in-memory image cache if needed, or reduce Tile Size in super-resolution settings to lower peak usage.',
          quickAction: PerformanceQuickAction.clearImageCache,
        ),
      );
    }

    // 3. Flutter 图片内存缓存诊断
    if (memory.imageCacheMaxBytes > 0 && memory.imageCacheBytesRatio >= 0.85) {
      score -= 10;
      items.add(
        PerformanceDiagnosticItem(
          id: 'image_cache.high_usage',
          severity: PerformanceSeverity.warning,
          category: PerformanceCategory.imageCache,
          metricBadge:
              '${(memory.imageCacheBytesRatio * 100).toStringAsFixed(0)}%',
          titleZh: '内存图片缓存接近上限',
          titleEn: 'In-memory image cache nearly full',
          descriptionZh:
              '已用 ${formatPerfBytes(memory.imageCacheCurrentBytes)} / ${formatPerfBytes(memory.imageCacheMaxBytes)}（${memory.imageCacheCount} / ${memory.imageCacheMaxCount} 项，解码中 ${memory.pendingImageCount} 项）。',
          descriptionEn:
              'Using ${formatPerfBytes(memory.imageCacheCurrentBytes)} / ${formatPerfBytes(memory.imageCacheMaxBytes)} (${memory.imageCacheCount} / ${memory.imageCacheMaxCount} entries, ${memory.pendingImageCount} pending).',
          suggestionZh: '缓存满载后会频繁驱逐旧位图并触发重复解码；若当前不在阅读，可一键释放图片缓存。',
          suggestionEn: 'A full cache evicts decoded bitmaps frequently and causes re-decoding; clear it if you are not actively reading.',
          quickAction: PerformanceQuickAction.clearImageCache,
        ),
      );
    } else if (memory.pendingImageCount >= 12) {
      score -= 6;
      items.add(
        PerformanceDiagnosticItem(
          id: 'image_cache.pending_backlog',
          severity: PerformanceSeverity.info,
          category: PerformanceCategory.imageCache,
          metricBadge: '${memory.pendingImageCount} pending',
          titleZh: '待解码图片队列较长',
          titleEn: 'High pending image decode queue',
          descriptionZh:
              '当前有 ${memory.pendingImageCount} 张图片正在等待解码或上屏，可能短暂影响滚动流畅度。',
          descriptionEn:
              '${memory.pendingImageCount} images are currently queued for decoding, which can briefly affect scroll smoothness.',
          suggestionZh: '建议适当降低阅读预加载数量或等待当前列表加载完成。',
          suggestionEn: 'Consider lowering the reader preload count or letting the current list settle.',
        ),
      );
    }

    // 4. Rust 原生侧内存追踪诊断
    if (memory.rustAvailable && memory.rustAllocatedBytes >= 256 * _mb) {
      score -= 12;
      items.add(
        PerformanceDiagnosticItem(
          id: 'rust.memory_high',
          severity: PerformanceSeverity.warning,
          category: PerformanceCategory.rustMemory,
          metricBadge: formatPerfBytes(memory.rustAllocatedBytes),
          titleZh: 'Rust 核心层内存分配较高',
          titleEn: 'High Rust core memory allocation',
          descriptionZh:
              'Rust 跟踪器当前记录分配 ${formatPerfBytes(memory.rustAllocatedBytes)}（峰值 ${formatPerfBytes(memory.rustPeakBytes)}），多来自归档解压或图像处理缓冲。',
          descriptionEn:
              'Rust tracker reports ${formatPerfBytes(memory.rustAllocatedBytes)} allocated (peak ${formatPerfBytes(memory.rustPeakBytes)}), typically from archive extraction or image buffers.',
          suggestionZh: '若已关闭大归档漫画但占用仍高，可重置 Rust 统计并观察是否存在持续增长。',
          suggestionEn: 'If large archives are closed but usage stays high, reset Rust stats and watch for sustained growth.',
          quickAction: PerformanceQuickAction.resetRustMemoryStats,
        ),
      );
    }

    // 5. 磁盘缓存容量诊断
    if (cache.measuredAt != null && cache.cacheSizeLimitBytes > 0) {
      if (cache.totalUsageRatio >= 1.0) {
        score -= 16;
        items.add(
          PerformanceDiagnosticItem(
            id: 'disk_cache.exceeded',
            severity: PerformanceSeverity.warning,
            category: PerformanceCategory.diskCache,
            metricBadge:
                '${(cache.totalUsageRatio * 100).toStringAsFixed(0)}% (${formatPerfBytes(cache.sizes.totalBytes)})',
            titleZh: '磁盘缓存已超出设定上限',
            titleEn: 'Disk cache exceeded configured limit',
            descriptionZh:
                '当前磁盘缓存 ${formatPerfBytes(cache.sizes.totalBytes)}，已超出上限 ${formatPerfBytes(cache.cacheSizeLimitBytes)}。',
            descriptionEn:
                'Disk cache is ${formatPerfBytes(cache.sizes.totalBytes)}, exceeding the ${formatPerfBytes(cache.cacheSizeLimitBytes)} limit.',
            suggestionZh: '建议前往「缓存设置」清理过期漫画页或超分缓存，并开启「启动时自动检查与清理」。',
            suggestionEn: 'Open Cache Settings to clear expired pages or upscale outputs, and enable auto-clean on startup.',
            quickAction: PerformanceQuickAction.openCacheSettings,
          ),
        );
      } else if (cache.totalUsageRatio >= 0.85) {
        score -= 8;
        items.add(
          PerformanceDiagnosticItem(
            id: 'disk_cache.near_limit',
            severity: PerformanceSeverity.info,
            category: PerformanceCategory.diskCache,
            metricBadge: '${(cache.totalUsageRatio * 100).toStringAsFixed(0)}%',
            titleZh: '磁盘缓存接近容量上限',
            titleEn: 'Disk cache approaching limit',
            descriptionZh:
                '当前已占用 ${formatPerfBytes(cache.sizes.totalBytes)} / ${formatPerfBytes(cache.cacheSizeLimitBytes)}。',
            descriptionEn:
                'Using ${formatPerfBytes(cache.sizes.totalBytes)} of ${formatPerfBytes(cache.cacheSizeLimitBytes)}.',
            suggestionZh: '可按需清理超分/降噪产物或调整缓存容量上限。',
            suggestionEn: 'Clear upscale/denoise outputs or adjust the cache size limit in Cache Settings.',
            quickAction: PerformanceQuickAction.openCacheSettings,
          ),
        );
      }

      if (cache.sizes.readerImageProcessingBytes >= 512 * _mb &&
          !cache.autoCleanReaderImage) {
        score -= 4;
        items.add(
          PerformanceDiagnosticItem(
            id: 'disk_cache.rip_no_autoclean',
            severity: PerformanceSeverity.info,
            category: PerformanceCategory.diskCache,
            metricBadge: formatPerfBytes(
              cache.sizes.readerImageProcessingBytes,
            ),
            titleZh: '图片处理缓存较大且未开启自动清理',
            titleEn: 'Large image processing cache without auto-clean',
            descriptionZh:
                '超分与降噪产物已占 ${formatPerfBytes(cache.sizes.readerImageProcessingBytes)}，长期累积会快速消耗磁盘空间。',
            descriptionEn:
                'Upscale and denoise outputs occupy ${formatPerfBytes(cache.sizes.readerImageProcessingBytes)} and will grow over time.',
            suggestionZh: '建议在「缓存设置」中开启图片处理缓存自动清理并设置保留天数。',
            suggestionEn: 'Enable image-processing auto-clean with a retention period in Cache Settings.',
            quickAction: PerformanceQuickAction.openCacheSettings,
          ),
        );
      }
    }

    // 6. 网络请求与图源延迟诊断
    if (network.totalRequests >= 5 && network.errorRate >= 0.30) {
      score -= 18;
      items.add(
        PerformanceDiagnosticItem(
          id: 'network.high_error_rate',
          severity: PerformanceSeverity.critical,
          category: PerformanceCategory.network,
          metricBadge: '失败 ${(network.errorRate * 100).toStringAsFixed(0)}%',
          titleZh: '图源网络请求失败率偏高',
          titleEn: 'High network request failure rate',
          descriptionZh:
              '本次运行共统计 ${network.totalRequests} 次请求，其中失败 ${network.errorCount} 次（${(network.errorRate * 100).toStringAsFixed(1)}%）。',
          descriptionEn:
              '${network.errorCount} of ${network.totalRequests} requests failed (${(network.errorRate * 100).toStringAsFixed(1)}%).',
          suggestionZh: '建议检查「内容与网络」中的代理、DoH 端点与内网拦截配置，或在下载设置中调低并发与增加延时。',
          suggestionEn: 'Check proxy, DoH endpoints, and private-network blocking in Content & Network, or lower download concurrency.',
        ),
      );
    } else if (network.totalRequests >= 3 &&
        (network.avgLatencyMs >= 2000 || network.p95LatencyMs >= 4000)) {
      score -= 10;
      items.add(
        PerformanceDiagnosticItem(
          id: 'network.high_latency',
          severity: PerformanceSeverity.warning,
          category: PerformanceCategory.network,
          metricBadge: '均 ${network.avgLatencyMs.toStringAsFixed(0)}ms',
          titleZh: '网络平均响应偏慢',
          titleEn: 'Slow network response times',
          descriptionZh:
              '平均延迟 ${network.avgLatencyMs.toStringAsFixed(0)} ms，P95 延迟 ${network.p95LatencyMs.toStringAsFixed(0)} ms（慢请求 ${network.slowRequestCount} 次）。',
          descriptionEn:
              'Average latency is ${network.avgLatencyMs.toStringAsFixed(0)} ms with P95 at ${network.p95LatencyMs.toStringAsFixed(0)} ms (${network.slowRequestCount} slow requests).',
          suggestionZh: '建议排查当前代理节点延迟或切换更快的 DoH 解析端点。',
          suggestionEn:
              'Check proxy node latency or switch to a faster DoH endpoint.',
        ),
      );
    }

    final clampedScore = score.clamp(0, 100);

    // 排序：严重预警 -> 预警 -> 建议 -> 正常
    items.sort((a, b) => b.severity.index.compareTo(a.severity.index));

    PerformanceSeverity overall;
    if (items.any((e) => e.severity == PerformanceSeverity.critical) ||
        clampedScore < 60) {
      overall = PerformanceSeverity.critical;
    } else if (items.any((e) => e.severity == PerformanceSeverity.warning) ||
        clampedScore < 80) {
      overall = PerformanceSeverity.warning;
    } else if (items.any((e) => e.severity == PerformanceSeverity.info) ||
        clampedScore < 92) {
      overall = PerformanceSeverity.info;
    } else {
      overall = PerformanceSeverity.healthy;
    }

    if (items.isEmpty) {
      items.add(
        const PerformanceDiagnosticItem(
          id: 'system.healthy',
          severity: PerformanceSeverity.healthy,
          category: PerformanceCategory.frame,
          metricBadge: 'OK',
          titleZh: '当前整体运行健康',
          titleEn: 'Everything is running smoothly',
          descriptionZh: '帧率、内存占用、缓存比例与网络响应均处于正常区间，未发现明显性能瓶颈。',
          descriptionEn: 'Frame rate, memory usage, cache ratio, and network latency are all within healthy thresholds.',
          suggestionZh: '继续保持当前配置即可；阅读高分辨率图集或开启 AI 超分时可随时回到此处观察波动。',
          suggestionEn: 'Your current configuration is well balanced. Revisit anytime while reading high-res comics or running AI upscaling.',
        ),
      );
    }

    return (
      healthScore: clampedScore,
      overallSeverity: overall,
      diagnostics: List<PerformanceDiagnosticItem>.unmodifiable(items),
    );
  }
}
