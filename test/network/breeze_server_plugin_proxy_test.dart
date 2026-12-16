import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:zephyr/network/server/breeze_server_client.dart';

import 'server/support/fake_breeze_server.dart';

/// 服务端插件抓取代理与服务端存储客户端的请求形状 / 返回解析。
void main() {
  late FakeBreezeServer server;
  late BreezeServerClient client;

  setUp(() {
    server = FakeBreezeServer();
    client = BreezeServerClient(
      baseUrl: 'http://127.0.0.1:8080',
      httpClient: server.client,
    );
  });

  tearDown(() => client.close());

  group('插件远端抓取代理', () {
    test('fetchPluginRemoteUrl 提交候选与请求头并解析结果', () async {
      server.onPluginFetchUrl = (recorded) =>
          httpJsonResponse(<String, dynamic>{
            'url': 'https://mirror.example.com/plugin.cjs',
            'status': 200,
            'ok': true,
            'contentType': 'application/javascript',
            'contentEncoding': '',
            'brotliDecoded': false,
            'text': 'module.exports = { getInfo: () => ({}) };',
            'headers': <String, dynamic>{},
          });

      final result = await client.fetchPluginRemoteUrl(
        url: 'https://raw.githubusercontent.com/a/b/main/plugin.cjs',
        fallbackUrls: const <String>['https://mirror.example.com/plugin.cjs'],
        headers: const <String, String>{'Accept': '*/*'},
      );

      final request = server.requests.single;
      expect(request.path, '/api/v1/plugins/fetch-url');
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      expect(
        body['url'],
        'https://raw.githubusercontent.com/a/b/main/plugin.cjs',
      );
      expect(body['urls'], <String>['https://mirror.example.com/plugin.cjs']);
      expect((body['headers'] as Map)['Accept'], '*/*');
      expect(body['acceptErrorStatus'], isFalse);

      expect(result.ok, isTrue);
      expect(result.status, 200);
      expect(result.text, contains('getInfo'));
      // 正文按 UTF-8 还原成字节，供 `FetchResponse.body` 使用。
      expect(utf8.decode(result.bytes), result.text);
      expect(result.headers['content-type'], 'application/javascript');
    });

    test('fetchPluginRemoteUrl 支持 acceptErrorStatus 读回错误正文', () async {
      server.onPluginFetchUrl = (_) => httpJsonResponse(<String, dynamic>{
        'url': 'https://api.github.com/repos/a/b/releases/latest',
        'status': 404,
        'ok': false,
        'contentType': 'application/json',
        'contentEncoding': '',
        'brotliDecoded': false,
        'text': '{"message":"Not Found"}',
        'headers': <String, dynamic>{'x-ratelimit-remaining': '0'},
      });

      final result = await client.fetchPluginRemoteUrl(
        url: 'https://api.github.com/repos/a/b/releases/latest',
        acceptErrorStatus: true,
      );

      final body =
          jsonDecode(server.requests.single.body) as Map<String, dynamic>;
      expect(body['acceptErrorStatus'], isTrue);
      expect(result.ok, isFalse);
      expect(result.status, 404);
      expect(result.headers['x-ratelimit-remaining'], '0');
    });

    test('fetchPluginRemoteUrl 透出服务端错误文案', () async {
      server.failEverything = true;

      await expectLater(
        client.fetchPluginRemoteUrl(url: 'https://example.com/a.cjs'),
        throwsA(
          isA<BreezeServerException>().having(
            (error) => error.message,
            'message',
            contains('boom'),
          ),
        ),
      );
    });

    test('fetchCloudPluginList 不带 sourceUrl 时交给服务端走降级链', () async {
      server.onCloudList = (recorded) {
        expect(recorded.request.url.queryParameters['sourceUrl'], isNull);
        return httpJsonResponse(<String, dynamic>{
          'url': 'https://cdn.example.com/plugins_data.json',
          'payload': '[{"repo":"a/b"}]',
        });
      };

      final list = await client.fetchCloudPluginList();

      expect(list.url, 'https://cdn.example.com/plugins_data.json');
      expect(jsonDecode(list.payload), isA<List<dynamic>>());
    });

    test('fetchCloudPluginList 转发 sourceUrl', () async {
      server.onCloudList = (recorded) {
        expect(
          recorded.request.url.queryParameters['sourceUrl'],
          'https://raw.githubusercontent.com/a/b/main/plugins_data.json',
        );
        return httpJsonResponse(<String, dynamic>{
          'url': 'https://mirror/a.json',
          'payload': '[]',
        });
      };

      final list = await client.fetchCloudPluginList(
        sourceUrl:
            'https://raw.githubusercontent.com/a/b/main/plugins_data.json',
      );

      expect(list.payload, '[]');
    });

    test('checkPluginUpdate 解析版本与通道', () async {
      server.onCheckUpdate = (recorded) {
        final body = jsonDecode(recorded.body) as Map<String, dynamic>;
        expect(body['npmName'], 'breeze-plugin');
        expect(body['updateUrl'], '');
        return httpJsonResponse(<String, dynamic>{
          'version': '1.4.2',
          'channel': 'npm',
          'url': 'https://registry.npmmirror.com/breeze-plugin',
        });
      };

      final check = await client.checkPluginUpdate(npmName: 'breeze-plugin');

      expect(check.version, '1.4.2');
      expect(check.channel, 'npm');
      expect(check.url, contains('npmmirror'));
    });

    test('inspectPluginScript 提交脚本并返回 getInfo', () async {
      server.onInspect = (recorded) {
        final body = jsonDecode(recorded.body) as Map<String, dynamic>;
        expect(body['script'], contains('getInfo'));
        return httpJsonResponse(<String, dynamic>{
          'info': <String, dynamic>{
            'uuid': 'uuid-from-server',
            'version': '9.9.9',
          },
        });
      };

      final info = await client.inspectPluginScript('function getInfo() {}');

      expect(info['uuid'], 'uuid-from-server');
      expect(info['version'], '9.9.9');
    });

    test('inspectPluginScript 缺 info 时抛错', () async {
      server.onInspect = (_) => httpJsonResponse(<String, dynamic>{});

      await expectLater(
        client.inspectPluginScript('function getInfo() {}'),
        throwsA(isA<BreezeServerException>()),
      );
    });
  });

  group('服务端存储', () {
    test('getStorageStats 解析四项占用', () async {
      server.storageStats = <String, dynamic>{
        'cacheBytes': 2048,
        'downloadsBytes': 4096,
        'databaseBytes': 8192,
        'totalBytes': 14336,
      };

      final stats = await client.getStorageStats();

      expect(server.requests.single.path, '/api/v1/storage/stats');
      expect(stats.cacheBytes, 2048);
      expect(stats.downloadsBytes, 4096);
      expect(stats.databaseBytes, 8192);
      expect(stats.totalBytes, 14336);
    });

    test('clearServerCache 返回释放字节数', () async {
      server.clearCacheResult = <String, dynamic>{
        'clearedBytes': 512,
        'remainingCacheBytes': 32,
      };

      final result = await client.clearServerCache();

      final request = server.requests.single;
      expect(request.path, '/api/v1/storage/clear-cache');
      expect(request.request.method, 'POST');
      expect(result.clearedBytes, 512);
      expect(result.remainingCacheBytes, 32);
    });

    test('存储接口失败时抛 BreezeServerException', () async {
      server.failEverything = true;

      await expectLater(
        client.getStorageStats(),
        throwsA(isA<BreezeServerException>()),
      );
    });
  });
}
