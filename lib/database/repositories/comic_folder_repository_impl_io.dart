/// `comic_folder_repository` 的 SQLite 实现（`dart:ffi` / FRB，仅原生平台编译）。
///
/// 接口本身在 `comic_folder_repository.dart`，Web 走 `RemoteDatabase` 的远端实现。
library;

import 'dart:convert';

import 'package:zephyr/database/db.dart';
import 'package:zephyr/database/repo_json.dart';
import 'package:zephyr/database/repositories/comic_folder_repository.dart';
import 'package:zephyr/object_box/model.dart';
import 'package:zephyr/src/rust/api/database.dart' as rust;

class SqliteComicFolderRepository implements ComicFolderRepository {
  final BreezeDatabase db;

  const SqliteComicFolderRepository(this.db);

  static const String table = ComicFolderRepository.table;

  @override
  Future<ComicFolder?> getById(int id) async => decodeRecordJson(
    await rust.dbFoldersGetById(handle: db.activeHandle, id: id),
    ComicFolder.fromJson,
  );

  @override
  Future<ComicFolder?> getByUniqueKey(String uniqueKey) async =>
      decodeRecordJson(
        await rust.dbFoldersGetByUniqueKey(
          handle: db.activeHandle,
          uniqueKey: uniqueKey,
        ),
        ComicFolder.fromJson,
      );

  @override
  Future<ComicFolder?> getBySyncId(String syncId) async => decodeRecordJson(
    await rust.dbFoldersGetBySyncId(handle: db.activeHandle, syncId: syncId),
    ComicFolder.fromJson,
  );

  @override
  Future<List<ComicFolder>> getAll() async => decodeRecordsJson(
    await rust.dbFoldersGetAll(handle: db.activeHandle),
    ComicFolder.fromJson,
  );

  @override
  Future<List<ComicFolder>> listByType(
    String typeData, {
    bool ascending = true,
  }) async => decodeRecordsJson(
    await rust.dbFoldersListByType(
      handle: db.activeHandle,
      typeData: typeData,
      ascending: ascending,
    ),
    ComicFolder.fromJson,
  );

  @override
  Future<List<ComicFolder>> listChildren(
    String? parentSyncId,
    String typeData, {
    bool ascending = true,
  }) async => decodeRecordsJson(
    await rust.dbFoldersListChildren(
      handle: db.activeHandle,
      parentSyncId: parentSyncId,
      typeData: typeData,
      ascending: ascending,
    ),
    ComicFolder.fromJson,
  );

  @override
  Future<List<ComicFolder>> listActiveByType(
    String typeData, {
    bool ascending = false,
  }) async => decodeRecordsJson(
    await rust.dbFoldersListActiveByType(
      handle: db.activeHandle,
      typeData: typeData,
      ascending: ascending,
    ),
    ComicFolder.fromJson,
  );

  @override
  Future<List<ComicFolder>> listActiveChildren(
    String? parentSyncId,
    String typeData, {
    bool ascending = false,
  }) async => decodeRecordsJson(
    await rust.dbFoldersListActiveChildren(
      handle: db.activeHandle,
      parentSyncId: parentSyncId,
      typeData: typeData,
      ascending: ascending,
    ),
    ComicFolder.fromJson,
  );

  @override
  Future<List<ComicFolder>> listBySyncIds(List<String> syncIds) async =>
      decodeRecordsJson(
        await rust.dbFoldersListBySyncIds(
          handle: db.activeHandle,
          syncIds: syncIds,
        ),
        ComicFolder.fromJson,
      );

  @override
  Future<int> count() => rust.dbFoldersCount(handle: db.activeHandle);

  @override
  Future<int> put(ComicFolder value) async {
    final id = await rust.dbFoldersPut(
      handle: db.activeHandle,
      recordJson: jsonEncode(value.toJson()),
    );
    value.id = id;
    return id;
  }

