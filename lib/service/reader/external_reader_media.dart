import 'dart:async';
import 'dart:collection';

import 'package:zephyr/cubit/string_select.dart';
import 'package:zephyr/network/http/plugin/qjs_download_runtime.dart'
    show normalizePluginId;
import 'package:zephyr/page/comic_info/json/normal/normal_comic_all_info.dart'
    as normal;
import 'package:zephyr/page/comic_info/method/get_plugin_detail.dart';
import 'package:zephyr/page/comic_read/model/comic_read_snapshot.dart';
import 'package:zephyr/page/comic_read/model/plugin_read_launch.dart';
import 'package:zephyr/reader/page_animation.dart';
import 'package:zephyr/workspace/model/workspace_reader_target.dart';

/// 解析外部源图片 URL 为本地缓存路径的异步回调。
typedef ExternalReaderFileResolver = Future<String?> Function(String url);

/// 由外部模块（如 Ptilo）注入给 Rossi 阅读器的单作品媒体会话描述（ADR-0015）。
final class ExternalReaderMediaEntry {
  const ExternalReaderMediaEntry({
    required this.sourceId,
    required this.comicId,
    required this.title,
    required this.pageUrls,
    this.headers = const {},
    this.imageFileResolver,
    this.artistName,
    this.coverUrl,
    this.tags = const [],
    this.initialPage = 0,
    this.persistInHostHistory = false,
    this.initialBookmarked = false,
    this.initialKept = false,
    this.initialWatchLater = false,
    this.onProgressChanged,
    this.onToggleBookmark,
    this.onToggleKeep,
    this.onToggleWatchLater,
    this.onDownload,
    this.onOpenAuthor,
    this.onOpenTag,
  });

  final String sourceId;
  final String comicId;
  final String title;
  final List<String> pageUrls;
  final Map<String, String> headers;
  final ExternalReaderFileResolver? imageFileResolver;
  final String? artistName;
  final String? coverUrl;
  final List<String> tags;
  final int initialPage;

  /// 是否允许写入 Rossi 本地历史库；默认 false，避免外部单图污染漫画书架历史。
  final bool persistInHostHistory;
  final bool initialBookmarked;
  final bool initialKept;
  final bool initialWatchLater;
  final void Function(int pageIndex, int totalPages)? onProgressChanged;
  final Future<bool> Function()? onToggleBookmark;
  final Future<bool> Function()? onToggleKeep;
  final Future<bool> Function()? onToggleWatchLater;
  final Future<bool> Function()? onDownload;
  final void Function()? onOpenAuthor;
  final void Function(String tag)? onOpenTag;

  normal.ComicInfo toNormalComicInfo() {
    final safeArtist = (artistName ?? '').trim();
    return normal.ComicInfo(
      id: comicId,
      title: title.trim().isNotEmpty ? title.trim() : comicId,
      titleMeta: const [],
      creator: normal.Creator(
        id: sourceId,
        name: safeArtist.isNotEmpty ? safeArtist : sourceId,
        avatar: const normal.ComicImage(id: '', url: '', name: ''),
      ),
      description: '',
      cover: normal.ComicImage(
        id: comicId,
        url: coverUrl ?? (pageUrls.isNotEmpty ? pageUrls.first : ''),
        name: title,
        path: '${comicId}_cover.jpg',
        extern: {'from': sourceId},
      ),
      metadata: [
        if (tags.isNotEmpty)
          normal.ComicInfoMetadata(
            type: 'tags',
            name: '标签',
            value: [
              for (final tag in tags) normal.ComicInfoActionItem(name: tag),
            ],
          ),
      ],
    );
  }
}

/// 外部模块向 Rossi 阅读器投递画廊/图片组时的轻量内存注册表。
///
/// 避免走 QuickJS 插件运行时：为外部来源提供 `PluginReadLaunch`（整页列表）、
/// `headers` 与可选的本地文件解析器（如 Pixiv Referer/ECH 缓存）。
class ExternalReaderMediaRegistry {
  ExternalReaderMediaRegistry._();

  static final ExternalReaderMediaRegistry instance =
      ExternalReaderMediaRegistry._();

  static const String initialPageKey = '__externalInitialPage';
  static const int _maxEntries = 128;

  final LinkedHashMap<String, ExternalReaderMediaEntry> _entries =
      LinkedHashMap<String, ExternalReaderMediaEntry>();
  final Set<String> _registeredSources = <String>{};

  String _key(String sourceId, String comicId) {
    final normalized = normalizePluginId(sourceId);
    final effectiveSource = normalized.isNotEmpty ? normalized : sourceId.trim();
    return '$effectiveSource::${comicId.trim()}';
  }

  /// 记录外部源的最近阅读会话，并返回规范化后的源标识。
  void register(ExternalReaderMediaEntry entry) {
    final normalized = normalizePluginId(entry.sourceId);
    if (entry.sourceId.trim().isNotEmpty) {
      _registeredSources.add(entry.sourceId.trim());
    }
    if (normalized.isNotEmpty) {
      _registeredSources.add(normalized);
    }
    final key = _key(entry.sourceId, entry.comicId);
    _entries.remove(key);
    _entries[key] = entry;
    while (_entries.length > _maxEntries) {
      _entries.remove(_entries.keys.first);
    }
  }

