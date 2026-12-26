import 'dart:io';
import 'dart:ui' show Size;

import 'package:flutter/foundation.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/page/setting/real_sr/service/android_sr_engine.dart';
import 'package:zephyr/page/setting/real_sr/service/real_sr_settings.dart';
import 'package:zephyr/reader/super_resolution_status.dart';

/// 当前生效的超分与降噪配置摘要（供顶栏状态芯片与详情浮层展示）。
@immutable
class EnhancementModelDescriptor {
  const EnhancementModelDescriptor({
    required this.upscaleModelLabel,
    required this.upscaleScale,
    this.engineLabel = '',
    this.denoiseModelLabel = 'RealPLKSR',
    this.denoiseScale = 1,
    this.thresholdLabel = '',
  });

  final String upscaleModelLabel;
  final int upscaleScale;
  final String engineLabel;
  final String denoiseModelLabel;
  final int denoiseScale;
  final String thresholdLabel;

  static const fallback = EnhancementModelDescriptor(
    upscaleModelLabel: 'Real-CUGAN',
    upscaleScale: 4,
  );
}

/// 顶栏超分状态芯片与详情浮层的统一视图快照（本地 GPU 与在线图源共用）。
@immutable
class ReaderEnhancementTelemetry {
  const ReaderEnhancementTelemetry({
    required this.phase,
    required this.upscaleEnabled,
    required this.denoiseEnabled,
    this.originalPreview = false,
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
    this.isOnline = false,
    this.forceUpscale = false,
  });

  final SuperResolutionPagePhase phase;
  final bool upscaleEnabled;
  final bool denoiseEnabled;
  final bool originalPreview;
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
  final bool isOnline;
  final bool forceUpscale;

  /// 当前画面是否真正处于已增强状态（已超分或已降噪且未切到原图对比）。
  bool get isEnhancedActive =>
      !originalPreview &&
      (phase == SuperResolutionPagePhase.applied ||
          phase == SuperResolutionPagePhase.ready);

  /// 当前画面是否实际已超分生效。
  bool get isUpscaledActive =>
      isEnhancedActive &&
      (upscaleApplied || (upscaleEnabled && !denoiseEnabled));

  /// 当前画面是否实际已降噪生效。
  bool get isDenoisedActive =>
      isEnhancedActive && (denoiseApplied || denoiseEnabled);

  bool get isBusy => superResolutionPhaseIsBusy(phase);
  bool get isFailed => phase == SuperResolutionPagePhase.failed;
  bool get isSkipped => phase == SuperResolutionPagePhase.skipped;
  bool get isUnsupported => phase == SuperResolutionPagePhase.unsupported;
  bool get anyEnabled => upscaleEnabled || denoiseEnabled || forceUpscale;

  /// 计算实际超分倍数；若尺寸未知则回退到模型配置倍数。
  double? get effectiveUpscaleScale {
    if (sourceSize != null &&
        enhancedSize != null &&
        sourceSize!.width > 0 &&
        enhancedSize!.width > sourceSize!.width + 1) {
      return enhancedSize!.width / sourceSize!.width;
    }
    if (configuredUpscaleScale != null && configuredUpscaleScale! > 0) {
      return configuredUpscaleScale!.toDouble();
    }
    return null;
  }

  /// 降噪后分辨率：RealPLKSR 为 1× 降噪，尺寸与原图一致。
  Size? get effectiveDenoisedSize {
    if (!denoiseEnabled && !denoiseApplied) return null;
    return denoisedSize ?? sourceSize;
  }

  /// 顶栏芯片简短状态文案（清晰区分「已超分」与「未超分」）。
  String get compactStatusLabel {
    if (originalPreview) return '原图';
    return switch (phase) {
      SuperResolutionPagePhase.applied || SuperResolutionPagePhase.ready =>
        denoiseApplied && !upscaleApplied && !upscaleEnabled ? '已降噪' : '已超分',
      SuperResolutionPagePhase.running || SuperResolutionPagePhase.queued =>
        denoiseEnabled && !upscaleEnabled ? '降噪中' : '超分中',
      SuperResolutionPagePhase.skipped => '未超分',
      SuperResolutionPagePhase.failed => '失败',
      SuperResolutionPagePhase.unsupported => '不支持',
      SuperResolutionPagePhase.originalPreview => '原图',
      SuperResolutionPagePhase.disabled ||
      SuperResolutionPagePhase.idle => '未超分',
    };
  }

  /// 详情浮层标题文案。
  String get detailedStatusTitle {
    if (originalPreview) return '原图对比中';
    return switch (phase) {
      SuperResolutionPagePhase.applied || SuperResolutionPagePhase.ready =>
        (denoiseApplied || denoiseEnabled) && (upscaleApplied || upscaleEnabled)
            ? '已降噪 · 已超分'
            : (denoiseApplied || (denoiseEnabled && !upscaleEnabled))
            ? '已降噪'
            : '已超分',
      SuperResolutionPagePhase.running =>
        denoiseEnabled && !upscaleEnabled ? '正在降噪' : '正在超分',
      SuperResolutionPagePhase.queued => '排队处理中',
      SuperResolutionPagePhase.skipped => '未超分（无需处理）',
      SuperResolutionPagePhase.failed => '处理失败',
      SuperResolutionPagePhase.unsupported => '当前平台不支持',
      SuperResolutionPagePhase.originalPreview => '原图对比中',
      SuperResolutionPagePhase.disabled => '未超分（已关闭）',
      SuperResolutionPagePhase.idle => anyEnabled ? '未超分（等待中）' : '未超分',
    };
  }

