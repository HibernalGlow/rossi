import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:zephyr/database/database.dart';
import 'package:zephyr/main.dart' as app;
import 'package:zephyr/src/rust/api/simple.dart';
import 'package:zephyr/util/storage/get_path.dart';

const _startupDatabaseSnapshotFileName = 'database_snapshot.br';

/// 启动时异步生成数据库快照（Brotli 压缩）。
///
/// 全库读取、JSON 编码、压缩与落盘都在 worker 池内完成。
Future<void> saveStartupDatabaseSnapshot() async {
  try {
    final snapshotPath = p.join(
      await getFilePath(),
      _startupDatabaseSnapshotFileName,
    );
    await app.database.runInWorkerWithDb(
      (db) => _writeSnapshotInWorker(db, snapshotPath),
    );
    app.logger.i('数据库启动快照已更新：$snapshotPath');
  } catch (error, stackTrace) {
    app.logger.e('更新数据库启动快照失败', error: error, stackTrace: stackTrace);
  }
}

Future<void> _writeSnapshotInWorker(Database db, String path) async {
  final json = await db.collectAllDataJson();
  final compressed = await compressExtreme(data: utf8.encode(json));
  await File(path).writeAsBytes(compressed, flush: true);
}
