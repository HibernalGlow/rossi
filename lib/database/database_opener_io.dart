/// 原生平台：按 [AppClientMode] 打开本地 SQLite 或远端数据层。
///
/// - [AppClientMode.local]：SQLite（含 schema 迁移与旧 ObjectBox 数据导入）；
/// - [AppClientMode.server]：`RemoteDatabase`，数据与插件执行都在 `breeze-server`。
library;

import 'package:zephyr/config/client_mode/app_client_mode.dart';
import 'package:zephyr/database/database.dart';
import 'package:zephyr/database/sqlite_database.dart';
import 'package:zephyr/network/server/remote_database.dart';

/// 打开数据库。
///
/// 服务端不可用时 [RemoteDatabase.open] 抛 `RemoteServerUnavailable`，
/// 由 `main.dart` 展示服务器设置页（页内可切回纯本地模式）。
Future<Database> openDatabase({
  required String path,
  required String legacyObjectBoxDir,
  bool archiveLegacyData = false,
  String storageMode = 'private_pending_freya',
  String? freyaRoot,
  AppClientMode? mode,
}) {
  final target = mode ?? AppClientModeStore.mode;
  if (target == AppClientMode.server) {
    return RemoteDatabase.open(overrideUrl: AppClientModeStore.serverUrl);
  }
  return SqliteDatabase.open(
    path: path,
    legacyObjectBoxDir: legacyObjectBoxDir,
    archiveLegacyData: archiveLegacyData,
    storageMode: storageMode,
    freyaRoot: freyaRoot,
  );
}
