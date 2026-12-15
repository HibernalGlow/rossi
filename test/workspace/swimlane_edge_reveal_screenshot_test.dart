// ignore_for_file: deprecated_member_use
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' as mui;
import 'package:venire_design_system/venire_design_system.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/workspace/model/workspace_edge_reveal_effect.dart';
import 'package:zephyr/workspace/model/workspace_interaction_settings.dart';
import 'package:zephyr/workspace/model/workspace_reveal_zones.dart';
import 'package:zephyr/workspace/widgets/swimlane/swimlane_edge_reveal_effect_sheet_body.dart';
import 'package:zephyr/workspace/widgets/swimlane/swimlane_edge_reveal_indicator.dart';

const _fontFamily = 'PingFang SC';
const _outDir =
    '/Users/glow/Base/Code/Freya/Venire/docs/parity/screenshots/swimlane_edge_reveal';

Future<void> _loadFonts() async {
  final fontCandidates = [
    '/System/Library/Fonts/PingFang.ttc',
    '/System/Library/Fonts/STHeiti Light.ttc',
    '/System/Library/Fonts/Hiragino Sans GB.ttc',
  ];
  for (final path in fontCandidates) {
    final f = File(path);
    if (f.existsSync()) {
      final bytes = f.readAsBytesSync();
      final loader = FontLoader(_fontFamily)
        ..addFont(Future.value(ByteData.sublistView(bytes)));
      await loader.load();
      break;
    }
  }
  final iconCandidates = [
    '/opt/homebrew/Caskroom/flutter/3.47.4/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    '/opt/homebrew/share/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
  ];
  for (final path in iconCandidates) {
    final f = File(path);
    if (f.existsSync()) {
      final bytes = f.readAsBytesSync();
      final loader = FontLoader('MaterialIcons')
        ..addFont(Future.value(ByteData.sublistView(bytes)));
      await loader.load();
      break;
    }
  }
}

ThemeData _buildTheme() {
  final base = VenireTheme.build(
    brightness: Brightness.dark,
    preset: VenirePalettePreset.fuyunjian,
  );
  return base.copyWith(
    textTheme: base.textTheme.apply(fontFamily: _fontFamily),
  );
}

Future<void> _captureBoundary(
  WidgetTester tester,
  GlobalKey key,
  String filename,
) async {
  await tester.runAsync(() async {
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 2.0);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    final dir = Directory(_outDir);
    if (!dir.existsSync()) dir.createSync(recursive: true);
    File('$_outDir/$filename').writeAsBytesSync(byteData!.buffer.asUint8List());
  });
}

/// 模拟 Rossi 泳道阅读器独占视口（带拟真漫画页框架与边缘唤出感应区）
class _MockReaderViewport extends StatelessWidget {
  const _MockReaderViewport({
    required this.badgeLabel,
    required this.badgeAccent,
    required this.caption,
    required this.effect,
    this.showCursor = true,
    this.edge = RevealEdge.left,
    this.laneTitle = '书架与收藏',
  });

