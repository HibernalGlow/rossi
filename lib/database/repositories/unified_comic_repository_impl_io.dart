/// `unified_comic_repository` 的 SQLite 实现（`dart:ffi` / FRB，仅原生平台编译）。
///
/// 接口本身在 `unified_comic_repository.dart`，Web 走 `RemoteDatabase` 的远端实现。
library;

import 'dart:convert';

import 'package:zephyr/database/db.dart';
import 'package:zephyr/database/repo_json.dart';
import 'package:zephyr/database/repositories/unified_comic_repository.dart';
import 'package:zephyr/object_box/model.dart';
import 'package:zephyr/src/rust/api/database.dart' as rust;

class SqliteUnifiedComicFavoriteRepository
    implements UnifiedComicFavoriteRepository {
  final BreezeDatabase db;

  const SqliteUnifiedComicFavoriteRepository(this.db);

  static const String table = UnifiedComicFavoriteRepository.table;

  @override
  Future<UnifiedComicFavorite?> getById(int id) async => decodeRecordJson(
    await rust.dbFavoritesGetById(handle: db.activeHandle, id: id),
    UnifiedComicFavorite.fromJson,
  );

  @override
  Future<UnifiedComicFavorite?> getByKey(String uniqueKey) async =>
      decodeRecordJson(
        await rust.dbFavoritesGetByKey(
          handle: db.activeHandle,
          uniqueKey: uniqueKey,
        ),
        UnifiedComicFavorite.fromJson,
      );

  @override
  Future<List<UnifiedComicFavorite>> getByKeys(List<String> uniqueKeys) async =>
      decodeRecordsJson(
        await rust.dbFavoritesGetByKeys(
          handle: db.activeHandle,
          uniqueKeys: uniqueKeys,
        ),
        UnifiedComicFavorite.fromJson,
      );

  @override
  Future<List<UnifiedComicFavorite>> getAll() async => decodeRecordsJson(
    await rust.dbFavoritesGetAll(handle: db.activeHandle),
    UnifiedComicFavorite.fromJson,
  );

  @override
  Future<List<String>> listKeysBySource(String source) =>
      rust.dbFavoritesListKeysBySource(handle: db.activeHandle, source: source);

  @override
  Future<List<UnifiedComicFavorite>> listActive() async => decodeRecordsJson(
    await rust.dbFavoritesListActive(handle: db.activeHandle),
    UnifiedComicFavorite.fromJson,
  );

  @override
  Future<List<String>> listActiveKeys() =>
      rust.dbFavoritesListActiveKeys(handle: db.activeHandle);

  @override
  Future<int> count() => rust.dbFavoritesCount(handle: db.activeHandle);

  @override
  Future<int> put(UnifiedComicFavorite value) async {
    final id = await rust.dbFavoritesPut(
      handle: db.activeHandle,
      recordJson: jsonEncode(value.toJson()),
    );
    value.id = id;
    return id;
  }

  @override
  Future<List<int>> putMany(List<UnifiedComicFavorite> values) async {
    if (values.isEmpty) return const <int>[];
    final ids = await rust.dbFavoritesPutMany(
      handle: db.activeHandle,
      recordsJson: jsonEncode([for (final value in values) value.toJson()]),
    );
    for (var index = 0; index < values.length; index++) {
      values[index].id = ids[index].toInt();
    }
    return <int>[for (final id in ids) id.toInt()];
  }

  /// 软删除（同步墓碑）：单条入口，复用 [markDeletedByKeys] 的同一份 SQL。
  @override
  Future<int> markDeletedByKey(String uniqueKey) =>
      markDeletedByKeys([uniqueKey]);

  /// 批量软删除收藏，按 SQLite 变量上限分块，整个批次在一个事务内完成。
  @override
  Future<int> markDeletedByKeys(Iterable<String> uniqueKeys) async {
    final keys = uniqueKeys.toList(growable: false);
    if (keys.isEmpty) return 0;
    return rust.dbFavoritesMarkDeletedByKeys(
      handle: db.activeHandle,
      uniqueKeys: keys,
    );
  }

  @override
  Future<int> removeById(int id) =>
      rust.dbFavoritesRemoveById(handle: db.activeHandle, id: id);

  @override
  Future<int> removeAll() => rust.dbFavoritesRemoveAll(handle: db.activeHandle);

  @override
  Stream<List<UnifiedComicFavorite>> watchActive() async* {
    yield await listActive();
    yield* db.changes
        .where((tables) => tables.contains(table))
        .asyncMap((_) => listActive());
  }

  /// 订阅未删除收藏的键集合：先发当前快照，之后每次表变更重新查询。
  @override
  Stream<Set<String>> watchActiveKeys() async* {
    yield (await listActiveKeys()).toSet();
    yield* db.changes
        .where((tables) => tables.contains(table))
        .asyncMap((_) async => (await listActiveKeys()).toSet());
  }
}

