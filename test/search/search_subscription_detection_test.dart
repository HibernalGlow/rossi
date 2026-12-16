import 'package:flutter_test/flutter_test.dart';
import 'package:zephyr/object_box/model.dart';
import 'package:zephyr/page/comic_follow/cubit/search_subscription_detection.dart';
import 'package:zephyr/widgets/comic_entry/models/models.dart';

SearchSubscription _subscription({
  String lastId = 'c1',
  String lastTitle = 'First',
  int lastCount = 10,
  String detectedId = 'c1',
  String detectedTitle = 'First',
  int detectedCount = 10,
  bool hasUpdate = false,
  bool deleted = false,
}) {
  final now = DateTime.utc(2026, 1, 1);
  return SearchSubscription(
    uniqueKey: 'sub:bika:abc',
    source: 'bika',
    keyword: 'keyword',
    extern: const {'sort': 'new'},
    lastFirstComicId: lastId,
    lastFirstComicTitle: lastTitle,
    lastFirstChapterCount: lastCount,
    detectedFirstComicId: detectedId,
    detectedFirstComicTitle: detectedTitle,
    detectedFirstChapterCount: detectedCount,
    hasUpdate: hasUpdate,
    updateTime: now,
    createdAt: now,
    updatedAt: now,
    deleted: deleted,
  );
}

UnifiedComicListItem _comic({
  String id = 'c1',
  String title = 'First',
  String coverUrl = 'https://example.com/cover.jpg',
}) {
  return UnifiedComicListItem(
    source: 'bika',
    id: id,
    title: title,
    subtitle: '',
    finished: false,
    likesCount: 0,
    viewsCount: 0,
    updatedAt: '',
    cover: UnifiedComicCover(
      id: id,
      url: coverUrl,
      path: '/cache/$id.jpg',
      extern: const <String, dynamic>{},
    ),
    metadata: const <UnifiedComicMetadata>[],
    raw: const <String, dynamic>{},
    extern: const <String, dynamic>{},
  );
}

final _now = DateTime.utc(2026, 2, 2);

