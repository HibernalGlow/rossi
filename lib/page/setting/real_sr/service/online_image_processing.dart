import 'dart:io';
import 'dart:ui' show Size;

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:zephyr/page/setting/real_sr/service/desktop_ncnn_model_config.dart';
import 'package:zephyr/page/setting/real_sr/service/image_denoise_settings.dart';
import 'package:zephyr/page/setting/real_sr/service/manga_colorizer.dart';
import 'package:zephyr/page/setting/real_sr/service/image_enhancement_file_cache.dart';
import 'package:zephyr/page/setting/real_sr/service/real_sr_book_scope.dart';
import 'package:zephyr/page/setting/real_sr/service/real_sr_settings.dart';
import 'package:zephyr/page/setting/real_sr/service/real_sr_super_resolution.dart';
import 'package:zephyr/page/setting/real_sr/service/super_resolution_policy_service.dart';
import 'package:zephyr/reader/enhancement_telemetry.dart';
import 'package:zephyr/reader/super_resolution_status.dart';
import 'package:zephyr/type/enum.dart';
import 'package:zephyr/util/storage/get_path.dart';
import 'package:zephyr/video/model/video_media_kind.dart' show isVideoName;

class _OnlineStatusNotifier extends ChangeNotifier {
  void notify() => notifyListeners();
}

/// 在线单页的超分/降噪实时状态快照（供顶栏超分状态芯片读取）。
@immutable
class OnlineImageEnhancementSnapshot {
  const OnlineImageEnhancementSnapshot({
    required this.phase,
    required this.upscaleEnabled,
    required this.denoiseEnabled,
    this.upscaleApplied = false,
    this.denoiseApplied = false,
    this.sourceSize,
    this.denoisedSize,
    this.enhancedSize,
    this.upscaleModelLabel,
    this.configuredUpscaleScale,
    this.denoiseModelLabel = 'RealPLKSR',
    this.denoiseScale = 1,
    this.thresholdLabel,
    this.skipReason,
    this.errorMessage,
  });

  final SuperResolutionPagePhase phase;
  final bool upscaleEnabled;
  final bool denoiseEnabled;
  final bool upscaleApplied;
  final bool denoiseApplied;
  final Size? sourceSize;
  final Size? denoisedSize;
  final Size? enhancedSize;
  final String? upscaleModelLabel;
  final int? configuredUpscaleScale;
  final String denoiseModelLabel;
  final int denoiseScale;
  final String? thresholdLabel;
  final String? skipReason;
  final String? errorMessage;
}

abstract final class OnlineImageProcessing {
  static final _cache = ImageEnhancementFileCache();
  static final _statusNotifier = _OnlineStatusNotifier();
  static ChangeNotifier get statusChanges => _statusNotifier;

  static const int _maxSnapshots = 128;
  static final Map<String, OnlineImageEnhancementSnapshot> _snapshots =
      <String, OnlineImageEnhancementSnapshot>{};

  static String _snapshotKey(String sourcePath, String? bookKey) =>
      '${bookKey ?? ''}|$sourcePath';

  static OnlineImageEnhancementSnapshot? statusFor(
    String? sourcePath, {
    String? bookKey,
  }) {
    if (sourcePath == null || sourcePath.isEmpty) return null;
    return _snapshots[_snapshotKey(sourcePath, bookKey)] ??
        _snapshots['|$sourcePath'];
  }

  static void _recordSnapshot(
    String sourcePath,
    String? bookKey,
    OnlineImageEnhancementSnapshot snapshot,
  ) {
    final key = _snapshotKey(sourcePath, bookKey);
    _snapshots.remove(key);
    _snapshots[key] = snapshot;
    while (_snapshots.length > _maxSnapshots) {
      _snapshots.remove(_snapshots.keys.first);
    }
    _statusNotifier.notify();
  }

  // 原图预览只影响显示，不能改变后台处理设置或覆盖保存的书级偏好。
  static final originalPreview = ValueNotifier<(String?, bool)>((null, false));
  static bool previewsOriginal(String? bookKey) =>
      originalPreview.value == (bookKey, true);
  static void setOriginalPreview(String? bookKey, bool value) {
    originalPreview.value = (bookKey, value);
  }

