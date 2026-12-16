import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zephyr/config/client_mode/app_client_mode.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/page/setting/global/client_mode_setting_page.dart';

/// 运行模式设置页：读取已保存配置、切换模式、重启提示。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    await LocaleSettings.setLocale(AppLocale.zhCn);
    SharedPreferences.setMockInitialValues(<String, Object>{});
    AppClientModeStore.debugReset();
  });

  tearDown(AppClientModeStore.debugReset);

  Future<void> pumpPage(
    WidgetTester tester, {
    Future<void> Function()? onRebootstrap,
  }) async {
    await tester.pumpWidget(
      MaterialApp(home: ClientModeSettingPage(onRebootstrap: onRebootstrap)),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('默认展示纯本地模式，且不出现服务器地址', (tester) async {
    await pumpPage(tester);

    expect(find.text(t.settings.clientModeTitle), findsOneWidget);
    expect(find.text(t.settings.clientModeLocal), findsWidgets);
    expect(find.text(t.settings.clientModeLocalDesc), findsOneWidget);
    expect(find.text(t.settings.serverUrl), findsNothing);
  });

  testWidgets('已保存服务端模式时展示地址与连接测试', (tester) async {
    // 页面 `initState` 会重新 `load()`，所以这里直接写 mock 偏好而不是 debugOverride。
    SharedPreferences.setMockInitialValues(<String, Object>{
      kAppClientModePreferenceKey: 'server',
      kServerUrlPreferenceKey: 'http://server.local:8080',
    });
    await pumpPage(tester);

    expect(find.text(t.settings.clientModeServer), findsWidgets);
    // 分组标题与条目同名，这里只断言至少各出现一次。
    expect(find.text(t.settings.serverUrl), findsWidgets);
    expect(find.text('http://server.local:8080'), findsOneWidget);
    expect(find.text(t.settings.serverUrlTest), findsOneWidget);
  });

  testWidgets('切到服务端模式：落盘 + 弹出重启提示 + 回调可重启', (tester) async {
    var restarted = 0;
    await pumpPage(tester, onRebootstrap: () async => restarted++);

    // 打开模式下拉，选中「完整 C/S 模式」。
    await tester.tap(find.text(t.settings.clientModeLocal).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text(t.settings.clientModeServer).last);
    await tester.pumpAndSettle();

    // 模式已写入 SharedPreferences。
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(kAppClientModePreferenceKey), 'server');
    expect(AppClientModeStore.isServerMode, isTrue);

    // 重启提示出现，点「立即重启」触发回调。
    expect(find.text(t.settings.clientModeRestartTitle), findsOneWidget);
    await tester.tap(find.text(t.settings.clientModeRestartNow));
    await tester.pumpAndSettle();
    expect(restarted, 1);
  });

  testWidgets('没有重启回调时提示里只有确认按钮', (tester) async {
    await pumpPage(tester);

    await tester.tap(find.text(t.settings.clientModeLocal).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text(t.settings.clientModeServer).last);
    await tester.pumpAndSettle();

    expect(find.text(t.settings.clientModeRestartTitle), findsOneWidget);
    expect(find.text(t.settings.clientModeRestartNow), findsNothing);
    expect(find.text(t.common.ok), findsWidgets);
  });
}