void main() {
  group('巡检判定 resolveSearchSubscriptionCheck', () {
    test('第一本换了人：直接标更新，章节数可缺省为 0', () {
      final result = resolveSearchSubscriptionCheck(
        subscription: _subscription(),
        firstComic: _comic(id: 'c9', title: 'Brand new'),
        firstChapterCount: null,
        now: _now,
      );

      final updated = result.subscription;
      expect(updated.hasUpdate, isTrue);
      expect(updated.lastCheckFailed, isFalse);
      expect(updated.detectedFirstComicId, 'c9');
      expect(updated.detectedFirstComicTitle, 'Brand new');
      // 详情失败也不能把更新吞掉：章节数按 0 记。
      expect(updated.detectedFirstChapterCount, 0);
      expect(updated.cover?.url, 'https://example.com/cover.jpg');
      // 基线（用户已看到的状态）不动，等用户进结果页或标已读再对齐。
      expect(updated.lastFirstComicId, 'c1');
      expect(updated.lastFirstComicTitle, 'First');
      expect(updated.lastFirstChapterCount, 10);
      expect(result.newlyUpdated, isTrue);
    });

    test('只有标题变化也算第一本换了人', () {
      final result = resolveSearchSubscriptionCheck(
        subscription: _subscription(),
        firstComic: _comic(title: 'Renamed'),
        firstChapterCount: 12,
        now: _now,
      );

      expect(result.subscription.hasUpdate, isTrue);
      expect(result.subscription.detectedFirstComicTitle, 'Renamed');
      expect(result.subscription.detectedFirstChapterCount, 12);
    });

    test('章节数变大：标更新', () {
      final result = resolveSearchSubscriptionCheck(
        subscription: _subscription(detectedCount: 10),
        firstComic: _comic(),
        firstChapterCount: 12,
        now: _now,
      );

      expect(result.subscription.hasUpdate, isTrue);
      expect(result.subscription.detectedFirstChapterCount, 12);
      expect(result.subscription.lastCheckFailed, isFalse);
      expect(result.newlyUpdated, isTrue);
    });

    test('章节数 <= 基线：清掉红点', () {
      final result = resolveSearchSubscriptionCheck(
        subscription: _subscription(detectedCount: 12, hasUpdate: true),
        firstComic: _comic(),
        firstChapterCount: 10,
        now: _now,
      );

      expect(result.subscription.hasUpdate, isFalse);
      expect(result.subscription.detectedFirstChapterCount, 10);
      expect(result.newlyUpdated, isFalse);
    });

    test('章节数没变但之前红着：算已确认，不再重复计数', () {
      final result = resolveSearchSubscriptionCheck(
        subscription: _subscription(
          lastCount: 10,
          detectedCount: 12,
          hasUpdate: true,
        ),
        firstComic: _comic(),
        firstChapterCount: 12,
        now: _now,
      );

      expect(result.subscription.hasUpdate, isTrue);
      expect(result.newlyUpdated, isFalse);
    });

    test('第一本换人且之前已经红着：不重复计入本轮新更新', () {
      final result = resolveSearchSubscriptionCheck(
        subscription: _subscription(hasUpdate: true),
        firstComic: _comic(id: 'c9', title: 'Brand new'),
        firstChapterCount: 3,
        now: _now,
      );

      expect(result.subscription.hasUpdate, isTrue);
      expect(result.newlyUpdated, isFalse);
    });

    test('过滤后第一页为空：标记失败并完整保留基线', () {
      final before = _subscription(detectedCount: 12, hasUpdate: true);
      final result = resolveSearchSubscriptionCheck(
        subscription: before,
        firstComic: null,
        firstChapterCount: null,
        now: _now,
      );

      final updated = result.subscription;
      expect(updated.lastCheckFailed, isTrue);
      expect(updated.hasUpdate, isTrue);
      expect(updated.detectedFirstComicId, before.detectedFirstComicId);
      expect(
        updated.detectedFirstChapterCount,
        before.detectedFirstChapterCount,
      );
      expect(updated.lastFirstComicId, before.lastFirstComicId);
      expect(updated.lastFirstChapterCount, before.lastFirstChapterCount);
      expect(updated.updateTime, _now);
      expect(result.newlyUpdated, isFalse);
    });

    test('第一本没换但详情失败：标记失败并保留基线', () {
      final before = _subscription(detectedCount: 12, hasUpdate: true);
      final result = resolveSearchSubscriptionCheck(
        subscription: before,
        firstComic: _comic(),
        firstChapterCount: null,
        now: _now,
      );

      expect(result.subscription.lastCheckFailed, isTrue);
      expect(result.subscription.hasUpdate, isTrue);
      expect(result.subscription.detectedFirstChapterCount, 12);
      expect(result.subscription.lastFirstChapterCount, 10);
      expect(result.newlyUpdated, isFalse);
    });
  });

  group('进结果页确认 resolveSearchSubscriptionSyncFromPage', () {
    test('清掉红点并把基线对齐到当前第一本', () {
      final updated = resolveSearchSubscriptionSyncFromPage(
        subscription: _subscription(
          detectedId: 'c9',
          detectedCount: 12,
          hasUpdate: true,
        ),
        firstComic: _comic(id: 'c9', title: 'New first'),
        firstChapterCount: 12,
        now: _now,
      )!;

      expect(updated.hasUpdate, isFalse);
      expect(updated.lastCheckFailed, isFalse);
      expect(updated.lastFirstComicId, 'c9');
      expect(updated.lastFirstComicTitle, 'New first');
      expect(updated.lastFirstChapterCount, 12);
      expect(updated.detectedFirstComicId, 'c9');
      expect(updated.detectedFirstChapterCount, 12);
      expect(updated.cover?.id, 'c9');
      expect(updated.updatedAt, _now);
    });

    test('章节数未提供但检测值已知：用检测值兜底', () {
      final updated = resolveSearchSubscriptionSyncFromPage(
        subscription: _subscription(detectedCount: 12, hasUpdate: true),
        firstComic: _comic(),
        firstChapterCount: null,
        now: _now,
      )!;

      expect(updated.lastFirstChapterCount, 12);
      expect(updated.hasUpdate, isFalse);
    });

    test('全新第一本且没章节数：保留原基线章节数，不乱写 detected', () {
      final updated = resolveSearchSubscriptionSyncFromPage(
        subscription: _subscription(detectedCount: 10, hasUpdate: true),
        firstComic: _comic(id: 'c9', title: 'New first'),
        firstChapterCount: null,
        now: _now,
      )!;

      expect(updated.lastFirstComicId, 'c9');
      expect(updated.lastFirstChapterCount, 10);
      expect(updated.hasUpdate, isFalse);
      // detected 仍是旧值：等后台详情补齐后再对齐。
      expect(updated.detectedFirstComicId, 'c1');
    });

    test('没有变化时返回 null，不产生额外写库', () {
      expect(
        resolveSearchSubscriptionSyncFromPage(
          subscription: _subscription(),
          firstComic: _comic(),
          firstChapterCount: 10,
          now: _now,
        ),
        isNull,
      );
    });

    test('已删除或没有第一本时返回 null', () {
      expect(
        resolveSearchSubscriptionSyncFromPage(
          subscription: _subscription(deleted: true, hasUpdate: true),
          firstComic: _comic(),
          firstChapterCount: 10,
          now: _now,
        ),
        isNull,
      );
      expect(
        resolveSearchSubscriptionSyncFromPage(
          subscription: _subscription(hasUpdate: true),
          firstComic: null,
          firstChapterCount: null,
          now: _now,
        ),
        isNull,
      );
    });
  });

  group('标为已读 resolveSearchSubscriptionRead', () {
    test('把基线对齐到检测值并清红点', () {
      final updated = resolveSearchSubscriptionRead(
        _subscription(
          detectedId: 'c9',
          detectedTitle: 'Brand new',
          detectedCount: 15,
          hasUpdate: true,
        ),
        _now,
      )!;

      expect(updated.hasUpdate, isFalse);
      expect(updated.lastFirstComicId, 'c9');
      expect(updated.lastFirstComicTitle, 'Brand new');
      expect(updated.lastFirstChapterCount, 15);
      expect(updated.updatedAt, _now);
    });

    test('已读且基线一致时返回 null', () {
      expect(resolveSearchSubscriptionRead(_subscription(), _now), isNull);
    });

    test('已删除时返回 null', () {
      expect(
        resolveSearchSubscriptionRead(
          _subscription(deleted: true, hasUpdate: true),
          _now,
        ),
        isNull,
      );
    });
  });
}
