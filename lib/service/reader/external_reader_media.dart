import 'dart:async';
import 'dart:collection';

import 'package:venire_contracts/venire_contracts.dart';
import 'package:venire_media_player/venire_media_player.dart'
    show resolveResourceMediaHeaders, sanitizeMediaRequestHeaders;

import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/cubit/string_select.dart';
import 'package:zephyr/network/http/plugin/qjs_download_runtime.dart'
    show normalizePluginId;
import 'package:zephyr/page/comic_info/json/normal/normal_comic_all_info.dart'
    as normal;
import 'package:zephyr/page/comic_info/method/get_plugin_detail.dart';
import 'package:zephyr/page/comic_read/model/comic_read_snapshot.dart';
import 'package:zephyr/page/comic_read/model/plugin_read_launch.dart';
import 'package:zephyr/reader/page_animation.dart';
import 'package:zephyr/service/reader/external_reader_chapters.dart';
import 'package:zephyr/video/model/video_media_kind.dart';
import 'package:zephyr/workspace/model/workspace_reader_target.dart';

/// 解析外部源图片 URL 为本地缓存路径的异步回调。
typedef ExternalReaderFileResolver = Future<String?> Function(String url);

/// Reader 单次页面会话持有的来源资源释放句柄。
final class ExternalReaderMediaSessionLease {
  ExternalReaderMediaSessionLease(this._onReaderClosed);

  final FutureOr<void> Function()? _onReaderClosed;
  bool _closed = false;

  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    await _onReaderClosed?.call();
  }
}

/// Tracks the external media lease owned by the current Reader page.
/// Replacing a page's media closes the previous source session immediately,
/// while the new lease remains owned until the page closes or is replaced.
final class ExternalReaderMediaSessionLeaseOwner {
  ExternalReaderMediaSessionLease? _lease;

  Future<void> replace(ExternalReaderMediaSessionLease? lease) async {
    if (identical(_lease, lease)) return;
    final previous = _lease;
    _lease = lease;
    await previous?.close();
  }

  Future<void> close() => replace(null);
}

/// 由外部模块（如 Ptilo）注入给 Rossi 阅读器的单作品媒体会话描述（ADR-0015）。
final class ExternalReaderMediaEntry {
  const ExternalReaderMediaEntry({
    required this.sourceId,
    required this.comicId,
    required this.title,
    required this.pageUrls,
    this.pageThumbnailPaths = const {},
    this.videoUrls = const {},
    this.headers = const {},
    this.imageFileResolver,
    this.thumbnailFileResolver,
    this.mediaHeadersResolver,
    this.artistName,
    this.coverUrl,
    this.tags = const [],
    this.initialPage = 0,
    this.persistInHostHistory = false,
    this.initialBookmarked = false,
    this.initialKept = false,
    this.initialWatchLater = false,
    this.onProgressChanged,
    this.onReaderClosed,
    this.onToggleBookmark,
    this.onToggleKeep,
    this.onToggleWatchLater,
    this.onDownload,
    this.onOpenAuthor,
    this.onOpenTag,
    this.onOpenInBubble,
    this.playbackHandoff,
    this.playbackSurface,
  });

  final String sourceId;
  final String comicId;
  final String title;
  final List<String> pageUrls;
  final Map<int, String> pageThumbnailPaths;
  final Set<String> videoUrls;
  final Map<String, String> headers;
  final ExternalReaderFileResolver? imageFileResolver;
  final ExternalReaderFileResolver? thumbnailFileResolver;
  final ExternalMediaHeadersResolver? mediaHeadersResolver;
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
  final FutureOr<void> Function()? onReaderClosed;
  final Future<bool> Function()? onToggleBookmark;
  final Future<bool> Function()? onToggleKeep;
  final Future<bool> Function()? onToggleWatchLater;
  final Future<bool> Function()? onDownload;
  final void Function()? onOpenAuthor;
  final void Function(String tag)? onOpenTag;

  /// 在内容源气泡中打开当前作品；为空则图片菜单不显示该项。
  final void Function()? onOpenInBubble;
  final ReaderPlaybackHandoff? playbackHandoff;
  final ReaderPlaybackSurface? playbackSurface;

  /// Resolves headers for the exact network media URL within this Reader
  /// session. Collection headers remain Cookie-free for mixed-origin works.
  Future<Map<String, String>> resolveHeadersFor(String mediaUrl) async {
    final uri = Uri.tryParse(mediaUrl.trim());
    if (uri == null ||
        (uri.scheme != 'http' && uri.scheme != 'https') ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty) {
      return const <String, String>{};
    }
    final resolver = mediaHeadersResolver;
    if (resolver == null) return headers;
    final common = sanitizeMediaRequestHeaders(
      headers,
      readerSessionOnly: true,
      mediaUri: uri,
    );
    final resource = await resolver(mediaUrl);
    final scopedResource = resource == null
        ? null
        : sanitizeMediaRequestHeaders(
            resource,
            readerSessionOnly: true,
            mediaUri: uri,
          );
    return resolveResourceMediaHeaders(
      mediaUrl: mediaUrl,
      collectionHeaders: common,
      resourceHeaders: scopedResource,
      allowCollectionCookies: false,
    );
  }

  ExternalReaderMediaSessionLease createSessionLease() =>
      ExternalReaderMediaSessionLease(onReaderClosed);

  static String formatSourceLabel(String sourceId) {
    final trimmed = sourceId.trim();
    if (trimmed.isEmpty) return 'External';
    if (trimmed.toLowerCase() == 'pixiv') return 'Pixiv';
    return '${trimmed[0].toUpperCase()}${trimmed.substring(1)}';
  }