  final String badgeLabel;
  final Color badgeAccent;
  final String caption;
  final WorkspaceEdgeRevealEffect effect;
  final bool showCursor;
  final RevealEdge edge;
  final String laneTitle;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final isLeft = edge == RevealEdge.left;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 顶部对照标题栏
        Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: badgeAccent.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: badgeAccent.withValues(alpha: 0.55)),
              ),
              child: Text(
                badgeLabel,
                style: textTheme.labelMedium?.copyWith(
                  color: badgeAccent,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                caption,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        // 泳道阅读器视口卡片
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: scheme.surfaceContainerLowest,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: scheme.outlineVariant.withValues(alpha: 0.65),
                ),
              ),
              child: Column(
                children: [
                  // 泳道栏头
                  Container(
                    height: 36,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainerLow,
                      border: Border(
                        bottom: BorderSide(
                          color: scheme.outlineVariant.withValues(alpha: 0.4),
                        ),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.menu_book_rounded,
                          size: 15,
                          color: scheme.primary,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '阅读器 (Reader · 独占)',
                          style: textTheme.labelMedium?.copyWith(
                            color: scheme.onSurface,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const Spacer(),
                        Icon(
                          Icons.fullscreen_rounded,
                          size: 15,
                          color: scheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 8),
                        Icon(
                          Icons.more_horiz_rounded,
                          size: 15,
                          color: scheme.onSurfaceVariant,
                        ),
                      ],
                    ),
                  ),
                  // 视口画布 + 边缘悬停动效浮层
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final size = Size(
                          constraints.maxWidth,
                          constraints.maxHeight,
                        );
                        final zoneW = (size.width * 0.14).clamp(44.0, 72.0);
                        final zoneRect = isLeft
                            ? Rect.fromLTWH(0, 12, zoneW, size.height - 24)
                            : Rect.fromLTWH(
                                size.width - zoneW,
                                12,
                                zoneW,
                                size.height - 24,
                              );
                        final pointerY = size.height * 0.48;

                        return Stack(
                          children: [
                            // 模拟漫画页面卡片
                            Center(
                              child: Container(
                                width: size.width * 0.54,
                                height: size.height * 0.84,
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: [
                                      scheme.surfaceContainerHigh,
                                      scheme.surfaceContainer,
                                    ],
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                  ),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: scheme.outlineVariant.withValues(
                                      alpha: 0.45,
                                    ),
                                  ),
                                ),
                                padding: const EdgeInsets.all(14),
                                child: Column(
                                  children: [
                                    Expanded(
                                      flex: 3,
                                      child: Container(
                                        decoration: BoxDecoration(
                                          color: scheme.primaryContainer
                                              .withValues(alpha: 0.25),
                                          borderRadius:
                                              BorderRadius.circular(6),
                                        ),
                                        alignment: Alignment.center,
                                        child: Text(
                                          '第 12 话 · P.08',
                                          style: textTheme.labelMedium
                                              ?.copyWith(
                                                color: scheme.onSurfaceVariant,
                                              ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Expanded(
                                      flex: 2,
                                      child: Row(
                                        children: [
                                          Expanded(
                                            child: Container(
                                              decoration: BoxDecoration(
                                                color: scheme.secondaryContainer
                                                    .withValues(alpha: 0.2),
                                                borderRadius:
                                                    BorderRadius.circular(6),
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Container(
                                              decoration: BoxDecoration(
                                                color: scheme.tertiaryContainer
                                                    .withValues(alpha: 0.2),
                                                borderRadius:
                                                    BorderRadius.circular(6),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            // 边缘感应区域虚线提示（仅作对比示意）
                            Positioned(
                              left: isLeft ? 0 : null,
                              right: isLeft ? null : 0,
                              top: 12,
                              bottom: 12,
                              width: zoneW,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: scheme.primary.withValues(alpha: 0.06),
                                  border: Border(
                                    right: isLeft
                                        ? BorderSide(
                                            color: scheme.primary.withValues(
                                              alpha: 0.24,
                                            ),
                                          )
                                        : BorderSide.none,
                                    left: !isLeft
                                        ? BorderSide(
                                            color: scheme.primary.withValues(
                                              alpha: 0.24,
                                            ),
                                          )
                                        : BorderSide.none,
                                  ),
                                ),
                              ),
                            ),
                            // 真实组件：SwimlaneEdgeRevealOverlay
                            if (effect.isVisible)
                              SwimlaneEdgeRevealOverlay(
                                edge: edge,
                                laneTitle: laneTitle,
                                effect: effect,
                                isArmed: true,
                                progress: 0.64,
                                viewportSize: size,
                                zoneRect: zoneRect,
                                pointerY: pointerY,
                                onTap: () {},
                              ),
                            // 模拟鼠标指针落点
                            if (showCursor)
                              Positioned(
                                left: isLeft ? 14 : null,
                                right: isLeft ? null : 14,
                                top: pointerY - 6,
                                child: Container(
                                  width: 14,
                                  height: 14,
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: Colors.black87,
                                      width: 2,
                                    ),
                                    boxShadow: const [
                                      BoxShadow(
                                        color: Colors.black45,
                                        blurRadius: 4,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    LocaleSettings.setLocale(AppLocale.zhCn);
    await _loadFonts();
  });

  testWidgets('01_before_vs_after_hover', (tester) async {
    tester.view.physicalSize = const Size(1280, 560);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final boundaryKey = GlobalKey();
    final theme = _buildTheme();
    final scheme = theme.colorScheme;

    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: theme,
        home: VenireExpressiveThemeBridge(
          child: Scaffold(
            backgroundColor: scheme.surface,
            body: RepaintBoundary(
              key: boundaryKey,
              child: Container(
                color: scheme.surface,
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Rossi 泳道边缘悬停切换 · 改造前后对照',
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Expanded(
                      child: Row(
                        children: [
                          Expanded(
                            child: _MockReaderViewport(
                              badgeLabel: '改造前 (Before)',
                              badgeAccent: scheme.error,
                              caption: '指针进入左边缘后无任何视觉反馈，不确定是否命中或何时切出',
                              effect: const WorkspaceEdgeRevealEffect(
                                style: EdgeRevealEffectStyle.none,
                              ),
                            ),
                          ),
                          const SizedBox(width: 20),
                          Expanded(
                            child: _MockReaderViewport(
                              badgeLabel: '改造后 (After)',
                              badgeAccent: scheme.primary,
                              caption: '命中即显现胶囊动效 + 实时驻留进度条 · 点击立刻切换 / 右键自定义',
                              effect: const WorkspaceEdgeRevealEffect(
                                style: EdgeRevealEffectStyle.pill,
                                size: EdgeRevealEffectSize.standard,
                                showLabel: true,
                                clickToSwitch: true,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await _captureBoundary(tester, boundaryKey, '01_before_vs_after_hover.png');
    expect(tester.takeException(), isNull);
  });

  testWidgets('02_styles_comparison', (tester) async {
    tester.view.physicalSize = const Size(1380, 480);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final boundaryKey = GlobalKey();
    final theme = _buildTheme();
    final scheme = theme.colorScheme;

    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: theme,
        home: VenireExpressiveThemeBridge(
          child: Scaffold(
            backgroundColor: scheme.surface,
            body: RepaintBoundary(
              key: boundaryKey,
              child: Container(
                color: scheme.surface,
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '三种可自定义边缘动效样式对照（均支持点击立即切换与尺寸调节）',
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Expanded(
                      child: Row(
                        children: [
                          Expanded(
                            child: _MockReaderViewport(
                              badgeLabel: '胶囊 · Pill',
                              badgeAccent: scheme.primary,
                              caption: '显示目标泳道名称 + 底部填充进度',
                              showCursor: false,
                              effect: const WorkspaceEdgeRevealEffect(
                                style: EdgeRevealEffectStyle.pill,
                                size: EdgeRevealEffectSize.standard,
                              ),
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: _MockReaderViewport(
                              badgeLabel: '边条 · Edge Bar',
                              badgeAccent: scheme.tertiary,
                              caption: '贴边纵向进度条 + 方向徽标，遮挡最小',
                              showCursor: false,
                              effect: const WorkspaceEdgeRevealEffect(
                                style: EdgeRevealEffectStyle.edgeBar,
                                size: EdgeRevealEffectSize.standard,
                              ),
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: _MockReaderViewport(
                              badgeLabel: '圆环 · Ring',
                              badgeAccent: scheme.secondary,
                              caption: '紧凑圆形进度环，右侧唤出同样适配',
                              showCursor: false,
                              edge: RevealEdge.right,
                              laneTitle: '发现与工具',
                              effect: const WorkspaceEdgeRevealEffect(
                                style: EdgeRevealEffectStyle.ring,
                                size: EdgeRevealEffectSize.standard,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await _captureBoundary(tester, boundaryKey, '02_styles_comparison.png');
    expect(tester.takeException(), isNull);
  });

  testWidgets('03_local_customizer_sheet', (tester) async {
    tester.view.physicalSize = const Size(1280, 960);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final boundaryKey = GlobalKey();
    final theme = _buildTheme();
    final scheme = theme.colorScheme;
    const interaction = WorkspaceInteractionSettings(
      edgeRevealDelayMs: 450,
      edgeRevealEffect: WorkspaceEdgeRevealEffect(
        style: EdgeRevealEffectStyle.pill,
        size: EdgeRevealEffectSize.standard,
        followPointerY: true,
        showLabel: true,
        clickToSwitch: true,
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: theme,
        home: VenireExpressiveThemeBridge(
          child: Scaffold(
            backgroundColor: scheme.surface,
            body: RepaintBoundary(
              key: boundaryKey,
              child: Stack(
                children: [
                  // 背景：正在使用的泳道阅读器工作区（体现「无需跳去设置页」）
                  Positioned.fill(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: _MockReaderViewport(
                        badgeLabel: '泳道工作区（就地打开）',
                        badgeAccent: scheme.primary,
                        caption: '右键边缘动效或从泳道菜单打开 · 无需跳转设置页',
                        showCursor: false,
                        effect: interaction.edgeRevealEffect,
                      ),
                    ),
                  ),
                  // 半透明遮罩
                  Positioned.fill(
                    child: ColoredBox(
                      color: Colors.black.withValues(alpha: 0.42),
                    ),
                  ),
                  // 前景：参考 Ptilo 详情页实时自定义面板的局部 Sheet
                  Align(
                    alignment: Alignment.centerRight,
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: SizedBox(
                        width: 520,
                        height: 920,
                        child: mui.Material(
                          color: scheme.surfaceContainer,
                          elevation: 8,
                          borderRadius: BorderRadius.circular(28),
                          clipBehavior: Clip.antiAlias,
                          child: Padding(
                            padding: const EdgeInsets.only(top: 14),
                            child: SwimlaneEdgeRevealEffectSheetBody(
                              interaction: interaction,
                              leftLaneTitle: '书架与收藏',
                              rightLaneTitle: '发现与工具',
                              onInteractionChanged: (_) {},
                              onClose: () {},
                            ),
                          ),
                        ),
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
    await tester.pumpAndSettle();
    await _captureBoundary(
      tester,
      boundaryKey,
      '03_local_customizer_sheet.png',
    );
    expect(tester.takeException(), isNull);
  });
}
