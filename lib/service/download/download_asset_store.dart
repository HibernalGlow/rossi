import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as file_path;
import 'package:zephyr/service/app_identity/freya_paths.dart';
import 'package:zephyr/service/download/breeze_download_reader.dart';
import 'package:zephyr/src/rust/api/simple.dart';
import 'package:zephyr/type/enum.dart';
import 'package:zephyr/util/storage/get_path.dart';
import 'package:zephyr/main.dart';

/// 资产在本地磁盘上的候选位置。
///
/// 新文件只写入 [canonicalDownload]；其余位置仅用于兼容已经存在的文件。
enum DownloadAssetLocation { canonicalDownload, legacyDownload, canonicalCache }

class DownloadAssetCandidate {
  const DownloadAssetCandidate({required this.path, required this.location});

  final String path;
  final DownloadAssetLocation location;
}

/// 下载/缓存图片的统一路径解析器和文件落盘工具。
class DownloadAssetStore {
  DownloadAssetStore({
    required String from,
    required String path,
    required String cartoonId,
    required String chapterId,
    String storageChapterId = '',
    required this.pictureType,
  }) : from = from.trim(),
       path = path.trim(),
       cartoonId = cartoonId.trim(),
       chapterId = chapterId.trim(),
       storageChapterId = storageChapterId.trim();

  final String from;
  final String path;
  final String cartoonId;
  final String chapterId;
  final String storageChapterId;
  final PictureType pictureType;

  bool get isCover => pictureType == PictureType.cover;

  String get effectiveChapterId {
    return storageChapterId.isNotEmpty ? storageChapterId : chapterId;
  }

  /// 读取时可用的章节目录 key。
  ///
  /// 下载任务写入的是 storage key（插件未提供时对章节 id 做 hash），
  /// 而历史版本阅读器把原始章节 id 直接当作目录段写入过缓存与下载目录。
  /// 查找需要同时覆盖两者，写入仍只用 [effectiveChapterId]。
  List<String> get chapterKeyCandidates {
    final keys = <String>{effectiveChapterId};
    if (chapterId.isNotEmpty) keys.add(chapterId);
    return keys.toList();
  }

  /// 新布局只由 hash 片段组成，任何外部传入值都不会直接进入路径。
  Future<DownloadAssetCandidate> canonicalDownloadCandidate() async {
    return (await canonicalDownloadCandidates()).first;
  }

  Future<DownloadAssetCandidate> canonicalCacheCandidate() async {
    return (await canonicalCacheCandidates()).first;
  }

  /// 含全部章节 key 变体的下载目录候选，第一个是当前口径。
  Future<List<DownloadAssetCandidate>> canonicalDownloadCandidates() async {
    return _canonicalCandidates(
      await getDownloadPath(),
      DownloadAssetLocation.canonicalDownload,
    );
  }

  /// 含全部章节 key 变体的缓存目录候选，第一个是当前口径。
  Future<List<DownloadAssetCandidate>> canonicalCacheCandidates() async {
    return _canonicalCandidates(
      await getCachePath(),
      DownloadAssetLocation.canonicalCache,
    );
  }

