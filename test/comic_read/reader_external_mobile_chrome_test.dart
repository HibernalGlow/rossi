import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' as mui;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/cubit/comic_read_preference_cubit.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/icons/icons.dart';
import 'package:zephyr/page/comic_read/cubit/reader_cubit.dart';
import 'package:zephyr/page/comic_read/cubit/reader_presentation_cubit.dart';
import 'package:zephyr/page/comic_read/method/jump_chapter.dart';
import 'package:zephyr/page/comic_read/widgets/chrome/app_bar.dart';
import 'package:zephyr/page/comic_read/widgets/chrome/bottom.dart';
import 'package:zephyr/page/comic_read/widgets/chrome/reader_bottom_toolbar.dart';
import 'package:zephyr/page/comic_read/widgets/chrome/top/reader_external_source_actions.dart';
import 'package:zephyr/page/comic_read/widgets/chrome/top/reader_toolbar_shell.dart';
import 'package:zephyr/service/notify/notify_gateway.dart';
import 'package:zephyr/service/reader/external_reader_media.dart';
import 'package:zephyr/type/enum.dart';

class _NoChapterJump implements JumpChapter {
  @override
  bool get havePrev => false;

  @override
  bool get haveNext => false;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<void> _pumpExternalReaderChrome(
  WidgetTester tester, {
  required double width,
  required double height,
  String sourceId = 'pixiv',
  String comicId = 'ptilo-mobile-test-1',
  int totalSlots = 4,
  Future<bool> Function()? webDownload,
}) async {
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  var bookmarked = false;
  var kept = false;
  var watchLater = false;
  ExternalReaderMediaRegistry.instance.register(
    webDownload == null
        ? ExternalReaderMediaEntry(
            sourceId: sourceId,
            comicId: comicId,
            title: '原作ニヤニヤ教授とエプロン姿の生徒',
            artistName: '厨級',
            tags: const ['tag1', 'tag2'],
            pageUrls: List.generate(
              totalSlots,
              (i) => 'https://example.invalid/p$i.jpg',
            ),
            onToggleBookmark: () async {
              bookmarked = !bookmarked;
              return bookmarked;
            },
            onToggleKeep: () async {
              kept = !kept;
              return kept;
            },
            onToggleWatchLater: () async {
              watchLater = !watchLater;
              return watchLater;
            },
            onDownload: () async => true,
            onOpenAuthor: () {},
            onOpenTag: (_) {},
          )
        : ExternalReaderMediaEntry(
            sourceId: sourceId,
            comicId: comicId,
            title: 'Gallery',
            pageUrls: const [
              'https://example.test/01.jpg',
              'https://example.test/clip.mp4',
            ],
            videoUrls: const {'https://example.test/clip.mp4'},
            onDownload: webDownload,
          ),
  );

  final settings = GlobalSettingCubit();
  final presentation = ReaderPresentationCubit(settings: settings);
  final reader = ReaderCubit()
    ..updateMenuVisible(visible: true)
    ..updateTotalSlots(totalSlots);

  await tester.pumpWidget(
    MultiBlocProvider(
      providers: [
        BlocProvider<ComicReadPreferenceCubit>(
          create: (_) => ComicReadPreferenceCubit(),
        ),
        BlocProvider.value(value: settings),
        BlocProvider.value(value: reader),
        BlocProvider.value(value: presentation),
      ],
      child: MaterialApp(
        localizationsDelegates: const [mui.DefaultMaterialLocalizations.delegate],
        theme: ThemeData(
          useMaterial3: true,
          colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xff98616f)),
        ),
        builder: (context, child) =>
            mui.Theme(data: mui.ThemeData(useMaterial3: true), child: child!),
        home: Scaffold(
          body: Stack(
            children: [
              ComicReadAppBar(
                title: '原作ニヤニヤ教授とエプロン姿の生徒',
                changePageIndex: (_) {},
                onToggleFullscreen: () {},
                from: sourceId,
                comicId: comicId,
              ),
              BottomWidget(
                type: ComicEntryType.normal,
                comicInfo: null,
                sliderBuilder: (_) => const Expanded(
                  child: SizedBox(
                    key: ValueKey('reader-page-slider'),
                    height: 46,
                  ),
                ),
                order: 1,
                epsNumber: 1,
                comicId: comicId,
                from: sourceId,
                jumpChapter: _NoChapterJump(),
              ),
            ],
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() {
    SharedPreferences.setMockInitialValues({});
  });

  for (final width in [1280.0, 389.0]) {
    testWidgets('网页媒体在 ${width}px 只显示一次边看边下载，失败后可重试', (tester) async {
      final notifications = <NotifyEvent>[];
      NotifyGateway.instance.attach(notifications.add);
      addTearDown(NotifyGateway.instance.detach);
      final first = Completer<bool>();
      var requests = 0;
      await _pumpExternalReaderChrome(
        tester,
        width: width,
        height: 800,
        sourceId: 'webpage',
        comicId: 'browser-$width',
        totalSlots: 2,
        webDownload: () => ++requests == 1 ? first.future : Future.value(true),
      );
      final button = find.byKey(const ValueKey('reader_external_download_btn'));
      expect(button, findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(width >= 600 ? ComicReadAppBar : BottomWidget),
          matching: button,
        ),
        findsOneWidget,
      );
      expect(find.byTooltip(t.reader.readWhileDownloading), findsOneWidget);
      await tester.tap(button);
      await tester.pump();
      await tester.tap(button);
      await tester.pump();
      expect(requests, 1);
      first.complete(false);
      await tester.pumpAndSettle();
      expect(notifications.last.message, t.error.downloadFailed);
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(requests, 2);
      expect(notifications.last.message, t.download.notificationCompleteTitle);
      expect(tester.takeException(), isNull);
    });
  }

  group('Ptilo 外部源阅读器移动端顶栏与底栏优化', () {
    testWidgets('移动端 389×800：顶栏收起二级行与外部动作岛，外部动作下沉至底栏', (tester) async {
      await _pumpExternalReaderChrome(tester, width: 389, height: 800);
      expect(tester.takeException(), isNull);

      // 顶栏不再叠出第 4 行的二级工具栏。
      expect(find.byType(ReaderToolbarPanelRow), findsNothing);

      // 外部源动作（收藏/Keep/画师）仅出现在底栏，不重复出现在顶栏。
      final topBar = find.byType(ComicReadAppBar);
      final bottomBar = find.byType(BottomWidget);
      expect(
        find.descendant(
          of: topBar,
          matching: find.byType(ReaderExternalSourceActions),
        ),
        findsNothing,
      );
      final externalActions = find.descendant(
        of: bottomBar,
        matching: find.byType(ReaderExternalSourceActions),
      );
      final rossiToolbar = find.descendant(
        of: bottomBar,
        matching: find.byType(ReaderBottomToolbar),
      );
      expect(externalActions, findsOneWidget);
      expect(rossiToolbar, findsOneWidget);

      // Ptilo 外部源动作岛与 Rossi 工具岛彻底分离，不再混在同一个底栏胶囊内。
      expect(
        find.descendant(
          of: rossiToolbar,
          matching: find.byType(ReaderExternalSourceActions),
        ),
        findsNothing,
      );

      // 移动端 389px 宽下自动拆成两行：Ptilo 动作岛在上，Rossi 工具岛在下，且完全不越界截断。
      final actionsRect = tester.getRect(externalActions);
      final rossiRect = tester.getRect(rossiToolbar);
      expect(actionsRect.bottom, lessThanOrEqualTo(rossiRect.top));
      expect(actionsRect.right, lessThanOrEqualTo(389));
      expect(rossiRect.right, lessThanOrEqualTo(389));

      // 底栏隐藏单话外部源无意义的上下章与选章按钮。
      expect(
        find.descendant(
          of: bottomBar,
          matching: find.byWidgetPredicate(
            (w) =>
                w is GlyphIcon &&
                (w.glyph == AppGlyphs.skipPrevious ||
                    w.glyph == AppGlyphs.skipNext ||
                    w.glyph == AppGlyphs.layoutList),
          ),
        ),
        findsNothing,
      );

      // Rossi 工具岛自身保留设置、钉住与更多按钮，且「更多」按钮完整可见不截断。
      final moreBtn = find.descendant(
        of: rossiToolbar,
        matching: find.byTooltip(t.common.more),
      );
      expect(moreBtn, findsOneWidget);
      expect(tester.getRect(moreBtn).right, lessThanOrEqualTo(389));

      // 被收起的视图与窗口工具仍在顶栏「更多」菜单中可达。
      await tester.tap(
        find.descendant(
          of: topBar,
          matching: find.byWidgetPredicate(
            (w) => w is GlyphIcon && w.glyph == AppGlyphs.more,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('版式工具'), findsOneWidget);
      expect(find.text(t.reader.pinTopBar), findsOneWidget);
    });

    testWidgets('极窄手机 320×640：顶栏与底栏拆行零溢出', (tester) async {
      await _pumpExternalReaderChrome(tester, width: 320, height: 640);
      expect(tester.takeException(), isNull);
      expect(
        find.byKey(const ValueKey('reader_external_bookmark_btn')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('reader_external_tags_btn')),
        findsOneWidget,
      );
      final bottomBar = find.byType(BottomWidget);
      final externalRect = tester.getRect(
        find.descendant(
          of: bottomBar,
          matching: find.byType(ReaderExternalSourceActions),
        ),
      );
      final rossiRect = tester.getRect(
        find.descendant(
          of: bottomBar,
          matching: find.byType(ReaderBottomToolbar),
        ),
      );
      expect(externalRect.bottom, lessThanOrEqualTo(rossiRect.top));
      expect(rossiRect.right, lessThanOrEqualTo(320));
    });

    testWidgets('宽屏 1280×800：外部动作留在顶栏，底栏仍隐藏无效章节按钮', (tester) async {
      await _pumpExternalReaderChrome(tester, width: 1280, height: 800);
      expect(tester.takeException(), isNull);

      final topBar = find.byType(ComicReadAppBar);
      final bottomBar = find.byType(BottomWidget);
      expect(
        find.descendant(
          of: topBar,
          matching: find.byType(ReaderExternalSourceActions),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: bottomBar,
          matching: find.byType(ReaderExternalSourceActions),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: bottomBar,
          matching: find.byWidgetPredicate(
            (w) =>
                w is GlyphIcon &&
                (w.glyph == AppGlyphs.skipPrevious ||
                    w.glyph == AppGlyphs.skipNext ||
                    w.glyph == AppGlyphs.layoutList),
          ),
        ),
        findsNothing,
      );
    });
  });
}
