import 'dart:async';

import 'package:venire_shared_download/venire_shared_download.dart';
import 'package:zephyr/main.dart';
import 'package:zephyr/object_box/model.dart';
import 'package:zephyr/service/download/download_queue_manager.dart';
import 'package:zephyr/service/download/download_task_repository.dart';

/// 将 Rossi 的漫画章节下载队列以「特殊站点（siteId: `rossi`）」的形式桥接到
/// Venire 统一下载中心（[SharedDownloadSiteRegistry]），让用户在 Ptilo / Venire
/// 统一下载中心里按站点筛选并直接暂停、恢复、重试、取消 Rossi 下载任务。
final class RossiSharedDownloadSiteBridge
    implements SharedDownloadSiteProvider {
  RossiSharedDownloadSiteBridge._();

  static final RossiSharedDownloadSiteBridge instance =
      RossiSharedDownloadSiteBridge._();

  static const String kSiteId = 'rossi';
  static const String kDisplayName = 'Rossi 漫画';

  static const _taskRepository = DownloadTaskRepository();

  StreamSubscription<List<DownloadTask>>? _dbSubscription;
  StreamSubscription<DownloadProgress>? _progressSubscription;
  List<SharedDownloadSiteTask> _tasks = const <SharedDownloadSiteTask>[];
  bool _attached = false;

  @override
  String get siteId => kSiteId;

  @override
  String get displayName => kDisplayName;

  @override
  List<SharedDownloadSiteTask> get tasks => _tasks;

  /// 幂等挂载：开始监听 Rossi 下载队列并注册到全局 [SharedDownloadSiteRegistry]。
  void attach() {
    if (_attached) return;
    _attached = true;
    SharedDownloadSiteRegistry.instance.registerProvider(this);

    final db = databaseOrNull;
    if (db != null) {
      _dbSubscription = db.downloadTasks.watchIncomplete().listen(
        _onTasksChanged,
        onError: (_) {},
      );
    }
    _progressSubscription = DownloadQueueManager.instance.progressStream.listen(
      (_) => refreshFromDb(),
      onError: (_) {},
    );
    unawaited(refreshFromDb());
  }

  /// 解除监听并从共享注册表注销（通常在模块销毁时调用）。
  void detach() {
    _attached = false;
    _dbSubscription?.cancel();
    _dbSubscription = null;
    _progressSubscription?.cancel();
    _progressSubscription = null;
    _tasks = const <SharedDownloadSiteTask>[];
    SharedDownloadSiteRegistry.instance.unregisterProvider(kSiteId);
  }

  Future<void> refreshFromDb() async {
    final db = databaseOrNull;
    if (db == null) return;
    try {
      final incomplete = await db.downloadTasks.listIncomplete();
      _onTasksChanged(incomplete);
    } catch (_) {}
  }

  void _onTasksChanged(List<DownloadTask> rawTasks) {
    final mapped = <SharedDownloadSiteTask>[];
    for (final task in rawTasks) {
      final payload = _taskRepository.readPayload(task);
      final taskKey = payload?.taskKey ?? '${task.comicId}:${task.id}';
      final chapterTitle = payload?.chapterRef.title.trim() ?? '';
      final fullTitle = chapterTitle.isNotEmpty
          ? '${task.comicName} · $chapterTitle'
          : task.comicName;
      final totalImages = payload?.totalImages ?? 0;
      final completedImages = payload?.completedImages ?? 0;
      final progress = totalImages > 0
          ? (completedImages / totalImages).clamp(0.0, 1.0)
          : (task.isCompleted ? 1.0 : 0.0);
      final status = _normalizeStatus(task, payload?.stateCode);
      final sourcePlugin = payload?.from.trim() ?? '';
      final errorMsg = payload?.lastErrorMessage.trim() ?? '';

      mapped.add(
        SharedDownloadSiteTask(
          siteId: kSiteId,
          siteDisplayName: kDisplayName,
          taskId: 'rossi:${task.id}',
          nativeTaskKey: taskKey,
          nativeNumericId: task.id,
          workId: task.comicId,
          title: fullTitle,
          status: status,
          progress: progress,
          completedUnits: completedImages,
          totalUnits: totalImages,
          errorMessage: errorMsg.isNotEmpty ? errorMsg : null,
          sourcePlugin: sourcePlugin,
          tags: <String>[
            'Rossi 漫画',
            if (sourcePlugin.isNotEmpty) sourcePlugin,
          ],
        ),
      );
    }
    _tasks = List<SharedDownloadSiteTask>.unmodifiable(mapped);
    SharedDownloadSiteRegistry.instance.notifySiteUpdated(kSiteId);
  }

  static String _normalizeStatus(DownloadTask task, String? stateCode) {
    if (task.isCompleted) return 'completed';
    if (task.isDownloading) return 'downloading';
    return switch (stateCode) {
      'running' => 'downloading',
      'paused' => 'paused',
      'failed' => 'failed',
      'cancelled' => 'cancelled',
      'completed' => 'completed',
      _ => 'queued',
    };
  }

  @override
  Future<void> pauseTask(SharedDownloadSiteTask task) async {
    DownloadQueueManager.instance.pauseTask(task.nativeTaskKey);
  }

  @override
  Future<void> resumeTask(SharedDownloadSiteTask task) async {
    DownloadQueueManager.instance.resumeTask(task.nativeTaskKey);
  }

  @override
  Future<void> retryTask(SharedDownloadSiteTask task) async {
    final id = task.nativeNumericId;
    if (id != null) {
      await DownloadQueueManager.instance.retryTask(id);
    } else {
      DownloadQueueManager.instance.resumeTask(task.nativeTaskKey);
    }
  }

  @override
  Future<void> cancelTask(SharedDownloadSiteTask task) async {
    final id = task.nativeNumericId;
    if (id != null) {
      await DownloadQueueManager.instance.cancelTaskById(id);
    }
  }
}
