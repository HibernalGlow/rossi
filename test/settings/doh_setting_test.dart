import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/page/setting/global/doh_setting_page.dart';
import 'package:venire_design_system/venire_design_system.dart';

class _TestGlobalSettingCubit extends GlobalSettingCubit {
  @override
  void updateState(GlobalSettingState Function(GlobalSettingState) updates) {
    emit(updates(state));
  }
}

void main() {
  Future<_TestGlobalSettingCubit> pumpPage(WidgetTester tester) async {
    await LocaleSettings.setLocale(AppLocale.zhCn);
    final cubit = _TestGlobalSettingCubit();
    await tester.pumpWidget(
      BlocProvider<GlobalSettingCubit>.value(
        value: cubit,
        child: const MaterialApp(home: DohSettingPage()),
      ),
    );
    await tester.pump();
    return cubit;
  }

  testWidgets('DoH 开关与端点增删', (tester) async {
    final cubit = await pumpPage(tester);
    // 上游 v3.0.38 起 DoH 默认关闭（deretame 72deec0d9「doh改为默认关闭」）。
    expect(cubit.state.dohSetting.enabled, isFalse);
    expect(cubit.state.dohSetting.providers, defaultDohProviders);

    // 设置行用的是 M3E 开关（SettingGroup.switchTile）。
    await tester.tap(find.byType(M3ESwitch).first);
    await tester.pump();
    expect(cubit.state.dohSetting.enabled, isTrue);

    await tester.tap(find.byIcon(Icons.delete_outline_rounded).first);
    await tester.pump();
    expect(
      cubit.state.dohSetting.providers.length,
      defaultDohProviders.length - 1,
    );

    await tester.scrollUntilVisible(
      find.text(t.settings.dohIpHint),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text(t.settings.dohIpHint), findsOneWidget);

    await tester.ensureVisible(find.text(t.settings.dohAdd));
    await tester.pumpAndSettle();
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
      cubit.state.dohSetting.providers,
      contains('https://example.com/dns-query'),
    );

    // 非 https 地址必须被拒绝，且不写进设置。
    final before = cubit.state.dohSetting.providers.length;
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
    expect(cubit.state.dohSetting.providers.length, before);
  });
}
