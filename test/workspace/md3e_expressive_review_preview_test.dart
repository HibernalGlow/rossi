// MD3 Expressive 专项视觉审阅出图测试：
// 覆盖本轮优化的核心界面：Expressive 色板主题、连接式胶囊页签、侧边栏 tonal 胶囊、
// 更多页非对称 Hero 品牌卡与多态图标座、外观设置连接式分段胶囊与弹窗层级。
//
// 本地运行命令：
//   ROSSI_UI_PREVIEW_DIR=test/preview \
//     mise exec flutter@3.50.0 -- flutter test --no-pub -j1 \
//     test/workspace/md3e_expressive_review_preview_test.dart
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/config/global/theme_shape.dart';
import 'package:zephyr/icons/icons.dart';
import 'package:zephyr/util/theme/expressive_theme.dart';
import 'package:zephyr/widgets/expressive/expressive_icon_button.dart';
import 'package:zephyr/widgets/navigation/navigation_sidebar.dart';
import 'package:zephyr/widgets/navigation/panel_switcher_tabs.dart';
import 'package:zephyr/widgets/popup_panel.dart';

const _seed = Color(0xff8b4148);
const _cjkFamily = 'PreviewCJK';

Future<void> _loadCjk() async {
  final bytes = File(
    'packages/venire_assets/asset/fonts/LXGWWenKaiLite-Regular.ttf',
  ).readAsBytesSync();
  await ui.loadFontFromList(bytes, fontFamily: _cjkFamily);
}

Future<void> _write(
  WidgetTester tester,
  GlobalKey boundary,
  String name,
) async {
  final output = Platform.environment['ROSSI_UI_PREVIEW_DIR'];
  if (output == null) return;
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

  testWidgets('出图：Expressive 主题 + 侧栏 + 连接式胶囊页签 + 弹窗', (tester) async {
    for (final brightness in [Brightness.dark, Brightness.light]) {
      final scheme = expressiveColorSchemeFromSeed(
        seedColor: _seed,
        brightness: brightness,
      );
      final baseText =
          (brightness == Brightness.dark
                  ? ThemeData.dark().textTheme
                  : ThemeData.light().textTheme)
              .apply(fontFamily: _cjkFamily);
      final theme = buildExpressiveThemeData(
        colorScheme: scheme,
        textTheme: baseText,
        primaryTextTheme: baseText,
        eInkEnabled: false,
      );

      await tester.pumpWidget(
        RepaintBoundary(
          key: boundary,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: theme,
            home: Scaffold(
              body: ThemeShapeScope(
                radius: kDefaultPanelRadius,
                child: Row(
                  children: [
                    NavigationSidebar(
                      destinations: const [
                        SidebarDestination(glyph: AppGlyphs.book, label: '书架'),
                        SidebarDestination(
                          glyph: AppGlyphs.compass,
                          label: '发现',
                        ),
                        SidebarDestination(glyph: AppGlyphs.more, label: '更多'),
                      ],
                      selectedIndex: 0,
                      expanded: true,
                      onSelected: (_) {},
                    ),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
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
                              ],
                            ),
                            const SizedBox(height: 24),
                            PopupPanel(
                              title: const Text('外观与动效确认'),
                              content: const Text(
                                '已启用 Material 3 Expressive 表现力色板与胶囊导航体系。',
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () {},
                                  child: const Text('取消'),
                                ),
                                FilledButton(
                                  onPressed: () {},
                                  child: const Text('应用'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.takeException(), isNull);
      await _write(
        tester,
        boundary,
        'md3e-review-${brightness == Brightness.dark ? 'dark' : 'light'}',
      );
    }
  });
}
