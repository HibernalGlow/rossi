/// 双下载后端的抽象。
///
/// [DownloadBackend] 把「下载任务提交 / 已下载章节查询 / 删除」统一成一套接口，
/// 让详情页、阅读器、删除与导出都不必关心图片到底落在本机还是 `breeze-server`：
///
/// - [LocalDownloadBackend]：原有本地队列 + SQLite 下载库，行为保持不变；
/// - [RemoteDownloadBackend]：把任务提交给服务端，读取服务端下载库，
///   并用 WebSocket 推送的任务 / 进度事件驱动 UI。
///
/// 路由由 `DownloadServiceManager` 负责（见 `download_service_manager.dart`）。
library;

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/main.dart';
import 'package:zephyr/network/server/breeze_server_client.dart';
import 'package:zephyr/network/server/breeze_server_ws.dart';
import 'package:zephyr/object_box/model.dart';
import 'package:zephyr/object_box/model_json_codec.dart';
import 'package:zephyr/page/comic_read/json/common_ep_info_json/common_ep_info_json.dart'
    show Doc;
import 'package:zephyr/page/comic_read/model/normal_comic_ep_info.dart';
import 'package:zephyr/page/download/models/download_chapter.dart';
import 'package:zephyr/service/download/download_chapter_isolate.dart';
import 'package:zephyr/service/download/download_delete_service.dart'
    as local_delete;
import 'package:zephyr/service/download/download_delete_service.dart'
    show DeleteDownloadedChapterResult;
import 'package:zephyr/service/download/download_queue_manager.dart';
import 'package:zephyr/service/download/download_task_repository.dart';
import 'package:zephyr/service/download/models/download_task_json.dart';

/// 下载落到实处的位置。
enum DownloadBackendKind { local, server }

/// 下载后端接口。
abstract class DownloadBackend {
  DownloadBackendKind get kind;

  /// 提交一批章节任务。
  Future<void> enqueueAll(List<DownloadTaskJson> tasks);

  /// 取消某章的下载。
  Future<void> cancelChapter({
    required String from,
    required String comicId,
    required String chapterKey,
  });

  /// 已下载章节 id 集合（`DownloadChapter.id` / requestId / order 形式）。
  Future<Set<String>> downloadedChapterIds({
    required String from,
    required String comicId,
  });

  /// 已下载章节 id 的变化流。
  Stream<Set<String>> watchDownloadedChapterIds({
    required String from,
    required String comicId,
  });

  /// 按 key / order 查找已下载章节。
  Future<DownloadChapterLookup> lookupDownloadedChapter({
    required String from,
    required String comicId,
    List<String> chapterKeys = const <String>[],
    int? order,
    bool fallbackFirst = false,
    bool includeRecord = false,
  });

  /// 删除单章；删的是最后一章时退化为整本删除。
  Future<DeleteDownloadedChapterResult> deleteDownloadedChapter({
    required String from,
    required String comicId,
    required String chapterKey,
  });

  /// 删除整本下载。
  Future<void> deleteWholeComicDownload({
    required String from,
    required String comicId,
  });
}

/// 本地下载后端：完全复用原有队列、SQLite 下载库与删除逻辑。
class LocalDownloadBackend implements DownloadBackend {
  const LocalDownloadBackend();

  static const DownloadTaskRepository _repository = DownloadTaskRepository();

  @override
  DownloadBackendKind get kind => DownloadBackendKind.local;

  @override
  Future<void> enqueueAll(List<DownloadTaskJson> tasks) {
    return DownloadQueueManager.instance.addTasks(tasks);
  }

  @override
  Future<void> cancelChapter({
    required String from,
    required String comicId,
    required String chapterKey,
  }) {
    return DownloadQueueManager.instance.cancelChapterTask(
      from: from,
      comicId: comicId,
      chapterKey: chapterKey,
    );
  }

  @override
  Future<Set<String>> downloadedChapterIds({
    required String from,
    required String comicId,
  }) {
    return _repository.downloadedChapterIds(from: from, comicId: comicId);
  }

  @override
  Stream<Set<String>> watchDownloadedChapterIds({
    required String from,
    required String comicId,
  }) {
    return _repository.watchDownloadedChapterIds(from: from, comicId: comicId);
  }

