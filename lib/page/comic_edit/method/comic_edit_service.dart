import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';
import 'package:zephyr/database/database.dart';
import 'package:zephyr/main.dart';
import 'package:zephyr/model/comic_info_meta.dart';
import 'package:zephyr/object_box/model.dart';
import 'package:zephyr/object_box/model_json_codec.dart';
import 'package:zephyr/page/bookshelf/method/local_comic_import.dart';
import 'package:zephyr/page/bookshelf/method/local_comic_scanner.dart';
import 'package:zephyr/page/comic_edit/method/comic_edit_document.dart';
import 'package:zephyr/page/comic_info/method/export_comic.dart'
    show detectImageExtension;
import 'package:zephyr/service/download/download_asset_store.dart';
import 'package:zephyr/service/download/models/download_task_json.dart';
import 'package:zephyr/type/enum.dart';

export 'package:zephyr/database/database.dart' show ComicEditLockedException;

typedef _PageAssetKey = ({String storageId, String normalizedPath});

/// 已下载漫画的编辑入口。
///
/// 只改元数据与文件位置，不做任何图片重编码。所有写操作都通过单事务提交
/// 并核对“该漫画没有未完成下载任务”，避免与下载保存互相覆盖。
class ComicEditService {
  const ComicEditService();

  Future<UnifiedComicDownload?> findRecord(String from, String comicId) async {
    try {
      return await database.downloads.getByKey(
        buildDownloadTaskKey(from, comicId),
      );
    } catch (_) {
      return null;
    }
  }

  Future<bool> hasIncompleteDownload(String from, String comicId) =>
      database.hasIncompleteDownload(from, comicId);

  ComicEditDocument loadDocument(UnifiedComicDownload record) {
    return ComicEditDocument.fromJson(
      chaptersJson: record.chapters,
      detailJson: record.detailJson,
    );
  }

  Future<ComicEditDocument> updateTitle({
    required String from,
    required String comicId,
    required String title,
  }) async {
    final record = await _requireEditable(from, comicId);
    final value = title.trim();
    if (value.isEmpty) {
      throw ArgumentError('title is empty');
    }
    final doc = loadDocument(record).setTitle(value);
    await _persist(record, doc, titleOverride: value);
    return doc;
  }

  Future<ComicEditDocument> updateCover({
    required String from,
    required String comicId,
    required File source,
  }) async {
    final record = await _requireEditable(from, comicId);
    if (!await source.exists()) {
      throw StateError('cover source not found: ${source.path}');
    }
    return _saveCoverFromFile(
      record: record,
      doc: loadDocument(record),
      source: source,
    );
  }

  /// 把某一章里的任意一张图片复制为封面。
  Future<ComicEditDocument> updateCoverFromImage({
    required String from,
    required String comicId,
    required String chapterId,
    required String imagePath,
  }) async {
    final record = await _requireEditable(from, comicId);
    final doc = loadDocument(record);
    final chapter = _findChapter(doc.chapterMaps, chapterId);
    if (chapter == null) {
      throw StateError('chapter not found: $chapterId');
    }
    final store = DownloadAssetStore(
      from: from,
      path: imagePath,
      cartoonId: comicId,
      chapterId: '',
      storageChapterId: comicEditChapterStorageId(chapter),
      pictureType: PictureType.page,
    );
    final existing = await store.findExistingDownload();
    if (existing == null) {
      throw StateError('image not found: $imagePath');
    }
    return _saveCoverFromFile(
      record: record,
      doc: doc,
      source: File(existing.path),
    );
  }

  Future<ComicEditDocument> _saveCoverFromFile({
    required UnifiedComicDownload record,
    required ComicEditDocument doc,
    required File source,
  }) async {
    final from = record.source;
    final comicId = record.comicId;
    final oldCover = doc.cover;
    final extension = await detectImageExtension(source);
    final id = const Uuid().v4();
    final fileName = 'cover_$id$extension';
    final store = DownloadAssetStore(
      from: from,
      path: fileName,
      cartoonId: comicId,
      chapterId: '',
      storageChapterId: '',
      pictureType: PictureType.cover,
    );
    final targetPath = await store.canonicalDownloadPath();
    await store.copyFileAtomically(
      sourcePath: source.path,
      finalPath: targetPath,
    );

    final oldExtern = Map<String, dynamic>.from(
      oldCover['extern'] as Map? ?? const <String, dynamic>{},
    );
    final cover = <String, dynamic>{
      'id': 'local_cover_$id',
      'url': '',
      'name': fileName,
      'path': fileName,
      'extern': <String, dynamic>{
        ...oldExtern,
        'path': fileName,
        'local': true,
      },
    };

    final next = doc.setCover(cover);
    try {
      await _persist(record, next, coverOverride: comicImageFromField(cover));
    } catch (_) {
      await _deleteIfExists(File(targetPath));
      rethrow;
    }

    await _deleteOldCover(
      from: from,
      comicId: comicId,
      oldCover: oldCover,
      keepPath: targetPath,
    );
    return next;
  }

