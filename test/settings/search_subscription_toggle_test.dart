import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/provider/comic_follow_provider.dart';
import 'package:zephyr/provider/global_setting_provider.dart';
import 'package:zephyr/provider/search_subscription_provider.dart';
import 'package:zephyr/page/comic_follow/view/comic_follow_page.dart';
import 'package:zephyr/page/setting/global/appearance_setting_page.dart';

import '../support/global_setting_test_helper.dart';

/// 测试用 Notifier：跳过真实数据库加载（这些用例没有初始化数据库）。
class _TestComicFollowNotifier extends ComicFollowNotifier {
  @override
  Future<void> loadFromDatabase() async {}

  @override
  Future<void> refreshHistories() async {}
}

class _TestSearchSubscriptionNotifier extends SearchSubscriptionNotifier {
  @override
  Future<void> loadFromDatabase() async {}
}

/// 覆写内存里的搜索订阅开关（没有数据库，不落盘）。
void setShowSearchSubscription(GlobalSettingStore store, bool value) {
  store.updateState(
    (current) => current.copyWith(showSearchSubscription: value),
  );
}

void main() {
  testWidgets('外观设置页开关可切换 showSearchSubscription', (tester) async {
    await LocaleSettings.setLocale(AppLocale.zhCn);
    final store = resetGlobalSettingForTest();
    await tester.pumpWidget(
      ProviderScope(child: const MaterialApp(home: AppearanceSettingPage())),
    );

    await tester.scrollUntilVisible(
      find.text(t.settings.showSearchSubscription),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.text(t.settings.showSearchSubscription), findsOneWidget);
    await tester.tap(find.text(t.settings.showSearchSubscription));
    await tester.pump();
    expect(store.state.showSearchSubscription, isFalse);
  });

  testWidgets('关闭搜索订阅后追更页隐藏页签，重新开启恢复', (tester) async {
    await LocaleSettings.setLocale(AppLocale.zhCn);
    final store = resetGlobalSettingForTest();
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
        child: const MaterialApp(home: ComicFollowPage()),
      ),
    );
    await tester.pump();

    expect(find.text(t.searchSubscription.title), findsOneWidget);

    setShowSearchSubscription(store, false);
    await tester.pump();
    await tester.pump();
    expect(find.text(t.searchSubscription.title), findsNothing);

    setShowSearchSubscription(store, true);
    await tester.pump();
    await tester.pump();
    expect(find.text(t.searchSubscription.title), findsOneWidget);
  });
}