class SqliteUnifiedComicHistoryRepository
    implements UnifiedComicHistoryRepository {
  final BreezeDatabase db;

  const SqliteUnifiedComicHistoryRepository(this.db);

  static const String table = UnifiedComicHistoryRepository.table;

  @override
  Future<UnifiedComicHistory?> getById(int id) async => decodeRecordJson(
    await rust.dbHistoriesGetById(handle: db.activeHandle, id: id),
    UnifiedComicHistory.fromJson,
  );

  @override
  Future<UnifiedComicHistory?> getByKey(String uniqueKey) async =>
      decodeRecordJson(
        await rust.dbHistoriesGetByKey(
          handle: db.activeHandle,
          uniqueKey: uniqueKey,
        ),
        UnifiedComicHistory.fromJson,
      );

  @override
  Future<List<UnifiedComicHistory>> getByKeys(List<String> uniqueKeys) async =>
      decodeRecordsJson(
        await rust.dbHistoriesGetByKeys(
          handle: db.activeHandle,
          uniqueKeys: uniqueKeys,
        ),
        UnifiedComicHistory.fromJson,
      );

  @override
  Future<List<UnifiedComicHistory>> getAll() async => decodeRecordsJson(
    await rust.dbHistoriesGetAll(handle: db.activeHandle),
    UnifiedComicHistory.fromJson,
  );

  @override
  Future<List<String>> listKeysBySource(String source) =>
      rust.dbHistoriesListKeysBySource(handle: db.activeHandle, source: source);

  @override
  Future<List<UnifiedComicHistory>> listActive({
    bool ascending = false,
    int? limit,
    int? offset,
  }) => _readActive(db, ascending: ascending, limit: limit, offset: offset);

  /// 追更页加载用：整表查询与 JSON 解码都在后台 isolate。
  @override
  Future<List<UnifiedComicHistory>> listActiveInWorker() =>
      db.runInIsolateWithDb(_readActive);

  static Future<List<UnifiedComicHistory>> _readActive(
    BreezeDatabase db, {
    bool ascending = false,
    int? limit,
    int? offset,
  }) async => decodeRecordsJson(
    await rust.dbHistoriesListActive(
      handle: db.activeHandle,
      ascending: ascending,
      limit: limit,
      offset: offset,
    ),
    UnifiedComicHistory.fromJson,
  );

  @override
  Future<int> count() => rust.dbHistoriesCount(handle: db.activeHandle);

  @override
  Future<int> put(UnifiedComicHistory value) async {
    final id = await rust.dbHistoriesPut(
      handle: db.activeHandle,
      recordJson: jsonEncode(value.toJson()),
    );
    value.id = id;
    return id;
  }

  /// 阅读器周期保存专用：在 worker 池完成 JSON 序列化与写库，避免主线程卡顿；
  /// 新行插入时把 id 返回给调用方自行赋值。
  @override
  Future<int> putInWorker(UnifiedComicHistory value) async {
    if (db.inTransaction) return put(value);
    final id = await _runPutHistoryInWorker(db, value);
    value.id = id;
    return id;
  }

  static Future<int> _runPutHistoryInWorker(
    BreezeDatabase db,
    UnifiedComicHistory value,
  ) {
    return db.runInWorkerWithDb(
      (workerDb) => _putHistoryInWorker(workerDb, value),
    );
  }

  static Future<int> _putHistoryInWorker(
    BreezeDatabase db,
    UnifiedComicHistory value,
  ) => SqliteUnifiedComicHistoryRepository(db).put(value);

  @override
  Future<List<int>> putMany(List<UnifiedComicHistory> values) async {
    if (values.isEmpty) return const <int>[];
    final ids = await rust.dbHistoriesPutMany(
      handle: db.activeHandle,
      recordsJson: jsonEncode([for (final value in values) value.toJson()]),
    );
    for (var index = 0; index < values.length; index++) {
      values[index].id = ids[index].toInt();
    }
    return <int>[for (final id in ids) id.toInt()];
  }

  /// 软删除（同步墓碑）：单条入口，复用 [markDeletedByKeys] 的同一份 SQL。
  @override
  Future<int> markDeletedByKey(String uniqueKey) =>
      markDeletedByKeys([uniqueKey]);

  /// 批量软删除历史，按 SQLite 变量上限分块，整个批次在一个事务内完成。
  @override
  Future<int> markDeletedByKeys(Iterable<String> uniqueKeys) async {
    final keys = uniqueKeys.toList(growable: false);
    if (keys.isEmpty) return 0;
    return rust.dbHistoriesMarkDeletedByKeys(
      handle: db.activeHandle,
      uniqueKeys: keys,
    );
  }

  @override
  Future<int> removeById(int id) =>
      rust.dbHistoriesRemoveById(handle: db.activeHandle, id: id);

  @override
  Future<int> removeAll() => rust.dbHistoriesRemoveAll(handle: db.activeHandle);

  @override
  Stream<List<UnifiedComicHistory>> watchActive({
    bool ascending = false,
  }) async* {
    yield await listActive(ascending: ascending);
    yield* db.changes
        .where((tables) => tables.contains(table))
        .asyncMap((_) => listActive(ascending: ascending));
  }
}

