import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/page/bookshelf/widgets/shelf_drag_selection.dart';

void main() {
  testWidgets(
    'vertical drag from selection handle selects a contiguous range',
    (tester) async {
      const ids = ['a', 'b', 'c', 'd'];
      Set<String> selected = {};
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ShelfDragSelection<String>(
              ids: ids,
              selectionMode: true,
              controller: ScrollController(),
              selected: () => selected,
              onChanged: (value) => selected = value,
              child: Column(
                children: [
                  for (var i = 0; i < ids.length; i++)
                    ShelfDragItem(
                      index: i,
                      child: SizedBox(
                        height: 72,
                        width: double.infinity,
                        child: Text(ids[i]),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      );

      final first = tester.getTopRight(find.text('a')) + const Offset(-8, 8);
      final last = tester.getTopRight(find.text('c')) + const Offset(-8, 8);
      await tester.dragFrom(first, last - first, touchSlopY: 1);
      await tester.pump();

      expect(selected, {'a', 'b', 'c'});
    },
  );

  testWidgets('drag range preserves the initial selection outside the range', (
    tester,
  ) async {
    const ids = ['a', 'b', 'c', 'd'];
    Set<String> selected = {'d'};
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ShelfDragSelection<String>(
            ids: ids,
            selectionMode: true,
            controller: ScrollController(),
            selected: () => selected,
            onChanged: (value) => selected = value,
            child: Column(
              children: [
                for (var i = 0; i < ids.length; i++)
                  ShelfDragItem(
                    index: i,
                    child: SizedBox(
                      height: 72,
                      width: double.infinity,
                      child: Text(ids[i]),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );

    final first = tester.getTopRight(find.text('a')) + const Offset(-8, 8);
    final last = tester.getTopRight(find.text('c')) + const Offset(-8, 8);
    await tester.dragFrom(first, last - first, touchSlopY: 1);
    await tester.pump();

    expect(selected, {'a', 'b', 'c', 'd'});
  });
}
