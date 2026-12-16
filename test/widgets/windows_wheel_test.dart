import 'package:zephyr/ui/components/calm_scroll.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:venire_design_system/venire_design_system.dart';

void main() {
  const desktopVariants = TargetPlatformVariant(<TargetPlatform>{
    TargetPlatform.windows,
    TargetPlatform.linux,
    TargetPlatform.macOS,
  });

  const mobileVariants = TargetPlatformVariant(<TargetPlatform>{
    TargetPlatform.android,
    TargetPlatform.iOS,
  });

  Future<void> pumpList(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => ListView.builder(
            itemExtent: 40,
            itemCount: 100,
            itemBuilder: (_, index) => Text('Row $index'),
          ),
        ).withWindowsWheel(),
      ),
    );
  }

  Future<void> wheel(
    WidgetTester tester,
    double amount, {
    Finder? target,
    Offset? at,
    PointerDeviceKind kind = PointerDeviceKind.mouse,
    Duration timeStamp = Duration.zero,
  }) async {
    final position = at ?? tester.getCenter(target ?? find.byType(ListView));
    await tester.sendEventToBinding(
      PointerScrollEvent(
        position: position,
        scrollDelta: Offset(0, amount),
        kind: kind,
        timeStamp: timeStamp,
      ),
    );
    await tester.pump();
  }

  testWidgets(
    'desktop wheel input accumulates and reverses from the visible position',
    (tester) async {
      await pumpList(tester);
      final position = tester
          .state<ScrollableState>(find.byType(Scrollable))
          .position;
      await wheel(tester, 100);
      await tester.pump(const Duration(milliseconds: 45));
      expect(position.pixels, inExclusiveRange(0, 100));
      await wheel(tester, 100);
      await tester.pumpAndSettle();
      expect(position.pixels, closeTo(200, 0.01));

      await wheel(tester, 100);
      await tester.pump(const Duration(milliseconds: 45));
      final before = position.pixels;
      await wheel(tester, -40);
      await tester.pumpAndSettle();
      expect(position.pixels, closeTo(before - 40, 0.01));
    },
    variant: desktopVariants,
  );

  testWidgets(
    'rapid discrete bursts reuse one wheel activity without mid-scroll ScrollEnd',
    (tester) async {
      var startCount = 0;
      var endCount = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: NotificationListener<ScrollNotification>(
            onNotification: (notification) {
              if (notification is ScrollStartNotification) startCount++;
              if (notification is ScrollEndNotification) endCount++;
              return false;
            },
            child: ListView.builder(
              itemExtent: 40,
              itemCount: 100,
              itemBuilder: (_, index) => Text('Row $index'),
            ).withDesktopWheel(),
          ),
        ),
      );

      final position = tester
          .state<ScrollableState>(find.byType(Scrollable))
          .position;
      await wheel(tester, 100, timeStamp: const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 10));
      final afterFirst = position.pixels;
      expect(afterFirst, greaterThan(0));

      await wheel(tester, 100, timeStamp: const Duration(milliseconds: 110));
      await tester.pump(const Duration(milliseconds: 10));
      final afterSecond = position.pixels;
      expect(afterSecond, greaterThan(afterFirst));

      await wheel(tester, 100, timeStamp: const Duration(milliseconds: 120));
      await tester.pump(const Duration(milliseconds: 10));
      expect(position.pixels, greaterThan(afterSecond));
      expect(startCount, 1);
      expect(endCount, 0);

      await tester.pumpAndSettle();
      expect(position.pixels, closeTo(300, 0.01));
      expect(startCount, 1);
      expect(endCount, 1);
    },
    variant: desktopVariants,
  );

  testWidgets('trackpad pointer scroll bypasses desktop wheel smoothing', (
    tester,
  ) async {
    await pumpList(tester);
    final position = tester
        .state<ScrollableState>(find.byType(Scrollable))
        .position;
    await wheel(tester, 100, kind: PointerDeviceKind.trackpad);
    expect(position.pixels, 100);
  }, variant: desktopVariants);

  testWidgets(
    'continuous high-res / free-spin micro-deltas bypass smoothing and reset after pause',
    (tester) async {
      await pumpList(tester);
      final position = tester
          .state<ScrollableState>(find.byType(Scrollable))
          .position;

      // Two rapid small deltas establish a continuous stream.
      await wheel(tester, 10, timeStamp: const Duration(milliseconds: 100));
      expect(position.pixels, 10);
      await wheel(tester, 12, timeStamp: const Duration(milliseconds: 112));
      expect(position.pixels, 22);

      // Even if a mid-stream frame exceeds the small threshold, keep passthrough.
      await wheel(tester, 30, timeStamp: const Duration(milliseconds: 124));
      expect(position.pixels, 52);

      // Pausing > 45ms ends the continuous stream; next discrete notch smooths.
      await tester.pump(const Duration(milliseconds: 60));
      await wheel(tester, 100, timeStamp: const Duration(milliseconds: 200));
      expect(position.pixels, lessThan(152));
      await tester.pump(const Duration(milliseconds: 45));
      expect(position.pixels, inExclusiveRange(52, 152));
      await tester.pumpAndSettle();
      expect(position.pixels, closeTo(152, 0.01));
    },
    variant: desktopVariants,
  );

  testWidgets('reduced motion preserves immediate wheel scrolling', (
    tester,
  ) async {
    final dispatcher = tester.binding.platformDispatcher;
    dispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
      disableAnimations: true,
    );
    addTearDown(dispatcher.clearAccessibilityFeaturesTestValue);
    await pumpList(tester);
    final position = tester
        .state<ScrollableState>(find.byType(Scrollable))
        .position;
    await wheel(tester, 100);
    expect(position.pixels, 100);
  }, variant: desktopVariants);

  testWidgets('mobile platforms keep native wheel handling', (tester) async {
    await pumpList(tester);
    final position = tester
        .state<ScrollableState>(find.byType(Scrollable))
        .position;
    await wheel(tester, 100);
    expect(position.pixels, 100);
  }, variant: mobileVariants);

  testWidgets('CalmDialogSurface smoothly wheels even when mounted directly', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: CalmTheme.build(brightness: Brightness.light),
        home: const Scaffold(
          body: SizedBox(
            height: 300,
            child: CalmDialogSurface(
              title: 'Dialog',
              body: SizedBox(height: 1200, width: 200),
            ),
          ),
        ),
      ),
    );

    final scrollable = find.descendant(
      of: find.byType(CalmDialogSurface),
      matching: find.byType(Scrollable),
    );
    final position = tester.state<ScrollableState>(scrollable).position;
    await wheel(tester, 100, target: scrollable);
    await tester.pump(const Duration(milliseconds: 45));
    expect(position.pixels, inExclusiveRange(0, 100));
    await tester.pumpAndSettle();
    expect(position.pixels, closeTo(100, 0.01));
  }, variant: desktopVariants);

  testWidgets('narrow showCalmSheet smoothly wheels on desktop', (
    tester,
  ) async {
    final view = tester.view;
    view.devicePixelRatio = 1;
    view.physicalSize = const Size(480, 720);
    addTearDown(view.reset);

    late BuildContext rootContext;
    await tester.pumpWidget(
      MaterialApp(
        theme: CalmTheme.build(brightness: Brightness.light),
        home: Builder(
          builder: (context) {
            rootContext = context;
            return const Scaffold(body: SizedBox.expand());
          },
        ),
      ),
    );

    showCalmSheet<void>(
      rootContext,
      title: 'Sheet',
      builder: (_) => const SizedBox(height: 1200, width: 200),
    );
    await tester.pumpAndSettle();

    final scrollable = find.descendant(
      of: find.byType(CalmDialogSurface),
      matching: find.byType(Scrollable),
    );
    final position = tester.state<ScrollableState>(scrollable).position;
    await wheel(tester, 100, target: scrollable);
    await tester.pump(const Duration(milliseconds: 45));
    expect(position.pixels, inExclusiveRange(0, 100));
    await tester.pumpAndSettle();
    expect(position.pixels, closeTo(100, 0.01));
  }, variant: desktopVariants);

  testWidgets(
    'sibling lists in CalmPageScaffold do not share PrimaryScrollController',
    (tester) async {
      final leftKey = GlobalKey();
      final rightKey = GlobalKey();

      await tester.pumpWidget(
        MaterialApp(
          theme: CalmTheme.build(brightness: Brightness.light),
          home: CalmPageScaffold(
            title: 'Split',
            body: Row(
              children: [
                Expanded(
                  child: ListView.builder(
                    key: leftKey,
                    itemExtent: 40,
                    itemCount: 100,
                    itemBuilder: (_, index) => Text('Left $index'),
                  ).withDesktopWheel(),
                ),
                Expanded(
                  child: ListView.builder(
                    key: rightKey,
                    itemExtent: 40,
                    itemCount: 100,
                    itemBuilder: (_, index) => Text('Right $index'),
                  ).withDesktopWheel(),
                ),
              ],
            ),
          ),
        ),
      );

      final leftScrollable = find.descendant(
        of: find.byKey(leftKey),
        matching: find.byType(Scrollable),
      );
      final rightScrollable = find.descendant(
        of: find.byKey(rightKey),
        matching: find.byType(Scrollable),
      );
      final leftPosition = tester
          .state<ScrollableState>(leftScrollable)
          .position;
      final rightPosition = tester
          .state<ScrollableState>(rightScrollable)
          .position;

      await wheel(tester, 120, target: leftScrollable);
      await tester.pump(const Duration(milliseconds: 45));
      expect(leftPosition.pixels, inExclusiveRange(0, 120));
      expect(rightPosition.pixels, 0);
      await tester.pumpAndSettle();
      expect(leftPosition.pixels, closeTo(120, 0.01));

      await wheel(tester, 80, target: rightScrollable);
      await tester.pumpAndSettle();
      expect(rightPosition.pixels, closeTo(80, 0.01));
    },
    variant: desktopVariants,
  );

  testWidgets(
    'nested vertical scrollable wheels independently without blocking outer list',
    (tester) async {
      final outerKey = GlobalKey();
      final innerKey = GlobalKey();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ListView(
              key: outerKey,
              children: [
                SizedBox(
                  height: 200,
                  child: SingleChildScrollView(
                    key: innerKey,
                    child: const SizedBox(height: 300, width: 200),
                  ).withDesktopWheel(),
                ),
                const SizedBox(height: 1200),
              ],
            ).withDesktopWheel(),
          ),
        ),
      );

      final outerScrollable = find.byType(Scrollable).first;
      final innerScrollable = find.descendant(
        of: find.byKey(innerKey),
        matching: find.byType(Scrollable),
      );
      final outerPosition = tester
          .state<ScrollableState>(outerScrollable)
          .position;
      final innerPosition = tester
          .state<ScrollableState>(innerScrollable)
          .position;

      await wheel(tester, 100, target: innerScrollable);
      await tester.pump(const Duration(milliseconds: 45));
      expect(innerPosition.pixels, inExclusiveRange(0, 100));
      expect(outerPosition.pixels, 0);
      await tester.pumpAndSettle();
      expect(innerPosition.pixels, closeTo(100, 0.01));

      // Inner is now at maxScrollExtent (100); next wheel delegates to outer.
      await wheel(tester, 120, target: innerScrollable);
      await tester.pump(const Duration(milliseconds: 45));
      expect(outerPosition.pixels, inExclusiveRange(0, 120));
      await tester.pumpAndSettle();
      expect(outerPosition.pixels, closeTo(120, 0.01));
    },
    variant: desktopVariants,
  );

  testWidgets(
    'CalmBatchActionBar smoothly translates vertical wheel to horizontal scroll',
    (tester) async {
      await LocaleSettings.setLocale(AppLocale.zhCn);
      await tester.pumpWidget(
        MaterialApp(
          theme: CalmTheme.build(
            brightness: Brightness.light,
            layoutMode: CalmLayoutMode.desktop,
          ),
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 280,
                child: CalmBatchActionBar(
                  selectedCount: 3,
                  onClose: () {},
                  actions: [
                    for (var i = 0; i < 8; i++)
                      CalmButton(
                        label: 'Action $i',
                        variant: CalmButtonVariant.ghost,
                        size: CalmButtonSize.xs,
                        onPressed: () {},
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final scrollable = find.descendant(
        of: find.byType(CalmBatchActionBar),
        matching: find.byType(Scrollable),
      );
      final position = tester.state<ScrollableState>(scrollable).position;
      await wheel(tester, 100, target: scrollable);
      await tester.pump(const Duration(milliseconds: 45));
      expect(position.pixels, inExclusiveRange(0, 100));
      await tester.pumpAndSettle();
      expect(position.pixels, closeTo(100, 0.01));
    },
    variant: desktopVariants,
  );
}