class SqliteUnifiedComicDownloadRepository
    implements UnifiedComicDownloadRepository {
  final BreezeDatabase db;

  const SqliteUnifiedComicDownloadRepository(this.db);

  static const String table = UnifiedComicDownloadRepository.table;

  @override
  Future<UnifiedComicDownload?> getById(int id) async => decodeRecordJson(
    await rust.dbDownloadsGetById(handle: db.activeHandle, id: id),
    UnifiedComicDownload.fromJson,
  );

  @override
  Future<UnifiedComicDownload?> getByKey(String uniqueKey) async =>
      decodeRecordJson(
        await rust.dbDownloadsGetByKey(
          handle: db.activeHandle,
          uniqueKey: uniqueKey,
        ),
        UnifiedComicDownload.fromJson,
      );

  @override
  Future<List<UnifiedComicDownload>> getByKeys(List<String> uniqueKeys) async =>
      decodeRecordsJson(
        await rust.dbDownloadsGetByKeys(
          handle: db.activeHandle,
          uniqueKeys: uniqueKeys,
        ),
        UnifiedComicDownload.fromJson,
      );

  @override
  Future<String?> getChaptersJson(String uniqueKey) =>
      rust.dbDownloadsGetChaptersJson(
        handle: db.activeHandle,
        uniqueKey: uniqueKey,
      );

  @override
  Future<String?> getDetailJson(String uniqueKey) => rust
      .dbDownloadsGetDetailJson(handle: db.activeHandle, uniqueKey: uniqueKey);

  @override
  Future<({String chapters, String detailJson})?> getChapterPayload(
    String uniqueKey,
  ) async {
    final json = await rust.dbDownloadsGetChapterPayload(
      handle: db.activeHandle,
      uniqueKey: uniqueKey,
    );
    if (json == null) return null;
    final payload = decodeJsonObject(json);
    return (
      chapters: '${payload['chapters'] ?? ''}',
      detailJson: '${payload['detailJson'] ?? ''}',
    );
  }

  @override
  Future<List<UnifiedComicDownload>> getShelfByKeys(
    List<String> uniqueKeys,
  ) async => decodeRecordsJson(
    await rust.dbDownloadsGetShelfByKeys(
      handle: db.activeHandle,
      uniqueKeys: uniqueKeys,
    ),
    UnifiedComicDownload.fromJson,
  );

  @override
  Future<UnifiedComicDownload?> getFirstByComicId(String comicId) async =>
      decodeRecordJson(
        await rust.dbDownloadsGetFirstByComicId(
          handle: db.activeHandle,
          comicId: comicId,
        ),
        UnifiedComicDownload.fromJson,
      );

  @override
  Future<List<UnifiedComicDownload>> getAll() async => decodeRecordsJson(
    await rust.dbDownloadsGetAll(handle: db.activeHandle),
    UnifiedComicDownload.fromJson,
  );

  @override
  Future<List<String>> listKeysBySource(String source) =>
      rust.dbDownloadsListKeysBySource(handle: db.activeHandle, source: source);

  @override
  Future<String?> getActiveStorageRoot(String uniqueKey) =>
      rust.dbDownloadsGetActiveStorageRoot(
        handle: db.activeHandle,
        uniqueKey: uniqueKey,
      );

  @override
  Future<List<String>> listActiveSources() =>
      rust.dbDownloadsListActiveSources(handle: db.activeHandle);

  @override
  Stream<bool> watchExists(String uniqueKey) async* {
    yield (await getByKey(uniqueKey)) != null;
    yield* db.changes
        .where((tables) => tables.contains(table))
        .asyncMap((_) async => (await getByKey(uniqueKey)) != null);
  }

  @override
  Future<List<UnifiedComicDownload>> listActive() async => decodeRecordsJson(
    await rust.dbDownloadsListActive(handle: db.activeHandle),
    UnifiedComicDownload.fromJson,
  );

  @override
  Future<int> count() => rust.dbDownloadsCount(handle: db.activeHandle);

  @override
  Future<int> put(UnifiedComicDownload value) async {
    final id = await rust.dbDownloadsPut(
      handle: db.activeHandle,
      recordJson: jsonEncode(value.toJson()),
    );
    value.id = id;
    return id;
  }

  @override
  Future<List<int>> putMany(List<UnifiedComicDownload> values) async {
    if (values.isEmpty) return const <int>[];
    final ids = await rust.dbDownloadsPutMany(
      handle: db.activeHandle,
      recordsJson: jsonEncode([for (final value in values) value.toJson()]),
    );
    for (var index = 0; index < values.length; index++) {
      values[index].id = ids[index].toInt();
    }
    return <int>[for (final id in ids) id.toInt()];
  }

  @override
  Future<int> removeById(int id) =>
      rust.dbDownloadsRemoveById(handle: db.activeHandle, id: id);

  @override
  Future<int> removeAll() => rust.dbDownloadsRemoveAll(handle: db.activeHandle);
}