  @override
  Future<DownloadChapterLookup> lookupDownloadedChapter({
    required String from,
    required String comicId,
    List<String> chapterKeys = const <String>[],
    int? order,
    bool fallbackFirst = false,
    bool includeRecord = false,
  }) {
    return _repository.lookupDownloadedChapter(
      from: from,
      comicId: comicId,
      chapterKeys: chapterKeys,
      order: order,
      fallbackFirst: fallbackFirst,
      includeRecord: includeRecord,
    );
  }

  @override
  Future<DeleteDownloadedChapterResult> deleteDownloadedChapter({
    required String from,
    required String comicId,
    required String chapterKey,
  }) {
    return local_delete.deleteDownloadedChapter(
      from: from,
      comicId: comicId,
      chapterKey: chapterKey,
    );
  }

  @override
  Future<void> deleteWholeComicDownload({
    required String from,
    required String comicId,
  }) {
    return local_delete.deleteWholeComicDownload(from: from, comicId: comicId);
  }

  /// 本机是否有这本漫画的下载记录。
  Future<bool> hasComic({required String from, required String comicId}) async {
    final record = await _repository.findDownloadRecord(from, comicId);
    return record != null;
  }
}

/// 远端下载后端：把任务交给 `breeze-server`，从服务端下载库读取。
///
/// 注：因精力问题，服务端（`breeze-server`）与 Web / C/S 模式目前暂停推进，
/// 现有代码暂作保留。
///
/// 关键设计：
/// - 服务端对同一本漫画只保一个任务（`taskKey = source:comicId`），
///   且**已在队列 / 运行中时直接返回既有任务、不会追加章节**。所以这里在
///   「同一本漫画新增章节」时先取消旧任务、等它停下，再用并集章节重新入队，
///   保证 `EpisodeDownloadController` 的多选追加语义可用。
/// - 服务端任务被映射成内存里的 [DownloadTask]（不写本地库），
///   这样下载任务页可以原样复用现有 UI；合成 id 全部为负数，
///   通过 [taskKeyOfId] 映射回服务端 taskKey。
class RemoteDownloadBackend implements DownloadBackend {
  RemoteDownloadBackend({required this.client, this.ws}) {
    _wsTaskSubscription = ws?.downloadEvents.listen(_onServerTask);
    _wsDbSubscription = ws?.dbChangeEvents.listen((tables) {
      if (tables.contains(_downloadTable)) {
        _invalidateChapters(null);
      }
    });
    _wsLaggedSubscription = ws?.laggedEvents.listen((_) {
      unawaited(refreshTasks());
      _invalidateChapters(null);
    });
  }

  /// 消除「取消旧任务后等待它停下来」的最长等待时间。
  static const Duration _cancelSettleTimeout = Duration(seconds: 3);
  static const Duration _cancelSettleInterval = Duration(milliseconds: 200);
  static const String _downloadTable = 'UnifiedComicDownload';

  /// 服务端 HTTP 客户端。
  final BreezeServerClient client;

  /// 服务端实时事件客户端（可为空：只做轮询）。
  final BreezeServerWsClient? ws;

  StreamSubscription<ServerDownloadTaskView>? _wsTaskSubscription;
  StreamSubscription<List<String>>? _wsDbSubscription;
  StreamSubscription<int>? _wsLaggedSubscription;

  /// 服务端任务快照：taskKey -> TaskView。
  final Map<String, ServerDownloadTaskView> _tasks =
      <String, ServerDownloadTaskView>{};

  /// 服务端任务 → 内存 DownloadTask 的合成 id 映射。
  final Map<String, int> _taskIds = <String, int>{};
  final Map<int, String> _taskKeysById = <int, String>{};
  int _nextSyntheticId = -1;

  /// 章节标题记忆：`source:comicId:chapterKey` -> 标题（服务端 TaskView 里没有）。
  final Map<String, String> _chapterTitles = <String, String>{};

  /// 漫画 / 章节元数据缓存；null 表示「服务端确实没有」，避免反复探测。
  final Map<String, ServerDownloadedComic?> _comicCache =
      <String, ServerDownloadedComic?>{};
  final Map<String, ServerDownloadedChapter?> _chapterCache =
      <String, ServerDownloadedChapter?>{};

  final StreamController<List<DownloadTask>> _tasksController =
      StreamController<List<DownloadTask>>.broadcast();
  final StreamController<String> _chapterInvalidation =
      StreamController<String>.broadcast();

