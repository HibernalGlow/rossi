import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zephyr/main.dart';
import 'package:zephyr/object_box/model.dart';
import 'package:zephyr/provider/search_subscription_provider.dart';
import 'package:zephyr/service/search_subscription/search_subscription_service.dart';
import 'package:zephyr/widgets/comic_entry/models/models.dart';

import '../test_helper.dart';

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

SearchSubscription _subscription({
  String keyword = 'keyword',
  String lastId = 'c1',
  String lastTitle = 'First',
  int lastCount = 10,
  int detectedCount = 10,
  bool hasUpdate = false,
}) {
  final now = DateTime.utc(2026, 1, 1);
  final extern = <String, dynamic>{'sort': 'new'};
  return SearchSubscription(
    uniqueKey: searchSubscriptionUniqueKey('bika', keyword, extern),
    source: 'bika',
    keyword: keyword,
    extern: extern,
    lastFirstComicId: lastId,
    lastFirstComicTitle: lastTitle,
    lastFirstChapterCount: lastCount,
    detectedFirstComicId: lastId,
    detectedFirstComicTitle: lastTitle,
    detectedFirstChapterCount: detectedCount,
    hasUpdate: hasUpdate,
    updateTime: now,
    createdAt: now,
    updatedAt: now,
  );
}

/// 假网关：把「第 1 页结果 / 章节数 / 插件是否可用」全部脚本化。
class _FakeGateway implements SearchSubscriptionGateway {
  _FakeGateway();

  List<UnifiedComicListItem> page = const <UnifiedComicListItem>[];
  int? chapterCount;
  bool available = true;
  bool throwOnPage = false;
  int pageCalls = 0;
  int detailCalls = 0;

  @override
  bool isPluginAvailable(String source) => available;

  @override
  Future<List<UnifiedComicListItem>> fetchFirstPage(
    SearchSubscription subscription,
  ) async {
    pageCalls++;
    if (throwOnPage) throw StateError('boom');
    return page;
  }

  @override
  Future<int?> fetchChapterCount(String source, String comicId) async {
    detailCalls++;
    return chapterCount;
  }
}

