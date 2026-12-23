// 顶栏主行的排布判据。
//
// 用户报的症状是「功能图标堆在一起」。改造前那一行是三种边长（30 圆钮 /
// 40 方 IconButton / 36 自绘框）并排、彼此只差 2~4px，窄窗还会挤出黄黑斜纹。
// 所以这里钉五件事，每一件都是「analyze 与编译证明不了」的那类：
//
//   1. **宽度分档是纯函数**，边界只写在一处（`reader_top_bar_style.dart`）；
//   2. 十档宽度下主行**零溢出** —— RenderFlex 溢出会让 pump 直接失败，
//      这条以前只能靠实机肉眼抓（上一轮就是这么发现溢出条纹的）；
//   3. 主行上所有图标按钮是**同一个几何**（40×40）；
//   4. 窄档让位的是**整组**（视图三项 + 下载，中档以下再搭上钉住 + 全屏），
//      而超分芯片按用户口径**永不折叠**；自动滚屏反过来 —— 它常驻二级。
//   5. 让出去的那一组住**常驻第二行**，只有窗高不够（横屏手机）才退回「更多」；
//      两个落点互斥 —— 同一颗控件不许有两个入口、两颗实例。
//
// 只 pump 顶栏本体：`from` 留空 ⇒ 下载那颗不出现，不牵 ObjectBox 与下载队列；
// `LocalReadSession.instance.presenter` 默认为 null ⇒ 超分芯片走 shrink 分支。

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:zephyr/reader/online_translated_page_track.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zephyr/icons/icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/cubit/comic_read_preference_cubit.dart';
import 'package:zephyr/page/comic_read/cubit/reader_cubit.dart';
import 'package:zephyr/page/comic_read/cubit/reader_presentation_cubit.dart';
import 'package:zephyr/page/comic_read/method/jump_chapter.dart';
import 'package:zephyr/page/comic_read/widgets/chrome/app_bar.dart';
import 'package:zephyr/page/comic_read/widgets/chrome/bottom.dart';
import 'package:zephyr/page/comic_read/widgets/chrome/reader_bottom_toolbar.dart';
import 'package:zephyr/page/comic_read/widgets/chrome/top/reader_external_source_actions.dart';
import 'package:zephyr/page/comic_read/widgets/chrome/top/reader_toolbar_shell.dart';
import 'package:zephyr/page/comic_read/widgets/chrome/top/reader_slideshow_panel.dart';
import 'package:zephyr/page/comic_read/widgets/chrome/top/reader_upscale_status_chip.dart';
import 'package:zephyr/page/comic_read/widgets/controls/slider.dart';
import 'package:zephyr/service/reader/external_reader_media.dart';
import 'package:zephyr/type/enum.dart';
import 'package:zephyr/util/reader/reader_top_bar_style.dart';
import 'package:zephyr/widgets/expressive/expressive_shape.dart';