  /// 服务端任务变化流（已映射成 [DownloadTask]，含 `taskInfo` 进度）。
  Stream<List<DownloadTask>> get taskStream => _tasksController.stream;

  // ---------------- 任务 ----------------

  @override
  DownloadBackendKind get kind => DownloadBackendKind.server;

  @override
  Future<void> enqueueAll(List<DownloadTaskJson> tasks) async {
    if (tasks.isEmpty) return;
    final grouped = <String, List<DownloadTaskJson>>{};
    for (final task in tasks) {
      grouped
          .putIfAbsent(_comicKey(task.from, task.comicId), () => [])
          .add(task);
      final chapterKey = task.chapterKey.trim();
      if (chapterKey.isNotEmpty) {
        _chapterTitles['${_comicKey(task.from, task.comicId)}:$chapterKey'] =
            task.chapterRef.title.trim();
      }
    }

    final failures = <Object>[];
    for (final entry in grouped.entries) {
      final group = entry.value;
      final first = group.first;
      final wanted = group
          .map((task) => task.chapterKey.trim())
          .where((key) => key.isNotEmpty)
          .toSet();
      try {
        await _submitComic(
          source: first.from,
          comicId: first.comicId,
          title: first.comicName,
          chapters: wanted,
        );
      } catch (error) {
        failures.add(error);
        logger.w('提交服务端下载任务失败: ${first.from}:${first.comicId}', error: error);
      }
    }
    if (failures.isNotEmpty) {
      throw failures.first;
    }
    await refreshTasks();
    _invalidateChapters(null);
  }

  /// 提交一本漫画的章节集合，必要时先取消旧任务再用并集重新入队。
  Future<ServerDownloadTaskView> _submitComic({
    required String source,
    required String comicId,
    required String title,
    required Set<String> chapters,
  }) async {
    final taskKey = buildDownloadTaskKey(source, comicId);
    final existing = _tasks[taskKey] ?? await _findServerTask(taskKey);
    final ordered = chapters.toList();
    if (existing != null && existing.isActive) {
      final current = existing.chapters.map((key) => key.trim()).toSet();
      // 服务端 chapters 为空表示「整本」，天然覆盖新请求。
      if (current.isEmpty) return existing;
      if (ordered.every(current.contains)) return existing;
      if (!existing.isRunning) {
        // 排队中的任务由服务端自己合并章节（见 download_worker.rs 的
        // merge_requested_chapters），直接重新提交即可，不用先取消。
        final queued = await client.enqueueDownloadTask(
          source: source,
          comicId: comicId,
          title: title,
          chapters: ordered,
        );
        _rememberTask(queued);
        return queued;
      }
      // 运行中的任务章节集合已经被 worker 读走，只能取消后用并集重新入队。
      final merged = <String>[
        ...existing.chapters,
        ...ordered.where((key) => !current.contains(key)),
      ];
      logger.i(
        '服务端任务已在运行，追加章节后重新入队: $taskKey '
        '(${existing.chapters.length} -> ${merged.length})',
      );
      await _cancelAndSettle(existing.key);
      final task = await client.enqueueDownloadTask(
        source: source,
        comicId: comicId,
        title: title,
        chapters: merged,
      );
      _rememberTask(task);
      return task;
    }

    final task = await client.enqueueDownloadTask(
      source: source,
      comicId: comicId,
      title: title,
      chapters: ordered,
    );
    _rememberTask(task);
    return task;
  }

  Future<ServerDownloadTaskView?> _findServerTask(String taskKey) async {
    await refreshTasks();
    return _tasks[taskKey];
  }

  /// 取消服务端任务并等待它退出 active 状态。
  Future<void> _cancelAndSettle(String taskKey) async {
    try {
      _rememberTask(await client.cancelDownloadTask(taskKey));
    } on BreezeServerException catch (error) {
      if (!error.isNotFound) rethrow;
      return;
    }
    final deadline = DateTime.now().add(_cancelSettleTimeout);
    while (DateTime.now().isBefore(deadline)) {
      final task = _tasks[taskKey];
      if (task == null || !task.isActive) return;
      await Future<void>.delayed(_cancelSettleInterval);
      await refreshTasks();
    }
    logger.w('服务端任务取消等待超时: $taskKey');
  }

