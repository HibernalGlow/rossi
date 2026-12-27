import 'dart:async';
import 'dart:convert';

import 'package:zephyr/database/database.dart';
import 'package:zephyr/main.dart';
import 'package:zephyr/model/comic_info_meta.dart';
import 'package:zephyr/object_box/model.dart';
import 'package:zephyr/page/comic_info/json/normal/normal_comic_all_info.dart'
    as normal;
import 'package:zephyr/page/comic_info/method/get_plugin_detail.dart';
import 'package:zephyr/page/comic_read/method/local_read_source_adapter.dart';
import 'package:zephyr/page/comic_read/model/normal_comic_ep_info.dart';
import 'package:zephyr/page/comic_read/model/plugin_read_launch.dart';
import 'package:zephyr/service/reader/comic_read_chapter_repository.dart';
import 'package:zephyr/service/reader/external_reader_media.dart';
import 'package:path/path.dart' as p;

/// 供 [ReaderHistoryService] 周期性保存时使用的快照。
class HistorySnapshot {
  const HistorySnapshot({
    required this.pageIndex,
    required this.chapterOrder,
    required this.epInfo,
  });

  final int pageIndex;
  final int chapterOrder;
  final NormalComicEpInfo epInfo;
}

/// 阅读器历史记录服务。
///
/// 封装历史记录查询、后台写入与序列化逻辑，
/// 通过 [statusStream] 把左下角状态文本暴露给 controller，自身不依赖任何 cubit。
///
/// **一个阅读会话一份实例**（由 `ReaderHistoryController` 持有），不是单例。
/// 这里的每个字段（`_source` / `_comicId` / `_history`）都是「当前这本」的状态，
/// 而读写都是异步的：单例形态下，上一本在途的写入会落在下一本的 `loadHistory`
/// 之后，把上一本的页码交给下一本（症状：换书后停在中间/最后一页）。
class ReaderHistoryService {
  ReaderHistoryService();

  final _statusController = StreamController<String>.broadcast();
  Stream<String> get statusStream => _statusController.stream;

  String? _source;
  String? _comicId;
  normal.ComicInfo? _comicInfo;
  UnifiedComicHistory? _history;
  ExternalReaderMediaEntry? _externalEntry;
  int? _lastReportedExternalPage;
  Timer? _timer;
  DateTime? _lastUpdateTime;
  Future<void>? _periodicWrite;
  Future<void>? _stopping;
  bool _isLoading = true;
  int _sessionEpoch = 0;
  HistorySnapshot Function()? _snapshotProvider;
  String? _markedChapterId;
  String? _lastSavedChapterId;
  int? _lastSavedChapterOrder;
  int? _lastSavedPageIndex;
  DateTime? _lastPersistedAt;
  String _lastStatusText = '';

  ComicImage _cachedCover = const ComicImage(id: '', url: '', name: '');
  Creator _cachedCreator = const Creator(
    id: '',
    name: '',
    avatar: ComicImage(id: '', url: '', name: ''),
  );
  List<ComicInfoActionItem> _cachedTitleMeta = const [];
  List<ComicInfoMetadata> _cachedMetadata = const [];
  String _downloadTitle = '';
  ComicImage? _downloadCover;
  bool _hasTitleOverride = false;
  bool _hasCoverOverride = false;
  DateTime? _lastOverrideRefresh;

