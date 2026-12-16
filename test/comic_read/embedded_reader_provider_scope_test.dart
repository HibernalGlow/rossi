import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zephyr/service/reader/embedded_rossi_riverpod_scope.dart';

void main() {
  testWidgets('embedded reader scope supports Consumer descendants', (
    tester,
  ) async {
    final valueProvider = Provider<String>((ref) => 'scope available');

    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: EmbeddedRossiRiverpodScope(
          child: Consumer(
            builder: (context, ref, child) => Text(ref.watch(valueProvider)),
          ),
        ),
      ),
    );

    expect(find.text('scope available'), findsOneWidget);
  });
}