  @override
  Future<void> cancelChapter({
    required String from,
    required String comicId,
    required String chapterKey,
  }) async {
    final taskKey = buildDownloadTaskKey(from, comicId);
    final task = _tasks[taskKey] ?? await _findServerTask(taskKey);
    if (task == null || !task.isActive) return;
    // 服务端任务粒度是整本漫画：单章取消等同于取消整本任务。
    _rememberTask(await client.cancelDownloadTask(task.key));
    _publishTasks();
  }

  /// 拉取服务端全部任务（UI 首次展示 / WS 断线后补齐）。
  Future<List<DownloadTask>> refreshTasks() async {
    try {
      final tasks = await client.listDownloadTasks();
      _tasks
        ..clear()
        ..addEntries(tasks.map((task) => MapEntry(task.key, task)));
      _publishTasks();
      return _mapTasks();
    } catch (error) {
      logger.w('拉取服务端下载任务失败', error: error);
      return _mapTasks();
    }
  }

  /// 取消服务端的排队 / 运行中任务。
  Future<void> cancelTaskByKey(String taskKey) async {
    try {
      _rememberTask(await client.cancelDownloadTask(taskKey));
    } on BreezeServerException catch (error) {
      logger.w('取消服务端任务失败: $taskKey', error: error);
    }
    _publishTasks();
  }

  /// 重试服务端已结束的任务。
  Future<void> retryTaskByKey(String taskKey) async {
    try {
      _rememberTask(await client.retryDownloadTask(taskKey));
    } on BreezeServerException catch (error) {
      logger.w('重试服务端任务失败: $taskKey', error: error);
    }
    _publishTasks();
  }

  /// 取消服务端当前所有活跃（排队中 / 运行中）任务。
  Future<int> cancelAllActiveTasks() async {
    final activeKeys = <String>[
      for (final task in _tasks.values)
        if (task.isActive && task.key.isNotEmpty) task.key,
    ];
    for (final key in activeKeys) {
      await cancelTaskByKey(key);
    }
    return activeKeys.length;
  }

  /// 从服务端队列移除已结束的任务（不影响磁盘文件）。
  Future<void> removeTaskByKey(String taskKey) async {
    try {
      await client.deleteDownloadTask(taskKey);
      _tasks.remove(taskKey);
    } on BreezeServerException catch (error) {
      logger.w('删除服务端任务失败: $taskKey', error: error);
    }
    _publishTasks();
  }

  /// 合成 id → 服务端 taskKey。
  String? taskKeyOfId(int id) => _taskKeysById[id];

  void _onServerTask(ServerDownloadTaskView task) {
    _rememberTask(task);
    if (!task.isActive) {
      // 任务结束后服务端下载库已经变了，下一轮读取重新查服务端。
      _invalidateChapters(_comicKey(task.source, task.comicId));
    }
    _publishTasks();
  }

  void _rememberTask(ServerDownloadTaskView task) {
    if (task.key.isEmpty) return;
    _tasks[task.key] = task;
  }

  void _publishTasks() {
    if (_tasksController.isClosed) return;
    _tasksController.add(_mapTasks());
  }

  List<DownloadTask> _mapTasks() {
    final views = _tasks.values.toList()
      ..sort((a, b) => a.createdAtMs.compareTo(b.createdAtMs));
    return views.map(_toDownloadTask).toList();
  }

  DownloadTask _toDownloadTask(ServerDownloadTaskView view) {
    final comicKey = _comicKey(view.source, view.comicId);
    final chapterKey = view.chapters.length == 1
        ? view.chapters.first
        : (view.chapters.isEmpty ? '' : view.chapters.last);
    final chapterTitle = _chapterTitles['$comicKey:$chapterKey'] ?? '';
    return DownloadTask()
      ..id = _syntheticIdOf(view.key)
      ..comicId = view.comicId
      ..comicName = view.title
      ..isCompleted = !view.isActive
      ..isDownloading = view.isRunning
      ..status = _statusLabel(view)
      ..taskInfo = DownloadTaskJson(
        from: view.source,
        comicId: view.comicId,
        comicName: view.title,
        chapterRef: DownloadChapterTaskRef(
          chapterId: chapterKey,
          logicalKey: chapterKey,
          title: chapterTitle,
          extern: <String, dynamic>{'serverTaskKey': view.key},
        ),
        stateCode: view.isFailed
            ? 'failed'
            : (view.isActive ? 'running' : 'completed'),
        phaseCode: view.status,
        // 复用现有进度模型：已完成章节 / 总章节 → 百分比。
        completedImages: view.doneChapters,
        totalImages: view.totalChapters,
        lastErrorMessage: view.error ?? '',
      );
  }

