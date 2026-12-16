import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:venire_design_system/venire_design_system.dart';
import 'package:zephyr/util/theme/expressive_theme.dart';
import 'package:zephyr/util/theme/expressive_theme_controller.dart';

void main() {
  group(
    'Dual UI Theme Architecture (Expressive default + CalmUI optional)',
    () {
      test('defaults to MD3 Expressive theme with tonalSpot palette', () {
        final ctrl = ExpressiveThemeController.instance;
        expect(ctrl.uiThemeStyle, AppUiThemeStyle.expressive);
        expect(ctrl.isExpressiveTheme, isTrue);
        expect(ctrl.isCalmTheme, isFalse);
        expect(ctrl.paletteStyle, ExpressivePaletteStyle.tonalSpot);
      });

      test('brownish-red seed stays warm red under default tonalSpot & rossi_crimson preset', () {
        const brownishRed = Color(0xFF9C4B5E);
        final defaultScheme = expressiveColorSchemeFromSeed(
          seedColor: brownishRed,
          brightness: Brightness.light,
          paletteStyle: ExpressivePaletteStyle.tonalSpot,
        );
        final crimsonPreset = kExpressiveThemePresets.firstWhere(
          (p) => p.id == 'rossi_crimson',
        );
        expect(crimsonPreset.paletteStyle, ExpressivePaletteStyle.fidelity);

        // Hue of primary should stay in warm red/rose range (not rotated +240° into blue ~200°-260°).
        final primaryHue = HSLColor.fromColor(defaultScheme.primary).hue;
        expect(primaryHue < 160 || primaryHue > 280, isTrue);
      });

      test(
        'buildAppThemeData bridges CalmColors extension in Expressive mode',
        () {
          const seed = Color(0xFF9C4B5E);
          final scheme = expressiveColorSchemeFromSeed(
            seedColor: seed,
            brightness: Brightness.light,
            paletteStyle: ExpressivePaletteStyle.tonalSpot,
          );
          final theme = buildAppThemeData(
            expressiveColorScheme: scheme,
            calmSeedColor: seed,
            textThemeTransform: (t) => t,
            eInkEnabled: false,
            uiThemeStyle: AppUiThemeStyle.expressive,
          );

          final calm = theme.extension<CalmColors>();
          expect(calm, isNotNull);
          expect(calm!.accent, equals(scheme.primary));
          expect(calm.bg, equals(scheme.surface));
          expect(theme.colorScheme.primary, equals(scheme.primary));
          expect(theme.primaryColor, equals(scheme.primary));
        },
      );

      test('buildAppThemeData switches cleanly to upstream CalmTheme when calm is selected', () {
        const seed = Color(0xFF2B8CEE);
        final scheme = expressiveColorSchemeFromSeed(
          seedColor: seed,
          brightness: Brightness.dark,
          paletteStyle: ExpressivePaletteStyle.tonalSpot,
        );
        final theme = buildAppThemeData(
          expressiveColorScheme: scheme,
          calmSeedColor: seed,
          textThemeTransform: (t) => t,
          eInkEnabled: false,
          isAMOLED: true,
          uiThemeStyle: AppUiThemeStyle.calm,
        );

        final calm = theme.extension<CalmColors>();
        expect(calm, isNotNull);
        expect(calm!.bg, equals(Colors.black));
        expect(theme.scaffoldBackgroundColor, equals(Colors.black));
      });
    },
  );
}
