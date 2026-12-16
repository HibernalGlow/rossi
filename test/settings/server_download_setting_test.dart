import 'package:flutter_test/flutter_test.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/main.dart';
import 'package:zephyr/network/server/server_endpoint.dart';

import '../support/global_setting_test_helper.dart';
import '../test_helper.dart';

void main() {
  group('GlobalSettingState 远程下载字段', () {
    test('默认值：未配置服务器、下载到本地', () {
      const state = GlobalSettingState();

      expect(state.serverUrl, isEmpty);
      expect(state.downloadTargetMode, DownloadTargetMode.local);
      expect(state.hasServerUrl, isFalse);
      expect(state.useServerDownload, isFalse);
    });

    test('选了服务器但没有地址时仍按本地处理', () {
      const state = GlobalSettingState(
        downloadTargetMode: DownloadTargetMode.server,
      );

      expect(state.hasServerUrl, isFalse);
      expect(state.useServerDownload, isFalse);
    });

    test('serverUrl + downloadTargetMode 可以 JSON 往返', () {
      const state = GlobalSettingState(
        serverUrl: 'http://192.168.1.10:8080',
        downloadTargetMode: DownloadTargetMode.server,
      );

      final json = state.toJson();
      expect(json['serverUrl'], 'http://192.168.1.10:8080');
      expect(json['downloadTargetMode'], 'server');

      final restored = GlobalSettingState.fromJson(json);
      expect(restored.serverUrl, 'http://192.168.1.10:8080');
      expect(restored.downloadTargetMode, DownloadTargetMode.server);
      expect(restored.useServerDownload, isTrue);
    });

    test('旧配置缺少新字段时回退默认值', () {
      final restored = GlobalSettingState.fromJson(<String, dynamic>{
        'dynamicColor': false,
      });

      expect(restored.serverUrl, isEmpty);
      expect(restored.downloadTargetMode, DownloadTargetMode.local);
    });
  });

  group('DownloadTargetMode 解析', () {
    test('枚举名与 label 可用', () {
      expect(DownloadTargetMode.values, hasLength(2));
      expect(DownloadTargetMode.local.name, 'local');
      expect(DownloadTargetMode.server.name, 'server');
    });
  });

  group('GlobalSettingStore 更新方法', () {
    setUpAll(TestDatabaseHelper.setUpTestDatabase);
    tearDownAll(TestDatabaseHelper.tearDownTestDatabase);

    test('updateServerUrl 规范化后持久化', () async {
      final store = resetGlobalSettingForTest();
      await store.initBox();

      store.updateServerUrl(' 192.168.1.10:8080/ ');
      expect(store.state.serverUrl, 'http://192.168.1.10:8080');
      expect(store.state.settingUpdatedAt['serverUrl'], greaterThan(0));

      store.updateServerUrl('https://breeze.local:9000/');
      expect(store.state.serverUrl, 'https://breeze.local:9000');

      // 无效输入等同于未配置。
      store.updateServerUrl('   ');
      expect(store.state.serverUrl, isEmpty);

      await Future<void>.delayed(const Duration(milliseconds: 100));
      final persisted = await database.userSettings.get();
      expect(persisted, isNotNull);
      expect(persisted!.globalSetting.serverUrl, isEmpty);
    });

    test('updateDownloadTargetMode 切换并记录修改时间', () async {
      final store = resetGlobalSettingForTest();
      await store.initBox();
      store.updateServerUrl('http://127.0.0.1:8080');

      expect(store.state.downloadTargetMode, DownloadTargetMode.local);
      store.updateDownloadTargetMode(DownloadTargetMode.server);

      expect(store.state.downloadTargetMode, DownloadTargetMode.server);
      expect(store.state.useServerDownload, isTrue);
      expect(
        store.state.settingUpdatedAt['downloadTargetMode'],
        greaterThan(0),
      );
      // 其它无关项的修改时间不应被顺带改写。
      expect(store.state.settingUpdatedAt['themeMode'], 0);

      await Future<void>.delayed(const Duration(milliseconds: 100));
      final persisted = await database.userSettings.get();
      expect(
        persisted?.globalSetting.downloadTargetMode,
        DownloadTargetMode.server,
      );
      expect(persisted?.globalSetting.serverUrl, 'http://127.0.0.1:8080');
    });
  });

  group('server_endpoint 与设置联动', () {
    test('规范化结果可以直接喂给客户端构造器', () {
      final normalized = normalizeServerUrl('breeze.local:8080/');
      expect(normalized, 'http://breeze.local:8080');
      expect(
        buildServerWebSocketUri(normalized).toString(),
        'ws://breeze.local:8080/api/v1/ws',
      );
    });
  });
}
