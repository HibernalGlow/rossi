import 'dart:convert';
import 'dart:typed_data';

import 'package:zephyr/object_box/model.dart';
import 'package:zephyr/object_box/object_box.dart';
import 'package:zephyr/object_box/objectbox.g.dart';
import 'package:zephyr/page/comic_info/json/normal/normal_comic_all_info.dart'
    as normal;
import 'package:zephyr/page/comic_read/json/common_ep_info_json/common_ep_info_json.dart'
    show Doc;
import 'package:zephyr/page/comic_read/model/normal_comic_ep_info.dart';
import 'package:zephyr/page/download/adapters/download_chapter_adapter.dart';
import 'package:zephyr/page/download/adapters/download_chapter_matcher.dart';
import 'package:zephyr/page/download/models/download_chapter.dart';
import 'package:zephyr/page/download/models/unified_comic_download.dart';

/// 后台 isolate 章节查找任务：只传 `store.reference`、key 与匹配参数，
/// 避免在 UI 线程解析整本下载记录的 `chapters` / `detailJson`。
class DownloadChapterLookupTask {
  const DownloadChapterLookupTask({
    required this.storeRef,
    required this.downloadKey,
    this.chapterKeys = const <String>[],
    this.order,
    this.fallbackFirst = false,
    this.includeRecord = false,
  });

  final ByteData storeRef;
  final String downloadKey;
  final List<String> chapterKeys;
  final int? order;
  final bool fallbackFirst;

  /// 为 true 且命中章节时，将整条下载记录一并返回。
  final bool includeRecord;
}

class DownloadChapterLookup {
  const DownloadChapterLookup({
    required this.chapter,
    required this.chapterCount,
    required this.record,
  });

  final DownloadChapter? chapter;
  final int chapterCount;

  /// 仅在 [DownloadChapterLookupTask.includeRecord] 且命中章节时返回。
  final UnifiedComicDownload? record;
}

UnifiedComicDownload? _queryDownloadRecord(ObjectBox box, String uniqueKey) {
  final query = box.unifiedDownloadBox
      .query(UnifiedComicDownload_.uniqueKey.equals(uniqueKey))
      .build();
  try {
    return query.findFirst();
  } finally {
    query.close();
  }
}

/// 在后台 isolate 完成「下载记录读取 + 章节 JSON 解析 + 目标章节匹配」。
Future<DownloadChapterLookup> lookupDownloadedChapterInIsolate(
  DownloadChapterLookupTask task,
) {
  return withAttachedObjectBox(task.storeRef, (box) {
    final record = _queryDownloadRecord(box, task.downloadKey);
    if (record == null) {
      return const DownloadChapterLookup(
        chapter: null,
        chapterCount: 0,
        record: null,
      );
    }

    final chapters = resolveDownloadChapters(record);
    const matcher = DownloadChapterMatcher();

    DownloadChapter? byKeys() {
      for (final key in task.chapterKeys) {
        final trimmed = key.trim();
        if (trimmed.isEmpty) continue;
        for (final chapter in chapters) {
          if (matcher.matches(chapter, trimmed)) return chapter;
        }
      }
      return null;
    }

    DownloadChapter? byOrder() =>
        task.order == null ? null : matcher.findByOrder(chapters, task.order!);

    var chapter = byKeys() ?? byOrder();
    if (chapter == null && task.fallbackFirst && chapters.isNotEmpty) {
      chapter = chapters.first;
    }

    return DownloadChapterLookup(
      chapter: chapter,
      chapterCount: chapters.length,
      record: chapter != null && task.includeRecord ? record : null,
    );
  });
}

/// 本地（已下载）章节读取任务：在后台 isolate 解析图片列表并构建 [NormalComicEpInfo]。
class LocalChapterReadTask {
  const LocalChapterReadTask({
    required this.storeRef,
    required this.pluginId,
    required this.comicId,
    required this.epsId,
  });

  final ByteData storeRef;
  final String pluginId;
  final String comicId;
  final int epsId;
}