void main() {
  setUpAll(TestDatabaseHelper.setUpTestDatabase);
  tearDownAll(TestDatabaseHelper.tearDownTestDatabase);

  late _FakeGateway gateway;
  late List<int> notifications;
  late ProviderContainer container;
  late SearchSubscriptionNotifier notifier;

  setUp(() async {
    await database.searchSubscriptions.removeAll();
    gateway = _FakeGateway();
    notifications = <int>[];
  });

  /// 当前内存状态（等于 `ref.watch(searchSubscriptionNotifierProvider)`）。
  SearchSubscriptionState currentState() =>
      container.read(searchSubscriptionNotifierProvider);

  /// 建一个带网关 / 通知注入的容器并显式加载一次数据库。
  Future<void> buildNotifier({
    List<SearchSubscription> seed = const <SearchSubscription>[],
  }) async {
    for (final item in seed) {
      await database.searchSubscriptions.put(item);
    }
    container = ProviderContainer.test(
      overrides: [
        searchSubscriptionGatewayProvider.overrideWithValue(gateway),
        searchSubscriptionUpdateCallbackProvider.overrideWithValue(
          (count) async => notifications.add(count),
        ),
        // 用例里显式 loadFromDatabase，关掉构造期的自动加载避免竞争。
        searchSubscriptionLoadOnCreateProvider.overrideWithValue(false),
      ],
    );
    notifier = container.read(searchSubscriptionNotifierProvider.notifier);
    await notifier.loadFromDatabase();
  }

  group('checkUpdates 检测口径', () {
    test('第一本换人：标红并落库，返回 1 且通知一次', () async {
      await buildNotifier(seed: [_subscription()]);
      gateway.page = [_comic(id: 'c9', title: 'Brand new')];
      gateway.chapterCount = 3;

      final count = await notifier.checkUpdates();

      expect(count, 1);
      expect(notifications, <int>[1]);
      final item = currentState().items.single;
      expect(item.hasUpdate, isTrue);
      expect(item.detectedFirstComicId, 'c9');
      expect(item.detectedFirstChapterCount, 3);
      expect(item.cover?.url, 'https://example.com/cover.jpg');
      // 基线仍然是用户已看到的那一本。
      expect(item.lastFirstComicId, 'c1');

      final stored = await database.searchSubscriptions.getByKey(
        item.uniqueKey,
      );
      expect(stored?.hasUpdate, isTrue);
      expect(stored?.detectedFirstComicId, 'c9');
    });

    test('章节数变大：标红；再检测一次不重复计数', () async {
      await buildNotifier(seed: [_subscription()]);
      gateway.page = [_comic()];
      gateway.chapterCount = 12;

      expect(await notifier.checkUpdates(), 1);
      expect(currentState().items.single.hasUpdate, isTrue);
      // 已红着，第二次不算新更新。
      expect(await notifier.checkUpdates(), 0);
      expect(notifications, <int>[1]);
    });

    test('章节数 <= 基线：不标红', () async {
      await buildNotifier(seed: [_subscription(lastCount: 10)]);
      gateway.page = [_comic()];
      gateway.chapterCount = 10;

      expect(await notifier.checkUpdates(), 0);
      expect(currentState().items.single.hasUpdate, isFalse);
      expect(currentState().items.single.detectedFirstChapterCount, 10);
    });

    test('过滤后第 1 页为空：标记失败并保留基线', () async {
      await buildNotifier(
        seed: [_subscription(detectedCount: 12, hasUpdate: true)],
      );
      gateway.page = const <UnifiedComicListItem>[];

      expect(await notifier.checkUpdates(), 0);
      final item = currentState().items.single;
      expect(item.lastCheckFailed, isTrue);
      expect(item.hasUpdate, isTrue);
      expect(item.detectedFirstChapterCount, 12);
      expect(item.lastFirstChapterCount, 10);
    });

    test('第一本没换但详情失败：标记失败并保留基线', () async {
      await buildNotifier(
        seed: [_subscription(detectedCount: 12, hasUpdate: true)],
      );
      gateway.page = [_comic()];
      gateway.chapterCount = null;

      await notifier.checkUpdates();
      final item = currentState().items.single;
      expect(item.lastCheckFailed, isTrue);
      expect(item.hasUpdate, isTrue);
      expect(item.detectedFirstChapterCount, 12);
    });

    test('拉取抛异常也不写坏基线', () async {
      await buildNotifier(seed: [_subscription()]);
      gateway.throwOnPage = true;

      expect(await notifier.checkUpdates(), 0);
      final item = currentState().items.single;
      expect(item.lastCheckFailed, isTrue);
      expect(item.hasUpdate, isFalse);
      expect(item.lastFirstComicId, 'c1');
    });

    test('插件不可用：整条跳过，基线不变', () async {
      await buildNotifier(seed: [_subscription(hasUpdate: false)]);
      gateway.available = false;
      gateway.page = [_comic(id: 'c9', title: 'Brand new')];

      expect(await notifier.checkUpdates(), 0);
      final item = currentState().items.single;
      expect(item.lastCheckFailed, isFalse);
      expect(item.hasUpdate, isFalse);
      expect(item.detectedFirstComicId, 'c1');
      expect(gateway.pageCalls, 0);
      // 没有写库：updatedAt 仍是最初的 2026-01-01。
      expect(item.updatedAt, DateTime.utc(2026, 1, 1));
    });
  });

  group('进结果页确认与已读', () {
    test('syncSubscriptionFromSearchPage 清红点并对齐基线', () async {
      await buildNotifier(
        seed: [_subscription(detectedCount: 12, hasUpdate: true)],
      );
      final sync = await notifier.syncSubscriptionFromSearchPage(
        source: 'bika',
        keyword: 'keyword',
        inputExtern: const {'sort': 'new'},
        firstFilteredComic: _comic(),
      );

      expect(sync, isNotNull);
      expect(sync!.hasUpdate, isFalse);
      expect(sync.lastFirstChapterCount, 12);
      final item = currentState().items.single;
      expect(item.hasUpdate, isFalse);
      expect(item.lastFirstChapterCount, 12);
      final stored = await database.searchSubscriptions.getByKey(
        item.uniqueKey,
      );
      expect(stored?.hasUpdate, isFalse);
    });

    test('没有订阅时 sync 不动任何东西', () async {
      await buildNotifier(seed: [_subscription()]);
      final sync = await notifier.syncSubscriptionFromSearchPage(
        source: 'bika',
        keyword: '别的关键词',
        inputExtern: const {'sort': 'new'},
        firstFilteredComic: _comic(),
      );
      expect(sync, isNull);
      expect(currentState().items.single.hasUpdate, isFalse);
    });

    test('markAllAsRead 把基线对齐到检测值', () async {
      await buildNotifier(
        seed: [
          _subscription(keyword: 'a', detectedCount: 15, hasUpdate: true),
          _subscription(keyword: 'b', detectedCount: 8, hasUpdate: false),
        ],
      );

      await notifier.markAllAsRead();

      expect(currentState().updateCount, 0);
      final updated = currentState().items.firstWhere(
        (item) => item.keyword == 'a',
      );
      expect(updated.hasUpdate, isFalse);
      expect(updated.lastFirstChapterCount, 15);
      expect(updated.detectedFirstChapterCount, 15);
      // 没有更新的那条基线不动：detected 比基线小也不能把已确认数写小。
      final quiet = currentState().items.firstWhere(
        (item) => item.keyword == 'b',
      );
      expect(quiet.lastFirstChapterCount, 10);
      expect(quiet.hasUpdate, isFalse);
    });
  });

  group('订阅与删除', () {
    test('addOrUpdate 用干净输入算键，重复订阅复用同一条记录', () async {
      await buildNotifier();
      final extern = <String, dynamic>{
        'sort': 'new',
        'tags': <String>['a', 'b'],
      };

      final first = await notifier.addOrUpdate(
        source: 'bika',
        keyword: 'k',
        extern: extern,
        firstComicId: 'c1',
        firstComicTitle: 'First',
        chapterCount: 5,
      );
      final second = await notifier.addOrUpdate(
        source: 'bika',
        keyword: 'k',
        // 键顺序不同但内容等价：必须映射到同一条订阅。
        extern: <String, dynamic>{
          'tags': <String>['a', 'b'],
          'sort': 'new',
        },
        firstComicId: 'c2',
        firstComicTitle: 'Second',
        chapterCount: 6,
      );

      expect(second.uniqueKey, first.uniqueKey);
      expect(second.id, first.id);
      final rows = await database.searchSubscriptions.getAll();
      expect(rows.length, 1);
      expect(rows.single.lastFirstComicId, 'c2');
      expect(rows.single.hasUpdate, isFalse);
    });

    test('removeSubscription 软删除：列表里消失但库里留墓碑', () async {
      await buildNotifier(seed: [_subscription()]);
      final item = currentState().items.single;

      await notifier.removeSubscription(item);

      expect(await database.searchSubscriptions.listActive(), isEmpty);
      final stored = await database.searchSubscriptions.getByKey(
        item.uniqueKey,
      );
      expect(stored?.deleted, isTrue);
      expect(notifier.isSubscribed(item.uniqueKey), isFalse);
    });
  });

  group('列表筛选', () {
    test('未读筛选只留有更新的，recentUpdate 排序把更新的排前面', () {
      final now = DateTime.utc(2026, 3, 1);
      final updated = _subscription(
        keyword: 'updated',
        detectedCount: 12,
        hasUpdate: true,
      ).copyWith(updateTime: now.subtract(const Duration(hours: 2)));
      final quiet = _subscription(keyword: 'quiet').copyWith(updateTime: now);

      final state = SearchSubscriptionState(items: [quiet, updated]);
      expect(state.updateCount, 1);
      expect(
        state
            .copyWith(filter: SearchSubscriptionFilter.unread)
            .visibleItems(''),
        [updated],
      );
      expect(
        state
            .copyWith(sort: SearchSubscriptionSort.recentUpdate)
            .visibleItems(''),
        [updated, quiet],
      );
      expect(state.visibleItems('quiet'), [quiet]);
    });
  });
}
