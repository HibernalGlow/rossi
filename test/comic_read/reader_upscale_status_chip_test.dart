import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/page/comic_read/widgets/chrome/top/reader_upscale_detail_popover.dart';
import 'package:zephyr/reader/enhancement_telemetry.dart';
import 'package:zephyr/reader/super_resolution_status.dart';

void main() {
  group('ReaderEnhancementTelemetry', () {
    test('distinguishes 已超分 and 未超分 clearly and computes scale', () {
      const inactive = ReaderEnhancementTelemetry(
        phase: SuperResolutionPagePhase.disabled,
        upscaleEnabled: false,
        denoiseEnabled: false,
        sourceSize: Size(1200, 1800),
        upscaleModelLabel: '漫画 (Real-CUGAN)',
        configuredUpscaleScale: 4,
      );
      expect(inactive.isEnhancedActive, isFalse);
      expect(inactive.compactStatusLabel, '未超分');
      expect(inactive.compactScaleBadge, isNull);

      const applied = ReaderEnhancementTelemetry(
        phase: SuperResolutionPagePhase.applied,
        upscaleEnabled: true,
        denoiseEnabled: true,
        upscaleApplied: true,
        denoiseApplied: true,
        sourceSize: Size(1200, 1800),
        denoisedSize: Size(1200, 1800),
        enhancedSize: Size(4800, 7200),
        upscaleModelLabel: '漫画 (Real-CUGAN)',
        configuredUpscaleScale: 4,
        denoiseModelLabel: 'RealPLKSR',
        denoiseScale: 1,
      );
      expect(applied.isEnhancedActive, isTrue);
      expect(applied.isUpscaledActive, isTrue);
      expect(applied.isDenoisedActive, isTrue);
      expect(applied.compactStatusLabel, '已超分');
      expect(applied.detailedStatusTitle, '已降噪 · 已超分');
      expect(applied.compactScaleBadge, '4×');
      expect(applied.effectiveDenoisedSize, const Size(1200, 1800));

      final tooltip = applied.buildTooltip();
      expect(tooltip, contains('1200×1800 → 4800×7200'));
      expect(tooltip, contains('漫画 (Real-CUGAN)'));
      expect(tooltip, contains('RealPLKSR · 1× · 1200×1800'));
    });

    test('handles original preview and denoise-only states', () {
      const original = ReaderEnhancementTelemetry(
        phase: SuperResolutionPagePhase.originalPreview,
        upscaleEnabled: true,
        denoiseEnabled: false,
        originalPreview: true,
      );
      expect(original.isEnhancedActive, isFalse);
      expect(original.compactStatusLabel, '原图');

      const denoiseOnly = ReaderEnhancementTelemetry(
        phase: SuperResolutionPagePhase.applied,
        upscaleEnabled: false,
        denoiseEnabled: true,
        upscaleApplied: false,
        denoiseApplied: true,
        sourceSize: Size(1000, 1500),
        denoisedSize: Size(1000, 1500),
      );
      expect(denoiseOnly.isEnhancedActive, isTrue);
      expect(denoiseOnly.compactStatusLabel, '已降噪');
      expect(denoiseOnly.compactScaleBadge, '1×');
    });
  });

  group('ReaderUpscaleDetailPopover', () {
    testWidgets('displays resolution, model, scale, and denoise telemetry', (
      tester,
    ) async {
      const telemetry = ReaderEnhancementTelemetry(
        phase: SuperResolutionPagePhase.applied,
        upscaleEnabled: true,
        denoiseEnabled: true,
        upscaleApplied: true,
        denoiseApplied: true,
        sourceSize: Size(1200, 1800),
        denoisedSize: Size(1200, 1800),
        enhancedSize: Size(4800, 7200),
        upscaleModelLabel: '漫画 (Real-CUGAN)',
        configuredUpscaleScale: 4,
        denoiseModelLabel: 'RealPLKSR',
        denoiseScale: 1,
        thresholdLabel: '720p',
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: ReaderUpscaleDetailPopover(
                telemetry: telemetry,
                onToggleUpscale: () {},
                onToggleDenoise: () {},
                onToggleOriginalPreview: () {},
              ),
            ),
          ),
        ),
      );

      expect(find.text('已降噪 · 已超分'), findsOneWidget);
      expect(find.text('1200×1800 → 4800×7200'), findsOneWidget);
      expect(find.text('漫画 (Real-CUGAN)'), findsOneWidget);
      expect(find.text('4×'), findsNWidgets(2));
      expect(find.text('1200×1800'), findsOneWidget);
      expect(find.text('RealPLKSR'), findsOneWidget);
      expect(find.text('1×'), findsOneWidget);
    });
  });
}
