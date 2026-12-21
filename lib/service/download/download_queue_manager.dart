import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/database/repositories/download_task_repository.dart'
    as db_repo;
import 'package:zephyr/main.dart';
import 'package:zephyr/network/http/plugin/qjs_download_runtime.dart';
import 'package:zephyr/object_box/model.dart';
import 'package:zephyr/page/download/adapters/download_chapter_adapter.dart';
import 'package:zephyr/service/download/comic_download_task.dart';
import 'package:zephyr/service/download/download_asset_store.dart';
import 'package:zephyr/service/download/download_cancel_signal.dart';
import 'package:zephyr/service/download/download_notification_reporter.dart';
import 'package:zephyr/service/download/download_task_repository.dart';
import 'package:zephyr/service/download/models/download_task_json.dart';
import 'package:zephyr/service/lifecycle/foreground_task/foreground_task_service.dart';
import 'package:zephyr/service/lifecycle/ios_background_keep_alive_service.dart';
import 'package:zephyr/service/lifecycle/ohos_background_task_service.dart';

import 'package:zephyr/util/error/error_filter.dart';
import 'package:zephyr/util/system/macos_activity.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/widgets/toast.dart';
import 'package:zephyr/util/platform/platform_compat.dart';

const _kQjsRuntimeCancelledMessage = '__QJS_RUNTIME_CANCELLED__';

/// 下载进度信息
class DownloadProgress {
  final String comicName;
  final String message;
  final bool isCompleted;
  final bool isFailed;

  /// 当前章节下载百分比（0-100），阶段切换等未知场景为 null。
  final int? percent;

  DownloadProgress({
    required this.comicName,
    required this.message,
    this.isCompleted = false,
    this.isFailed = false,
    this.percent,
  });
}

/// 跨平台下载队列管理器（单例）
///
/// 任务粒度为单章节：点 1 章建 1 个任务，多选 N 章建 N 个任务，队列串行执行。
/// 在所有平台的主 Isolate 中运行，负责统一下载调度。
/// Android 端配合前台服务使用；前台服务与「后台保活」共用，仅用于提权与通知展示。
class DownloadQueueManager {
  static final DownloadQueueManager instance = DownloadQueueManager._();

  DownloadQueueManager._();

  static const _taskRepository = DownloadTaskRepository();

  String _downloadingTaskKey = "";

  bool _isProcessing = false;
  bool _processQueueRunning = false;
  bool _recheckQueueAfterRun = false;
  StreamSubscription? _watchSubscription;
  Timer? _startupResumeTimer;
  bool _startupResumeWaiting = false;
  bool _failureDialogShowing = false;
  final Set<int> _startupResumeTaskIds = <int>{};

  /// 进度 Stream，供 UI 和前台服务通知监听
  final _progressController = StreamController<DownloadProgress>.broadcast();

  Stream<DownloadProgress> get progressStream => _progressController.stream;

  /// 当前是否有任务在执行
  bool get isProcessing => _isProcessing;

  /// 取消当前正在执行的下载任务
  ///
  /// 如果当前没有运行中的任务，此方法无任何副作用。
  void cancelCurrentTask() {
    unawaited(_cancelCurrentTaskFromQueue());
  }

  Future<void> _cancelCurrentTaskFromQueue() async {
    final downloadingTasks = (await _taskRepository.getAll(
      incompleteOnly: true,
    )).where((task) => task.isDownloading).toList();
    final downloadingTask = downloadingTasks.isEmpty
        ? null
        : downloadingTasks.first;

    if (downloadingTask != null) {
      logger.i('收到取消请求，正在取消当前任务: ${downloadingTask.comicName}');
      await _cancelTask(downloadingTask);
      return;
    }

    if (_downloadingTaskKey.isEmpty) {
      return;
    }

    final fallbackTask = await _taskRepository.findByTaskKey(
      _downloadingTaskKey,
      incompleteOnly: true,
    );

    if (fallbackTask != null) {
      logger.i('收到取消请求(回退匹配)，正在取消任务: ${fallbackTask.comicName}');
      await _cancelTask(fallbackTask);
    }
  }

