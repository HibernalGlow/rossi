import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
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
import 'package:zephyr/page/setting/common/setting_detail_scope.dart';
import 'package:zephyr/page/setting/common/setting_ui.dart';
import 'package:zephyr/page/setting/global/notify_setting_page.dart';
import 'package:zephyr/page/setting/global/global_setting.dart';
import 'package:zephyr/page/setting/global/toast_setting_page.dart';
import 'package:zephyr/util/theme/expressive_theme_controller.dart';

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
    SharedPreferences.setMockInitialValues({});
    await LocaleSettings.setLocale(AppLocale.zhCn);
    venireSettingSectionJumpRequest.value = null;
    RossiSettingsUiController.instance.resetForTest(useLegacySettingsUi: false);
    ExpressiveThemeController.instance.setUiThemeStyle(
      AppUiThemeStyle.expressive,
    );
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
                    sections: const [
                      SettingSectionSpec(
                        id: 'demo.a',
                        title: '基础配置',
                        keywords: ['基础开关'],
                      ),
                      SettingSectionSpec(
                        id: 'demo.b',
                        title: '高级配置',
                        keywords: ['高级开关'],
                      ),
                    ],
                    detailBuilder: (_) => SettingPageShell(
                      title: '示例设置',
                      child: ListView(
                        children: const [
                          SettingGroup(
                            key: const ValueKey('rossi_demo_basic_group'),
                            sectionId: 'demo.a',
                            title: '基础配置',
                            icon: AppGlyphs.palette,
                            children: [ListTile(title: Text('基础开关'))],
                          ),
                          SettingGroup(
                            key: const ValueKey('rossi_demo_advanced_group'),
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
                    detailBuilder: (_) =>
                        const SettingPageShell(title: '关于', child: SizedBox()),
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
    expect(
      find.byKey(const ValueKey('rossi_settings_legacy_toggle')),
      findsOneWidget,
    );

    // 点击「经典 UI」一键回退到老版 UI
    await tester.tap(
      find.byKey(const ValueKey('rossi_settings_legacy_toggle')),
    );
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
    await tester.tap(find.byIcon(Icons.arrow_back_rounded).first);
    await tester.pumpAndSettle();
    expect(find.byType(RossiSettingsBentoHome), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Calm 主题下新版和经典设置仍可双向切换', (tester) async {
    await setViewport(tester, const Size(1280, 900));
    ExpressiveThemeController.instance.setUiThemeStyle(AppUiThemeStyle.calm);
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
    expect(find.byType(RossiSettingsModernBrowser), findsOneWidget);

    await tester.tap(
      find.byKey(const ValueKey('rossi_settings_legacy_toggle')),
    );
    await tester.pumpAndSettle();
    expect(RossiSettingsUiController.instance.useLegacySettingsUi, isTrue);
    expect(
      find.byKey(const ValueKey('rossi_settings_modern_toggle')),
      findsOneWidget,
    );

    await tester.tap(
      find.byKey(const ValueKey('rossi_settings_modern_toggle')),
    );
    await tester.pumpAndSettle();
    expect(RossiSettingsUiController.instance.useLegacySettingsUi, isFalse);
    expect(find.byType(RossiSettingsModernBrowser), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('搜索命中设置分组后直达对应舞台节点和现有编辑器', (tester) async {
    await setViewport(tester, const Size(1280, 900));
    final cubit = _TestGlobalSettingCubit();
    addTearDown(cubit.close);

    await tester.pumpWidget(buildHarness(cubit));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('rossi_settings_search_input')),
      '高级开关',
    );
    await tester.pumpAndSettle();

    final hit = find.byKey(const ValueKey('rossi_settings_search_hit_demo_0'));
    expect(hit, findsOneWidget);
    await tester.ensureVisible(hit);
    await tester.tap(hit, warnIfMissed: false);
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('rossi_stage_detail_demo.b')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('rossi_demo_advanced_group')),
      findsOneWidget,
    );
    expect(venireSettingSectionJumpRequest.value, isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('界面选择写入原有持久化键并在控制器重建后保留', (tester) async {
    RossiSettingsUiController.instance.setUseLegacySettingsUi(true);
    await tester.pump(const Duration(milliseconds: 30));

    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getBool('rossi.settings.useLegacyUi'), isTrue);

    RossiSettingsUiController.instance.resetForTest();
    await RossiSettingsUiController.instance.init();
    expect(RossiSettingsUiController.instance.useLegacySettingsUi, isTrue);
  });

  testWidgets('连线、画布、列表节点共用同一份原有设置表单', (tester) async {
    await setViewport(tester, const Size(1280, 900));
    final cubit = _TestGlobalSettingCubit();
    addTearDown(cubit.close);

    await tester.pumpWidget(buildHarness(cubit));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('rossi_bento_tile_demo')));
    await tester.pumpAndSettle();

    final modes = <String>['callout', 'canvas'];
    final panelIds = <String>['demo.a', 'demo.b'];
    for (var i = 0; i < modes.length; i++) {
      if (i > 0) {
        await tester.tap(
          find.byKey(ValueKey('venire-preview-mode-${modes[i]}')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(ValueKey('venire-preview-canvas-view')),
          findsOneWidget,
        );
      }
      final target = find.byWidgetPredicate(
        (widget) => widget is VenirePreviewTarget && widget.id == panelIds[i],
      );
      expect(target, findsOneWidget);
      await tester.ensureVisible(target);
      await tester.tap(target);
      await tester.pumpAndSettle();
      expect(
        find.byKey(ValueKey('rossi_stage_detail_${panelIds[i]}')),
        findsOneWidget,
      );
      expect(
        find.byKey(
          ValueKey(
            panelIds[i] == 'demo.a'
                ? 'rossi_demo_basic_group'
                : 'rossi_demo_advanced_group',
          ),
        ),
        findsOneWidget,
      );
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('提示个性化预览反映真实开关状态并连接到唯一现有表单', (tester) async {
    await setViewport(tester, const Size(1280, 900));
    final cubit = _TestGlobalSettingCubit();
    addTearDown(cubit.close);

    await tester.pumpWidget(
      BlocProvider<GlobalSettingCubit>.value(
        value: cubit,
        child: const MaterialApp(
          home: SettingDetailScope(
            pageId: 'notify',
            isModernStage: true,
            child: NotifySettingPage(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(RossiSettingsControlStage), findsOneWidget);
    expect(find.byType(VenirePreviewStage), findsOneWidget);
    expect(find.text(t.settings.notifySummaryAllOn), findsOneWidget);

    cubit.updateNotifySetting((current) => current.copyWith(enabled: false));
    await tester.pumpAndSettle();
    expect(find.text(t.settings.notifySummaryMasterOff), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('venire-preview-mode-list')));
    await tester.pumpAndSettle();
    final firstNode = find.byKey(
      const ValueKey('rossi_stage_node_notify.card_0'),
    );
    await tester.ensureVisible(firstNode);
    await tester.tap(firstNode);
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('rossi_stage_detail_notify.card_0')),
      findsOneWidget,
    );
    expect(find.text(t.settings.notifyMaster), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Venire 工作区入口增减不会改变 Rossi Bento Hero 排列', (tester) async {
    await setViewport(tester, const Size(400, 760));

    SettingDestination entry(String id, String title, Glyph icon) =>
        SettingDestination(
          id: id,
          title: title,
          subtitle: '',
          icon: icon,
          onOpen: () {},
          detailBuilder: (_) => const SizedBox.shrink(),
        );

    final appearance = entry('appearance', '外观', AppGlyphs.palette);
    final reader = entry('reader', '阅读', AppGlyphs.book);
    final files = entry('files', '文件', AppGlyphs.folder);
    final workspace = entry('venireWorkspace', '工作区', AppGlyphs.apps);

    Future<void> pumpBento({required bool includeWorkspace}) async {
      final groups = [
        if (includeWorkspace)
          SettingDestinationGroup(title: 'Venire', entries: [workspace]),
        SettingDestinationGroup(
          title: 'Rossi',
          entries: [appearance, reader, files],
        ),
      ];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: RossiSettingsBentoHome(
              groups: groups,
              selectedId: null,
              showSelectionHighlight: false,
              onSelectDestination: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final appearanceRect = tester.getRect(
        find.byKey(const ValueKey('rossi_bento_tile_appearance')),
      );
      final readerRect = tester.getRect(
        find.byKey(const ValueKey('rossi_bento_tile_reader')),
      );
      final filesRect = tester.getRect(
        find.byKey(const ValueKey('rossi_bento_tile_files')),
      );
      expect(appearanceRect.left, lessThan(readerRect.left));
      expect(readerRect.top, lessThan(filesRect.top));
    }

    await pumpBento(includeWorkspace: false);
    await pumpBento(includeWorkspace: true);
    expect(tester.takeException(), isNull);
  });
}
