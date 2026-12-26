import 'dart:io';

import 'package:flutter/gestures.dart' show kSecondaryMouseButton;
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:venire_design_system/venire_design_system.dart'
    show
        VenireActionGlowLayer,
        VenireActionGlowPlacement,
        VenireMotionScope,
        VenireMotionTier,
        VenireSwipeToggleCapsule;
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/icons/icons.dart';
import 'package:zephyr/page/comic_read/cubit/reader_cubit.dart';
import 'package:zephyr/page/comic_read/widgets/chrome/top/reader_online_translated_page_chip.dart';
import 'package:zephyr/page/comic_read/widgets/chrome/top/reader_translate_detail_popover.dart';
import 'package:zephyr/reader/online_translated_page_track.dart';
import 'package:zephyr/reader/page_source.dart';
import 'package:zephyr/reader/translated_page_controller.dart';
import 'package:zephyr/reader/translated_page_status.dart';
import 'package:zephyr/service/app_identity/freya_paths.dart';

const _pathChannel = MethodChannel('plugins.flutter.io/path_provider');

class _FakePageSource implements PageSource {
  @override
  List<PageRef> get pages => [
    PageRef(index: 0, name: 'p0.png', size: BigInt.from(100)),
    PageRef(index: 1, name: 'p1.png', size: BigInt.from(100)),
  ];

  @override
  int get pageCount => 2;

  @override
  String get path => '';

  @override
  RasterTargetRef? rasterTargetFor(int index) => null;

  @override
  Future<PageLoadOutcome> load(
    int index, {
    int? targetWidth,
    PageLoadIntent intent = PageLoadIntent.interactive,
  }) async => const PageLoadFailed(
    kind: PageLoadFailureKind.decodeFailed,
    message: 'unused',
  );

  @override
  Future<void> close() async {}

  @override
  Future<String?> getPageFilePath(int index) async => null;

  @override
  Future<Uint8List?> getPageBytes(int index) async => null;
}

class _PendingTranslation extends TranslatedPageController {
  TranslatedPagePhase _current = TranslatedPagePhase.building;
  int toggles = 0;

  @override
  TranslatedPagePhase get phase => _current;

  @override
  int get index => 0;

  void finish() {
    _current = TranslatedPagePhase.showing;
    notifyListeners();
  }

  @override
  Future<bool> toggle({
    required PageSource source,
    required TranslatedPagePresenter presenter,
    required int index,
  }) async {
    toggles++;
    _current = TranslatedPagePhase.off;
    notifyListeners();
    return true;
  }
}

