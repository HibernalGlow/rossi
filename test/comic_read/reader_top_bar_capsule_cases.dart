part of 'reader_top_bar_layout_test.dart';

void _registerCapsuleLayoutCases() {
  for (final width in [
    320.0,
    519.0,
    520.0,
    600.0,
    720.0,
    880.0,
    1060.0,
    1099.0,
    1100.0,
    1280.0,
    1440.0,
  ]) {
    for (final scale in [1.0, 1.3]) {
      testWidgets('超分与翻译同时显示 $width 字号 $scale', (tester) async {
        await _paintBar(
          tester,
          width,
          height: 800,
          withTranslation: true,
          textScale: scale,
        );
        final translate = find.byKey(
          const ValueKey('reader-translate-status-capsule'),
        );
        final upscale = find.byKey(
          const ValueKey('reader-upscale-status-capsule'),
        );
        final bar = tester.widget<ReaderOnlineUpscaleChip>(
          find.byType(ReaderOnlineUpscaleChip),
        );
        for (final finder in [translate, upscale]) {
          expect(finder, findsOneWidget);
          final control = tester.widget<VenireSwipeToggleCapsule>(finder);
          expect(
            control.swipeAxis,
            bar.availableWidth < 520 ? Axis.vertical : Axis.horizontal,
          );
          expect(control.semanticLabel, isNotEmpty);
          expect(tester.getSize(finder).height, greaterThanOrEqualTo(44));
        }
        expect(
          tester.getRect(translate).overlaps(tester.getRect(upscale)),
          isFalse,
        );
        expect(
          find.descendant(
            of: translate,
            matching: find.text(t.reader.tabTranslate),
          ),
          bar.availableWidth >= 560 ? findsOneWidget : findsNothing,
        );
        expect(tester.takeException(), isNull);
        if (scale == 1) await _captureTop(tester, 'top-${width.toInt()}');
      });
    }
  }

  testWidgets('深色顶栏预览', (tester) async {
    await _paintBar(
      tester,
      600,
      height: 800,
      withTranslation: true,
      dark: true,
    );
    expect(tester.takeException(), isNull);
    await _captureTop(tester, 'top-dark-600');
  });
}

Future<void> _captureTop(WidgetTester tester, String name) async {
  const directory = String.fromEnvironment('READER_TOP_BAR_PREVIEW_DIR');
  if (directory.isEmpty) return;
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(const ValueKey('reader-top-bar-preview')),
  );
  final savedShadows = debugDisableShadows;
  try {
    debugDisableShadows = false;
    void repaint(RenderObject object) {
      object.visitChildren(repaint);
      object.markNeedsPaint();
    }

    repaint(boundary);
    await tester.pump();
    await tester.runAsync(() async {
      final image = await boundary.toImage();
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      await Directory(directory).create(recursive: true);
      await File('$directory/$name.png')
          .writeAsBytes(data!.buffer.asUint8List());
      image.dispose();
    });
  } finally {
    debugDisableShadows = savedShadows;
  }
}
