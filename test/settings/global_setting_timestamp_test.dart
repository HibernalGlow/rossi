import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/main.dart';

import '../support/global_setting_test_helper.dart';
import '../test_helper.dart';

void main() {
  setUpAll(TestDatabaseHelper.setUpTestDatabase);
  tearDownAll(TestDatabaseHelper.tearDownTestDatabase);

  test('修改设置时按项写入修改时间，不改动无关项', () async {
    final store = resetGlobalSettingForTest();
    await store.initBox();
    final initial = store.state.settingUpdatedAt;
    expect(initial, isNotEmpty);
    expect(initial['dynamicColor'], 0);
    expect(initial['readSetting.readMode'], 0);
    expect(initial['readSetting.preloadChapterCount'], 0);

    // dynamicColor 默认 false，这里翻成 true 才算真的改了设置项。
    store.updateState((current) => current.copyWith(dynamicColor: true));
    final afterAppearance = store.state.settingUpdatedAt;
    expect(afterAppearance['dynamicColor'], greaterThan(0));
    expect(afterAppearance['themeMode'], 0);

    store.updateReadSetting((current) => current.copyWith(readMode: 1));
    final afterReader = store.state.settingUpdatedAt;
    expect(afterReader['dynamicColor'], afterAppearance['dynamicColor']);
    expect(
      afterReader['readSetting.readMode'],
      greaterThanOrEqualTo(afterAppearance['dynamicColor']!),
    );
    expect(afterReader['readSetting.preloadChapterCount'], 0);

    store.updateSyncSetting((current) => current.copyWith(autoSync: false));
    final afterSync = store.state.settingUpdatedAt;
    expect(afterSync['syncSetting.autoSync'], greaterThan(0));
    // 同步时间由同步流程维护，不应被当成用户修改。
    expect(afterSync.containsKey('syncSetting.settingsSyncTime'), isFalse);

    // 等待 fire-and-forget 的持久化完成，避免测试库关闭时仍有写入。
    await Future<void>.delayed(const Duration(milliseconds: 100));
  });

  test('备份导入按原样替换，不补时间、不保留本地字段', () async {
    const raw =
        '{"dynamicColor":false,"appLockSetting":{"gesturePasswordHash":"backup-hash"},"settingUpdatedAt":{}}';
    await database.userSettings.putGlobalSettingData(raw);

    final store = resetGlobalSettingForTest();
    store.adoptRestoredState(
      GlobalSettingState.fromJson(jsonDecode(raw) as Map<String, dynamic>),
    );

    expect(store.state.dynamicColor, isFalse);
    expect(store.state.appLockSetting.gesturePasswordHash, 'backup-hash');
    expect(store.state.settingUpdatedAt, isEmpty);

    // 内存替换不能回写数据库，数据库保持备份原始 JSON。
    expect(await database.userSettings.getGlobalSettingData(), raw);
  });
}
