import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/reader/bilingual_dialogue_panel.dart';
import 'package:zephyr/service/ocr/translated_page_layer.dart';

void main() {
  const sampleLayer = TranslatedPageLayer(
    pageWidth: 1000,
    pageHeight: 1500,
    boxes: [
      TranslatedBox(
        quad: [10, 10, 100, 10, 100, 200, 10, 200],
        source: 'おはようございます',
        text: '早上好',
      ),
      TranslatedBox(
        quad: [200, 10, 300, 10, 300, 200, 200, 200],
        source: '今日はいい天気ですね',
        text: '今天天气真不错呢',
        truncated: true,
      ),
    ],
  );

  testWidgets('桌面侧栏模式：展示原文与译文，支持隐藏原文与选中回调', (tester) async {
    int? selected;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: BilingualDialoguePanel(
            layer: sampleLayer,
            layout: BilingualPanelLayout.sidebar,
            onSelectBox: (idx) => selected = idx,
          ),
        ),
      ),
    );

    expect(find.text('本页台词（2）'), findsOneWidget);
    expect(find.text('おはようございます'), findsOneWidget);
    expect(find.text('早上好'), findsOneWidget);
    expect(find.text('识别截断'), findsOneWidget);

    await tester.tap(find.text('隐藏原文'));
    await tester.pump();
    expect(find.text('おはようございます'), findsNothing);
    expect(find.text('早上好'), findsOneWidget);

    await tester.tap(find.text('今天天气真不错呢'));
    await tester.pump();
    expect(selected, 1);
  });

  testWidgets('移动端底部大字条模式：逐条前后切换气泡译文', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: BilingualDialoguePanel(
            layer: sampleLayer,
            layout: BilingualPanelLayout.bottomBar,
          ),
        ),
      ),
    );

    expect(find.text('1 / 2'), findsOneWidget);
    expect(find.text('早上好'), findsOneWidget);

    await tester.tap(find.byType(IconButton).last);
    await tester.pump();
    expect(find.text('2 / 2'), findsOneWidget);
    expect(find.text('今天天气真不错呢'), findsOneWidget);
  });
}
