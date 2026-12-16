import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/network/server/breeze_server_client.dart';
import 'package:zephyr/network/server/server_bootstrap.dart';
import 'package:zephyr/widgets/server_setup_app.dart';

import 'support/fake_breeze_server.dart';

/// Web 服务器连接引导页：地址填好 → 探活 → 保存 → 回调重跑启动流程。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    LocaleSettings.setLocale(AppLocale.enUs);
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  testWidgets('探活成功后保存地址并触发 onConnected', (tester) async {
    final server = FakeBreezeServer();
    var connected = 0;

    await tester.pumpWidget(
      ServerSetupApp(
        initialUrl: 'server.local:8080',
        onConnected: () async => connected++,
        clientFactory: (baseUrl) =>
            BreezeServerClient(baseUrl: baseUrl, httpClient: server.client),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(t.settings.serverConnectTitle), findsOneWidget);
    expect(find.text(t.settings.serverConnectAction), findsOneWidget);

    await tester.tap(find.text(t.settings.serverConnectAction));
    await tester.pumpAndSettle();

    expect(connected, 1);
    // 规范化后落库（补协议）。
    expect(await readSavedServerUrl(), 'http://server.local:8080');
  });

  testWidgets('探活失败时显示错误且不回落启动流程', (tester) async {
    final server = FakeBreezeServer()..failEverything = true;
    var connected = 0;

    await tester.pumpWidget(
      ServerSetupApp(
        initialUrl: 'dead.local:1',
        onConnected: () async => connected++,
        clientFactory: (baseUrl) =>
            BreezeServerClient(baseUrl: baseUrl, httpClient: server.client),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text(t.settings.serverConnectAction));
    await tester.pumpAndSettle();

    expect(connected, 0);
    expect(await readSavedServerUrl(), '');
  });

  testWidgets('地址为空时提示先填写，不发请求', (tester) async {
    var connected = 0;

    await tester.pumpWidget(
      ServerSetupApp(initialUrl: '', onConnected: () async => connected++),
    );
    // 空地址时同源按钮可能不显示，这里只点主按钮。
    await tester.pumpAndSettle();

    await tester.tap(find.text(t.settings.serverConnectAction));
    await tester.pumpAndSettle();

    expect(connected, 0);
    expect(find.text(t.settings.serverUrlInvalid), findsWidgets);
  });

  testWidgets('原生：切回纯本地模式按钮触发回调', (tester) async {
    final server = FakeBreezeServer()..failEverything = true;
    var switched = 0;

    await tester.pumpWidget(
      ServerSetupApp(
        initialUrl: 'dead.local:1',
        onConnected: () async {},
        clientFactory: (baseUrl) =>
            BreezeServerClient(baseUrl: baseUrl, httpClient: server.client),
        onSwitchToLocal: () async => switched++,
      ),
    );
    await tester.pumpAndSettle();

    // 原生才有这条退路，且提示文案一起出现。
    expect(find.text(t.settings.serverSwitchToLocal), findsOneWidget);

    await tester.tap(find.text(t.settings.serverSwitchToLocal));
    await tester.pumpAndSettle();

    expect(switched, 1);
  });

  testWidgets('Web：没有切回本地模式的入口', (tester) async {
    await tester.pumpWidget(
      ServerSetupApp(initialUrl: '', onConnected: () async {}),
    );
    await tester.pumpAndSettle();

    expect(find.text(t.settings.serverSwitchToLocal), findsNothing);
  });

  testWidgets('启动失败原因在首屏就展示', (tester) async {
    await tester.pumpWidget(
      ServerSetupApp(
        initialUrl: '',
        initialError: '无法连接 breeze-server',
        onConnected: () async {},
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('无法连接 breeze-server'), findsWidgets);
  });
}
