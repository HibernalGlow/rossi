import 'dart:io';

import 'package:flutter/material.dart' as flutter;
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/config/global/theme_shape.dart';
import 'package:zephyr/cubit/comic_read_preference_cubit.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/page/comic_read/widgets/settings/reader_settings_sheet.dart';
import 'package:zephyr/service/reader/embedded_reader_navigator.dart';
import 'package:zephyr/util/theme/expressive_theme.dart';
import 'package:zephyr/widgets/motion/expressive_motion.dart';

class _TestGlobalSettingCubit extends GlobalSettingCubit {
  @override
  void updateReadSetting(
    ReadSettingState Function(ReadSettingState current) updates,
  ) {
    emit(state.copyWith(readSetting: updates(state.readSetting)));
  }
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 80; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump(const Duration(milliseconds: 20));
    if (!tester.binding.hasScheduledFrame) return;
  }
  fail('动画或异步帧未能收敛');
}

/// 模拟 Ptilo 独立全屏模式：
/// 外层是 `flutter/material.dart` 的 `MaterialApp`（无 `material_ui.Theme`），
/// 通过根 `Navigator.push(MaterialPageRoute(...))` 推入嵌入式 Rossi 阅读器，
/// 阅读器被 `material_ui.Theme` + `MaterialUiCompatibilityBridge` +
/// `MotionLevelScope` + `ThemeShapeScope` + `EmbeddedRossiReaderNavigator` 包裹。
Widget _buildPtiloFullscreenHostHarness({
  required GlobalKey<flutter.NavigatorState> outerNavigatorKey,
  required ValueNotifier<int> tapCounter,
}) {
  final darkScheme = expressiveColorSchemeFromSeed(
    seedColor: const Color(0xFF6750A4),
    brightness: Brightness.dark,
  );
  final rossiDarkTheme = buildAppThemeData(
    expressiveColorScheme: darkScheme,
    calmSeedColor: darkScheme.primary,
    textThemeTransform: (t) => t,
    eInkEnabled: false,
    useResolvedColorScheme: true,
  );

  return flutter.MaterialApp(
    navigatorKey: outerNavigatorKey,
    theme: flutter.ThemeData.dark(useMaterial3: true),
    home: flutter.Scaffold(
      body: flutter.Builder(
        builder: (homeContext) => flutter.Center(
          child: flutter.FilledButton(
            key: const ValueKey('ptilo-open-reader'),
            onPressed: () {
              flutter.Navigator.of(homeContext).push<void>(
                flutter.MaterialPageRoute<void>(
                  builder: (_) => MultiBlocProvider(
                    providers: [
                      BlocProvider<GlobalSettingCubit>(
                        create: (_) => _TestGlobalSettingCubit(),
                      ),
                      BlocProvider(create: (_) => ComicReadPreferenceCubit()),
                    ],
                    child: TranslationProvider(
                      child: Builder(
                        builder: (scopedContext) => Theme(
                          data: rossiDarkTheme,
                          // ignore: deprecated_member_use
                          child: MaterialUiCompatibilityBridge(
                            child: Localizations.override(
                              context: scopedContext,
                              locale: TranslationProvider.of(
                                scopedContext,
                              ).flutterLocale,
                              delegates: GlobalMaterialLocalizations.delegates,
                              child: MotionLevelScope(
                                level: MotionLevel.standard,
                                child: ThemeShapeScope(
                                  radius: kDefaultPanelRadius,
                                  style: ExpressiveShapeStyle.expressive,
                                  child: EmbeddedRossiReaderNavigator(
                                    child: Scaffold(
                                  body: Builder(
                                    builder: (readerContext) => Center(
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          TextButton(
                                            key: const ValueKey(
                                              'reader-open-settings',
                                            ),
                                            onPressed: () =>
                                                showReaderSettingsSheet(
                                                  readerContext,
                                                ),
                                            child: const Text('打开阅读设置'),
                                          ),
                                          TextButton(
                                            key: const ValueKey(
                                              'reader-interactive-btn',
                                            ),
                                            onPressed: () =>
                                                tapCounter.value += 1,
                                            child: ValueListenableBuilder<int>(
                                              valueListenable: tapCounter,
                                              builder: (_, count, _) =>
                                                  Text('交互计数:$count'),
                                            ),
                                          ),
                                          TextButton(
                                            key: const ValueKey(
                                              'reader-back-btn',
                                            ),
                                            onPressed: () => Navigator.maybePop(
                                              readerContext,
                                            ),
                                            child: const Text('返回 Ptilo'),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                  ),
                ),
              );
            },
            child: const flutter.Text('Ptilo 首页'),
          ),
        ),
      ),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const pathChannel = MethodChannel('plugins.flutter.io/path_provider');
  late Directory root;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    root = await Directory.systemTemp.createTemp('rossi_embedded_nav_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathChannel, (_) async => root.path);
  });

  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathChannel, null);
    if (await root.exists()) await root.delete(recursive: true);
  });

  testWidgets(
    'Ptilo 独立全屏模式：阅读设置落在暗色局部 Navigator，关闭后无遮罩锁死且返回正常',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final outerNavigatorKey = GlobalKey<flutter.NavigatorState>();
      final tapCounter = ValueNotifier<int>(0);
      addTearDown(tapCounter.dispose);

      await tester.pumpWidget(
        _buildPtiloFullscreenHostHarness(
          outerNavigatorKey: outerNavigatorKey,
          tapCounter: tapCounter,
        ),
      );
      await tester.pumpAndSettle();

      // 1. 从 Ptilo 推入独立全屏阅读器路由
      await tester.tap(find.byKey(const ValueKey('ptilo-open-reader')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('reader-open-settings')), findsOneWidget);

      // 2. 打开阅读设置弹层，确认保持暗色 material_ui.Theme（未回退浅色）
      await tester.tap(find.byKey(const ValueKey('reader-open-settings')));
      await tester.pump();
      await _settle(tester);

      final panelFinder = find.byKey(const ValueKey('reader-settings-panel'));
      expect(panelFinder, findsOneWidget);
      final panelContext = tester.element(panelFinder);
      expect(Theme.of(panelContext).brightness, Brightness.dark);

      // 3. 防重入关闭：先按 Esc 再同帧点关闭按钮，只 pop 设置弹层，不会二次 pop 掉阅读器
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.tap(
        find.byKey(const ValueKey('reader-settings-close')),
        warnIfMissed: false,
      );
      await tester.pumpAndSettle();

      expect(panelFinder, findsNothing);
      expect(
        find.byKey(const ValueKey('reader-interactive-btn')),
        findsOneWidget,
        reason: '防重入保护应阻止二次 pop 退掉阅读器页',
      );

      // 4. 关闭后页面完全可交互（无残留 ModalBarrier 拦截点击）
      await tester.tap(find.byKey(const ValueKey('reader-interactive-btn')));
      await tester.pumpAndSettle();
      expect(tapCounter.value, 1, reason: '关闭设置后阅读器应可正常响应点击');

      // 5. 再次打开设置后，触发外层系统返回（outerNavigator.maybePop）：应只关闭设置弹层
      await tester.tap(find.byKey(const ValueKey('reader-open-settings')));
      await tester.pump();
      await _settle(tester);
      expect(panelFinder, findsOneWidget);

      await outerNavigatorKey.currentState!.maybePop();
      await tester.pumpAndSettle();
      expect(panelFinder, findsNothing);
      expect(
        find.byKey(const ValueKey('reader-back-btn')),
        findsOneWidget,
        reason: '有局部弹层时，系统返回应先关闭弹层而不退出阅读器',
      );

      // 6. 设置已关闭时，点击阅读器内返回按钮应顺利退出外层路由回到 Ptilo
      await tester.tap(find.byKey(const ValueKey('reader-back-btn')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('ptilo-open-reader')), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
