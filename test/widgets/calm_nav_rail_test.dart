import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/ui/components/nav_frames.dart';
import 'package:zephyr/ui/ui.dart';

void main() {
  const items = [
    CalmNavItem(label: '首页', icon: Icons.home_outlined),
    CalmNavItem(label: '书架', icon: Icons.menu_book_outlined),
    CalmNavItem(label: '发现', icon: Icons.explore_outlined),
  ];

  testWidgets('桌面侧栏实际绘制五个矢量图标，响应鼠标单击、按住和移出', (tester) async {
    expect(await tester.runAsync(() => NavFrames.shared), isNotNull);
    var selected = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: CalmTheme.build(
          brightness: Brightness.light,
          layoutMode: CalmLayoutMode.desktop,
        ),
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, update) => CalmNavRail(
              items: const [
                CalmNavItem(label: '首页', icon: Icons.home_outlined),
                CalmNavItem(label: '云收藏', icon: Icons.cloud_outlined),
                CalmNavItem(label: '书架', icon: Icons.menu_book_outlined),
                CalmNavItem(label: '发现', icon: Icons.explore_outlined),
                CalmNavItem(label: '更多', icon: Icons.apps_outlined),
              ],
              currentIndex: selected,
              fullHeight: true,
              onChanged: (i) => update(() => selected = i),
            ),
          ),
        ),
      ),
    );
    // 等 FutureBuilder 收到真实事件循环中的资源回调。
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();
    final icons = find.byType(NavFrameIcon);
    expect(
      find.descendant(of: icons, matching: find.byType(CustomPaint)),
      findsNWidgets(5),
    );
    double frame(int i) =>
        tester.widget<NavFrameIcon>(icons.at(i)).animation.value;
    double scale(int i) => tester
        .widget<AnimatedScale>(
          find.ancestor(of: icons.at(i), matching: find.byType(AnimatedScale)),
        )
        .scale;
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer();
    await mouse.down(tester.getCenter(find.text('更多')));
    await mouse.up();
    await tester.pump();
    expect(selected, 4);
    await tester.pump(const Duration(milliseconds: 100));
    expect(frame(4), inExclusiveRange(0, 1));
    await tester.pumpAndSettle();
    await mouse.down(tester.getCenter(icons.at(4)));
    await tester.pump();
    expect(scale(4), .9);
    await mouse.up();
    await tester.pump();
    expect(scale(4), 1);
    expect(frame(4), 1);

    await mouse.down(tester.getCenter(icons.at(1)));
    await tester.pump(NavFrames.hold);
    expect(scale(1), .9);
    expect(selected, 4);
    await mouse.up();
    await tester.pump();
    expect(selected, 1);
    expect(frame(1), NavFrames.afterHold);
    await tester.pumpAndSettle();
    await mouse.down(tester.getCenter(icons.at(2)));
    await tester.pump(NavFrames.hold);
    await mouse.moveBy(const Offset(100, 0));
    await mouse.up();
    await mouse.removePointer();
    await tester.pumpAndSettle();
    expect(selected, 1);
    expect(scale(2), 1);
  });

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
            theme: CalmTheme.build(
              brightness: Brightness.light,
              layoutMode: CalmLayoutMode.desktop,
            ),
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
          theme: CalmTheme.build(
            brightness: Brightness.light,
            layoutMode: CalmLayoutMode.desktop,
          ),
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

  testWidgets(
    'fullHeight CalmNavRail uses larger tablet width, icon, pill, label, and touch target',
    (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      tester.view.display.devicePixelRatio = 2.0;
      tester.view.devicePixelRatio = 2.0;
      tester.view.display.size = const Size(2560, 1600);
      tester.view.physicalSize = const Size(2560, 1600);
      addTearDown(tester.view.reset);

      var selected = 1;
      const safePadding = EdgeInsets.fromLTRB(24, 40, 0, 20);

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(1280, 800),
            padding: safePadding,
          ),
          child: MaterialApp(
            theme: CalmTheme.build(
              brightness: Brightness.light,
              layoutMode: CalmLayoutMode.tablet,
            ),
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
                        width: 48,
                        height: 48,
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
      expect(railRect.width, 80 + safePadding.left);

      final pillRect = tester.getRect(find.byType(AnimatedContainer).first);
      expect(pillRect.width, 58);
      expect(pillRect.height, 34);

      final icon = tester.widget<Icon>(find.byType(Icon).first);
      expect(icon.size, 24);

      final label = tester.widget<Text>(find.text('首页'));
      expect(label.style?.fontSize, CalmMetrics.tablet.navLabel);

      final firstItemRect = tester.getRect(find.text('首页'));
      expect(firstItemRect.top, greaterThanOrEqualTo(safePadding.top + 12));

      final footerRect = tester.getRect(
        find.byKey(const ValueKey('rail-footer')),
      );
      expect(
        footerRect.bottom,
        lessThanOrEqualTo(800 - safePadding.bottom - 12),
      );

      // 点击接近单元格右侧边缘（超出胶囊宽度范围）也应命中整行热区。
      await tester.tapAt(Offset(railRect.right - 8, pillRect.center.dy));
      await tester.pump();
      expect(selected, 0);
    },
  );

  testWidgets('floating CalmNavRail uses 80px width on tablet', (tester) async {
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          size: Size(1280, 800),
          padding: EdgeInsets.fromLTRB(24, 40, 0, 20),
        ),
        child: MaterialApp(
          theme: CalmTheme.build(
            brightness: Brightness.light,
            layoutMode: CalmLayoutMode.tablet,
          ),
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
    expect(railRect.width, 80);
  });
}
