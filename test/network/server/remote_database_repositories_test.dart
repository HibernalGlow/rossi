import 'package:flutter_test/flutter_test.dart';
import 'package:zephyr/network/server/breeze_server_client.dart';
import 'package:zephyr/network/server/remote_database.dart';
import 'package:zephyr/object_box/model.dart';

import 'support/fake_breeze_server.dart';

/// `RemoteDatabaseRepositories`：14 个仓库接口在 Web 上全部由 HTTP 集合端点支撑。
///
/// 这里覆盖两类断言：
/// - 全部仓库都能构造（接口完整性没有靠空实现糊过去）；
/// - 关键仓库的读写语义正确（用户设置、搜索书签、搜索订阅、下载任务的内存态）。
void main() {
  late FakeBreezeServer server;
  late BreezeServerClient client;
  late RemoteDatabase db;

  setUp(() {
    server = FakeBreezeServer();
    client = BreezeServerClient(
      baseUrl: 'http://127.0.0.1:8080',
      httpClient: server.client,
    );
    db = RemoteDatabase.clientOnly(client: client);
  });

  tearDown(() async {
    await db.close();
  });

  test('14 个仓库都能从 RemoteDatabase 取到', () {
    expect(db.userSettings, isNotNull);
    expect(db.plugins, isNotNull);
    expect(db.favorites, isNotNull);
    expect(db.histories, isNotNull);
    expect(db.downloads, isNotNull);
    expect(db.folders, isNotNull);
    expect(db.links, isNotNull);
    expect(db.follows, isNotNull);
    expect(db.readPreferences, isNotNull);
    expect(db.readChapters, isNotNull);
    expect(db.bookmarks, isNotNull);
    expect(db.searchSubscriptions, isNotNull);
    expect(db.downloadTasks, isNotNull);
    expect(db.legacy, isNotNull);
    // late final：重复读取应返回同一个实例。
    expect(identical(db.userSettings, db.userSettings), isTrue);
  });

  test('UserSettingRepository：get → null，getOrCreate → 默认值，put 后可读回', () async {
    expect(await db.userSettings.get(), isNull);

    final created = await db.userSettings.getOrCreate();
    expect(created.id, 1);

    // 改一个可辨识的字段后写回，确认真正落在 settings 集合的固定行 1 上。
    final updated = await db.userSettings.getOrCreate();
    updated.globalSetting = updated.globalSetting.copyWith(
      serverUrl: 'http://disk.local:8080',
    );
    await db.userSettings.put(updated);

    final reloaded = await db.userSettings.get();
    expect(reloaded, isNotNull);
    expect(reloaded!.id, 1);
    expect(reloaded.globalSetting.serverUrl, 'http://disk.local:8080');
    expect(
      server.collections[ServerCollections.settings]?['1']?['globalSetting'],
      isNotNull,
    );
  });

  test(
    'SearchBookmarkRepository：put / getAll / getByKey / count / removeById',
    () async {
      final bookmark = SearchBookmark(
        uniqueKey: 'src:keyword',
        source: 'src',
        keyword: 'keyword',
        anchorComicId: 'comic-1',
        anchorTitle: 'Comic 1',
        anchorPage: 3,
        createdAt: DateTime.utc(2024, 1, 1),
        updatedAt: DateTime.utc(2024, 1, 2),
      );

      await db.bookmarks.put(bookmark);
      final all = await db.bookmarks.getAll();
      expect(all, hasLength(1));
      expect(all.single.keyword, 'keyword');
      expect(all.single.anchorComicId, 'comic-1');
      expect(await db.bookmarks.count(), 1);
      expect((await db.bookmarks.getByKey('src:keyword'))?.anchorPage, 3);

      await db.bookmarks.removeById(all.single.id);
      expect(await db.bookmarks.count(), 0);
      expect(await db.bookmarks.removeAll(), 0);
    },
  );

  test('SearchSubscriptionRepository：put / getAll / getByKey / listActive / removeAll', () async {
    final now = DateTime.utc(2026, 1, 2, 3, 4, 5);
    final subscription = SearchSubscription(
      uniqueKey: 'sub:src:abc',
      source: 'src',
      keyword: 'keyword',
      extern: const {
        'sort': 'new',
        'filters': {'tag': 'x'},
      },
      lastFirstComicId: 'comic-1',
      lastFirstComicTitle: 'Comic 1',
      lastFirstChapterCount: 3,
      detectedFirstComicId: 'comic-1',
      detectedFirstComicTitle: 'Comic 1',
      detectedFirstChapterCount: 5,
      hasUpdate: true,
      updateTime: now,
      createdAt: now,
      updatedAt: now,
    );

    await db.searchSubscriptions.put(subscription);
    final all = await db.searchSubscriptions.getAll();
    expect(all, hasLength(1));
    expect(all.single.extern, subscription.extern);
    expect(all.single.hasUpdate, isTrue);
    expect(await db.searchSubscriptions.count(), 1);
    expect(
      (await db.searchSubscriptions.getByKey('sub:src:abc'))?.keyword,
      'keyword',
    );

    final active = await db.searchSubscriptions.listActive();
    expect(active.single.uniqueKey, 'sub:src:abc');

    // 服务端行按 id 返回，listActive 需要自己补齐「有更新优先」的排序。
    await db.searchSubscriptions.put(
      SearchSubscription(
        uniqueKey: 'sub:src:def',
        source: 'src',
        keyword: 'other',
        hasUpdate: false,
        updateTime: now.add(const Duration(days: 1)),
        createdAt: now,
        updatedAt: now.add(const Duration(days: 1)),
      ),
    );
    final ordered = await db.searchSubscriptions.listActive();
    expect(ordered.map((item) => item.uniqueKey).toList(), [
      'sub:src:abc',
      'sub:src:def',
    ]);

    expect(await db.searchSubscriptions.removeAll(), 2);
    expect(await db.searchSubscriptions.count(), 0);
  });

  test('DownloadTaskRepository 在 Web 上是内存态，不读写本地队列', () async {
    // 服务端 worker 自己排队，这里的仓库只保证 UI 读取不崩。
    expect(await db.downloadTasks.getAll(), isEmpty);
  });

  test('集合查询走 includeDeleted 参数', () async {
    await db.bookmarks.getAll();
    final request = server.requests.lastWhere(
      (item) => item.path == '/api/v1/${ServerCollections.searchBookmarks}',
    );
    expect(request.request.url.queryParameters['includeDeleted'], 'true');
  });
}
