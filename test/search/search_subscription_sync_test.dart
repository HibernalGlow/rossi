import 'package:flutter_test/flutter_test.dart';
import 'package:zephyr/main.dart';
import 'package:zephyr/network/sync/comic_sync_core.dart';
import 'package:zephyr/object_box/model.dart';

import '../test_helper.dart';

SearchSubscription _subscription({
  required String key,
  required DateTime updatedAt,
  int detected = 1,
}) {
  return SearchSubscription(
    uniqueKey: key,
    source: 'bika',
    keyword: key,
    extern: const {'sort': 'new'},
    lastFirstComicId: 'c1',
    lastFirstComicTitle: 'First',
    lastFirstChapterCount: 1,
    detectedFirstComicId: 'c1',
    detectedFirstComicTitle: 'First',
    detectedFirstChapterCount: detected,
    hasUpdate: detected > 1,
    updateTime: updatedAt,
    createdAt: updatedAt,
    updatedAt: updatedAt,
  );
}

/// 云端行是「去掉本地 id」的模型 JSON（与上传侧一致）。
Map<String, dynamic> _cloudRow(SearchSubscription value) =>
    value.toJson()..remove('id');

void main() {
  setUpAll(TestDatabaseHelper.setUpTestDatabase);
  tearDownAll(TestDatabaseHelper.tearDownTestDatabase);

  test('云端 searchSubscriptions 按 uniqueKey + updatedAt 做 LWW 并整表落库', () async {
    final older = DateTime.utc(2026, 1, 1);
    final newer = DateTime.utc(2026, 1, 2);
    await database.searchSubscriptions.removeAll();
    await database.searchSubscriptions.put(
      _subscription(key: 'sub:a', updatedAt: older, detected: 1),
    );
    await database.searchSubscriptions.put(
      _subscription(key: 'sub:b', updatedAt: newer, detected: 2),
    );

    await ComicSyncCore.mergeUnifiedData(database, <String, dynamic>{
      'searchSubscriptions': <Map<String, dynamic>>[
        // 云端较新：覆盖本地 sub:a
        _cloudRow(_subscription(key: 'sub:a', updatedAt: newer, detected: 5)),
        // 云端较旧：不得覆盖本地 sub:b
        _cloudRow(_subscription(key: 'sub:b', updatedAt: older, detected: 9)),
        // 云端独有：新增
        _cloudRow(_subscription(key: 'sub:c', updatedAt: older, detected: 3)),
      ],
    });

    final rows = await database.searchSubscriptions.getAll();
    final byKey = <String, SearchSubscription>{
      for (final row in rows) row.uniqueKey: row,
    };
    expect(byKey.keys.toSet(), {'sub:a', 'sub:b', 'sub:c'});
    expect(byKey['sub:a']!.detectedFirstChapterCount, 5);
    expect(byKey['sub:a']!.hasUpdate, isTrue);
    expect(byKey['sub:b']!.detectedFirstChapterCount, 2);
    expect(byKey['sub:c']!.detectedFirstChapterCount, 3);
    // extern 经过 JSON 列往返后仍是对象，筛选参数不丢。
    expect(byKey['sub:a']!.extern, const {'sort': 'new'});
  });

  test('旧云端负载缺少 searchSubscriptions 时保留本地订阅', () async {
    final now = DateTime.utc(2026, 2, 1);
    await database.searchSubscriptions.removeAll();
    await database.searchSubscriptions.put(
      _subscription(key: 'sub:local', updatedAt: now, detected: 4),
    );

    // 老版本客户端上传的负载只有收藏这几段。
    await ComicSyncCore.mergeUnifiedData(database, <String, dynamic>{
      'favorites': <Object>[],
      'histories': <Object>[],
      'follows': <Object>[],
    });

    final rows = await database.searchSubscriptions.getAll();
    expect(rows, hasLength(1));
    expect(rows.single.uniqueKey, 'sub:local');
    expect(rows.single.detectedFirstChapterCount, 4);
  });
}
