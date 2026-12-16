import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:venire_design_system/venire_design_system.dart';
import 'package:zephyr/config/global/theme_shape.dart';
import 'package:zephyr/icons/icons.dart';
import 'package:zephyr/util/theme/expressive_theme.dart';
import 'package:zephyr/util/theme/expressive_theme_controller.dart';
import 'package:zephyr/widgets/expressive/expressive_icon_button.dart';
import 'package:zephyr/widgets/navigation/navigation_sidebar.dart';
import 'package:zephyr/widgets/navigation/panel_switcher_tabs.dart';
import 'package:zephyr/widgets/popup_panel.dart';

const _seed = Color(0xff8b4148);
const _cjkFamily = 'PreviewCJK';

Future<void> _loadCjk() async {
  final candidates = [
    '../../flutter/packages/venire_assets/asset/fonts/LXGWWenKaiLite-Regular.ttf',
    'packages/venire_assets/asset/fonts/LXGWWenKaiLite-Regular.ttf',
  ];
  for (final path in candidates) {
    final file = File(path);
    if (file.existsSync()) {
      await ui.loadFontFromList(file.readAsBytesSync(), fontFamily: _cjkFamily);
      return;
    }
  }
}

Future<void> _write(
  WidgetTester tester,
  GlobalKey boundary,
  String name,
) async {
  final output = Platform.environment['ROSSI_UI_PREVIEW_DIR'];
  if (output == null || output.isEmpty) return;
  final context = boundary.currentContext;
  if (context == null) return;
  await tester.runAsync(() async {
    final image = await (context.findRenderObject()! as RenderRepaintBoundary)
        .toImage(pixelRatio: 2);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    await Directory(output).create(recursive: true);
    await File('$output/$name.png').writeAsBytes(bytes!.buffer.asUint8List());
    image.dispose();
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(_loadCjk);

  final boundary = GlobalKey();

  testWidgets('出图：Rossi Venire Design System + EnergyUI 前后对照（Dark / Light）', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1120, 760));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final scenarios = <(String, AppUiThemeStyle, Brightness)>[
      ('rossi-energy-dark', AppUiThemeStyle.energy, Brightness.dark),
      ('rossi-energy-light', AppUiThemeStyle.energy, Brightness.light),
      ('rossi-expressive-dark', AppUiThemeStyle.expressive, Brightness.dark),
      ('rossi-expressive-light', AppUiThemeStyle.expressive, Brightness.light),
    ];

    for (final (name, style, brightness) in scenarios) {
      final scheme = expressiveColorSchemeFromSeed(
        seedColor: _seed,
        brightness: brightness,
      );
      final theme = buildAppThemeData(
        expressiveColorScheme: scheme,
        calmSeedColor: _seed,
        textThemeTransform: (base) => base.apply(fontFamily: _cjkFamily),
        eInkEnabled: false,
        uiThemeStyle: style,
      );

      await tester.pumpWidget(
        RepaintBoundary(
          key: boundary,
          child: MaterialApp(
            key: ValueKey(name),
            debugShowCheckedModeBanner: false,
            theme: theme,
            home: MaterialUiCompatibilityBridge(
              child: CalmColorsThemeBridge(
                child: ThemeShapeScope(
                  radius: kDefaultPanelRadius,
                  child: Scaffold(
                    body: Builder(
                      builder: (ctx) {
                        final isEnergyActive = ctx.isVenireEnergyTheme;
                        return Row(
                          children: [
                            NavigationSidebar(
                              destinations: const [
                                SidebarDestination(
                                  glyph: AppGlyphs.book,
                                  label: '书架',
                                ),
                                SidebarDestination(
                                  glyph: AppGlyphs.compass,
                                  label: '发现',
                                ),
                                SidebarDestination(
                                  glyph: AppGlyphs.more,
                                  label: '更多',
                                ),
                              ],
                              selectedIndex: 0,
                              expanded: true,
                              onSelected: (_) {},
                            ),
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.all(24),
                                child: SingleChildScrollView(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          PanelSwitcherTabs(
                                            items: const [
                                              PanelSwitcherItem(label: '收藏'),
                                              PanelSwitcherItem(label: '历史'),
                                              PanelSwitcherItem(label: '下载'),
                                            ],
                                            selectedIndex: 0,
                                            onSelected: (_) {},
                                          ),
                                          const SizedBox(width: 12),
                                          ExpressiveIconButton(
                                            shape: ExpressiveButtonShape.fan,
                                            glyph: AppGlyphs.sliders,
                                            tooltip: '筛选',
                                            onPressed: () {},
                                          ),
                                          const Spacer(),
                                          VenireBadge(
                                            label:
                                                '${style.label} · EnergyExt=${isEnergyActive ? "ON" : "OFF"}',
                                            tone: isEnergyActive
                                                ? VenireTone.primary
                                                : VenireTone.warning,
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 20),
                                      CalmSectionHeader(
                                        title: 'Calm + Venire 组件统一验证',
                                        trailing: CalmButton(
                                          label: '刷新',
                                          variant: CalmButtonVariant.tonal,
                                          onPressed: () {},
                                        ),
                                      ),
                                      const SizedBox(height: 12),
                                      CalmCard(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Wrap(
                                              spacing: 10,
                                              runSpacing: 10,
                                              crossAxisAlignment:
                                                  WrapCrossAlignment.center,
                                              children: [
                                                CalmButton(
                                                  label: '主要操作',
                                                  variant:
                                                      CalmButtonVariant.primary,
                                                  onPressed: () {},
                                                ),
                                                CalmButton(
                                                  label: '次级操作',
                                                  variant:
                                                      CalmButtonVariant.tonal,
                                                  onPressed: () {},
                                                ),
                                                CalmButton(
                                                  label: '文字按钮',
                                                  variant:
                                                      CalmButtonVariant.ghost,
                                                  onPressed: () {},
                                                ),
                                                CalmButton(
                                                  label: '危险操作',
                                                  variant:
                                                      CalmButtonVariant.danger,
                                                  onPressed: () {},
                                                ),
                                                CalmSwitch(
                                                  value: true,
                                                  onChanged: (_) {},
                                                ),
                                                CalmSwitch(
                                                  value: false,
                                                  onChanged: (_) {},
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 12),
                                            Wrap(
                                              spacing: 8,
                                              runSpacing: 8,
                                              children: [
                                                CalmChip(
                                                  label: '全本',
                                                  selected: true,
                                                  onTap: () {},
                                                ),
                                                CalmChip(
                                                  label: '连载中',
                                                  selected: false,
                                                  onTap: () {},
                                                ),
                                                CalmChip(
                                                  label: '本地书架',
                                                  selected: false,
                                                  onTap: () {},
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(height: 16),
                                      VenireSurfaceCard(
                                        margin: EdgeInsets.zero,
                                        child: Row(
                                          children: [
                                            const Expanded(
                                              child: Text(
                                                'VenireSurfaceCard 与 CalmCard 表面阶梯与边线对照',
                                              ),
                                            ),
                                            FilledButton(
                                              onPressed: () {},
                                              child: const Text('应用主题'),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(height: 16),
                                      PopupPanel(
                                        title: const Text('外观与 Energy 主题确认'),
                                        content: const Text(
                                          '检查深浅色中性灰度基底、中性墨水常规控件与超椭圆圆角表现。',
                                        ),
                                        actions: [
                                          TextButton(
                                            onPressed: () {},
                                            child: const Text('取消'),
                                          ),
                                          FilledButton(
                                            onPressed: () {},
                                            child: const Text('确认'),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(tester.takeException(), isNull);
      await _write(tester, boundary, name);
    }
  });
}
