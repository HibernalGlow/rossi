import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/page/comic_info/json/normal/normal_comic_all_info.dart';
import 'package:zephyr/page/comic_info/widgets/all_chip.dart';
import 'package:venire_design_system/venire_design_system.dart';

void main() {
  Widget wrapApp({
    required Size size,
    required CalmLayoutMode layoutMode,
    TextScaler textScaler = TextScaler.noScaling,
  }) {
    const metadata = ComicInfoMetadata(
      type: 'tags',
      name: '标签',
      value: [
        ComicInfoActionItem(name: '无H内容'),
        ComicInfoActionItem(name: '恋爱'),
        ComicInfoActionItem(name: 'OK'),
      ],
    );

    return MediaQuery(
      data: MediaQueryData(size: size, textScaler: textScaler),
      child: MaterialApp(
        theme: CalmTheme.build(
          brightness: Brightness.light,
          layoutMode: layoutMode,
        ),
        home: const Scaffold(
          body: Padding(
            padding: EdgeInsets.all(16),
            child: AllChipWidget(
              comicId: 'c1',
              metadata: metadata,
              from: 'src',
            ),
          ),
        ),
      ),
    );
  }

  void expectAligned(WidgetTester tester, {required double expectedHeight}) {
    final labelTextRect = tester.getRect(find.text('标签'));
    final tagTextRect = tester.getRect(find.text('无H内容'));
    final asciiTagTextRect = tester.getRect(find.text('OK'));

    final labelChipRect = tester.getRect(
      find
          .ancestor(of: find.text('标签'), matching: find.byType(Container))
          .first,
    );
    final tagChipRect = tester.getRect(
      find
          .ancestor(
            of: find.text('无H内容'),
            matching: find.byType(AnimatedContainer),
          )
          .first,
    );

    expect(labelChipRect.height, closeTo(expectedHeight, 0.01));
    expect(tagChipRect.height, closeTo(expectedHeight, 0.01));
    expect(labelChipRect.top, closeTo(tagChipRect.top, 0.01));
    expect(labelChipRect.bottom, closeTo(tagChipRect.bottom, 0.01));

    expect(labelTextRect.center.dy, closeTo(tagTextRect.center.dy, 0.01));
    expect(labelTextRect.center.dy, closeTo(asciiTagTextRect.center.dy, 0.01));
  }

  group('AllChipWidget chip alignment', () {
    testWidgets('label chip and clickable chips align on desktop', (
      tester,
    ) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      tester.view.display.size = const Size(1920, 1080);
      tester.view.display.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(1200, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        wrapApp(
          size: const Size(1200, 800),
          layoutMode: CalmLayoutMode.desktop,
        ),
      );

      expectAligned(tester, expectedHeight: 26);
    });

    testWidgets('label chip and clickable chips align on phone', (
      tester,
    ) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      tester.view.display.size = const Size(1170, 2532);
      tester.view.display.devicePixelRatio = 3.0;
      tester.view.physicalSize = const Size(1170, 2532);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        wrapApp(size: const Size(390, 844), layoutMode: CalmLayoutMode.phone),
      );

      expectAligned(tester, expectedHeight: CalmMetrics.phone.chipHeight);
    });

    testWidgets('label chip and clickable chips align under large text scale', (
      tester,
    ) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      tester.view.display.size = const Size(1920, 1080);
      tester.view.display.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(1200, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        wrapApp(
          size: const Size(1200, 800),
          layoutMode: CalmLayoutMode.desktop,
          textScaler: const TextScaler.linear(2.0),
        ),
      );

      final labelChipRect = tester.getRect(
        find
            .ancestor(of: find.text('标签'), matching: find.byType(Container))
            .first,
      );
      final tagChipRect = tester.getRect(
        find
            .ancestor(
              of: find.text('无H内容'),
              matching: find.byType(AnimatedContainer),
            )
            .first,
      );
      expect(labelChipRect.height, closeTo(tagChipRect.height, 0.01));
      expect(
        tester.getRect(find.text('标签')).center.dy,
        closeTo(tester.getRect(find.text('无H内容')).center.dy, 0.01),
      );
    });
  });
}