  Future<ComicEditDocument> renameChapter({
    required String from,
    required String comicId,
    required String chapterId,
    required String name,
  }) async {
    final record = await _requireEditable(from, comicId);
    final value = name.trim();
    if (value.isEmpty) {
      throw ArgumentError('chapter name is empty');
    }
    final doc = loadDocument(record).renameChapter(chapterId, value);
    await _persist(record, doc);
    return doc;
  }

  Future<ComicEditDocument> addChapter({
    required String from,
    required String comicId,
    required String name,
  }) async {
    final record = await _requireEditable(from, comicId);
    final value = name.trim();
    if (value.isEmpty) {
      throw ArgumentError('chapter name is empty');
    }
    final id = 'local:${const Uuid().v4()}';
    final doc = loadDocument(record).addChapter(id: id, name: value);
    await _persist(record, doc);
    return doc;
  }

  /// 删除章节并清理仅由该章引用的图片文件；删除最后一章后仍保留漫画记录。
  Future<ComicEditDocument> deleteChapter({
    required String from,
    required String comicId,
    required String chapterId,
  }) async {
    final record = await _requireEditable(from, comicId);
    final doc = loadDocument(record);
    final chapter = _findChapter(doc.chapterMaps, chapterId);
    if (chapter == null) {
      throw StateError('chapter not found: $chapterId');
    }
    final storageId = comicEditChapterStorageId(chapter);
    final candidates = [
      for (final path in _chapterImagePaths(chapter))
        (storageId: storageId, rawPath: path),
    ];

    final next = doc.removeChapter(chapterId);
    await _persist(record, next);
    await _deleteUnreferencedPageAssets(
      from: from,
      comicId: comicId,
      remaining: next,
      candidates: candidates,
    );
    return next;
  }

  Future<ComicEditDocument> setChapterVolume({
    required String from,
    required String comicId,
    required String chapterId,
    required String groupTitle,
  }) async {
    final record = await _requireEditable(from, comicId);
    final doc = loadDocument(record).setChapterVolume(chapterId, groupTitle);
    await _persist(record, doc);
    return doc;
  }

  /// 把本地图片追加到指定章节。
  Future<ComicEditDocument> importImagesToChapter({
    required String from,
    required String comicId,
    required String chapterId,
    required List<File> files,
  }) async {
    final record = await _requireEditable(from, comicId);
    var doc = loadDocument(record);
    final chapter = _findChapter(doc.chapterMaps, chapterId);
    if (chapter == null) {
      throw StateError('chapter not found: $chapterId');
    }
    final storageId = comicEditChapterStorageId(chapter);
    final usedNames = _usedNormalizedNamesInStorage(doc, storageId);
    final created = <String>[];
    final images = <Map<String, dynamic>>[];
    try {
      for (final file in files) {
        if (!await file.exists()) continue;
        if (!LocalComicScanner.isImageFile(file.path)) continue;
        final originalName = p.basename(file.path);
        final (:fileName, :store, :targetPath) = await _reserveUniquePageTarget(
          from: from,
          comicId: comicId,
          storageId: storageId,
          preferredName: normalizeStoredAssetPath(originalName),
          usedNames: usedNames,
        );
        await store.copyFileAtomically(
          sourcePath: file.path,
          finalPath: targetPath,
        );
        created.add(targetPath);
        images.add(<String, dynamic>{
          'id': 'local:${const Uuid().v4()}',
          'name': originalName,
          'path': fileName,
          'url': '',
          'extern': <String, dynamic>{'local': true},
        });
      }
      if (images.isEmpty) return doc;
      doc = doc.appendImages(chapterId, images);
      await _persist(record, doc);
      return doc;
    } catch (_) {
      for (final path in created) {
        await _deleteIfExists(File(path));
      }
      rethrow;
    }
  }

