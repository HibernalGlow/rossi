import 'dart:convert';

import 'package:zephyr/main.dart';
import 'package:zephyr/object_box/model.dart';
import 'package:zephyr/object_box/objectbox.g.dart';
import 'package:zephyr/page/download/adapters/download_chapter_matcher.dart';
import 'package:zephyr/page/download/models/download_chapter.dart';
import 'package:zephyr/page/download/models/unified_comic_download.dart';
import 'package:zephyr/service/download/download_chapter_isolate.dart';
import 'package:zephyr/service/download/models/download_task_json.dart';
import 'package:zephyr/util/async/worker_pool.dart';

/// DownloadTask 的唯一读写入口。
///
/// ObjectBox 实体暂时保持兼容，任务 payload 和检查点都存放在
/// [DownloadTask.dbTaskInfoStr] 对应的版本化 JSON 中。这样旧任务仍可读取，
/// 新任务可以在进程退出后恢复章节级进度。
class DownloadTaskRepository {
  const DownloadTaskRepository();

  /// taskKey -> DownloadTask.id 缓存。taskKey 一旦写入不可变；
  /// 命中时仍校验实体存在且 key 一致，外部直接删库导致的过期项会被清掉。
  static final Map<String, int> _taskKeyCache = <String, int>{};

  /// 同 taskKey 后台写的串行链。后台写是 fire-and-forget，必须保证
  /// 同一任务的写按序落库，状态迁移前调 [flushTaskWrites] 排空。
  static final Map<String, Future<void>> _pendingTaskWrites =
      <String, Future<void>>{};

  List<DownloadTask> getAll({bool incompleteOnly = false}) {
    final tasks = objectbox.downloadTaskBox.getAll();
    if (!incompleteOnly) return tasks;
    return tasks.where((task) => !task.isCompleted).toList();
  }

  DownloadTask? findByTaskKey(String taskKey, {bool incompleteOnly = false}) {
    DownloadTask? result;
    final normalizedKey = taskKey.trim();
    if (normalizedKey.isNotEmpty) {
      final cachedId = _taskKeyCache[normalizedKey];
      if (cachedId != null) {
        final cached = objectbox.downloadTaskBox.get(cachedId);
        if (cached != null &&
            (!incompleteOnly || !cached.isCompleted) &&
            _taskKeyOf(cached) == normalizedKey) {
          return cached;
        }
        _taskKeyCache.remove(normalizedKey);
      }
      for (final task in getAll(incompleteOnly: incompleteOnly)) {
        if (_taskKeyOf(task) == normalizedKey) {
          result = task;
          _taskKeyCache[normalizedKey] = task.id;
          break;
        }
      }
    }
    return result;
  }

  /// 本漫画的全部任务（单章节任务模型下一本漫画可能同时有多个任务）。
  List<DownloadTask> findTasksForComic({
    required String from,
    required String comicId,
    bool incompleteOnly = false,
  }) {
    final normalizedFrom = from.trim();
    final normalizedId = comicId.trim();
    return getAll(incompleteOnly: incompleteOnly).where((task) {
      final payload = readPayload(task);
      if (payload == null) return false;
      return payload.from.trim() == normalizedFrom &&
          payload.comicId.trim() == normalizedId;
    }).toList();
  }

  /// 查找本漫画的本地下载记录，没有返回 null。
  UnifiedComicDownload? findDownloadRecord(String from, String comicId) {
    try {
      return objectbox.unifiedDownloadBox
          .query(
            UnifiedComicDownload_.uniqueKey.equals(
              buildDownloadTaskKey(from, comicId),
            ),
          )
          .build()
          .findFirst();
    } catch (_) {
      return null;
    }
  }

  /// 查找某本漫画的未完成任务（章节级任务也包含）。
  ///
  /// [findByPayload] 用的是漫画级 taskKey，而实际下载任务是章节级 key，
  /// 不能用来判断“这本漫画是否还有下载在跑”。
  List<DownloadTask> findIncompleteByComic({
    required String from,
    required String comicId,
  }) {
    final normalizedFrom = from.trim();
    final normalizedComicId = comicId.trim();
    if (normalizedFrom.isEmpty || normalizedComicId.isEmpty) {
      return const <DownloadTask>[];
    }
    return getAll().where((task) {
      if (task.isCompleted && !task.isDownloading) return false;
      if (task.comicId.trim() != normalizedComicId) return false;
      final payload = readPayload(task);
      if (payload == null) return true;
      return payload.from.trim() == normalizedFrom;
    }).toList();
  }

