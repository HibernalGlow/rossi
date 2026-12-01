import 'dart:async';
import 'dart:convert';

import 'package:zephyr/main.dart';
import 'package:zephyr/object_box/model.dart';
import 'package:zephyr/object_box/object_box.dart';
import 'package:zephyr/object_box/objectbox.g.dart';
import 'package:zephyr/page/comic_info/json/normal/normal_comic_all_info.dart'
    as normal;
import 'package:zephyr/page/comic_info/method/get_plugin_detail.dart';
import 'package:zephyr/page/comic_read/method/local_read_source_adapter.dart';
import 'package:zephyr/page/comic_read/model/normal_comic_ep_info.dart';
import 'package:zephyr/service/reader/comic_read_chapter_repository.dart';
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
    final resolvedComicInfo = await _resolveNormalComicInfo(
      source: source,
      comicId: resolvedComicId,
      comicInfo: comicInfo,
    );
    if (generation != _generation) return;
    _comicInfo = resolvedComicInfo;
    _isLoading = true;
    _markedChapterId = null;

    final query = objectbox.unifiedHistoryBox
        .query(
          UnifiedComicHistory_.uniqueKey.equals('$source:$resolvedComicId'),
        )
        .build();
    try {
      _history = await query.findFirstAsync();
    } finally {
      query.close();
    }
  }

  /// 上次加载到的历史页码，未加载或为 null 时返回 0。
  int get lastPageIndex => _history?.pageIndex ?? 0;

  /// 标记数据加载完成，可以开始写入。
  void markLoaded() => _isLoading = false;

  /// 阅读器首屏就绪后立即记录当前章节已读。
  void markCurrentChapterRead() {
    final snapshot = _snapshotProvider?.call();
    if (snapshot == null) return;
    _markChapterRead(snapshot.epInfo, snapshot.chapterOrder);
  }

  /// 章节切换时由周期保存顺带记录；同一章只写一次。
  void _markChapterRead(NormalComicEpInfo epInfo, int chapterOrder) {
    final source = _source;
    final comicId = _comicId;
    final chapterId = epInfo.epId.trim();
    if (source == null || comicId == null || chapterId.isEmpty) return;
    if (_markedChapterId == chapterId) return;

    try {
      ComicReadChapterRepository.instance.markRead(
        source: source,
        comicId: comicId,
        chapterId: chapterId,
        chapterTitle: epInfo.epName,
        chapterOrder: chapterOrder,
      );
      _markedChapterId = chapterId;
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

    _markChapterRead(snapshot.epInfo, snapshot.chapterOrder);

    final currentTime = DateTime.now().toLocal().toString().substring(0, 19);
    _statusController.add(
      '${snapshot.chapterOrder > 0 ? '${snapshot.chapterOrder}-' : ''}'
      '${snapshot.epInfo.epName} / ${snapshot.pageIndex - 1} / $currentTime',
    );

    _isInserting = true;
    try {
      final timestamp = DateTime.now().toUtc();
      final payload = <String, dynamic>{
        'source': _source,
        'comicId': _comicId,
        'normalInfo': _serializeComicInfo(_comicInfo!),
        'chapterId': snapshot.epInfo.epId,
        'chapterTitle': snapshot.epInfo.epName,
        'chapterOrder': snapshot.chapterOrder,
        'pageIndex': snapshot.pageIndex,
        'timestamp': timestamp.toIso8601String(),
      };
      final storeRef = objectbox.store.reference;
      final historyJson = await runInWorker(
        () => withAttachedObjectBox(
          storeRef,
          (box) => _upsertUnifiedHistoryOnWorker(box, payload),
        ),
      );
      _history = UnifiedComicHistory.fromJson(historyJson);
    } catch (e, s) {
      logger.w('后台写入历史记录失败', error: e);
      logger.d(s);
    } finally {
      _isInserting = false;
      _lastUpdateTime = DateTime.now();
    }
  }

  Future<normal.ComicInfo> _resolveNormalComicInfo({
    required String source,
    required String comicId,
    required dynamic comicInfo,
  }) async {
    if (comicInfo is normal.ComicInfo) {
      return comicInfo;
    }
    if (comicInfo is normal.NormalComicAllInfo) {
      return comicInfo.comicInfo;
    }
    if (comicInfo is PluginComicDetailSource) {
      return comicInfo.normalInfo.comicInfo;
    }
    if (comicInfo is UnifiedComicDownload) {
      return runInIsolate(_parseComicInfoFromDetailJson, comicInfo.detailJson);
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

  Map<String, dynamic> _serializeComicInfo(normal.ComicInfo info) {
    final normalized = jsonDecode(jsonEncode(info.toJson()));
    if (normalized is Map) {
      return Map<String, dynamic>.from(normalized);
    }
    throw StateError('Failed to serialize ComicInfo');
  }
}

Future<Map<String, dynamic>> _upsertUnifiedHistoryOnWorker(
  ObjectBox objectbox,
  Map<String, dynamic> payload,
) async {
  final source = payload['source']?.toString() ?? '';
  final comicId = payload['comicId']?.toString() ?? '';
  final normalInfo = normal.ComicInfo.fromJson(
    _toWorkerMap(payload['normalInfo']),
  );
  final chapterId = payload['chapterId']?.toString() ?? '';
  final chapterTitle = payload['chapterTitle']?.toString() ?? '';
  final chapterOrder = (payload['chapterOrder'] as num?)?.toInt() ?? 0;
  final pageIndex = (payload['pageIndex'] as num?)?.toInt() ?? 0;
  final timestamp = DateTime.parse(
    payload['timestamp']?.toString() ??
        DateTime.now().toUtc().toIso8601String(),
  ).toUtc();

  final key = '$source:$comicId';
  final downloadQuery = objectbox.unifiedDownloadBox
      .query(UnifiedComicDownload_.uniqueKey.equals(key))
      .build();
  final download = downloadQuery.findFirst();
  downloadQuery.close();
  final titleOverride = download != null && !download.deleted
      ? download.titleOverride?.trim() ?? ''
      : '';
  final coverOverride = download != null && !download.deleted
      ? download.coverOverride?.trim() ?? ''
      : '';
  final effectiveTitle = titleOverride.isNotEmpty
      ? download!.title
      : normalInfo.title;
  final effectiveCover = coverOverride.isNotEmpty
      ? download!.cover
      : _normalizeWorkerFlexMapString(normalInfo.cover);
  final query = objectbox.unifiedHistoryBox
      .query(UnifiedComicHistory_.uniqueKey.equals(key))
      .build();

  try {
    final existing = query.findFirst();
    final nextCover = existing != null && _isLocalCover(existing.cover)
        ? existing.cover
        : effectiveCover;
    final entity =
        existing ??
        UnifiedComicHistory(
          uniqueKey: key,
          source: source,
          comicId: comicId,
          title: effectiveTitle,
          description: normalInfo.description,
          cover: nextCover,
          creator: _normalizeWorkerFlexMapString(normalInfo.creator),
          titleMeta: _normalizeWorkerFlexListString(normalInfo.titleMeta),
          metadata: _normalizeWorkerMetadataString(normalInfo.metadata),
          chapterId: chapterId,
          chapterTitle: chapterTitle,
          chapterOrder: chapterOrder,
          pageIndex: pageIndex,
          createdAt: timestamp,
          lastReadAt: timestamp,
          updatedAt: timestamp,
          deleted: false,
          schemaVersion: 2,
        );

    entity
      ..title = effectiveTitle
      ..description = normalInfo.description
      ..cover = nextCover
      ..creator = _normalizeWorkerFlexMapString(normalInfo.creator)
      ..titleMeta = _normalizeWorkerFlexListString(normalInfo.titleMeta)
      ..metadata = _normalizeWorkerMetadataString(normalInfo.metadata)
      ..chapterId = chapterId
      ..chapterTitle = chapterTitle
      ..chapterOrder = chapterOrder
      ..pageIndex = pageIndex
      ..lastReadAt = timestamp
      ..updatedAt = timestamp
      ..deleted = false;

    entity.id = objectbox.unifiedHistoryBox.put(entity);
    return entity.toJson();
  } finally {
    query.close();
  }
}

bool _isLocalCover(String raw) {
  try {
    final decoded = jsonDecode(raw);
    if (decoded is Map) {
      final extern = decoded['extern'];
      return extern is Map && extern['local'] == true;
    }
  } catch (_) {}
  return false;
}

Map<String, dynamic> _toWorkerMap(dynamic value) {
  if (value is Map<String, dynamic>) {
    return value;
  }
  if (value is Map) {
    return Map<String, dynamic>.from(value);
  }
  return const <String, dynamic>{};
}

Map<String, dynamic> _normalizeWorkerFlexMap(dynamic value) {
  final encoded = jsonEncode(value);
  final decoded = jsonDecode(encoded);
  if (decoded is Map) {
    return Map<String, dynamic>.from(decoded);
  }
  return <String, dynamic>{};
}

List<Map<String, dynamic>> _normalizeWorkerFlexList(List<dynamic> value) {
  final encoded = jsonEncode(value);
  final decoded = jsonDecode(encoded);
  if (decoded is List) {
    return decoded
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }
  return <Map<String, dynamic>>[];
}

String _normalizeWorkerFlexMapString(dynamic value) {
  return jsonEncode(_normalizeWorkerFlexMap(value));
}

String _normalizeWorkerFlexListString(List<dynamic> value) {
  return jsonEncode(_normalizeWorkerFlexList(value));
}

String _normalizeWorkerMetadataString(List<dynamic> value) {
  final normalized = _normalizeWorkerFlexList(value);
  return jsonEncode(normalized);
}

normal.ComicInfo _parseComicInfoFromDetailJson(String detailJson) {
  final detail = jsonDecode(detailJson) as Map<String, dynamic>;
  return normal.NormalComicAllInfo.fromJson(detail).comicInfo;
}