  /// 仅返回下载目录中的候选项。第一个是新布局，后面是已确认存在过的旧布局。
  Future<List<DownloadAssetCandidate>> downloadCandidates() async {
    if (path.isEmpty) return const [];

    final root = await getDownloadPath();
    final normalizedPath = normalizeStoredAssetPath(path);
    final pathHash = encodePath(path: path);
    final normalizedPathHash = encodePath(path: normalizedPath);
    final cartoonHash = encodePath(path: cartoonId);
    final result = await canonicalDownloadCandidates();

    void addLegacy(String candidatePath) {
      if (isWithinRoot(root, candidatePath) &&
          !result.any((item) => item.path == candidatePath)) {
        result.add(
          DownloadAssetCandidate(
            path: candidatePath,
            location: DownloadAssetLocation.legacyDownload,
          ),
        );
      }
    }

    // c703e334 以前的编码布局：from 未 hash，且包含 original。
    for (final legacyChapterId in chapterKeyCandidates) {
      final encodedChapter = encodePath(path: legacyChapterId);
      addLegacy(
        _buildLegacyFilePath(
          root,
          encodedCartoon: cartoonHash,
          encodedChapter: encodedChapter,
          fileName: normalizedPathHash,
        ),
      );

      // 更早版本曾把原始文件扩展名拼接到文件名 hash 后面。
      final extension = file_path.extension(normalizedPath);
      if (extension.isNotEmpty) {
        addLegacy(
          _buildLegacyFilePath(
            root,
            encodedCartoon: cartoonHash,
            encodedChapter: encodedChapter,
            fileName: '$pathHash$extension',
          ),
        );
      }

      // 未编码的历史布局只使用安全的 basename，不让旧输入重新成为路径结构。
      addLegacy(
        _buildLegacyFilePath(
          root,
          cartoonSegment: cartoonId,
          chapterSegment: legacyChapterId,
          fileName: normalizedPath,
        ),
      );
    }

    return result;
  }

  String? _sharedPixivPageIndex() {
    if (pictureType != PictureType.page ||
        from != 'pixiv' ||
        storageChapterId != cartoonId ||
        !RegExp(r'^[1-9][0-9]*$').hasMatch(cartoonId)) {
      return null;
    }
    final page = RegExp('^${cartoonId}_p([0-9]+)\\.(jpg|png|webp|gif|mp4|webm)\$')
        .firstMatch(path);
    return page?[1];
  }

  /// Resolves the universal Freya shared slot name for static pages (`p0`),
  /// Pixiv Ugoira animations (`ugoira`), and generic videos (`video`).
  String? _sharedAssetSlot() {
    if (pictureType != PictureType.page ||
        from.isEmpty ||
        cartoonId.isEmpty ||
        storageChapterId != cartoonId) {
      return null;
    }
    final lower = path.toLowerCase();
    if (from == 'pixiv') {
      if (lower.startsWith('ugoira_') ||
          lower.contains('ptilo-ugoira') ||
          lower == '${cartoonId}_p0.gif') {
        return 'ugoira';
      }
      final page = _sharedPixivPageIndex();
      if (page != null) return 'p$page';
      return null;
    }
    if (lower.endsWith('.mp4') ||
        lower.endsWith('.webm') ||
        lower.endsWith('.mov') ||
        lower.endsWith('.mkv')) {
      return 'video';
    }
    final pageMatch = RegExp(r'_p([0-9]+)\.[a-z0-9]+$').firstMatch(lower);
    return pageMatch != null ? 'p${pageMatch[1]}' : 'p0';
  }

  /// Freya shared Pixiv originals are addressed by work ID and page index,
  /// not by the currently opened collection's logical chapter ID.
  String? sharedPixivPagePath(String extension) {
    final snapshot = currentFreyaRossiSnapshot;
    final root = snapshot?.sharedDownloadsDir;
    final pageIndex = _sharedPixivPageIndex();
    if (snapshot == null ||
        !snapshot.isActive ||
        root == null ||
        pageIndex == null) {
      return null;
    }
    return file_path.join(
      root,
      'pixiv',
      cartoonId,
      '${cartoonId}_p$pageIndex.$extension',
    );
  }