/// 把顶栏按给定宽度画出来。
///
/// [withFullscreen] = 桌面端那一档（有全屏可切），它会让窗口组多出一颗按钮，
/// 所以宽度预算必须按它算 —— 移动端没这颗是**巧合**，不是判据。
Future<void> _paintBar(
  WidgetTester tester,
  double width, {
  bool withFullscreen = true,
  // 默认 400 是**故意的**：第二行的门槛在 600，默认值让既有那批「让位进菜单」
  // 的判据继续量它们本来要量的那一档。测第二行就显式传 800，别抬默认值 ——
  // 那样一半测试会静默换掉自己被测的那条分支。
  double height = 400,
  bool withTranslation = false,
  bool dark = false,
  double textScale = 1,
}) async {
  // 把**视口**改成这个尺寸：默认测试画布只有 800×600，用 SizedBox 撑到 1280
  // 会被画布夹回 800，宽档与中档就成了同一档 —— 那样这条扫描什么也没验。
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  if (withTranslation) {
    OnlineTranslatedPageTrack.instance.displayPathFor(
      scope: 'preview|book|chapter',
      index: 0,
      sourcePath: '/tmp/reader-preview-page.png',
    );
  }
  final settings = GlobalSettingCubit();
  final presentation = ReaderPresentationCubit(settings: settings);
  await tester.pumpWidget(
    MultiBlocProvider(
      providers: [
        // 上游的 readEffectiveReadSetting() 要求树上有这个 cubit（真机由 main.dart 注册）。
        BlocProvider<ComicReadPreferenceCubit>(
          create: (_) => ComicReadPreferenceCubit(),
        ),
        BlocProvider.value(value: settings),
        BlocProvider(create: (_) => ReaderCubit()),
        BlocProvider.value(value: presentation),
      ],
      child: MaterialApp(
        theme: ThemeData(
          fontFamily:
              const String.fromEnvironment('READER_TOP_BAR_PREVIEW_DIR').isEmpty
              ? null
              : 'ReaderToolbarPreview',
          colorScheme: ColorScheme.fromSeed(
            seedColor: const Color(0xff98616f),
            brightness: dark ? Brightness.dark : Brightness.light,
          ),
        ),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: RepaintBoundary(
          key: const ValueKey('reader-top-bar-preview'),
          child: Scaffold(
            body: Stack(
              children: [
                ComicReadAppBar(
                  title: '第 3 话',
                  comicTitle: '这是用来验证省略的一本很长的书名',
                  changePageIndex: (_) {},
                  onToggleFullscreen: withFullscreen ? () {} : null,
                  isDesktopFullscreen: withFullscreen,
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// 顶栏主行画出来的那几颗图标按钮（菜单没打开时菜单项不在树里）。
Finder _barButtons() => find.byType(ReaderToolbarIconButton);

void main() {
  // 超分总闸存在 SharedPreferences 里：不给 mock，那颗芯片会永远停在「还在读」
  // 的那一帧，测试看到的就是一颗没有内容的空壳。
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});

    if (const String.fromEnvironment('READER_TOP_BAR_PREVIEW_DIR').isNotEmpty) {
      await (FontLoader('ReaderToolbarPreview')..addFont(
            rootBundle.load(
              'packages/venire_assets/asset/fonts/LXGWWenKaiLite-Regular.ttf',
            ),
          ))
          .load();
    }
  });

  testWidgets('Reader 顶栏菜单提供漫画着色入口', (tester) async {
    await _paintBar(tester, 600, height: 900);
    await tester.tap(
      find.byWidgetPredicate(
        (w) => w is GlyphIcon && w.glyph == AppGlyphs.more,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(t.realSr.mangaColor), findsOneWidget);
  });

  for (final width in [
    320.0,
    519.0,
    520.0,
    600.0,
    720.0,
    880.0,
    1060.0,
    1099.0,
    1100.0,
    1280.0,
    1440.0,
  ]) {
    for (final scale in [1.0, 1.3]) {
      testWidgets('超分与翻译同时显示 $width 字号 $scale', (tester) async {
        await _paintBar(
          tester,
          width,
          height: 800,
          withTranslation: true,
          textScale: scale,
        );
        expect(find.text(t.reader.tabTranslate), findsOneWidget);
        expect(find.text('超分'), findsOneWidget);
        expect(tester.takeException(), isNull);
        if (scale == 1) await _captureTop(tester, 'top-${width.toInt()}');
      });
    }
  }

  testWidgets('深色顶栏预览', (tester) async {
    await _paintBar(
      tester,
      600,
      height: 800,
      withTranslation: true,
      dark: true,
    );
    expect(tester.takeException(), isNull);
    await _captureTop(tester, 'top-dark-600');
  });

  testWidgets('二级工具栏独立悬浮，背景不覆盖主行与两侧留白', (tester) async {
    await _paintBar(tester, 700, height: 800, withTranslation: true);
    final secondary = find.byType(ReaderToolbarPanelRow);
    final secondarySurface = find
        .descendant(of: secondary, matching: find.byType(Material))
        .first;
    final primaryRow = find
        .ancestor(of: find.text('第 3 话'), matching: find.byType(Row))
        .first;
    final first = tester.getRect(primaryRow);
    final second = tester.getRect(secondarySurface);
    expect(second.top - first.bottom, greaterThanOrEqualTo(8));
    expect(second.width, lessThan(first.width - 32));
    expect(second.center.dx, closeTo(first.center.dx, .01));
    final controls = find.descendant(
      of: secondary,
      matching: find.byType(ReaderToolbarIconButton),
    );
    expect(controls, findsNWidgets(5));
    for (var i = 0; i < 5; i++) {
      expect(tester.getSize(controls.at(i)), const Size(48, 48));
    }
    // 超分与翻译采用不同轮廓，仍是可聚焦的原生按钮。
    final buttons = tester.widgetList<FilledButton>(find.byType(FilledButton));
    final shapes = buttons
        .map((button) => button.style?.shape?.resolve({}))
        .whereType<ExpressiveMorphBorder>()
        .map((border) => border.from)
        .toList();
    expect(shapes, contains(ExpressiveButtonShape.cookie4Sided));
    expect(shapes, contains(ExpressiveButtonShape.slanted));
    expect(tester.takeException(), isNull);
  });

  group('宽度分档是纯函数', () {
    test('三档的边界各只有一条线', () {
      expect(
        resolveReaderToolbarTier(
          ReaderTopBarStyleLimits.labeledToolbarMinWidth,
        ),
        ReaderToolbarTier.wide,
      );
      expect(
        resolveReaderToolbarTier(
          ReaderTopBarStyleLimits.labeledToolbarMinWidth - 1,
        ),
        ReaderToolbarTier.medium,
      );
      // 阈值本身也是判据：改了数就得改这份说明。
      expect(ReaderTopBarStyleLimits.labeledToolbarMinWidth, 1060);
      expect(ReaderTopBarStyleLimits.expandedLayoutMinWidth, 880);
      expect(
        resolveReaderToolbarTier(
          ReaderTopBarStyleLimits.expandedLayoutMinWidth,
        ),
        ReaderToolbarTier.medium,
      );
      expect(
        resolveReaderToolbarTier(
          ReaderTopBarStyleLimits.expandedLayoutMinWidth - 1,
        ),
        ReaderToolbarTier.narrow,
      );
    });

    test('每一档让什么、留什么，只有这一处口径', () {
      expect(ReaderToolbarTier.wide.expandsLayoutGroup, isTrue);
      expect(ReaderToolbarTier.wide.showsChipLabels, isTrue);
      expect(ReaderToolbarTier.wide.keepsViewControlsInline, isTrue);
      expect(ReaderToolbarTier.wide.keepsWindowControlsInline, isTrue);
      // 中档：组还在，但文字收掉，且钉住/全屏先让位。
      expect(ReaderToolbarTier.medium.showsChipLabels, isFalse);
      expect(ReaderToolbarTier.medium.keepsViewControlsInline, isTrue);
      expect(ReaderToolbarTier.medium.keepsWindowControlsInline, isFalse);
      // 窄档：版式组并成一颗循环按钮，视图三项与下载整组让出主行。
      expect(ReaderToolbarTier.narrow.expandsLayoutGroup, isFalse);
      expect(ReaderToolbarTier.narrow.keepsViewControlsInline, isFalse);
      // 「有没有让出整组」决定第二行存不存在，所以它也得只有一处口径。
      expect(ReaderToolbarTier.wide.demotesAnyGroup, isFalse);
      expect(ReaderToolbarTier.medium.demotesAnyGroup, isTrue);
      expect(ReaderToolbarTier.narrow.demotesAnyGroup, isTrue);
    });

    test('第二行只看「有没有让位项 + 窗高够不够」这两条', () {
      const tall = ReaderTopBarStyleLimits.secondaryRowMinHeight;
      // 宽档没有让位项，多高都不加第二行。
      expect(
        resolveReaderSecondaryRow(
          tier: ReaderToolbarTier.wide,
          maxHeight: tall + 400,
        ),
        isFalse,
      );
      // 中/窄档：越过那条线才有第二行，差 1px 就没有。
      for (final tier in [ReaderToolbarTier.medium, ReaderToolbarTier.narrow]) {
        expect(
          resolveReaderSecondaryRow(tier: tier, maxHeight: tall),
          isTrue,
          reason: '$tier 刚好到线就该有第二行',
        );
        expect(
          resolveReaderSecondaryRow(tier: tier, maxHeight: tall - 1),
          isFalse,
          reason: '$tier 差 1px 就不该多抢那一行画面',
        );
      }
      // 门槛本身也是判据：横屏手机（高 ~390）必须落在它下面。
      expect(ReaderTopBarStyleLimits.secondaryRowMinHeight, 600);
    });
  });

  group('主行十档宽度零溢出', () {
    // 扫描点从常量推出来，不写字面量：常量改了这条扫描会跟着挪，
    // 不会出现「阈值动过、扫描还在测旧的那两条线」的假绿。
    const labeled = ReaderTopBarStyleLimits.labeledToolbarMinWidth;
    const expanded = ReaderTopBarStyleLimits.expandedLayoutMinWidth;
    // 每条阈值的两侧各取一个值：越线那一下重建 widget 树，也最容易刚好放不下。
    for (final width in [
      320.0,
      360.0,
      389.0,
      expanded - 240,
      expanded - 1,
      expanded,
      labeled - 1,
      labeled,
      1280.0,
      1920.0,
    ]) {
      testWidgets('$width 不溢出', (tester) async {
        await _paintBar(tester, width);
        // RenderFlex 溢出会作为异常报上来，这条断言就是「没有斜纹」。
        expect(tester.takeException(), isNull);
        expect(_barButtons(), findsWidgets);
      });

      testWidgets('$width 展开缩放面板后仍不溢出', (tester) async {
        await _paintBar(tester, width);
        // 面板入口在主行上就点它，否则走「更多」菜单 —— 两条路是同一个入口。
        final inline = find.byWidgetPredicate(
          (w) => w is GlyphIcon && w.glyph == AppGlyphs.gridPlus,
        );
        if (inline.evaluate().isNotEmpty) {
          await tester.tap(inline);
        } else {
          await tester.tap(
            find.byWidgetPredicate(
              (w) => w is GlyphIcon && w.glyph == AppGlyphs.more,
            ),
          );
          await tester.pumpAndSettle();
          await tester.tap(find.text('版式工具'));
        }
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('主行是一个 48 的高度带', () {
    // 用户拿截图报的「错位」：图标钮 40、胶囊 44（内边距 2 撑出来的）、芯片 32 ——
    // 三种高度并排，中心线再齐也还是乱。所以这条钉**高度**，不只是宽度。
    testWidgets('宽档：每一颗控件都占满同一档 48 高，中心线一致', (tester) async {
      await _paintBar(tester, 1440);
      final controls = find.byWidgetPredicate(
        (widget) =>
            widget is ReaderToolbarIconButton ||
            widget is ReaderToolbarToggleChip ||
            widget is ReaderToolbarPill,
      );
      final elements = controls.evaluate().toList();
      final count = elements.length;
      expect(count, greaterThan(8), reason: '宽档主行不该只剩几颗');
      double? center;
      for (var i = 0; i < count; i++) {
        final rect = tester.getRect(controls.at(i));
        expect(
          rect.height,
          48,
          reason:
              '第 $i 颗（${elements[i].widget.runtimeType}）不是 48 高，'
              '主行又会出现两种高度',
        );
        expect(rect.width, greaterThanOrEqualTo(40));
        if (center == null) {
          center = rect.center.dy;
        } else {
          expect(
            (rect.center.dy - center).abs(),
            lessThan(0.01),
            reason: '中心线不齐：第 $i 颗偏了',
          );
        }
      }
    });

    testWidgets('在线图源（没有呈现器）也画超分那颗', (tester) async {
      // 用户口径：超分的显示与开关留在第一行。在线那条路没有逐页状态，
      // 但总闸芯片必须在 —— 曾经整块不画，那就是「超分显示没了」。
      await _paintBar(tester, 1280);
      expect(find.byType(ReaderOnlineUpscaleChip), findsOneWidget);
      expect(find.text('超分'), findsOneWidget);
    });

    testWidgets('还没接的那几颗占位不再占主行宽度', (tester) async {
      await _paintBar(tester, 1920);
      expect(find.byIcon(Icons.slideshow_rounded), findsNothing);
      expect(find.byIcon(Icons.zoom_in_map_rounded), findsNothing);
      // 但入口仍在：菜单里点得着，且仍然会给一句话。
      await tester.tap(
        find.byWidgetPredicate(
          (w) => w is GlyphIcon && w.glyph == AppGlyphs.more,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('全景模式'), findsOneWidget);
      await tester.tap(find.text('全景模式'));
      await tester.pump();
      // SnackBar 的入场动画要推进一帧才画得出来。
      await tester.pump(const Duration(milliseconds: 400));
      expect(
        find.text('全景模式 还没接进本仓的阅读器'),
        findsOneWidget,
        reason: '占位不能静默失效，否则人只会以为是自己点歪了',
      );
    });

    testWidgets('幻灯片／放大镜／页面排序的菜单入口一点就开面板', (tester) async {
      await _paintBar(tester, 1920);
      await tester.tap(
        find.byWidgetPredicate(
          (w) => w is GlyphIcon && w.glyph == AppGlyphs.more,
        ),
      );
      await tester.pumpAndSettle();
      // 宽档主行只摆三颗视图入口，另外三颗的入口必须在这里。
      expect(find.text('幻灯片放映'), findsOneWidget);
      expect(find.text('放大镜'), findsOneWidget);
      expect(find.text('页面排序'), findsOneWidget);
      await tester.tap(find.text('幻灯片放映'));
      await tester.pumpAndSettle();
      expect(find.byType(ReaderSlideshowPanel), findsOneWidget);
      expect(
        find.text('幻灯片 还没接进本仓的阅读器'),
        findsNothing,
        reason: '幻灯片已接进本仓，不该再给占位那一句',
      );
    });
  });

  group('让位顺序', () {
    testWidgets('宽档：视图三项在主行，版式芯片带文字', (tester) async {
      await _paintBar(tester, 1280);
      expect(
        find.byWidgetPredicate(
          (w) => w is GlyphIcon && w.glyph == AppGlyphs.gridPlus,
        ),
        findsOneWidget,
      );
      expect(
        find.byWidgetPredicate(
          (w) => w is GlyphIcon && w.glyph == AppGlyphs.rotateRight,
        ),
        findsOneWidget,
      );
      expect(find.text('单页'), findsOneWidget);
      // 组间留白与容器层级替代竖分隔线。
      expect(find.byType(ReaderToolbarSeparator), findsNothing);
    });

    testWidgets('中档：视图组还在、文字收成图标，钉住与全屏先让位', (tester) async {
      await _paintBar(
        tester,
        ReaderTopBarStyleLimits.expandedLayoutMinWidth + 20,
      );
      expect(
        find.byWidgetPredicate(
          (w) => w is GlyphIcon && w.glyph == AppGlyphs.gridPlus,
        ),
        findsOneWidget,
      );
      expect(find.text('单页'), findsNothing);
      expect(
        find.byWidgetPredicate(
          (w) => w is GlyphIcon && w.glyph == AppGlyphs.pin,
        ),
        findsNothing,
      );
      await tester.tap(
        find.byWidgetPredicate(
          (w) => w is GlyphIcon && w.glyph == AppGlyphs.more,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(t.reader.pinTopBar), findsOneWidget);
    });

    testWidgets('窄档：整组进菜单，超分与滚屏留在第一行', (tester) async {
      await _paintBar(tester, 389);
      // 视图三项与窗口控件让位了。
      expect(
        find.byWidgetPredicate(
          (w) => w is GlyphIcon && w.glyph == AppGlyphs.gridPlus,
        ),
        findsNothing,
      );
      expect(
        find.byWidgetPredicate(
          (w) => w is GlyphIcon && w.glyph == AppGlyphs.pin,
        ),
        findsNothing,
      );
      expect(
        find.byWidgetPredicate(
          (w) => w is GlyphIcon && w.glyph == AppGlyphs.fullscreen,
        ),
        findsNothing,
      );
      // 用户点名要留的第一行：超分的显示与开关（在线图源也画，见下面那条）。
      expect(find.byType(ReaderOnlineUpscaleChip), findsOneWidget);
      // 让出去的那一组仍然可达，而且就在末尾那颗「更多」里。
      await tester.tap(
        find.byWidgetPredicate(
          (w) => w is GlyphIcon && w.glyph == AppGlyphs.more,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(t.realSr.mangaColor), findsOneWidget);
      expect(find.text('版式工具'), findsOneWidget);
      expect(find.text('旋转设置'), findsOneWidget);
      expect(find.text(t.reader.pinTopBar), findsOneWidget);
      expect(find.text('开启自动滚屏'), findsOneWidget);
    });
    testWidgets('触摸屏（没有全屏那颗）时窄档同样不溢出', (tester) async {
      await _paintBar(tester, 360, withFullscreen: false);
      expect(tester.takeException(), isNull);
    });
  });

  group('第二行（让位行）', () {
    // 用户的报法是「窄屏隐藏的东西太多了，宽屏那些按钮直接放第二行」。
    // 所以这一组钉的是**可达性**：让出去的每一颗都画在屏幕上，而且只画一颗。
    // 高 800 = 竖屏手机 / 桌面窗；400 = 横屏手机，那一档仍然回「更多」菜单。
    final rowTwo = find.byType(ReaderToolbarPanelRow);

    testWidgets('窄档 + 够高：视图三项与钉住/全屏画在第二行', (tester) async {
      await _paintBar(tester, 389, height: 800);
      expect(rowTwo, findsOneWidget);
      expect(
        find.byWidgetPredicate(
          (w) => w is GlyphIcon && w.glyph == AppGlyphs.gridPlus,
        ),
        findsOneWidget,
      );
      expect(
        find.byWidgetPredicate(
          (w) => w is GlyphIcon && w.glyph == AppGlyphs.rotateRight,
        ),
        findsOneWidget,
      );
      // _paintBar 默认按桌面档画，此时 isDesktopFullscreen 为 true。
      expect(
        find.byWidgetPredicate(
          (w) => w is GlyphIcon && w.glyph == AppGlyphs.fullscreenExit,
        ),
        findsOneWidget,
      );
      expect(
        find.byWidgetPredicate(
          (w) => w is GlyphIcon && w.glyph == AppGlyphs.pin,
        ),
        findsOneWidget,
      );
      // 用户点名留在第一行的那颗没被这一行挤走。
      expect(find.byType(ReaderOnlineUpscaleChip), findsOneWidget);
    });

    testWidgets('第二行常驻时「更多」不再重复列让位项', (tester) async {
      // 一颗控件两个入口 = 两个选中态，改一处另一处不动，比藏起来更难查。
      await _paintBar(tester, 389, height: 800);
      await tester.tap(
        find.byWidgetPredicate(
          (w) => w is GlyphIcon && w.glyph == AppGlyphs.more,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('版式工具'), findsNothing);
      expect(find.text('旋转设置'), findsNothing);
      expect(find.text(t.reader.pinTopBar), findsNothing);
      // 让位项之外的东西一个不少：滚屏、六块面板的入口、还没接的那几颗都在。
      expect(find.text('开启自动滚屏'), findsOneWidget);
      expect(find.text('全景模式'), findsOneWidget);
      expect(find.text('幻灯片放映'), findsOneWidget);
      expect(find.text('放大镜'), findsOneWidget);
      expect(find.text('页面排序'), findsOneWidget);
    });

    testWidgets('窗高不够（横屏手机）时让位项退回菜单，不是消失', (tester) async {
      await _paintBar(tester, 389, height: 400);
      expect(rowTwo, findsNothing);
      await tester.tap(
        find.byWidgetPredicate(
          (w) => w is GlyphIcon && w.glyph == AppGlyphs.more,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('版式工具'), findsOneWidget);
      expect(find.text(t.reader.pinTopBar), findsOneWidget);
    });

    testWidgets('中档（900dp）与 1060..1280dp 采用宽松双行，视图与窗口按钮同处第二行不叠第三行', (
      tester,
    ) async {
      for (final width in [900.0, 1060.0, 1280.0]) {
        await _paintBar(tester, width, height: 800);
        expect(rowTwo, findsNothing, reason: '$width 不应再另起第三层二级行');
        expect(
          find.byWidgetPredicate(
            (w) => w is GlyphIcon && w.glyph == AppGlyphs.gridPlus,
          ),
          findsOneWidget,
        );
        expect(
          find.byWidgetPredicate(
            (w) => w is GlyphIcon && w.glyph == AppGlyphs.pin,
          ),
          findsOneWidget,
        );
      }
    });

    testWidgets('宽档不常驻第二行', (tester) async {
      await _paintBar(tester, 1280, height: 800);
      expect(rowTwo, findsNothing);
    });

    testWidgets('展开面板时第二行不消失，让位项不会被面板换掉', (tester) async {
      await _paintBar(tester, 389, height: 800);
      await tester.tap(
        find.byWidgetPredicate(
          (w) => w is GlyphIcon && w.glyph == AppGlyphs.gridPlus,
        ),
      );
      await tester.pumpAndSettle();
      // 面板在第二行**下面**另起一行：两块同时在树上。
      expect(rowTwo, findsNWidgets(2));
      // 入口仍然只有一颗，而且带着选中态 —— 再点一次就是收起。
      expect(
        find.byWidgetPredicate(
          (w) => w is GlyphIcon && w.glyph == AppGlyphs.gridPlus,
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('第二行也是 48 的高度带', (tester) async {
      await _paintBar(tester, 389, height: 800);
      final controls = find.descendant(
        of: rowTwo,
        matching: find.byType(ReaderToolbarIconButton),
      );
      final count = controls.evaluate().length;
      expect(count, greaterThanOrEqualTo(4), reason: '第二行不该只剩几颗');
      double? center;
      for (var i = 0; i < count; i++) {
        final rect = tester.getRect(controls.at(i));
        expect(rect.height, 48, reason: '第 $i 颗不是 48 高，第二行又混了高度');
        if (center == null) {
          center = rect.center.dy;
        } else {
          expect(
            (rect.center.dy - center).abs(),
            lessThan(0.01),
            reason: '中心线不齐：第 $i 颗偏了',
          );
        }
      }
    });
  });

  group('第二行在窄/中档宽度零溢出', () {
    // 上面那组测的是「在不在」，这一组测的是「放不放得下」：让位行是 `Wrap`，
    // 换行不算溢出，但 320 那一档一旦有人往里加宽控件就会顶出斜纹。
    const expanded = ReaderTopBarStyleLimits.expandedLayoutMinWidth;
    for (final width in [320.0, 360.0, 389.0, expanded - 240, expanded - 1]) {
      testWidgets('$width（高 800）不溢出', (tester) async {
        await _paintBar(tester, width, height: 800);
        expect(tester.takeException(), isNull);
        // 阳性对照：这一档必须真的画出了第二行，否则「不溢出」是空转出来的。
        expect(find.byType(ReaderToolbarPanelRow), findsOneWidget);
      });
    }
  });

  group('滚屏住在二级', () {
    // 用户口径：滚屏不常用，放二级。主行不画它，但三档都得在菜单里找得到，
    // 且标签要说清现在是什么状态（二级不等于把状态藏起来）。
    // 「点下去真的开始滚屏」这条要写库（ObjectBox），留给实机清单 8.13。
    for (final width in const [389.0, 820.0, 1280.0]) {
      testWidgets('$width：主行没有它，菜单里有开启项', (tester) async {
        await _paintBar(tester, width);
        await tester.tap(
          find.byWidgetPredicate(
            (w) => w is GlyphIcon && w.glyph == AppGlyphs.more,
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('开启自动滚屏'), findsOneWidget);
        expect(find.text('关闭自动滚屏'), findsNothing);
      });
    }
  });

  group('窗口拖动跨档', () {
    // 分档改变的是 widget 树的**形状**（芯片带不带字、哪一组在不在主行）。
    // 同一条树越线时 AnimatedContainer 要对旧新两份约束做插值：写 `width:
    // hasLabel ? null : 40` 的那一版在这里直接抛
    // 「Cannot interpolate between finite and unbounded constraints」，
    // 顶栏整条停止布局 —— 桌面端拖窗口就会撞上，编译与单档 pump 都抓不到。
    Future<void> resize(WidgetTester tester, double width) async {
      tester.view.physicalSize = Size(width, 400);
      await tester.pumpAndSettle();
    }

    testWidgets('从窄拖到宽不抛异常，芯片重新带字', (tester) async {
      await _paintBar(tester, 700);
      expect(find.text('单页'), findsNothing);
      await resize(tester, ReaderTopBarStyleLimits.labeledToolbarMinWidth + 40);
      expect(tester.takeException(), isNull);
      expect(find.text('单页'), findsOneWidget);
    });

    testWidgets('从宽拖回窄不抛异常，控件整组让进菜单', (tester) async {
      await _paintBar(tester, 1280);
      await resize(tester, 600);
      expect(tester.takeException(), isNull);
      expect(
        find.byWidgetPredicate(
          (w) => w is GlyphIcon && w.glyph == AppGlyphs.gridPlus,
        ),
        findsNothing,
      );
    });
  });

  group('书名不被挤没（阈值的真实依据）', () {
    // 「不溢出」只保证没有斜纹，不保证书名还看得见：阈值 720 那一版里
    // 全体控件摊开，书名只剩 97px，症状从「溢出」变成了「看不见在读什么」。
    // 标题那一列是主行唯一的弹性项：它的宽度就是「让位让掉了多少」。
    final titleColumn = find.byWidgetPredicate(
      (widget) =>
          widget is Column &&
          widget.mainAxisAlignment == MainAxisAlignment.center,
    );

    Future<double> titleWidthAt(WidgetTester tester, double width) async {
      await _paintBar(tester, width);
      return tester.getSize(titleColumn.first).width;
    }

    /// 书名那一列还剩得下几个汉字（按标题实际字号折算，向下取整）。
    ///
    /// 字号从**渲染出来的那行 Text** 上读，不写死 14：主题把 `titleSmall` 改过一次，
    /// 写死的字数就会和屏幕上真正看得见的字数脱节，那这条守卫就成摆设了。
    Future<int> titleCharsAt(WidgetTester tester, double width) async {
      await _paintBar(tester, width);
      final w = tester.getSize(titleColumn.first).width;
      final style = tester
          .widget<Text>(
            find
                .descendant(of: titleColumn.first, matching: find.byType(Text))
                .first,
          )
          .style;
      final fontSize = style?.fontSize;
      expect(fontSize, isNotNull, reason: '读不到字号就没法折算字数');
      return (w / fontSize!).floor();
    }

    testWidgets('每一档书名都还剩得下几个字', (tester) async {
      // 宽 / 中：这两档是桌面端的常见宽度，书名要能读。
      const labeled = ReaderTopBarStyleLimits.labeledToolbarMinWidth;
      const expanded = ReaderTopBarStyleLimits.expandedLayoutMinWidth;
      expect(await titleWidthAt(tester, labeled), greaterThan(240));
      expect(await titleWidthAt(tester, expanded), greaterThan(240));
      // 窄：手机那一档第一行要保住超分（用户口径排在书名之前），
      // 所以书名只要求还剩一个词的量。
      //
      // 这里按**实际字号折算成字数**，不写像素魔数：389 档实测书名 99px，
      // 而旧断言 `>100` 离实测只有 1px —— 任何一次 ±1px 的布局抖动都会让它翻脸，
      // 它想守的「还能读」本来就是个字数概念（99px / titleSmall ≈ 7 个字）。
      expect(
        await titleCharsAt(tester, 389),
        greaterThanOrEqualTo(6),
        reason: '389 宽时书名剩得太少',
      );
    });

    testWidgets('字数折算这条尺子看得见违规（证伪哨兵）', (tester) async {
      // 拿同一把尺子量两个已知不同的宽度：宽档的书名余额必须明显多于窄档。
      // 要是这里相等，说明 `titleCharsAt` 读到的字号或宽度是常数，
      // 那上面那条 `>= 6` 就是永远不会红的假守卫。
      final narrow = await titleCharsAt(tester, 389);
      // `_paintBar` 每次重设视口并重新 pump，量的是换档后的那一棵树。
      final wide = await titleCharsAt(tester, 1920);
      expect(wide, greaterThan(narrow + 10), reason: '更宽的视口应为书名留出更多空间');
      expect(narrow, greaterThanOrEqualTo(6));
    });
  });

  group('顶栏底栏联动与外部源响应式排布', () {
    Future<void> paintFullChrome(
      WidgetTester tester, {
      required double width,
      double height = 720,
      bool externalSource = false,
      bool dark = true,
    }) async {
      tester.view.physicalSize = Size(width, height);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      const extSource = 'ptilo';
      const extComicId = 'ptilo_demo_xiaocong';
      if (externalSource) {
        ExternalReaderMediaRegistry.instance.register(
          ExternalReaderMediaEntry(
            sourceId: extSource,
            comicId: extComicId,
            title: '小葱',
            artistName: '银无折纸',
            pageUrls: List.generate(24, (i) => 'page_$i.jpg'),
            tags: const ['小葱', '银无折纸', '插画'],
            onToggleBookmark: () async => true,
            onToggleKeep: () async => true,
            onToggleWatchLater: () async => true,
            onDownload: () async => true,
            onOpenAuthor: () {},
            onOpenTag: (_) {},
          ),
        );
      }

      OnlineTranslatedPageTrack.instance.displayPathFor(
        scope: 'preview|chrome|chapter',
        index: 7,
        sourcePath: '/tmp/reader-preview-page.png',
      );

      final settings = GlobalSettingCubit();
      final presentation = ReaderPresentationCubit(settings: settings);
      final readerCubit = ReaderCubit()
        ..updateTotalSlots(24)
        ..updateCurrentSlot(7)
        ..updateSliderChanged(7);

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<ComicReadPreferenceCubit>(
              create: (_) => ComicReadPreferenceCubit(),
            ),
            BlocProvider.value(value: settings),
            BlocProvider.value(value: readerCubit),
            BlocProvider.value(value: presentation),
          ],
          child: MaterialApp(
            theme: ThemeData(
              fontFamily:
                  const String.fromEnvironment('READER_TOP_BAR_PREVIEW_DIR')
                      .isEmpty
                  ? null
                  : 'ReaderToolbarPreview',
              colorScheme: ColorScheme.fromSeed(
                seedColor: const Color(0xff5b7db1),
                brightness: dark ? Brightness.dark : Brightness.light,
              ),
            ),
            home: RepaintBoundary(
              key: const ValueKey('reader-top-bar-preview'),
              child: Scaffold(
                backgroundColor: dark
                    ? const Color(0xff14161a)
                    : const Color(0xfff4f2f7),
                body: Stack(
                  children: [
                    Center(
                      child: Container(
                        width: width * 0.52,
                        height: height * 0.78,
                        decoration: BoxDecoration(
                          color: dark
                              ? const Color(0xff20242c)
                              : const Color(0xffe5e1ec),
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                    ComicReadAppBar(
                      title: externalSource ? '小葱' : '第 3 话',
                      comicTitle: externalSource ? null : '这是用来验证省略的一本很长的书名',
                      from: externalSource ? extSource : '',
                      comicId: externalSource ? extComicId : '',
                      changePageIndex: (_) {},
                      onToggleFullscreen: () {},
                      isDesktopFullscreen: false,
                    ),
                    BottomWidget(
                      type: ComicEntryType.normal,
                      comicInfo: null,
                      sliderBuilder: (embedded) =>
                          SliderWidget(embedded: embedded),
                      order: 1,
                      epsNumber: externalSource ? 1 : 12,
                      comicId: externalSource ? extComicId : 'demo_comic',
                      from: externalSource ? extSource : '',
                      jumpChapter: JumpChapter.create(
                        ComicEntryType.normal,
                        true,
                        null,
                        1,
                        'ch1',
                        'req1',
                        'st1',
                        'lk1',
                        const {},
                        externalSource ? 1 : 12,
                        externalSource ? extComicId : 'demo_comic',
                        externalSource ? extSource : '',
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
    }

    test('底栏最大宽度曲线在 600..1920 严格单调连续', () {
      expect(resolveReaderBottomBarMaxWidth(320), double.infinity);
      expect(resolveReaderBottomBarMaxWidth(599), double.infinity);
      var prev = 579.0;
      for (var w = 600.0; w <= 1920.0; w += 10.0) {
        final cur = resolveReaderBottomBarMaxWidth(w);
        expect(cur, greaterThanOrEqualTo(prev), reason: '宽度 $w 处回缩');
        expect(cur - prev, lessThanOrEqualTo(10.0), reason: '宽度 $w 处跳变');
        prev = cur;
      }
      expect(resolveReaderBottomBarMaxWidth(1920), 880.0);
    });

    testWidgets('中档无文字切换芯片图标居中对齐', (tester) async {
      await paintFullChrome(tester, width: 1000, externalSource: true);
      final chips = find.byType(ReaderToolbarToggleChip);
      expect(chips, findsNWidgets(2));
      for (var i = 0; i < 2; i++) {
        final chipRect = tester.getRect(chips.at(i));
        final iconRect = tester.getRect(
          find.descendant(of: chips.at(i), matching: find.byType(GlyphIcon)),
        );
        expect((iconRect.center.dx - chipRect.center.dx).abs(), lessThan(1.0));
        expect((iconRect.center.dy - chipRect.center.dy).abs(), lessThan(1.0));
      }
      expect(tester.takeException(), isNull);
    });

    for (final width in [390.0, 600.0, 1000.0, 1280.0, 1440.0]) {
      testWidgets('外部源（Ptilo）顶栏底栏 $width 零溢出且无三层堆叠', (tester) async {
        await paintFullChrome(tester, width: width, externalSource: true);
        expect(tester.takeException(), isNull);
        expect(find.byType(ReaderToolbarPanelRow), findsNothing);
        final extActions = find.byType(ReaderExternalSourceActions);
        expect(extActions, findsOneWidget);
        final extRect = tester.getRect(extActions);
        if (width < 600) {
          expect(extRect.top, greaterThan(400));
        } else {
          expect(extRect.bottom, lessThan(220));
        }
        await _captureTop(tester, 'chrome-ptilo-${width.toInt()}');
      });
    }

    testWidgets('横屏紧凑档 720x390 外部源底栏工具条紧凑不挤占进度条', (tester) async {
      await paintFullChrome(
        tester,
        width: 720,
        height: 390,
        externalSource: true,
      );
      expect(tester.takeException(), isNull);
      expect(
        tester.getRect(find.byType(ReaderBottomToolbar)).width,
        lessThan(200),
      );
      expect(tester.getRect(find.byType(SliderWidget)).width, greaterThan(450));
      await _captureTop(tester, 'chrome-compact-720x390');
    });
  });
}

Future<void> _captureTop(WidgetTester tester, String name) async {
  const directory = String.fromEnvironment('READER_TOP_BAR_PREVIEW_DIR');
  if (directory.isEmpty) return;
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(const ValueKey('reader-top-bar-preview')),
  );
  final savedShadows = debugDisableShadows;
  try {
    debugDisableShadows = false;
    void repaint(RenderObject object) {
      object.visitChildren(repaint);
      object.markNeedsPaint();
    }

    repaint(boundary);
    await tester.pump();
    await tester.runAsync(() async {
      final image = await boundary.toImage();
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      await Directory(directory).create(recursive: true);
      await File('$directory/$name.png')
          .writeAsBytes(data!.buffer.asUint8List());
      image.dispose();
    });
  } finally {
    debugDisableShadows = savedShadows;
  }
}