/// 在后台 isolate 内把已下载章节 JSON 解析成目标章节的 [NormalComicEpInfo]。
Future<NormalComicEpInfo> readLocalChapterInIsolate(LocalChapterReadTask task) {
  return withAttachedObjectBox(task.storeRef, (box) {
    final key = '${task.pluginId}:${task.comicId}';
    final download = _queryDownloadRecord(box, key);
    if (download == null) {
      throw StateError('本地下载信息不存在: $key');
    }

    final chapters = resolveDownloadChapters(download);
    if (chapters.isEmpty) {
      throw StateError('本地下载没有章节数据: $key');
    }

    const matcher = DownloadChapterMatcher();
    final targetId = task.epsId.toString();
    final chapter =
        matcher.findByOrder(chapters, task.epsId) ??
        matcher.find(chapters, targetId) ??
        chapters.first;

    final orderedDocs = chapter.images
        .map(
          (image) => Doc(
            originalName: image.name,
            path: image.path,
            fileServer: image.url,
            id: image.id.isNotEmpty ? image.id : chapter.id,
            storageChapterId: chapter.effectiveStorageId,
            extern: Map<String, dynamic>.from(image.extern),
          ),
        )
        .toList();

    return NormalComicEpInfo(
      length: orderedDocs.length,
      epPages: orderedDocs.length.toString(),
      docs: orderedDocs,
      epId: chapter.id,
      epName: chapter.displayName,
    );
  });
}

/// 下载漫画详情解析任务：在后台 isolate 解析 `detailJson` 并按目录快照排序。
class DownloadComicInfoTask {
  const DownloadComicInfoTask({
    required this.storeRef,
    required this.uniqueKey,
  });

  final ByteData storeRef;
  final String uniqueKey;
}

class DownloadComicInfoResult {
  const DownloadComicInfoResult({
    required this.record,
    required this.normalInfo,
  });

  final UnifiedComicDownload? record;
  final normal.NormalComicAllInfo? normalInfo;
}

/// 在后台 isolate 读取并本地化下载漫画详情，避免打开详情页时阻塞 UI 线程。
Future<DownloadComicInfoResult> loadDownloadComicInfoInIsolate(
  DownloadComicInfoTask task,
) {
  return withAttachedObjectBox(task.storeRef, (box) {
    final download = _queryDownloadRecord(box, task.uniqueKey);
    if (download == null) {
      return const DownloadComicInfoResult(record: null, normalInfo: null);
    }

    var localized = _localizeDownloadDetail(download);
    final catalog = readChapterCatalog(download);
    if (catalog.isNotEmpty) {
      localized = localized.copyWith(
        eps: _sortEpsByCatalog(localized.eps, catalog),
      );
    }

    return DownloadComicInfoResult(record: download, normalInfo: localized);
  });
}

List<normal.Ep> _sortEpsByCatalog(
  List<normal.Ep> localEps,
  List<DownloadChapter> catalog,
) {
  if (localEps.isEmpty || catalog.isEmpty) return localEps;
  const adapter = DownloadChapterAdapter();
  final chapters = localEps.map(adapter.fromEp).toList();
  final sorted = sortDownloadChaptersByCatalog(chapters, catalog);
  if (identical(sorted, chapters)) return localEps;
  return sorted.map((c) => localEps[chapters.indexOf(c)]).toList();
}

normal.NormalComicAllInfo _localizeDownloadDetail(
  UnifiedComicDownload comicInfo,
) {
  final normalComicInfo = normal.NormalComicAllInfo.fromJson(
    jsonDecode(comicInfo.detailJson) as Map<String, dynamic>,
  );
  final localCover = _deepCopyMap(normalComicInfo.comicInfo.cover.toJson());
  final localCreator = _deepCopyMap(normalComicInfo.comicInfo.creator.toJson());
  final localComicInfo = _deepCopyMap(normalComicInfo.comicInfo.toJson())
    ..['cover'] = localCover
    ..['creator'] = localCreator;

  return normalComicInfo.copyWith(
    comicInfo: normal.ComicInfo.fromJson(localComicInfo),
  );
}

Map<String, dynamic> _deepCopyMap(Object value) {
  final encoded = jsonEncode(value);
  final decoded = jsonDecode(encoded) as Map;
  return Map<String, dynamic>.from(decoded);
}