  /// Looks up an image, Pixiv Ugoira animation (`gif`/`mp4`/`webp`/`zip`), or
  /// generic video (`mp4`/`webm`/`mov`/`mkv`) registered in the universal Freya
  /// shared download index (`.freya/shared/metadata/downloads/<source>/<id>.json`),
  /// with backward-compatible fallback to `.freya/shared/metadata/pixiv_downloads/<id>.json`.
  Future<DownloadAssetCandidate?> findSharedIndexedPixivPage() async {
    final snapshot = currentFreyaRossiSnapshot;
    final metaRoot = snapshot?.sharedMetadataDir;
    final slot = _sharedAssetSlot();
    if (snapshot == null ||
        !snapshot.isActive ||
        metaRoot == null ||
        slot == null) {
      return null;
    }
    final universalIndex = File(
      file_path.join(metaRoot, 'downloads', from.toLowerCase(), '$cartoonId.json'),
    );
    try {
      if (await universalIndex.exists()) {
        final decoded = jsonDecode(await universalIndex.readAsString());
        if (decoded is Map && decoded['assets'] is Map) {
          final assets = (decoded['assets'] as Map).values.whereType<Map>();
          final preferred = slot == 'ugoira'
              ? const ['gif', 'mp4', 'webp']
              : slot == 'video'
              ? const ['mp4', 'webm', 'mov', 'mkv']
              : const <String>[];
          final matching = <Map>[];
          for (final item in assets) {
            if (item['slot'] == slot) matching.add(item);
          }
          if (preferred.isNotEmpty) {
            for (final fmt in preferred) {
              for (final item in matching) {
                final f = (item['format'] as String?)?.toLowerCase();
                final rawPath = (item['path'] as String?)?.trim() ?? '';
                if (f == fmt && rawPath.isNotEmpty) {
                  final target = File(rawPath);
                  if (await target.exists() && await target.length() > 0) {
                    return DownloadAssetCandidate(
                      path: target.path,
                      location: DownloadAssetLocation.canonicalDownload,
                    );
                  }
                }
              }
            }
          }
          for (final item in matching) {
            final rawPath = (item['path'] as String?)?.trim() ?? '';
            if (rawPath.isEmpty) continue;
            final target = File(rawPath);
            if (await target.exists() && await target.length() > 0) {
              return DownloadAssetCandidate(
                path: target.path,
                location: DownloadAssetLocation.canonicalDownload,
              );
            }
          }
        }
      }
    } catch (_) {
      // Corrupt or mid-write index files never block normal reading.
    }

    // Backward-compatible legacy Pixiv page index lookup.
    final pageIndex = _sharedPixivPageIndex();
    if (pageIndex == null) return null;
    final indexFile = File(
      file_path.join(metaRoot, 'pixiv_downloads', '$cartoonId.json'),
    );
    try {
      if (!await indexFile.exists()) return null;
      final decoded = jsonDecode(await indexFile.readAsString());
      if (decoded is! Map) return null;
      final pages = decoded['pages'];
      if (pages is! Map) return null;
      final rawPath = pages[pageIndex];
      if (rawPath is! String || rawPath.trim().isEmpty) return null;
      final target = File(rawPath.trim());
      if (await target.exists() && await target.length() > 0) {
        return DownloadAssetCandidate(
          path: target.path,
          location: DownloadAssetLocation.canonicalDownload,
        );
      }
    } catch (_) {
      // Corrupt or mid-write index files never block normal reading.
    }
    return null;
  }

  Future<DownloadAssetCandidate?> findExistingDownload() async {
    final indexed = await findSharedIndexedPixivPage();
    if (indexed != null) return indexed;
    final shared = await _findExisting([
      for (final ext in const ['jpg', 'png', 'gif', 'mp4', 'webp', 'webm'])
        if (sharedPixivPagePath(ext) case final String file)
          DownloadAssetCandidate(
            path: file,
            location: DownloadAssetLocation.canonicalDownload,
          ),
    ]);
    return shared ??
        await findCanonicalDownload() ??
        await findLegacyDownload();
  }

  Future<DownloadAssetCandidate?> findCanonicalDownload() async {
    return _findExisting(await canonicalDownloadCandidates());
  }

  Future<DownloadAssetCandidate?> findLegacyDownload() async {
    return _findExisting(
      (await downloadCandidates())
          .where(
            (candidate) =>
                candidate.location == DownloadAssetLocation.legacyDownload,
          )
          .toList(),
    );
  }

