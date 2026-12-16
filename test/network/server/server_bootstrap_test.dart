import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zephyr/network/server/breeze_server_client.dart';
import 'package:zephyr/network/server/server_bootstrap.dart';
import 'package:zephyr/network/server/server_endpoint.dart';
import 'package:zephyr/network/server/server_session.dart';

import 'support/fake_breeze_server.dart';

/// Web 启动引导：地址规范化、SharedPreferences 持久化、探活与降级。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('normalizeServerUrl', () {
    test('空串保持空串（表示「未配置」）', () {
      expect(normalizeServerUrl(''), '');
      expect(normalizeServerUrl('   '), '');
    });

    test('缺少协议时补 http://，主机名小写，去掉尾部斜杠', () {
      expect(
        normalizeServerUrl('192.168.1.10:8080'),
        'http://192.168.1.10:8080',
      );
      expect(
        normalizeServerUrl('HTTP://Host.Example:8080/'),
        'http://host.example:8080',
      );
      expect(normalizeServerUrl('https://a.b/'), 'https://a.b');
    });

    test('保留路径前缀（反向代理场景）但去掉尾部斜杠', () {
      expect(
        normalizeServerUrl('https://example.com/breeze/'),
        'https://example.com/breeze',
      );
    });

    test('无法解析出主机时返回空串', () {
      expect(normalizeServerUrl('::::'), '');
    });
  });

  group('SharedPreferences 持久化', () {
    test('未保存时返回空串', () async {
      expect(await readSavedServerUrl(), '');
    });

    test('保存后读回规范化地址', () async {
      await saveServerUrl('  nas.local:9000/  ');
      expect(await readSavedServerUrl(), 'http://nas.local:9000');
    });

    test('保存空串等于清除配置', () async {
      await saveServerUrl('nas.local:9000');
      expect(await readSavedServerUrl(), isNotEmpty);
      await saveServerUrl('   ');
      expect(await readSavedServerUrl(), '');
    });
  });

  group('resolveServerEndpoint', () {
    test('overrideUrl 优先，探活成功后返回该地址', () async {
      final server = FakeBreezeServer();
      final resolution = await resolveServerEndpoint(
        overrideUrl: 'override.local:1234',
        clientFactory: (baseUrl) =>
            BreezeServerClient(baseUrl: baseUrl, httpClient: server.client),
      );
      expect(resolution.baseUrl, 'http://override.local:1234');
      expect(resolution.health.isOk, isTrue);
      expect(resolution.health.version, '0.1.0');
      expect(resolution.health.schemaVersion, 3);
    });

    test('保存的地址可用时直接使用', () async {
      await saveServerUrl('saved.local:8080');
      final server = FakeBreezeServer();
      final resolution = await resolveServerEndpoint(
        clientFactory: (baseUrl) =>
            BreezeServerClient(baseUrl: baseUrl, httpClient: server.client),
      );
      expect(resolution.baseUrl, 'http://saved.local:8080');
    });

    test('全部候选都不可用时抛 RemoteServerUnavailable', () async {
      final server = FakeBreezeServer()..failEverything = true;
      await expectLater(
        resolveServerEndpoint(
          overrideUrl: 'dead.local:1',
          clientFactory: (baseUrl) =>
              BreezeServerClient(baseUrl: baseUrl, httpClient: server.client),
        ),
        throwsA(isA<RemoteServerUnavailable>()),
      );
    });
  });

  group('ServerSession', () {
    test('未连接时 requireClient 抛 StateError，isConnected 为 false', () async {
      await ServerSession.instance.disconnect();
      expect(ServerSession.instance.isConnected, isFalse);
      expect(ServerSession.instance.baseUrl, '');
      expect(() => ServerSession.instance.requireClient, throwsStateError);
    });

    test('attach 后可取客户端与地址，disconnect 后清空', () async {
      final server = FakeBreezeServer();
      final client = BreezeServerClient(
        baseUrl: 'http://session.local:8080',
        httpClient: server.client,
      );
      ServerSession.instance.attach(
        baseUrl: 'http://session.local:8080',
        client: client,
      );

      expect(ServerSession.instance.isConnected, isTrue);
      expect(ServerSession.instance.baseUrl, 'http://session.local:8080');
      expect(ServerSession.instance.requireClient.baseUrl, client.baseUrl);

      await ServerSession.instance.disconnect();
      expect(ServerSession.instance.isConnected, isFalse);
    });
  });
}
