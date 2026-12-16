import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/page/comic_info/json/normal/normal_comic_all_info.dart';
import 'package:zephyr/page/comic_info/method/get_plugin_detail.dart';
import 'package:zephyr/page/comic_read/cubit/reader_seamless_cubit.dart';
import 'package:zephyr/page/comic_read/json/common_ep_info_json/common_ep_info_json.dart';
import 'package:zephyr/page/comic_read/model/normal_comic_ep_info.dart';
import 'package:zephyr/page/comic_read/model/seamless_transition_state.dart';
import 'package:zephyr/page/comic_read/widgets/modes/read_mode_utils.dart';
import 'package:zephyr/page/comic_read/widgets/transition/chapter_transition_card.dart';
import 'package:zephyr/type/enum.dart';
import 'package:venire_design_system/venire_design_system.dart';

Doc _doc(int index) => Doc(
  originalName: 'p$index.jpg',
  path: '/p$index.jpg',
  fileServer: 'https://example.com',
  id: 'id_$index',
);

PluginComicDetailSource _buildMultiChapterComicInfo() {
  return const PluginComicDetailSource(
    from: 'test',
    normalInfo: NormalComicAllInfo(
      comicInfo: ComicInfo(
        id: 'c1',
        title: '测试漫画',
        titleMeta: [],
        description: '',
        cover: ComicImage(id: 'cover', url: 'url', name: 'cover'),
        metadata: [],
      ),
      eps: [
        Ep(id: 'ep1', name: '第 1 话', order: 1),
        Ep(id: 'ep2', name: '第 2 话', order: 2),
        Ep(id: 'ep3', name: '第 3 话', order: 3),
      ],
      recommend: [],
    ),
    raw: <String, dynamic>{},
  );
}

NormalComicEpInfo _epInfo({
  required String id,
  required String name,
  required int pageCount,
}) {
  final docs = List<Doc>.generate(pageCount, _doc);
  return NormalComicEpInfo(
    length: pageCount,
    epId: id,
    epName: name,
    epPages: pageCount.toString(),
    docs: docs,
  );
}