  Future<DownloadAssetCandidate?> _findExisting(
    List<DownloadAssetCandidate> candidates,
  ) async {
    for (final candidate in candidates) {
      final file = File(candidate.path);
      try {
        if (await file.exists() && await file.length() > 0) {
          return candidate;
        }
      } catch (e, st) {
        logger.e(e, stackTrace: st);
        // 读取失败时继续尝试下一个兼容路径。
      }
    }
    return null;
  }

  /// 读取缓存时只检查新缓存布局（含章节 key 变体），不兼容旧缓存布局。
  Future<DownloadAssetCandidate?> findCanonicalCache() async {
    return _findExisting(await canonicalCacheCandidates());
  }

  /// 读取本地图片时，先查受管下载，再查缓存；不暴露上游给修改调用方。
  Future<DownloadAssetCandidate?> findExisting() async {
    return await findExistingDownload() ?? await findCanonicalCache();
  }

  /// 仅阅读/导出可见的上游路径。不进入下载候选、编辑、迁移或清理流程。
  Future<String?> findBreezeReadOnlyDownload() async {
    final db = databaseOrNull;
    if (db == null || path.isEmpty || from.isEmpty || cartoonId.isEmpty) {
      return null;
    }
    final freya = await activeFreyaRossiRoot();
    if (freya == null) return null;
    final support = breezeApplicationSupportRoot(
      Platform.operatingSystem,
      Platform.environment,
    );
    if (support == null) return null;
    final stored = await db.downloads.getActiveStorageRoot('$from:$cartoonId');
    if (stored == null) return null;
    for (final chapterKey in chapterKeyCandidates) {
      final candidate = await resolveBreezeDownloadAsset(
        applicationSupport: support,
        storedBookRoot: stored,
        assetSegments: _canonicalSegments(chapterKey),
      );
      if (candidate != null) return candidate;
    }
    return null;
  }

  /// 将旧下载文件迁移到新布局；删除源文件必须发生在目标文件确认完成之后。
  Future<String> migrateDownload(DownloadAssetCandidate candidate) async {
    if (candidate.location == DownloadAssetLocation.canonicalDownload) {
      return candidate.path;
    }

    final target = await canonicalDownloadPath();
    await copyFileAtomically(sourcePath: candidate.path, finalPath: target);
    final targetFile = File(target);
    if (!await targetFile.exists() || await targetFile.length() <= 0) {
      throw StateError('旧下载迁移后目标文件不存在或为空: $target');
    }
    if (candidate.path != target) {
      await File(candidate.path).delete();
    }
    return target;
  }

  Future<String> canonicalDownloadPath() async {
    return (await canonicalDownloadCandidate()).path;
  }

  Future<String> canonicalCachePath() async {
    return (await canonicalCacheCandidate()).path;
  }

  List<DownloadAssetCandidate> _canonicalCandidates(
    String root,
    DownloadAssetLocation location,
  ) {
    return [
      for (final chapterKey in chapterKeyCandidates)
        _canonicalCandidate(root, location, chapterKey),
    ];
  }

  DownloadAssetCandidate _canonicalCandidate(
    String root,
    DownloadAssetLocation location,
    String chapterKey,
  ) {
    final candidate = file_path.joinAll([
      root,
      ..._canonicalSegments(chapterKey),
    ]);
    if (!isWithinRoot(root, candidate)) {
      throw StateError('生成的资产路径越出根目录: $candidate');
    }
    return DownloadAssetCandidate(path: candidate, location: location);
  }

  List<String> _canonicalSegments(String chapterKey) => [
    encodePath(path: from),
    encodePath(path: cartoonId),
    encodePath(path: chapterKey),
    encodePath(path: normalizeStoredAssetPath(path)),
  ];

