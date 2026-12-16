import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:zephyr/config/client_mode/app_client_mode.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/network/http/wind_http_shared.dart';
import 'package:zephyr/network/server/breeze_server_client.dart';
import 'package:zephyr/network/server/server_session.dart';
import 'package:zephyr/network/utils/github_proxy.dart';
import 'package:zephyr/plugin/plugin_runtime_bridge.dart';
import 'package:zephyr/plugin/utils/plugin_cloud_download_utils.dart';
import 'package:zephyr/plugin/utils/plugin_remote_fetch_utils.dart';
import 'package:zephyr/plugin/utils/plugin_update_channel_utils.dart';

import '../network/server/support/fake_breeze_server.dart';

/// 完整 C/S 模式（`AppClientModeStore.isServerMode`）下插件远端抓取全部走
/// `breeze-server`，本地模式保持原样。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeBreezeServer server;
  late BreezeServerClient client;

  setUp(() async {
    PluginRuntimeBridge.overrideForTest = null;
    await LocaleSettings.setLocale(AppLocale.zhCn);
    AppClientModeStore.debugOverride(
      mode: AppClientMode.server,
      serverUrl: 'http://127.0.0.1:8080',
    );
    server = FakeBreezeServer();
    client = BreezeServerClient(
      baseUrl: 'http://127.0.0.1:8080',
      httpClient: server.client,
    );
    ServerSession.instance.attach(
      baseUrl: 'http://127.0.0.1:8080',
      client: client,
    );
  });

  tearDown(() async {
    PluginRuntimeBridge.overrideForTest = null;
    await ServerSession.instance.disconnect();
    AppClientModeStore.debugReset();
  });

  /// 让 mock 的 `fetch-url` 返回一条成功结果。
  void stubFetchUrl({
    String text = 'module.exports = { getInfo: () => ({ uuid: "u" }) };',
    bool brotliDecoded = false,
    int status = 200,
    String? url,
  }) {
    server.onPluginFetchUrl = (recorded) => httpJsonResponse(<String, dynamic>{
      'url': url ?? (jsonDecode(recorded.body)['url']?.toString() ?? ''),
      'status': status,
      'ok': status >= 200 && status < 300,
      'contentType': 'application/javascript',
      'contentEncoding': '',
      'brotliDecoded': brotliDecoded,
      'text': text,
      'headers': <String, dynamic>{},
    });
  }

  group('fetchPluginRemote', () {
    test('C/S 模式走服务端并返回 FetchResponse', () async {
      stubFetchUrl(text: 'module.exports = {};');

      final remote = await fetchPluginRemote(
        'https://raw.githubusercontent.com/a/b/main/plugin.cjs',
        headers: const <String, String>{'Accept': '*/*'},
      );

      final request = server.requests.single;
      expect(request.path, '/api/v1/plugins/fetch-url');
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      expect(body['acceptErrorStatus'], isTrue);
      expect((body['headers'] as Map)['Accept'], '*/*');
      expect(remote.response.status, 200);
      expect(remote.response.ok, isTrue);
      expect(remote.response.text, 'module.exports = {};');
      expect(remote.brotliDecoded, isFalse);
    });

    test('非 2xx 抛 FetchException 并保留响应', () async {
      stubFetchUrl(text: '<html>404</html>', status: 404);

      await expectLater(
        fetchPluginRemote('https://cdn.example.com/missing.cjs'),
        throwsA(isA<FetchException>().having((e) => e.status, 'status', 404)),
      );
    });

    test('服务端错误转成 StateError（文案可被错误归一识别）', () async {
      server.failEverything = true;

      await expectLater(
        fetchPluginRemote('https://cdn.example.com/a.cjs'),
        throwsA(isA<StateError>()),
      );
    });
  });

  test('生产桥工厂在 C/S 模式把插件任务发给服务端 runtime', () async {
    server.onPluginCall = (_) => httpJsonResponse(<String, dynamic>{
      'source': 'plugin-1',
      'data': <String, dynamic>{'ok': true},
    });

    final result = await PluginRuntimeBridge.I.taskCall(
      runtimeName: 'plugin-1',
      source: 'plugin-1',
      taskGroupKey: '',
      isOnce: false,
      fnPath: 'getInfo',
      argsJson: '{}',
    );

    expect(utf8.decode(result.bytes), contains('"ok":true'));
    expect(server.requests.single.path, '/api/v1/plugins/plugin-1/call');
  });

  group('云端插件列表', () {
    test('C/S 模式一次请求拿回降级链结果', () async {
      server.onCloudList = (recorded) => httpJsonResponse(<String, dynamic>{
        'url': 'https://api.windy-78.site/plugin-list',
        'payload': '[{"repo":"a/b","manifest":{"uuid":"u1"}}]',
      });

      final payload = await fetchCloudPluginListWithCdnFallback();

      expect(server.requests.single.path, '/api/v1/plugins/cloud-list');
      expect(jsonDecode(payload), isA<List<dynamic>>());
    });

    test('空列表视为失败', () async {
      server.onCloudList = (_) => httpJsonResponse(<String, dynamic>{
        'url': 'https://cdn.example.com/plugins_data.json',
        'payload': '   ',
      });

      await expectLater(
        fetchCloudPluginListWithCdnFallback(),
        throwsA(isA<StateError>()),
      );
    });

    test('fetchCloudPluginListPayload 把 sourceUrl 交给服务端', () async {
      server.onCloudList = (recorded) => httpJsonResponse(<String, dynamic>{
        'url': 'https://mirror/plugins_data.json',
        'payload': '[]',
      });

      await fetchCloudPluginListPayload(
        'https://raw.githubusercontent.com/a/b/main/plugins_data.json',
      );

      expect(
        server.requests.single.request.url.queryParameters['sourceUrl'],
        'https://raw.githubusercontent.com/a/b/main/plugins_data.json',
      );
    });
  });

  group('更新通道', () {
    test('npm / updateUrl 版本检查都由服务端解析', () async {
      server.onCheckUpdate = (recorded) {
        final body = jsonDecode(recorded.body) as Map<String, dynamic>;
        expect(body['npmName'], 'breeze-plugin');
        return httpJsonResponse(<String, dynamic>{
          'version': '3.1.4',
          'channel': 'npm',
          'url': 'https://registry.npmmirror.com/breeze-plugin',
        });
      };

      final version = await fetchSelfChannelLatestVersion(
        npmName: ' breeze-plugin ',
        updateUrl: '',
      );
      expect(version, '3.1.4');

      final npmOnly = await fetchNpmLatestVersion('breeze-plugin');
      expect(npmOnly, '3.1.4');
    });

    test('只有 updateUrl 时也走服务端', () async {
      server.onCheckUpdate = (recorded) {
        final body = jsonDecode(recorded.body) as Map<String, dynamic>;
        expect(
          body['updateUrl'],
          'https://api.github.com/repos/a/b/releases/latest',
        );
        return httpJsonResponse(<String, dynamic>{
          'version': 'v2.0.0',
          'channel': 'updateUrl',
          'url': 'https://api.windy-78.site/breeze',
        });
      };

      final version = await fetchUpdateUrlLatestVersion(
        'https://api.github.com/repos/a/b/releases/latest',
      );
      expect(version, 'v2.0.0');
    });

    test('两个通道都为空时报错', () async {
      await expectLater(
        fetchSelfChannelLatestVersion(npmName: '', updateUrl: ''),
        throwsA(isA<StateError>()),
      );
    });
  });

  group('插件资源下载', () {
    test('服务端已解压 brotli 时不再本地解压', () async {
      const script = 'module.exports = { getInfo: () => ({ uuid: "u" }) };';
      stubFetchUrl(text: script, brotliDecoded: true);

      final payload = await downloadPluginAssetWithFallback(
        'https://cdn.jsdelivr.net/npm/a@1.0.0/dist/a.bundle.cjs.br',
      );

      // 命中的是第一个候选（gh-proxy 前缀），服务端已解压。
      expect(payload.alreadyDecoded, isTrue);
      final decoded = await decodeDownloadedPluginScript(payload: payload);
      expect(decoded, script);
    });

    test('服务端返回网页时继续尝试下一个候选', () async {
      var calls = 0;
      server.onPluginFetchUrl = (recorded) {
        calls++;
        final isFirst = calls == 1;
        return httpJsonResponse(<String, dynamic>{
          'url': jsonDecode(recorded.body)['url']?.toString() ?? '',
          'status': 200,
          'ok': true,
          'contentType': isFirst ? 'text/html' : 'application/javascript',
          'contentEncoding': '',
          'brotliDecoded': false,
          'text': isFirst
              ? '<!DOCTYPE html><html><body>404</body></html>'
              : 'module.exports = {};',
          'headers': <String, dynamic>{},
        });
      };

      // GitHub 地址会生成「加速前缀 + 直链」多个候选，第一个返回网页时继续下一个。
      final payload = await downloadPluginAssetWithFallback(
        'https://raw.githubusercontent.com/a/b/main/plugin.cjs',
      );

      expect(calls, 2);
      final decoded = await decodeDownloadedPluginScript(payload: payload);
      expect(decoded, 'module.exports = {};');
    });
  });

  group('getInfo 与调试 bundle', () {
    test('callGetInfoByGlobalQjs 交给服务端 inspect', () async {
      server.onInspect = (_) => httpJsonResponse(<String, dynamic>{
        'info': <String, dynamic>{'uuid': 'remote-uuid', 'version': '5.0.0'},
      });

      final info = await callGetInfoByGlobalQjs('function getInfo() {}');

      expect(server.requests.single.path, '/api/v1/plugins/inspect');
      expect(info['uuid'], 'remote-uuid');
      expect(readUuidFromInfo(info), 'remote-uuid');
      expect(readVersionFromInfo(info), '5.0.0');
    });

    test('fetchPluginDebugBundle 走服务端', () async {
      stubFetchUrl(text: 'module.exports = { debug: true };');

      final bundle = await fetchPluginDebugBundle(
        'https://raw.githubusercontent.com/a/b/main/debug.cjs',
      );

      expect(server.requests.single.path, '/api/v1/plugins/fetch-url');
      expect(bundle, 'module.exports = { debug: true };');
    });

    test('调试地址为空时直接报错', () async {
      await expectLater(
        fetchPluginDebugBundle('  '),
        throwsA(isA<ArgumentError>()),
      );
    });
  });

  group('release 链', () {
    test('fetchReleaseData 在 C/S 模式走服务端并解析 JSON', () async {
      server.onPluginFetchUrl = (recorded) =>
          httpJsonResponse(<String, dynamic>{
            'url': jsonDecode(recorded.body)['url']?.toString() ?? '',
            'status': 200,
            'ok': true,
            'contentType': 'application/json',
            'contentEncoding': '',
            'brotliDecoded': false,
            'text': jsonEncode(<String, dynamic>{
              'tag_name': 'v1.0.0',
              'assets': <Object>[],
            }),
            'headers': <String, dynamic>{},
          });

      final release = await fetchReleaseData(
        'https://api.github.com/repos/breeze-project-org/Breeze/releases/latest',
      );

      expect(server.requests.single.path, '/api/v1/plugins/fetch-url');
      expect(release['tag_name'], 'v1.0.0');
    });

    test('服务端返回 404 时透出可归一的错误文案', () async {
      server.onPluginFetchUrl = (recorded) =>
          httpJsonResponse(<String, dynamic>{
            'url': jsonDecode(recorded.body)['url']?.toString() ?? '',
            'status': 404,
            'ok': false,
            'contentType': 'application/json',
            'contentEncoding': '',
            'brotliDecoded': false,
            'text': '{"message":"Not Found"}',
            'headers': <String, dynamic>{},
          });

      await expectLater(
        fetchReleaseData('https://api.github.com/repos/a/b/releases/latest'),
        throwsA(
          isA<Exception>()
              .having(
                (error) => error.toString(),
                'message',
                contains('所有加速通道均失效'),
              )
              // 服务端返回的 404 正文被保留下来，客户端仍能按状态码归一文案。
              .having(
                (error) => error.toString(),
                'message',
                contains('HTTP 404'),
              ),
        ),
      );
    });
  });
}
