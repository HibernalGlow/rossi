import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/page/discover/view/plugin_order_dialog.dart';
import 'package:zephyr/plugin/plugin_registry_service.dart';

void main() {
  testWidgets('拖动插件保留圆角行，放下后顺序更新', (tester) async {
    final date = DateTime.utc(2026);
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: PluginOrderDialog(
              initialPlugins: [
                for (final name in ['A', 'B', 'C'])
                  PluginRuntimeState(
                    uuid: name,
                    version: '1',
                    isEnabled: true,
                    isDeleted: false,
                    debug: false,
                    debugUrl: null,
                    lastLoadSuccess: true,
                    lastLoadError: null,
                    sortOrder: null,
                    insertedAt: date,
                    updatedAt: date,
                    deletedAt: null,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    final handles = find.byType(ReorderableDragStartListener);
    final start = tester.getCenter(handles.first);
    final end = tester.getCenter(handles.last);
    final drag = await tester.startGesture(start);
    await drag.moveBy(const Offset(0, 24));
    await tester.pump();
    await drag.moveTo(end + const Offset(0, 8));
    await tester.pump(const Duration(milliseconds: 300));
    final row = find.text('A');
    final material = find
        .ancestor(of: row, matching: find.byType(Material))
        .first;
    expect(tester.widget<Material>(material).type, MaterialType.transparency);
    await drag.up();
    await tester.pumpAndSettle();
    expect(
      tester.getCenter(row).dy,
      greaterThan(tester.getCenter(find.text('B')).dy),
    );
  });
}
