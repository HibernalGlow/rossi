import 'package:zephyr/database/db.dart';
import 'package:zephyr/database/db_read.dart';
import 'package:zephyr/database/row_codec.dart';
import 'package:zephyr/object_box/model.dart';
import 'package:zephyr/object_box/model_json_codec.dart';

const _preferenceInsert =
    'INSERT INTO "ComicReadPreference" '
    '("uniqueKey","source","comicId","readMode","updatedAt","deleted",'
    '"overridesJson") VALUES (?,?,?,?,?,?,?)';

const _preferenceUpsert =
    'INSERT INTO "ComicReadPreference" '
    '("id","uniqueKey","source","comicId","readMode","updatedAt","deleted",'
    '"overridesJson") VALUES (?,?,?,?,?,?,?,?) '
    'ON CONFLICT("id") DO UPDATE SET '
    '"uniqueKey"=excluded."uniqueKey","source"=excluded."source",'
    '"comicId"=excluded."comicId","readMode"=excluded."readMode",'
    '"updatedAt"=excluded."updatedAt","deleted"=excluded."deleted",'
    '"overridesJson"=excluded."overridesJson"';

class ComicReadPreferenceRepository {
  final BreezeDatabase db;

  const ComicReadPreferenceRepository(this.db);

  static const String table = 'ComicReadPreference';

  Future<ComicReadPreference?> getByKey(String uniqueKey) => runDbRead(
    db,
    sql: 'SELECT * FROM "ComicReadPreference" WHERE "uniqueKey" = ? LIMIT 1',
    params: <Object?>[uniqueKey],
    decode: _decodeFirst,
  );

  Future<List<ComicReadPreference>> getAll() => runDbRead(
    db,
    sql: 'SELECT * FROM "ComicReadPreference" ORDER BY "id"',
    decode: _decodeAll,
  );

  Future<List<ComicReadPreference>> listActive() => runDbRead(
    db,
    sql:
        'SELECT * FROM "ComicReadPreference" WHERE "deleted" = 0 '
        'ORDER BY "id"',
    decode: _decodeAll,
  );

  Future<int> count() => runDbRead(
    db,
    sql: 'SELECT COUNT(*) AS c FROM "ComicReadPreference"',
    decode: countFromRows,
  );

  Future<int> put(ComicReadPreference value) async {
    if (value.id > 0) {
      await db.execute(_preferenceUpsert, _params(value, includeId: true));
      return value.id;
    }
    final result = await db.execute(
      _preferenceInsert,
      _params(value, includeId: false),
    );
    value.id = result.lastInsertId;
    return value.id;
  }

  Future<List<int>> putMany(List<ComicReadPreference> values) async {
    if (values.isEmpty) return const <int>[];
    return db.transaction((tx) async {
      final ids = <int>[];
      for (final value in values) {
        ids.add(await _putInTx(tx, value));
      }
      return ids;
    });
  }

  Future<int> removeAll() async {
    final result = await db.execute('DELETE FROM "ComicReadPreference"');
    return result.changes;
  }

  Future<int> _putInTx(DbTransaction tx, ComicReadPreference value) async {
    if (value.id > 0) {
      await tx.execute(_preferenceUpsert, _params(value, includeId: true));
      return value.id;
    }
    final result = await tx.execute(
      _preferenceInsert,
      _params(value, includeId: false),
    );
    value.id = result.lastInsertId;
    return value.id;
  }

  List<Object?> _params(ComicReadPreference v, {required bool includeId}) {
    return <Object?>[
      if (includeId) v.id,
      v.uniqueKey,
      v.source,
      v.comicId,
      v.readMode,
      dateToDb(v.updatedAt),
      boolToDb(v.deleted),
      jsonObjectToField(v.overrides),
    ];
  }

  static ComicReadPreference _decodeRow(Map<String, dynamic> row) {
    return ComicReadPreference.fromJson(
      normalizeRow(
        withDefaultId(row),
        dates: const <String>{'updatedAt'},
        bools: const <String>{'deleted'},
      ),
    );
  }

  static List<ComicReadPreference> _decodeAll(
    List<Map<String, dynamic>> rows,
  ) => rows.map(_decodeRow).toList();

  static ComicReadPreference? _decodeFirst(List<Map<String, dynamic>> rows) =>
      rows.isEmpty ? null : _decodeRow(rows.first);
}

const _chapterInsert =
    'INSERT INTO "ComicReadChapter" '
    '("uniqueKey","source","comicId","chapterId","chapterTitle",'
    '"chapterOrder","readAt","updatedAt") VALUES (?,?,?,?,?,?,?,?)';

