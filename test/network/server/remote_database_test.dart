import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:zephyr/network/server/breeze_server_client.dart';
import 'package:zephyr/network/server/remote_database.dart';

import 'support/fake_breeze_server.dart';

/// `RemoteDatabase` 是 Web 端 `Database` 的实现，这里只验证「翻译层」的语义：
/// 集合端点调用、变更流映射、插件配置读写、isolate 退化与备份能力缺失。
void main() {
  late FakeBreezeServer server;
  late BreezeServerClient client;
  late RemoteDatabase db;

  setUp(() {
    server = FakeBreezeServer();
    client = BreezeServerClient(
      baseUrl: 'http://127.0.0.1:8080',
      httpClient: server.client,
    );
    db = RemoteDatabase.clientOnly(client: client);
  });

  tearDown(() async {
    await db.close();
  });

  test('idIndex 记录 id → uniqueKey，便于按 id 反查', () {
    expect(db.idIndex, isEmpty);
    db.rememberId(<String, dynamic>{'id': 7, 'uniqueKey': 'src:c1'});
    expect(db.idIndex[7], 'src:c1');

    // 没有 uniqueKey 时退回 uuid；两者都缺时忽略。
    db.rememberId(<String, dynamic>{'id': 8, 'uuid': 'uuid-8'});
    expect(db.idIndex[8], 'uuid-8');
    db.rememberId(<String, dynamic>{'id': 9});
    expect(db.idIndex.containsKey(9), isFalse);
  });

  test('changes 把服务端表名列表映射成 Set', () async {
    final controller = StreamController<List<String>>();
    final remote = RemoteDatabase.clientOnly(
      client: client,
      dbChangeStream: controller.stream,
    );
    addTearDown(remote.close);

    final future = remote.changes.first;
    controller.add(<String>['favorites', 'favorites', 'folders']);
    expect(await future, <String>{'favorites', 'folders'});
    await controller.close();
  });

  test('runInIsolateWithDb / runInWorkerWithDb 在当前事件循环内执行', () async {
    final fromIsolate = await db.runInIsolateWithDb((inner) async {
      expect(inner, same(db));
      return 'isolate-ok';
    });
    final fromWorker = await db.runInWorkerWithDb((inner) => 'worker-ok');
    expect(fromIsolate, 'isolate-ok');
    expect(fromWorker, 'worker-ok');
  });

  test('本地备份文件读写与恢复在 Web 上报不支持', () {
    expect(
      () => db.writeAllDataJsonFileAsync('/tmp/backup.json'),
      throwsUnsupportedError,
    );
    expect(
      () => db.restoreBackupData(
        dataJsonPath: '/tmp/backup.json',
        includeDownloads: false,
        deviceId: 'd1',
      ),
      throwsUnsupportedError,
    );
  });

  test('插件配置读写经由 /plugins/{uuid}/config 往返', () async {
    final saved = await db.savePluginConfigValueJson(
      'uuid-1',
      'token',
      jsonEncode('abc'),
    );
    expect(saved, jsonEncode('abc'));
    expect(server.pluginConfigs['uuid-1']?['token'], 'abc');

    final loaded = await db.loadPluginConfigValueJson(
      'uuid-1',
      'token',
      jsonEncode('fallback'),
    );
    expect(jsonDecode(loaded), 'abc');

    // 键不存在时返回调用方给的兜底值。
    final missing = await db.loadPluginConfigValueJson(
      'uuid-1',
      'absent',
      jsonEncode('fallback'),
    );
    expect(jsonDecode(missing), 'fallback');
  });

  test('collectAllDataJson 按表导出并包含用户设置', () async {
    await db.userSettings.putGlobalSettingData('{"theme":"dark"}');

    final raw = await db.collectAllDataJson(includeDownloadFolders: false);
    final json = jsonDecode(raw) as Map<String, dynamic>;

    for (final key in <String>[
      'favorite',
      'history',
      'folder',
      'link',
      'follow',
      'readPreference',
      'readChapter',
      'searchBookmark',
    ]) {
      expect(json.containsKey(key), isTrue, reason: 'missing $key');
      expect(json[key], isA<List<dynamic>>());
    }
    expect(json.containsKey('download'), isFalse);
    expect(json['userSetting'], isA<Map<String, dynamic>>());
  });

  test('close 幂等且释放所属客户端', () async {
    await db.close();
    await db.close();
    // 再次调用不应抛错；tearDown 的第二次 close 也被 _closed 拦住。
  });
}
