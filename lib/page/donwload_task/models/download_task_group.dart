import 'package:zephyr/object_box/model.dart';
import 'package:zephyr/service/download/download_task_progress.dart';
import 'package:zephyr/service/download/models/download_task_json.dart';

/// 按漫画聚合后的下载任务组（下载任务页的一行卡片）。
///
/// 一个漫画章节很多，逐个章节铺平会把同一本漫画的进度拆成十几条互不相干
/// 的卡片。这里按漫画身份聚合，并把「下载中」与「等待中/失败」合并到同一个
/// 组里：同一本漫画只会出现一次，绝不会在两个分区各占一行。
class DownloadTaskGroup {
  const DownloadTaskGroup({
    required this.groupKey,
    required this.from,
    required this.comicId,
    required this.comicName,
    required this.coverUrl,
    required this.coverPath,
    required this.tasks,
    required this.downloadingCount,
    required this.waitingCount,
    required this.failedCount,
    required this.overallProgress,
    required this.activeTask,
  });

  /// 漫画身份 key（`from:comicId`），同时是展开状态与封面缓存的 key。
  final String groupKey;

  final String from;
  final String comicId;
  final String comicName;

  /// 任务 payload 里携带的封面（可能为空，调用方再回落到数据库查询）。
  final String coverUrl;
  final String coverPath;

  final List<DownloadTask> tasks;
  final int downloadingCount;
  final int waitingCount;
  final int failedCount;

  /// 组内平均进度；组内只有一个任务且总数未知时为 null（不定态）。
  final double? overallProgress;

  /// 组内正在下载的任务；没有则取第一条（等待/失败时的代表任务）。
  final DownloadTask? activeTask;

  int get chapterCount => tasks.length;

  bool get hasDownloading => downloadingCount > 0;

  /// 全部章节都失败（组内没有下载中也没有等待中的任务）。
  bool get allFailed =>
      tasks.isNotEmpty && failedCount == tasks.length && !hasDownloading;
}

/// 分组结果：分区互斥，同一漫画只会落在一个分区里。
class DownloadTaskGroups {
  const DownloadTaskGroups({
    required this.downloadingGroups,
    required this.pendingGroups,
  });

  static const DownloadTaskGroups empty = DownloadTaskGroups(
    downloadingGroups: <DownloadTaskGroup>[],
    pendingGroups: <DownloadTaskGroup>[],
  );

  /// 含至少一个下载中任务（也可能同时含等待/失败章节）。
  final List<DownloadTaskGroup> downloadingGroups;

  /// 没有任何下载中任务（全部等待或失败）。
  final List<DownloadTaskGroup> pendingGroups;

  bool get isEmpty => downloadingGroups.isEmpty && pendingGroups.isEmpty;

  List<DownloadTaskGroup> get all => <DownloadTaskGroup>[
    ...downloadingGroups,
    ...pendingGroups,
  ];
}

/// 任务 payload 的安全解析：老任务 payload 可能损坏，坏一条不影响整页。
DownloadTaskJson? readTaskPayload(DownloadTask task) {
  try {
    return task.taskInfo;
  } catch (_) {
    return null;
  }
}

/// 按漫画身份把任务聚合成分组。
///
/// 分组顺序 = 该漫画首个任务在输入列表里的出现顺序，保持队列先后关系。
DownloadTaskGroups groupDownloadTasks(List<DownloadTask> tasks) {
  final ordered = <String, _GroupAccumulator>{};
  for (final task in tasks) {
    final payload = readTaskPayload(task);
    final from = payload?.from.trim() ?? '';
    final comicId = task.comicId.trim();
    final groupKey = buildDownloadTaskKey(from, comicId);
    // 空 key 的兜底：不同漫画不能因为都没有 comicId 被并成一组。
    final effectiveKey = groupKey.trim() == ':' ? 'task:${task.id}' : groupKey;
    final accumulator = ordered.putIfAbsent(
      effectiveKey,
      () => _GroupAccumulator(
        groupKey: effectiveKey,
        from: from,
        comicId: comicId,
        comicName: task.comicName,
      ),
    );
    accumulator.add(task, payload);
  }

  final downloading = <DownloadTaskGroup>[];
  final pending = <DownloadTaskGroup>[];
  for (final accumulator in ordered.values) {
    final group = accumulator.build();
    if (group.hasDownloading) {
      downloading.add(group);
    } else {
      pending.add(group);
    }
  }
  return DownloadTaskGroups(
    downloadingGroups: downloading,
    pendingGroups: pending,
  );
}

class _GroupAccumulator {
  _GroupAccumulator({
    required this.groupKey,
    required this.from,
    required this.comicId,
    required this.comicName,
  });

  final String groupKey;
  final String from;
  final String comicId;
  String comicName;
  String coverUrl = '';
  String coverPath = '';

  final List<DownloadTask> tasks = <DownloadTask>[];
  final List<double?> progressValues = <double?>[];

  void add(DownloadTask task, DownloadTaskJson? payload) {
    tasks.add(task);
    if (task.comicName.trim().isNotEmpty) comicName = task.comicName;
    if (payload != null) {
      if (payload.comicName.trim().isNotEmpty) {
        comicName = payload.comicName;
      }
      if (coverUrl.isEmpty && payload.coverUrl.trim().isNotEmpty) {
        coverUrl = payload.coverUrl;
      }
      if (coverPath.isEmpty && payload.coverPath.trim().isNotEmpty) {
        coverPath = payload.coverPath;
      }
    }
    progressValues.add(
      payload == null ? null : downloadTaskPayloadProgressFraction(payload),
    );
  }

  DownloadTaskGroup build() {
    var downloading = 0;
    var failed = 0;
    var knownCount = 0;
    var progressSum = 0.0;
    for (var i = 0; i < tasks.length; i++) {
      final task = tasks[i];
      if (task.isDownloading) {
        downloading++;
      } else {
        final payload = readTaskPayload(task);
        if (payload != null && payload.stateCode == 'failed') failed++;
      }
      final value = progressValues[i];
      if (value != null) {
        knownCount++;
        progressSum += value;
      }
    }
    final waiting = tasks.length - downloading - failed;
    // 整体进度按整组章节数均摊（尚未开始的排队章节计 0），
    // 避免 10 章里仅第 1 章下到 80% 就把整本进度显示成 80%。
    final overall = knownCount == 0 || tasks.isEmpty
        ? null
        : (progressSum / tasks.length).clamp(0.0, 1.0).toDouble();
    DownloadTask? active;
    for (final task in tasks) {
      if (task.isDownloading) {
        active = task;
        break;
      }
    }
    active ??= tasks.isEmpty ? null : tasks.first;
    return DownloadTaskGroup(
      groupKey: groupKey,
      from: from,
      comicId: comicId,
      comicName: comicName,
      coverUrl: coverUrl,
      coverPath: coverPath,
      tasks: List<DownloadTask>.unmodifiable(tasks),
      downloadingCount: downloading,
      waitingCount: waiting < 0 ? 0 : waiting,
      failedCount: failed,
      overallProgress: overall,
      activeTask: active,
    );
  }
}