  /// Rossi 侧用于标记来自 Ptilo 跨端打开/下载的特殊标签。
  static List<String> buildOriginTags(String sourceId) {
    return <String>['来自 Ptilo', 'Ptilo:${formatSourceLabel(sourceId)}'];
  }

  normal.ComicInfo toNormalComicInfo() {
    final safeArtist = (artistName ?? '').trim();
    final mergedTags = <String>[
      ...buildOriginTags(sourceId),
      for (final tag in tags)
        if (tag.trim().isNotEmpty) tag.trim(),
    ];
    final seen = <String>{};
    final dedupedTags = <String>[
      for (final tag in mergedTags)
        if (seen.add(tag)) tag,
    ];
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
        normal.ComicInfoMetadata(
          type: 'tags',
          name: '标签',
          value: [
            for (final tag in dedupedTags)
              normal.ComicInfoActionItem(name: tag),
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
    final effectiveSource = normalized.isNotEmpty
        ? normalized
        : sourceId.trim();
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
    final replaced = _entries.remove(key);
    if (replaced?.playbackHandoff != null &&
        !identical(replaced!.playbackHandoff, entry.playbackHandoff)) {
      unawaited(replaced.playbackHandoff!.release());
    }
    _entries[key] = entry;
    while (_entries.length > _maxEntries) {
      final evicted = _entries.remove(_entries.keys.first);
      if (evicted?.playbackHandoff != null) {
        unawaited(evicted!.playbackHandoff!.release());
      }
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
  PluginReadLaunch buildReadLaunch(
    ExternalReaderMediaEntry entry, {
    UnifiedComicChapterRef? chapter,
    List<UnifiedComicChapterRef>? chapterRefs,
  }) {
    final resolvedTitle = entry.title.trim().isNotEmpty
        ? entry.title.trim()
        : entry.comicId;
    final rawUrls = entry.pageUrls.where((u) => u.trim().isNotEmpty).toList();
    final effectiveUrls = rawUrls.isNotEmpty
        ? rawUrls
        : <String>['${entry.sourceId}-placeholder://${entry.comicId}/0'];
    chapter ??= UnifiedComicChapterRef(
      id: '${entry.comicId}::pages',
      name: resolvedTitle,
      order: 1,
      requestId: '${entry.comicId}::pages',
      logicalKey: '${entry.comicId}::pages',
      storageChapterId: entry.comicId,
    );
    chapterRefs ??= [chapter];

    final pages = <ComicReadSnapshotPage>[
      for (var i = 0; i < effectiveUrls.length; i++)
        () {
          final u = effectiveUrls[i];
          final parsed = Uri.tryParse(u);
          final urlPath = parsed?.path ?? u;
          final isVideo =
              entry.videoUrls.contains(u) ||
              isVideoName(urlPath) ||
              parsed?.queryParameters['venire_media'] == 'video';
          final isAnimated =
              !isVideo &&
              (u.startsWith('ptilo-ugoira://') ||
                  animatedByExtensionName(urlPath));
          final ext = isVideo
              ? (extensionLower(urlPath) ?? 'mp4')
              : isAnimated
              ? 'gif'
              : 'jpg';
          return ComicReadSnapshotPage(
            id: '${entry.comicId}-p$i',
            name: '${resolvedTitle}_${i + 1}.$ext',
            path: '${entry.comicId}_p$i.$ext',
            url: u,
            extern: {
              'isExternal': true,
              if (isVideo) 'isVideo': true,
              if (isAnimated) 'isAnimated': true,
              if ((entry.pageThumbnailPaths[i] ?? '').trim().isNotEmpty)
                'thumbnailPath': entry.pageThumbnailPaths[i]!.trim(),
              if (i == 0 && (entry.coverUrl ?? '').trim().isNotEmpty)
                'thumbnailUrl': entry.coverUrl!.trim(),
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
        id: chapter.id,
        name: chapter.name,
        order: chapter.order,
        pages: pages,
        requestId: chapter.requestId,
        logicalKey: chapter.logicalKey,
        storageChapterId: entry.comicId,
        extern: const {'isExternal': true},
      ),
      chapters: [
        for (final ref in chapterRefs)
          ComicReadSnapshotChapterRef(
            id: ref.id,
            name: ref.name,
            order: ref.order,
            requestId: ref.requestId,
            logicalKey: ref.logicalKey,
            storageChapterId: ref.storageChapterId,
            extern: const {'isExternal': true},
          ),
      ],
      extern: const {'isExternal': true},
    );

    return PluginReadLaunch(
      comicId: entry.comicId,
      chapterRefs: chapterRefs,
      snapshot: snapshot,
      fetchedChapterKeys: {chapter.requestId},
    );
  }

  /// 注册会话并构造可直接送入 `WorkspaceNavigationBridge.openReaderInLane` 的目标。
  WorkspaceReaderTarget buildReaderTarget(
    ExternalReaderMediaEntry entry, {
    StringSelectCubit? stringSelectCubit,
    ExternalReaderChapterCollection? collection,
    Object? sessionKey,
    EmbeddedReaderSettingsCubit? readerSettings,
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
      comicInfo: collection ?? launch,
      title: collection?.title ?? entry.title,
      sessionKey: sessionKey,
      readerSettings: readerSettings,
      stringSelectCubit: stringSelectCubit ?? StringSelectCubit(),
    );
  }
}
