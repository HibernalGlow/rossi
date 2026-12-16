import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/page/app_bootstrap_page.dart';
import 'package:venire_design_system/venire_design_system.dart';

void main() {
  setUpAll(() async {
    await LocaleSettings.setLocale(AppLocale.zhCn);
  });

  testWidgets(
    'AppBootstrapPage surfaces bootstrap exceptions instead of hanging on initializing',
    (tester) async {
      await tester.pumpWidget(
        TranslationProvider(
          child: BlocProvider(
            create: (_) => GlobalSettingCubit(),
            child: MaterialApp(
              theme: CalmTheme.build(brightness: Brightness.dark),
              home: const AppBootstrapPage(),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text(t.common.appStartupFailed), findsOneWidget);
      expect(find.text(t.common.retry), findsOneWidget);
      expect(find.text(t.common.copy), findsOneWidget);
      expect(find.text(t.appBootstrap.initializing), findsNothing);
    },
  );
}
