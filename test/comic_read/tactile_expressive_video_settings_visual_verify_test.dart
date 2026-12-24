import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:venire_design_system/venire_design_system.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/page/comic_read/widgets/settings/reader_settings_primitives.dart';
import 'package:zephyr/video/model/video_media_kind.dart';

Future<void> _loadFonts() async {
  final cjkFile = File('/System/Library/Fonts/Hiragino Sans GB.ttc');
  if (cjkFile.existsSync()) {
    final loader = FontLoader('VenireGoldenCJK')
      ..addFont(
        Future<ByteData>.value(
          ByteData.sublistView(cjkFile.readAsBytesSync()),
        ),
      );
    await loader.load();
  }
  final iconFile = File(
    '/opt/homebrew/share/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
  );
  if (iconFile.existsSync()) {
    final loader = FontLoader('MaterialIcons')
      ..addFont(
        Future<ByteData>.value(
          ByteData.sublistView(iconFile.readAsBytesSync()),
        ),
      );
    await loader.load();
  }
}

ThemeData _buildTheme(Brightness brightness) {
  final scheme = ColorScheme.fromSeed(
    seedColor: const Color(0xFF4F6D7A),
    brightness: brightness,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    fontFamily: 'VenireGoldenCJK',
  );
}

void main() {
  setUpAll(() async {
    await _loadFonts();
    LocaleSettings.setLocaleRawSync('zh-CN');
  });

  for (final brightness in [Brightness.light, Brightness.dark]) {
    final suffix = brightness == Brightness.light ? 'light' : 'dark';

    testWidgets('Rossi 视频设置滑块视觉验证 ($suffix)', (tester) async {
      tester.view.physicalSize = const Size(520, 760);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final theme = _buildTheme(brightness);
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: theme,
          home: Scaffold(
            backgroundColor: theme.colorScheme.surfaceContainerLow,
            body: SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: SettingsSection(
                  title: t.video.settingsSection,
                  icon: AppGlyphs.settings,
                  children: [
                    SettingsCardGroup(
                      children: [
                        VenireMetaphorSegmentedSlider<double, MediaPlayerBackendKind>(
                          title: t.video.maxRate,
                          variant: VenireMetaphorVariant.morphTrail,
                          selectedValue: 2.0,
                          stops: const [
                            VenireMetaphorStop(value: 1.0, label: '1.0x', headline: '1.0', subtitle: 'x'),
                            VenireMetaphorStop(value: 1.5, label: '1.5x', headline: '1.5', subtitle: 'x'),
                            VenireMetaphorStop(value: 2.0, label: '2.0x', headline: '2.0', subtitle: 'x'),
                            VenireMetaphorStop(value: 3.0, label: '3.0x', headline: '3.0', subtitle: 'x'),
                            VenireMetaphorStop(value: 4.0, label: '4.0x', headline: '4.0', subtitle: 'x'),
                            VenireMetaphorStop(value: 8.0, label: '8.0x', headline: '8.0', subtitle: 'x'),
                            VenireMetaphorStop(value: 16.0, label: '16x', headline: '16', subtitle: 'x'),
                          ],
                          onChanged: (_) {},
                          attachedGroupTitle: t.video.playerBackend,
                          selectedAttachedValue: MediaPlayerBackendKind.rossi,
                          onAttachedChanged: (_) {},
                          attachedOptions: [
                            VenireMetaphorGroupOption(
                              value: MediaPlayerBackendKind.rossi,
                              label: t.video.playerBackendRossi,
                              icon: const GlyphIcon(AppGlyphs.dashboard, size: 16),
                            ),
                            VenireMetaphorGroupOption(
                              value: MediaPlayerBackendKind.fushi,
                              label: t.video.playerBackendFushi,
                              icon: const GlyphIcon(AppGlyphs.bolt, size: 16),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        VenireMetaphorSegmentedSlider<int, int>(
                          title: t.video.defaultVolume,
                          variant: VenireMetaphorVariant.dotMatrixDensity,
                          selectedValue: 75,
                          stops: const [
                            VenireMetaphorStop(value: 0, label: '0%', headline: '0', subtitle: '%'),
                            VenireMetaphorStop(value: 25, label: '25%', headline: '25', subtitle: '%'),
                            VenireMetaphorStop(value: 50, label: '50%', headline: '50', subtitle: '%'),
                            VenireMetaphorStop(value: 75, label: '75%', headline: '75', subtitle: '%'),
                            VenireMetaphorStop(value: 100, label: '100%', headline: '100', subtitle: '%'),
                            VenireMetaphorStop(value: 130, label: '130%', headline: '130', subtitle: '%'),
                          ],
                          onChanged: (_) {},
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile(
          '../../../../docs/parity/screenshots/tactile_expressive/business_pages/rossi_video_settings_$suffix.png',
        ),
      );
    });
  }
}
