import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/main.dart' show database;
import 'package:zephyr/src/rust/api/operation_binding.dart';
import 'package:zephyr/src/rust/frb_generated.dart';

import '../test_helper.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(RustLib.init);
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await TestDatabaseHelper.setUpTestDatabase();
  });
  tearDown(TestDatabaseHelper.tearDownTestDatabase);

  test('Ptilo seeds once and keeps independent disk-backed settings', () async {
    final rossi = GlobalSettingCubit();
    await rossi.initBox();
    addTearDown(rossi.close);
    rossi.updateReadSetting((s) => s.copyWith(readMode: 1));
    await rossi.waitForSettingsWrites();
    final profile = await EmbeddedReaderSettingsCubit.openForPtilo(rossi);
    expect(profile.state.readSetting.readMode, 1);
    profile.updateReadSetting((s) => s.copyWith(readMode: 2));
    profile.updateReadSetting((s) => s.copyWith(doublePageMode: true));
    profile.updateOperationBindingSetting(
      (s) => s.copyWith(
        bindingsRuntime: false,
        bindingsJson: operationBindingFactoryPreset(),
        radialJson: operationBindingRadialDefaultConfig(),
      ),
    );
    final expectedRead = profile.state.readSetting;
    final expectedBindings = profile.state.operationBindingSetting;
    expect(expectedBindings.bindingsJson, isNotEmpty);
    expect(expectedBindings.radialJson, isNotEmpty);
    await profile.close();

    expect(
      (await database.userSettings.get())!.globalSetting.readSetting.readMode,
      1,
    );
    expect(rossi.state.operationBindingSetting.bindingsJson, isEmpty);
    expect(globalSetting.readSetting.readMode, 1);
    rossi.updateState((s) => s.copyWith(downloadConcurrency: 7));
    await rossi.waitForSettingsWrites();
    final reopened = await EmbeddedReaderSettingsCubit.openForPtilo(rossi);
    addTearDown(reopened.close);
    expect(reopened.state.readSetting, expectedRead);
    expect(reopened.state.operationBindingSetting, expectedBindings);
    expect(reopened.state.downloadConcurrency, 7);
    final prefs = await SharedPreferences.getInstance();
    final saved =
        jsonDecode(prefs.getString('ptilo_rossi_reader_profile_v1')!) as Map;
    expect(saved.keys.toSet(), {'readSetting', 'operationBindingSetting'});
  });

  test(
    'import and export replace only the destination reader settings',
    () async {
      final rossi = GlobalSettingCubit();
      await rossi.initBox();
      addTearDown(rossi.close);
      final profile = await EmbeddedReaderSettingsCubit.openForPtilo(rossi);
      addTearDown(profile.close);

      rossi.updateState((s) => s.copyWith(downloadConcurrency: 7));
      rossi.updateReadSetting((s) => s.copyWith(readMode: 1));
      rossi.updateOperationBindingSetting(
        (s) => s.copyWith(bindingsRuntime: false),
      );
      await rossi.waitForSettingsWrites();
      expect(profile.state.downloadConcurrency, 7);
      expect(profile.state.readSetting.readMode, isNot(1));
      expect(profile.state.operationBindingSetting.bindingsRuntime, isTrue);
      final rossiBeforeImport = rossi.state;
      await profile.copyReaderSettingsFrom(rossi);
      expect(rossi.state, rossiBeforeImport);
      expect(profile.state.readSetting, rossiBeforeImport.readSetting);
      expect(
        profile.state.operationBindingSetting,
        rossiBeforeImport.operationBindingSetting,
      );

      profile.updateState((s) => s.copyWith(downloadConcurrency: 9));
      profile.updateReadSetting((s) => s.copyWith(readMode: 2));
      profile.updateOperationBindingSetting(
        (s) => s.copyWith(bindingsRuntime: true),
      );
      expect(profile.state.downloadConcurrency, 7);
      expect(rossi.state, rossiBeforeImport);
      final readBeforeExport = profile.state.readSetting;
      final bindingsBeforeExport = profile.state.operationBindingSetting;
      await rossi.copyReaderSettingsFrom(profile);
      expect(profile.state.readSetting, readBeforeExport);
      expect(profile.state.operationBindingSetting, bindingsBeforeExport);
      final saved = (await database.userSettings.get())!.globalSetting;
      expect(saved.readSetting, readBeforeExport);
      expect(saved.operationBindingSetting, bindingsBeforeExport);
      expect(saved.downloadConcurrency, 7);
    },
  );
}
