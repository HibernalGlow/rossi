import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/provider/comic_follow_provider.dart';
import 'package:zephyr/provider/global_setting_provider.dart';
import 'package:zephyr/provider/search_subscription_provider.dart';
import 'package:zephyr/page/more/widgets/settings.dart';
import 'package:zephyr/page/setting/global/appearance_setting_page.dart';
import 'package:zephyr/page/setting/global/content_network_setting_page.dart';

import '../support/global_setting_test_helper.dart';

/// 测试用 Notifier：跳过真实数据库加载（这些用例没有初始化数据库）。
class _TestComicFollowNotifier extends ComicFollowNotifier {
  @override
  Future<void> loadFromDatabase() async {}
}

class _TestSearchSubscriptionNotifier extends SearchSubscriptionNotifier {
  @override
  Future<void> loadFromDatabase() async {}
}

/// 覆写内存里的搜索书签开关（没有数据库，不落盘）。
void setShowSearchBookmark(GlobalSettingStore store, bool value) {
  store.updateState((current) => current.copyWith(showSearchBookmark: value));
}

void main() {
  Future<void> pumpMore(WidgetTester tester, GlobalSettingStore store) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          comicFollowNotifierProvider.overrideWith(
            _TestComicFollowNotifier.new,
          ),
          searchSubscriptionNotifierProvider.overrideWith(
            _TestSearchSubscriptionNotifier.new,
          ),
          searchSubscriptionLoadOnCreateProvider.overrideWithValue(false),
        ],
        child: const MaterialApp(
          home: Scaffold(body: SingleChildScrollView(child: SettingsWidget())),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('更多页搜索书签入口跟随开关显示/隐藏', (tester) async {
    await LocaleSettings.setLocale(AppLocale.zhCn);
    final store = resetGlobalSettingForTest();

    await pumpMore(tester, store);
    expect(find.text(t.searchBookmark.title), findsOneWidget);

    setShowSearchBookmark(store, false);
    // BlocListener 收到流事件后 setState，第二帧才反映到树。
    await tester.pump();
    await tester.pump();
    expect(find.text(t.searchBookmark.title), findsNothing);

    setShowSearchBookmark(store, true);
    await tester.pump();
    await tester.pump();
    expect(find.text(t.searchBookmark.title), findsOneWidget);
  });

  testWidgets('外观设置页开关可切换 showSearchBookmark', (tester) async {
    await LocaleSettings.setLocale(AppLocale.zhCn);
    final store = resetGlobalSettingForTest();
    await tester.pumpWidget(
      ProviderScope(child: const MaterialApp(home: AppearanceSettingPage())),
    );

    await tester.scrollUntilVisible(
      find.text(t.settings.showSearchBookmark),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.text(t.settings.showSearchBookmark));
    // ensureVisible 只改滚动位置，需要一帧重新布局后条目才真正落到屏内。
    await tester.pumpAndSettle();
    // Keep the row below the pinned settings app bar.
    await tester.drag(find.byType(ListView).first, const Offset(0, 180));
    await tester.pumpAndSettle();
    expect(find.text(t.settings.showSearchBookmark), findsOneWidget);
    await tester.tap(find.text(t.settings.showSearchBookmark));
    await tester.pump();
    expect(store.state.showSearchBookmark, isFalse);
  });

  testWidgets('内容与网络页的找回页数随开关隐藏', (tester) async {
    await LocaleSettings.setLocale(AppLocale.zhCn);
    final store = resetGlobalSettingForTest();
    await tester.pumpWidget(
      ProviderScope(
        child: const MaterialApp(home: ContentNetworkSettingPage()),
      ),
    );

    await tester.scrollUntilVisible(
      find.text(t.searchBookmark.probePages),
      300,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    expect(find.text(t.searchBookmark.probePages), findsOneWidget);
    setShowSearchBookmark(store, false);
    await tester.pump();
    await tester.pump();
    expect(find.text(t.searchBookmark.probePages), findsNothing);
  });
}
