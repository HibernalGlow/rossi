import 'package:flutter_test/flutter_test.dart';
import 'package:zephyr/reader/super_resolution_gate.dart';

void main() {
  group('evaluateSuperResolutionUpscaleGate', () {
    test('显示倍率不足 1.1x 时跳过超分（含缩小、1:1 与 1.09x 边界）', () {
      final downscale = evaluateSuperResolutionUpscaleGate(
        sourceWidth: 1600,
        sourceHeight: 2400,
        targetWidth: 1200,
        targetHeight: 1800,
        scaleFactor: 2,
      );
      expect(
        downscale.decision,
        SuperResolutionUpscaleGateDecision.skipInsufficientDisplayGain,
      );
      expect(downscale.shouldRun, isFalse);

      final native1x = evaluateSuperResolutionUpscaleGate(
        sourceWidth: 1600,
        sourceHeight: 2400,
        targetWidth: 1600,
        targetHeight: 2400,
        scaleFactor: 2,
      );
      expect(
        native1x.decision,
        SuperResolutionUpscaleGateDecision.skipInsufficientDisplayGain,
      );

      final justBelow = evaluateSuperResolutionUpscaleGate(
        sourceWidth: 1000,
        sourceHeight: 1400,
        targetWidth: 1099,
        targetHeight: 2000,
        scaleFactor: 2,
      );
      expect(
        justBelow.decision,
        SuperResolutionUpscaleGateDecision.skipInsufficientDisplayGain,
      );
      expect(justBelow.fittedDisplayWidth, 1099);
    });

    test('显示倍率达到或超过 1.1x 且未超像素上限时放行', () {
      final exactBoundary = evaluateSuperResolutionUpscaleGate(
        sourceWidth: 1000,
        sourceHeight: 1400,
        targetWidth: 1100,
        targetHeight: 2000,
        scaleFactor: 2,
      );
      expect(exactBoundary.decision, SuperResolutionUpscaleGateDecision.run);
      expect(exactBoundary.shouldRun, isTrue);
      expect(exactBoundary.fittedDisplayWidth, 1100);
      expect(exactBoundary.fittedDisplayHeight, 1540);

      // 视口受高度限制的等比拟合：2000/1400 ≈ 1.428x >= 1.1x
      final heightConstrained = evaluateSuperResolutionUpscaleGate(
        sourceWidth: 1000,
        sourceHeight: 1400,
        targetWidth: 3840,
        targetHeight: 2000,
        scaleFactor: 2,
      );
      expect(
        heightConstrained.decision,
        SuperResolutionUpscaleGateDecision.run,
      );
    });

    test('超分输出像素超过 48 MP 时拦截，等于 48 MP 边界时允许', () {
      // 2000x3000 @ 4x = 8000x12000 = 96 MP > 48 MP
      final tooLarge = evaluateSuperResolutionUpscaleGate(
        sourceWidth: 2000,
        sourceHeight: 3000,
        targetWidth: 3840,
        targetHeight: 5400,
        scaleFactor: 4,
      );
      expect(
        tooLarge.decision,
        SuperResolutionUpscaleGateDecision.skipOutputExceedsPixelCap,
      );
      expect(tooLarge.outputPixels, 96000000);

      // 1500x2000 @ 4x = 6000x8000 = 48 MP == 上限
      final exactCap = evaluateSuperResolutionUpscaleGate(
        sourceWidth: 1500,
        sourceHeight: 2000,
        targetWidth: 3000,
        targetHeight: 4000,
        scaleFactor: 4,
      );
      expect(exactCap.decision, SuperResolutionUpscaleGateDecision.run);
      expect(exactCap.outputPixels, kSuperResolutionMaxOutputPixels);
    });

    test('非法尺寸或倍率返回 skipInvalidDimensions，并保留 SwinUNet 常量', () {
      expect(
        evaluateSuperResolutionUpscaleGate(
          sourceWidth: 0,
          sourceHeight: 1000,
          targetWidth: 1200,
          targetHeight: 1600,
          scaleFactor: 2,
        ).decision,
        SuperResolutionUpscaleGateDecision.skipInvalidDimensions,
      );
      expect(
        evaluateSuperResolutionUpscaleGate(
          sourceWidth: 1000,
          sourceHeight: 1000,
          targetWidth: 1200,
          targetHeight: 1600,
          scaleFactor: 0,
        ).decision,
        SuperResolutionUpscaleGateDecision.skipInvalidDimensions,
      );
      expect(kSwinUnetTileSize, 384);
      expect(kSwinUnetContextOverlap, 64);
    });

    test('force: true 绕过 1.1x 增益门控与 48 MP 输出上限，但保留非法尺寸保护', () {
      final lowGainForced = evaluateSuperResolutionUpscaleGate(
        sourceWidth: 1600,
        sourceHeight: 2400,
        targetWidth: 1200,
        targetHeight: 1800,
        scaleFactor: 2,
        force: true,
      );
      expect(lowGainForced.decision, SuperResolutionUpscaleGateDecision.run);
      expect(lowGainForced.shouldRun, isTrue);

      final hugeForced = evaluateSuperResolutionUpscaleGate(
        sourceWidth: 2000,
        sourceHeight: 3000,
        targetWidth: 3840,
        targetHeight: 5400,
        scaleFactor: 4,
        force: true,
      );
      expect(hugeForced.decision, SuperResolutionUpscaleGateDecision.run);
      expect(hugeForced.outputPixels, 96000000);

      final zeroTargetForced = evaluateSuperResolutionUpscaleGate(
        sourceWidth: 1200,
        sourceHeight: 1600,
        targetWidth: 0,
        targetHeight: 0,
        scaleFactor: 2,
        force: true,
      );
      expect(zeroTargetForced.decision, SuperResolutionUpscaleGateDecision.run);
      expect(zeroTargetForced.fittedDisplayWidth, 1200);
      expect(zeroTargetForced.fittedDisplayHeight, 1600);

      expect(
        evaluateSuperResolutionUpscaleGate(
          sourceWidth: 0,
          sourceHeight: 1000,
          targetWidth: 1200,
          targetHeight: 1600,
          scaleFactor: 2,
          force: true,
        ).decision,
        SuperResolutionUpscaleGateDecision.skipInvalidDimensions,
      );
      expect(
        evaluateSuperResolutionUpscaleGate(
          sourceWidth: 1000,
          sourceHeight: 1000,
          targetWidth: 1200,
          targetHeight: 1600,
          scaleFactor: 0,
          force: true,
        ).decision,
        SuperResolutionUpscaleGateDecision.skipInvalidDimensions,
      );
    });
  });
}
