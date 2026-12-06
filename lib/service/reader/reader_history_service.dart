import 'dart:async';
import 'dart:convert';

import 'package:zephyr/database/database.dart';
import 'package:zephyr/main.dart';
import 'package:zephyr/model/comic_info_meta.dart';
import 'package:zephyr/object_box/model.dart';
import 'package:zephyr/util/async/worker_pool.dart';
import 'package:zephyr/util/rust/rust_loader.dart';
import 'package:zephyr/page/comic_info/json/normal/normal_comic_all_info.dart'
    as normal;
import 'package:zephyr/page/comic_info/method/get_plugin_detail.dart';
import 'package:zephyr/page/comic_read/method/local_read_source_adapter.dart';
import 'package:zephyr/page/comic_read/model/normal_comic_ep_info.dart';
import 'package:zephyr/page/comic_read/model/plugin_read_launch.dart';
import 'package:zephyr/service/reader/comic_read_chapter_repository.dart';
import 'package:zephyr/service/reader/external_reader_media.dart';
import 'package:path/path.dart' as p;
import 'package:zephyr/util/async/worker_pool.dart';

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
/// 封装 ObjectBox 历史记录查询、后台写入与序列化逻辑，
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
  bool _isInserting = false;
  bool _isLoading = true;
  HistorySnapshot Function()? _snapshotProvider;
  String? _markedChapterId;

  /// 绑定代次：每 [loadHistory] 加一。
  ///
  /// 异步结果回来时若代次已经变了，说明这条结果属于上一次绑定，**不许**再写回
  /// [_history] —— 否则新会话读到的是上一次绑定的页码。
  int _generation = 0;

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
    final int generation = ++_generation;
    final isLocal = isLocalComicSource(source, comicId);
    final resolvedComicId = isLocal
        ? normalizeLocalComicPath(comicId)
        : comicId;

    _source = source;
    _comicId = resolvedComicId;
    _externalEntry = ExternalReaderMediaRegistry.instance.lookup(
      source,
      resolvedComicId,
    );
    _lastReportedExternalPage = null;
    final resolvedComicInfo = await _resolveComicInfo(
      source: source,
      comicId: resolvedComicId,
      comicInfo: comicInfo,
    );
    if (generation != _generation) return;
    _comicInfo = resolvedComicInfo;
    _isLoading = true;
    _markedChapterId = null;

    // ADR-0015：外部来源（如 Ptilo）默认不读写 Rossi 本地漫画历史表，防止跨库污染。
    if (_externalEntry != null && !_externalEntry!.persistInHostHistory) {
      _history = null;
      return;
    }

    final loadedHistory = await database.histories.getByKey(
      '$source:$resolvedComicId',
    );
    if (generation != _generation) return;
    _history = loadedHistory;

    final info = _comicInfo;
    if (info != null) {
      _cachedCover = info.cover;
      _cachedCreator = info.creator;
      _cachedTitleMeta = info.titleMeta;
      _cachedMetadata = info.metadata;
    }
    await _refreshDownloadOverrides();
    _lastOverrideRefresh = DateTime.now();
  }

  Future<void> _refreshDownloadOverrides() async {
    final source = _source;
    final comicId = _comicId;
    if (source == null || comicId == null) return;
    // 只取覆盖字段相关的轻量列：不把 chapters/detailJson 拉进 UI isolate。
    final rows = await database.downloads.getShelfByKeys(['$source:$comicId']);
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
    int chapterOrder,
  ) async {
    if (_externalEntry != null && !_externalEntry!.persistInHostHistory) {
      return;
    }
    final source = _source;
    final comicId = _comicId;
    final chapterId = epInfo.epId.trim();
    if (source == null || comicId == null || chapterId.isEmpty) return;
    if (_markedChapterId == chapterId) return;

    _markedChapterId = chapterId;
    try {
      await ComicReadChapterRepository.instance.markRead(
        source: source,
        comicId: comicId,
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
    _snapshotProvider = provider;
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(milliseconds: 500), (_) {
      _writeHistory();
    });
  }

  /// 立即停止周期性保存，并执行一次退出前的最后历史写入。
  Future<void> stop() async {
    _timer?.cancel();
    _timer = null;
    await _writeHistory(force: true);
  }

  Future<void> _writeHistory({bool force = false}) async {
    if (_isLoading || _comicInfo == null) return;
    if (_isInserting) return;
    if (!force &&
        _lastUpdateTime != null &&
        DateTime.now().difference(_lastUpdateTime!).inMilliseconds < 100) {
      return;
    }

    final snapshot = _snapshotProvider?.call();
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

    await _markChapterRead(snapshot.epInfo, snapshot.chapterOrder);

    final currentTime = DateTime.now().toLocal().toString().substring(0, 19);
    _statusController.add(
      '${snapshot.chapterOrder > 0 ? '${snapshot.chapterOrder}-' : ''}'
      '${snapshot.epInfo.epName} / ${snapshot.pageIndex - 1} / $currentTime',
    );

    _isInserting = true;
    try {
      final now = DateTime.now();
      if (_lastOverrideRefresh == null ||
          now.difference(_lastOverrideRefresh!).inSeconds >= 10) {
        await _refreshDownloadOverrides();
        _lastOverrideRefresh = now;
      }

      final timestamp = now.toUtc();
      final source = _source!;
      final comicId = _comicId!;
      final info = _comicInfo!;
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
      _history = entity;
    } catch (e, s) {
      logger.w('后台写入历史记录失败', error: e);
      logger.d(s);
    } finally {
      _isInserting = false;
      _lastUpdateTime = DateTime.now();
    }
  }

  /// 下载记录只取 detailJson，并在后台 isolate 内解析成 ComicInfo。
  Future<normal.ComicInfo> _resolveComicInfo({
    required String source,
    required String comicId,
    required dynamic comicInfo,
  }) async {
    if (comicInfo is UnifiedComicDownload) {
      final handle = database.db.handle;
      final info = await runInIsolate(
        _resolveDownloadComicInfoInWorker,
        _HistoryDetailTask(handle: handle, downloadKey: '$source:$comicId'),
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
  const _HistoryDetailTask({required this.handle, required this.downloadKey});

  final int handle;
  final String downloadKey;
}

/// 只读 detailJson 并解析：阅读页打开时那次 2ms 的同步解析移到这里。
Future<normal.ComicInfo?> _resolveDownloadComicInfoInWorker(
  _HistoryDetailTask task,
) async {
  await initRustLib();
  final detailJson = await Database.fromHandle(task.handle).downloads
      .getDetailJson(task.downloadKey);
  if (detailJson == null || detailJson.isEmpty) return null;
  final detail = jsonDecode(detailJson) as Map<String, dynamic>;
  return normal.NormalComicAllInfo.fromJson(detail).comicInfo;
}

bool _isLocalCover(ComicImage cover) => cover.extern['local'] == true;
