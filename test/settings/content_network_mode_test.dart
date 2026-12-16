import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zephyr/config/client_mode/app_client_mode.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/page/setting/global/content_network_setting_page.dart';
import 'package:zephyr/page/setting/global/doh_setting_page.dart';

import '../support/global_setting_test_helper.dart';

/// 网络设置页按运行模式分区：纯本地只显示客户端网络。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    await LocaleSettings.setLocale(AppLocale.zhCn);
    SharedPreferences.setMockInitialValues(<String, Object>{});
    AppClientModeStore.debugReset();
    resetGlobalSettingForTest();
  });

  tearDown(AppClientModeStore.debugReset);

  Future<void> pumpPage(WidgetTester tester, Widget page) async {
    await tester.pumpWidget(ProviderScope(child: MaterialApp(home: page)));
    await tester.pumpAndSettle();
  }

  testWidgets('纯本地模式：保留客户端网络，不出现服务端网络', (tester) async {
    expect(AppClientModeStore.isLocalMode, isTrue);

    await pumpPage(tester, const ContentNetworkSettingPage());

    expect(find.text(t.settings.network), findsOneWidget);
    expect(find.text(t.settings.proxy), findsOneWidget);
    expect(find.text(t.settings.doh), findsOneWidget);
    expect(find.text(t.settings.serverNetwork), findsNothing);
  });

  testWidgets('纯本地模式的 DoH 页仍是客户端配置，没有服务端 DoH 区块', (tester) async {
    await pumpPage(tester, const DohSettingPage());

    expect(find.text(t.settings.dohProviders), findsOneWidget);
    expect(find.text(t.settings.dohAdd), findsOneWidget);
    expect(find.text(t.settings.serverNetwork), findsNothing);
  });
}
