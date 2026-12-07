// 「应用图标」设置段：系统图标与应用内图标两条线各自的可见性与切换行为。
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/icons/icons.dart';
import 'package:zephyr/page/setting/global/widgets/app_icon_setting_section.dart';
import 'package:zephyr/service/app_icon/app_icon_controller.dart';

class _FakeBridge implements AppIconPlatformBridge {
  RossiAppIconStyle active = RossiAppIconStyle.wolf;
  int setCalls = 0;

  @override
  Future<SystemAppIconStatus> getStatus() async =>
      SystemAppIconStatus(supported: true, activeIcon: active);

  @override
  Future<SystemAppIconApplyResult> setSystemIcon(
    RossiAppIconStyle style,
  ) async {
    setCalls++;
    active = style;
    return SystemAppIconApplyResult(applied: true, activeIcon: style);
  }
}

void main() {
  tearDown(() {
    AppIconController.instance.debugResetForTest();
  });

  Widget host() => MaterialApp(
    supportedLocales: AppLocaleUtils.supportedLocales,
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    locale: AppLocale.zhCn.flutterLocale,
    theme: ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF8B4148)),
    ),
    home: const Scaffold(body: SingleChildScrollView(child: AppIconSettingSection())),
  );

  testWidgets('支持切换时两段都在，点系统图标会真的调桥接', (tester) async {
    final bridge = _FakeBridge();
    AppIconController.instance.debugResetForTest(bridge: bridge);

    await tester.pumpWidget(host());
    await tester.pumpAndSettle();

    expect(find.text(t.settings.appIconSystem), findsOneWidget);
    expect(find.text(t.settings.appIconInternal), findsOneWidget);
    expect(find.text(t.settings.appIconWolf), findsNWidgets(2));
    expect(find.text(t.settings.appIconExpressive), findsNWidgets(2));

    await tester.tap(find.text(t.settings.appIconExpressive).first);
    await tester.pumpAndSettle();

    expect(bridge.setCalls, 1);
    expect(
      AppIconController.instance.systemIcon,
      RossiAppIconStyle.expressive,
    );
  });

  testWidgets('应用内图标切到固定样式后立即生效，系统图标不动', (tester) async {
    final bridge = _FakeBridge();
    AppIconController.instance.debugResetForTest(bridge: bridge);

    await tester.pumpWidget(host());
    await tester.pumpAndSettle();

    await tester.tap(find.text(t.settings.appIconExpressive).last);
    await tester.pumpAndSettle();

    expect(
      AppIconController.instance.internalIconMode,
      RossiInternalIconMode.expressive,
    );
    expect(
      AppIconController.instance.effectiveInternalIcon,
      RossiAppIconStyle.expressive,
    );
    expect(bridge.setCalls, 0);
    expect(AppIconController.instance.systemIcon, RossiAppIconStyle.wolf);
  });

  testWidgets('平台不支持时只留说明文字，不给点了没反应的控件', (tester) async {
    AppIconController.instance.debugResetForTest(
      bridge: _FakeBridge(),
      systemIconSupported: false,
    );

    await tester.pumpWidget(host());
    await tester.pumpAndSettle();

    expect(find.text(t.settings.appIconSystemUnsupported), findsOneWidget);
    expect(find.text(t.settings.appIconWolf), findsOneWidget);
    expect(find.text(t.settings.appIconExpressive), findsOneWidget);
  });

  testWidgets('嵌入 Venire 时说明宿主拥有系统图标', (tester) async {
    AppIconController.instance.debugResetForTest(
      bridge: _FakeBridge(),
      embeddedInVenire: true,
      systemIconSupported: false,
    );

    await tester.pumpWidget(host());
    await tester.pumpAndSettle();

    expect(find.text(t.settings.appIconSystemEmbedded), findsOneWidget);
    expect(find.text(t.settings.appIconWolf), findsOneWidget);
  });
}
