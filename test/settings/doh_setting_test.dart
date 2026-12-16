import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/page/setting/global/doh_setting_page.dart';
import 'package:zephyr/provider/global_setting_provider.dart';
import 'package:zephyr/ui/ui.dart';

import '../support/global_setting_test_helper.dart';

void main() {
  Future<GlobalSettingStore> pumpPage(WidgetTester tester) async {
    await LocaleSettings.setLocale(AppLocale.zhCn);
    final store = resetGlobalSettingForTest();
    await tester.pumpWidget(
      ProviderScope(child: const MaterialApp(home: DohSettingPage())),
    );
    await tester.pump();
    return store;
  }

  testWidgets('DoH 开关与端点增删', (tester) async {
    final store = await pumpPage(tester);
    expect(store.state.dohSetting.enabled, isFalse);
    expect(store.state.dohSetting.providers, defaultDohProviders);
    expect(find.text(t.settings.dohIpHint), findsOneWidget);

    await tester.tap(
      find.descendant(
        of: find.widgetWithText(CalmListTile, t.settings.doh),
        matching: find.byType(CalmSwitch),
      ),
    );
    await tester.pump();
    expect(store.state.dohSetting.enabled, isTrue);

    await tester.tap(find.byIcon(Icons.delete_outline_rounded).first);
    await tester.pump();
    expect(
      store.state.dohSetting.providers.length,
      defaultDohProviders.length - 1,
    );

    await tester.tap(find.text(t.settings.dohAdd));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(
        of: find.byType(Dialog),
        matching: find.byType(TextField),
      ),
      'https://example.com/dns-query',
    );
    await tester.tap(find.text(t.common.ok));
    await tester.pumpAndSettle();
    expect(
      store.state.dohSetting.providers,
      contains('https://example.com/dns-query'),
    );

    // 非 https 地址必须被拒绝，且不写进设置。
    final before = store.state.dohSetting.providers.length;
    await tester.tap(find.text(t.settings.dohAdd));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(
        of: find.byType(Dialog),
        matching: find.byType(TextField),
      ),
      'http://insecure.example/dns-query',
    );
    await tester.tap(find.text(t.common.ok));
    await tester.pump();
    expect(find.text(t.settings.dohInvalidUrl), findsOneWidget);
    expect(store.state.dohSetting.providers.length, before);
  });
}