  /// 加载指定漫画的历史记录，并解析 comicInfo 供后续写入使用。
  Future<void> loadHistory({
    required String source,
    required String comicId,
    required dynamic comicInfo,
  }) async {
    final epoch = ++_sessionEpoch;
    final isLocal = isLocalComicSource(source, comicId);
    final resolvedComicId = isLocal
        ? normalizeLocalComicPath(comicId)
        : comicId;

    _isLoading = true;
    _timer?.cancel();
    _timer = null;
    _snapshotProvider = null;
    _periodicWrite = null;
    _stopping = null;
    _history = null;
    _lastUpdateTime = null;
    _source = source;
    _comicId = resolvedComicId;
    _comicInfo = null;
    _markedChapterId = null;
    _lastSavedChapterId = null;
    _lastSavedChapterOrder = null;
    _lastSavedPageIndex = null;
    _lastPersistedAt = null;
    _lastStatusText = '';
    _externalEntry = ExternalReaderMediaRegistry.instance.lookup(
      source,
      resolvedComicId,
    );
    _lastReportedExternalPage = null;

    final resolvedInfo = await _resolveComicInfo(
      source: source,
      comicId: resolvedComicId,
      comicInfo: comicInfo,
    );
    if (epoch != _sessionEpoch) return;
    _comicInfo = resolvedInfo;

    // ADR-0015：外部来源（如 Ptilo）默认不读写 Rossi 本地漫画历史表，防止跨库污染。
    if (_externalEntry != null && !_externalEntry!.persistInHostHistory) {
      _history = null;
      return;
    }

    final loadedHistory = await database.histories.getByKey(
      '$source:$resolvedComicId',
    );
    if (epoch != _sessionEpoch) return;
    _history = loadedHistory;

    _cachedCover = resolvedInfo.cover;
    _cachedCreator = resolvedInfo.creator;
    _cachedTitleMeta = resolvedInfo.titleMeta;
    _cachedMetadata = resolvedInfo.metadata;
    await _refreshDownloadOverrides(
      source: source,
      comicId: resolvedComicId,
      epoch: epoch,
    );
    if (epoch != _sessionEpoch) return;
    _lastOverrideRefresh = DateTime.now();
  }

  Future<void> _refreshDownloadOverrides({
    String? source,
    String? comicId,
    int? epoch,
  }) async {
    final resolvedSource = source ?? _source;
    final resolvedComicId = comicId ?? _comicId;
    final targetEpoch = epoch ?? _sessionEpoch;
    if (resolvedSource == null || resolvedComicId == null) return;
    // 只取覆盖字段相关的轻量列：不把 chapters/detailJson 拉进 UI isolate。
    final rows = await database.downloads.getShelfByKeys([
      '$resolvedSource:$resolvedComicId',
    ]);
    if (targetEpoch != _sessionEpoch) return;
    final download = rows.isEmpty ? null : rows.first;
    final active = download != null && !download.deleted;
    final titleOverride = active ? (download.titleOverride?.trim() ?? '') : '';
    final coverOverride = active ? download.coverOverride : null;
    _hasTitleOverride = titleOverride.isNotEmpty;
    _hasCoverOverride = coverOverride != null;
    _downloadTitle = _hasTitleOverride ? download!.title : '';
    _downloadCover = _hasCoverOverride ? download!.cover : null;
  }

  /// 上次加载到的历史页码，未加载或为 null 时返回 0。
  int get lastPageIndex {
    final ext = _externalEntry;
    if (ext != null && !ext.persistInHostHistory) {
      return ext.initialPage;
    }
    return _history?.pageIndex ?? 0;
  }

  /// 标记数据加载完成，可以开始写入。
  void markLoaded() => _isLoading = false;

  /// 阅读器首屏就绪后立即记录当前章节已读。
  void markCurrentChapterRead() {
    final snapshot = _snapshotProvider?.call();
    if (snapshot == null) return;
    unawaited(_markChapterRead(snapshot.epInfo, snapshot.chapterOrder));
  }

