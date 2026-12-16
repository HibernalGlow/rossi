import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/network/server/breeze_server_client.dart';
import 'package:zephyr/page/setting/global/widgets.dart';

import 'support/fake_breeze_server.dart';

/// 服务端运行时网络：客户端读写契约 + 设置页区块。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    await LocaleSettings.setLocale(AppLocale.zhCn);
  });

  group('BreezeServerClient runtime network', () {
    test('getRuntimeNetwork 解析服务端快照', () async {
      final server = FakeBreezeServer()
        ..network = <String, dynamic>{
          'proxy': 'http://127.0.0.1:7890',
          'socks5Proxy': '',
          'dohEnabled': true,
          'dohProviders': ['https://doh.pub/dns-query'],
          'tlsVerify': true,
          'allowPrivateNetwork': false,
          'requestsBlocked': false,
        };
      final client = BreezeServerClient(
        baseUrl: 'http://server.local:8080',
        httpClient: server.client,
      );

      final network = await client.getRuntimeNetwork();

      expect(network.proxy, 'http://127.0.0.1:7890');
      expect(network.socks5Proxy, '');
      expect(network.dohEnabled, isTrue);
      expect(network.dohProviders, ['https://doh.pub/dns-query']);
      expect(network.tlsVerify, isTrue);
      expect(network.allowPrivateNetwork, isFalse);
      expect(network.requestsBlocked, isFalse);
      client.close();
    });

    test('缺字段时回退到默认值（allowPrivateNetwork 默认放行）', () async {
      final server = FakeBreezeServer()
        ..network = <String, dynamic>{'proxy': ''};
      final client = BreezeServerClient(
        baseUrl: 'http://server.local:8080',
        httpClient: server.client,
      );

      final network = await client.getRuntimeNetwork();

      expect(network.dohProviders, isEmpty);
      expect(network.tlsVerify, isFalse);
      expect(network.allowPrivateNetwork, isTrue);
      client.close();
    });

    test('updateRuntimeNetwork 提交完整快照并返回生效值', () async {
      final server = FakeBreezeServer();
      final client = BreezeServerClient(
        baseUrl: 'http://server.local:8080',
        httpClient: server.client,
      );

      final applied = await client.updateRuntimeNetwork(
        const ServerRuntimeNetwork(
          proxy: 'http://127.0.0.1:7890',
          dohEnabled: true,
          dohProviders: ['https://doh.pub/dns-query'],
          allowPrivateNetwork: false,
        ),
      );

      expect(applied.proxy, 'http://127.0.0.1:7890');
      expect(applied.dohEnabled, isTrue);
      expect(applied.allowPrivateNetwork, isFalse);
      expect(server.network['proxy'], 'http://127.0.0.1:7890');
      expect(server.network['allowPrivateNetwork'], isFalse);
      // 请求走的是 PUT + JSON。
      final recorded = server.requests.last;
      expect(recorded.request.method, 'PUT');
      expect(recorded.path, '/api/v1/runtime/network');
      client.close();
    });

    test('模型 JSON 往返与相等性', () {
      const network = ServerRuntimeNetwork(
        proxy: 'p',
        socks5Proxy: 's',
        dohEnabled: true,
        dohProviders: ['a', 'b'],
        tlsVerify: true,
        allowPrivateNetwork: false,
        requestsBlocked: true,
      );
      final decoded = ServerRuntimeNetwork.fromJson(network.toJson());
      expect(decoded, network);
      expect(decoded.hashCode, network.hashCode);
      expect(decoded.toString(), contains('proxy: p'));
      expect(network.copyWith(proxy: 'x').proxy, 'x');
      expect(network.copyWith(proxy: 'x').socks5Proxy, 's');
    });
  });

  group('ServerNetworkSection', () {
    Future<void> pump(
      WidgetTester tester,
      BreezeServerClient client, {
      List<BreezeServerClient>? sink,
    }) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: ServerNetworkSection(
                clientResolver: () {
                  sink?.add(client);
                  return client;
                },
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('加载后展示代理 / TLS / 内网开关', (tester) async {
      final server = FakeBreezeServer()
        ..network = <String, dynamic>{
          'proxy': 'http://127.0.0.1:7890',
          'socks5Proxy': '',
          'dohEnabled': false,
          'dohProviders': <String>[],
          'tlsVerify': true,
          'allowPrivateNetwork': true,
          'requestsBlocked': false,
        };
      final client = BreezeServerClient(
        baseUrl: 'http://server.local:8080',
        httpClient: server.client,
      );

      await pump(tester, client);

      expect(find.text(t.settings.serverNetworkProxy), findsOneWidget);
      expect(find.text('http://127.0.0.1:7890'), findsOneWidget);
      expect(find.text(t.settings.serverNetworkTlsVerify), findsOneWidget);
      expect(find.text(t.settings.serverNetworkAllowPrivate), findsOneWidget);
    });

    testWidgets('切换 TLS 校验会 PUT 到服务端', (tester) async {
      final server = FakeBreezeServer();
      final client = BreezeServerClient(
        baseUrl: 'http://server.local:8080',
        httpClient: server.client,
      );

      await pump(tester, client);

      await tester.tap(find.text(t.settings.serverNetworkTlsVerify));
      await tester.pumpAndSettle();

      expect(server.network['tlsVerify'], isTrue);
      final puts = server.requests.where(
        (recorded) => recorded.request.method == 'PUT',
      );
      expect(puts.length, 1);
    });

    testWidgets('没有可用服务端时给出提示而不是空白', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: ServerNetworkSection(clientResolver: _nullClient),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text(t.settings.serverNetworkUnavailable), findsOneWidget);
    });
  });
}

BreezeServerClient? _nullClient() => null;