  String _buildLegacyFilePath(
    String root, {
    String? encodedCartoon,
    String? encodedChapter,
    String? cartoonSegment,
    String? chapterSegment,
    required String fileName,
  }) {
    return _buildStoredFilePath(
      root,
      from,
      fileName,
      encodedCartoon ?? cartoonSegment ?? '',
      isCover ? '' : (encodedChapter ?? chapterSegment ?? ''),
      rootFolder: 'original',
    );
  }

  /// 将字节先写入临时文件，再提交到最终路径。
  static Future<void> writeBytesAtomically(
    Uint8List data, {
    required String finalPath,
    String taskId = '',
  }) async {
    if (data.isEmpty) {
      throw StateError('不能写入空图片数据');
    }

    final temporaryPath = temporaryPathFor(finalPath, taskId: taskId);
    final temporaryFile = File(temporaryPath);
    try {
      await ensureParentDirectory(finalPath);
      await temporaryFile.writeAsBytes(data, flush: true);
      if (await temporaryFile.length() <= 0) {
        throw StateError('临时图片文件为空');
      }
      await commitTemporaryFile(temporaryPath, finalPath);
    } catch (_) {
      await _deleteIfExists(temporaryFile);
      rethrow;
    }
  }

  /// 按 doc path 逐个删除已落盘的章节散图（取消下载时用）。
  ///
  /// 只删该章节 key 候选命中的文件；共享目录（如 EH 的 Gallery）下
  /// 其他章节的文件不受影响。[chapterId] 传原始章节 id，用于一并清掉
  /// 历史版本阅读器按该 id 落过盘的位置，避免留下删不掉的孤儿文件。
  static Future<void> deleteDownloadedFiles({
    required String from,
    required String cartoonId,
    required String effectiveStorageChapterId,
    required Iterable<String> docPaths,
    String chapterId = '',
  }) async {
    for (final docPath in docPaths) {
      final trimmed = docPath.trim();
      if (trimmed.isEmpty) continue;
      try {
        final store = DownloadAssetStore(
          from: from,
          path: trimmed,
          cartoonId: cartoonId,
          chapterId: chapterId,
          storageChapterId: effectiveStorageChapterId,
          pictureType: PictureType.page,
        );
        for (final candidate in await store.canonicalDownloadCandidates()) {
          final file = File(candidate.path);
          try {
            if (await file.exists()) await file.delete();
          } catch (_) {
            // 单个位置删除失败不影响该页的其他候选。
          }
        }
      } catch (e, st) {
        logger.e(e, stackTrace: st);
        // 单个文件删除失败不影响整体取消流程。
      }
    }
  }

  /// 将已有缓存文件原子复制到编码下载路径。
  Future<void> copyFileAtomically({
    required String sourcePath,
    required String finalPath,
    String taskId = '',
  }) async {
    final source = File(sourcePath);
    final temporaryPath = temporaryPathFor(finalPath, taskId: taskId);
    final temporaryFile = File(temporaryPath);
    try {
      await ensureParentDirectory(finalPath);
      await source.copy(temporaryPath);
      if (await temporaryFile.length() <= 0) {
        throw StateError('临时复制文件为空');
      }
      await commitTemporaryFile(temporaryPath, finalPath);
    } catch (_) {
      await _deleteIfExists(temporaryFile);
      rethrow;
    }
  }

  static String temporaryPathFor(String finalPath, {String taskId = ''}) {
    final rawSuffix = taskId.trim().isNotEmpty
        ? taskId.trim()
        : DateTime.now().microsecondsSinceEpoch.toString();
    final suffix = rawSuffix.replaceAll(RegExp(r'[^a-zA-Z0-9_.-]'), '_');
    return '$finalPath.part.$suffix';
  }