  /// 章节切换时由周期保存顺带记录；同一章只写一次。
  Future<void> _markChapterRead(
    NormalComicEpInfo epInfo,
    int chapterOrder, {
    String? source,
    String? comicId,
    int? epoch,
  }) async {
    if (_externalEntry != null && !_externalEntry!.persistInHostHistory) {
      return;
    }
    final resolvedSource = source ?? _source;
    final resolvedComicId = comicId ?? _comicId;
    final targetEpoch = epoch ?? _sessionEpoch;
    final chapterId = epInfo.epId.trim();
    if (resolvedSource == null ||
        resolvedComicId == null ||
        chapterId.isEmpty) {
      return;
    }
    if (targetEpoch != _sessionEpoch) return;
    if (_markedChapterId == chapterId) return;

    _markedChapterId = chapterId;
    try {
      await ComicReadChapterRepository.instance.markRead(
        source: resolvedSource,
        comicId: resolvedComicId,
        chapterId: chapterId,
        chapterTitle: epInfo.epName,
        chapterOrder: chapterOrder,
      );
    } catch (e, s) {
      logger.w('mark chapter read failed', error: e);
      logger.d(s);
    }
  }

  /// 启动周期性保存。
  ///
  /// [provider] 由 controller 提供，用于在每次触发时获取当前阅读快照。
  void startPeriodicSave(HistorySnapshot Function() provider) {
    if (_stopping != null) return;
    _snapshotProvider = provider;
    final epoch = _sessionEpoch;
    _timer ??= Timer.periodic(const Duration(milliseconds: 500), (_) {
      if (_periodicWrite != null) return;
      _periodicWrite = _writeHistory().whenComplete(() {
        if (epoch == _sessionEpoch) _periodicWrite = null;
      });
    });
  }

  /// 同步捕获离开时的位置。换书和销毁若同时发生，都等同一次最终保存。
  Future<void> stop() => _stopping ??= _flush();

  Future<void> _flush() async {
    _timer?.cancel();
    _timer = null;
    if (_isLoading || _comicInfo == null) return;
    final snapshot = _snapshotProvider?.call();
    if (snapshot == null) return;
    final epoch = _sessionEpoch;
    final pending = _periodicWrite;
    if (pending != null) await pending;
    if (epoch != _sessionEpoch) return;
    await _writeHistory(force: true, overrideSnapshot: snapshot);
  }