const _chapterUpsert =
    'INSERT INTO "ComicReadChapter" '
    '("id","uniqueKey","source","comicId","chapterId","chapterTitle",'
    '"chapterOrder","readAt","updatedAt") VALUES (?,?,?,?,?,?,?,?,?) '
    'ON CONFLICT("id") DO UPDATE SET '
    '"uniqueKey"=excluded."uniqueKey","source"=excluded."source",'
    '"comicId"=excluded."comicId","chapterId"=excluded."chapterId",'
    '"chapterTitle"=excluded."chapterTitle",'
    '"chapterOrder"=excluded."chapterOrder","readAt"=excluded."readAt",'
    '"updatedAt"=excluded."updatedAt"';

class ComicReadChapterRepository {
  final BreezeDatabase db;

  const ComicReadChapterRepository(this.db);

  static const String table = 'ComicReadChapter';

  Future<ComicReadChapter?> getByKey(String uniqueKey) => runDbRead(
    db,
    sql: 'SELECT * FROM "ComicReadChapter" WHERE "uniqueKey" = ? LIMIT 1',
    params: <Object?>[uniqueKey],
    decode: _decodeFirst,
  );

  Future<List<ComicReadChapter>> listByComic({
    required String source,
    required String comicId,
  }) => runDbRead(
    db,
    sql:
        'SELECT * FROM "ComicReadChapter" WHERE "source" = ? AND '
        '"comicId" = ? ORDER BY "chapterOrder", "id"',
    params: <Object?>[source, comicId],
    decode: _decodeAll,
  );

  Future<List<ComicReadChapter>> getAll() => runDbRead(
    db,
    sql: 'SELECT * FROM "ComicReadChapter" ORDER BY "id"',
    decode: _decodeAll,
  );

  Future<int> count() => runDbRead(
    db,
    sql: 'SELECT COUNT(*) AS c FROM "ComicReadChapter"',
    decode: countFromRows,
  );

  Future<int> put(ComicReadChapter value) async {
    if (value.id > 0) {
      await db.execute(_chapterUpsert, _params(value, includeId: true));
      return value.id;
    }
    final result = await db.execute(
      _chapterInsert,
      _params(value, includeId: false),
    );
    value.id = result.lastInsertId;
    return value.id;
  }

  Future<List<int>> putMany(List<ComicReadChapter> values) async {
    if (values.isEmpty) return const <int>[];
    return db.transaction((tx) async {
      final ids = <int>[];
      for (final value in values) {
        ids.add(await _putInTx(tx, value));
      }
      return ids;
    });
  }

  Future<int> removeAll() async {
    final result = await db.execute('DELETE FROM "ComicReadChapter"');
    return result.changes;
  }

  Future<int> _putInTx(DbTransaction tx, ComicReadChapter value) async {
    if (value.id > 0) {
      await tx.execute(_chapterUpsert, _params(value, includeId: true));
      return value.id;
    }
    final result = await tx.execute(
      _chapterInsert,
      _params(value, includeId: false),
    );
    value.id = result.lastInsertId;
    return value.id;
  }

  List<Object?> _params(ComicReadChapter v, {required bool includeId}) {
    return <Object?>[
      if (includeId) v.id,
      v.uniqueKey,
      v.source,
      v.comicId,
      v.chapterId,
      v.chapterTitle,
      v.chapterOrder,
      dateToDb(v.readAt),
      dateToDb(v.updatedAt),
    ];
  }

  static ComicReadChapter _decodeRow(Map<String, dynamic> row) {
    return ComicReadChapter.fromJson(
      normalizeRow(
        withDefaultId(row),
        dates: const <String>{'readAt', 'updatedAt'},
      ),
    );
  }

  static List<ComicReadChapter> _decodeAll(List<Map<String, dynamic>> rows) =>
      rows.map(_decodeRow).toList();

  static ComicReadChapter? _decodeFirst(List<Map<String, dynamic>> rows) =>
      rows.isEmpty ? null : _decodeRow(rows.first);
}

const _markInsert =
    'INSERT INTO "ComicChapterReadMark" '
    '("uniqueKey","source","comicId","chapterId","chapterOrder",'
    '"markedRead","updatedAt","deleted","schemaVersion") '
    'VALUES (?,?,?,?,?,?,?,?,?) '
    'ON CONFLICT("uniqueKey") DO UPDATE SET '
    '"source"=excluded."source","comicId"=excluded."comicId",'
    '"chapterId"=excluded."chapterId","chapterOrder"=excluded."chapterOrder",'
    '"markedRead"=excluded."markedRead","updatedAt"=excluded."updatedAt",'
    '"deleted"=excluded."deleted","schemaVersion"=excluded."schemaVersion"';