  /// 取消指定章节的下载任务。
  ///
  /// 排队中的任务直接摘除；正在下载的章节走取消信号，worker 会删掉该章
  /// 已下的散图后结束任务，队列继续下载其他章节。
  Future<void> cancelChapterTask({
    required String from,
    required String comicId,
    required String chapterKey,
  }) async {
    await cancelChapterTasks(
      from: from,
      comicId: comicId,
      chapterKeys: <String>[chapterKey],
    );
  }

  /// 批量取消同一本漫画下的多个章节下载任务。
  Future<int> cancelChapterTasks({
    required String from,
    required String comicId,
    required Iterable<String> chapterKeys,
  }) async {
    final normalizedFrom = from.trim();
    final normalizedComicId = comicId.trim();
    final wantedTaskKeys = <String>{
      for (final key in chapterKeys)
        if (key.trim().isNotEmpty)
          buildDownloadChapterTaskKey(normalizedFrom, normalizedComicId, key),
    };
    if (wantedTaskKeys.isEmpty) return 0;

    final tasks = await database.downloadTasks.listByComicId(normalizedComicId);
    final matched = <DownloadTask>[
      for (final task in tasks)
        if (!task.isCompleted &&
            wantedTaskKeys.contains(downloadTaskKeyOf(task)))
          task,
    ];
    return _cancelTaskEntities(matched);
  }

  /// 取消指定漫画的全部未完成下载任务（包含下载中、排队中与失败任务）。
  Future<int> cancelComicTasks({
    required String from,
    required String comicId,
  }) async {
    final normalizedFrom = from.trim();
    final normalizedComicId = comicId.trim();
    if (normalizedFrom.isEmpty || normalizedComicId.isEmpty) return 0;

    final tasks = await _taskRepository.findIncompleteByComic(
      from: normalizedFrom,
      comicId: normalizedComicId,
    );
    return _cancelTaskEntities(tasks);
  }

  /// 按任务 ID 批量取消多个未完成下载任务。
  Future<int> cancelTasksByIds(Iterable<int> taskIds) async {
    final wantedIds = <int>{
      for (final id in taskIds)
        if (id > 0) id,
    };
    if (wantedIds.isEmpty) return 0;

    final incomplete = await database.downloadTasks.listIncomplete();
    final matched = <DownloadTask>[
      for (final task in incomplete)
        if (wantedIds.contains(task.id)) task,
    ];
    return _cancelTaskEntities(matched);
  }

  /// 取消队列中全部未完成下载任务。
  Future<int> cancelAllTasks() async {
    final incomplete = await database.downloadTasks.listIncomplete();
    return _cancelTaskEntities(incomplete);
  }