void main() {
  setUpAll(() async {
    await LocaleSettings.setLocale(AppLocale.zhCn);
  });

  group('showChapterTransitionCard 设置项', () {
    test('默认开启且 JSON 往返正确', () {
      const defaults = ReadSettingState();
      expect(defaults.showChapterTransitionCard, isTrue);

      const disabled = ReadSettingState(showChapterTransitionCard: false);
      final restored = ReadSettingState.fromJson(disabled.toJson());
      expect(restored.showChapterTransitionCard, isFalse);
    });

    test('旧 JSON 缺少字段时默认开启', () {
      final json = const ReadSettingState().toJson()
        ..remove('showChapterTransitionCard');
      final restored = ReadSettingState.fromJson(json);
      expect(restored.showChapterTransitionCard, isTrue);
    });
  });

  group('无衔接卡片时的双页分槽', () {
    test('相邻章节图片不跨章混配，奇数末页独立成槽', () {
      final entries = [
        ReadModeEntry.image(
          doc: _doc(0),
          chapterId: 'ep1',
          chapterOrder: 1,
          chapterTitle: '第 1 话',
          chapterPageIndex: 0,
        ),
        ReadModeEntry.image(
          doc: _doc(1),
          chapterId: 'ep1',
          chapterOrder: 1,
          chapterTitle: '第 1 话',
          chapterPageIndex: 1,
        ),
        ReadModeEntry.image(
          doc: _doc(2),
          chapterId: 'ep1',
          chapterOrder: 1,
          chapterTitle: '第 1 话',
          chapterPageIndex: 2,
        ),
        ReadModeEntry.image(
          doc: _doc(0),
          chapterId: 'ep2',
          chapterOrder: 2,
          chapterTitle: '第 2 话',
          chapterPageIndex: 0,
        ),
        ReadModeEntry.image(
          doc: _doc(1),
          chapterId: 'ep2',
          chapterOrder: 2,
          chapterTitle: '第 2 话',
          chapterPageIndex: 1,
        ),
      ];

      final slots = buildReadModeDoublePageSlots(entries);
      expect(slots.length, 3);
      expect(slots[0].left?.entry.chapterOrder, 1);
      expect(slots[0].right?.entry.chapterOrder, 1);
      expect(slots[1].left?.entry.chapterOrder, 1);
      expect(slots[1].right, isNull);
      expect(slots[2].left?.entry.chapterOrder, 2);
      expect(slots[2].right?.entry.chapterOrder, 2);
    });

    test('单页章节后接新章时首页留白仍按章重置', () {
      final entries = [
        ReadModeEntry.image(
          doc: _doc(0),
          chapterId: 'ep1',
          chapterOrder: 1,
          chapterTitle: '第 1 话',
          chapterPageIndex: 0,
        ),
        ReadModeEntry.image(
          doc: _doc(0),
          chapterId: 'ep2',
          chapterOrder: 2,
          chapterTitle: '第 2 话',
          chapterPageIndex: 0,
        ),
        ReadModeEntry.image(
          doc: _doc(1),
          chapterId: 'ep2',
          chapterOrder: 2,
          chapterTitle: '第 2 话',
          chapterPageIndex: 1,
        ),
      ];

      final slots = buildReadModeDoublePageSlots(
        entries,
        insertLeadingBlank: true,
      );
      expect(slots.length, 3);
      expect(slots[0].left, isNull);
      expect(slots[0].right?.entry.chapterOrder, 1);
      expect(slots[1].left, isNull);
      expect(slots[1].right?.entry.chapterOrder, 2);
      expect(slots[2].left?.entry.chapterOrder, 2);
      expect(slots[2].right, isNull);
    });
  });

  group('ReaderSeamlessCubit 衔接卡片开关', () {
    test('关闭开关时条目与默认/历史起始槽位不含衔接卡片', () {
      final cubit = ReaderSeamlessCubit(
        comicId: 'c1',
        from: 'test',
        type: ComicEntryType.normal,
        comicInfo: _buildMultiChapterComicInfo(),
        initialOrder: 2,
      );
      addTearDown(cubit.close);

      const settingOff = ReadSettingState(showChapterTransitionCard: false);
      const settingOn = ReadSettingState(showChapterTransitionCard: true);

      cubit.bootstrap(
        _epInfo(id: 'ep2', name: '第 2 话', pageCount: 3),
        2,
        settingOff,
      );

      final entriesOff = cubit.buildColumnEntries(settingOff);
      expect(entriesOff.length, 3);
      expect(
        entriesOff.every((e) => e.type == ReadModeEntryType.image),
        isTrue,
      );
      expect(cubit.resolveTotalSlots(settingOff), 3);
      expect(cubit.resolveEntryDefaultGlobalSlot(settingOff), 0);
      expect(cubit.resolveHistoryGlobalSlot(1, settingOff), 1);
      expect(cubit.isTransitionSlot(0, settingOff), isFalse);
      expect(cubit.currentChapterStartSlot, 0);
      expect(cubit.currentChapterSlotCount, 3);

      // 切回开启时重算章节起始槽位
      final newStart = cubit.syncCurrentChapterContext(settingOn);
      expect(newStart, 1);
      expect(cubit.currentChapterStartSlot, 1);
      expect(cubit.resolveTotalSlots(settingOn), 5);
      expect(cubit.isTransitionSlot(0, settingOn), isTrue);
      expect(cubit.isTransitionSlot(4, settingOn), isTrue);
    });
  });

  group('ChapterTransitionCard 外观与交互', () {
    Widget wrapCard({
      required Brightness appBrightness,
      required Color readerBackgroundColor,
      SeamlessTransitionStatus status = SeamlessTransitionStatus.ready,
      VoidCallback? onTap,
    }) {
      return MaterialApp(
        theme: CalmTheme.build(brightness: appBrightness),
        home: Scaffold(
          backgroundColor: readerBackgroundColor,
          body: Center(
            child: ChapterTransitionCard(
              previousChapterOrder: 1,
              previousChapterTitle: '第一话',
              nextChapterOrder: 2,
              nextChapterTitle: '第二话',
              transitionStatus: status,
              backgroundColor: readerBackgroundColor,
              onTap: onTap ?? () {},
            ),
          ),
        ),
      );
    }

    Color cardBackgroundOf(WidgetTester tester) {
      final containers = tester.widgetList<Container>(find.byType(Container));
      for (final container in containers) {
        final decoration = container.decoration;
        if (decoration is BoxDecoration &&
            decoration.borderRadius == BorderRadius.circular(18) &&
            decoration.color != null) {
          return decoration.color!;
        }
      }
      fail('未找到 ChapterTransitionCard 主体容器');
    }

    testWidgets('浅色应用主题 + 灰色阅读背景时卡片适配深灰而非纯白', (tester) async {
      await tester.pumpWidget(
        wrapCard(
          appBrightness: Brightness.light,
          readerBackgroundColor: readerBackgroundGrey,
        ),
      );

      final cardColor = cardBackgroundOf(tester);
      expect(cardColor.computeLuminance(), lessThan(0.15));
      expect(cardColor, isNot(Colors.white));

      final titleWidget = tester.widget<Text>(find.text('第二话'));
      expect(titleWidget.style?.color?.computeLuminance(), greaterThan(0.7));
    });

    testWidgets('深色应用主题 + 白色阅读背景时卡片适配浅灰白而非深色块', (tester) async {
      await tester.pumpWidget(
        wrapCard(
          appBrightness: Brightness.dark,
          readerBackgroundColor: readerBackgroundWhite,
        ),
      );

      final cardColor = cardBackgroundOf(tester);
      expect(cardColor.computeLuminance(), greaterThan(0.85));

      final titleWidget = tester.widget<Text>(find.text('第二话'));
      expect(titleWidget.style?.color?.computeLuminance(), lessThan(0.15));
    });

    testWidgets('仅在可点击状态（hidden/error）响应点击', (tester) async {
      var tapCount = 0;

      await tester.pumpWidget(
        wrapCard(
          appBrightness: Brightness.light,
          readerBackgroundColor: readerBackgroundGrey,
          status: SeamlessTransitionStatus.loading,
          onTap: () => tapCount++,
        ),
      );
      await tester.tap(find.byType(ChapterTransitionCard));
      expect(tapCount, 0);

      await tester.pumpWidget(
        wrapCard(
          appBrightness: Brightness.light,
          readerBackgroundColor: readerBackgroundGrey,
          status: SeamlessTransitionStatus.ready,
          onTap: () => tapCount++,
        ),
      );
      await tester.tap(find.byType(ChapterTransitionCard));
      expect(tapCount, 0);

      await tester.pumpWidget(
        wrapCard(
          appBrightness: Brightness.light,
          readerBackgroundColor: readerBackgroundGrey,
          status: SeamlessTransitionStatus.error,
          onTap: () => tapCount++,
        ),
      );
      await tester.tap(find.byType(ChapterTransitionCard));
      expect(tapCount, 1);

      await tester.pumpWidget(
        wrapCard(
          appBrightness: Brightness.light,
          readerBackgroundColor: readerBackgroundGrey,
          status: SeamlessTransitionStatus.hidden,
          onTap: () => tapCount++,
        ),
      );
      await tester.tap(find.byType(ChapterTransitionCard));
      expect(tapCount, 2);
    });

    testWidgets('状态分割线左右严格对称居中且与阅读列宽一致', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: CalmTheme.build(brightness: Brightness.dark),
          home: Scaffold(
            backgroundColor: readerBackgroundBlack,
            body: Center(
              child: buildReadModeTransitionItem(
                entry: const ReadModeEntry.transition(
                  chapterOrder: 2,
                  chapterTitle: '第 2 话',
                  previousChapterOrder: 1,
                  previousChapterTitle: '第 1 话',
                  transitionStatus: SeamlessTransitionStatus.ready,
                ),
                backgroundColor: readerBackgroundBlack,
                onTap: () {},
                containerWidth: 800,
                contentWidth: 320,
              ),
            ),
          ),
        ),
      );

      final cardSize = tester.getSize(find.byType(ChapterTransitionCard));
      expect(cardSize.width, closeTo(320, 0.5));

      final dividers = find.byType(Divider);
      expect(dividers, findsNWidgets(2));
      final leftWidth = tester.getSize(dividers.at(0)).width;
      final rightWidth = tester.getSize(dividers.at(1)).width;
      expect(leftWidth, closeTo(rightWidth, 0.5));
      expect(leftWidth, greaterThan(20));
    });
  });
}
