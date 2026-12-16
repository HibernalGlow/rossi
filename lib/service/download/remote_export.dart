/// 从 `breeze-server` 流式导出已下载漫画。
///
/// 注：因精力问题，服务端（`breeze-server`）与 Web / C/S 模式目前暂停推进，
/// 现有代码暂作保留。
///
/// 服务端把整本漫画打成 Store 模式 ZIP（`metadata.json` + `chapters.json` +
/// `<序号> - <章节标题>/<页序号>.<扩展名>`），所以客户端只需要：
///
/// - [ExportType.zip]：把字节流直接写到目标文件，**不再逐张下载图片**；
/// - [ExportType.folder]：先落临时 ZIP，再用 `extractComicArchive` 解压。
///
/// 这里不碰 Toast / UI，方便单测直接跑。
library;

import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:zephyr/main.dart';
import 'package:zephyr/network/server/breeze_server_client.dart';
import 'package:zephyr/service/download/download_asset_store.dart';
import 'package:zephyr/src/rust/api/comic_archive.dart';
import 'package:zephyr/type/enum.dart';
import 'package:zephyr/util/storage/get_path.dart';

/// 服务端导出结果。
class ServerExportResult {
  const ServerExportResult({
    required this.path,
    required this.title,
    required this.type,
  });

  /// 产物路径：ZIP 是文件路径，文件夹模式是目录路径。
  final String path;

  /// 展示用标题（去掉压缩包扩展名）。
  final String title;

  final ExportType type;
}

/// 把服务端的下载库导出到本地。
///
/// [exportPath] 为空时落到应用的默认下载目录；文件 / 目录重名时追加序号，
/// 不覆盖用户历史导出。
Future<ServerExportResult> exportServerComic({
  required BreezeServerClient client,
  required String source,
  required String comicId,
  required ExportType type,
  String? exportPath,
  List<String> chapters = const <String>[],
}) async {
  final response = await client.openExportStream(
    source: source,
    comicId: comicId,
    format: 'zip',
    chapters: chapters,
  );
  final fileName =
      fileNameFromContentDisposition(response.headers['content-disposition']) ??
      '$comicId.zip';
  final baseName = stripArchiveExtension(fileName);
  final targetRoot = exportPath ?? await createDownloadDir();
  final isFolder = type == ExportType.folder;
  // ZIP 模式保留扩展名（服务端已去掉，这里补回来）；文件夹模式用纯标题。
  final targetName = uniqueExportName(
    isFolder ? baseName : '$baseName.zip',
    targetRoot,
  );
  final displayTitle = stripArchiveExtension(targetName);

  if (isFolder) {
    final temporaryZip = p.join(
      Directory.systemTemp.path,
      'breeze_server_export_${DateTime.now().microsecondsSinceEpoch}.zip',
    );
    try {
      await writeStreamToFile(response.stream, temporaryZip);
      final comicDir = p.join(targetRoot, targetName);
      final directory = Directory(comicDir);
      if (await directory.exists()) {
        await directory.delete(recursive: true);
      }
      await directory.create(recursive: true);
      await extractComicArchive(
        archivePath: temporaryZip,
        extractDir: comicDir,
      );
      return ServerExportResult(
        path: comicDir,
        title: displayTitle,
        type: type,
      );
    } finally {
      try {
        final temporaryFile = File(temporaryZip);
        if (await temporaryFile.exists()) await temporaryFile.delete();
      } catch (e) {
        logger.w('清理服务端导出临时文件失败: $temporaryZip', error: e);
      }
    }
  }

  final zipPath = p.join(targetRoot, targetName);
  await writeStreamToFile(response.stream, zipPath);
  return ServerExportResult(path: zipPath, title: displayTitle, type: type);
}

/// 把字节流原子写到 [targetPath]（先写 `.part`，成功后提交）。
Future<void> writeStreamToFile(
  Stream<List<int>> stream,
  String targetPath,
) async {
  await DownloadAssetStore.ensureParentDirectory(targetPath);
  final temporaryPath = '$targetPath.part';
  final sink = File(temporaryPath).openWrite();
  try {
    await stream.pipe(sink);
  } catch (e) {
    try {
      await sink.close();
    } catch (_) {
      // 关闭失败时保持原始异常。
    }
    try {
      final temporaryFile = File(temporaryPath);
      if (await temporaryFile.exists()) await temporaryFile.delete();
    } catch (_) {
      // 清理失败不掩盖原始异常。
    }
    rethrow;
  }
  final temporaryFile = File(temporaryPath);
  if (!await temporaryFile.exists() || await temporaryFile.length() <= 0) {
    try {
      if (await temporaryFile.exists()) await temporaryFile.delete();
    } catch (_) {
      // 忽略清理失败。
    }
    throw StateError('服务端导出返回空数据: $targetPath');
  }
  await DownloadAssetStore.commitTemporaryFile(temporaryPath, targetPath);
}

/// 目标目录里已存在同名文件 / 目录时追加 ` (2)`。
String uniqueExportName(String baseName, String directory) {
  final safeBase = baseName.trim().isEmpty ? 'comic' : baseName.trim();
  final extension = p.extension(safeBase);
  final stem = extension.isEmpty
      ? safeBase
      : safeBase.substring(0, safeBase.length - extension.length);
  var candidate = safeBase;
  var index = 2;
  while (File(p.join(directory, candidate)).existsSync() ||
      Directory(p.join(directory, candidate)).existsSync()) {
    candidate = '$stem ($index)$extension';
    index++;
  }
  return candidate;
}

/// 去掉 `.zip` / `.cbz` 扩展名。
String stripArchiveExtension(String fileName) {
  final lower = fileName.toLowerCase();
  for (final extension in const <String>['.zip', '.cbz']) {
    if (lower.endsWith(extension)) {
      return fileName.substring(0, fileName.length - extension.length);
    }
  }
  return fileName;
}

/// 从 `Content-Disposition` 里取文件名，支持 `filename*` / `filename="…"` / 裸值。
String? fileNameFromContentDisposition(String? header) {
  final raw = header?.trim() ?? '';
  if (raw.isEmpty) return null;
  final utf8Match = RegExp(
    r"filename\*=UTF-8''([^;]+)",
    caseSensitive: false,
  ).firstMatch(raw);
  if (utf8Match != null) {
    final encoded = utf8Match.group(1)!.trim();
    try {
      return Uri.decodeComponent(encoded);
    } catch (_) {
      return encoded;
    }
  }
  final quoted = RegExp(
    r'filename="([^"]+)"',
    caseSensitive: false,
  ).firstMatch(raw);
  if (quoted != null) return quoted.group(1)!.trim();
  final bare = RegExp(
    r'filename=([^;]+)',
    caseSensitive: false,
  ).firstMatch(raw);
  return bare?.group(1)?.trim();
}
