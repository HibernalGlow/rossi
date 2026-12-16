/// 完整 C/S 模式的整库备份文件适配层。
///
/// 注：因精力问题，服务端（`breeze-server`）与 Web / C/S 模式目前暂停推进，
/// 现有代码暂作保留。
///
/// 备份数据本身来自 `breeze-server`（`GET /api/v1/backup/export` 与
/// `POST /api/v1/backup/import`），这里只负责浏览器 / 原生两端「拿到字节」与
/// 「放下字节」的差异：
///
/// - Web：导出交给 `lib/util/file` 的浏览器下载（`package:web`，WASM 安全），
///   导入用 `file_selector` 的 `openFile` + `XFile.readAsBytes()`；
/// - 原生：导出优先 `getSaveLocation` 让用户选位置，移动端没有「另存为」时退化
///   到应用下载目录；导入直接读用户选中的文件路径。
///
/// 测试可以通过 [ServerBackupFiles.debugOverride] 换成内存实现，避免真的碰
/// 文件对话框与文件系统。
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:path/path.dart' as p;
import 'package:zephyr/util/file/web_file_download.dart';
import 'package:zephyr/util/platform/platform_compat.dart';
import 'package:zephyr/util/storage/get_path.dart';

/// 备份文件的类型过滤器（导出另存为与导入选择共用）。
const XTypeGroup kServerBackupTypeGroup = XTypeGroup(
  label: 'json',
  extensions: <String>['json'],
  mimeTypes: <String>['application/json'],
  uniformTypeIdentifiers: <String>['public.json'],
);

/// 服务端备份建议文件名。
///
/// 正常情况服务端已经在 `Content-Disposition` 里给了
/// `Breeze-backup-<ms>.json`；这里只兜底空名字与丢扩展名的情况。
String serverBackupFileName(String raw, {required int timestampMs}) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return 'Breeze-backup-$timestampMs.json';
  return trimmed.toLowerCase().endsWith('.json') ? trimmed : '$trimmed.json';
}

/// 用户选中的备份文件：文件名 + 已读入内存的字节。
class PickedServerBackup {
  const PickedServerBackup({required this.fileName, required this.bytes});

  final String fileName;
  final Uint8List bytes;

  int get length => bytes.length;
}

/// 导出结果。
enum ServerBackupExportStatus {
  /// 已触发起浏览器下载（Web）。
  browserDownload,

  /// 已写入 [ServerBackupExport.path]。
  saved,

  /// 用户取消，或平台不支持下载。
  cancelled,
}

/// 一次导出的落点。
class ServerBackupExport {
  const ServerBackupExport._(this.status, [this.path]);

  const ServerBackupExport.browserDownload()
    : this._(ServerBackupExportStatus.browserDownload);

  const ServerBackupExport.saved(String path)
    : this._(ServerBackupExportStatus.saved, path);

  const ServerBackupExport.cancelled()
    : this._(ServerBackupExportStatus.cancelled);

  final ServerBackupExportStatus status;

  /// 保存到文件时的绝对路径；其他情况为 null。
  final String? path;
}

/// 服务端备份的文件选择 / 落盘 / 浏览器下载。
class ServerBackupFiles {
  const ServerBackupFiles();

  /// 测试注入点；非空时代替真实实现。
  static ServerBackupFiles? debugOverride;

  static ServerBackupFiles get instance =>
      debugOverride ?? const ServerBackupFiles();

  /// 让用户选一个 `.json` 备份并读成字节；用户取消返回 null。
  Future<PickedServerBackup?> pickBackup() async {
    final file = await openFile(
      acceptedTypeGroups: const <XTypeGroup>[kServerBackupTypeGroup],
    );
    if (file == null) return null;
    // Web 的 XFile 只有 `readAsBytes`；原生直接按路径读，避免多一份拷贝。
    final bytes = isWeb
        ? await file.readAsBytes()
        : await File(file.path).readAsBytes();
    final name = file.name.trim();
    return PickedServerBackup(
      fileName: name.isEmpty ? p.basename(file.path) : name,
      bytes: bytes,
    );
  }

  /// 导出字节：Web 触发浏览器下载，原生落盘到用户选择的位置。
  Future<ServerBackupExport> saveExport(
    Uint8List bytes,
    String fileName,
  ) async {
    if (isWeb) {
      final started = downloadBytesInBrowser(
        bytes,
        fileName,
        mimeType: 'application/json',
      );
      return started
          ? const ServerBackupExport.browserDownload()
          : const ServerBackupExport.cancelled();
    }

    String? path;
    try {
      final location = await getSaveLocation(
        suggestedName: fileName,
        acceptedTypeGroups: const <XTypeGroup>[kServerBackupTypeGroup],
      );
      if (location == null) return const ServerBackupExport.cancelled();
      path = location.path;
    } on UnimplementedError {
      // Android / iOS 没有「另存为」对话框，退化到应用下载目录。
      path = null;
    }

    final target = path ?? p.join(await getDownloadPath(), fileName);
    await File(target).writeAsBytes(bytes, flush: true);
    return ServerBackupExport.saved(target);
  }
}
