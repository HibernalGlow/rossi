/// `reader_repository` 的 SQLite 实现（`dart:ffi` / FRB，仅原生平台编译）。
///
/// 接口本身在 `reader_repository.dart`，Web 走 `RemoteDatabase` 的远端实现。
library;

import 'dart:convert';

import 'package:zephyr/database/db.dart';
import 'package:zephyr/database/repo_json.dart';
import 'package:zephyr/database/repositories/reader_repository.dart';
import 'package:zephyr/object_box/model.dart';
import 'package:zephyr/src/rust/api/database.dart' as rust;

class SqliteComicReadPreferenceRepository
    implements ComicReadPreferenceRepository {
  final BreezeDatabase db;

  const SqliteComicReadPreferenceRepository(this.db);

  static const String table = ComicReadPreferenceRepository.table;

  @override
  Future<ComicReadPreference?> getByKey(String uniqueKey) async =>
      decodeRecordJson(
        await rust.dbReadPreferencesGetByKey(
          handle: db.activeHandle,
          uniqueKey: uniqueKey,
        ),
        ComicReadPreference.fromJson,
      );

  @override
  Future<List<ComicReadPreference>> getAll() async => decodeRecordsJson(
    await rust.dbReadPreferencesGetAll(handle: db.activeHandle),
    ComicReadPreference.fromJson,
  );

  @override
  Future<List<ComicReadPreference>> listActive() async => decodeRecordsJson(
    await rust.dbReadPreferencesListActive(handle: db.activeHandle),
    ComicReadPreference.fromJson,
  );

  @override
  Future<int> count() => rust.dbReadPreferencesCount(handle: db.activeHandle);

  @override
  Future<int> put(ComicReadPreference value) async {
    final id = await rust.dbReadPreferencesPut(
      handle: db.activeHandle,
      recordJson: jsonEncode(value.toJson()),
    );
    value.id = id;
    return id;
  }

  @override
  Future<List<int>> putMany(List<ComicReadPreference> values) async {
    if (values.isEmpty) return const <int>[];
    final ids = await rust.dbReadPreferencesPutMany(
      handle: db.activeHandle,
      recordsJson: jsonEncode([for (final value in values) value.toJson()]),
    );
    for (var index = 0; index < values.length; index++) {
      values[index].id = ids[index].toInt();
    }
    return <int>[for (final id in ids) id.toInt()];
  }

  @override
  Future<int> removeAll() =>
      rust.dbReadPreferencesRemoveAll(handle: db.activeHandle);
}

class SqliteComicReadChapterRepository implements ComicReadChapterRepository {
  final BreezeDatabase db;

  const SqliteComicReadChapterRepository(this.db);

  static const String table = ComicReadChapterRepository.table;

  @override
  Future<ComicReadChapter?> getByKey(String uniqueKey) async =>
      decodeRecordJson(
        await rust.dbReadChaptersGetByKey(
          handle: db.activeHandle,
          uniqueKey: uniqueKey,
        ),
        ComicReadChapter.fromJson,
      );

  @override
  Future<List<ComicReadChapter>> listByComic({
    required String source,
    required String comicId,
  }) async => decodeRecordsJson(
    await rust.dbReadChaptersListByComic(
      handle: db.activeHandle,
      source: source,
      comicId: comicId,
    ),
    ComicReadChapter.fromJson,
  );

  @override
  Future<List<ComicReadChapter>> getAll() async => decodeRecordsJson(
    await rust.dbReadChaptersGetAll(handle: db.activeHandle),
    ComicReadChapter.fromJson,
  );

  @override
  Future<int> count() => rust.dbReadChaptersCount(handle: db.activeHandle);

  @override
  Future<int> put(ComicReadChapter value) async {
    final id = await rust.dbReadChaptersPut(
      handle: db.activeHandle,
      recordJson: jsonEncode(value.toJson()),
    );
    value.id = id;
    return id;
  }

  @override
  Future<List<int>> putMany(List<ComicReadChapter> values) async {
    if (values.isEmpty) return const <int>[];
    final ids = await rust.dbReadChaptersPutMany(
      handle: db.activeHandle,
      recordsJson: jsonEncode([for (final value in values) value.toJson()]),
    );
    for (var index = 0; index < values.length; index++) {
      values[index].id = ids[index].toInt();
    }
    return <int>[for (final id in ids) id.toInt()];
  }

  @override
  Future<int> removeAll() =>
      rust.dbReadChaptersRemoveAll(handle: db.activeHandle);
}
