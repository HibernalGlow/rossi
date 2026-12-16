import 'dart:convert';

import 'package:zephyr/database/db.dart';
import 'package:zephyr/database/repo_json.dart';
import 'package:zephyr/database/repositories/comic_chapter_read_mark_repository.dart';
import 'package:zephyr/object_box/model.dart';
import 'package:zephyr/src/rust/api/database.dart' as rust;

class SqliteComicChapterReadMarkRepository
    implements ComicChapterReadMarkRepository {
  final BreezeDatabase db;

  const SqliteComicChapterReadMarkRepository(this.db);

  static const String table = ComicChapterReadMarkRepository.table;

  @override
  Future<ComicChapterReadMark?> getByKey(String uniqueKey) async =>
      decodeRecordJson(
        await rust.dbChapterReadMarksGetByKey(
          handle: db.activeHandle,
          uniqueKey: uniqueKey,
        ),
        ComicChapterReadMark.fromJson,
      );

  @override
  Future<List<ComicChapterReadMark>> listByComic({
    required String source,
    required String comicId,
  }) async => decodeRecordsJson(
    await rust.dbChapterReadMarksListByComic(
      handle: db.activeHandle,
      source: source,
      comicId: comicId,
    ),
    ComicChapterReadMark.fromJson,
  );

  @override
  Future<List<ComicChapterReadMark>> getAll() async => decodeRecordsJson(
    await rust.dbChapterReadMarksGetAll(handle: db.activeHandle),
    ComicChapterReadMark.fromJson,
  );

  @override
  Future<int> count() =>
      rust.dbChapterReadMarksCount(handle: db.activeHandle);

  @override
  Future<int> put(ComicChapterReadMark value) async {
    final id = await rust.dbChapterReadMarksPut(
      handle: db.activeHandle,
      recordJson: jsonEncode(value.toJson()),
    );
    value.id = id;
    return id;
  }

  @override
  Future<List<int>> putMany(List<ComicChapterReadMark> values) async {
    if (values.isEmpty) return const <int>[];
    final ids = await rust.dbChapterReadMarksPutMany(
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
      rust.dbChapterReadMarksRemoveAll(handle: db.activeHandle);
}
