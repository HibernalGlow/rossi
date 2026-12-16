import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:venire_design_system/venire_design_system.dart';

void main() {
  testWidgets('Calm switch delegates enabled and disabled behavior to Switch', (
    tester,
  ) async {
    var value = false;
    var changes = 0;
    Widget app({required bool enabled}) => MaterialApp(
      home: Scaffold(
        body: Center(
          child: StatefulBuilder(
            builder: (context, setState) => CalmSwitch(
              value: value,
              onChanged: enabled
                  ? (next) => setState(() {
                      value = next;
                      changes++;
                    })
                  : null,
            ),
          ),
        ),
      ),
    );
    await tester.pumpWidget(app(enabled: true));
    final control = find.byType(Switch);
    expect(tester.widget<Switch>(control).value, isFalse);
    await tester.tap(control);
    await tester.pumpAndSettle();
    expect(tester.widget<Switch>(control).value, isTrue);
    expect(changes, 1);

    await tester.pumpWidget(app(enabled: false));
    await tester.tap(control);
    await tester.pumpAndSettle();
    expect(tester.widget<Switch>(control).value, isTrue);
    expect(changes, 1);
  });
}
