import 'dart:async';

import 'package:bloc/bloc.dart';

import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:zephyr/main.dart';
import 'package:zephyr/object_box/model.dart';
import 'package:zephyr/service/download/download_queue_manager.dart';
import 'package:zephyr/service/download/download_service_manager.dart';
import 'package:zephyr/service/download/download_task_repository.dart';

part 'dowload_task_bloc.freezed.dart';
part 'dowload_task_event.dart';
part 'dowload_task_state.dart';

class DowloadTaskBloc extends Bloc<DowloadTaskEvent, DowloadTaskState> {
  StreamSubscription? _watchSubscription;
  StreamSubscription? _serverSubscription;

  /// 本地任务（SQLite 下载任务表）。
  List<DownloadTask> _localTasks = const <DownloadTask>[];

  /// 服务端任务（`breeze-server` 内存队列，经 WebSocket 实时更新）。
  List<DownloadTask> _serverTasks = const <DownloadTask>[];

  DowloadTaskBloc() : super(_Initial()) {
    on<DowloadTaskEvent>(_onEvent);
  }

  void _onEvent(DowloadTaskEvent event, Emitter<DowloadTaskState> emit) {
    event.when(
      started: () => _watchTasks(),
      tasksUpdated: (tasks) => _handleTasksUpdated(tasks, emit),
      serverTasksUpdated: (tasks) => _handleServerTasksUpdated(tasks, emit),
      taskDeleted: (taskId) => unawaited(_deleteTasks(<int>[taskId])),
      tasksDeleted: (taskIds) => unawaited(_deleteTasks(taskIds)),
      taskRetried: (taskId) => unawaited(_retryTask(taskId)),
      cancelCurrentTask: () => _cancelCurrentTask(),
      taskCancelled: (taskId) =>
          unawaited(DownloadServiceManager.instance.cancelTaskById(taskId)),
      groupCancelled: (taskIds) =>
          unawaited(DownloadServiceManager.instance.cancelTasksByIds(taskIds)),
      cancelAll: () =>
          unawaited(DownloadServiceManager.instance.cancelAllTasks()),
      clearCompleted: () => unawaited(_clearCompletedTasks()),
    );
  }

  void _watchTasks() {
    _watchSubscription = database.downloadTasks.watchIncomplete().listen((
      tasks,
    ) {
      if (isClosed) return;
      add(DowloadTaskEvent.tasksUpdated(tasks));
    });
    // 服务端任务流在未配置服务器时为 null，此时行为与纯本地模式一致。
    _serverSubscription = DownloadServiceManager.instance.serverTaskStream
        ?.listen((tasks) {
          if (isClosed) return;
          add(DowloadTaskEvent.serverTasksUpdated(tasks));
        });
    unawaited(DownloadServiceManager.instance.refreshServerTasks());
  }

  void _handleTasksUpdated(
    List<DownloadTask> tasks,
    Emitter<DowloadTaskState> emit,
  ) {
    _localTasks = tasks;
    final merged = _mergedTasks();
    emit(DowloadTaskState.loaded(tasks: merged, pendingCount: merged.length));
  }

  void _handleServerTasksUpdated(
    List<DownloadTask> tasks,
    Emitter<DowloadTaskState> emit,
  ) {
    _serverTasks = tasks;
    final merged = _mergedTasks();
    emit(DowloadTaskState.loaded(tasks: merged, pendingCount: merged.length));
  }

  /// 本地任务在前、服务端任务在后（服务端合成 id 为负数，不会与本地冲突）。
  List<DownloadTask> _mergedTasks() {
    if (_serverTasks.isEmpty) return _localTasks;
    return <DownloadTask>[..._localTasks, ..._serverTasks];
  }

  Future<void> _deleteTasks(List<int> taskIds) async {
    if (taskIds.isEmpty) return;
    final localIds = <int>[];
    final serverIds = <int>[];
    for (final id in taskIds.toSet()) {
      if (id < 0) {
        serverIds.add(id);
      } else if (id > 0) {
        localIds.add(id);
      }
    }

    for (final id in serverIds) {
      await DownloadServiceManager.instance.deleteTaskById(id);
    }

    if (localIds.isEmpty) return;
    final incompleteIds = <int>[];
    final completedIds = <int>[];
    for (final id in localIds) {
      final task = await database.downloadTasks.getById(id);
      if (task == null) continue;
      if (task.isCompleted) {
        String? taskKey;
        try {
          taskKey = task.taskInfo?.taskKey;
        } catch (e, st) {
          logger.e(e, stackTrace: st);
          taskKey = null;
        }
        if (taskKey != null) {
          await const DownloadTaskRepository().flushTaskWrites(taskKey);
        }
        completedIds.add(id);
      } else {
        incompleteIds.add(id);
      }
    }

    if (incompleteIds.isNotEmpty) {
      await DownloadQueueManager.instance.cancelTasksByIds(incompleteIds);
    }
    if (completedIds.isNotEmpty) {
      await database.downloadTasks.removeByIds(completedIds);
    }
  }

  Future<void> _retryTask(int taskId) async {
    await DownloadServiceManager.instance.retryTaskById(taskId);
  }

  void _cancelCurrentTask() {
    final running = _serverTasks.where((task) => task.isDownloading).toList();
    if (running.isNotEmpty) {
      for (final task in running) {
        unawaited(DownloadServiceManager.instance.cancelTaskById(task.id));
      }
      return;
    }
    DownloadQueueManager.instance.cancelCurrentTask();
  }

  Future<void> _clearCompletedTasks() async {
    await DownloadQueueManager.instance.clearCompletedTasks();
    final completedServerTasks = _serverTasks.where((task) {
      final payload = task.taskInfo;
      return task.isCompleted &&
          payload?.stateCode == 'completed' &&
          payload?.phaseCode != 'cancelled';
    }).toList();
    for (final task in completedServerTasks) {
      await DownloadServiceManager.instance.deleteTaskById(task.id);
    }
  }

  @override
  Future<void> close() async {
    await _watchSubscription?.cancel();
    await _serverSubscription?.cancel();
    return super.close();
  }
}