  Future<void> _writeHistory({
    bool force = false,
    HistorySnapshot? overrideSnapshot,
  }) async {
    if (_isLoading || _comicInfo == null) return;
    if (!force &&
        _lastUpdateTime != null &&
        DateTime.now().difference(_lastUpdateTime!).inMilliseconds < 100) {
      return;
    }

    final snapshot = overrideSnapshot ?? _snapshotProvider?.call();
    if (snapshot == null) return;

    // ADR-0015：外部来源不落 Rossi 历史库，改为把 0-based 页码与总页数回调给内容源。
    final ext = _externalEntry;
    if (ext != null && !ext.persistInHostHistory) {
      final totalPages = snapshot.epInfo.docs.length;
      final zeroBasedPage = (snapshot.pageIndex - 1).clamp(0, totalPages);
      if (force || _lastReportedExternalPage != zeroBasedPage) {
        _lastReportedExternalPage = zeroBasedPage;
        ext.onProgressChanged?.call(zeroBasedPage, totalPages);
      }
      _lastUpdateTime = DateTime.now();
      return;
    }

    final epoch = _sessionEpoch;
    final source = _source;
    final comicId = _comicId;
    final info = _comicInfo;
    if (source == null || comicId == null || info == null) return;

    try {
      await _markChapterRead(
        snapshot.epInfo,
        snapshot.chapterOrder,
        source: source,
        comicId: comicId,
        epoch: epoch,
      );
      if (epoch != _sessionEpoch) return;

      final now = DateTime.now();
      final currentTime = now.toLocal().toString().substring(0, 19);
      final statusText =
          '${snapshot.chapterOrder > 0 ? '${snapshot.chapterOrder}-' : ''}'
          '${snapshot.epInfo.epName} / ${snapshot.pageIndex - 1} / $currentTime';
      if (statusText != _lastStatusText) {
        _lastStatusText = statusText;
        _statusController.add(statusText);
      }

      final positionChanged =
          snapshot.epInfo.epId != _lastSavedChapterId ||
          snapshot.chapterOrder != _lastSavedChapterOrder ||
          snapshot.pageIndex != _lastSavedPageIndex;
      final refreshIntervalReached =
          _lastPersistedAt == null ||
          now.difference(_lastPersistedAt!) >= const Duration(seconds: 30);
      // 位置没变化且未到定时刷新窗口时跳过写库，避免每 500ms 空转写 SQLite
      // 与后台下载争抢主连接锁和 UI 线程。
      if (!positionChanged && !refreshIntervalReached && !force) {
        return;
      }
      if (!positionChanged && force && _lastPersistedAt != null) {
        return;
      }

      if (_lastOverrideRefresh == null ||
          now.difference(_lastOverrideRefresh!).inSeconds >= 10) {
        await _refreshDownloadOverrides(
          source: source,
          comicId: comicId,
          epoch: epoch,
        );
        if (epoch != _sessionEpoch) return;
        _lastOverrideRefresh = now;
      }

      final timestamp = now.toUtc();
      final existing = _history;
      final title = _hasTitleOverride ? _downloadTitle : info.title;
      final effectiveCover = _hasCoverOverride ? _downloadCover! : _cachedCover;
      final nextCover = existing != null && _isLocalCover(existing.cover)
          ? existing.cover
          : effectiveCover;
      final entity =
          existing ??
          UnifiedComicHistory(
            uniqueKey: '$source:$comicId',
            source: source,
            comicId: comicId,
            title: title,
            description: info.description,
            cover: nextCover,
            creator: _cachedCreator,
            titleMeta: _cachedTitleMeta,
            metadata: _cachedMetadata,
            chapterId: snapshot.epInfo.epId,
            chapterTitle: snapshot.epInfo.epName,
            chapterOrder: snapshot.chapterOrder,
            pageIndex: snapshot.pageIndex,
            createdAt: timestamp,
            lastReadAt: timestamp,
            updatedAt: timestamp,
            deleted: false,
            schemaVersion: 2,
          );

      entity
        ..title = title
        ..description = info.description
        ..cover = nextCover
        ..creator = _cachedCreator
        ..titleMeta = _cachedTitleMeta
        ..metadata = _cachedMetadata
        ..chapterId = snapshot.epInfo.epId
        ..chapterTitle = snapshot.epInfo.epName
        ..chapterOrder = snapshot.chapterOrder
        ..pageIndex = snapshot.pageIndex
        ..lastReadAt = timestamp
        ..updatedAt = timestamp
        ..deleted = false;

      final id = await database.histories.putInWorker(entity);
      if (entity.id != id) entity.id = id;
      if (epoch != _sessionEpoch) return;
      _history = entity;
      _lastSavedChapterId = snapshot.epInfo.epId;
      _lastSavedChapterOrder = snapshot.chapterOrder;
      _lastSavedPageIndex = snapshot.pageIndex;
      _lastPersistedAt = now;
    } catch (e, s) {
      logger.w('后台写入历史记录失败', error: e);
      logger.d(s);
    } finally {
      if (epoch == _sessionEpoch) {
        _lastUpdateTime = DateTime.now();
      }
    }
  }

