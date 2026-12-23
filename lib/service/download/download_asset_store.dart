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
import 'package:zephyr/util/platform/platform_compat.dart';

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
  /// Ugoira works occupy the dedicated `ugoira` slot (`ugoira_<id>.gif`) and
  /// must never collide with static `p0.jpg` page files.
  String? sharedPixivPagePath(String extension) {
    if (_sharedAssetSlot() == 'ugoira') return null;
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

  /// Resolves the universal Freya shared download path for external sources
  /// (Pixiv pages/ugoira and Booru/other Ptilo sources) so both Rossi and
  /// Ptilo share the same physical file on disk.
  String? sharedExternalAssetPath(String extension) {
    final pixivPage = sharedPixivPagePath(extension);
    if (pixivPage != null) return pixivPage;
    final snapshot = currentFreyaRossiSnapshot;
    final root = snapshot?.sharedDownloadsDir;
    final slot = _sharedAssetSlot();
    if (snapshot == null ||
        !snapshot.isActive ||
        root == null ||
        slot == null) {
      return null;
    }
    final safeSource = _sanitizeFreyaSegment(from.toLowerCase());
    final safeWork = _sanitizeFreyaSegment(cartoonId);
    final ext = _normalizeFreyaFormat(extension);
    if (safeSource == 'pixiv' && slot == 'ugoira') {
      return file_path.join(root, safeSource, safeWork, 'ugoira_$safeWork.$ext');
    }
    return file_path.join(root, safeSource, safeWork, '${safeWork}_$slot.$ext');
  }

  static final Map<String, Future<void>> _sharedIndexLocks =
      <String, Future<void>>{};

  static Future<void> _withSharedIndexLock(
    String lockKey,
    Future<void> Function() action,
  ) {
    final previous = _sharedIndexLocks[lockKey] ?? Future<void>.value();
    final next = previous.catchError((_) {}).then((_) => action());
    _sharedIndexLocks[lockKey] = next;
    return next.whenComplete(() {
      if (identical(_sharedIndexLocks[lockKey], next)) {
        _sharedIndexLocks.remove(lockKey);
      }
    });
  }

  static String _sanitizeFreyaSegment(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return 'unknown';
    final cleaned = trimmed.replaceAll(RegExp(r'[^a-zA-Z0-9_.\-]'), '_');
    if (cleaned.isEmpty ||
        cleaned == '.' ||
        cleaned == '..' ||
        cleaned.contains('..')) {
      return 'invalid';
    }
    return cleaned;
  }

  static String _normalizeFreyaFormat(String raw) {
    final cleaned = raw.trim().replaceFirst(RegExp(r'^\.+'), '').toLowerCase();
    if (cleaned.isNotEmpty &&
        cleaned.length <= 8 &&
        RegExp(r'^[a-z0-9]+$').hasMatch(cleaned)) {
      return cleaned;
    }
    return 'bin';
  }

  static String _sharedMediaKindForExtension(String ext) {
    return switch (_normalizeFreyaFormat(ext)) {
      'gif' || 'apng' => 'animation',
      'mp4' || 'webm' || 'mov' || 'mkv' || 'm4v' || 'avi' => 'video',
      'zip' || 'cbz' || 'cbr' || '7z' || 'rar' || 'tar' => 'archive',
      'txt' || 'epub' || 'pdf' || 'md' || 'html' => 'document',
      'mp3' || 'wav' || 'flac' || 'ogg' || 'm4a' || 'aac' => 'audio',
      _ => 'image',
    };
  }

  static Future<void> _atomicWriteJsonFile(
    String targetPath,
    Map<String, dynamic> payload,
  ) async {
    final encoded = utf8.encode(jsonEncode(payload));
    final tmpPath =
        '$targetPath.part.${DateTime.now().microsecondsSinceEpoch}';
    final tmpFile = File(tmpPath);
    try {
      await ensureParentDirectory(targetPath);
      await tmpFile.writeAsBytes(encoded, flush: true);
      await tmpFile.rename(targetPath);
    } catch (_) {
      await _deleteIfExists(tmpFile);
      rethrow;
    }
  }

  /// Registers a downloaded external asset into the universal Freya shared
  /// download index (`.freya/shared/metadata/downloads/<source>/<workId>.json`)
  /// so Ptilo and other Freya apps immediately see and reuse it.
  Future<void> registerSharedDownloadAsset({
    required String filePath,
    required String format,
    String? sourceUrl,
  }) async {
    final snapshot = currentFreyaRossiSnapshot;
    final metaRoot = snapshot?.sharedMetadataDir;
    final slot = _sharedAssetSlot();
    if (snapshot == null ||
        !snapshot.isActive ||
        metaRoot == null ||
        slot == null) {
      return;
    }
    final file = File(filePath);
    if (!await file.exists()) return;
    final sizeBytes = await file.length();
    if (sizeBytes <= 0) return;

    final sourceClean = from.trim().toLowerCase();
    final workClean = cartoonId.trim();
    if (sourceClean.isEmpty || workClean.isEmpty) return;

    final safeSource = _sanitizeFreyaSegment(sourceClean);
    final safeWork = _sanitizeFreyaSegment(workClean);
    final indexPath = file_path.join(
      metaRoot,
      'downloads',
      safeSource,
      '$safeWork.json',
    );
    final ext = _normalizeFreyaFormat(format);
    final variant = (slot == 'ugoira' || slot == 'video') ? ext : 'original';
    final assetKey = '$slot:$variant';
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final cleanUrl = sourceUrl?.trim() ?? '';

    await _withSharedIndexLock('$safeSource:$safeWork', () async {
      final indexFile = File(indexPath);
      Map<String, dynamic> doc = <String, dynamic>{
        'version': 1,
        'source': sourceClean,
        'workId': workClean,
        'assets': <String, dynamic>{},
      };
      if (await indexFile.exists()) {
        try {
          final parsed = jsonDecode(await indexFile.readAsString());
          if (parsed is Map) {
            doc = Map<String, dynamic>.from(parsed);
          }
        } catch (_) {}
      }
      final assets = doc['assets'] is Map
          ? Map<String, dynamic>.from(doc['assets'] as Map)
          : <String, dynamic>{};
      assets[assetKey] = <String, dynamic>{
        'slot': slot,
        'variant': variant,
        'kind': _sharedMediaKindForExtension(ext),
        'format': ext,
        'path': filePath,
        'sizeBytes': sizeBytes,
        'updatedAtMs': nowMs,
        if (cleanUrl.isNotEmpty) 'sourceUrl': cleanUrl,
      };
      doc['version'] = 1;
      doc['source'] = sourceClean;
      doc['workId'] = workClean;
      doc['assets'] = assets;
      await _atomicWriteJsonFile(indexPath, doc);

      // Mirror legacy Pixiv page index for backward compatibility.
      if (sourceClean == 'pixiv' &&
          int.tryParse(workClean) != null &&
          slot.startsWith('p')) {
        final pageNum = slot.substring(1);
        if (int.tryParse(pageNum) != null) {
          final legacyPath = file_path.join(
            metaRoot,
            'pixiv_downloads',
            '$workClean.json',
          );
          final legacyFile = File(legacyPath);
          final pages = <String, dynamic>{};
          if (await legacyFile.exists()) {
            try {
              final parsed = jsonDecode(await legacyFile.readAsString());
              if (parsed is Map && parsed['pages'] is Map) {
                pages.addAll(Map<String, dynamic>.from(parsed['pages'] as Map));
              }
            } catch (_) {}
          }
          pages[pageNum] = filePath;
          await _atomicWriteJsonFile(legacyPath, <String, dynamic>{
            'illustId': int.parse(workClean),
            'pages': pages,
          });
        }
      }
    });
  }

  /// Writes/merges [SharedWorkMetadata] into the universal Freya shared
  /// download index so Ptilo displays title, author, tags, and cross-app
  /// origin markers (`downloadedBy: 'rossi'`, `originTags: ['Rossi 下载']`).
  static Future<void> saveSharedDownloadMetadata({
    required String source,
    required String workId,
    required String title,
    required String authorName,
    required List<String> tags,
    required int pageCount,
    String previewUrl = '',
    List<String> pageUrls = const [],
    String downloadedBy = 'rossi',
    List<String> originTags = const ['Rossi 下载'],
  }) async {
    final snapshot = currentFreyaRossiSnapshot;
    final metaRoot = snapshot?.sharedMetadataDir;
    final sourceClean = source.trim().toLowerCase();
    final workClean = workId.trim();
    if (snapshot == null ||
        !snapshot.isActive ||
        metaRoot == null ||
        sourceClean.isEmpty ||
        workClean.isEmpty) {
      return;
    }
    final safeSource = _sanitizeFreyaSegment(sourceClean);
    final safeWork = _sanitizeFreyaSegment(workClean);
    final indexPath = file_path.join(
      metaRoot,
      'downloads',
      safeSource,
      '$safeWork.json',
    );
    final nowMs = DateTime.now().millisecondsSinceEpoch;

    await _withSharedIndexLock('$safeSource:$safeWork', () async {
      final indexFile = File(indexPath);
      Map<String, dynamic> doc = <String, dynamic>{
        'version': 1,
        'source': sourceClean,
        'workId': workClean,
        'assets': <String, dynamic>{},
      };
      if (await indexFile.exists()) {
        try {
          final parsed = jsonDecode(await indexFile.readAsString());
          if (parsed is Map) {
            doc = Map<String, dynamic>.from(parsed);
          }
        } catch (_) {}
      }
      final existingMeta = doc['metadata'] is Map
          ? Map<String, dynamic>.from(doc['metadata'] as Map)
          : <String, dynamic>{};

      String pickNonEmpty(String? current, String fallback) {
        final cur = (current ?? '').trim();
        return cur.isNotEmpty ? cur : fallback.trim();
      }

      final existingTags = (existingMeta['tags'] is List)
          ? List<dynamic>.from(existingMeta['tags'] as List)
          : <dynamic>[];
      final mergedTags = existingTags.isNotEmpty
          ? existingTags
          : <Map<String, dynamic>>[
              for (final tag in tags)
                if (tag.trim().isNotEmpty) {'name': tag.trim()},
            ];

      final existingOrigin = (existingMeta['originTags'] is List)
          ? (existingMeta['originTags'] as List)
                .map((e) => e.toString().trim())
                .where((e) => e.isNotEmpty)
                .toList()
          : <String>[];
      final mergedOrigin = <String>[...existingOrigin];
      for (final tag in originTags) {
        final clean = tag.trim();
        if (clean.isNotEmpty && !mergedOrigin.contains(clean)) {
          mergedOrigin.add(clean);
        }
      }

      final mergedMeta = <String, dynamic>{
        ...existingMeta,
        'workId': workClean,
        'source': sourceClean,
        'title': pickNonEmpty(existingMeta['title']?.toString(), title),
        'authorName': pickNonEmpty(
          existingMeta['authorName']?.toString(),
          authorName,
        ),
        'tags': mergedTags,
        'workType': pickNonEmpty(
          existingMeta['workType']?.toString(),
          pageUrls.any((u) => u.startsWith('ptilo-ugoira://'))
              ? 'ugoira'
              : 'illust',
        ),
        'pageCount': (existingMeta['pageCount'] as num?)?.toInt() ??
            (pageCount > 0 ? pageCount : 1),
        'previewUrl': pickNonEmpty(
          existingMeta['previewUrl']?.toString(),
          previewUrl,
        ),
        'pageUrls': (existingMeta['pageUrls'] is List &&
                (existingMeta['pageUrls'] as List).isNotEmpty)
            ? existingMeta['pageUrls']
            : pageUrls,
        'downloadedBy': pickNonEmpty(
          existingMeta['downloadedBy']?.toString(),
          downloadedBy,
        ),
        'originTags': mergedOrigin,
        'updatedAtMs': nowMs,
      };
      doc['version'] = 1;
      doc['source'] = sourceClean;
      doc['workId'] = workClean;
      doc['assets'] = doc['assets'] is Map
          ? Map<String, dynamic>.from(doc['assets'] as Map)
          : <String, dynamic>{};
      doc['metadata'] = mergedMeta;
      await _atomicWriteJsonFile(indexPath, doc);
    });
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
    final isUgoiraSlot = _sharedAssetSlot() == 'ugoira';
    final shared = await _findExisting([
      if (isUgoiraSlot)
        for (final ext in const ['gif', 'mp4', 'webp'])
          if (sharedExternalAssetPath(ext) case final String file)
            DownloadAssetCandidate(
              path: file,
              location: DownloadAssetLocation.canonicalDownload,
            )
      else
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
      // 已使用 .part 临时文件 + 校验长度 + 原子 rename 保证完整性；
      // 去掉每张图强制 fsync，避免高并发下载拖慢阅读器读图与 SQLite WAL。
      await temporaryFile.writeAsBytes(data);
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
    final normalizedRoot = BreezePlatform.isWindows ? root.toLowerCase() : root;
    final normalizedCandidate = BreezePlatform.isWindows
        ? candidate.toLowerCase()
        : candidate;
    return normalizedCandidate == normalizedRoot ||
        normalizedCandidate.startsWith('$normalizedRoot${file_path.separator}');
  }
}

/// 取消任务时只清理该任务写入的临时文件，不触碰已经提交的历史图片。
Future<void> cleanupDownloadTaskTemporaryFiles(
  String taskKey, {
  String? from,
  String? comicId,
}) {
  return cleanupDownloadTasksTemporaryFiles(
    <String>[taskKey],
    from: from,
    comicId: comicId,
  );
}

/// 批量清理多个取消任务的 `.part.<suffix>` 临时文件。
///
/// 合并所有待清理的 taskKey 后缀只扫描一次目录；提供 [from] 与 [comicId] 时
/// 仅扫描该漫画的子目录，避免全盘递归遍历下载与缓存根目录。
Future<void> cleanupDownloadTasksTemporaryFiles(
  Iterable<String> taskKeys, {
  String? from,
  String? comicId,
}) async {
  final suffixes = <String>{
    for (final key in taskKeys)
      if (key.trim().isNotEmpty)
        '.part.${key.trim().replaceAll(RegExp(r'[^a-zA-Z0-9_.-]'), '_')}',
  };
  if (suffixes.isEmpty) return;

  final downloadRoot = await getDownloadPath();
  final cacheRoot = await getCachePath();
  final normalizedFrom = from?.trim() ?? '';
  final normalizedComicId = comicId?.trim() ?? '';

  final scanTargets = <({String root, String dir})>[];
  if (normalizedFrom.isNotEmpty && normalizedComicId.isNotEmpty) {
    final encodedFrom = encodePath(path: normalizedFrom);
    final encodedComic = encodePath(path: normalizedComicId);
    final downloadComicDir = file_path.join(
      downloadRoot,
      encodedFrom,
      encodedComic,
    );
    final cacheComicDir = file_path.join(cacheRoot, encodedFrom, encodedComic);
    if (DownloadAssetStore.isWithinRoot(downloadRoot, downloadComicDir)) {
      scanTargets.add((root: downloadRoot, dir: downloadComicDir));
    }
    if (DownloadAssetStore.isWithinRoot(cacheRoot, cacheComicDir)) {
      scanTargets.add((root: cacheRoot, dir: cacheComicDir));
    }
  } else {
    scanTargets
      ..add((root: downloadRoot, dir: downloadRoot))
      ..add((root: cacheRoot, dir: cacheRoot));
  }

  for (final target in scanTargets) {
    final directory = Directory(target.dir);
    if (!await directory.exists()) continue;

    await for (final entity in directory.list(
      recursive: true,
      followLinks: false,
    )) {
      if (entity is! File ||
          !DownloadAssetStore.isWithinRoot(target.root, entity.path)) {
        continue;
      }
      final name = file_path.basename(entity.path);
      if (!suffixes.any(name.endsWith)) continue;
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
