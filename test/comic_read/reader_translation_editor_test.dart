import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/page/comic_read/widgets/chrome/top/reader_translation_editor.dart';
import 'package:zephyr/service/ocr/translated_page_layer.dart';
import 'package:zephyr/widgets/popup_panel.dart';

const _page = TranslatedPageLayer(
  pageWidth: 100,
  pageHeight: 100,
  boxes: [
    TranslatedBox(
      quad: [4, 4, 42, 4, 42, 40, 4, 40],
      source: 'First line',
      text: 'First translation',
    ),
    TranslatedBox(
      quad: [50, 50, 90, 50, 90, 90, 50, 90],
      source: 'Second line',
      text: 'Second translation',
    ),
  ],
);

void main() {
  testWidgets('apply sends only the selected block; cancel writes nothing', (
    tester,
  ) async {
    final confirmed = <({int box, String text})>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                final result = await showPopupPanel<({int box, String text})>(
                  context: context,
                  builder: (_) =>
                      const ReaderTranslationEditPanel(layer: _page),
                );
                if (result != null) confirmed.add(result);
              },
              child: const Text('Open editor'),
            ),
          ),
        ),
      ),
    );

    Future<void> openEditor() async {
      await tester.tap(find.text('Open editor'));
      await tester.pumpAndSettle();
      expect(find.text(t.ocr.editCurrentTranslation), findsOneWidget);
    }

    await openEditor();
    expect(find.text('First translation'), findsOneWidget);
    await tester.tap(find.text('1. First line'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('2. Second line').last);
    await tester.pumpAndSettle();
    expect(find.text('Second translation'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Revised second line');
    await tester.tap(find.text(t.common.apply));
    await tester.pumpAndSettle();
    expect(confirmed, [(box: 1, text: 'Revised second line')]);

    await openEditor();
    await tester.enterText(find.byType(TextField), 'Discarded edit');
    await tester.tap(find.text(t.common.cancel));
    await tester.pumpAndSettle();
    expect(confirmed, hasLength(1));
  });
}
