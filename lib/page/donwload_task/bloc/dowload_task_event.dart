part of 'dowload_task_bloc.dart';

@freezed
class DowloadTaskEvent with _$DowloadTaskEvent {
  const factory DowloadTaskEvent.started() = _Started;
  const factory DowloadTaskEvent.tasksUpdated(List<DownloadTask> tasks) =
      _TasksUpdated;

  /// 服务端任务快照（`breeze-server` 队列 + WebSocket 推送）。
  const factory DowloadTaskEvent.serverTasksUpdated(List<DownloadTask> tasks) =
      _ServerTasksUpdated;
  const factory DowloadTaskEvent.taskDeleted(int taskId) = _TaskDeleted;
  const factory DowloadTaskEvent.taskRetried(int taskId) = _TaskRetried;
  const factory DowloadTaskEvent.cancelCurrentTask() = _CancelCurrentTask;

  /// 取消指定任务（本地按队列语义取消当前任务，服务端按 taskKey 取消）。
  const factory DowloadTaskEvent.taskCancelled(int taskId) = _TaskCancelled;
  const factory DowloadTaskEvent.clearCompleted() = _ClearCompleted;
}