  static Future<void> commitTemporaryFile(
    String temporaryPath,
    String finalPath,
  ) async {
    final temporaryFile = File(temporaryPath);
    final finalFile = File(finalPath);
    if (!await temporaryFile.exists() || await temporaryFile.length() <= 0) {
      throw StateError('临时图片文件不存在或为空: $temporaryPath');
    }

    // 并发下载同一资源时，已经提交的完整文件优先保留。
    if (await finalFile.exists() && await finalFile.length() > 0) {
      await _deleteIfExists(temporaryFile);
      return;
    }

    await ensureParentDirectory(finalPath);
    try {
      await temporaryFile.rename(finalPath);
    } on FileSystemException {
      // Windows 等平台在 rename 竞态下可能报告目标已存在；重新确认后
      // 将其视为另一个执行器已经完成写入。
      if (await finalFile.exists() && await finalFile.length() > 0) {
        await _deleteIfExists(temporaryFile);
        return;
      }
      rethrow;
    }
  }

  static Future<void> ensureParentDirectory(String filePath) async {
    final directory = Directory(file_path.dirname(filePath));
    if (!await directory.exists()) {
      await directory.create(recursive: true);
    }
  }

  static Future<void> _deleteIfExists(File file) async {
    try {
      if (await file.exists()) await file.delete();
    } catch (_) {}
  }

  static String _buildStoredFilePath(
    String basePath,
    String from,
    String path,
    String cartoonId,
    String chapterId, {
    String? rootFolder,
  }) {
    final fileName = normalizeStoredAssetPath(path);
    final segments = <String>[basePath, from.trim()];
    if (rootFolder != null && rootFolder.isNotEmpty) {
      segments.add(rootFolder);
    }
    if (cartoonId.trim().isNotEmpty) segments.add(cartoonId.trim());
    if (chapterId.trim().isNotEmpty) segments.add(chapterId.trim());
    segments.add(fileName);
    return file_path.joinAll(segments);
  }

  static bool isWithinRoot(String rootPath, String candidatePath) {
    final root = file_path.normalize(file_path.absolute(rootPath));
    final candidate = file_path.normalize(file_path.absolute(candidatePath));
    final normalizedRoot = Platform.isWindows ? root.toLowerCase() : root;
    final normalizedCandidate = Platform.isWindows
        ? candidate.toLowerCase()
        : candidate;
    return normalizedCandidate == normalizedRoot ||
        normalizedCandidate.startsWith('$normalizedRoot${file_path.separator}');
  }
}

/// 取消任务时只清理该任务写入的临时文件，不触碰已经提交的历史图片。
Future<void> cleanupDownloadTaskTemporaryFiles(String taskKey) async {
  final suffix = taskKey.trim().replaceAll(RegExp(r'[^a-zA-Z0-9_.-]'), '_');
  if (suffix.isEmpty) return;

  final roots = <String>[await getDownloadPath(), await getCachePath()];
  for (final rootPath in roots) {
    final root = Directory(rootPath);
    if (!await root.exists()) continue;

    await for (final entity in root.list(recursive: true, followLinks: false)) {
      if (entity is! File ||
          !DownloadAssetStore.isWithinRoot(rootPath, entity.path)) {
        continue;
      }
      final name = file_path.basename(entity.path);
      if (!name.endsWith('.part.$suffix')) continue;
      try {
        await entity.delete();
      } catch (e, st) {
        logger.e(e, stackTrace: st);
        // 临时文件清理失败不应影响任务状态迁移。
      }
    }
  }
}

String normalizeStoredAssetPath(String rawPath, {bool allowEmpty = false}) {
  final raw = rawPath.trim();
  if (raw.isEmpty) {
    if (allowEmpty) return '';
    throw StateError('normalizeStoredAssetPath requires non-empty path');
  }
  final candidate = file_path.isAbsolute(raw) ? file_path.basename(raw) : raw;
  final sanitized = candidate.replaceAll(RegExp(r'[^a-zA-Z0-9_\-.]'), '_');
  if (sanitized.isNotEmpty) return sanitized;
  throw StateError('normalizeStoredAssetPath received invalid path: $rawPath');
}
