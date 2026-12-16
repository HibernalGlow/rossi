import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:zephyr/network/server/breeze_server_client.dart';

import 'server/support/fake_breeze_server.dart';

/// 记录一次请求，便于断言路径 / 查询参数 / body。
class _Recorded {
  _Recorded(this.request, this.body, this.bodyBytes);

  final http.BaseRequest request;
  final String body;
  final Uint8List bodyBytes;

  String get path => Uri.decodeComponent(request.url.path);
  String get method => request.method;
}

/// 用 `MockClient` 冒充 `breeze-server` 的同步 / 备份端点。
class _SyncFakeServer {
  final List<_Recorded> requests = <_Recorded>[];

  /// 路径 → 响应；没登记的路径返回 404。
  final Map<String, http.Response Function(_Recorded recorded)> routes =
      <String, http.Response Function(_Recorded recorded)>{};

  http.Client get client => MockClient((request) async {
    final recorded = _Recorded(
      request,
      request.body,
      Uint8List.fromList(request.bodyBytes),
    );
    requests.add(recorded);
    final handler = routes[recorded.path];
    if (handler == null) {
      return http.Response(
        jsonEncode(<String, dynamic>{
          'error': <String, dynamic>{
            'code': 404,
            'message': 'not found: ${request.url.path}',
          },
        }),
        404,
        headers: <String, String>{'content-type': 'application/json'},
      );
    }
    return handler(recorded);
  });

  _Recorded requestTo(String path) =>
      requests.firstWhere((recorded) => recorded.path == path);
}

http.Response _json(Object body, {int status = 200}) => http.Response(
  jsonEncode(body),
  status,
  headers: <String, String>{'content-type': 'application/json'},
);

/// 服务端结构化错误（带 `reason`），与 `ApiError::into_response` 一致。
http.Response _reasonedError(int status, String reason, String message) =>
    _json(<String, dynamic>{
      'error': <String, dynamic>{
        'code': status,
        'reason': reason,
        'message': message,
      },
    }, status: status);

const String _baseUrl = 'http://127.0.0.1:8080';

Map<String, dynamic> _statusJson({
  String lastStatus = 'never',
  bool running = false,
  String deviceId = 'device-1',
  bool configured = true,
}) => <String, dynamic>{
  'running': running,
  'lastStatus': lastStatus,
  'lastError': lastStatus == 'failed' ? 'cloud is unreadable' : null,
  'lastSyncedAt': lastStatus == 'succeeded' ? 1700000000000 : null,
  'lastMode': lastStatus == 'succeeded' ? 'auto' : null,
  'lastSummary': lastStatus == 'succeeded'
      ? <String, dynamic>{'comicUploaded': true, 'comicMergedRecords': 4}
      : null,
  'deviceId': deviceId,
  'configured': configured,
  'autoSync': configured,
  'intervalSeconds': configured ? 600 : 0,
  'service': 'webdav',
  'syncSettings': true,
  'syncPlugins': false,
};

