import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:venire_design_system/venire_design_system.dart';

void main() {
  testWidgets('切换书架标签后选中线完整绘制在栏内', (tester) async {
    const labels = ['收藏', '历史', '下载'];
    const key = ValueKey('tab bar');
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DefaultTabController(
            length: labels.length,
            child: Builder(
              builder: (context) {
                return RepaintBoundary(
                  key: key,
                  child: CalmUnderlineTabBar(
                    controller: DefaultTabController.of(context),
                    labels: labels,
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );

    final bar = find.byKey(key);
    final accent = tester.element(bar).calm.accent.toARGB32();
    for (final label in labels) {
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
      final boundary = tester.renderObject<RenderRepaintBoundary>(bar);
      final x =
          ((tester.getCenter(find.text(label)).dx - tester.getTopLeft(bar).dx) *
                  2)
              .round();
      await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 2);
        try {
          final data = (await image.toByteData(
            format: ui.ImageByteFormat.rawRgba,
          ))!;
          final rows = <int>[];
          for (var y = image.height - 20; y < image.height; y++) {
            final offset = (y * image.width + x) * 4;
            if (data.getUint32(offset) == ((accent << 8) & 0xffffffff | 0xff)) {
              rows.add(y);
            }
          }
          expect(rows.length, 6); // 3 个逻辑像素
          expect(rows.last, lessThan(image.height - 1));
        } finally {
          image.dispose();
        }
      });
    }
  });
}
