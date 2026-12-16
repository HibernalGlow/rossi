import 'dart:convert';
import 'dart:io';

import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/src/rust/api/database.dart' as rust;

/// 在当前 isolate 内执行备份导入：单事务内清库并恢复全部表，失败回滚保留导入前数据。
///
/// 清表与恢复全部由 Rust（`breeze_core::db::repos::sync_backup`）在单个
/// SQLite 事务里完成；这里只读备份文件并把结果翻回强类型。
///
/// 返回备份里的全局设置（供调用方推回 `GlobalSettingStore`），备份没有全局
/// 设置时返回 null。
Future<GlobalSettingState?> restoreBackupDataInTransaction(
  int handle, {
  required String? dataJsonPath,
  required bool includeDownloads,
  required String deviceId,
}) async {
  final dataJson = dataJsonPath == null
      ? null
      : File(dataJsonPath).readAsStringSync();

  final restoredGlobalJson = await rust.dbRestoreBackupData(
    handle: handle,
    dataJson: dataJson,
    includeDownloads: includeDownloads,
    deviceId: deviceId,
  );
  if (restoredGlobalJson == null) return null;
  return GlobalSettingState.fromJson(
    jsonDecode(restoredGlobalJson) as Map<String, dynamic>,
  );
}