  /// 批量取消核心实现：
  /// 1. 先单事务批量删除所有非下载中任务（排队/失败），防止先取消当前下载中任务后
  ///    `finally` 中的 `_processQueue()` 立刻自动拉起刚准备取消的下一章；
  /// 2. 合并按漫画目录清理曾落盘的散图与 `.part` 临时文件（单次扫描，绝不逐章全盘扫描）；
  /// 3. 最后对正在下载中的任务发取消信号，由 worker 清理该章散图后结束。
  Future<int> _cancelTaskEntities(List<DownloadTask> targets) async {
    if (targets.isEmpty) return 0;

    final queuedOrFailed = <DownloadTask>[];
    final downloading = <DownloadTask>[];
    final seenIds = <int>{};
    for (final task in targets) {
      if (task.isCompleted || !seenIds.add(task.id)) continue;
      if (task.isDownloading) {
        downloading.add(task);
      } else {
        queuedOrFailed.add(task);
      }
    }

    if (queuedOrFailed.isNotEmpty) {
      logger.i('批量取消排队/失败任务: count=${queuedOrFailed.length}');
      final idsToRemove = <int>[];
      final tempKeysByComic = <({String from, String comicId}), Set<String>>{};
      final fallbackTempKeys = <String>{};

      for (final task in queuedOrFailed) {
        final taskKey = downloadTaskKeyOf(task);
        await _taskRepository.flushTaskWrites(taskKey);
        idsToRemove.add(task.id);

        final payload = _taskRepository.readPayload(task);
        // 只有曾经启动过下载（attempt > 0）或已记下散图的任务才可能留有临时文件。
        if (payload != null &&
            (payload.attempt > 0 || payload.imagePaths.isNotEmpty)) {
          final from = payload.from.trim();
          final comicId = payload.comicId.trim();
          if (from.isNotEmpty && comicId.isNotEmpty) {
            tempKeysByComic
                .putIfAbsent((from: from, comicId: comicId), () => <String>{})
                .add(taskKey);
          } else {
            fallbackTempKeys.add(taskKey);
          }
        }
      }

      await database.downloadTasks.removeByIds(idsToRemove);

      for (final task in queuedOrFailed) {
        await _deleteTaskChapterFiles(task);
      }

      for (final entry in tempKeysByComic.entries) {
        try {
          await cleanupDownloadTasksTemporaryFiles(
            entry.value,
            from: entry.key.from,
            comicId: entry.key.comicId,
          );
        } catch (e, s) {
          logger.w(
            '清理批量取消任务临时文件失败: ${entry.key.from}:${entry.key.comicId}',
            error: e,
            stackTrace: s,
          );
        }
      }
      if (fallbackTempKeys.isNotEmpty) {
        try {
          await cleanupDownloadTasksTemporaryFiles(fallbackTempKeys);
        } catch (e, s) {
          logger.w('清理批量取消任务临时文件失败', error: e, stackTrace: s);
        }
      }
    }

    for (final task in downloading) {
      logger.i('批量取消正在下载任务: ${task.comicName}');
      await _cancelTask(task);
    }

    return queuedOrFailed.length + downloading.length;
  }

  /// 删除任务 payload 里已记录的章节散图（取消排队任务时用）。
  Future<void> _deleteTaskChapterFiles(DownloadTask dbTask) async {
    DownloadTaskJson? payload;
    try {
      payload = dbTask.taskInfo;
    } catch (_) {
      return;
    }
    if (payload == null || payload.imagePaths.isEmpty) return;
    final chapter = const DownloadChapterAdapter().fromTaskRef(
      payload.chapterRef,
    );
    await DownloadAssetStore.deleteDownloadedFiles(
      from: payload.from,
      cartoonId: payload.comicId,
      effectiveStorageChapterId: chapter.effectiveStorageId,
      docPaths: payload.imagePaths,
    );
  }

  Future<void> _cancelTask(DownloadTask dbTask) async {
    final taskKey = downloadTaskKeyOf(dbTask);
    // 先排空在途写，再落取消态，防止旧 checkpoint 复活任务。
    await _taskRepository.flushTaskWrites(taskKey);
    dbTask.status = t.download.statusCancelling;
    dbTask.isDownloading = false;
    dbTask.isCompleted = true;
    await database.downloadTasks.put(dbTask);
    triggerDownloadCancelSignal(taskKey);

    final source = dbTask.taskInfo?.from;
    if (source != null && source.isNotEmpty) {
      unawaited(cancelTrackedQjsTasks(pluginId: source, taskGroupKey: taskKey));
    }

    _progressController.add(
      DownloadProgress(
        comicName: dbTask.comicName,
        message: t.download.statusCancelling,
      ),
    );
  }

  /// 队列中剩余任务数
  Future<int> get queueLength => database.downloadTasks.countIncomplete();