  /// 顶栏徽标文字（如 `4×` / `2×` / `1×`），仅在生效时返回。
  String? get compactScaleBadge {
    if (!isEnhancedActive) return null;
    if (upscaleApplied || upscaleEnabled) {
      final ratio = effectiveUpscaleScale;
      if (ratio != null) return formatScaleFactor(ratio);
    }
    if (denoiseApplied || denoiseEnabled) {
      return '$denoiseScale×';
    }
    return null;
  }

  /// 完整悬停提示文案（包含状态、分辨率、模型、倍数、降噪信息）。
  String buildTooltip({bool verticalSwipe = false}) {
    final lines = <String>[detailedStatusTitle];
    final src = formatImageSize(sourceSize);
    final enh = formatImageSize(enhancedSize);
    if (src != null && enh != null && src != enh) {
      lines.add('超分分辨率：$src → $enh');
    } else if (enh != null) {
      lines.add('超分分辨率：$enh');
    } else if (src != null) {
      lines.add('原图分辨率：$src');
    }
    if (upscaleModelLabel != null && upscaleModelLabel!.isNotEmpty) {
      final scaleText = effectiveUpscaleScale != null
          ? ' (${formatScaleFactor(effectiveUpscaleScale!)})'
          : '';
      lines.add('超分模型：$upscaleModelLabel$scaleText');
    }
    if (denoiseEnabled || denoiseApplied) {
      final dRes = formatImageSize(effectiveDenoisedSize);
      final resPart = dRes != null ? ' · $dRes' : '';
      lines.add('降噪：$denoiseModelLabel · $denoiseScale×$resPart');
    } else {
      lines.add('降噪：未开启');
    }
    if (skipReason != null && skipReason!.isNotEmpty && isSkipped) {
      lines.add('跳过原因：$skipReason');
    }
    if (errorMessage != null && errorMessage!.isNotEmpty && isFailed) {
      lines.add('错误：$errorMessage');
    }
    if (forceUpscale) {
      lines.add(t.reader.forceUpscaleActiveHint);
    }
    lines.add(
      t.ocr.upscaleGestureHint(
        gesture: verticalSwipe
            ? t.ocr.toggleSwipeVertical
            : t.ocr.toggleSwipeHorizontal,
      ),
    );
    return lines.join('\n');
  }
}

/// 格式化放大倍数（如 `4.0` -> `4×`，`2.5` -> `2.5×`）。
String formatScaleFactor(double factor) {
  final rounded = factor.roundToDouble();
  if ((factor - rounded).abs() < 0.08) {
    return '${rounded.toInt()}×';
  }
  return '${factor.toStringAsFixed(1)}×';
}

/// 读取当前全局配置的超分引擎、模型与倍率信息。
Future<EnhancementModelDescriptor> loadActiveEnhancementDescriptor() async {
  String thresholdLabel = '';
  try {
    thresholdLabel = RealSrSettings.effectiveThreshold(
      await RealSrSettings.loadResolutionThreshold(),
    ).label;
  } catch (_) {}

  try {
    if (hasSuperResolutionEngineChoice) {
      final profile = await RealSrSettings.loadProfile();
      final modelLabel = switch (profile.engine) {
        SuperResolutionEngine.mimageOnnx => profile.mimageModel.label,
        SuperResolutionEngine.breezeCoreML =>
          '${(await RealSrSettings.loadCoreMLFamily()).localizedLabel} · ${profile.coremlVariant.localizedDisplayName}',
        SuperResolutionEngine.desktopNcnn =>
          (await RealSrSettings.loadDesktopNcnnMode()).label,
      };
      return EnhancementModelDescriptor(
        upscaleModelLabel: modelLabel,
        upscaleScale: profile.scale,
        engineLabel: profile.engine.label,
        thresholdLabel: thresholdLabel,
      );
    }
    if (!kIsWeb && Platform.isAndroid) {
      final engine = await RealSrSettings.loadAndroidEngine();
      if (engine == AndroidSuperResolutionEngine.qnnNpu) {
        final model = await RealSrSettings.loadAndroidQnnModel();
        return EnhancementModelDescriptor(
          upscaleModelLabel: model.label,
          upscaleScale: model.scale,
          engineLabel: 'QNN NPU',
          thresholdLabel: thresholdLabel,
        );
      }
      final mode = await RealSrSettings.loadAndroidNcnnMode();
      final scale = await RealSrSettings.loadScale();
      return EnhancementModelDescriptor(
        upscaleModelLabel: mode.label,
        upscaleScale: scale.value,
        engineLabel: 'Vulkan NCNN',
        thresholdLabel: thresholdLabel,
      );
    }
  } catch (_) {}

  return EnhancementModelDescriptor(
    upscaleModelLabel: RealSrSettings.currentMImageModel.label,
    upscaleScale: RealSrSettings.currentMImageModel.scale,
    engineLabel: RealSrSettings.currentEngine.label,
    thresholdLabel: thresholdLabel,
  );
}
