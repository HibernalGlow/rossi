import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:venire_design_system/venire_design_system.dart';
import 'package:venire_settings_kit/venire_settings_kit.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/page/setting/common/rossi_settings_bento_home.dart';
import 'package:zephyr/page/setting/common/rossi_settings_control_stage.dart';
import 'package:zephyr/page/setting/common/rossi_settings_modern_browser.dart';
import 'package:zephyr/page/setting/common/rossi_settings_ui_controller.dart';
import 'package:zephyr/page/setting/common/setting_browser.dart';
import 'package:zephyr/page/setting/common/setting_group.dart';
import 'package:zephyr/page/setting/common/setting_ui.dart';
import 'package:zephyr/page/setting/global/global_setting.dart';
import 'package:zephyr/page/setting/global/toast_setting_page.dart';

class _TestGlobalSettingCubit extends GlobalSettingCubit {
  @override
  void updateState(GlobalSettingState Function(GlobalSettingState) updates) =>
      emit(updates(state));

  @override
  void updateToastSetting(
    ToastSettingState Function(ToastSettingState) updates,
  ) => emit(state.copyWith(toastSetting: updates(state.toastSetting)));
}

void main() {
  setUp(() async {
    await LocaleSettings.setLocale(AppLocale.zhCn);
    RossiSettingsUiController.instance.resetForTest(useLegacySettingsUi: false);
  });

  tearDown(() {
    RossiSettingsUiController.instance.resetForTest();
  });

  Future<void> setViewport(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  Widget buildHarness(_TestGlobalSettingCubit cubit) {
    return BlocProvider<GlobalSettingCubit>.value(
      value: cubit,
      child: MaterialApp(
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF9C4B5E)),
        ),
        home: Scaffold(
          body: SettingBrowser(
            summary: '中文 · 跟随系统',
            groups: [
              SettingDestinationGroup(
                title: '个性化',
                entries: [
                  SettingDestination(
                    id: 'toast',
                    title: '提示样式',
                    subtitle: '顶部居中 · 3.0s',
                    icon: AppGlyphs.bell,
                    onOpen: () {},
                    detailBuilder: (_) => const ToastSettingPage(),
                  ),
                  SettingDestination(
                    id: 'demo',
                    title: '示例设置',
                    subtitle: '多分组自动舞台',
                    icon: AppGlyphs.palette,
                    onOpen: () {},
                    detailBuilder: (_) => SettingPageShell(
                      title: '示例设置',
                      child: ListView(
                        children: const [
                          SettingGroup(
                            sectionId: 'demo.a',
                            title: '基础配置',
                            icon: AppGlyphs.palette,
                            children: [ListTile(title: Text('基础开关'))],
                          ),
                          SettingGroup(
                            sectionId: 'demo.b',
                            title: '高级配置',
                            icon: AppGlyphs.sliders,
                            children: [ListTile(title: Text('高级开关'))],
                          ),
                        ],
                      ),
                    ),
                  ),
                  SettingDestination(
                    id: 'about',
                    title: '关于',
                    subtitle: '版本信息',
                    icon: AppGlyphs.info,
                    onOpen: () {},
                    detailBuilder: (_) => const SettingPageShell(
                      title: '关于',
                      child: SizedBox(),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  testWidgets('桌面端默认渲染新版 Bento 侧栏、实时连线舞台，并支持折叠为 VenireSidebar 与切换画布模式', (
    tester,
  ) async {
    await setViewport(tester, const Size(1280, 900));
    final cubit = _TestGlobalSettingCubit();
    addTearDown(cubit.close);

    await tester.pumpWidget(buildHarness(cubit));
    await tester.pumpAndSettle();

    // 1. 新版 Bento 侧栏与全局搜索框就绪
    expect(find.byType(RossiSettingsModernBrowser), findsOneWidget);
    expect(find.byType(RossiSettingsBentoHome), findsOneWidget);
    expect(
      find.byKey(const ValueKey('rossi_settings_search_input')),
      findsOneWidget,
    );

    // 2. 右侧自动升级为最新 VenireSettingsLivePreview（含连线画布）
    expect(find.byType(RossiSettingsControlStage), findsOneWidget);
    expect(find.byType(VenireSettingsLivePreview), findsOneWidget);
    expect(find.byKey(const ValueKey('venire-preview-leads')), findsOneWidget);

    // 3. 一键切换到自由节点画布模式（VenireSettingsNodeCanvas）
    final canvasTab = find.byKey(const ValueKey('venire-preview-mode-canvas'));
    expect(canvasTab, findsOneWidget);
    await tester.tap(canvasTab);
    await tester.pumpAndSettle();
    expect(find.byType(VenireSettingsNodeCanvas), findsOneWidget);

    // 4. 侧栏一键折叠为 76dp VenireSidebar 图标轨，再展开恢复 Bento 首页
    await tester.tap(find.byKey(const ValueKey('rossi_settings_bento_toggle')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('rossi_settings_collapsed_rail')),
      findsOneWidget,
    );
    expect(find.byType(VenireSidebar), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('rossi_settings_bento_toggle')));
    await tester.pumpAndSettle();
    expect(find.byType(RossiSettingsBentoHome), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('一键回退到老版经典设置 UI 并可一键切回新版画布 UI（完全共存）', (tester) async {
    await setViewport(tester, const Size(1280, 900));
    final cubit = _TestGlobalSettingCubit();
    addTearDown(cubit.close);

    await tester.pumpWidget(
      BlocProvider<GlobalSettingCubit>.value(
        value: cubit,
        child: MaterialApp(
          theme: ThemeData(
            colorScheme: ColorScheme.fromSeed(
              seedColor: const Color(0xFF9C4B5E),
            ),
          ),
          home: const GlobalSettingPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 默认处于新版画布 UI
    expect(find.byType(RossiSettingsModernBrowser), findsOneWidget);
    expect(find.byKey(const ValueKey('rossi_settings_legacy_toggle')), findsOneWidget);

    // 点击「经典 UI」一键回退到老版 UI
    await tester.tap(find.byKey(const ValueKey('rossi_settings_legacy_toggle')));
    await tester.pumpAndSettle();

    expect(RossiSettingsUiController.instance.useLegacySettingsUi, isTrue);
    expect(find.byType(RossiSettingsModernBrowser), findsNothing);
    expect(
      find.byKey(const ValueKey('settings-category-search')),
      findsOneWidget,
    );
    expect(find.byType(M3EList), findsWidgets);

    // 点击「新版画布」一键切回新版 UI
    final modernToggle = find.byKey(
      const ValueKey('rossi_settings_modern_toggle'),
    );
    expect(modernToggle, findsOneWidget);
    await tester.tap(modernToggle);
    await tester.pumpAndSettle();

    expect(RossiSettingsUiController.instance.useLegacySettingsUi, isFalse);
    expect(find.byType(RossiSettingsModernBrowser), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('窄屏移动端（390x844）支持 Bento 首页进入详情舞台并返回，零溢出', (tester) async {
    await setViewport(tester, const Size(390, 844));
    final cubit = _TestGlobalSettingCubit();
    addTearDown(cubit.close);

    await tester.pumpWidget(buildHarness(cubit));
    await tester.pumpAndSettle();

    expect(find.byType(RossiSettingsBentoHome), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('rossi_bento_tile_demo')));
    await tester.pumpAndSettle();

    expect(find.byType(RossiSettingsControlStage), findsOneWidget);
    expect(find.byType(VenireSettingsLivePreview), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
