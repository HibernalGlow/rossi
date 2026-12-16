import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:scrollview_observer/scrollview_observer.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/page/comic_info/json/normal/normal_comic_all_info.dart';
import 'package:zephyr/page/comic_info/method/get_plugin_detail.dart';
import 'package:zephyr/page/comic_read/cubit/image_size_cubit.dart';
import 'package:zephyr/page/comic_read/cubit/reader_seamless_cubit.dart';
import 'package:zephyr/page/comic_read/json/common_ep_info_json/common_ep_info_json.dart';
import 'package:zephyr/page/comic_read/model/normal_comic_ep_info.dart';
import 'package:zephyr/page/comic_read/widgets/layout/read_layout.dart';
import 'package:zephyr/type/enum.dart';

Doc _doc(int index) => Doc(
  originalName: 'p$index.jpg',
  path: '/p$index.jpg',
  fileServer: 'https://example.com',
  id: 'id_$index',
);

PluginComicDetailSource _buildComicInfo(int chapterCount) {
  return PluginComicDetailSource(
    from: 'test',
    normalInfo: NormalComicAllInfo(
      comicInfo: const ComicInfo(
        id: 'c1',
        title: '测试漫画',
        titleMeta: [],
        description: '',
        cover: ComicImage(id: 'cover', url: 'url', name: 'cover'),
        metadata: [],
      ),
      eps: List.generate(
        chapterCount,
        (i) => Ep(id: 'ep${i + 1}', name: '第 ${i + 1} 话', order: i + 1),
      ),
      recommend: const [],
    ),
    raw: const <String, dynamic>{},
  );
}

NormalComicEpInfo _epInfo(String id, int pageCount) => NormalComicEpInfo(
  length: pageCount,
  epId: id,
  epName: id,
  epPages: pageCount.toString(),
  docs: List<Doc>.generate(pageCount, _doc),
);

