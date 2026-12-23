import 'dart:async';
import 'dart:io';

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
import 'package:zephyr/service/download/download_retry.dart';
import 'package:zephyr/service/notify/notify_topic.dart';
import 'package:zephyr/service/download/download_task_repository.dart';
import 'package:zephyr/service/download/download_task_order.dart';
import 'package:zephyr/service/download/download_task_pin_store.dart';
import 'package:zephyr/service/download/download_task_scheduler.dart';
import 'package:zephyr/service/download/models/download_task_json.dart';
import 'package:zephyr/service/download/rossi_shared_download_site_bridge.dart';
import 'package:zephyr/service/lifecycle/foreground_task/foreground_task_service.dart';

import 'package:zephyr/util/error/error_filter.dart';
import 'package:zephyr/util/system/macos_activity.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/widgets/popup_panel.dart';
import 'package:zephyr/widgets/toast.dart';

part 'download_queue_bulk_task_ops.dart';
part 'download_queue_priority_task_ops.dart';

const _kQjsRuntimeCancelledMessage = '__QJS_RUNTIME_CANCELLED__';

/// 下载进度信息
class DownloadProgress {
  final String comicName;
  final String message;
  final int? percent;
  final bool isCompleted;
  final bool isFailed;

  DownloadProgress({
    required this.comicName,
    required this.message,
    this.percent,
    this.isCompleted = false,
    this.isFailed = false,
  });
}

/// 「同时下载章节数」的硬上限（下载管理页的自定义输入也按这个范围钳）。
const kMaxParallelChapters = 10;

/// 跨平台下载队列管理器（单例）
///
/// 任务粒度为单章节：点 1 章建 1 个任务，多选 N 章建 N 个任务；
/// 同时执行几个由「同时下载章节数」设置决定（默认 2，1 = 逐个下载）。
/// 在所有平台的主 Isolate 中运行，负责统一下载调度。
/// Android 端配合前台服务使用；前台服务与「后台保活」共用，仅用于提权与通知展示。
class DownloadQueueManager {
  static final DownloadQueueManager instance = DownloadQueueManager._();

  DownloadQueueManager._();

  static const _taskRepository = DownloadTaskRepository();

  /// 正在执行的章节任务 key。占位与释放都在主 Isolate 同步完成。
  final Set<String> _runningTaskKeys = <String>{};

  /// 「优先下载」那张表：队首在前的 chapterKey，设备本地（[DownloadTaskPinStore]）。
  static const _pinStore = DownloadTaskPinStore();
  List<String> _pinnedTaskKeys = const <String>[];
  bool _pinnedOrderLoaded = false;

  bool _processQueueRunning = false;
  bool _recheckQueueAfterRun = false;
  StreamSubscription? _watchSubscription;
  Future<void>? _startingWatch;
  Timer? _startupResumeTimer;
  bool _startupResumeWaiting = false;
  bool _failureDialogShowing = false;
  final Set<int> _startupResumeTaskIds = <int>{};
  final Set<String> _autoRetryingTaskKeys = <String>{};

  /// 进度 Stream，供 UI 和前台服务通知监听
  final _progressController = StreamController<DownloadProgress>.broadcast();

  Stream<DownloadProgress> get progressStream => _progressController.stream;

  /// 当前是否有任务在执行
  bool get isProcessing => _runningTaskKeys.isNotEmpty;

  /// 同时下载几个章节（1 = 逐个下载）。
  int _maxParallelTasks() {
    final val = globalSetting.downloadTaskConcurrency;
    return (val >= 1 && val <= kMaxParallelChapters) ? val : 1;
  }

  /// 取消所有正在执行的下载任务（前台服务通知栏的「取消」）。
  ///
  /// 如果当前没有运行中的任务，此方法无任何副作用。
  void cancelCurrentTask() {
    unawaited(_cancelCurrentTaskFromQueue());
  }

