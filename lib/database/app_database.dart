import 'package:zephyr/database/database_errors.dart';
import 'package:zephyr/database/db.dart';
import 'package:zephyr/database/migration/objectbox_import.dart';
import 'package:zephyr/src/rust/api/database.dart' as rust;

export 'package:zephyr/database/database_errors.dart'
    show DatabaseIncompatibleException, currentSchemaVersion;

/// 打开应用数据库：建表/迁移 → 校验版本 → 一次性导入旧 ObjectBox 数据。
///
/// 建表脚本、迁移分支与版本判定都在 Rust（`breeze_core::db::schema`），这里
/// 只负责把「库比应用新」翻译成 Dart 异常，并串起旧数据导入。
Future<BreezeDatabase> openAppDatabase({
  required String path,
  required String legacyObjectBoxDir,
  bool archiveLegacyData = false,
  String storageMode = 'private_pending_freya',
  String? freyaRoot,
}) async {
  final db = await BreezeDatabase.open(path);
  try {
    await _ensureSchema(db);
    await _stampFreyaMeta(db, storageMode: storageMode, freyaRoot: freyaRoot);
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

Future<void> _ensureSchema(BreezeDatabase db) async {
  final version = await rust.dbSchemaVersion(handle: db.activeHandle);
  if (version > currentSchemaVersion) {
    throw DatabaseIncompatibleException(
      'SQLite schema v$version is newer than app v$currentSchemaVersion',
    );
  }
  await rust.dbEnsureSchema(handle: db.activeHandle);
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