  Future<List<DownloadTask>> _runnableTasks() async {
    return (await _taskRepository.getAll(incompleteOnly: true))
        .where(
          (task) => _taskRepository.readPayload(task)?.stateCode != 'failed',
        )
        .toList()
      ..sort((a, b) => a.id.compareTo(b.id));
  }

  /// 检查指定章节的任务是否已存在（未完成的任务）
  Future<bool> chapterTaskExists(
    String from,
    String comicId,
    String chapterKey,
  ) async {
    return await _taskRepository.findByChapterKey(
          from: from,
          comicId: comicId,
          chapterKey: chapterKey,
          incompleteOnly: true,
        ) !=
        null;
  }

  /// 统一的队列处理入口
  Future<void> _processQueue({bool bypassStartupResumeDelay = false}) async {
    if (_processQueueRunning) {
      _recheckQueueAfterRun = true;
      return;
    }
    _processQueueRunning = true;
    var scheduleNext = false;
    try {
      final allPendingTasks = await _runnableTasks();
      final pendingTasks = bypassStartupResumeDelay || !_startupResumeWaiting
          ? allPendingTasks
          : allPendingTasks
                .where((task) => !_startupResumeTaskIds.contains(task.id))
                .toList();
      logger.d('_processQueue: 发现 ${pendingTasks.length} 个待处理任务');

      if (pendingTasks.isEmpty) {
        if (_startupResumeWaiting && allPendingTasks.isNotEmpty) {
          _isProcessing = false;
          return;
        }
        if (BreezePlatform.isMacOS) {
          MacOSActivity.stop();
        }
        _isProcessing = false;
        if (BreezePlatform.isAndroid) {
          await ForegroundTaskService.instance.stop();
        } else if (BreezePlatform.isOhos) {
          await OhosBackgroundTaskService.instance.stop();
        } else if (BreezePlatform.isIOS) {
          await IosBackgroundKeepAliveService.instance.stop();
        }
        return;
      }

      if (BreezePlatform.isMacOS) {
        MacOSActivity.start();
      }
      if (BreezePlatform.isOhos) {
        await OhosBackgroundTaskService.instance.start();
      } else if (BreezePlatform.isIOS) {
        await IosBackgroundKeepAliveService.instance.start();
      }
      _isProcessing = true;

      final reporter = DownloadNotificationReporter();
      reporter.setOnUpdate((comicName, message, percent) {
        _progressController.add(
          DownloadProgress(
            comicName: comicName,
            message: message,
            percent: percent,
          ),
        );
      });
      final dbTask = pendingTasks.first;
      final task = dbTask.taskInfo;
      logger.d(
        '_processQueue: 处理任务 id=${dbTask.id}, comicId=${dbTask.comicId}, taskInfo=${task != null}',
      );

      if (task == null) {
        logger.w("任务 ${dbTask.comicName} 无任务信息，直接清理");
        await database.downloadTasks.removeById(dbTask.id);
        scheduleNext = true;
        return;
      }

      final taskKey = task.taskKey;
      if (_downloadingTaskKey == taskKey) {
        logger.w("重复添加任务 ${task.comicName}");
        _isProcessing = false;
        scheduleNext = true;
        return;
      }

      _downloadingTaskKey = taskKey;
      prepareDownloadCancelSignal(taskKey);

      dbTask.isDownloading = true;
      dbTask.status = t.download.statusStartDownload;
      dbTask.taskInfo = task.copyWith(
        stateCode: 'running',
        phaseCode: 'preparingRuntime',
        attempt: task.attempt + 1,
        lastErrorCode: '',
        lastErrorMessage: '',
      );
      logger.d("dbTask.status: ${dbTask.status}");
      await database.downloadTasks.put(dbTask);

      final displayName = _taskDisplayName(task);
      _progressController.add(
        DownloadProgress(
          comicName: displayName,
          message: t.download.statusStartDownload,
        ),
      );

      try {
        reporter.updateComicName(displayName);
        await unifiedDownloadTask(reporter, task, taskId: dbTask.id);

        logger.d("任务 $displayName 完成");

        _progressController.add(
          DownloadProgress(
            comicName: displayName,
            message: t.download.notificationCompleteTitle,
            isCompleted: true,
            percent: 100,
          ),
        );

        if (!BreezePlatform.isAndroid) {
          showSuccessToast(
            t.download.toastDownloadComplete(comicName: displayName),
          );
        }
        await reporter.sendNotification(
          t.download.notificationCompleteTitle,
          t.download.toastDownloadComplete(comicName: displayName),
        );

        if (!(await shouldKeepDownloadHistory())) {
          await clearCompletedTasks();
          logger.d('_processQueue: 任务完成并按设置清理历史');
        }
      } catch (e, s) {
        if (await _isTaskCancelledOrMarked(dbTask.id, e)) {
          logger.i('任务已取消: $displayName');
          await _removeCancelledTaskRecord(dbTask.id, taskKey);

          _progressController.add(
            DownloadProgress(
              comicName: displayName,
              message: t.download.statusCancelling,
            ),
          );
        } else {
          if (await _isTaskGoneOrCompleted(dbTask.id)) {
            logger.i('任务状态已变更，跳过失败回写: $displayName');
            await _removeCancelledTaskRecord(dbTask.id, taskKey);
            _progressController.add(
              DownloadProgress(
                comicName: displayName,
                message: t.download.statusCancelling,
              ),
            );
            return;
          }

          logger.e("任务 $displayName 失败", error: e, stackTrace: s);

          await _taskRepository.flushTaskWrites(taskKey);
          final currentDbTask = await database.downloadTasks.getById(dbTask.id);
          if (currentDbTask == null || currentDbTask.isCompleted) return;
          final currentPayload =
              _taskRepository.readPayload(currentDbTask) ?? task;
          currentDbTask.isDownloading = false;
          currentDbTask.status = t.download.notificationFailedTitle;
          currentDbTask.taskInfo = currentPayload.copyWith(
            stateCode: 'failed',
            phaseCode: 'retryWaiting',
            lastErrorCode: e.runtimeType.toString(),
            lastErrorMessage: e.toString(),
          );
          await database.downloadTasks.put(currentDbTask);

          _progressController.add(
            DownloadProgress(
              comicName: displayName,
              message: t.download.notificationFailedTitle,
              isFailed: true,
            ),
          );

          final failureDialogShown = await _showFailureRetryDialog(
            task: currentDbTask,
            error: e,
          );
          if (!failureDialogShown && !BreezePlatform.isAndroid) {
            showErrorToast(
              t.download.toastDownloadFailed(
                comicName: displayName,
                error: normalizeSearchErrorMessage(e),
              ),
            );
          }
          await reporter.sendNotification(
            t.download.notificationFailedTitle,
            t.download.toastDownloadFailed(
              comicName: displayName,
              error: normalizeSearchErrorMessage(e),
            ),
          );
        }
      } finally {
        clearDownloadCancelSignal(taskKey);
        _downloadingTaskKey = "";
        scheduleNext = true;
      }
    } finally {
      _processQueueRunning = false;
      if (scheduleNext || _recheckQueueAfterRun) {
        _recheckQueueAfterRun = false;
        Future.microtask(() => _processQueue());
      }
    }
  }