  Future<void> _cancelCurrentTaskFromQueue() async {
    final runningTasks = <DownloadTask>[];
    for (final taskKey in _runningTaskKeys.toList()) {
      final task = await _taskRepository.findByTaskKey(
        taskKey,
        incompleteOnly: true,
      );
      if (task != null) runningTasks.add(task);
    }

    if (runningTasks.isEmpty) {
      // 调度态与库不一致时的兜底：库里有「下载中」标记的行仍然取消。
      final downloadingTasks = (await _taskRepository.getAll(
        incompleteOnly: true,
      )).where((task) => task.isDownloading).toList();
      if (downloadingTasks.isEmpty) return;
      runningTasks.add(downloadingTasks.first);
    }

    for (final task in runningTasks) {
      logger.i('收到取消请求，正在取消任务: ${task.comicName}');
      await _cancelTask(task);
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

  /// 按任务 id 取消（下载任务列表每行的取消按钮）。
  Future<void> cancelTaskById(int taskId) async {
    await cancelTasksByIds(<int>[taskId]);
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
      final taskKey = downloadTaskKeyOf(task);
      if (task.isDownloading || _runningTaskKeys.contains(taskKey)) {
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
    // 取消态必须写进 payload：状态文字是 i18n 文案，不能当判据；且残留行要靠
    // stateCode 在下次启动时被认出并摘除。worker 后续的检查点会 copyWith 保留它。
    final payload = _taskRepository.readPayload(dbTask);
    if (payload != null) {
      dbTask.taskInfo = payload.copyWith(
        stateCode: 'cancelled',
        phaseCode: 'cancelled',
      );
    }
    dbTask.status = t.download.statusCancelling;
    dbTask.isDownloading = false;
    dbTask.isCompleted = true;
    await database.downloadTasks.put(dbTask);
    _autoRetryingTaskKeys.remove(taskKey);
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
    return (await _taskRepository.getAll(incompleteOnly: true)).where((task) {
      final payload = _taskRepository.readPayload(task);
      final stateCode = payload?.stateCode;
      final key = payload?.taskKey ?? '';
      if (_autoRetryingTaskKeys.contains(key)) return false;
      return stateCode != 'failed' && stateCode != 'paused';
    }).toList()..sort((a, b) => a.id.compareTo(b.id));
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

  /// 统一的队列调度入口：在并发额度内启动可运行的章节任务。
  ///
  /// 具体执行体在 [_runTask]；本方法只做挑选与占位，占位（[_runningTaskKeys]）
  /// 同步完成，所以重复调用不会重复启动同一个任务。
  Future<void> _processQueue({bool bypassStartupResumeDelay = false}) async {
    if (_processQueueRunning) {
      _recheckQueueAfterRun = true;
      return;
    }
    _processQueueRunning = true;
    var skippedAny = false;
    try {
      final allPendingTasks = await _runnableTasks();
      final pendingTasks = bypassStartupResumeDelay || !_startupResumeWaiting
          ? allPendingTasks
          : allPendingTasks
                .where((task) => !_startupResumeTaskIds.contains(task.id))
                .toList();

      // 置顶表只在挑任务之前读一次；它不参与状态判定，读失败也不会挡住本轮。
      await _ensurePinnedOrderLoaded();
      final toStart = selectDownloadTasksToStart(
        pendingTasks: pendingTasks,
        runningTaskKeys: _runningTaskKeys,
        capacity: _maxParallelTasks() - _runningTaskKeys.length,
        pinnedKeys: _pinnedTaskKeys,
      );
      logger.d(
        '_processQueue: 待处理 ${pendingTasks.length} 个, 正在跑 ${_runningTaskKeys.length} 个, 本轮启动 ${toStart.length} 个',
      );

      if (toStart.isEmpty) {
        if (_startupResumeWaiting && allPendingTasks.isNotEmpty) {
          return;
        }
        if (_runningTaskKeys.isNotEmpty) {
          // 还有任务在跑，它们收尾时会把调度再叫一次。
          return;
        }
        if (Platform.isMacOS) {
          MacOSActivity.stop();
        }
        if (Platform.isAndroid) {
          await ForegroundTaskService.instance.stop();
        }
        return;
      }

      if (Platform.isMacOS) {
        MacOSActivity.start();
      }

      for (final dbTask in toStart) {
        final task = _taskRepository.readPayload(dbTask);
        if (task == null) {
          logger.w("任务 ${dbTask.comicName} 无任务信息，直接清理");
          await database.downloadTasks.removeById(dbTask.id);
          skippedAny = true;
          continue;
        }
        final taskKey = task.taskKey;
        if (!_runningTaskKeys.add(taskKey)) {
          continue;
        }
        unawaited(_runTask(dbTask, task));
      }
    } finally {
      _processQueueRunning = false;
      if (skippedAny || _recheckQueueAfterRun) {
        _recheckQueueAfterRun = false;
        Future.microtask(() => _processQueue());
      }
    }
  }

  /// 执行单个章节任务（调度器已占位 [_runningTaskKeys]）。
  Future<void> _runTask(DownloadTask dbTask, DownloadTaskJson task) async {
    final taskKey = task.taskKey;
    prepareDownloadCancelSignal(taskKey);

    final reporter = DownloadNotificationReporter();
    reporter.setOnUpdate((comicName, message, percent) {
      _progressController.add(
        _runningTaskKeys.length > 1
            ? DownloadProgress(
                comicName: comicName,
                message: t.download.parallelTaskProgress(
                  count: _runningTaskKeys.length,
                  message: message,
                ),
                percent: percent,
              )
            : DownloadProgress(
                comicName: comicName,
                message: message,
                percent: percent,
              ),
      );
    });

    logger.d('_runTask: 处理任务 id=${dbTask.id}, comicId=${dbTask.comicId}');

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

      // unifiedDownloadTask 会持续更新 taskInfo。这里必须重新读取实体，
      // 不能把进入队列时保存的旧 dbTask 再写回去，否则可能覆盖掉最新的
      // 进度 / stateCode。先排空后台写，保证读到的是最新提交。
      await _taskRepository.flushTaskWrites(taskKey);
      final completedDbTask = await database.downloadTasks.getById(dbTask.id);
      if (completedDbTask != null) {
        final completedPayload =
            _taskRepository.readPayload(completedDbTask) ?? task;
        completedDbTask
          ..isCompleted = true
          ..isDownloading = false
          ..taskInfo = completedPayload.copyWith(
            stateCode: 'completed',
            phaseCode: 'completed',
          );
        await database.downloadTasks.put(completedDbTask);
      }

      _progressController.add(
        DownloadProgress(
          comicName: displayName,
          message: t.download.notificationCompleteTitle,
          isCompleted: true,
          percent: 100,
        ),
      );

      if (!Platform.isAndroid) {
        notifyAmbient(
          NotifyTopic.downloadComplete,
          t.download.toastDownloadComplete(comicName: displayName),
          type: ToastType.success,
        );
      }
      await reporter.sendNotification(
        t.download.notificationCompleteTitle,
        t.download.toastDownloadComplete(comicName: displayName),
      );

      if (!(await shouldKeepDownloadHistory())) {
        await clearCompletedTasks();
        logger.d('_runTask: 任务完成并按设置清理历史');
      }
    } catch (e, s) {
      // 暂停与否以中断原因为准：DB 里的 stateCode 可能被在途旧写盖回 running。
      final currentDbTaskForPauseCheck = await database.downloadTasks.getById(
        dbTask.id,
      );
      final payloadStateCode = currentDbTaskForPauseCheck == null
          ? null
          : _taskRepository.readPayload(currentDbTaskForPauseCheck)?.stateCode;
      final isPaused =
          downloadStopReason(taskKey) == DownloadStopReason.paused ||
          payloadStateCode == 'paused';
      if (isPaused) {
        logger.i('任务已暂停并保留断点: $displayName');
        _progressController.add(
          DownloadProgress(
            comicName: displayName,
            message: t.reader.downloadStatusPaused,
          ),
        );
      } else if (await _isTaskCancelledOrMarked(taskKey, e)) {
        logger.i('任务已取消: $displayName');
        await _removeCancelledTaskRecord(taskKey, taskId: dbTask.id);
        _progressController.add(
          DownloadProgress(
            comicName: displayName,
            message: t.download.statusCancelling,
          ),
        );
      } else {
        if (await _isTaskGoneOrCompleted(taskKey)) {
          logger.i('任务状态已变更，跳过失败回写: $displayName');
          // 行还在（暂停/已完成/被重新排队）就只跳过回写，不能顺手删掉；
          // 只有行确实已经消失时才需要收尾临时文件。
          if (await database.downloadTasks.getById(dbTask.id) == null) {
            await _removeCancelledTaskRecord(taskKey, taskId: dbTask.id);
          }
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

        final userSetting = globalSetting;
        final retryForever = userSetting.retryDownloadUntilSuccess;
        final maxAutoRetries = userSetting.downloadAutoRetryCount;
        final currentAttempt = currentPayload.attempt;

        final errorStr = e.toString().toLowerCase();
        final isPermanent404 =
            errorStr.contains('404') || errorStr.contains('not found');
        final isRateLimit = isRateLimitedError(e);
        final canAutoRetry =
            !isPermanent404 &&
            (retryForever || currentAttempt < maxAutoRetries);

        if (canAutoRetry) {
          final retryDelaySeconds = isRateLimit
              ? (5 + currentAttempt * 3).clamp(5, 30)
              : (currentAttempt * 3).clamp(3, 15);
          final autoRetryMsg = isRateLimit
              ? t.download.statusThrottling
              : t.download.statusAutoRetrying(
                  seconds: retryDelaySeconds,
                  attempt: currentAttempt,
                  max: retryForever ? 99 : maxAutoRetries,
                );

          logger.w(
            '任务 ${task.comicName} 遇到异常，将在 $retryDelaySeconds 秒后自动重试 ($currentAttempt/${retryForever ? "∞" : maxAutoRetries})',
            error: e,
          );

          currentDbTask.isDownloading = false;
          currentDbTask.status = autoRetryMsg;
          currentDbTask.taskInfo = currentPayload.copyWith(
            stateCode: 'queued',
            phaseCode: 'autoRetrying',
            lastErrorCode: e.runtimeType.toString(),
            lastErrorMessage: e.toString(),
          );
          await database.downloadTasks.put(currentDbTask);

          _autoRetryingTaskKeys.add(taskKey);

          _progressController.add(
            DownloadProgress(comicName: task.comicName, message: autoRetryMsg),
          );

          Timer(Duration(seconds: retryDelaySeconds), () {
            _autoRetryingTaskKeys.remove(taskKey);
            _processQueue();
          });
          return;
        }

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
        if (!failureDialogShown && !Platform.isAndroid) {
          notifyAmbient(
            NotifyTopic.downloadFailed,
            t.download.toastDownloadFailed(
              comicName: displayName,
              error: normalizeSearchErrorMessage(e),
            ),
            type: ToastType.error,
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
      _runningTaskKeys.remove(taskKey);
      Future.microtask(() => _processQueue());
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
      final shouldRetry = await showPopupPanel<bool>(
        context: context,
        presentation: PopupPresentation.modal,
        builder: (dialogContext) => PopupPanel(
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
  /// 任务持久化后立即唤醒调度器，不依赖表变更流先完成订阅。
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
    unawaited(_processQueue());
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

    final taskKey = payload.taskKey;
    _autoRetryingTaskKeys.remove(taskKey);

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
    logger.i('已重新排队下载任务: taskId=$taskId, taskKey=$taskKey');
    _processQueue();
  }

  /// 该漫画是否仍有未完成的下载任务（任一章节还在队列里）。
  ///
  /// 「边下边读」的目录同步用它判断要不要把图片同步到下载目录。
  Future<bool> taskExists(String from, String comicId) async {
    return (await _taskRepository.findTasksForComic(
      from: from,
      comicId: comicId,
      incompleteOnly: true,
    )).isNotEmpty;
  }

  /// 获取指定漫画当前最值得展示的下载任务。
  ///
  /// 单章节任务模型下一本漫画可能同时挂着多个章节任务，整本徽标只需要一个代表：
  /// 下载中 > 暂停 > 排队 > 失败 > 其它。没有任何任务时返回 null。
  Future<DownloadTask?> getTaskByComic(String from, String comicId) async {
    return _pickComicTask(
      await _taskRepository.findTasksForComic(from: from, comicId: comicId),
    );
  }

  /// 实时监听指定漫画的下载任务状态（代表任务同 [getTaskByComic]）。
  Stream<DownloadTask?> watchTaskByComic(String from, String comicId) {
    final db = databaseOrNull;
    if (db == null) return Stream<DownloadTask?>.value(null);
    final normalizedFrom = from.trim();
    final normalizedComicId = comicId.trim();
    return db.downloadTasks.watchIncomplete().map((tasks) {
      return _pickComicTask(
        tasks.where((task) {
          if (task.comicId.trim() != normalizedComicId) return false;
          final payload = _taskRepository.readPayload(task);
          return payload != null && payload.from.trim() == normalizedFrom;
        }).toList(),
      );
    });
  }

  DownloadTask? _pickComicTask(List<DownloadTask> tasks) {
    DownloadTask? picked;
    var bestRank = 99;
    for (final task in tasks) {
      final rank = _comicTaskRank(task);
      if (rank < bestRank) {
        bestRank = rank;
        picked = task;
      }
    }
    return picked;
  }

  int _comicTaskRank(DownloadTask task) {
    if (task.isDownloading) return 0;
    switch (_taskRepository.readPayload(task)?.stateCode) {
      case 'paused':
        return 1;
      case 'queued':
        return 2;
      case 'failed':
        return 3;
      default:
        return 4;
    }
  }

  /// 暂停指定任务（支持正在运行或正在排队的任务）
  void pauseTask(String taskKey) {
    unawaited(_pauseTask(taskKey));
  }

  Future<void> _pauseTask(String taskKey) async {
    // 先排空在途写，防止旧的 checkpoint 把暂停态覆盖回 running，
    // 否则下游会把「暂停」误判成「取消」并删掉任务与散图。
    await _taskRepository.flushTaskWrites(taskKey);
    final task = await _taskRepository.findByTaskKey(
      taskKey,
      incompleteOnly: true,
    );
    if (task == null) return;
    final payload = _taskRepository.readPayload(task);
    if (payload == null) return;

    logger.i('收到暂停请求: taskKey=$taskKey, comicName=${task.comicName}');
    final isRunning = task.isDownloading || _runningTaskKeys.contains(taskKey);

    await _taskRepository.putPayload(
      task,
      payload.copyWith(stateCode: 'paused', phaseCode: 'paused'),
      status: t.reader.downloadStatusPaused,
      isDownloading: false,
      isCompleted: false,
    );

    if (isRunning) {
      triggerDownloadCancelSignal(taskKey, reason: DownloadStopReason.paused);
      final source = payload.from;
      if (source.isNotEmpty) {
        unawaited(
          cancelTrackedQjsTasks(pluginId: source, taskGroupKey: taskKey),
        );
      }
    }

    _progressController.add(
      DownloadProgress(
        comicName: task.comicName,
        message: t.reader.downloadStatusPaused,
      ),
    );
  }

  /// 恢复已暂停的任务
  void resumeTask(String taskKey) {
    unawaited(_resumeTask(taskKey));
  }

  Future<void> _resumeTask(String taskKey) async {
    // 同暂停：旧写在途时不能被它盖回暂停/运行态。
    await _taskRepository.flushTaskWrites(taskKey);
    final task = await _taskRepository.findByTaskKey(
      taskKey,
      incompleteOnly: true,
    );
    if (task == null) return;
    final payload = _taskRepository.readPayload(task);
    if (payload == null) return;

    await _taskRepository.putPayload(
      task,
      payload.copyWith(
        stateCode: 'queued',
        phaseCode: 'resumed',
        lastErrorCode: '',
        lastErrorMessage: '',
      ),
      status: t.download.statusWaiting,
      isDownloading: false,
      isCompleted: false,
    );

    logger.i('已恢复已暂停下载任务: taskKey=$taskKey, comicName=${task.comicName}');

    _progressController.add(
      DownloadProgress(
        comicName: task.comicName,
        message: t.download.statusWaiting,
      ),
    );

    _processQueue();
  }

  /// 重新排队指定漫画的全部未完成章节任务。
  ///
  /// 单章节任务模型下「重置进度、重新下载整本」= 把这本漫画每个仍在排队或已失败的
  /// 章节任务复位重跑；已落盘的散图会在下载时按 existing 复用，不会重复下载。
  /// 正在下载中的章节不动，它本来就在推进。
  Future<void> retryComicTasks({
    required String from,
    required String comicId,
  }) async {
    final tasks = await _taskRepository.findTasksForComic(
      from: from,
      comicId: comicId,
      incompleteOnly: true,
    );
    for (final task in tasks) {
      final payload = _taskRepository.readPayload(task);
      if (payload == null) continue;
      if (task.isDownloading || _runningTaskKeys.contains(payload.taskKey)) {
        continue;
      }
      await retryTask(task.id);
    }
  }

  /// 重置异常退出时遗留的“下载中”状态，并摘掉遗留的“取消中”记录。
  ///
  /// 应用启动后、开始监听任务队列前调用一次，避免上次崩溃/杀进程后留下的
  /// `isDownloading == true` 任务永远无法被调度；取消的删行那一步是靠当时在飞
  /// 的 worker 收尾的，进程没了就没人补删，只能在这里按取消态清掉，否则它会
  /// 永远挂在库里的同时把那本漫画报成「已下载」。
  Future<void> resetStuckTasks() async {
    await _taskRepository.resetInterruptedTasks();
    // 删行必须在启动流程里同步完成；临时文件清理是尽力而为，失败不影响启动。
    final removedTaskKeys = await _taskRepository.removeCancelledTaskRecords();
    unawaited(_sweepCancelledTaskFiles(removedTaskKeys));
  }

  /// 清掉已摘掉的取消残留行的临时文件。
  Future<void> _sweepCancelledTaskFiles(List<String> taskKeys) async {
    for (final taskKey in taskKeys) {
      try {
        await cleanupDownloadTaskTemporaryFiles(taskKey);
        logger.i('已清理取消残留任务的临时文件: $taskKey');
      } catch (e, s) {
        logger.w('清理取消残留任务临时文件失败: taskKey=$taskKey', error: e, stackTrace: s);
      }
    }
  }

  /// The embedded reader can enqueue without mounting Rossi navigation.
  Future<void> ensureWatchingTasks() {
    if (_watchSubscription != null) return Future.value();
    return _startingWatch ??= watchTasks().whenComplete(
      () => _startingWatch = null,
    );
  }

  Future<void> watchTasks({Duration startupResumeDelay = Duration.zero}) async {
    stopWatchingTasks();
    RossiSharedDownloadSiteBridge.instance.attach();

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
        unawaited(_processQueue());
      });
    }

    // 只监听表级变更通知，不通过 watchIncomplete() 在每次进度写库时全表解码：
    // 并发额度已满时直接跳过，彻底消除数百章排队时的主线程全表双重 jsonDecode 风暴。
    var checkingQueue = false;
    var checkPending = false;

    Future<void> handleTaskTableChanged() async {
      if (_runningTaskKeys.length >= _maxParallelTasks()) return;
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
          if (_runningTaskKeys.length >= _maxParallelTasks()) break;
          if (_processQueueRunning) {
            _recheckQueueAfterRun = true;
            break;
          }

          if (!_startupResumeWaiting) {
            final incompleteCount = await database.downloadTasks
                .countIncomplete();
            if (incompleteCount > 0 &&
                _runningTaskKeys.length < _maxParallelTasks() &&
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
                _runningTaskKeys.length < _maxParallelTasks() &&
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
        _runningTaskKeys.length < _maxParallelTasks() &&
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

  /// 读取是否保留下载历史，未配置时遵循当前全局设置默认值。
  Future<bool> shouldKeepDownloadHistory() async {
    final settings = await database.userSettings.get();
    return settings?.globalSetting.keepDownloadHistory ??
        globalSetting.keepDownloadHistory;
  }

  /// 清理已完成历史，保留取消流程暂时标记完成的记录。
  Future<void> clearCompletedTasks() async {
    final completedTasks = await database.downloadTasks.listCompleted();
    final removableIds = <int>[];
    for (final task in completedTasks) {
      final payload = _taskRepository.readPayload(task);
      if (payload == null ||
          (payload.stateCode == 'completed' &&
              payload.phaseCode != 'cancelled')) {
        removableIds.add(task.id);
      }
    }
    if (removableIds.isNotEmpty) {
      await database.downloadTasks.removeByIds(removableIds);
      logger.d('清理了 ${removableIds.length} 个已完成的任务记录');
    }
  }

  /// 摘掉这次运行实际在下载的那一行，并清掉它的临时文件。
  ///
  /// [taskId] 是该次 `_runTask` 启动时的行 id：同一 taskKey 可能已经被用户
  /// 取消后又重新加入队列，只按键去找会误删新行。
  Future<void> _removeCancelledTaskRecord(String taskKey, {int? taskId}) async {
    // 先排空在途写，再删记录，防止旧写复活已删除的任务。
    await _taskRepository.flushTaskWrites(taskKey);
    final cancelledTask = await _taskRepository.findByTaskKey(taskKey);
    final resolvedTaskKey = cancelledTask == null
        ? taskKey
        : downloadTaskKeyOf(cancelledTask);
    final payload = cancelledTask == null
        ? null
        : _taskRepository.readPayload(cancelledTask);
    if (cancelledTask != null &&
        (taskId == null || cancelledTask.id == taskId)) {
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

Future<bool> _isTaskCancelledOrMarked(String taskKey, Object error) async {
  if (_isTaskCancelledError(error) ||
      error.toString().contains(_kQjsRuntimeCancelledMessage)) {
    return true;
  }

  final task = await const DownloadTaskRepository().findByTaskKey(taskKey);

  if (task == null) {
    return true;
  }

  final status = task.status;
  final isMarkedCancelled =
      task.isCompleted && !task.isDownloading && status.contains('取消') ||
      status.toLowerCase().contains('cancel');

  return isMarkedCancelled;
}

Future<bool> _isTaskGoneOrCompleted(String taskKey) async {
  final task = await const DownloadTaskRepository().findByTaskKey(taskKey);

  if (task == null) {
    return true;
  }

  return task.isCompleted || !task.isDownloading;
}

/// 启动一个单章节下载任务。
///
/// 所有平台都会把任务写入数据库，由 [DownloadQueueManager] 统一调度。
/// Android 端会确保前台服务在跑（若保活已开启则复用），前台服务本身不管理下载逻辑。
Future<void> startDownloadTask(DownloadTaskJson task) async {
  logger.d(
    'startDownloadTask: comicId=${task.comicId}, chapter=${task.chapterKey}',
  );

  await DownloadQueueManager.instance.addTask(task);

  if (Platform.isAndroid) {
    await ForegroundTaskService.instance.start();
  }
}

/// 批量启动单章节下载任务（多选下载）。
Future<void> startDownloadTasks(List<DownloadTaskJson> tasks) async {
  for (final task in tasks) {
    logger.d(
      'startDownloadTasks: comicId=${task.comicId}, chapter=${task.chapterKey}',
    );
  }

  await DownloadQueueManager.instance.addTasks(tasks);

  if (tasks.isNotEmpty && Platform.isAndroid) {
    await ForegroundTaskService.instance.start();
  }
}