  static Future<String?> process(
    String sourcePath, {
    String? bookKey,
    bool forceUpscale = false,
  }) async {
    final trimmed = sourcePath.trim();
    if (trimmed.isEmpty) return null;
    final uri = Uri.tryParse(trimmed);
    if (uri != null &&
        (uri.scheme == 'http' ||
            uri.scheme == 'https' ||
            uri.queryParameters['venire_media'] == 'video' ||
            isVideoName(uri.path))) {
      return null;
    }
    if (isVideoName(trimmed) || !File(trimmed).existsSync()) {
      return null;
    }
    final denoise =
        supportsMImageOnnx && await ImageDenoiseSettings.enabledFor(bookKey);
    final colorJob = await MangaColorizer.active();
    final colorize = colorJob != null;
    final bookUpscaleEnabled = await RealSrBookScope.enabledFor(bookKey);
    final effectiveUpscaleEnabled = bookUpscaleEnabled || forceUpscale;
    var upscale = effectiveUpscaleEnabled;
    final descriptor = await loadActiveEnhancementDescriptor();
    final sourceSize = await RealSrSuperResolution.imageSizeOf(sourcePath);

    if (!denoise && !upscale && !colorize) {
      _recordSnapshot(
        sourcePath,
        bookKey,
        OnlineImageEnhancementSnapshot(
          phase: SuperResolutionPagePhase.disabled,
          upscaleEnabled: false,
          denoiseEnabled: false,
          sourceSize: sourceSize,
          upscaleModelLabel: descriptor.upscaleModelLabel,
          configuredUpscaleScale: descriptor.upscaleScale,
          denoiseModelLabel: descriptor.denoiseModelLabel,
          denoiseScale: descriptor.denoiseScale,
          thresholdLabel: descriptor.thresholdLabel,
        ),
      );
      return null;
    }

    final profile = hasSuperResolutionEngineChoice
        ? await RealSrSettings.loadProfile()
        : null;
    var tileSize = await RealSrSettings.loadTileSize();
    String? skipReason;
    if (upscale && !denoise && !forceUpscale) {
      final conditional = await RealSrSettings.loadConditionalEnabled();
      if (conditional) {
        final decision = await RealSrSuperResolution.decidePolicy(
          inputPath: sourcePath,
          knownSize: sourceSize,
          bookPath: bookKey ?? '',
          trigger: SuperResolutionPolicyTrigger.auto,
          autoUpscaleEnabled: true,
        );
        upscale = decision.shouldRun;
        tileSize = decision.tileSize ?? 0;
        if (!upscale) {
          skipReason = decision.conditionName != null
              ? '命中条件「${decision.conditionName}」'
              : decision.reason;
        }
      } else {
        upscale = await RealSrSuperResolution.shouldUpscale(
          sourcePath,
          knownSize: sourceSize,
        );
        if (!upscale) {
          skipReason = descriptor.thresholdLabel.isNotEmpty
              ? '原图已达阈值 ${descriptor.thresholdLabel}'
              : '原图已达分辨率阈值';
        }
      }
    }
    if (!denoise && !upscale && !colorize) {
      _recordSnapshot(
        sourcePath,
        bookKey,
        OnlineImageEnhancementSnapshot(
          phase: SuperResolutionPagePhase.skipped,
          upscaleEnabled: effectiveUpscaleEnabled,
          denoiseEnabled: false,
          sourceSize: sourceSize,
          upscaleModelLabel: descriptor.upscaleModelLabel,
          configuredUpscaleScale: descriptor.upscaleScale,
          denoiseModelLabel: descriptor.denoiseModelLabel,
          denoiseScale: descriptor.denoiseScale,
          thresholdLabel: descriptor.thresholdLabel,
          skipReason: skipReason,
        ),
      );
      return null;
    }

    _recordSnapshot(
      sourcePath,
      bookKey,
      OnlineImageEnhancementSnapshot(
        phase: SuperResolutionPagePhase.running,
        upscaleEnabled: effectiveUpscaleEnabled,
        denoiseEnabled: denoise,
        sourceSize: sourceSize,
        denoisedSize: denoise ? sourceSize : null,
        upscaleModelLabel: descriptor.upscaleModelLabel,
        configuredUpscaleScale: descriptor.upscaleScale,
        denoiseModelLabel: descriptor.denoiseModelLabel,
        denoiseScale: descriptor.denoiseScale,
        thresholdLabel: descriptor.thresholdLabel,
      ),
    );

    final denoiseOptions = await ImageDenoiseSettings.loadOptions();
    final pipelineKey = await ImageDenoiseSettings.cacheKey(
      denoise: denoise,
      options: denoiseOptions,
      upscale: upscale,
      upscaleKey: await RealSrSettings.loadCacheKey(),
    );
    final processingKey = colorize
        ? '${pipelineKey}_${colorJob.options.cacheKey}'
        : pipelineKey;
    final stages = <FileEnhancementStage>[
      if (denoise)
        (input, output) => RealSrSuperResolution.denoise(
          inputPath: input,
          outputPath: output,
          options: denoiseOptions,
        ),
      if (upscale)
        (input, output) async {
          if (Platform.isWindows || Platform.isLinux) {
            final variant = DesktopNcnnModelConfig.variantFor(
              mode: await RealSrSettings.loadDesktopNcnnMode(),
              noise: await RealSrSettings.loadDesktopNcnnNoise(),
            );
            return RealSrSuperResolution.upscale(
              inputPath: input,
              outputPath: output,
              engineProfile: profile,
              executable: variant.displayName,
              modelDir: variant.modelDir,
              scale: variant.scale,
              noiseLevel: RealSrNoiseLevel.values.firstWhere(
                (v) => v.value == variant.noise,
                orElse: () => RealSrNoiseLevel.conservative,
              ),
              tileSize: tileSize,
            );
          }
          return RealSrSuperResolution.upscale(
            inputPath: input,
            outputPath: output,
            engineProfile: profile,
            noiseLevel: await RealSrSettings.loadNoiseLevel(),
            tileSize: tileSize,
          );
        },
      if (colorJob != null)
        (input, output) async =>
            await colorJob.run(input, output) == MangaColorResult.applied,
    ];
    try {
      final resultPath = await _cache.process(
        sourcePath: sourcePath,
        cacheDirectory: Directory(
          p.join(await getCachePath(), 'reader_image_processing'),
        ),
        pipelineKey: '${processingKey}_policyTile$tileSize',
        stages: stages,
      );
      if (resultPath == null) {
        _recordSnapshot(
          sourcePath,
          bookKey,
          OnlineImageEnhancementSnapshot(
            phase: SuperResolutionPagePhase.failed,
            upscaleEnabled: effectiveUpscaleEnabled,
            denoiseEnabled: denoise,
            sourceSize: sourceSize,
            upscaleModelLabel: descriptor.upscaleModelLabel,
            configuredUpscaleScale: descriptor.upscaleScale,
            denoiseModelLabel: descriptor.denoiseModelLabel,
            denoiseScale: descriptor.denoiseScale,
            thresholdLabel: descriptor.thresholdLabel,
            errorMessage: '未产出处理结果',
          ),
        );
        return null;
      }
      final enhancedSize = await RealSrSuperResolution.imageSizeOf(resultPath);
      _recordSnapshot(
        sourcePath,
        bookKey,
        OnlineImageEnhancementSnapshot(
          phase: SuperResolutionPagePhase.applied,
          upscaleEnabled: effectiveUpscaleEnabled,
          denoiseEnabled: denoise,
          upscaleApplied: upscale,
          denoiseApplied: denoise,
          sourceSize: sourceSize,
          denoisedSize: denoise ? sourceSize : null,
          enhancedSize: enhancedSize ?? sourceSize,
          upscaleModelLabel: descriptor.upscaleModelLabel,
          configuredUpscaleScale: descriptor.upscaleScale,
          denoiseModelLabel: descriptor.denoiseModelLabel,
          denoiseScale: descriptor.denoiseScale,
          thresholdLabel: descriptor.thresholdLabel,
        ),
      );
      return resultPath;
    } catch (e) {
      _recordSnapshot(
        sourcePath,
        bookKey,
        OnlineImageEnhancementSnapshot(
          phase: SuperResolutionPagePhase.failed,
          upscaleEnabled: effectiveUpscaleEnabled,
          denoiseEnabled: denoise,
          sourceSize: sourceSize,
          upscaleModelLabel: descriptor.upscaleModelLabel,
          configuredUpscaleScale: descriptor.upscaleScale,
          denoiseModelLabel: descriptor.denoiseModelLabel,
          denoiseScale: descriptor.denoiseScale,
          thresholdLabel: descriptor.thresholdLabel,
          errorMessage: '$e',
        ),
      );
      rethrow;
    }
  }
}