  static String _statusLabel(ServerDownloadTaskView view) {
    switch (view.status) {
      case 'queued':
        return t.download.statusWaiting;
      case 'running':
        return t.download.statusStartDownload;
      case 'failed':
        return t.download.notificationFailedTitle;
      case 'completed':
        return t.download.notificationCompleteTitle;
      case 'cancelled':
        return t.download.statusCancelling;
      default:
        return view.status;
    }
  }

  int _syntheticIdOf(String taskKey) {
    final existing = _taskIds[taskKey];
    if (existing != null) return existing;
    final id = _nextSyntheticId--;
    _taskIds[taskKey] = id;
    _taskKeysById[id] = taskKey;
    return id;
  }

  // ---------------- 下载库读取 ----------------

  @override
  Future<Set<String>> downloadedChapterIds({
    required String from,
    required String comicId,
  }) async {
    final comic = await _getComic(from, comicId);
    if (comic == null) return const <String>{};
    final ids = <String>{};
    for (final chapter in comic.chapters) {
      if (chapter.key.isNotEmpty) ids.add(chapter.key);
      if (chapter.order > 0) ids.add(chapter.order.toString());
    }
    return ids;
  }

  @override
  Stream<Set<String>> watchDownloadedChapterIds({
    required String from,
    required String comicId,
  }) async* {
    final key = _comicKey(from, comicId);
    yield await downloadedChapterIds(from: from, comicId: comicId);
    yield* _chapterInvalidation.stream
        .where((changed) => changed.isEmpty || changed.contains(key))
        .asyncMap((_) => downloadedChapterIds(from: from, comicId: comicId));
  }

  @override
  Future<DownloadChapterLookup> lookupDownloadedChapter({
    required String from,
    required String comicId,
    List<String> chapterKeys = const <String>[],
    int? order,
    bool fallbackFirst = false,
    bool includeRecord = false,
  }) async {
    final comic = await _getComic(from, comicId);
    if (comic == null) {
      return const DownloadChapterLookup(
        chapter: null,
        chapterCount: 0,
        record: null,
      );
    }
    ServerDownloadedChapterSummary? matched;
    for (final key in chapterKeys) {
      matched = comic.findChapter(key);
      if (matched != null) break;
    }
    matched ??= order == null ? null : comic.findChapterByOrder(order);
    if (matched == null && fallbackFirst && comic.chapters.isNotEmpty) {
      matched = comic.chapters.first;
    }
    if (matched == null) {
      return DownloadChapterLookup(
        chapter: null,
        chapterCount: comic.chapters.length,
        record: null,
      );
    }
    final chapter = DownloadChapter(
      id: matched.key,
      displayName: matched.title.isEmpty ? matched.key : matched.title,
      order: matched.order,
      requestId: matched.key,
      storageId: matched.key,
      extern: const <String, dynamic>{},
      images: const <DownloadImage>[],
    );
    return DownloadChapterLookup(
      chapter: chapter,
      chapterCount: comic.chapters.length,
      record: includeRecord ? buildDownloadRecord(comic) : null,
    );
  }

  @override
  Future<DeleteDownloadedChapterResult> deleteDownloadedChapter({
    required String from,
    required String comicId,
    required String chapterKey,
  }) async {
    final comic = await _getComic(from, comicId);
    if (comic == null) return DeleteDownloadedChapterResult.notFound;
    final summary = comic.findChapter(chapterKey);
    if (summary == null) {
      // 允许按 order 删除。
      final order = int.tryParse(chapterKey.trim());
      final byOrder = order == null ? null : comic.findChapterByOrder(order);
      if (byOrder == null) return DeleteDownloadedChapterResult.notFound;
      if (comic.chapters.length <= 1) {
        await deleteWholeComicDownload(from: from, comicId: comicId);
        return DeleteDownloadedChapterResult.wholeComicDeleted;
      }
      await _deleteChapter(from, comicId, byOrder.key);
      return DeleteDownloadedChapterResult.chapterDeleted;
    }
    if (comic.chapters.length <= 1) {
      await deleteWholeComicDownload(from: from, comicId: comicId);
      return DeleteDownloadedChapterResult.wholeComicDeleted;
    }
    await _deleteChapter(from, comicId, summary.key);
    return DeleteDownloadedChapterResult.chapterDeleted;
  }

