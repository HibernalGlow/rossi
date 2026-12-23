import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' as material_ui;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/cubit/comic_read_preference_cubit.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/page/comic_read/widgets/settings/reader_settings_sheet.dart';
import 'package:zephyr/provider/global_setting_provider.dart';

Future<void> _loadCjkFont() async {
  const candidates = [
    '../../flutter/packages/venire_assets/asset/fonts/LXGWWenKaiLite-Regular.ttf',
    '../ptilo/flutter/build/unit_test_assets/packages/venire_assets/asset/fonts/LXGWWenKaiLite-Regular.ttf',
  ];
  for (final path in candidates) {
    final file = File(path);
    if (file.existsSync()) {
      final loader = FontLoader('VenireTestCJK')
        ..addFont(
          Future<ByteData>.value(
            ByteData.sublistView(file.readAsBytesSync()),
          ),
        );
      await loader.load();
      return;
    }
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    LocaleSettings.setLocaleRawSync('zh-CN');
    await _loadCjkFont();
  });

  Future<void> pumpSheet(
    WidgetTester tester, {
    required int initialTabIndex,
    Size size = const Size(980, 760),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final cubit = GlobalSettingCubit();
    addTearDown(cubit.close);

    final baseDark = ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorSchemeSeed: const Color(0xFF7FA6FF),
      fontFamily: 'VenireTestCJK',
      fontFamilyFallback: const ['VenireTestCJK'],
    );
    final materialUiDark = material_ui.ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorSchemeSeed: const Color(0xFF7FA6FF),
      fontFamily: 'VenireTestCJK',
      fontFamilyFallback: const ['VenireTestCJK'],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          globalSettingNotifierProvider.overrideWith(() {
            return _FakeGlobalSettingNotifier(cubit);
          }),
        ],
        child: TranslationProvider(
          child: MultiBlocProvider(
            providers: [
              BlocProvider<GlobalSettingCubit>.value(value: cubit),
              BlocProvider(create: (_) => ComicReadPreferenceCubit()),
            ],
            child: material_ui.Theme(
              data: materialUiDark,
              child: MaterialApp(
                debugShowCheckedModeBanner: false,
                theme: baseDark,
                darkTheme: baseDark,
                themeMode: ThemeMode.dark,
                localizationsDelegates: const [
                  material_ui.DefaultMaterialLocalizations.delegate,
                ],
                home: Builder(
                  builder: (context) => Scaffold(
                    backgroundColor: const Color(0xFF0A0B0E),
                    body: Center(
                      child: FilledButton(
                        onPressed: () => showReaderSettingsSheet(
                          context,
                          source: 'local',
                          comicId: '416291',
                          initialTabIndex: initialTabIndex,
                        ),
                        child: const Text('open'),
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
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  testWidgets('capture compact reader settings UI (界面 tab)', (tester) async {
    await pumpSheet(tester, initialTabIndex: 2);
    expect(find.byKey(const ValueKey('reader-settings-panel')), findsOneWidget);
    expect(find.byKey(const ValueKey('reader_hud_live_preview')), findsOneWidget);
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byKey(const ValueKey('reader-settings-panel')),
      matchesGoldenFile('goldens/reader_settings_info_tab_compact.png'),
    );
  });

  testWidgets('capture compact reader settings UI (阅读 tab)', (tester) async {
    await pumpSheet(tester, initialTabIndex: 0);
    expect(find.byKey(const ValueKey('reader-settings-panel')), findsOneWidget);
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byKey(const ValueKey('reader-settings-panel')),
      matchesGoldenFile('goldens/reader_settings_read_tab_compact.png'),
    );
  });
}

class _FakeGlobalSettingNotifier extends GlobalSettingNotifier {
  _FakeGlobalSettingNotifier(this._cubit);
  final GlobalSettingCubit _cubit;

  @override
  GlobalSettingState build() => _cubit.state;

  @override
  void updateReadSetting(
    ReadSettingState Function(ReadSettingState current) fn,
  ) {
    _cubit.updateReadSetting(fn);
    state = _cubit.state;
  }
}
