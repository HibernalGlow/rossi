import 'package:flutter/gestures.dart' show kSecondaryMouseButton;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:venire_design_system/venire_design_system.dart'
    show VenireSwipeToggleCapsule, VenireMotionScope, VenireMotionTier;
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/icons/icons.dart';
import 'package:zephyr/page/comic_read/widgets/chrome/top/reader_upscale_detail_popover.dart';
import 'package:zephyr/page/comic_read/widgets/chrome/top/reader_upscale_status_chip.dart';
import 'package:zephyr/page/comic_read/widgets/settings/rossi_reader_super_resolution_drawer.dart';
import 'package:zephyr/page/setting/real_sr/service/real_sr_force_upscale.dart';
import 'package:zephyr/page/setting/real_sr/service/real_sr_settings.dart';
import 'package:zephyr/reader/enhancement_telemetry.dart';
import 'package:zephyr/reader/super_resolution_status.dart';
import 'package:zephyr/type/enum.dart';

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
    testWidgets('busy status renders a valid loading indicator', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ReaderUpscaleDetailPopover(
              telemetry: const ReaderEnhancementTelemetry(
                phase: SuperResolutionPagePhase.running,
                upscaleEnabled: true,
                denoiseEnabled: false,
              ),
              onToggleUpscale: () {},
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.byType(M3ELoadingIndicator), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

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

    test('forceUpscale adds temporary active hint to tooltip', () {
      const telemetry = ReaderEnhancementTelemetry(
        phase: SuperResolutionPagePhase.idle,
        upscaleEnabled: false,
        denoiseEnabled: false,
        forceUpscale: true,
      );
      expect(telemetry.anyEnabled, isTrue);
      expect(telemetry.buildTooltip(), contains('临时强制超分已开'));
      expect(telemetry.buildTooltip(), contains(t.ocr.toggleSwipeHorizontal));
      expect(
        telemetry.buildTooltip(verticalSwipe: true),
        contains(t.ocr.toggleSwipeVertical),
      );
    });

    testWidgets(
      'supports temporary force toggle and quick auto-upscale settings',
      (tester) async {
        SharedPreferences.setMockInitialValues({
          'realsr_auto_upscale': false,
          'realsr_resolution_threshold': RealSrResolutionThreshold.p720.name,
          'realsr_conditional_enabled': false,
        });
        RealSrForceUpscale.instance.reset();
        addTearDown(RealSrForceUpscale.instance.reset);

        bool? toggledForce;
        var drawerOpened = false;

        const telemetry = ReaderEnhancementTelemetry(
          phase: SuperResolutionPagePhase.skipped,
          upscaleEnabled: true,
          denoiseEnabled: false,
          sourceSize: Size(1200, 1800),
          thresholdLabel: '< 720p',
          skipReason: '原图已达阈值 < 720p',
        );

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Center(
                child: ReaderUpscaleDetailPopover(
                  telemetry: telemetry,
                  onToggleUpscale: () {},
                  onToggleForceUpscale: (next) {
                    toggledForce = next;
                    RealSrForceUpscale.instance.setEnabled(next);
                  },
                  onOpenFullSettings: () => drawerOpened = true,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('reader-force-upscale-card')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('reader-quick-auto-upscale-card')),
          findsOneWidget,
        );
        expect(find.text('原图已达阈值 < 720p'), findsOneWidget);

        await tester.tap(
          find.byKey(const ValueKey('reader-force-upscale-switch')),
        );
        await tester.pumpAndSettle();
        expect(toggledForce, isTrue);
        expect(RealSrForceUpscale.instance.enabled, isTrue);
        expect(find.text('强制中已忽略'), findsOneWidget);

        await tester.ensureVisible(
          find.byKey(const ValueKey('reader-quick-auto-upscale-switch')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('reader-quick-auto-upscale-switch')),
        );
        await tester.pumpAndSettle();
        expect(await RealSrSettings.loadAutoUpscale(), isTrue);

        await tester.ensureVisible(find.text('1080p'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('1080p'));
        await tester.pumpAndSettle();
        expect(
          await RealSrSettings.loadResolutionThreshold(),
          RealSrResolutionThreshold.p1080,
        );

        await tester.ensureVisible(
          find.byKey(const ValueKey('reader-quick-conditional-upscale-switch')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('reader-quick-conditional-upscale-switch')),
        );
        await tester.pumpAndSettle();
        expect(await RealSrSettings.loadConditionalEnabled(), isTrue);

        // Open drawer button pops the popup route and invokes callback.
        await tester.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => Scaffold(
                            body: Center(
                              child: ReaderUpscaleDetailPopover(
                                telemetry: telemetry,
                                onToggleUpscale: () {},
                                onOpenFullSettings: () => drawerOpened = true,
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                    child: const Text('open'),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('open'));
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('reader-upscale-open-drawer-button')),
        );
        await tester.pumpAndSettle();
        expect(drawerOpened, isTrue);
      },
    );

    testWidgets(
      'top master switch toggles live without closing popover and reflects force mode',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        RealSrForceUpscale.instance.reset();
        addTearDown(RealSrForceUpscale.instance.reset);

        final enabledNotifier = ValueNotifier<bool>(false);
        addTearDown(enabledNotifier.dispose);
        var toggleCalls = 0;

        ReaderEnhancementTelemetry buildTelemetry() =>
            ReaderEnhancementTelemetry(
              phase:
                  enabledNotifier.value || RealSrForceUpscale.instance.enabled
                  ? SuperResolutionPagePhase.idle
                  : SuperResolutionPagePhase.disabled,
              upscaleEnabled: enabledNotifier.value,
              denoiseEnabled: false,
              forceUpscale: RealSrForceUpscale.instance.enabled,
            );

        await tester.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => Scaffold(
                            body: Center(
                              child: ReaderUpscaleDetailPopover(
                                telemetry: buildTelemetry(),
                                telemetryListenable: enabledNotifier,
                                telemetryBuilder: buildTelemetry,
                                onToggleUpscale: () {
                                  toggleCalls++;
                                  if (RealSrForceUpscale.instance.enabled) {
                                    RealSrForceUpscale.instance.setEnabled(
                                      false,
                                    );
                                    enabledNotifier.value = false;
                                  } else {
                                    enabledNotifier.value =
                                        !enabledNotifier.value;
                                  }
                                },
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                    child: const Text('open'),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('open'));
        await tester.pumpAndSettle();

        final switchFinder = find.byKey(
          const ValueKey('reader-upscale-popover-master-switch'),
        );
        expect(switchFinder, findsOneWidget);
        expect(tester.widget<M3ESwitch>(switchFinder).value, isFalse);
        expect(
          tester.widget<M3ESwitch>(switchFinder).semanticLabel,
          t.reader.enableBookUpscale,
        );

        await tester.tap(switchFinder);
        await tester.pumpAndSettle();
        expect(toggleCalls, 1);
        expect(enabledNotifier.value, isTrue);
        expect(tester.widget<M3ESwitch>(switchFinder).value, isTrue);
        expect(
          tester.widget<M3ESwitch>(switchFinder).semanticLabel,
          t.reader.disableBookUpscale,
        );
        expect(find.byType(ReaderUpscaleDetailPopover), findsOneWidget);

        await tester.tap(switchFinder);
        await tester.pumpAndSettle();
        expect(toggleCalls, 2);
        expect(enabledNotifier.value, isFalse);
        expect(tester.widget<M3ESwitch>(switchFinder).value, isFalse);
        expect(find.byType(ReaderUpscaleDetailPopover), findsOneWidget);

        RealSrForceUpscale.instance.setEnabled(true);
        await tester.pumpAndSettle();
        expect(tester.widget<M3ESwitch>(switchFinder).value, isTrue);
      },
    );
  });

  group('RossiReaderSuperResolutionDrawer', () {
    testWidgets('renders force-upscale card and super resolution section', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      RealSrForceUpscale.instance.reset();
      addTearDown(RealSrForceUpscale.instance.reset);
      var closed = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 360,
              height: 760,
              child: RossiReaderSuperResolutionDrawer(
                onClose: () => closed = true,
              ),
            ),
          ),
        ),
      );
      // Model availability may keep an indeterminate indicator animating.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      expect(find.text('超分与自动设置'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('reader-drawer-force-upscale-card')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('reader-drawer-force-upscale-switch')),
        findsOneWidget,
      );

      await tester.tap(find.byType(IconButton).first);
      await tester.pump();
      expect(closed, isTrue);
    });
  });

  group('ReaderOnlineUpscaleChip single capsule', () {
    testWidgets('motion off uses static icons including the force badge', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      RealSrForceUpscale.instance.setEnabled(true);
      addTearDown(RealSrForceUpscale.instance.reset);
      await tester.pumpWidget(
        const MaterialApp(
          home: VenireMotionScope(
            tier: VenireMotionTier.off,
            child: Scaffold(
              body: Center(child: ReaderOnlineUpscaleChip(availableWidth: 900)),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final capsule = find.byKey(
        const ValueKey('reader-upscale-status-capsule'),
      );
      expect(
        find.descendant(
          of: capsule,
          matching: find.text(t.reader.forceUpscaleShort),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: capsule, matching: find.byType(CustomPaint)),
        findsNothing,
      );
    });

    testWidgets(
      'uses horizontal swipe on wide bar, opens popover on tap, and has no power button',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        RealSrForceUpscale.instance.reset();
        addTearDown(RealSrForceUpscale.instance.reset);

        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: Center(child: ReaderOnlineUpscaleChip(availableWidth: 900)),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final capsuleFinder = find.byKey(
          const ValueKey('reader-upscale-status-capsule'),
        );
        expect(capsuleFinder, findsOneWidget);
        expect(
          find.descendant(
            of: find.byType(ReaderOnlineUpscaleChip),
            matching: find.byWidgetPredicate(
              (w) => w is GlyphIcon && w.glyph == AppGlyphs.power,
            ),
          ),
          findsNothing,
        );

        final capsule = tester.widget<VenireSwipeToggleCapsule>(capsuleFinder);
        expect(capsule.swipeAxis, Axis.horizontal);
        expect(capsule.tooltip, contains(t.ocr.toggleSwipeHorizontal));

        await tester.tap(capsuleFinder);
        await tester.pumpAndSettle();
        expect(find.byType(ReaderUpscaleDetailPopover), findsOneWidget);
      },
    );

    testWidgets(
      'uses vertical swipe on narrow bar and right-click resets temporary force mode',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        RealSrForceUpscale.instance.setEnabled(true);
        addTearDown(RealSrForceUpscale.instance.reset);

        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: Center(child: ReaderOnlineUpscaleChip(availableWidth: 400)),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final capsuleFinder = find.byKey(
          const ValueKey('reader-upscale-status-capsule'),
        );
        final capsule = tester.widget<VenireSwipeToggleCapsule>(capsuleFinder);
        expect(capsule.swipeAxis, Axis.vertical);
        expect(capsule.tooltip, contains(t.ocr.toggleSwipeVertical));
        expect(RealSrForceUpscale.instance.enabled, isTrue);

        await tester.tap(capsuleFinder, buttons: kSecondaryMouseButton);
        await tester.pumpAndSettle();
        expect(RealSrForceUpscale.instance.enabled, isFalse);
      },
    );
  });
}
