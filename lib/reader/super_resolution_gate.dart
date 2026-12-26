import 'dart:math' as math;

import 'package:flutter/foundation.dart';

/// 超分跳算最小显示放大倍率阈值（与 Rust `enhance::DEFAULT_MIN_UPSCALE_RATIO` 对齐）。
///
/// 当页面等比拟合到视口后的实际显示尺寸不足原图的 `1.1x` 时，原图本身分辨率
/// 已足够或处于缩小显示状态，直接由 GPU 重采样呈现即可，跳过昂贵的超分推理。
const double kSuperResolutionMinUpscaleRatio = 1.1;

/// 超分输出像素总量硬上限（48 MP，与 Rust `enhance::MAX_UPSCALE_OUTPUT_PIXELS` 对齐）。
///
/// 防止超高分辨率扫描件 4× 超分后产生超大纹理导致显存/内存溢出。
const int kSuperResolutionMaxOutputPixels = 48000000;

/// `swin_unet` 超分模型分块推理约束（与 Rust `enhance.rs` 及 Fushi 实测参数对齐）。
const int kSwinUnetTileSize = 384;
const int kSwinUnetContextOverlap = 64;

/// 超分调度门控判定结果（与 Rust `enhance::UpscaleGateDecision` 语义一一对应）。
enum SuperResolutionUpscaleGateDecision {
  /// 满足放大增益与输出像素上限，可执行超分。
  run,

  /// 输入尺寸、目标视口或模型倍率非法（<= 0）。
  skipInvalidDimensions,

  /// 等比拟合后的显示尺寸不足原图的 `1.1x`，跳过超分。
  skipInsufficientDisplayGain,

  /// 超分后输出总像素超过 `48 MP` 上限，跳过超分。
  skipOutputExceedsPixelCap,
}

/// 超分调度门控评估详情，供日志与诊断展示使用。
@immutable
class SuperResolutionUpscaleGateResult {
  const SuperResolutionUpscaleGateResult({
    required this.decision,
    required this.fittedDisplayWidth,
    required this.fittedDisplayHeight,
    required this.outputPixels,
  });

  final SuperResolutionUpscaleGateDecision decision;
  final int fittedDisplayWidth;
  final int fittedDisplayHeight;
  final int outputPixels;

  bool get shouldRun => decision == SuperResolutionUpscaleGateDecision.run;
}

/// 评估一页图像在当前物理视口下是否应当触发超分推理。
///
/// 使用整数乘法（`display * 10 < source * 11`）避免浮点精度漂移，
/// 与 Rust `enhance::evaluate_upscale_gate` 保持完全一致的边界语义。
SuperResolutionUpscaleGateResult evaluateSuperResolutionUpscaleGate({
  required int sourceWidth,
  required int sourceHeight,
  required int targetWidth,
  required int targetHeight,
  required int scaleFactor,
  bool force = false,
}) {
  if (sourceWidth <= 0 || sourceHeight <= 0 || scaleFactor < 1) {
    return const SuperResolutionUpscaleGateResult(
      decision: SuperResolutionUpscaleGateDecision.skipInvalidDimensions,
      fittedDisplayWidth: 0,
      fittedDisplayHeight: 0,
      outputPixels: 0,
    );
  }
  if (!force && (targetWidth <= 0 || targetHeight <= 0)) {
    return const SuperResolutionUpscaleGateResult(
      decision: SuperResolutionUpscaleGateDecision.skipInvalidDimensions,
      fittedDisplayWidth: 0,
      fittedDisplayHeight: 0,
      outputPixels: 0,
    );
  }

  final int outW = sourceWidth * scaleFactor;
  final int outH = sourceHeight * scaleFactor;
  final int outPixels = outW * outH;
  final int displayW;
  final int displayH;
  if (targetWidth > 0 && targetHeight > 0) {
    final double fitScale = math.min(
      targetWidth / sourceWidth,
      targetHeight / sourceHeight,
    );
    displayW = math.max(1, (sourceWidth * fitScale).round());
    displayH = math.max(1, (sourceHeight * fitScale).round());
  } else {
    displayW = sourceWidth;
    displayH = sourceHeight;
  }

  if (force) {
    return SuperResolutionUpscaleGateResult(
      decision: SuperResolutionUpscaleGateDecision.run,
      fittedDisplayWidth: displayW,
      fittedDisplayHeight: displayH,
      outputPixels: outPixels,
    );
  }

  if (displayW * 10 < sourceWidth * 11 && displayH * 10 < sourceHeight * 11) {
    return SuperResolutionUpscaleGateResult(
      decision: SuperResolutionUpscaleGateDecision.skipInsufficientDisplayGain,
      fittedDisplayWidth: displayW,
      fittedDisplayHeight: displayH,
      outputPixels: outPixels,
    );
  }

  if (outPixels > kSuperResolutionMaxOutputPixels) {
    return SuperResolutionUpscaleGateResult(
      decision: SuperResolutionUpscaleGateDecision.skipOutputExceedsPixelCap,
      fittedDisplayWidth: displayW,
      fittedDisplayHeight: displayH,
      outputPixels: outPixels,
    );
  }

  return SuperResolutionUpscaleGateResult(
    decision: SuperResolutionUpscaleGateDecision.run,
    fittedDisplayWidth: displayW,
    fittedDisplayHeight: displayH,
    outputPixels: outPixels,
  );
}