  ExternalReaderMediaEntry? lookup(String sourceId, String comicId) {
    if (comicId.trim().isEmpty) return null;
    return _entries[_key(sourceId, comicId)] ??
        _entries['${sourceId.trim()}::${comicId.trim()}'];
  }

  bool isExternalSource(String sourceId) {
    final trimmed = sourceId.trim();
    if (trimmed.isEmpty) return false;
    final normalized = normalizePluginId(trimmed);
    return _registeredSources.contains(trimmed) ||
        (normalized.isNotEmpty && _registeredSources.contains(normalized));
  }

  /// 构建免 QJS 回源的 [PluginReadLaunch]，供 `ComicReadPage` / `PageBloc` 直接消费。
  PluginReadLaunch buildReadLaunch(ExternalReaderMediaEntry entry) {
    final resolvedTitle =
        entry.title.trim().isNotEmpty ? entry.title.trim() : entry.comicId;
    final rawUrls = entry.pageUrls.where((u) => u.trim().isNotEmpty).toList();
    final effectiveUrls = rawUrls.isNotEmpty
        ? rawUrls
        : <String>['${entry.sourceId}-placeholder://${entry.comicId}/0'];
    final chapterId = '${entry.comicId}::pages';

    final pages = <ComicReadSnapshotPage>[
      for (var i = 0; i < effectiveUrls.length; i++)
        () {
          final u = effectiveUrls[i];
          final isAnimated = u.startsWith('ptilo-ugoira://') ||
              animatedByExtensionName(Uri.tryParse(u)?.path ?? u);
          final ext = isAnimated ? 'gif' : 'jpg';
          return ComicReadSnapshotPage(
            id: '${entry.comicId}-p$i',
            name: '${resolvedTitle}_${i + 1}.$ext',
            path: '${entry.comicId}_p$i.$ext',
            url: u,
            extern: {
              'isExternal': true,
              if (isAnimated) 'isAnimated': true,
            },
          );
        }(),
    ];

    final snapshot = ComicReadSnapshot(
      source: entry.sourceId,
      comic: ComicReadSnapshotComic(
        id: entry.comicId,
        source: entry.sourceId,
        title: resolvedTitle,
        extern: {
          if ((entry.artistName ?? '').isNotEmpty)
            'artistName': entry.artistName!,
          if ((entry.coverUrl ?? '').isNotEmpty) 'coverUrl': entry.coverUrl!,
          if (entry.tags.isNotEmpty) 'tags': entry.tags,
        },
      ),
      chapter: ComicReadSnapshotChapter(
        id: chapterId,
        name: resolvedTitle,
        order: 1,
        pages: pages,
        requestId: chapterId,
        logicalKey: chapterId,
        storageChapterId: entry.comicId,
        extern: const {'isExternal': true},
      ),
      chapters: [
        ComicReadSnapshotChapterRef(
          id: chapterId,
          name: resolvedTitle,
          order: 1,
          requestId: chapterId,
          logicalKey: chapterId,
          storageChapterId: entry.comicId,
          extern: const {'isExternal': true},
        ),
      ],
      extern: const {'isExternal': true},
    );

    final chapterRefs = [
      UnifiedComicChapterRef(
        id: chapterId,
        name: resolvedTitle,
        order: 1,
        requestId: chapterId,
        storageChapterId: entry.comicId,
        logicalKey: chapterId,
      ),
    ];

    return PluginReadLaunch(
      comicId: entry.comicId,
      chapterRefs: chapterRefs,
      snapshot: snapshot,
      fetchedChapterKeys: {chapterId},
    );
  }

  /// 注册会话并构造可直接送入 `WorkspaceNavigationBridge.openReaderInLane` 的目标。
  WorkspaceReaderTarget buildReaderTarget(
    ExternalReaderMediaEntry entry, {
    StringSelectCubit? stringSelectCubit,
  }) {
    register(entry);
    final launch = buildReadLaunch(entry);
    final chapterRef = launch.chapterRefs.first;
    final chapterExtern = <String, dynamic>{
      ...chapterRef.extern,
      if (entry.initialPage > 0) initialPageKey: entry.initialPage,
    };
    return WorkspaceReaderTarget(
      comicId: launch.comicId,
      from: entry.sourceId,
      order: chapterRef.order,
      epsNumber: launch.chapterRefs.length,
      chapterId: chapterRef.id,
      requestId: chapterRef.requestId,
      storageChapterId: chapterRef.storageChapterId,
      logicalKey: chapterRef.logicalKey,
      chapterExtern: chapterExtern,
      comicInfo: launch,
      stringSelectCubit: stringSelectCubit ?? StringSelectCubit(),
    );
  }
}