  /// 从文件夹或压缩包向现有漫画追加章节。
  Future<ComicEditDocument> importChaptersFromPath({
    required String from,
    required String comicId,
    required String sourcePath,
    required bool isDirectory,
    String? cleanupRoot,
    String uncategorizedName = '未分类',
  }) async {
    final record = await _requireEditable(from, comicId);
    final doc = loadDocument(record);
    // 选中的是卷目录时，卷名要成为章节的 groupTitle；选中的是整个漫画
    // 目录（目录名与漫画标题一致）时不要多套一层同名分组。
    final selectedName = isDirectory ? p.basename(sourcePath) : '';
    final comicTitle = doc.title.isNotEmpty ? doc.title : record.title.trim();
    final rootGroupTitle =
        isDirectory && selectedName.toLowerCase() != comicTitle.toLowerCase()
        ? selectedName
        : '';
    final session = await prepareLocalComicScan(
      sourcePath: sourcePath,
      isDirectory: isDirectory,
      cleanupRoot: cleanupRoot,
      uncategorizedName: uncategorizedName,
      rootGroupTitle: rootGroupTitle,
    );
    final created = <String>[];
    try {
      final newChapters = <Map<String, dynamic>>[];
      for (final chapter in session.scan.chapters) {
        final chapterId = 'local:${const Uuid().v4()}';
        final storageId = chapterId;
        final usedNames = <String>{};
        final images = <Map<String, dynamic>>[];
        for (final image in chapter.images) {
          final originalName = p.basename(image.path);
          final (
            :fileName,
            :store,
            :targetPath,
          ) = await _reserveUniquePageTarget(
            from: from,
            comicId: comicId,
            storageId: storageId,
            preferredName: normalizeStoredAssetPath(originalName),
            usedNames: usedNames,
          );
          await store.copyFileAtomically(
            sourcePath: image.path,
            finalPath: targetPath,
          );
          created.add(targetPath);
          images.add(<String, dynamic>{
            'id': 'local:${const Uuid().v4()}',
            'name': originalName,
            'path': fileName,
            'url': '',
            'extern': <String, dynamic>{'local': true},
          });
        }
        newChapters.add(<String, dynamic>{
          'id': chapterId,
          'name': chapter.name,
          'order': 0,
          'logicalKey': chapterId,
          'taskChapterId': '',
          'storageChapterId': storageId,
          'groupTitle': chapter.groupTitle,
          'images': images,
        });
      }

      if (newChapters.isEmpty) {
        throw StateError('no comic images found');
      }
      final next = doc.addChapters(newChapters);
      await _persist(record, next);
      return next;
    } catch (_) {
      for (final path in created) {
        await _deleteIfExists(File(path));
      }
      rethrow;
    } finally {
      await session.dispose();
    }
  }

  Future<ComicEditDocument> reorderChapters({
    required String from,
    required String comicId,
    required List<String> orderedChapterIds,
  }) async {
    final record = await _requireEditable(from, comicId);
    final doc = loadDocument(record).reorderChapters(orderedChapterIds);
    await _persist(record, doc);
    return doc;
  }

  Future<ComicEditDocument> deleteImages({
    required String from,
    required String comicId,
    required String chapterId,
    required List<String> imagePaths,
  }) async {
    final record = await _requireEditable(from, comicId);
    final doc = loadDocument(record);
    final chapter = _findChapter(doc.chapterMaps, chapterId);
    if (chapter == null) {
      throw StateError('chapter not found: $chapterId');
    }
    final storageId = comicEditChapterStorageId(chapter);
    final existingPaths = _chapterImagePaths(chapter).toSet();
    final removed = imagePaths.where(existingPaths.contains).toList();
    if (removed.isEmpty) return doc;

    final next = doc.removeImages(chapterId, removed);
    await _persist(record, next);
    await _deleteUnreferencedPageAssets(
      from: from,
      comicId: comicId,
      remaining: next,
      candidates: [
        for (final path in removed) (storageId: storageId, rawPath: path),
      ],
    );
    return next;
  }

  Future<ComicEditDocument> reorderImages({
    required String from,
    required String comicId,
    required String chapterId,
    required List<String> orderedPaths,
  }) async {
    final record = await _requireEditable(from, comicId);
    final doc = loadDocument(record).reorderImages(chapterId, orderedPaths);
    await _persist(record, doc);
    return doc;
  }