const _markUpsert =
    'INSERT INTO "ComicChapterReadMark" '
    '("id","uniqueKey","source","comicId","chapterId","chapterOrder",'
    '"markedRead","updatedAt","deleted","schemaVersion") '
    'VALUES (?,?,?,?,?,?,?,?,?,?) '
    'ON CONFLICT("id") DO UPDATE SET '
    '"uniqueKey"=excluded."uniqueKey","source"=excluded."source",'
    '"comicId"=excluded."comicId","chapterId"=excluded."chapterId",'
    '"chapterOrder"=excluded."chapterOrder",'
    '"markedRead"=excluded."markedRead","updatedAt"=excluded."updatedAt",'
    '"deleted"=excluded."deleted","schemaVersion"=excluded."schemaVersion"';

class ComicChapterReadMarkRepository {
  final BreezeDatabase db;

  const ComicChapterReadMarkRepository(this.db);

  static const String table = 'ComicChapterReadMark';

  Future<ComicChapterReadMark?> getByKey(String uniqueKey) => runDbRead(
    db,
    sql: 'SELECT * FROM "ComicChapterReadMark" WHERE "uniqueKey" = ? LIMIT 1',
    params: <Object?>[uniqueKey],
    decode: _decodeFirst,
  );

  Future<List<ComicChapterReadMark>> listByComic({
    required String source,
    required String comicId,
  }) => runDbRead(
    db,
    sql:
        'SELECT * FROM "ComicChapterReadMark" WHERE "source" = ? AND '
        '"comicId" = ? ORDER BY "chapterOrder", "id"',
    params: <Object?>[source, comicId],
    decode: _decodeAll,
  );

  Future<List<ComicChapterReadMark>> getAll() => runDbRead(
    db,
    sql: 'SELECT * FROM "ComicChapterReadMark" ORDER BY "id"',
    decode: _decodeAll,
  );

  Future<int> count() => runDbRead(
    db,
    sql: 'SELECT COUNT(*) AS c FROM "ComicChapterReadMark"',
    decode: countFromRows,
  );

  Future<int> put(ComicChapterReadMark value) async {
    if (value.id > 0) {
      await db.execute(_markUpsert, _params(value, includeId: true));
      return value.id;
    }
    final result = await db.execute(
      _markInsert,
      _params(value, includeId: false),
    );
    value.id = result.lastInsertId;
    return value.id;
  }

  Future<List<int>> putMany(List<ComicChapterReadMark> values) async {
    if (values.isEmpty) return const <int>[];
    return db.transaction((tx) async {
      final ids = <int>[];
      for (final value in values) {
        ids.add(await _putInTx(tx, value));
      }
      return ids;
    });
  }

  Future<int> removeAll() async {
    final result = await db.execute('DELETE FROM "ComicChapterReadMark"');
    return result.changes;
  }

  Future<int> _putInTx(DbTransaction tx, ComicChapterReadMark value) async {
    if (value.id > 0) {
      await tx.execute(_markUpsert, _params(value, includeId: true));
      return value.id;
    }
    final result = await tx.execute(
      _markInsert,
      _params(value, includeId: false),
    );
    value.id = result.lastInsertId;
    return value.id;
  }

  List<Object?> _params(ComicChapterReadMark v, {required bool includeId}) {
    return <Object?>[
      if (includeId) v.id,
      v.uniqueKey,
      v.source,
      v.comicId,
      v.chapterId,
      v.chapterOrder,
      boolToDb(v.markedRead),
      dateToDb(v.updatedAt),
      boolToDb(v.deleted),
      v.schemaVersion,
    ];
  }

  static ComicChapterReadMark _decodeRow(Map<String, dynamic> row) {
    return ComicChapterReadMark.fromJson(
      normalizeRow(
        withDefaultId(row),
        dates: const <String>{'updatedAt'},
        bools: const <String>{'markedRead', 'deleted'},
      ),
    );
  }

  static List<ComicChapterReadMark> _decodeAll(
    List<Map<String, dynamic>> rows,
  ) => rows.map(_decodeRow).toList();

  static ComicChapterReadMark? _decodeFirst(List<Map<String, dynamic>> rows) =>
      rows.isEmpty ? null : _decodeRow(rows.first);
}
