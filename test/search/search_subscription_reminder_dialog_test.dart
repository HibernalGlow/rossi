import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/page/search_result/widgets/search_subscription_reminder_dialog.dart';
import 'package:zephyr/provider/local_preference_provider.dart';
import 'package:venire_design_system/venire_design_system.dart';

/// 首次订阅必须等满 5 秒；中途关掉不能记住「已完成」。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late BuildContext hostContext;
  late WidgetRef hostRef;

  Future<void> pumpHost(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: CalmTheme.build(brightness: Brightness.light),
          home: Scaffold(
            body: Consumer(
              builder: (context, ref, _) {
                hostContext = context;
                hostRef = ref;
                return const SizedBox.shrink();
              },
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  bool sortReminderCompleted() => LocalPreferenceStore
      .instance
      .state
      .searchSubscription
      .sortReminderCompleted;

  /// 确认后要落盘再返回：点到断言的这段额外泵几帧，等真实异步写盘完成。
  Future<void> settleUntil(WidgetTester tester, bool Function() done) async {
    for (var i = 0; i < 20 && !done(); i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
  }

  Future<void> resetPreference(Map<String, Object> values) async {
    SharedPreferences.setMockInitialValues(values);
    LocalPreferenceStore.resetForTest();
    await LocalPreferenceStore.ensureLoaded();
  }

  setUp(() async {
    await LocaleSettings.setLocale(AppLocale.zhCn);
  });

  tearDown(() => LocaleSettings.useDeviceLocale());

  testWidgets('倒计时结束前确认按钮禁用，提前关闭不会记住', (tester) async {
    await resetPreference(<String, Object>{});
    await pumpHost(tester);

    bool? result;
    unawaited(
      confirmSearchSubscriptionReminder(
        hostContext,
        hostRef,
      ).then((value) => result = value),
    );
    await tester.pumpAndSettle();

    // 弹窗里有醒目提醒框与 5 秒倒计时按钮。
    expect(find.text(t.searchSubscription.sortReminderTitle), findsOneWidget);
    expect(find.text(t.searchSubscription.sortReminderBody), findsOneWidget);
    expect(
      find.text(t.searchSubscription.sortReminderCountdownLabel(seconds: 5)),
      findsOneWidget,
    );

    // 禁用态点击无效：弹窗仍在、偏好也没置位。
    await tester.tap(
      find.text(t.searchSubscription.sortReminderCountdownLabel(seconds: 5)),
    );
    await tester.pump();
    expect(find.text(t.searchSubscription.sortReminderTitle), findsOneWidget);
    expect(result, isNull);
    expect(sortReminderCompleted(), isFalse);

    // 走到第 2 秒：按钮显示 3 s。
    await tester.pump(const Duration(seconds: 2));
    expect(
      find.text(t.searchSubscription.sortReminderCountdownLabel(seconds: 3)),
      findsOneWidget,
    );
    expect(sortReminderCompleted(), isFalse);

    // 提前取消：不置位，下次仍然从 5 秒开始。
    await tester.tap(find.text(t.common.cancel));
    await tester.pumpAndSettle();
    await settleUntil(tester, () => result != null);
    expect(result, isFalse);
    expect(sortReminderCompleted(), isFalse);

    // 再次打开还是 5 秒起步。
    bool? again;
    unawaited(
      confirmSearchSubscriptionReminder(
        hostContext,
        hostRef,
      ).then((value) => again = value),
    );
    await tester.pumpAndSettle();
    expect(
      find.text(t.searchSubscription.sortReminderCountdownLabel(seconds: 5)),
      findsOneWidget,
    );
    await tester.tap(find.text(t.common.cancel));
    await tester.pumpAndSettle();
    await settleUntil(tester, () => again != null);
    expect(again, isFalse);
  });

  testWidgets('等满 5 秒才能确认并记住，第二次打开立即可确认', (tester) async {
    await resetPreference(<String, Object>{});
    await pumpHost(tester);

    bool? result;
    unawaited(
      confirmSearchSubscriptionReminder(
        hostContext,
        hostRef,
      ).then((value) => result = value),
    );
    await tester.pumpAndSettle();
    // 倒计时期间没有「确认」文案。
    expect(find.text(t.common.confirm), findsNothing);

    await tester.pump(const Duration(seconds: 5));
    expect(find.text(t.common.confirm), findsOneWidget);

    await tester.tap(find.text(t.common.confirm));
    await tester.pumpAndSettle();
    await settleUntil(tester, () => result != null);
    expect(result, isTrue);
    expect(sortReminderCompleted(), isTrue);

    // 第二次：提醒还在，但确认按钮从第一帧就可用，不需要等。
    bool? second;
    unawaited(
      confirmSearchSubscriptionReminder(
        hostContext,
        hostRef,
      ).then((value) => second = value),
    );
    await tester.pumpAndSettle();
    expect(find.text(t.searchSubscription.sortReminderBody), findsOneWidget);
    expect(find.text(t.common.confirm), findsOneWidget);
    expect(
      find.text(t.searchSubscription.sortReminderCountdownLabel(seconds: 5)),
      findsNothing,
    );

    await tester.tap(find.text(t.common.confirm));
    await tester.pumpAndSettle();
    await settleUntil(tester, () => second != null);
    expect(second, isTrue);
  });

  test('完成标记落盘，且旧版 unified JSON 缺失该字段时向后兼容', () async {
    // 旧版 JSON 没有 searchSubscription 字段：读出来必须是默认值。
    await resetPreference(<String, Object>{
      localPreferenceStoreKey: '{"bookshelf":{"gridColumns":3}}',
      localPreferenceMigratedKey: true,
    });
    final legacy = LocalPreferenceStore.instance;
    expect(legacy.state.bookshelf.gridColumns, 3);
    expect(legacy.state.searchSubscription.sortReminderCompleted, isFalse);

    await legacy.markSearchSubscriptionSortReminderCompleted();
    expect(legacy.state.searchSubscription.sortReminderCompleted, isTrue);

    // 冷启动后仍然记住，其它字段也不受影响。
    LocalPreferenceStore.resetForTest();
    final reloaded = await LocalPreferenceStore.ensureLoaded();
    expect(reloaded.state.searchSubscription.sortReminderCompleted, isTrue);
    expect(reloaded.state.bookshelf.gridColumns, 3);
  });
}
