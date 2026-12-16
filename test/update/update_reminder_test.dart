import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zephyr/provider/local_preference_provider.dart';
import 'package:zephyr/service/update/check_update.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    LocalPreferenceStore.resetForTest();
  });

  Future<int?> snoozeUntil() async =>
      (await LocalPreferenceStore.ensureLoaded())
          .state
          .update
          .snoozeUntilMsOrNull;

  test('默认不在静默期', () async {
    expect(await isUpdateReminderSnoozed(), isFalse);
    expect(await snoozeUntil(), isNull);
  });

  test('设置后进入静默期', () async {
    expect(await snoozeUpdateReminderForWeek(), isTrue);
    expect(await isUpdateReminderSnoozed(), isTrue);
  });

  test('静默截止时间为 7 天后', () async {
    final lower =
        DateTime.now().add(updateSnoozeDuration).millisecondsSinceEpoch - 1000;
    expect(await snoozeUpdateReminderForWeek(), isTrue);
    final upper =
        DateTime.now().add(updateSnoozeDuration).millisecondsSinceEpoch + 1000;

    final untilMs = await snoozeUntil();
    expect(untilMs, isNotNull);
    expect(untilMs!, inInclusiveRange(lower, upper));
  });

  test('旧键迁移后静默期过期会恢复提醒', () async {
    SharedPreferences.setMockInitialValues({
      'update_snooze_until_ms': DateTime.now()
          .subtract(const Duration(seconds: 1))
          .millisecondsSinceEpoch,
    });
    LocalPreferenceStore.resetForTest();

    expect(await isUpdateReminderSnoozed(), isFalse);
    // 旧键已迁入统一存储并清理。
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.containsKey('update_snooze_until_ms'), isFalse);
  });

  test('静默期未过期时保持静默', () async {
    SharedPreferences.setMockInitialValues({
      'update_snooze_until_ms': DateTime.now()
          .add(const Duration(days: 6))
          .millisecondsSinceEpoch,
    });
    LocalPreferenceStore.resetForTest();

    expect(await isUpdateReminderSnoozed(), isTrue);
  });

  test('打开更新日志后记录已读版本', () async {
    expect(await isChangelogSeen('v1.2.3'), isFalse);

    await markChangelogSeen('v1.2.3');

    expect(await isChangelogSeen('v1.2.3'), isTrue);
    // 新版本仍需重新提示
    expect(await isChangelogSeen('v1.2.4'), isFalse);
  });

  test('没有待提示的更新时打开日志不写入已读版本', () async {
    await markChangelogSeen();

    final state = (await LocalPreferenceStore.ensureLoaded()).state;
    expect(state.update.changelogSeenVersionOrNull, isNull);
  });
}