  /// 一次后台 isolate 调用完成：读下载记录、解析章节、匹配目标章节，可选返回记录本体。
  Future<DownloadChapterLookup> lookupDownloadedChapter({
    required String from,
    required String comicId,
    List<String> chapterKeys = const <String>[],
    int? order,
    bool fallbackFirst = false,
    bool includeRecord = false,
  }) {
    final storeRef = objectbox.store.reference;
    return runInIsolate(
      lookupDownloadedChapterInIsolate,
      DownloadChapterLookupTask(
        storeRef: storeRef,
        downloadKey: buildDownloadTaskKey(from, comicId),
        chapterKeys: chapterKeys,
        order: order,
        fallbackFirst: fallbackFirst,
        includeRecord: includeRecord,
      ),
    );
  }

  /// 按章节 key 查找本地已下载章节，找不到返回 null。
  ///
  /// [chapterKey] 可以是逻辑 id / requestId / order 字符串中的任意一个。
  /// 阅读入口统一用它判断“该章是否已下载”，命中则直接读本地。
  DownloadChapter? findDownloadedChapter({
    required String from,
    required String comicId,
    required String chapterKey,
  }) {
    final record = findDownloadRecord(from, comicId);
    if (record == null || chapterKey.trim().isEmpty) return null;
    const matcher = DownloadChapterMatcher();
    try {
      for (final chapter in resolveDownloadChapters(record)) {
        if (matcher.matches(chapter, chapterKey.trim())) return chapter;
      }
    } catch (_) {
      return null;
    }
    return null;
  }

  /// 按章节查找未完成任务。章节 key 必须是逻辑身份
  ///（logicalKey > chapterId > requestId，见 [downloadChapterKeyOfRef]）。
  DownloadTask? findByChapterKey({
    required String from,
    required String comicId,
    required String chapterKey,
    bool incompleteOnly = false,
  }) {
    return findByTaskKey(
      buildDownloadChapterTaskKey(from, comicId, chapterKey),
      incompleteOnly: incompleteOnly,
    );
  }

  DownloadTaskJson? readPayload(DownloadTask task) {
    try {
      return task.taskInfo;
    } catch (error, stackTrace) {
      logger.e(
        '读取下载任务 payload 失败: taskId=${task.id}',
        error: error,
        stackTrace: stackTrace,
      );
      return null;
    }
  }

  int putPayload(
    DownloadTask task,
    DownloadTaskJson payload, {
    String? status,
    bool? isDownloading,
    bool? isCompleted,
  }) {
    task
      ..taskInfo = payload
      ..comicId = payload.comicId
      ..comicName = payload.comicName;
    if (status != null) task.status = status;
    if (isDownloading != null) task.isDownloading = isDownloading;
    if (isCompleted != null) task.isCompleted = isCompleted;
    final id = objectbox.downloadTaskBox.put(task);
    _taskKeyCache[payload.taskKey] = id;
    return id;
  }

  int putState(
    DownloadTask task, {
    DownloadTaskJson? payload,
    String? status,
    bool? isDownloading,
    bool? isCompleted,
  }) {
    if (payload != null) {
      task
        ..taskInfo = payload
        ..comicId = payload.comicId
        ..comicName = payload.comicName;
    }
    if (status != null) task.status = status;
    if (isDownloading != null) task.isDownloading = isDownloading;
    if (isCompleted != null) task.isCompleted = isCompleted;
    final id = objectbox.downloadTaskBox.put(task);
    if (payload != null) _taskKeyCache[payload.taskKey] = id;
    return id;
  }

  /// 后台写任务库（checkpoint / 状态同步等高频写）。
  ///
  /// 纯数据进、出：payload 在主线程拼好，以 JSON 字符串传入；worker 里只做
  /// get + 赋值 + put，不读主线程任何对象。返回 worker 侧耗时（毫秒）。
  Future<void> putTaskWriteBackground({
    required String taskKey,
    required int taskId,
    String? status,
    bool? isDownloading,
    bool? isCompleted,
    String? payloadJson,
  }) {
    final normalizedKey = taskKey.trim();
    final args = <String, dynamic>{'id': taskId};
    if (status != null) args['status'] = status;
    if (isDownloading != null) args['isDownloading'] = isDownloading;
    if (isCompleted != null) args['isCompleted'] = isCompleted;
    if (payloadJson != null) args['payloadJson'] = payloadJson;
    final prev = _pendingTaskWrites[normalizedKey] ?? Future.value();
    late final Future<void> next;
    next = prev.then(
      (_) => objectbox.store.runInTransactionAsync<int, Map<String, dynamic>>(
        TxMode.write,
        _applyDownloadTaskWrite,
        args,
      ),
    );
    _pendingTaskWrites[normalizedKey] = next;
    next.whenComplete(() {
      if (identical(_pendingTaskWrites[normalizedKey], next)) {
        _pendingTaskWrites.remove(normalizedKey);
      }
    });
    return next;
  }