  Future<void> _deleteChapter(
    String from,
    String comicId,
    String chapterKey,
  ) async {
    await client.deleteDownloadedChapter(from, comicId, chapterKey);
    _chapterCache.remove('${_comicKey(from, comicId)}:$chapterKey');
    _invalidateChapters(_comicKey(from, comicId));
  }

  @override
  Future<void> deleteWholeComicDownload({
    required String from,
    required String comicId,
  }) async {
    await client.deleteDownloadedComic(from, comicId);
    _chapterCache.removeWhere(
      (key, _) => key.startsWith('${_comicKey(from, comicId)}:'),
    );
    _invalidateChapters(_comicKey(from, comicId));
  }

  /// 服务端是否有这本漫画的下载。
  Future<bool> hasComic({required String from, required String comicId}) async {
    return await _getComic(from, comicId) != null;
  }

  /// 按 order 读取服务端章节分页，供阅读器直接使用（不需要本地文件）。
  ///
  /// 返回的 `Doc.storageChapterId` 是服务端章节 key，`getCachePicture` 会用它
  /// 定位服务端资产。
  Future<NormalComicEpInfo?> readChapterPages({
    required String from,
    required String comicId,
    required int order,
    String chapterKey = '',
  }) async {
    final comic = await _getComic(from, comicId);
    if (comic == null) return null;
    var summary = comic.findChapter(chapterKey);
    summary ??= comic.findChapterByOrder(order);
    if (summary == null) return null;
    final chapter = await _getChapter(from, comicId, summary.key);
    if (chapter == null || chapter.pages.isEmpty) return null;
    final docs = chapter.pages
        .map(
          (page) => Doc(
            originalName: page.path,
            path: page.path,
            fileServer: page.url,
            id: page.path.isNotEmpty ? page.path : '${page.index}',
            storageChapterId: chapter.key,
            extern: const <String, dynamic>{},
          ),
        )
        .toList();
    return NormalComicEpInfo(
      length: docs.length,
      epPages: docs.length.toString(),
      docs: docs,
      epId: chapter.key,
      epName: chapter.title.isEmpty ? summary.title : chapter.title,
    );
  }

  /// 服务端记录 → [UnifiedComicDownload]，供跳章 / 阅读入口复用本地读取路径。
  UnifiedComicDownload buildDownloadRecord(ServerDownloadedComic comic) {
    final storedChapters = comic.chapters
        .map(
          (chapter) => <String, dynamic>{
            'id': chapter.key,
            'name': chapter.title,
            'order': chapter.order,
            'logicalKey': chapter.key,
            'requestId': chapter.key,
            'taskChapterId': chapter.key,
            'storageChapterId': chapter.key,
            'groupTitle': '',
            'images': const <String>[],
          },
        )
        .toList();
    final eps = comic.chapters
        .map(
          (chapter) => <String, dynamic>{
            'id': chapter.key,
            'name': chapter.title,
            'order': chapter.order,
            'requestId': chapter.key,
            'logicalKey': chapter.key,
            'storageChapterId': chapter.key,
          },
        )
        .toList();
    final detail = <String, dynamic>{
      'normal': <String, dynamic>{
        'comicInfo': <String, dynamic>{
          'title': comic.title,
          'description': comic.description,
          'cover': comic.cover,
          'creator': comic.creator,
          'titleMeta': comic.titleMeta,
          'metadata': comic.metadata,
          'allowDownload': comic.allowDownload,
        },
        'eps': eps,
      },
      'eps': eps,
      'extern': <String, dynamic>{
        'downloadChapters': storedChapters,
        'remote': true,
        'serverSource': comic.source,
      },
    };
    return UnifiedComicDownload.fromJson(<String, dynamic>{
      'uniqueKey': comic.uniqueKey,
      'source': comic.source,
      'comicId': comic.comicId,
      'title': comic.title.isEmpty ? comic.comicId : comic.title,
      'description': comic.description,
      'cover': comicImageToField(comicImageFromField(comic.cover)),
      'creator': creatorToField(creatorFromField(comic.creator)),
      'titleMeta': comicTitleMetaToField(
        comicTitleMetaFromField(comic.titleMeta),
      ),
      'metadata': comicMetadataToField(comicMetadataFromField(comic.metadata)),
      'totalViews': comic.totalViews,
      'totalLikes': comic.totalLikes,
      'totalComments': comic.totalComments,
      'isFavourite': comic.isFavourite,
      'isLiked': comic.isLiked,
      'allowComment': comic.allowComment,
      'allowLike': comic.allowLike,
      'allowFavorite': comic.allowFavorite,
      'allowDownload': comic.allowDownload,
      'chapters': jsonEncode(storedChapters),
      'detailJson': jsonEncode(detail),
      'storageRoot': comic.storageRoot,
      'createdAt': _isoOf(comic.createdAtMs),
      'updatedAt': _isoOf(comic.updatedAtMs),
      'downloadedAt': _isoOf(comic.downloadedAtMs),
      'deleted': false,
      'schemaVersion': 3,
    });
  }

