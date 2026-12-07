import 'package:zephyr/database/db.dart';
import 'package:zephyr/database/migration/objectbox_import.dart';
import 'package:zephyr/database/schema.dart';

const int currentSchemaVersion = 5;

class DatabaseIncompatibleException implements Exception {
  const DatabaseIncompatibleException(this.message);

  final String message;

  @override
  String toString() => 'DatabaseIncompatibleException: $message';
}

/// 打开应用数据库：建表/索引 → 校验版本 → 一次性导入旧 ObjectBox 数据。
Future<BreezeDatabase> openAppDatabase({
  required String path,
  required String legacyObjectBoxDir,
  bool archiveLegacyData = false,
  String storageMode = 'private_pending_freya',
  String? freyaRoot,
}) async {
  final db = await BreezeDatabase.open(path);
  try {
    await _ensureSchema(db, storageMode: storageMode, freyaRoot: freyaRoot);
    await ensureObjectBoxImport(
      db,
      legacyObjectBoxDir,
      archiveLegacyData: archiveLegacyData,
    );
    return db;
  } catch (_) {
    await db.close();
    rethrow;
  }
}

Future<void> _ensureSchema(
  BreezeDatabase db, {
  String storageMode = 'private_pending_freya',
  String? freyaRoot,
}) async {
  final rows = await db.query('PRAGMA user_version');
  final version = rows.isEmpty
      ? 0
      : (rows.first['user_version'] as num?)?.toInt() ?? 0;
  if (version == 0) {
    await db.executeScript(databaseSchemaSql);
    await _stampFreyaMeta(db, storageMode: storageMode, freyaRoot: freyaRoot);
    return;
  }
  if (version > currentSchemaVersion) {
    throw DatabaseIncompatibleException(
      'SQLite schema v$version is newer than app v$currentSchemaVersion',
    );
  }
  // 按版本顺序执行 migration，每一步都自己推进 user_version。
  if (version < 2) {
    await db.executeScript('''
ALTER TABLE "PluginScript" ADD COLUMN "scriptUpdatedAt" INTEGER NOT NULL DEFAULT 0;
UPDATE "PluginScript" SET "scriptUpdatedAt" = COALESCE(
  (SELECT "updatedAt" FROM "PluginInfo" WHERE "PluginInfo"."uuid" = "PluginScript"."uuid"),
  0
) WHERE "scriptUpdatedAt" = 0;
PRAGMA user_version = 2;
''');
  }
  if (version < 3) {
    final columns = await db.query('PRAGMA table_info("ComicFolder")');
    final hasCoverColumn = columns.any(
      (row) => row['name'] == 'coverComicUniqueKey',
    );
    await db.executeScript('''
${hasCoverColumn ? '' : 'ALTER TABLE "ComicFolder" ADD COLUMN "coverComicUniqueKey" TEXT;'}
PRAGMA user_version = 3;
''');
  }
  if (version < 4) {
    await db.executeScript('''
CREATE TABLE IF NOT EXISTS "ComicChapterReadMark" (
  "id" INTEGER PRIMARY KEY AUTOINCREMENT,
  "uniqueKey" TEXT NOT NULL DEFAULT '',
  "source" TEXT NOT NULL DEFAULT '',
  "comicId" TEXT NOT NULL DEFAULT '',
  "chapterId" TEXT NOT NULL DEFAULT '',
  "chapterOrder" INTEGER NOT NULL DEFAULT 0,
  "markedRead" INTEGER NOT NULL DEFAULT 0,
  "updatedAt" INTEGER NOT NULL DEFAULT 0,
  "deleted" INTEGER NOT NULL DEFAULT 0,
  "schemaVersion" INTEGER NOT NULL DEFAULT 1
);
CREATE UNIQUE INDEX IF NOT EXISTS "ux_ComicChapterReadMark_uniqueKey" ON "ComicChapterReadMark" ("uniqueKey");
CREATE INDEX IF NOT EXISTS "ix_ComicChapterReadMark_source" ON "ComicChapterReadMark" ("source");
CREATE INDEX IF NOT EXISTS "ix_ComicChapterReadMark_comicId" ON "ComicChapterReadMark" ("comicId");
PRAGMA user_version = 4;
''');
  }
  if (version < 5) {
    await db.executeScript('''
CREATE TABLE IF NOT EXISTS app_meta (key TEXT PRIMARY KEY, value TEXT NOT NULL);
''');
    await _stampFreyaMeta(db, storageMode: storageMode, freyaRoot: freyaRoot);
    await db.executeScript('PRAGMA user_version = 5;');
    return;
  }
  await _stampFreyaMeta(db, storageMode: storageMode, freyaRoot: freyaRoot);
}

Future<void> _stampFreyaMeta(
  BreezeDatabase db, {
  required String storageMode,
  String? freyaRoot,
}) async {
  final entries = <String, String>{
    'freya.layout_version': '1',
    'freya.project': 'rossi',
    'freya.data_version': '2',
    'freya.schema_version': '$currentSchemaVersion',
    'freya.storage_mode': storageMode,
    if (freyaRoot != null && freyaRoot.isNotEmpty) 'freya.root': freyaRoot,
  };
  for (final entry in entries.entries) {
    await db.execute(
      'INSERT INTO app_meta(key, value) VALUES(?, ?) '
      'ON CONFLICT(key) DO UPDATE SET value = excluded.value',
      <Object?>[entry.key, entry.value],
    );
  }
}