  String _taskDisplayName(DownloadTaskJson task) {
    final chapterTitle = task.chapterRef.title.trim();
    if (chapterTitle.isEmpty) return task.comicName;
    return '${task.comicName} $chapterTitle';
  }

  Future<bool> _showFailureRetryDialog({
    required DownloadTask task,
    required Object error,
  }) async {
    if (_failureDialogShowing ||
        WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
      return false;
    }

    final context = navigatorKey.currentState?.overlay?.context;
    if (context == null) return false;

    _failureDialogShowing = true;
    try {
      final shouldRetry = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(t.download.notificationFailedTitle),
          content: Text(
            t.download.toastDownloadFailed(
              comicName: task.comicName,
              error: normalizeSearchErrorMessage(error),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(t.common.cancel),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(t.common.retry),
            ),
          ],
        ),
      );
      if (shouldRetry == true) {
        await retryTask(task.id);
      }
      return true;
    } catch (dialogError, stackTrace) {
      logger.w(
        '显示下载失败重试对话框失败: taskId=${task.id}',
        error: dialogError,
        stackTrace: stackTrace,
      );
      return false;
    } finally {
      _failureDialogShowing = false;
    }
  }

  /// 添加一个单章节下载任务到队列。
  ///
  /// 同一章节已有未完成任务时直接返回；已有失败任务时自动重置为排队。
  /// 任务会被持久化到数据库，随后 [watchTasks] 的表变更流会触发
  /// [_processQueue] 开始执行。
  Future<void> addTask(DownloadTaskJson task) async {
    final existing = await _taskRepository.findByChapterKey(
      from: task.from,
      comicId: task.comicId,
      chapterKey: task.chapterKey,
      incompleteOnly: true,
    );
    if (existing != null) {
      final payload = _taskRepository.readPayload(existing);
      if (payload?.stateCode == 'failed') {
        logger.i('章节任务失败残留，自动重新排队: ${task.taskKey}');
        await retryTask(existing.id);
        return;
      }
      logger.w("任务 ${task.comicName} ${task.chapterRef.title} 已存在，跳过添加");
      showInfoToast(
        t.download.toastTaskAlreadyExists(comicName: task.comicName),
      );
      return;
    }

    final downloadTask = DownloadTask()
      ..comicId = task.comicId
      ..comicName = task.comicName
      ..isCompleted = false
      ..isDownloading = false
      ..status = t.download.statusWaiting
      ..taskInfo = task;

    final id = await database.downloadTasks.put(downloadTask);
    logger.d('addTask: 已添加任务 id=$id, taskKey=${task.taskKey}');
  }

  /// 批量添加单章节任务（多选下载）。
  ///
  /// 单次查库去重 + `putMany` 单事务批量落库，将入队复杂度从 O(N²) 降为 O(N)，
  /// 避免批量加入数百章时连续触发数百次 `db.changes` 与全表重查风暴。
  Future<void> addTasks(List<DownloadTaskJson> tasks) async {
    if (tasks.isEmpty) return;
    if (tasks.length == 1) {
      await addTask(tasks.first);
      return;
    }

    final existingIncomplete = await _taskRepository.getAll(
      incompleteOnly: true,
    );
    final existingByKey = <String, DownloadTask>{};
    for (final existing in existingIncomplete) {
      existingByKey[downloadTaskKeyOf(existing)] = existing;
    }

    final seenInputKeys = <String>{};
    final toRetryIds = <int>[];
    final toInsert = <DownloadTask>[];

    for (final task in tasks) {
      final key = task.taskKey;
      if (!seenInputKeys.add(key)) continue;

      final existing = existingByKey[key];
      if (existing != null) {
        final payload = _taskRepository.readPayload(existing);
        if (payload?.stateCode == 'failed') {
          toRetryIds.add(existing.id);
        }
        continue;
      }

      toInsert.add(
        DownloadTask()
          ..comicId = task.comicId
          ..comicName = task.comicName
          ..isCompleted = false
          ..isDownloading = false
          ..status = t.download.statusWaiting
          ..taskInfo = task,
      );
    }

    if (toInsert.isNotEmpty) {
      await database.downloadTasks.putMany(toInsert);
      logger.d('addTasks: 单事务批量添加 ${toInsert.length} 个下载任务');
    }
    for (final taskId in toRetryIds) {
      await retryTask(taskId);
    }
  }

  /// 手动重试一个已失败任务。
  Future<void> retryTask(int taskId) async {
    final task = await database.downloadTasks.getById(taskId);
    if (task == null || task.isCompleted) return;
    final payload = _taskRepository.readPayload(task);
    if (payload == null) return;
    // 先排空在途写，防止旧 checkpoint 覆盖重置后的排队态。
    await _taskRepository.flushTaskWrites(payload.taskKey);

    await _taskRepository.putPayload(
      task,
      payload.copyWith(
        stateCode: 'queued',
        phaseCode: 'retry',
        completedImages: 0,
        reusedImages: 0,
        totalImages: 0,
        lastErrorCode: '',
        lastErrorMessage: '',
      ),
      status: t.download.statusWaiting,
      isDownloading: false,
      isCompleted: false,
    );
    logger.i('已重新排队下载任务: taskId=$taskId, taskKey=${payload.taskKey}');
  }

  /// 重置异常退出时遗留的“下载中”状态。
  ///
  /// 应用启动后、开始监听任务队列前调用一次，避免上次崩溃/杀进程后留下的
  /// `isDownloading == true` 任务永远无法被调度。
  Future<void> resetStuckTasks() {
    return _taskRepository.resetInterruptedTasks();
  }

  Future<void> watchTasks({Duration startupResumeDelay = Duration.zero}) async {
    stopWatchingTasks();

    final startupTasks = (await database.downloadTasks.listIncomplete())
        .where((task) => !task.isDownloading)
        .toList();

    _startupResumeTaskIds
      ..clear()
      ..addAll(startupTasks.map((task) => task.id));
    _startupResumeWaiting = startupResumeDelay > Duration.zero;
    if (_startupResumeWaiting) {
      logger.i(
        '应用启动后延迟 ${startupResumeDelay.inSeconds} 秒恢复下载，'
        '待恢复任务数=${_startupResumeTaskIds.length}',
      );
      _startupResumeTimer = Timer(startupResumeDelay, () {
        _startupResumeWaiting = false;
        _startupResumeTaskIds.clear();
        _startupResumeTimer = null;
        logger.i('应用启动下载恢复延迟结束，开始处理下载队列');
        if (!_isProcessing) {
          unawaited(_processQueue());
        }
      });
    }

    // 只监听表级变更通知，不通过 watchIncomplete() 在每次进度写库时全表解码：
    // 队列正在执行任务（_isProcessing == true）时直接跳过，彻底消除数百章排队时的
    // 主线程全表双重 jsonDecode 风暴。
    var checkingQueue = false;
    var checkPending = false;

    Future<void> handleTaskTableChanged() async {
      if (_isProcessing) return;
      if (_processQueueRunning) {
        _recheckQueueAfterRun = true;
        return;
      }
      if (checkingQueue) {
        checkPending = true;
        return;
      }
      checkingQueue = true;
      try {
        while (true) {
          checkPending = false;
          if (_isProcessing) break;
          if (_processQueueRunning) {
            _recheckQueueAfterRun = true;
            break;
          }

          if (!_startupResumeWaiting) {
            final incompleteCount = await database.downloadTasks
                .countIncomplete();
            if (incompleteCount > 0 &&
                !_isProcessing &&
                !_processQueueRunning) {
              unawaited(_processQueue());
            } else if (incompleteCount > 0 && _processQueueRunning) {
              _recheckQueueAfterRun = true;
            }
          } else {
            final tasks = await database.downloadTasks.listIncomplete();
            final pendingTasks = tasks
                .where((task) => !task.isDownloading)
                .toList();
            final hasNewTaskDuringStartupDelay = pendingTasks.any(
              (task) => !_startupResumeTaskIds.contains(task.id),
            );
            if (hasNewTaskDuringStartupDelay &&
                !_isProcessing &&
                !_processQueueRunning) {
              unawaited(_processQueue(bypassStartupResumeDelay: true));
            } else if (hasNewTaskDuringStartupDelay && _processQueueRunning) {
              _recheckQueueAfterRun = true;
            }
          }

          if (!checkPending) break;
        }
      } finally {
        checkingQueue = false;
      }
    }

    _watchSubscription = database.changes
        .where(
          (tables) => tables.contains(db_repo.DownloadTaskRepository.table),
        )
        .listen((_) => unawaited(handleTaskTableChanged()));

    if (!_startupResumeWaiting &&
        startupTasks.isNotEmpty &&
        !_isProcessing &&
        !_processQueueRunning) {
      unawaited(_processQueue());
    }
  }

  void stopWatchingTasks() {
    _watchSubscription?.cancel();
    _watchSubscription = null;
    _startupResumeTimer?.cancel();
    _startupResumeTimer = null;
    _startupResumeWaiting = false;
    _recheckQueueAfterRun = false;
    _startupResumeTaskIds.clear();
  }

  void dispose() {
    _progressController.close();
    stopWatchingTasks();
  }

  /// 读取当前是否保留下载历史设置（默认保留）。
  Future<bool> shouldKeepDownloadHistory() async {
    final userSetting = await database.userSettings.get();
    return userSetting?.globalSetting.keepDownloadHistory ??
        globalSetting.keepDownloadHistory;
  }

  /// 清理所有本地已完成的任务记录（不影响已下载的漫画和图片）。
  ///
  /// 跳过正在取消流程中临时置位 `isCompleted` 的任务，避免与取消清理竞争。
  Future<void> clearCompletedTasks() async {
    final completedTasks = await database.downloadTasks.listCompleted();
    final removableIds = <int>[];
    for (final task in completedTasks) {
      final payload = _taskRepository.readPayload(task);
      if (payload == null) {
        removableIds.add(task.id);
        continue;
      }
      if (payload.stateCode == 'completed' &&
          payload.phaseCode != 'cancelled') {
        removableIds.add(task.id);
      }
    }
    if (removableIds.isNotEmpty) {
      await database.downloadTasks.removeByIds(removableIds);
      logger.d('清理了 ${removableIds.length} 个已完成的任务记录');
    }
  }

  Future<void> _removeCancelledTaskRecord(int id, String taskKey) async {
    // 先排空在途写，再删记录，防止旧写复活已删除的任务。
    await _taskRepository.flushTaskWrites(taskKey);
    final cancelledTask = await database.downloadTasks.getById(id);
    if (cancelledTask?.taskInfo?.stateCode == 'completed') return;
    final resolvedTaskKey = cancelledTask == null
        ? taskKey
        : downloadTaskKeyOf(cancelledTask);
    final payload = cancelledTask == null
        ? null
        : _taskRepository.readPayload(cancelledTask);
    if (cancelledTask != null) {
      await database.downloadTasks.removeById(cancelledTask.id);
    }
    try {
      await cleanupDownloadTaskTemporaryFiles(
        resolvedTaskKey,
        from: payload?.from,
        comicId: payload?.comicId,
      );
      logger.i('已清理取消任务的临时文件: $resolvedTaskKey');
    } catch (e, s) {
      logger.w(
        '清理取消任务临时文件失败: taskKey=$resolvedTaskKey',
        error: e,
        stackTrace: s,
      );
    }
  }
}

bool _isTaskCancelledError(Object error) {
  return error.toString().contains(downloadTaskCancelledMessage);
}

Future<bool> _isTaskCancelledOrMarked(int id, Object error) async {
  if (_isTaskCancelledError(error) ||
      error.toString().contains(_kQjsRuntimeCancelledMessage)) {
    return true;
  }

  final task = await database.downloadTasks.getById(id);

  if (task == null) {
    return true;
  }

  final status = task.status;
  final isMarkedCancelled =
      task.isCompleted && !task.isDownloading && status.contains('取消') ||
      status.toLowerCase().contains('cancel');

  return isMarkedCancelled;
}

Future<bool> _isTaskGoneOrCompleted(int id) async {
  final task = await database.downloadTasks.getById(id);

  if (task == null) {
    return true;
  }

  return task.isCompleted || !task.isDownloading;
}