  // ---------------- 图片资产 ----------------

  /// 按「漫画 + 章节提示 + 图片 path」从服务端取图片字节。
  ///
  /// 返回 null 表示服务端没有这本漫画 / 这个章节 / 这张图，
  /// 调用方继续走在线插件兜底。
  Future<Uint8List?> fetchAssetBytes({
    required String source,
    required String comicId,
    required String path,
    String chapterKey = '',
    String storageChapterKey = '',
    String etag = '',
  }) async {
    final wanted = path.trim();
    if (wanted.isEmpty) return null;
    final comic = await _getComic(source, comicId);
    if (comic == null) return null;

    final hints = <String>[
      storageChapterKey.trim(),
      chapterKey.trim(),
    ].where((hint) => hint.isNotEmpty).toSet();

    for (final hint in hints) {
      final chapter = await _getChapter(source, comicId, hint);
      if (chapter == null) continue;
      final page = chapter.findPage(wanted);
      if (page == null) continue;
      try {
        final response = await client.fetchDownloadAsset(
          source: source,
          comicId: comicId,
          chapterId: page.assetChapterId.isEmpty
              ? chapter.key
              : page.assetChapterId,
          path: page.assetKey,
          etag: etag,
        );
        if (response.notModified) return null;
        return response.bytes;
      } on BreezeServerException catch (error) {
        if (error.isNotFound) continue;
        logger.w('读取服务端资产失败: $source:$comicId $wanted', error: error);
        return null;
      }
    }
    return null;
  }

  Future<ServerDownloadedComic?> _getComic(
    String source,
    String comicId,
  ) async {
    final key = _comicKey(source, comicId);
    if (_comicCache.containsKey(key)) return _comicCache[key];
    try {
      final comic = await client.getDownloadedComic(source, comicId);
      _comicCache[key] = comic;
      return comic;
    } catch (error) {
      logger.w('读取服务端下载记录失败: $key', error: error);
      // 网络错误不写缓存，下一次仍然重试。
      return null;
    }
  }

  Future<ServerDownloadedChapter?> _getChapter(
    String source,
    String comicId,
    String chapterKey,
  ) async {
    final key = '${_comicKey(source, comicId)}:$chapterKey';
    if (_chapterCache.containsKey(key)) return _chapterCache[key];
    try {
      final chapter = await client.getDownloadedChapter(
        source,
        comicId,
        chapterKey,
      );
      _chapterCache[key] = chapter;
      return chapter;
    } catch (error) {
      logger.w('读取服务端下载章节失败: $key', error: error);
      return null;
    }
  }

  void _invalidateChapters(String? comicKey) {
    _comicCache.clear();
    _chapterCache.clear();
    if (!_chapterInvalidation.isClosed) {
      _chapterInvalidation.add(comicKey ?? '');
    }
  }

  Future<void> dispose() async {
    await _wsTaskSubscription?.cancel();
    await _wsDbSubscription?.cancel();
    await _wsLaggedSubscription?.cancel();
    await _tasksController.close();
    await _chapterInvalidation.close();
    client.close();
  }

  static String _comicKey(String source, String comicId) =>
      buildDownloadTaskKey(source, comicId);

  static String _isoOf(int millis) {
    final value = millis <= 0 ? 0 : millis;
    return DateTime.fromMillisecondsSinceEpoch(
      value,
      isUtc: true,
    ).toIso8601String();
  }
}
