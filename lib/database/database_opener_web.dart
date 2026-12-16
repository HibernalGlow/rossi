/// Web：打开远端数据层（连 `breeze-server`）。
///
/// 注：因精力问题，Web 瘦客户端与服务端（`breeze-server`）C/S 模式目前暂停推进，
/// 现有代码暂作保留。
///
/// 本地路径参数在 Web 上没有意义，这里只按「已保存的服务器地址 → 同源地址」
/// 的顺序确定 `serverUrl`，探活成功后返回 [RemoteDatabase]。
library;

import 'package:zephyr/config/client_mode/app_client_mode.dart';
import 'package:zephyr/database/database.dart';
import 'package:zephyr/network/server/remote_database.dart';

/// 打开远端数据库。
///
/// [path] / [legacyObjectBoxDir] / [mode] 只为了与原生实现签名一致，Web 上忽略
/// （浏览器恒为服务端模式，只有 `RemoteDatabase` 这一种实现）。
Future<Database> openDatabase({
  required String path,
  required String legacyObjectBoxDir,
  bool archiveLegacyData = false,
  String storageMode = 'private_pending_freya',
  String? freyaRoot,
  AppClientMode? mode,
}) {
  return RemoteDatabase.open();
}
