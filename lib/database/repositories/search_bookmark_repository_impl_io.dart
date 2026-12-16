/// `search_bookmark_repository` 的 SQLite 实现（`dart:ffi` / FRB，仅原生平台编译）。
///
/// 接口本身在 `search_bookmark_repository.dart`，Web 走 `RemoteDatabase` 的远端实现。
library;

import 'dart:convert';

import 'package:zephyr/database/db.dart';
import 'package:zephyr/database/repo_json.dart';
import 'package:zephyr/database/repositories/search_bookmark_repository.dart';
import 'package:zephyr/object_box/model.dart';
import 'package:zephyr/src/rust/api/database.dart' as rust;

class SqliteSearchBookmarkRepository implements SearchBookmarkRepository {
  final BreezeDatabase db;

  const SqliteSearchBookmarkRepository(this.db);

  static const String table = SearchBookmarkRepository.table;

  @override
  Future<SearchBookmark?> getById(int id) async => decodeRecordJson(
    await rust.dbBookmarksGetById(handle: db.activeHandle, id: id),
    SearchBookmark.fromJson,
  );

  @override
  Future<SearchBookmark?> getByKey(String uniqueKey) async => decodeRecordJson(
    await rust.dbBookmarksGetByKey(
      handle: db.activeHandle,
      uniqueKey: uniqueKey,
    ),
    SearchBookmark.fromJson,
  );

  @override
  Future<List<SearchBookmark>> getAll() async => decodeRecordsJson(
    await rust.dbBookmarksGetAll(handle: db.activeHandle),
    SearchBookmark.fromJson,
  );

  @override
  Future<int> count() => rust.dbBookmarksCount(handle: db.activeHandle);

  @override
  Future<int> put(SearchBookmark value) async {
    final id = await rust.dbBookmarksPut(
      handle: db.activeHandle,
      recordJson: jsonEncode(value.toJson()),
    );
    value.id = id;
    return id;
  }

  @override
  Future<int> removeById(int id) =>
      rust.dbBookmarksRemoveById(handle: db.activeHandle, id: id);

  @override
  Future<int> removeAll() => rust.dbBookmarksRemoveAll(handle: db.activeHandle);
}