  @override
  Future<List<int>> putMany(List<ComicFolder> values) async {
    if (values.isEmpty) return const <int>[];
    final ids = await rust.dbFoldersPutMany(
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
      rust.dbFoldersRemoveById(handle: db.activeHandle, id: id);

  @override
  Future<int> removeByType(String typeData) =>
      rust.dbFoldersRemoveByType(handle: db.activeHandle, typeData: typeData);

  @override
  Future<int> removeAll() => rust.dbFoldersRemoveAll(handle: db.activeHandle);
}

class SqliteComicLinkRepository implements ComicLinkRepository {
  final BreezeDatabase db;

  const SqliteComicLinkRepository(this.db);

  static const String table = ComicLinkRepository.table;

  @override
  Future<ComicLink?> getById(int id) async => decodeRecordJson(
    await rust.dbLinksGetById(handle: db.activeHandle, id: id),
    ComicLink.fromJson,
  );

  @override
  Future<ComicLink?> getByUniqueKey(String uniqueKey) async => decodeRecordJson(
    await rust.dbLinksGetByUniqueKey(
      handle: db.activeHandle,
      uniqueKey: uniqueKey,
    ),
    ComicLink.fromJson,
  );

  @override
  Future<List<ComicLink>> getAll() async => decodeRecordsJson(
    await rust.dbLinksGetAll(handle: db.activeHandle),
    ComicLink.fromJson,
  );

  @override
  Future<List<ComicLink>> listByType(
    String typeData, {
    bool ascending = true,
  }) async => decodeRecordsJson(
    await rust.dbLinksListByType(
      handle: db.activeHandle,
      typeData: typeData,
      ascending: ascending,
    ),
    ComicLink.fromJson,
  );

  @override
  Future<List<ComicLink>> listByFolder(
    String? folderSyncId,
    String typeData, {
    bool ascending = true,
  }) async => decodeRecordsJson(
    await rust.dbLinksListByFolder(
      handle: db.activeHandle,
      folderSyncId: folderSyncId,
      typeData: typeData,
      ascending: ascending,
    ),
    ComicLink.fromJson,
  );

  @override
  Future<List<ComicLink>> listActiveByType(
    String typeData, {
    bool ascending = false,
  }) async => decodeRecordsJson(
    await rust.dbLinksListActiveByType(
      handle: db.activeHandle,
      typeData: typeData,
      ascending: ascending,
    ),
    ComicLink.fromJson,
  );

  @override
  Future<List<ComicLink>> listActiveByFolder(
    String? folderSyncId,
    String typeData, {
    bool ascending = false,
  }) async => decodeRecordsJson(
    await rust.dbLinksListActiveByFolder(
      handle: db.activeHandle,
      folderSyncId: folderSyncId,
      typeData: typeData,
      ascending: ascending,
    ),
    ComicLink.fromJson,
  );

  @override
  Future<List<ComicLink>> listShelfLinks({
    required String typeData,
    String? folderSyncId,
    bool allFolders = false,
    String sort = 'dd',
    int offset = 0,
    int limit = 200,
  }) async => decodeRecordsJson(
    await rust.dbLinksListShelfLinks(
      handle: db.activeHandle,
      typeData: typeData,
      folderSyncId: folderSyncId,
      allFolders: allFolders,
      sort: sort,
      offset: offset,
      limit: limit,
    ),
    ComicLink.fromJson,
  );

  @override
  Future<Map<String, int>> countActiveByFolder(
    String typeData, {
    List<String> sources = const <String>[],
  }) async => decodeIntMapJson(
    await rust.dbLinksCountActiveByFolder(
      handle: db.activeHandle,
      typeData: typeData,
      sources: sources,
    ),
  );

  @override
  Future<Map<String, String>> latestComicKeyByFolder(
    String typeData, {
    List<String> sources = const <String>[],
  }) async => decodeStringMapJson(
    await rust.dbLinksLatestComicKeyByFolder(
      handle: db.activeHandle,
      typeData: typeData,
      sources: sources,
    ),
  );

  @override
  Future<List<ComicLink>> listActiveByComic(
    String comicUniqueKey,
    String typeData,
  ) async => decodeRecordsJson(
    await rust.dbLinksListActiveByComic(
      handle: db.activeHandle,
      comicUniqueKey: comicUniqueKey,
      typeData: typeData,
    ),
    ComicLink.fromJson,
  );

  @override
  Future<List<ComicLink>> listByComic(
    String comicUniqueKey, {
    String? typeData,
  }) async => decodeRecordsJson(
    await rust.dbLinksListByComic(
      handle: db.activeHandle,
      comicUniqueKey: comicUniqueKey,
      typeData: typeData,
    ),
    ComicLink.fromJson,
  );

  @override
  Future<List<ComicLink>> listByFolderSyncIds(
    List<String> syncIds, {
    String? typeData,
  }) async => decodeRecordsJson(
    await rust.dbLinksListByFolderSyncIds(
      handle: db.activeHandle,
      syncIds: syncIds,
      typeData: typeData,
    ),
    ComicLink.fromJson,
  );

  @override
  Future<int> count() => rust.dbLinksCount(handle: db.activeHandle);

  @override
  Future<int> put(ComicLink value) async {
    final id = await rust.dbLinksPut(
      handle: db.activeHandle,
      recordJson: jsonEncode(value.toJson()),
    );
    value.id = id;
    return id;
  }

  @override
  Future<List<int>> putMany(List<ComicLink> values) async {
    if (values.isEmpty) return const <int>[];
    final ids = await rust.dbLinksPutMany(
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
      rust.dbLinksRemoveById(handle: db.activeHandle, id: id);

  @override
  Future<int> removeByType(String typeData) =>
      rust.dbLinksRemoveByType(handle: db.activeHandle, typeData: typeData);

  @override
  Future<int> removeAll() => rust.dbLinksRemoveAll(handle: db.activeHandle);
}