void main() {
  late Directory root;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    root = await Directory.systemTemp.createTemp('rossi_translate_chip_');
    setFreyaSnapshotForTest(
      FreyaStorageSnapshot.fromJson({
        'status': 'active',
        'project_root': root.path,
        'database_dir': root.path,
        'library_dir': root.path,
        'shared_models_dir': root.path,
        'config_dir': root.path,
        'cache_dir': root.path,
        'logs_dir': root.path,
      }),
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_pathChannel, (call) async => root.path);
  });

  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_pathChannel, null);
    resetFreyaPathsForTest();
    if (await root.exists()) {
      await root.delete(recursive: true);
    }
  });

  group('ExpressiveTranslateToolbarChip single capsule', () {
    testWidgets(
      'wide bar uses horizontal swipe, no power button, tap opens popover, swipe and right-click toggle',
      (tester) async {
        var toggleCalls = 0;
        final source = _FakePageSource();

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Center(
                child: ExpressiveTranslateToolbarChip(
                  availableWidth: 900,
                  currentIndex: 0,
                  totalPages: 2,
                  state: TranslatedPageChipState.off,
                  display: TranslatedPageDisplay.overlay,
                  source: source,
                  isOnline: false,
                  onToggleCurrentPage: () async {
                    toggleCalls++;
                  },
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        final capsuleFinder = find.byKey(
          const ValueKey('reader-translate-status-capsule'),
        );
        expect(capsuleFinder, findsOneWidget);
        expect(
          find.descendant(
            of: find.byType(ExpressiveTranslateToolbarChip),
            matching: find.byWidgetPredicate(
              (w) => w is GlyphIcon && w.glyph == AppGlyphs.power,
            ),
          ),
          findsNothing,
        );

        final capsule = tester.widget<VenireSwipeToggleCapsule>(capsuleFinder);
        expect(capsule.swipeAxis, Axis.horizontal);
        expect(capsule.tooltip, contains(t.ocr.toggleSwipeHorizontal));

        // Right-click toggles directly without opening popover.
        await tester.tap(capsuleFinder, buttons: kSecondaryMouseButton);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(toggleCalls, 1);
        expect(find.byType(ReaderTranslateDetailPopover), findsNothing);

        // Horizontal swipe right past threshold toggles directly.
        await tester.drag(capsuleFinder, const Offset(80, 0));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(toggleCalls, 2);

        // Primary tap opens detail popover without toggling.
        await tester.tap(capsuleFinder);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));
        expect(toggleCalls, 2);
        expect(find.byType(ReaderTranslateDetailPopover), findsOneWidget);
      },
    );

    testWidgets(
      'narrow bar uses vertical swipe axis and upward swipe toggles translation',
      (tester) async {
        var toggleCalls = 0;
        final source = _FakePageSource();

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Center(
                child: ExpressiveTranslateToolbarChip(
                  availableWidth: 400,
                  currentIndex: 0,
                  totalPages: 2,
                  state: TranslatedPageChipState.off,
                  display: TranslatedPageDisplay.overlay,
                  source: source,
                  isOnline: true,
                  onToggleCurrentPage: () async {
                    toggleCalls++;
                  },
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        final capsuleFinder = find.byKey(
          const ValueKey('reader-translate-status-capsule'),
        );
        final capsule = tester.widget<VenireSwipeToggleCapsule>(capsuleFinder);
        expect(capsule.swipeAxis, Axis.vertical);
        expect(capsule.tooltip, contains(t.ocr.toggleSwipeVertical));

        await tester.drag(capsuleFinder, const Offset(0, -60));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(toggleCalls, 1);
      },
    );

    testWidgets('long press invokes onEditTranslation callback', (
      tester,
    ) async {
      var editCalls = 0;
      final source = _FakePageSource();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: ExpressiveTranslateToolbarChip(
                availableWidth: 900,
                currentIndex: 0,
                totalPages: 2,
                state: TranslatedPageChipState.showing,
                display: TranslatedPageDisplay.overlay,
                source: source,
                isOnline: false,
                onEditTranslation: () => editCalls++,
                onToggleCurrentPage: () async {},
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      final capsuleFinder = find.byKey(
        const ValueKey('reader-translate-status-capsule'),
      );
      await tester.longPress(capsuleFinder);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(editCalls, 1);
    });

    testWidgets(
      'expanded popover top master switch and bottom toggle update live without closing',
      (tester) async {
        final stateNotifier = ValueNotifier<TranslatedPageChipState>(
          TranslatedPageChipState.off,
        );
        addTearDown(stateNotifier.dispose);
        var toggleCalls = 0;
        final source = _FakePageSource();

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Center(
                child: ValueListenableBuilder<TranslatedPageChipState>(
                  valueListenable: stateNotifier,
                  builder: (context, chipState, _) =>
                      ExpressiveTranslateToolbarChip(
                        availableWidth: 900,
                        currentIndex: 0,
                        totalPages: 2,
                        state: chipState,
                        display: TranslatedPageDisplay.overlay,
                        source: source,
                        isOnline: false,
                        stateListenable: stateNotifier,
                        stateBuilder: () => stateNotifier.value,
                        displayBuilder: () => TranslatedPageDisplay.overlay,
                        onToggleCurrentPage: () async {
                          toggleCalls++;
                          stateNotifier.value =
                              stateNotifier.value ==
                                  TranslatedPageChipState.showing
                              ? TranslatedPageChipState.off
                              : TranslatedPageChipState.showing;
                        },
                      ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        await tester.tap(
          find.byKey(const ValueKey('reader-translate-status-capsule')),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.byType(ReaderTranslateDetailPopover), findsOneWidget);

        final masterSwitch = find.byKey(
          const ValueKey('reader-translate-popover-master-switch'),
        );
        expect(masterSwitch, findsOneWidget);
        expect(tester.widget<M3ESwitch>(masterSwitch).value, isFalse);
        expect(
          tester.widget<M3ESwitch>(masterSwitch).semanticLabel,
          t.ocr.translateCurrentPage,
        );

        // Top master switch turns translation ON without closing popover.
        await tester.tap(masterSwitch);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(toggleCalls, 1);
        expect(stateNotifier.value, TranslatedPageChipState.showing);
        expect(tester.widget<M3ESwitch>(masterSwitch).value, isTrue);
        expect(
          tester.widget<M3ESwitch>(masterSwitch).semanticLabel,
          t.ocr.hideCurrentPageTranslation,
        );
        expect(find.byType(ReaderTranslateDetailPopover), findsOneWidget);
        expect(find.text(t.ocr.translationActive), findsOneWidget);
        expect(find.text(t.ocr.hideTranslationShort), findsOneWidget);

        // Bottom quick toggle turns translation OFF without closing popover.
        await tester.ensureVisible(find.text(t.ocr.hideTranslationShort));
        await tester.pump();
        await tester.tap(find.text(t.ocr.hideTranslationShort));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(toggleCalls, 2);
        expect(stateNotifier.value, TranslatedPageChipState.off);
        expect(tester.widget<M3ESwitch>(masterSwitch).value, isFalse);
        expect(find.byType(ReaderTranslateDetailPopover), findsOneWidget);
        expect(find.text(t.ocr.translateShort), findsOneWidget);
      },
    );

    testWidgets(
      'online popover opened while building can turn off the finished page',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(360, 640));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final controller = _PendingTranslation();
        final previous = TranslatedPageController.useForTest(controller);
        addTearDown(() {
          TranslatedPageController.useForTest(previous);
          controller.dispose();
        });
        OnlineTranslatedPageTrack.instance.registerChapter(
          scope: 'chip-test',
          totalPages: 1,
        );
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: BlocProvider(
                create: (_) => ReaderCubit(),
                child: const Center(
                  child: ReaderOnlineTranslatedPageChip(availableWidth: 360),
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.tap(
          find.byKey(const ValueKey('reader-translate-status-capsule')),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        final master = find.byKey(
          const ValueKey('reader-translate-popover-master-switch'),
        );
        expect(tester.widget<M3ESwitch>(master).onChanged, isNull);
        expect(controller.toggles, 0);
        controller.finish();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(tester.widget<M3ESwitch>(master).value, isTrue);
        await tester.tap(master);
        await tester.pump();
        expect(controller.toggles, 1);
        expect(tester.widget<M3ESwitch>(master).value, isFalse);
        expect(find.byType(ReaderTranslateDetailPopover), findsOneWidget);
      },
    );

    testWidgets(
      'respects VenireMotionTier.off and integrates with VenireActionGlowLayer',
      (tester) async {
        final source = _FakePageSource();
        var toggleCalls = 0;

        await tester.pumpWidget(
          MaterialApp(
            home: VenireMotionScope(
              tier: VenireMotionTier.off,
              child: Scaffold(
                body: Center(
                  child: ExpressiveTranslateToolbarChip(
                    availableWidth: 900,
                    currentIndex: 0,
                    totalPages: 2,
                    state: TranslatedPageChipState.off,
                    display: TranslatedPageDisplay.overlay,
                    source: source,
                    isOnline: false,
                    onToggleCurrentPage: () async {
                      toggleCalls++;
                    },
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        final capsuleFinder = find.byKey(
          const ValueKey('reader-translate-status-capsule'),
        );
        expect(
          find.descendant(
            of: capsuleFinder,
            matching: find.byType(CustomPaint),
          ),
          findsNothing,
        );
        await tester.tap(capsuleFinder, buttons: kSecondaryMouseButton);
        await tester.pump();
        expect(toggleCalls, 1);

        // Flipping state under standard tier + VenireActionGlowLayer completes cleanly.
        final stateNotifier = ValueNotifier<TranslatedPageChipState>(
          TranslatedPageChipState.off,
        );
        addTearDown(stateNotifier.dispose);

        await tester.pumpWidget(
          MaterialApp(
            home: VenireMotionScope(
              tier: VenireMotionTier.standard,
              child: Scaffold(
                body: Center(
                  child: VenireActionGlowLayer(
                    placement: VenireActionGlowPlacement.foreground,
                    enabled: true,
                    child: ValueListenableBuilder<TranslatedPageChipState>(
                      valueListenable: stateNotifier,
                      builder: (context, chipState, _) =>
                          ExpressiveTranslateToolbarChip(
                            availableWidth: 900,
                            currentIndex: 0,
                            totalPages: 2,
                            state: chipState,
                            display: TranslatedPageDisplay.overlay,
                            source: source,
                            isOnline: false,
                            onToggleCurrentPage: () async {},
                          ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        stateNotifier.value = TranslatedPageChipState.showing;
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        expect(tester.takeException(), isNull);
      },
    );
  });
}
