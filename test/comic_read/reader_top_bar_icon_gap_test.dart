// 测量实际渲染矩形。连接段之间为 2，独立控件间为 4，版式组与增强组间为 12。
// 无 presenter 时两种译文入口的槽和附带间距都应归零。

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zephyr/icons/icons.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/cubit/comic_read_preference_cubit.dart';
import 'package:zephyr/page/comic_read/cubit/reader_cubit.dart';
import 'package:zephyr/page/comic_read/cubit/reader_presentation_cubit.dart';
import 'package:zephyr/page/comic_read/widgets/chrome/app_bar.dart';
import 'package:zephyr/page/comic_read/widgets/chrome/top/reader_online_translated_page_chip.dart';
import 'package:venire_design_system/venire_design_system.dart'
    show ConnectedButtonGroup, VenireSwipeToggleCapsule;
import 'package:zephyr/page/comic_read/widgets/chrome/top/reader_translated_page_chip.dart';
import 'package:zephyr/page/comic_read/widgets/chrome/top/reader_toolbar_shell.dart';

Future<void> _paintBar(
  WidgetTester tester,
  double width, {
  bool withFullscreen = true,
  double height = 400,
}) async {
  // 改**视口**而不是塞 SizedBox：默认画布 800×600 会把 1280 夹回 800，
  // 宽档与中档就成了同一档。
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final settings = GlobalSettingCubit();
  final presentation = ReaderPresentationCubit(settings: settings);
  await tester.pumpWidget(
    MultiBlocProvider(
      providers: [
        BlocProvider<ComicReadPreferenceCubit>(
          create: (_) => ComicReadPreferenceCubit(),
        ),
        BlocProvider.value(value: settings),
        BlocProvider(create: (_) => ReaderCubit()),
        BlocProvider.value(value: presentation),
      ],
      child: MaterialApp(
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xff98616f)),
        ),
        home: Scaffold(
          body: Stack(
            children: [
              ComicReadAppBar(
                title: '第 3 话',
                changePageIndex: (_) {},
                onToggleFullscreen: withFullscreen ? () {} : null,
                isDesktopFullscreen: withFullscreen,
              ),
            ],
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Finder _pinButton() => find.ancestor(
  of: find.byWidgetPredicate((w) => w is GlyphIcon && w.glyph == AppGlyphs.pin),
  matching: find.byType(MergeSemantics),
);

/// 连接段以 MergeSemantics 包住完整点击区域，图标本身不包含水平内边距。
List<Rect> _runRects(WidgetTester tester, Finder group) {
  final connected = find.descendant(
    of: group,
    matching: find.byType(ConnectedButtonGroup),
  );
  final segments = find.descendant(
    of: connected,
    matching: find.byType(MergeSemantics),
  );
  final standalone = find.descendant(
    of: group,
    matching: find.byWidgetPredicate(
      (w) => w is VenireSwipeToggleCapsule || w is ReaderToolbarIconButton,
    ),
  );
  final rects = <Rect>[
    for (final finder in [segments, standalone])
      for (var i = 0; i < finder.evaluate().length; i++)
        tester.getRect(finder.at(i)),
  ];
  rects.sort((a, b) => a.left.compareTo(b.left));
  return rects;
}

/// 钉住所在的那一条图标带（一个 [ReaderToolbarGroup]）。
Finder _runGroup(Finder pin) {
  final group = find.ancestor(
    of: pin,
    matching: find.byType(ReaderToolbarGroup),
  );
  expect(group, findsOneWidget, reason: '钉住不该同时住在两条带里');
  return group;
}

/// 相邻两颗之间的横向空档。
List<double> _gapsBetween(List<Rect> rects) => [
  for (var i = 1; i < rects.length; i++) rects[i].left - rects[i - 1].right,
];

void main() {
  setUpAll(() => SharedPreferences.setMockInitialValues({}));

  group('宽档主行末尾的图标带', () {
    final pin = _pinButton();

    testWidgets('超分与窗口组间距为 4，窗口组内为 2', (tester) async {
      await _paintBar(tester, 1440);
      final group = _runGroup(pin);
      final rects = _runRects(tester, group);
      // 无本地呈现器和在线章节时，只显示超分、全屏、钉住、更多、设置。
      expect(rects, hasLength(5));
      // 两个翻译入口均应保留空槽，隐藏时不能额外占用间距。
      for (final chipType in [
        ReaderTranslatedPageChip,
        ReaderOnlineTranslatedPageChip,
      ]) {
        final slot = find.ancestor(
          of: find.byType(chipType),
          matching: find.byType(ReaderToolbarOptionalSlot),
        );
        expect(slot, findsOneWidget, reason: '$chipType 没被槽包住');
        expect(
          tester.getSize(slot),
          Size.zero,
          reason: '$chipType 这个配置下本该不画，尺就量不到「隐藏件不占位」',
        );
      }
      expect(_gapsBetween(rects), [4, 2, 4, 4]);
    });

    testWidgets('钉住与全屏两个连接段间距为 2', (tester) async {
      await _paintBar(tester, 1440);
      final group = _runGroup(pin);
      final rects = _runRects(tester, group);
      final pinRect = tester.getRect(pin);
      final left = rects.lastWhere((r) => r.right <= pinRect.left + 0.01);
      expect(
        pinRect.left - left.right,
        closeTo(2, 0.01),
        reason: '钉住与左边那颗之间又出现了组间距/隐藏件的占位',
      );
    });

    testWidgets('没有全屏那颗时，钉住紧跟在芯片后面（仍差 4）', (tester) async {
      await _paintBar(tester, 1440, withFullscreen: false);
      final group = _runGroup(pin);
      final rects = _runRects(tester, group);
      expect(pin, findsOneWidget);
      expect(rects, hasLength(4));
      expect(rects[1], tester.getRect(pin));
      for (final gap in _gapsBetween(rects)) {
        expect(gap, closeTo(ReaderToolbarMetrics.gapWithinGroup, 0.01));
      }
    });

    testWidgets('同一把尺量得出组间的 12（阳性对照）', (tester) async {
      await _paintBar(tester, 1440);
      final group = _runGroup(pin);
      // 版式组与图标带之间是**组间**的 12：尺只会读 4 的话，这条应该红。
      final layoutGroup = find
          .ancestor(
            of: find.text('单页'),
            matching: find.byType(ReaderToolbarGroup),
          )
          .first;
      final gap =
          tester.getRect(group).left - tester.getRect(layoutGroup).right;
      expect(
        gap,
        closeTo(ReaderToolbarMetrics.gapBetweenGroups, 0.01),
        reason: '量错了对象，或组间那一条被一起吃掉了',
      );
    });
  });

  group('让位行（中/窄档第二行）', () {
    testWidgets('视图与窗口两组之间差 4，各组内差 2', (tester) async {
      await _paintBar(tester, 389, height: 800);
      final row = find.byType(ReaderToolbarPanelRow);
      expect(row, findsOneWidget);
      final rects = _runRects(tester, row);
      expect(rects, hasLength(5));
      expect(_gapsBetween(rects), [2, 2, 4, 2]);
    });
  });
}
