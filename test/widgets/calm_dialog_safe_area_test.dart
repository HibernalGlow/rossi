import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:venire_design_system/venire_design_system.dart';

void main() {
  testWidgets('手机标签页的弹窗贴底，并避让系统栏和键盘', (tester) async {
    final view = tester.view;
    view.devicePixelRatio = 1;
    view.physicalSize = const Size(400, 800);
    view.padding = const FakeViewPadding(top: 30, bottom: 24);
    view.viewPadding = const FakeViewPadding(top: 30, bottom: 24);
    addTearDown(view.reset);

    late BuildContext tabContext;
    await tester.pumpWidget(
      MaterialApp(
        theme: CalmTheme.build(brightness: Brightness.light),
        home: Scaffold(
          bottomNavigationBar: const SizedBox(height: 80),
          body: Navigator(
            onGenerateRoute: (_) => MaterialPageRoute<void>(
              builder: (context) {
                tabContext = context;
                return const SizedBox.expand();
              },
            ),
          ),
        ),
      ),
    );
    final result = showCalmDialog<bool>(
      tabContext,
      title: '筛选',
      bodyBuilder: (_) => const SizedBox(height: 1000),
      actionsBuilder: (context) => [
        CalmButton(
          label: '应用',
          onPressed: () => Navigator.of(context).pop(true),
        ),
      ],
    );
    await tester.pumpAndSettle();

    final sheet = find.byType(CalmDialogSurface);
    final apply = find.widgetWithText(CalmButton, '应用');
    expect(tester.getRect(sheet).top, 30);
    expect(tester.getRect(sheet).bottom, 800);
    expect(tester.getRect(apply).bottom, lessThanOrEqualTo(800 - 24));

    view.padding = const FakeViewPadding(top: 30);
    view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pumpAndSettle();
    expect(tester.getRect(sheet).bottom, 500);
    await tester.tap(apply);
    await tester.pumpAndSettle();
    expect(await result, isTrue);
  });
}
