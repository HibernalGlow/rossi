import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/page/comic_read/widgets/navigation/vertical_pull_navigator.dart';

import '../support/global_setting_test_helper.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await LocaleSettings.setLocale(AppLocale.zhCn);
  });

  setUp(() {
    resetGlobalSettingForTest();
  });

  testWidgets('havePrev 为 false 时加载到最后一章（haveNext 从 true 变为 false）不重置列表滚动位置', (
    tester,
  ) async {
    final scrollController = ScrollController();
    addTearDown(scrollController.dispose);

    Widget buildApp({required bool havePrev, required bool haveNext}) {
      return ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: VerticalPullNavigator(
              havePrev: havePrev,
              haveNext: haveNext,
              onPrev: () async {},
              onNext: () async {},
              builder: (context, physics) {
                return ListView.builder(
                  controller: scrollController,
                  physics: physics,
                  itemExtent: 300,
                  itemCount: 30,
                  itemBuilder: (_, index) =>
                      SizedBox(height: 300, child: Text('Item $index')),
                );
              },
            ),
          ),
        ),
      );
    }

    // 模拟从第 1 话开始连续阅读：havePrev = false, haveNext = true。
    await tester.pumpWidget(buildApp(havePrev: false, haveNext: true));
    await tester.pumpAndSettle();

    scrollController.jumpTo(1500.0);
    await tester.pumpAndSettle();
    expect(scrollController.offset, 1500.0);

    // 模拟到达最后一话，haveNext 变为 false，havePrev 仍为 false。
    await tester.pumpWidget(buildApp(havePrev: false, haveNext: false));
    await tester.pumpAndSettle();

    expect(scrollController.offset, 1500.0);
  });

  testWidgets('haveNext 为 false 时加载到第一话（havePrev 从 true 变为 false）不重置列表滚动位置', (
    tester,
  ) async {
    final scrollController = ScrollController();
    addTearDown(scrollController.dispose);

    Widget buildApp({required bool havePrev, required bool haveNext}) {
      return ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: VerticalPullNavigator(
              havePrev: havePrev,
              haveNext: haveNext,
              onPrev: () async {},
              onNext: () async {},
              builder: (context, physics) {
                return ListView.builder(
                  controller: scrollController,
                  physics: physics,
                  itemExtent: 300,
                  itemCount: 30,
                  itemBuilder: (_, index) =>
                      SizedBox(height: 300, child: Text('Item $index')),
                );
              },
            ),
          ),
        ),
      );
    }

    await tester.pumpWidget(buildApp(havePrev: true, haveNext: false));
    await tester.pumpAndSettle();

    scrollController.jumpTo(1200.0);
    await tester.pumpAndSettle();
    expect(scrollController.offset, 1200.0);

    await tester.pumpWidget(buildApp(havePrev: false, haveNext: false));
    await tester.pumpAndSettle();

    expect(scrollController.offset, 1200.0);
  });
}
