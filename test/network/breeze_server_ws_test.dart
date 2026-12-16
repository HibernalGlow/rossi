import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:zephyr/network/server/breeze_server_ws.dart';
import 'package:zephyr/network/server/server_endpoint.dart';

void main() {
  group('server_endpoint', () {
    test('normalizeServerUrl 补协议并去掉尾部斜杠', () {
      expect(
        normalizeServerUrl(' 192.168.1.10:8080/ '),
        'http://192.168.1.10:8080',
      );
      expect(
        normalizeServerUrl('https://Breeze.local:9000/api/'),
        'https://breeze.local:9000/api',
      );
      expect(normalizeServerUrl(''), '');
      expect(normalizeServerUrl('   '), '');
      expect(normalizeServerUrl('://broken'), '');
    });

    test('buildServerApiUri 处理子路径与 RFC 3986 转义', () {
      final uri = buildServerApiUri(
        'http://127.0.0.1:8080/api/',
        '/v1/downloads/assets',
        {'path': 'a b.webp', 'skip': null},
      );
      expect(uri, isNotNull);
      expect(uri!.path, '/api/v1/downloads/assets');
      expect(uri.query, 'path=a%20b.webp');
      expect(buildServerApiUri('', '/x'), isNull);
    });

    test('buildServerWebSocketUri 映射 http->ws、https->wss', () {
      expect(
        buildServerWebSocketUri('http://127.0.0.1:8080').toString(),
        'ws://127.0.0.1:8080/api/v1/ws',
      );
      expect(
        buildServerWebSocketUri('https://breeze.local:9000/').toString(),
        'wss://breeze.local:9000/api/v1/ws',
      );
      expect(
        buildServerWebSocketUri('http://host:1', '/custom/ws').toString(),
        'ws://host:1/custom/ws',
      );
    });
  });

  group('BreezeServerEvent', () {
    test('解析 hello / download.progress / db.change / lagged', () {
      final hello = BreezeServerEvent.tryParse(
        jsonEncode({
          'kind': 'hello',
          'at': 1700000000000,
          'data': {'version': '0.1.0', 'schemaVersion': 3},
        }),
      );
      expect(hello, isNotNull);
      expect(hello!.serverVersion, '0.1.0');
      expect(hello.schemaVersion, 3);
      expect(hello.at, isNotNull);

      final progress = BreezeServerEvent.tryParse(
        jsonEncode({
          'kind': 'download.progress',
          'at': 1,
          'data': {
            'key': 'breeze:c1',
            'source': 'breeze',
            'comicId': 'c1',
            'title': '测试漫画',
            'chapters': ['ep1'],
            'status': 'running',
            'doneChapters': 1,
            'totalChapters': 4,
            'pagesDone': 12,
            'error': null,
            'createdAt': 1,
            'startedAt': 2,
            'finishedAt': null,
          },
        }),
      );
      final task = progress!.task;
      expect(task, isNotNull);
      expect(task!.isRunning, isTrue);
      expect(task.chapterProgress, 0.25);
      expect(task.pagesDone, 12);

      final change = BreezeServerEvent.tryParse(
        jsonEncode({
          'kind': 'db.change',
          'at': 1,
          'data': {
            'tables': ['UnifiedComicDownload'],
          },
        }),
      );
      expect(change!.changedTables, ['UnifiedComicDownload']);

      final lagged = BreezeServerEvent.tryParse(
        jsonEncode({
          'kind': 'lagged',
          'at': 1,
          'data': {'skipped': 7},
        }),
      );
      expect(lagged!.skipped, 7);
    });

    test('非法帧返回 null', () {
      expect(BreezeServerEvent.tryParse(''), isNull);
      expect(BreezeServerEvent.tryParse('not json'), isNull);
      expect(BreezeServerEvent.tryParse('[]'), isNull);
      expect(BreezeServerEvent.tryParse('{"at":1}'), isNull);
    });

    test('解析 sync.succeeded / sync.failed 供 C/S 模式刷新与提示', () {
      expect(BreezeServerEventKinds.syncStarted, 'sync.started');
      expect(BreezeServerEventKinds.syncSucceeded, 'sync.succeeded');
      expect(BreezeServerEventKinds.syncFailed, 'sync.failed');

      final succeeded = BreezeServerEvent.tryParse(
        jsonEncode({
          'kind': 'sync.succeeded',
          'at': 1,
          'data': {
            'mode': 'auto',
            'manual': true,
            'summary': {'comicUploaded': true, 'comicMergedRecords': 3},
          },
        }),
      )!;
      expect(succeeded.isSyncEvent, isTrue);
      expect(succeeded.syncManual, isTrue);
      expect(succeeded.syncError, '');
      expect(succeeded.syncDecryptionFailed, isFalse);

      final failed = BreezeServerEvent.tryParse(
        jsonEncode({
          'kind': 'sync.failed',
          'at': 2,
          'data': {
            'mode': 'auto',
            'manual': false,
            'error': 'cloud data cannot be decrypted',
            'decryptionFailed': true,
          },
        }),
      )!;
      expect(failed.isSyncEvent, isTrue);
      expect(failed.syncManual, isFalse);
      expect(failed.syncError, 'cloud data cannot be decrypted');
      expect(failed.syncDecryptionFailed, isTrue);

      // 下载 / 数据库变更事件不属于同步事件，不会误触发刷新。
      final change = BreezeServerEvent.tryParse(
        jsonEncode({
          'kind': 'db.change',
          'at': 3,
          'data': {
            'tables': ['UnifiedComicFavorite'],
          },
        }),
      )!;
      expect(change.isSyncEvent, isFalse);
    });
  });

  group('BreezeServerWsClient', () {
    test('地址不可用时 start 返回 false', () async {
      final client = BreezeServerWsClient(baseUrl: '');
      expect(client.start(), isFalse);
      await client.dispose();
    });

    test('连接后收到 hello、ping 得到 pong，并在断线后自动重连', () async {
      final sockets = <WebSocket>[];
      var connectionCount = 0;
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() async => server.close(force: true));
      server.listen((request) async {
        final socket = await WebSocketTransformer.upgrade(request);
        sockets.add(socket);
        connectionCount += 1;
        socket.add(
          jsonEncode({
            'kind': 'hello',
            'at': DateTime.now().millisecondsSinceEpoch,
            'data': {'version': '0.1.0', 'schemaVersion': 3},
          }),
        );
        socket.listen((message) {
          final decoded = jsonDecode(message as String) as Map<String, dynamic>;
          if (decoded['type'] == 'ping') {
            socket.add(
              jsonEncode({
                'kind': 'pong',
                'at': DateTime.now().millisecondsSinceEpoch,
                'data': const <String, dynamic>{},
              }),
            );
          } else if (decoded['type'] == 'subscribe') {
            socket.add(
              jsonEncode({
                'kind': 'download.task',
                'at': DateTime.now().millisecondsSinceEpoch,
                'data': {
                  'key': 'breeze:c1',
                  'source': 'breeze',
                  'comicId': 'c1',
                  'title': '测试漫画',
                  'chapters': const ['ep1'],
                  'status': 'queued',
                  'doneChapters': 0,
                  'totalChapters': 0,
                  'pagesDone': 0,
                  'error': null,
                  'createdAt': 1,
                  'startedAt': null,
                  'finishedAt': null,
                },
              }),
            );
          }
        });
      });

      final client = BreezeServerWsClient(
        baseUrl: 'http://127.0.0.1:${server.port}',
        reconnectDelay: const Duration(milliseconds: 100),
        pingInterval: const Duration(hours: 1),
      );
      addTearDown(client.dispose);

      final statuses = <BreezeServerWsStatus>[];
      final statusSubscription = client.statuses.listen(statuses.add);
      addTearDown(statusSubscription.cancel);

      expect(client.start(), isTrue);

      final helloEvents = client.watchKind(BreezeServerEventKinds.hello);
      final hello = await helloEvents.first.timeout(const Duration(seconds: 5));
      expect(hello.serverVersion, '0.1.0');
      expect(client.isConnected, isTrue);

      final pong = await client
          .watchKind(BreezeServerEventKinds.pong)
          .first
          .timeout(const Duration(seconds: 5));
      expect(pong.kind, BreezeServerEventKinds.pong);

      final taskFuture = client.downloadTaskEvents.first.timeout(
        const Duration(seconds: 5),
      );
      client.subscribe(const ['download.task']);
      final task = await taskFuture;
      expect(task.key, 'breeze:c1');
      expect(task.isActive, isTrue);

      // 服务端主动断开 → 客户端进入重连并重新收到 hello。
      expect(sockets, isNotEmpty);
      await sockets.first.close();
      final secondHello = await client
          .watchKind(BreezeServerEventKinds.hello)
          .first
          .timeout(const Duration(seconds: 10));
      expect(secondHello.serverVersion, '0.1.0');
      expect(connectionCount, greaterThanOrEqualTo(2));
      expect(
        statuses,
        containsAllInOrder([
          BreezeServerWsStatus.connected,
          BreezeServerWsStatus.reconnecting,
        ]),
      );

      await client.stop();
      expect(client.isConnected, isFalse);
      expect(client.status, BreezeServerWsStatus.stopped);
    });

    test('stop 后不再重连', () async {
      var connectionCount = 0;
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() async => server.close(force: true));
      server.listen((request) async {
        final socket = await WebSocketTransformer.upgrade(request);
        connectionCount += 1;
        socket.add(
          jsonEncode({
            'kind': 'hello',
            'at': 1,
            'data': {'version': 'v', 'schemaVersion': 3},
          }),
        );
      });

      final client = BreezeServerWsClient(
        baseUrl: 'http://127.0.0.1:${server.port}',
        reconnectDelay: const Duration(milliseconds: 50),
        pingInterval: Duration.zero,
      );
      addTearDown(client.dispose);

      client.start();
      await client
          .watchKind(BreezeServerEventKinds.hello)
          .first
          .timeout(const Duration(seconds: 5));
      await client.stop();
      await Future<void>.delayed(const Duration(milliseconds: 300));

      expect(connectionCount, 1);
      expect(client.status, BreezeServerWsStatus.stopped);
    });
  });
}
