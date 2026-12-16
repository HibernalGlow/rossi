import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:venire_design_system/venire_design_system.dart';

void main() {
  const items = [
    CalmNavItem(label: '首页', icon: Icons.home_outlined),
    CalmNavItem(label: '书架', icon: Icons.menu_book_outlined),
    CalmNavItem(label: '发现', icon: Icons.explore_outlined),
  ];

  testWidgets(
    'fullHeight CalmNavRail insets content below status bar and above bottom bar while keeping surface edge-to-edge',
    (tester) async {
      tester.view.physicalSize = const Size(900, 700);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      var selected = 1;
      const safePadding = EdgeInsets.fromLTRB(24, 40, 0, 20);

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(900, 700),
            padding: safePadding,
          ),
          child: MaterialApp(
            theme: CalmTheme.build(brightness: Brightness.light),
            home: StatefulBuilder(
              builder: (context, setState) => Scaffold(
                body: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    CalmNavRail(
                      items: items,
                      currentIndex: selected,
                      fullHeight: true,
                      onChanged: (i) => setState(() => selected = i),
                      footer: const SizedBox(
                        key: ValueKey('rail-footer'),
                        width: 32,
                        height: 32,
                      ),
                    ),
                    const Expanded(child: SizedBox()),
                  ],
                ),
              ),
            ),
          ),
        ),
      );

      final railRect = tester.getRect(find.byType(CalmNavRail));
      expect(railRect.top, 0);
      expect(railRect.bottom, 700);
      expect(railRect.left, 0);
      expect(railRect.width, 64 + safePadding.left);

      final firstItemRect = tester.getRect(find.text('首页'));
      expect(firstItemRect.top, greaterThanOrEqualTo(safePadding.top + 8));
      expect(firstItemRect.left, greaterThanOrEqualTo(safePadding.left));

      final footerRect = tester.getRect(
        find.byKey(const ValueKey('rail-footer')),
      );
      expect(
        footerRect.bottom,
        lessThanOrEqualTo(700 - safePadding.bottom - 8),
      );

      await tester.tap(find.text('首页'));
      await tester.pump();
      expect(selected, 0);
    },
  );

  testWidgets('floating CalmNavRail does not add MediaQuery safe padding', (
    tester,
  ) async {
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          size: Size(900, 700),
          padding: EdgeInsets.fromLTRB(24, 40, 0, 20),
        ),
        child: MaterialApp(
          theme: CalmTheme.build(brightness: Brightness.light),
          home: Scaffold(
            body: Center(
              child: CalmNavRail(
                items: items,
                currentIndex: 0,
                onChanged: (_) {},
              ),
            ),
          ),
        ),
      ),
    );

    final railRect = tester.getRect(find.byType(CalmNavRail));
    expect(railRect.width, 64);
  });
}
