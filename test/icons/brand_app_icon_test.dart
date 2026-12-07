// 品牌图标两种样式都只消费宿主 ColorScheme：换种子色 / 明暗必须真的改变像素，
// 且两种样式画出来的东西不同（防止 expressive 悄悄退化成 wolf）。
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/icons/icons.dart';

Future<List<int>> _paint(
  CustomPainter painter, {
  double size = 96,
}) async {
  final recorder = ui.PictureRecorder();
  painter.paint(Canvas(recorder), Size(size, size));
  final image = await recorder.endRecording().toImage(
    size.toInt(),
    size.toInt(),
  );
  final bytes = await image.toByteData();
  return bytes!.buffer.asUint8List();
}

void main() {
  test('wolf 与 expressive 画出不同的图形', () async {
    final scheme = ColorScheme.fromSeed(seedColor: const Color(0xFF8B4148));

    final wolf = await _paint(
      BrandAppIconPainter(
        foregroundColor: scheme.primary,
        backgroundColor: scheme.primaryContainer,
        borderColor: scheme.primary.withValues(alpha: 0.24),
      ),
    );
    final expressive = await _paint(
      ExpressiveBrandAppIconPainter(
        scheme: scheme,
        borderColor: scheme.primary.withValues(alpha: 0.24),
      ),
    );

    expect(wolf, isNotEmpty);
    expect(expressive, isNotEmpty);
    expect(wolf, isNot(equals(expressive)));
  });

  test('expressive 样式跟随种子色与明暗模式，不写死品牌色', () async {
    Future<List<int>> pixelsFor(Color seed, Brightness brightness) {
      final scheme = ColorScheme.fromSeed(
        seedColor: seed,
        brightness: brightness,
      );
      return _paint(
        ExpressiveBrandAppIconPainter(
          scheme: scheme,
          borderColor: scheme.primary.withValues(alpha: 0.24),
        ),
      );
    }

    final darkA = await pixelsFor(const Color(0xFF8B4148), Brightness.dark);
    final darkB = await pixelsFor(const Color(0xFF2E6B4E), Brightness.dark);
    final lightA = await pixelsFor(const Color(0xFF8B4148), Brightness.light);

    expect(darkA, isNot(equals(darkB)));
    expect(darkA, isNot(equals(lightA)));
  });

  testWidgets('styleOverride 为 null 时跟随 AppIconController', (tester) async {
    AppIconController.instance.debugResetForTest(
      systemIcon: RossiAppIconStyle.wolf,
      internalIconMode: RossiInternalIconMode.followSystem,
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(
          useMaterial3: true,
          colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF8B4148)),
        ),
        home: const Scaffold(body: Center(child: BrandAppIcon(size: 96))),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<CustomPaint>(
            find.descendant(
              of: find.byType(BrandAppIcon),
              matching: find.byType(CustomPaint),
            ),
          )
          .painter,
      isA<BrandAppIconPainter>(),
    );

    AppIconController.instance.setInternalIconMode(
      RossiInternalIconMode.expressive,
    );
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<CustomPaint>(
            find.descendant(
              of: find.byType(BrandAppIcon),
              matching: find.byType(CustomPaint),
            ),
          )
          .painter,
      isA<ExpressiveBrandAppIconPainter>(),
    );

    AppIconController.instance.debugResetForTest();
  });
}
