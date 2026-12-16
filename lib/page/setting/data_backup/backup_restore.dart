import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/database/database.dart';

/// 将旧 ObjectBox 命名的备份文件交给数据库门面恢复。
///
/// SQLite schema、清表、数据解析与写回由 Rust 数据库实现统一处理。
Future<GlobalSettingState?> importBackupData(
  Database db, {
  required String? dataJsonPath,
  required bool includeDownloads,
  required String deviceId,
}) => db.restoreBackupData(
  dataJsonPath: dataJsonPath,
  includeDownloads: includeDownloads,
  deviceId: deviceId,
);