  Future<ComicEditDocument> moveImages({
    required String from,
    required String comicId,
    required String sourceChapterId,
    required String targetChapterId,
    required List<String> imagePaths,
    int? targetIndex,
  }) async {
    final record = await _requireEditable(from, comicId);
    var doc = loadDocument(record);
    final chapters = doc.chapterMaps;
    final source = _findChapter(chapters, sourceChapterId);
    final target = _findChapter(chapters, targetChapterId);
    if (source == null) {
      throw StateError('source chapter not found: $sourceChapterId');
    }
    if (target == null) {
      throw StateError('target chapter not found: $targetChapterId');
    }

    final sameLogicalChapter =
        comicEditChapterId(source) == comicEditChapterId(target);
    if (sameLogicalChapter) {
      doc = doc.moveImages(
        sourceChapterId: sourceChapterId,
        targetChapterId: targetChapterId,
        imagePaths: imagePaths,
        targetIndex: targetIndex,
      );
      await _persist(record, doc);
      return doc;
    }

    final sourceStorageId = comicEditChapterStorageId(source);
    final targetStorageId = comicEditChapterStorageId(target);
    final sameStorage = sourceStorageId == targetStorageId;
    final createdTargets = <String>[];
    final sourceCleanup = <({String storageId, String rawPath})>[];
    final pathOverrides = <String, String>{};
    final usedTargetNames = _usedNormalizedNamesInStorage(doc, targetStorageId);
    final targetOwnNames = _chapterImagePaths(target)
        .map((path) => normalizeStoredAssetPath(path, allowEmpty: true))
        .where((path) => path.isNotEmpty)
        .toSet();

    try {
      for (final path in imagePaths) {
        if (_findImage(source, path) == null) continue;
        final normalized = normalizeStoredAssetPath(path, allowEmpty: true);
        if (normalized.isEmpty) continue;

        // 两章共用同一存储目录且目标章没有同名图时，无需搬移磁盘文件。
        if (sameStorage && !targetOwnNames.contains(normalized)) {
          targetOwnNames.add(normalized);
          usedTargetNames.add(normalized);
          continue;
        }

        final sourceStore = DownloadAssetStore(
          from: from,
          path: path,
          cartoonId: comicId,
          chapterId: '',
          storageChapterId: sourceStorageId,
          pictureType: PictureType.page,
        );
        final sourceCandidate = await sourceStore.findExistingDownload();
        if (sourceCandidate == null) continue;
        final canonicalSource = await sourceStore.migrateDownload(
          sourceCandidate,
        );

        final (:fileName, :store, :targetPath) = await _reserveUniquePageTarget(
          from: from,
          comicId: comicId,
          storageId: targetStorageId,
          preferredName: normalized,
          usedNames: usedTargetNames,
        );
        targetOwnNames.add(fileName);
        if (fileName != path) {
          pathOverrides[path] = fileName;
        }

        await store.copyFileAtomically(
          sourcePath: canonicalSource,
          finalPath: targetPath,
        );
        createdTargets.add(targetPath);
        if (!sameStorage) {
          sourceCleanup.add((storageId: sourceStorageId, rawPath: path));
        }
      }

      doc = doc.moveImages(
        sourceChapterId: sourceChapterId,
        targetChapterId: targetChapterId,
        imagePaths: imagePaths,
        targetIndex: targetIndex,
        pathOverrides: pathOverrides,
      );
      await _persist(record, doc);
    } catch (_) {
      for (final path in createdTargets) {
        await _deleteIfExists(File(path));
      }
      rethrow;
    }

    await _deleteUnreferencedPageAssets(
      from: from,
      comicId: comicId,
      remaining: doc,
      candidates: sourceCleanup,
    );
    return doc;
  }

  Future<UnifiedComicDownload> _requireEditable(
    String from,
    String comicId,
  ) async {
    final record = await findRecord(from, comicId);
    if (record == null) {
      throw StateError('download record not found: $from:$comicId');
    }
    if (await hasIncompleteDownload(from, comicId)) {
      throw const ComicEditLockedException();
    }
    return record;
  }

  Future<UnifiedComicDownload> _persist(
    UnifiedComicDownload record,
    ComicEditDocument doc, {
    String? titleOverride,
    ComicImage? coverOverride,
  }) {
    return database.saveEditedDownload(
      original: record,
      chapters: doc.toChaptersJson(),
      detailJson: doc.toDetailJson(),
      titleOverride: titleOverride,
      coverOverride: coverOverride,
    );
  }

  /// 在指定存储目录中挑选一个既不与元数据冲突也不与磁盘已有文件冲突的文件名。
  Future<({String fileName, DownloadAssetStore store, String targetPath})>
  _reserveUniquePageTarget({
    required String from,
    required String comicId,
    required String storageId,
    required String preferredName,
    required Set<String> usedNames,
  }) async {
    while (true) {
      final candidate = uniqueLocalImageName(preferredName, usedNames);
      final store = DownloadAssetStore(
        from: from,
        path: candidate,
        cartoonId: comicId,
        chapterId: '',
        storageChapterId: storageId,
        pictureType: PictureType.page,
      );
      final targetPath = await store.canonicalDownloadPath();
      if (!await File(targetPath).exists()) {
        return (fileName: candidate, store: store, targetPath: targetPath);
      }
    }
  }