  /// 下载记录只取 detailJson，并在后台 isolate 内解析成 ComicInfo。
  Future<normal.ComicInfo> _resolveComicInfo({
    required String source,
    required String comicId,
    required dynamic comicInfo,
  }) async {
    if (comicInfo is UnifiedComicDownload) {
      final task = _HistoryDetailTask(downloadKey: '$source:$comicId');
      final info = await database.runInIsolateWithDb(
        (db) => _resolveDownloadComicInfoInWorker(db, task),
      );
      if (info == null) {
        throw StateError('本地下载信息不存在: $source:$comicId');
      }
      return info;
    }
    if (isLocalComicSource(source, comicId) || comicInfo is String) {
      final localPath = normalizeLocalComicPath(
        comicInfo is String && comicInfo.trim().isNotEmpty
            ? comicInfo
            : comicId,
      );
      final title = p.basenameWithoutExtension(localPath);
      final coverPath = await ensureLocalComicCover(localPath) ?? '';
      return normal.ComicInfo(
        id: localPath,
        title: title,
        titleMeta: const [],
        creator: const normal.Creator(
          id: 'local',
          name: '本地',
          avatar: normal.ComicImage(id: '', url: '', name: ''),
        ),
        description: localPath,
        cover: normal.ComicImage(
          id: localPath,
          url: '',
          name: title,
          path: coverPath,
          extern: {'isLocal': true, 'localPath': coverPath},
        ),
        metadata: const [],
      );
    }
    if (comicInfo is PluginReadLaunch) {
      final externalEntry = ExternalReaderMediaRegistry.instance.lookup(
        source,
        comicId,
      );
      if (externalEntry != null) {
        return externalEntry.toNormalComicInfo();
      }
      final comic = comicInfo.snapshot.comic;
      return normal.ComicInfo(
        id: comic.id.isNotEmpty ? comic.id : comicId,
        title: comic.title.isNotEmpty ? comic.title : comicId,
        titleMeta: const [],
        creator: normal.Creator(
          id: source,
          name: comic.extern['artistName']?.toString() ?? source,
          avatar: const normal.ComicImage(id: '', url: '', name: ''),
        ),
        description: '',
        cover: normal.ComicImage(
          id: comic.id.isNotEmpty ? comic.id : comicId,
          url: comic.extern['coverUrl']?.toString() ?? '',
          name: comic.title,
          path: '${comicId}_cover.jpg',
          extern: {'from': source},
        ),
        metadata: const [],
      );
    }
    return _resolveNormalComicInfo(comicInfo);
  }

  normal.ComicInfo _resolveNormalComicInfo(dynamic comicInfo) {
    if (comicInfo is normal.ComicInfo) {
      return comicInfo;
    }
    if (comicInfo is normal.NormalComicAllInfo) {
      return comicInfo.comicInfo;
    }
    if (comicInfo is PluginComicDetailSource) {
      return comicInfo.normalInfo.comicInfo;
    }
    final map = _toDynamicMap(comicInfo);
    final comicInfoMap = _toDynamicMap(map['comicInfo']);
    if (comicInfoMap.isNotEmpty) {
      return normal.ComicInfo.fromJson(comicInfoMap);
    }
    if (_looksLikeComicInfoMap(map)) {
      return normal.ComicInfo.fromJson(map);
    }

    throw StateError('Unsupported comicInfo type: ${comicInfo.runtimeType}');
  }

  Map<String, dynamic> _toDynamicMap(dynamic value) {
    if (value is Map<String, dynamic>) {
      return value;
    }
    if (value is Map) {
      return Map<String, dynamic>.from(value);
    }
    try {
      final normalized = jsonDecode(jsonEncode(value));
      if (normalized is Map) {
        return Map<String, dynamic>.from(normalized);
      }
    } catch (_) {}
    return const <String, dynamic>{};
  }

  bool _looksLikeComicInfoMap(Map<String, dynamic> map) {
    return map['id'] != null &&
        map['title'] != null &&
        map['cover'] is Map &&
        map['creator'] is Map;
  }
}

class _HistoryDetailTask {
  const _HistoryDetailTask({required this.downloadKey});

  final String downloadKey;
}

/// 只读 detailJson 并解析：阅读页打开时那次 2ms 的同步解析移到这里。
Future<normal.ComicInfo?> _resolveDownloadComicInfoInWorker(
  Database db,
  _HistoryDetailTask task,
) async {
  final detailJson = await db.downloads.getDetailJson(task.downloadKey);
  if (detailJson == null || detailJson.isEmpty) return null;
  final detail = jsonDecode(detailJson) as Map<String, dynamic>;
  return normal.NormalComicAllInfo.fromJson(detail).comicInfo;
}

bool _isLocalCover(ComicImage cover) => cover.extern['local'] == true;