void main() {
  late _SyncFakeServer server;
  late BreezeServerClient client;

  setUp(() {
    server = _SyncFakeServer();
    client = BreezeServerClient(baseUrl: _baseUrl, httpClient: server.client);
  });

  tearDown(() => client.close());

  group('BreezeServerClient 云同步状态', () {
    test('getSyncStatus 解析 status 字段', () async {
      server.routes['/api/v1/sync/status'] = (_) => _json(<String, dynamic>{
        'status': _statusJson(lastStatus: 'succeeded'),
      });

      final status = await client.getSyncStatus();

      expect(status.running, isFalse);
      expect(status.hasSucceeded, isTrue);
      expect(status.deviceId, 'device-1');
      expect(status.configured, isTrue);
      expect(status.autoSync, isTrue);
      expect(status.intervalSeconds, 600);
      expect(status.service, 'webdav');
      expect(status.syncSettings, isTrue);
      expect(status.syncPlugins, isFalse);
      expect(status.lastMode, 'auto');
      expect(status.lastSummary?['comicMergedRecords'], 4);
      expect(status.lastSyncedAtTime, isNotNull);
    });

    test('status 缺字段时退化为默认值，缺 status 时抛异常', () async {
      server.routes['/api/v1/sync/status'] = (_) => _json(<String, dynamic>{});
      await expectLater(
        client.getSyncStatus(),
        throwsA(isA<BreezeServerException>()),
      );

      server.routes['/api/v1/sync/status'] = (_) => _json(<String, dynamic>{
        'status': <String, dynamic>{'deviceId': 'device-2'},
      });
      final status = await client.getSyncStatus();
      expect(status.lastStatus, 'never');
      expect(status.service, 'none');
      expect(status.configured, isFalse);
      expect(status.lastSyncedAtTime, isNull);
      expect(status.hasFailed, isFalse);
    });

    test('失败状态带 lastError', () async {
      server.routes['/api/v1/sync/status'] = (_) =>
          _json(<String, dynamic>{'status': _statusJson(lastStatus: 'failed')});

      final status = await client.getSyncStatus();
      expect(status.hasFailed, isTrue);
      expect(status.lastError, 'cloud is unreadable');
    });
  });

  group('BreezeServerClient 触发同步', () {
    test(
      'runServerSync 带上 mode / syncSettings / syncPlugins 并解析 summary',
      () async {
        server.routes['/api/v1/sync/run'] = (_) => _json(<String, dynamic>{
          'status': _statusJson(lastStatus: 'succeeded'),
          'summary': <String, dynamic>{
            'comicUploaded': true,
            'comicMergedRecords': 5,
          },
        });

        final result = await client.runServerSync(
          mode: ServerSyncMode.upload,
          syncSettings: true,
          syncPlugins: false,
        );

        final request = server.requestTo('/api/v1/sync/run');
        expect(request.method, 'POST');
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        expect(body['mode'], ServerSyncMode.upload);
        expect(body['syncSettings'], isTrue);
        expect(body['syncPlugins'], isFalse);
        expect(result.comicUploaded, isTrue);
        expect(result.comicMergedRecords, 5);
        expect(result.status.hasSucceeded, isTrue);
      },
    );

    test('未指定 syncSettings / syncPlugins 时不写入请求体', () async {
      server.routes['/api/v1/sync/run'] = (_) =>
          _json(<String, dynamic>{'status': _statusJson()});

      await client.runServerSync(mode: ServerSyncMode.test);

      final body = jsonDecode(
        server.requestTo('/api/v1/sync/run').body,
      ) as Map<String, dynamic>;
      expect(body['mode'], ServerSyncMode.test);
      expect(body.containsKey('syncSettings'), isFalse);
      expect(body.containsKey('syncPlugins'), isFalse);
    });

    test('解密失败映射成 ServerSyncException.isDecryptionFailure', () async {
      server.routes['/api/v1/sync/run'] = (_) => _reasonedError(
        409,
        ServerSyncReason.decryptionFailed,
        'cloud data cannot be decrypted with the current key',
      );

      try {
        await client.runServerSync(mode: ServerSyncMode.auto);
        fail('应当抛出 ServerSyncException');
      } on ServerSyncException catch (error) {
        expect(error.statusCode, 409);
        expect(error.reason, ServerSyncReason.decryptionFailed);
        expect(error.isDecryptionFailure, isTrue);
        expect(error.isAlreadyRunning, isFalse);
        expect(error.isNotConfigured, isFalse);
        expect(error.toString(), contains('breeze-server sync'));
      }
    });

    test('已在同步与未配置分别带自己的 reason', () async {
      server.routes['/api/v1/sync/run'] = (_) => _reasonedError(
        409,
        ServerSyncReason.alreadyRunning,
        'another sync is running',
      );
      await expectLater(
        client.runServerSync(),
        throwsA(
          isA<ServerSyncException>().having(
            (error) => error.isAlreadyRunning,
            'isAlreadyRunning',
            isTrue,
          ),
        ),
      );

      server.routes['/api/v1/sync/run'] = (_) => _reasonedError(
        400,
        ServerSyncReason.notConfigured,
        'sync service is not configured',
      );
      await expectLater(
        client.runServerSync(),
        throwsA(
          isA<ServerSyncException>().having(
            (error) => error.isNotConfigured,
            'isNotConfigured',
            isTrue,
          ),
        ),
      );
    });

    test('非结构化失败也抛 ServerSyncException，reason 为 null', () async {
      server.routes['/api/v1/sync/run'] = (_) => _json(<String, dynamic>{
        'error': <String, dynamic>{'code': 500, 'message': 'boom'},
      }, status: 500);

      try {
        await client.runServerSync();
        fail('应当抛出 ServerSyncException');
      } on ServerSyncException catch (error) {
        expect(error.statusCode, 500);
        expect(error.reason, isNull);
        expect(error.isDecryptionFailure, isFalse);
      }
    });
  });

  group('BreezeServerClient 数据备份', () {
    test('exportServerBackupBytes 读字节与 Content-Disposition 文件名', () async {
      final bytes = Uint8List.fromList(utf8.encode('{"objectbox":{}}'));
      server.routes['/api/v1/backup/export'] = (_) => http.Response.bytes(
        bytes,
        200,
        headers: <String, String>{
          'content-type': 'application/json; charset=utf-8',
          'content-disposition':
              'attachment; filename="Breeze-backup-1700000000000.json"',
        },
      );

      final file = await client.exportServerBackupBytes(
        includeDownloads: false,
      );

      final request = server.requestTo('/api/v1/backup/export');
      expect(request.request.url.queryParameters['includeDownloads'], 'false');
      expect(file.bytes, bytes);
      expect(file.isEmpty, isFalse);
      expect(file.fileName, 'Breeze-backup-1700000000000.json');
    });

    test('export 失败抛 BreezeServerException，带状态码与 reason', () async {
      server.routes['/api/v1/backup/export'] = (_) =>
          _reasonedError(409, 'backup_failed', 'cannot dump database');

      try {
        await client.exportServerBackupBytes();
        fail('应当抛出 BreezeServerException');
      } on BreezeServerException catch (error) {
        expect(error.statusCode, 409);
        expect(error.reason, 'backup_failed');
      }
    });

    test('importServerBackupBytes 原样上传字节并解析恢复结果', () async {
      server.routes['/api/v1/backup/import'] = (_) => _json(<String, dynamic>{
        'restored': true,
        'restoreDownloads': false,
        'restoredGlobalSetting': true,
      });
      final payload = Uint8List.fromList(
        utf8.encode('{"objectbox":{"userSetting":[]}}'),
      );

      final result = await client.importServerBackupBytes(
        payload,
        restoreDownloads: false,
      );

      final request = server.requestTo('/api/v1/backup/import');
      expect(request.method, 'POST');
      expect(request.bodyBytes, payload);
      expect(request.request.url.queryParameters['restoreDownloads'], 'false');
      expect(result.restored, isTrue);
      expect(result.restoreDownloads, isFalse);
      expect(result.restoredGlobalSetting, isTrue);
    });

    test('import 失败抛 BreezeServerException', () async {
      server.routes['/api/v1/backup/import'] = (_) => _json(<String, dynamic>{
        'error': <String, dynamic>{
          'code': 400,
          'message': 'invalid backup JSON',
        },
      }, status: 400);

      await expectLater(
        client.importServerBackupBytes(Uint8List.fromList(utf8.encode('x'))),
        throwsA(
          isA<BreezeServerException>().having(
            (error) => error.statusCode,
            'statusCode',
            400,
          ),
        ),
      );
    });
  });

  group('FakeBreezeServer 的同步 / 备份路由', () {
    late FakeBreezeServer fake;
    late BreezeServerClient fakeClient;

    setUp(() {
      fake = FakeBreezeServer();
      fakeClient = BreezeServerClient(
        baseUrl: _baseUrl,
        httpClient: fake.client,
      );
    });

    tearDown(() => fakeClient.close());

    test('状态 → 运行 → 导出 → 导入 全链路可用', () async {
      final status = await fakeClient.getSyncStatus();
      expect(status.deviceId, 'device-test');
      expect(status.service, 'webdav');
      expect(status.configured, isTrue);

      final run = await fakeClient.runServerSync(mode: ServerSyncMode.auto);
      expect(run.status.hasSucceeded, isTrue);
      expect(run.comicMergedRecords, 2);

      final file = await fakeClient.exportServerBackupBytes();
      expect(file.isEmpty, isFalse);
      expect(file.fileName, 'Breeze-backup-1700000000000.json');

      final payload = Uint8List.fromList(utf8.encode('{"objectbox":{}}'));
      final imported = await fakeClient.importServerBackupBytes(payload);
      expect(imported.restored, isTrue);
      expect(fake.lastImportedBackup, payload);
    });

    test('同步失败可以被 onSyncRun 覆盖', () async {
      fake.onSyncRun = (_) =>
          _reasonedError(409, ServerSyncReason.decryptionFailed, 'wrong key');

      await expectLater(
        fakeClient.runServerSync(),
        throwsA(
          isA<ServerSyncException>().having(
            (error) => error.isDecryptionFailure,
            'isDecryptionFailure',
            isTrue,
          ),
        ),
      );
    });
  });
}
