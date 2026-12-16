/// `comic_follow_repository` 的 SQLite 实现（`dart:ffi` / FRB，仅原生平台编译）。
///
/// 接口本身在 `comic_follow_repository.dart`，Web 走 `RemoteDatabase` 的远端实现。
library;

import 'dart:convert';

import 'package:zephyr/database/db.dart';
import 'package:zephyr/database/repo_json.dart';
import 'package:zephyr/database/repositories/comic_follow_repository.dart';
import 'package:zephyr/object_box/model.dart';
import 'package:zephyr/src/rust/api/database.dart' as rust;

class SqliteComicFollowRepository implements ComicFollowRepository {
  final BreezeDatabase db;

  const SqliteComicFollowRepository(this.db);

  static const String table = ComicFollowRepository.table;

  @override
  Future<ComicFollow?> getById(int id) async => decodeRecordJson(
    await rust.dbFollowsGetById(handle: db.activeHandle, id: id),
    ComicFollow.fromJson,
  );

  @override
  Future<ComicFollow?> getByKey(String uniqueKey) async => decodeRecordJson(
    await rust.dbFollowsGetByKey(handle: db.activeHandle, uniqueKey: uniqueKey),
    ComicFollow.fromJson,
  );

  @override
  Future<List<ComicFollow>> getAll() async => decodeRecordsJson(
    await rust.dbFollowsGetAll(handle: db.activeHandle),
    ComicFollow.fromJson,
  );

  @override
  Future<List<ComicFollow>> listActive() => _readActive(db);

  /// 追更页加载用：整表查询与 JSON 解码都在后台 isolate。
  @override
  Future<List<ComicFollow>> listActiveInWorker() =>
      db.runInIsolateWithDb(_readActive);

  static Future<List<ComicFollow>> _readActive(BreezeDatabase db) async =>
      decodeRecordsJson(
        await rust.dbFollowsListActive(handle: db.activeHandle),
        ComicFollow.fromJson,
      );

  @override
  Future<int> count() => rust.dbFollowsCount(handle: db.activeHandle);

  @override
  Future<int> put(ComicFollow value) async {
    final id = await rust.dbFollowsPut(
      handle: db.activeHandle,
      recordJson: jsonEncode(value.toJson()),
    );
    value.id = id;
    return id;
  }

  @override
  Future<List<int>> putMany(List<ComicFollow> values) async {
    if (values.isEmpty) return const <int>[];
    final ids = await rust.dbFollowsPutMany(
      handle: db.activeHandle,
      recordsJson: jsonEncode([for (final value in values) value.toJson()]),
    );
    for (var index = 0; index < values.length; index++) {
      values[index].id = ids[index].toInt();
    }
    return <int>[for (final id in ids) id.toInt()];
  }

  @override
  Future<int> removeAll() => rust.dbFollowsRemoveAll(handle: db.activeHandle);
}
