import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/database/database.dart';
import 'package:zephyr/database/repositories/user_setting_repository.dart';
import 'package:zephyr/object_box/migration/compatible.dart';
import 'package:zephyr/object_box/migration/migration_v12_to_v13.dart';
import 'package:zephyr/object_box/model.dart';
import 'package:zephyr/ui/theme/calm_theme.dart';

class _InMemoryUserSettingRepo implements UserSettingRepository {
  _InMemoryUserSettingRepo(this._setting);

  UserSetting? _setting;

  @override
  Future<UserSetting?> get() async => _setting;

  @override
  Future<UserSetting> getOrCreate() async {
    return _setting ??= UserSetting(id: 1);
  }

  @override
  Future<void> put(UserSetting setting) async {
    _setting = setting;
  }

  @override
  Future<String?> getGlobalSettingData() async => _setting?.globalSettingData;

  @override
  Future<void> putGlobalSettingData(String data) async {
    final current = await getOrCreate();
    current.globalSettingData = data;
  }
}

class _FakeDatabase implements Database {
  _FakeDatabase(this._userSettings);

  final UserSettingRepository _userSettings;

  @override
  UserSettingRepository get userSettings => _userSettings;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

UserSetting _userSettingWith(GlobalSettingState state) {
  final setting = UserSetting(id: 1);
  setting.globalSetting = state;
  return setting;
}

void main() {
  test('GlobalSettingState 默认关闭动态取色且主色为晴空', () {
    const defaults = GlobalSettingState();
    expect(defaults.dynamicColor, isFalse);
    expect(defaults.seedColor.toARGB32(), CalmSeed.sky.swatch.toARGB32());
  });

  test('parseCompatibleVersionNumber 解析兼容版本号', () {
    expect(parseCompatibleVersionNumber(''), 1);
    expect(parseCompatibleVersionNumber('v1'), 1);
    expect(parseCompatibleVersionNumber('v12'), 12);
    expect(parseCompatibleVersionNumber('v13'), 13);
    expect(parseCompatibleVersionNumber('V14'), 14);
  });

  test('migrateV12ToV13 强制关闭动态取色并设置为晴空', () async {
    final repo = _InMemoryUserSettingRepo(
      _userSettingWith(
        const GlobalSettingState(
          dynamicColor: true,
          seedColor: Color(0xFFEF5350),
          compatibleVersion: 'v12',
        ),
      ),
    );
    final db = _FakeDatabase(repo);

    await migrateV12ToV13(db);

    final updated = (await repo.get())!.globalSetting;
    expect(updated.dynamicColor, isFalse);
    expect(updated.seedColor.toARGB32(), CalmSeed.sky.swatch.toARGB32());
  });

  test('新安装与升级用户都会强制执行一次迁移，之后不再覆盖用户后续修改', () async {
    for (final initialVersion in ['', 'v12']) {
      final repo = _InMemoryUserSettingRepo(
        _userSettingWith(
          GlobalSettingState(
            dynamicColor: true,
            seedColor: const Color(0xFFE91E63),
            compatibleVersion: initialVersion,
          ),
        ),
      );
      final db = _FakeDatabase(repo);

      final firstRun = await runNonLegacyCompatibleMigration(db);
      expect(firstRun, isTrue);

      final afterFirstRun = (await repo.get())!.globalSetting;
      expect(afterFirstRun.dynamicColor, isFalse);
      expect(
        afterFirstRun.seedColor.toARGB32(),
        CalmSeed.sky.swatch.toARGB32(),
      );
      expect(afterFirstRun.compatibleVersion, 'v13');

      // 模拟用户在迁移完成后重新开启动态取色并切换颜色
      final userChanged = _userSettingWith(
        afterFirstRun.copyWith(
          dynamicColor: true,
          seedColor: CalmSeed.sakura.swatch,
        ),
      );
      await repo.put(userChanged);

      final secondRun = await runNonLegacyCompatibleMigration(db);
      expect(secondRun, isFalse);

      final afterSecondRun = (await repo.get())!.globalSetting;
      expect(afterSecondRun.dynamicColor, isTrue);
      expect(
        afterSecondRun.seedColor.toARGB32(),
        CalmSeed.sakura.swatch.toARGB32(),
      );
      expect(afterSecondRun.compatibleVersion, 'v13');
    }
  });
}