void main() {
  group('mapSlotForDoublePageToggle', () {
    test('单页切双页向下取整', () {
      expect(mapSlotForDoublePageToggle(currentSlot: 0, toDoublePage: true), 0);
      expect(mapSlotForDoublePageToggle(currentSlot: 1, toDoublePage: true), 0);
      expect(mapSlotForDoublePageToggle(currentSlot: 2, toDoublePage: true), 1);
      expect(mapSlotForDoublePageToggle(currentSlot: 3, toDoublePage: true), 1);
      expect(mapSlotForDoublePageToggle(currentSlot: 5, toDoublePage: true), 2);
    });

    test('双页切单页乘 2', () {
      expect(
        mapSlotForDoublePageToggle(currentSlot: 0, toDoublePage: false),
        0,
      );
      expect(
        mapSlotForDoublePageToggle(currentSlot: 1, toDoublePage: false),
        2,
      );
      expect(
        mapSlotForDoublePageToggle(currentSlot: 3, toDoublePage: false),
        6,
      );
    });

    test('负槽位按 0 处理', () {
      expect(
        mapSlotForDoublePageToggle(currentSlot: -1, toDoublePage: true),
        0,
      );
      expect(
        mapSlotForDoublePageToggle(currentSlot: -1, toDoublePage: false),
        0,
      );
    });
  });

  group('autoDoublePageInLandscape 持久化', () {
    test('JSON 往返保留开关值', () {
      const state = ReadSettingState(
        autoDoublePageInLandscape: true,
        doublePageMode: true,
      );
      final restored = ReadSettingState.fromJson(state.toJson());

      expect(restored.autoDoublePageInLandscape, isTrue);
      expect(restored.doublePageMode, isTrue);
    });

    test('旧 JSON 缺少字段时默认关闭', () {
      final json = const ReadSettingState().toJson()
        ..remove('autoDoublePageInLandscape');
      final restored = ReadSettingState.fromJson(json);

      expect(restored.autoDoublePageInLandscape, isFalse);
    });
  });

  group('ReaderSeamlessCubit.remapGlobalSlot', () {
    test('单章模式：单页与双页、首页留白切换均定位到同一页面条目', () {
      final cubit = ReaderSeamlessCubit(
        comicId: 'c1',
        from: 'test',
        type: ComicEntryType.normal,
        comicInfo: _buildComicInfo(1),
        initialOrder: 1,
      );
      addTearDown(cubit.close);

      const single = ReadSettingState(
        readMode: kReadModeColumn,
        doublePageMode: false,
      );
      const doubleNoBlank = ReadSettingState(
        readMode: kReadModeColumn,
        doublePageMode: true,
        doublePageLeadingBlank: false,
      );
      const doubleWithBlank = ReadSettingState(
        readMode: kReadModeRowLtr,
        doublePageMode: true,
        doublePageLeadingBlank: true,
      );

      cubit.bootstrap(_epInfo('ep1', 7), 1, single);

      // 单页第 3 页 (index=3) -> 无留白双页槽位 1 ([2, 3])
      expect(
        cubit.remapGlobalSlot(
          currentGlobalSlot: 3,
          fromSetting: single,
          toSetting: doubleNoBlank,
        ),
        1,
      );
      // 单页第 1 页 (index=1) -> 有留白双页槽位 1 ([1, 2])
      expect(
        cubit.remapGlobalSlot(
          currentGlobalSlot: 1,
          fromSetting: single,
          toSetting: doubleWithBlank,
        ),
        1,
      );
      // 有留白双页槽位 2 ([3, 4]) -> 无留白双页槽位 1 ([2, 3])
      expect(
        cubit.remapGlobalSlot(
          currentGlobalSlot: 2,
          fromSetting: doubleWithBlank,
          toSetting: doubleNoBlank,
        ),
        1,
      );
      // 无留白双页槽位 2 ([4, 5]) -> 单页槽位 4
      expect(
        cubit.remapGlobalSlot(
          currentGlobalSlot: 2,
          fromSetting: doubleNoBlank,
          toSetting: single,
        ),
        4,
      );
      // 纯切换阅读模式（条漫 <-> 从左到右 <-> 从右到左）保持当前槽位不变
      expect(
        cubit.remapGlobalSlot(
          currentGlobalSlot: 2,
          fromSetting: doubleNoBlank,
          toSetting: doubleNoBlank.copyWith(readMode: kReadModeRowRtl),
        ),
        2,
      );
    });

    test('多章无缝模式：奇数页章节与衔接卡片场景准确映射槽位', () {
      final cubit = ReaderSeamlessCubit(
        comicId: 'c1',
        from: 'test',
        type: ComicEntryType.normal,
        comicInfo: _buildComicInfo(3),
        initialOrder: 2,
      );
      addTearDown(cubit.close);

      const single = ReadSettingState(
        doublePageMode: false,
        showChapterTransitionCard: true,
      );
      const doubleMode = ReadSettingState(
        doublePageMode: true,
        showChapterTransitionCard: true,
      );
      const doubleNoCard = ReadSettingState(
        doublePageMode: true,
        showChapterTransitionCard: false,
      );

      // 第 2 话 5 页：单页为 [prevCard(0), p0(1), p1(2), p2(3), p3(4), p4(5), nextCard(6)]
      // 双页为 [prevCard(0), [p0,p1](1), [p2,p3](2), [p4,null](3), nextCard(4)]
      cubit.bootstrap(_epInfo('ep2', 5), 2, single);

      expect(
        cubit.remapGlobalSlot(
          currentGlobalSlot: 5,
          fromSetting: single,
          toSetting: doubleMode,
        ),
        3,
      );
      expect(
        cubit.remapGlobalSlot(
          currentGlobalSlot: 6,
          fromSetting: single,
          toSetting: doubleMode,
        ),
        4,
      );
      // 停留在末尾衔接卡片时关闭卡片开关，回退到本章最后一个图片槽位 ([p4,null] -> 槽位 2)
      expect(
        cubit.remapGlobalSlot(
          currentGlobalSlot: 4,
          fromSetting: doubleMode,
          toSetting: doubleNoCard,
        ),
        2,
      );
    });

    test('estimateColumnHeightBeforeGlobalSlot 在双页模式下按半宽与行高最大值估算', () {
      final cubit = ReaderSeamlessCubit(
        comicId: 'c1',
        from: 'test',
        type: ComicEntryType.normal,
        comicInfo: _buildComicInfo(1),
        initialOrder: 1,
      );
      addTearDown(cubit.close);

      const doubleMode = ReadSettingState(
        readMode: kReadModeColumn,
        doublePageMode: true,
      );
      cubit.bootstrap(_epInfo('ep1', 4), 1, doubleMode);

      final persisted = <int, Size>{
        0: const Size(200, 400),
        1: const Size(200, 600),
        2: const Size(200, 300),
        3: const Size(200, 300),
      };
      final sizeCubit = ImageSizeCubit.create(
        defaultWidth: 400,
        count: 4,
        sourceTag: 'test',
        pageKeys: const ['0', '1', '2', '3'],
        chapterOrder: 1,
        persistedCache: persisted,
      );
      addTearDown(sizeCubit.close);

      // contentWidth = 400 => panelWidth = 200；槽位 0 行高 = max(400, 600) = 600
      final height = cubit.estimateColumnHeightBeforeGlobalSlot(
        1,
        doubleMode,
        sizeCubit,
        400,
      );
      expect(height, 600.0);
    });
  });

  group('ListViewObserver 单双页切换跳转', () {
    testWidgets('清缓存 + 粗跳后等一帧再 jumpTo，单双页来回切换均精准落位', (tester) async {
      final scrollController = ScrollController();
      final observerController = ListObserverController(
        controller: scrollController,
      );
      addTearDown(scrollController.dispose);

      var doublePage = false;
      var suppressSync = false;
      var observedSlot = 0;

      Widget buildList() {
        final itemCount = doublePage ? 20 : 40;
        final itemHeight = doublePage ? 200.0 : 400.0;
        return MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 400,
              height: 600,
              child: ListViewObserver(
                key: ValueKey(doublePage),
                controller: observerController,
                onObserve: (result) {
                  if (suppressSync) return;
                  final all = result.displayingChildIndexList;
                  if (all.isNotEmpty) {
                    observedSlot = all[all.length ~/ 2];
                  }
                },
                child: ListView.builder(
                  controller: scrollController,
                  itemCount: itemCount,
                  itemBuilder: (_, index) =>
                      SizedBox(height: itemHeight, child: Text('slot_$index')),
                ),
              ),
            ),
          ),
        );
      }

      await tester.pumpWidget(buildList());
      await tester.pumpAndSettle();

      // 先在单页模式下跳到槽位 20（让 observerController 缓存单页偏移）
      final initJump = observerController.jumpTo(index: 20);
      await tester.pumpAndSettle();
      await initJump;
      expect(scrollController.offset, closeTo(20 * 400.0, 1.0));
      observedSlot = 20;

      // 单页(20) -> 双页(10)
      doublePage = true;
      suppressSync = true;
      await tester.pumpWidget(buildList());

      observerController.clearScrollIndexCache();
      scrollController.jumpTo(10 * 200.0);
      await tester.pump(); // 等一帧布局落地
      final toDoubleJump = observerController.jumpTo(index: 10);
      await tester.pumpAndSettle();
      await toDoubleJump;
      suppressSync = false;

      expect(scrollController.offset, closeTo(10 * 200.0, 1.0));
      expect(observedSlot, 20); // 锁定期间未被中间视口覆盖
      expect(tester.getTopLeft(find.text('slot_10')).dy, closeTo(0.0, 1.0));

      // 双页(10) -> 单页(20)
      doublePage = false;
      suppressSync = true;
      await tester.pumpWidget(buildList());

      observerController.clearScrollIndexCache();
      scrollController.jumpTo(20 * 400.0);
      await tester.pump();
      final toSingleJump = observerController.jumpTo(index: 20);
      await tester.pumpAndSettle();
      await toSingleJump;
      suppressSync = false;

      expect(scrollController.offset, closeTo(20 * 400.0, 1.0));
      expect(tester.getTopLeft(find.text('slot_20')).dy, closeTo(0.0, 1.0));
    });
  });
}
