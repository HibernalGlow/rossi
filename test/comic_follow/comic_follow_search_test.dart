import 'package:flutter_test/flutter_test.dart';
import 'package:zephyr/model/comic_info_meta.dart';
import 'package:zephyr/object_box/model.dart';
import 'package:zephyr/page/comic_follow/cubit/comic_follow_state.dart';
import 'package:zephyr/page/comic_follow/cubit/search_subscription_state.dart';
import 'package:zephyr/util/rust/rust_loader.dart';
import 'package:zephyr/util/text/chinese_convert.dart';

import '../support/comic_fixtures.dart';

ComicFollow _follow({
  String uniqueKey = 'src:1',
  String title = '进击的巨人',
  String creatorName = '谏山创',
  bool hasUpdate = false,
  int last = 10,
  int detected = 10,
}) {
  final now = DateTime.utc(2026, 1, 1);
  return ComicFollow(
    uniqueKey: uniqueKey,
    source: 'src',
    comicId: uniqueKey,
    title: title,
    description: '',
    cover: emptyComicImage,
    creator: Creator(id: '', name: creatorName, avatar: emptyComicImage),
    titleMeta: emptyComicTitleMeta,
    metadata: emptyComicMetadata,
    lastChapterCount: last,
    detectedChapterCount: detected,
    hasUpdate: hasUpdate,
    updateTime: now,
    deleted: false,
    createdAt: now,
    updatedAt: now,
    schemaVersion: 1,
  );
}

void main() {
  setUpAll(() async {
    await initRustLib();
  });

  group('追更本地搜索', () {
    test('搜索忽略大小写与繁简差异', () {
      final state = ComicFollowState(items: [_follow()]);

      expect(state.visibleItems('进击'), hasLength(1));
      expect(state.visibleItems('進擊'), hasLength(1));
      expect(state.visibleItems('巨人'), hasLength(1));
      // 作者：简体查询命中繁体作者名，反之亦然。
      expect(state.visibleItems('谏山'), hasLength(1));
      expect(state.visibleItems('諫山'), hasLength(1));
      expect(state.visibleItems('不存在的关键词'), isEmpty);
    });

    test('英文标题忽略大小写并去除首尾空白', () {
      final state = ComicFollowState(
        items: [_follow(title: 'One Punch Man', creatorName: 'ONE')],
      );

      expect(state.visibleItems('one punch'), hasLength(1));
      expect(state.visibleItems('  ONE PUNCH  '), hasLength(1));
      expect(state.visibleItems('one-punch'), isEmpty);
    });

    test('归一化结果稳定：同一输入多次调用一致', () {
      expect(normalizeSearchText('進擊的巨人'), normalizeSearchText('進擊的巨人'));
      expect(normalizeSearchText('  '), isEmpty);
    });
  });

  group('搜索订阅本地搜索', () {
    SearchSubscription subscription({
      String keyword = '间谍过家家',
      String detectedTitle = '',
    }) {
      final now = DateTime.utc(2026, 1, 1);
      return SearchSubscription(
        uniqueKey: 'src:$keyword',
        source: 'src',
        keyword: keyword,
        detectedFirstComicTitle: detectedTitle,
        updateTime: now,
        createdAt: now,
        updatedAt: now,
      );
    }

    test('关键词与最新一本标题均忽略繁简差异', () {
      final state = SearchSubscriptionState(
        items: [
          subscription(keyword: '间谍过家家'),
          subscription(keyword: '其它', detectedTitle: '進擊的巨人'),
        ],
      );

      expect(state.visibleItems('間諜'), hasLength(1));
      expect(state.visibleItems('间谍'), hasLength(1));
      expect(state.visibleItems('進擊'), hasLength(1));
      expect(state.visibleItems('进击'), hasLength(1));
      expect(state.visibleItems('不存在'), isEmpty);
      expect(state.visibleItems(''), hasLength(2));
    });
  });
}