  Iterable<String> _chapterImagePaths(Map<String, dynamic> chapter) =>
      ((chapter['images'] as List?) ?? const <dynamic>[])
          .whereType<Map>()
          .map((image) => image['path']?.toString().trim() ?? '')
          .where((path) => path.isNotEmpty);

  Set<String> _usedNormalizedNamesInStorage(
    ComicEditDocument doc,
    String storageId,
  ) {
    final used = <String>{};
    for (final chapter in doc.chapters) {
      if (comicEditChapterStorageId(chapter) != storageId) continue;
      for (final path in _chapterImagePaths(chapter)) {
        final normalized = normalizeStoredAssetPath(path, allowEmpty: true);
        if (normalized.isNotEmpty) used.add(normalized);
      }
    }
    return used;
  }

  Set<_PageAssetKey> _collectReferencedPageAssets(ComicEditDocument doc) {
    final referenced = <_PageAssetKey>{};
    for (final chapter in doc.chapters) {
      final storageId = comicEditChapterStorageId(chapter);
      for (final path in _chapterImagePaths(chapter)) {
        final normalized = normalizeStoredAssetPath(path, allowEmpty: true);
        if (normalized.isNotEmpty) {
          referenced.add((storageId: storageId, normalizedPath: normalized));
        }
      }
    }
    return referenced;
  }

  /// 只删除不再被任何剩余章节引用的页图文件，避免共享目录误删。
  Future<void> _deleteUnreferencedPageAssets({
    required String from,
    required String comicId,
    required ComicEditDocument remaining,
    required List<({String storageId, String rawPath})> candidates,
  }) async {
    if (candidates.isEmpty) return;
    final referenced = _collectReferencedPageAssets(remaining);
    final handled = <_PageAssetKey>{};
    for (final candidate in candidates) {
      final normalized = normalizeStoredAssetPath(
        candidate.rawPath,
        allowEmpty: true,
      );
      if (normalized.isEmpty) continue;
      final key = (storageId: candidate.storageId, normalizedPath: normalized);
      if (referenced.contains(key) || !handled.add(key)) continue;
      try {
        final store = DownloadAssetStore(
          from: from,
          path: candidate.rawPath,
          cartoonId: comicId,
          chapterId: '',
          storageChapterId: candidate.storageId,
          pictureType: PictureType.page,
        );
        final existing = await store.findExistingDownload();
        if (existing != null) {
          await _deleteIfExists(File(existing.path));
        }
      } catch (e) {
        logger.w('清理未引用的漫画图片失败: ${candidate.rawPath}', error: e);
      }
    }
  }

  Future<void> _deleteOldCover({
    required String from,
    required String comicId,
    required Map<String, dynamic> oldCover,
    required String keepPath,
  }) async {
    final path = _coverPathOf(oldCover);
    if (path.isEmpty) return;
    final store = DownloadAssetStore(
      from: from,
      path: path,
      cartoonId: comicId,
      chapterId: '',
      storageChapterId: '',
      pictureType: PictureType.cover,
    );
    final existing = await store.findCanonicalDownload();
    if (existing == null || existing.path == keepPath) return;
    await _deleteIfExists(File(existing.path));
  }

  String _coverPathOf(Map<String, dynamic> cover) {
    final path = cover['path']?.toString().trim() ?? '';
    if (path.isNotEmpty) return path;
    final extern = cover['extern'];
    if (extern is Map) {
      return extern['path']?.toString().trim() ?? '';
    }
    return '';
  }

  Map<String, dynamic>? _findChapter(
    List<Map<String, dynamic>> chapters,
    String key,
  ) {
    final target = key.trim();
    if (target.isEmpty) return null;
    for (final chapter in chapters) {
      final keys = <String>{
        chapter['logicalKey']?.toString().trim() ?? '',
        chapter['id']?.toString().trim() ?? '',
        chapter['taskChapterId']?.toString().trim() ?? '',
        chapter['requestId']?.toString().trim() ?? '',
      }..remove('');
      if (keys.contains(target)) return chapter;
    }
    return null;
  }

  Map<String, dynamic>? _findImage(Map<String, dynamic> chapter, String path) {
    final images = (chapter['images'] as List?) ?? const <dynamic>[];
    for (final image in images.whereType<Map>()) {
      if (image['path']?.toString() == path) {
        return Map<String, dynamic>.from(image);
      }
    }
    return null;
  }

  Future<void> _deleteIfExists(File file) async {
    try {
      if (await file.exists()) {
        await file.delete();
      }
    } catch (e) {
      logger.w('删除文件失败: ${file.path}', error: e);
    }
  }
}