  /// 排空指定任务的后台写。状态迁移（完成/失败/取消/重试/删除）前必须调，
  /// 否则在途的旧写可能覆盖新状态。
  Future<void> flushTaskWrites(String taskKey) {
    return _pendingTaskWrites[taskKey.trim()] ?? Future.value();
  }

  void resetInterruptedTasks() {
    final interrupted = getAll(incompleteOnly: true)
        .where((task) => task.isDownloading)
        .toList();
    if (interrupted.isEmpty) return;

    for (final task in interrupted) {
      final payload = readPayload(task);
      task.isDownloading = false;
      if (payload != null) {
        task.taskInfo = payload.copyWith(
          stateCode: 'queued',
          phaseCode: 'resume',
          lastErrorCode: '',
          lastErrorMessage: '',
        );
      }
    }
    objectbox.downloadTaskBox.putMany(interrupted);
    logger.i('重置了 ${interrupted.length} 个中断的下载任务');
  }

  /// 摘掉上次进程留下的「取消中」残留行，返回被摘掉的任务 key。
  ///
  /// 取消分两段落库：取消态先写进行，删行由当时在飞的 worker 在收尾时执行。
  /// 进程被杀或 worker 没能结束时，这一行会永远留在库里：它的
  /// `isCompleted == true`，队列调度与所有 `incompleteOnly` 查询都看不见它，
  /// 于是再没有任何路径会去删它。只能启动时按取消态清一次。
  ///
  /// 只摘取消态的行：完成/失败/暂停的行是给用户看的，不动。
  List<String> removeCancelledTaskRecords() {
    final orphans = objectbox.downloadTaskBox
        .getAll()
        .where((task) => task.isCompleted && _isCancelledRecord(task))
        .toList();
    if (orphans.isEmpty) return const [];

    final removedKeys = <String>[];
    for (final task in orphans) {
      removedKeys.add(downloadTaskKeyOf(task));
      objectbox.downloadTaskBox.remove(task.id);
    }
    logger.i('清理了 ${removedKeys.length} 个取消后未收尾的下载任务记录');
    return removedKeys;
  }

  /// 该行是否已被标记为取消。
  ///
  /// 认 `stateCode == 'cancelled'`（新数据）外还认状态文字，是为了清掉本仓
  /// 改这个字段之前就已经卡住的旧行。
  bool _isCancelledRecord(DownloadTask task) {
    if (readPayload(task)?.stateCode == 'cancelled') return true;
    final status = task.status;
    return status.contains('取消') || status.toLowerCase().contains('cancel');
  }

  String _taskKeyOf(DownloadTask task) {
    final payload = readPayload(task);
    if (payload != null) return payload.taskKey;
    return task.comicId.trim();
  }
}

String downloadTaskKeyOf(DownloadTask task) {
  try {
    final payload = task.taskInfo;
    if (payload != null) return payload.taskKey;
  } catch (e, st) {
    logger.e(e, stackTrace: st);
    // 旧任务 payload 损坏时仍使用实体中的 comicId 作为最后回退。
  }
  return task.comicId.trim();
}

/// 后台 isolate 里执行单条任务写（顶层函数，可跨 isolate 传递）。
///
/// 只碰传入的纯数据，不读主线程任何对象；实体不存在（已被删）则跳过。
/// 返回 worker 侧耗时毫秒数。
int _applyDownloadTaskWrite(Store store, Map<String, dynamic> args) {
  final sw = Stopwatch()..start();
  final box = store.box<DownloadTask>();
  final task = box.get(args['id'] as int);
  if (task != null) {
    task.status = (args['status'] as String?) ?? task.status;
    task.isDownloading = (args['isDownloading'] as bool?) ?? task.isDownloading;
    task.isCompleted = (args['isCompleted'] as bool?) ?? task.isCompleted;
    final payloadJson = args['payloadJson'] as String?;
    if (payloadJson != null) {
      task.taskInfo = DownloadTaskJson.fromJson(
        jsonDecode(payloadJson) as Map<String, dynamic>,
      );
    }
    box.put(task);
  }
  return sw.elapsedMilliseconds;
}
