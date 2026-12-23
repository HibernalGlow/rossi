import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:path/path.dart' as p;
import 'package:zephyr/config/global/global.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/database/database.dart';
import 'package:zephyr/page/bookshelf/service/comic_folder_service.dart';
import 'package:zephyr/page/bookshelf/service/comic_link_service.dart';
import 'package:zephyr/main.dart';
import 'package:zephyr/network/http/plugin/qjs_download_runtime.dart';
import 'package:zephyr/object_box/model.dart';
import 'package:zephyr/object_box/model_json_codec.dart';
import 'package:zephyr/page/comic_info/json/normal/normal_comic_all_info.dart'
    as normal;
import 'package:zephyr/page/comic_info/method/get_plugin_detail.dart';
import 'package:zephyr/page/comic_read/model/unified_plugin_chapter.dart';
import 'package:zephyr/page/download/adapters/download_chapter_adapter.dart';
import 'package:zephyr/page/download/models/download_chapter.dart';
import 'package:zephyr/page/download/models/unified_comic_download.dart';
import 'package:zephyr/service/download/download_cancel_signal.dart';
import 'package:zephyr/service/download/download_asset_store.dart';
import 'package:zephyr/service/download/download_metadata_writer.dart';
import 'package:zephyr/service/download/download_progress_reporter.dart';
import 'package:zephyr/service/download/download_retry.dart';
import 'package:zephyr/service/download/download_speed_meter.dart';
import 'package:zephyr/service/download/download_task_progress.dart';
import 'package:zephyr/service/download/download_task_repository.dart';
import 'package:zephyr/service/download/models/download_task_json.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/service/download/image_download.dart';
import 'package:zephyr/service/download/external_comic_download.dart';
import 'package:zephyr/network/sync/sync_device_id.dart';
import 'package:zephyr/src/rust/api/simple.dart';
import 'package:zephyr/util/storage/get_path.dart';

/// 单章节下载任务。
///
/// 每个任务只下载一个章节：先确认本地有无本漫画记录（没有则取详情 + 下封面，
/// 成功后连章节一起入库），再取章节、逐图下载、提交。已落盘的图片直接复用，
/// 因此中断恢复不需要章节内 checkpoint。
Future<void> unifiedDownloadTask(
  DownloadProgressReporter reporter,
  DownloadTaskJson task, {
  required int taskId,
}) async {
  logger.d('unifiedDownloadTask received taskKey=${task.taskKey}');
  final pluginId = (task.from).trim();
  final from = pluginId;
  var comicId = task.comicId;
  final runtimeName = runtimeNameForPluginId(pluginId);
  final taskKey = task.taskKey;
  const taskRepository = DownloadTaskRepository();
  // 设置在整个任务生命周期内只读一次：下载循环里传的是同步回调。
  final retryUntilSuccess =
      (await database.userSettings.get())
          ?.globalSetting
          .retryDownloadUntilSuccess ??
      false;
  bool shouldRetryUntilSuccess() => retryUntilSuccess;

  int resolveConcurrency() {
    final val = globalSetting.downloadConcurrency;
    return (val >= 1 && val <= kMaxImageConcurrency) ? val : 3;
  }

  Duration resolveRequestDelay() {
    final ms = globalSetting.downloadDelayMs;
    return Duration(
      milliseconds: (ms >= 0 && ms <= kMaxDownloadDelayMs) ? ms : 150,
    );
  }

  Timer? progressTimer;
  bool running = true;
  final speedMeter = DownloadSpeedMeter();
  // 逐图 ensureTaskRunning 的存活检查 1s 节流；取消仍走同步的 cancel signal。
  String? lastEnqueuedStatus;
  DateTime? lastLivenessCheck;

  Future<DownloadTask?> findCurrentTask() async {
    final current = await database.downloadTasks.getById(taskId);
    if (current == null || !current.isDownloading) return null;
    return current;
  }

  Future<DownloadTaskJson> currentPayload() async {
    final current = await database.downloadTasks.getById(taskId);
    return taskRepository.readPayload(current ?? DownloadTask()) ?? task;
  }

  var cachedPayload = await currentPayload();

  Future<void> updateCheckpoint(
    DownloadTaskJson Function(DownloadTaskJson payload) update, {
    String? status,
  }) async {
    cachedPayload = update(cachedPayload);
    if (status != null) {
      lastEnqueuedStatus = status;
    }
    await taskRepository.putTaskWriteBackground(
      taskKey: taskKey,
      taskId: taskId,
      status: status,
      payload: cachedPayload,
    );
  }


  Future<void> ensureTaskRunning() async {
    final signaled = isDownloadCancelSignaled(taskKey);
    if (!signaled) {
      // 每张图都走一次 DB 读（含 payload 解析 + worker isolate spawn）成本高；
      // 取消有同步信号兜底，库检查 1s 一次即可。
      final now = DateTime.now();
      final last = lastLivenessCheck;
      if (last != null && now.difference(last) < const Duration(seconds: 1)) {
        return;
      }
      final currentTask = await findCurrentTask();
      if (currentTask != null) {
        lastLivenessCheck = now;
        return;
      }
    }
    logger.w(
      'ensureTaskRunning 取消任务: taskKey=$taskKey, signaled=$signaled, 任务不存在或已停止',
    );
    await cancelTrackedQjsTasks(pluginId: pluginId, taskGroupKey: taskKey);
    throw const DownloadTaskCancelledException();
  }

  final external = ExternalComicDownload.fromTask(task);
  const adapter = DownloadChapterAdapter();
  final chapter = adapter.fromTaskRef(
    external == null
        ? task.chapterRef
        : task.chapterRef.copyWith(extern: const {'isExternal': true}),
  );
  // 上次尝试已落盘的图片路径：恢复时会快速复用，取消时需要一并清理。
  final completedPaths = <String>{...cachedPayload.imagePaths};
  // 真 404 而跳过的图片路径：落库时打标记，不计失败。
  final skippedPaths = <String>{};

  Future<void> deleteChapterFiles() async {
    await DownloadAssetStore.deleteDownloadedFiles(
      from: from,
      cartoonId: comicId,
      effectiveStorageChapterId: chapter.effectiveStorageId,
      chapterId: chapter.id,
      docPaths: completedPaths,
    );
  }

  /// 停止本章时的善后：取消要删掉已下的散图；暂停则保留，
  /// 恢复时 downloadPicture 会按 existing 复用，进度不必从头再来。
  Future<void> cleanupChapterFilesOnStop() async {
    // 中断原因以信号为准（触发点同步写入，没有读写竞态）；DB 状态只作兜底。
    var paused = downloadStopReason(taskKey) == DownloadStopReason.paused;
    if (!paused) {
      final current = await taskRepository.findByTaskKey(taskKey);
      paused =
          current != null &&
          taskRepository.readPayload(current)?.stateCode == 'paused';
    }
    if (paused) {
      logger.i('任务已暂停，保留本章已下载散图: taskKey=$taskKey');
      return;
    }
    await deleteChapterFiles();
  }

  try {
    await ensureTaskRunning();
    if (external == null) {
      await ensureQjsRuntimeReady(pluginId: pluginId);
      await updateCheckpoint(
        (payload) => payload.copyWith(
          stateCode: 'running',
          phaseCode: 'preparingRuntime',
        ),
      );
      await preparePluginDownloadRuntime(
        from: from,
        pluginId: pluginId,
        runtimeName: runtimeName,
        taskGroupKey: taskKey,
      );
    }

    // 在后台 isolate 探测已有记录并提取轻量详情与目录快照，避免在 UI 线程反序列化
    // 数 MB 的 chapters / detailJson（含 downloadChapters 全量图片列表）。
    // 注意：必须通过独立顶层函数派发 isolate 闭包，绝不能在 unifiedDownloadTask
    // 内部直接写匿名闭包，否则 Dart 会共享整个函数的 Context（包含 reporter ->
    // DownloadQueueManager -> Timer 等不可跨 isolate 发送对象）导致 SendPort 报错。
    final comicKey = buildDownloadTaskKey(from, comicId);
    final existingSnapshot = external != null
        ? const _ExistingDownloadSnapshot(
            exists: false,
            normalInfo: null,
            onlineCatalog: null,
            inCatalog: false,
          )
        : await _inspectExistingDownload(
            _InspectExistingDownloadTask(downloadKey: comicKey, chapter: chapter),
          );
    // 这次选了别的下载文件夹：先把已有链接搬过去，让书架立刻反映新位置，
    // 而不是等整本章节下完（中途失败会留下两个位置）。
    await _relocateExistingDownloadIfNeeded(
      comicKey: comicKey,
      hasExistingRecord: existingSnapshot.exists,
      targetFolderPaths: task.targetFolderPaths,
    );
    late normal.NormalComicAllInfo normalInfo;
    List<Map<String, dynamic>>? onlineCatalog;
    if (external != null) {
      normalInfo = external.detail;
      onlineCatalog = buildChapterCatalog(normalInfo.eps);
    } else if (!existingSnapshot.exists || existingSnapshot.normalInfo == null) {
      await updateCheckpoint(
        (payload) => payload.copyWith(
          phaseCode: 'fetchingComicInfo',
          lastErrorCode: '',
          lastErrorMessage: '',
        ),
        status: t.download.statusFetchingComicInfo,
      );
      reporter.updateMessage(t.download.statusFetchingComicInfo);
      final detail = await getComicDetailByPlugin(
        comicId,
        from,
        pluginId: pluginId,
      );
      comicId = detail.comicId;

      await updateCheckpoint(
        (payload) => payload.copyWith(phaseCode: 'downloadingCover'),
        status: t.download.statusDownloadingCover,
      );
      reporter.updateMessage(t.download.statusDownloadingCover);
      final cover = detail.normalInfo.comicInfo.cover;
      final coverExtension = Map<String, dynamic>.from(cover.extern);
      final rawCoverFileName = cover.path.trim().isNotEmpty
          ? cover.path
          : coverExtension['path']?.toString() ?? '';
      String coverPath = '404';
      if (rawCoverFileName.trim().isNotEmpty && cover.url.trim().isNotEmpty) {
        final coverFileName = normalizeStoredAssetPath(rawCoverFileName);
        coverPath = await downloadCoverAsset(
          from: from,
          url: cover.url,
          path: coverFileName,
          cartoonId: comicId,
          qjsName: runtimeName,
          qjsTaskGroupKey: taskKey,
          shouldRetryUntilSuccess: shouldRetryUntilSuccess,
        );
      }

      // 首存：把全量在线目录快照一起带上（显示排序与下载校验用）。
      onlineCatalog = buildChapterCatalog(detail.normalInfo.eps);
      normalInfo = detail.normalInfo.copyWith(recommend: const []);
      if (coverPath.startsWith('404')) {
        final clearedCoverExtension = {
          ...normalInfo.comicInfo.cover.extern,
          'path': '',
        };
        normalInfo = normalInfo.copyWith(
          comicInfo: normalInfo.comicInfo.copyWith(
            cover: normalInfo.comicInfo.cover.copyWith(
              url: '',
              path: '',
              extern: clearedCoverExtension,
            ),
          ),
        );
      }
    } else {
      normalInfo = existingSnapshot.normalInfo!;
      onlineCatalog = existingSnapshot.onlineCatalog;
      // 追加：本章不在目录快照里说明快照过期，重拉一次刷新。失败不阻塞下载。
      if (!existingSnapshot.inCatalog) {
        try {
          final fresh = await getComicDetailByPlugin(
            comicId,
            from,
            pluginId: pluginId,
          );
          final refreshedCatalog = buildChapterCatalog(fresh.normalInfo.eps);
          onlineCatalog = refreshedCatalog;
          await _refreshDownloadCatalog(
            _RefreshCatalogTask(
              downloadKey: comicKey,
              onlineCatalog: refreshedCatalog,
            ),
          );
          logger.i('下载目录快照已刷新: $from:$comicId');
        } catch (e) {
          logger.w('下载目录快照刷新失败，继续下载: $from:$comicId', error: e);
        }
      }
    }

    progressTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!running) return;
      // 速度每秒回写一次：窗口内没有新样本时它会自然衰减，
      // UI 才能看出「卡住了」而不是停在最后一个速度值上。
      updateCheckpoint(
        (payload) =>
            payload.copyWith(bytesPerSecond: speedMeter.bytesPerSecond.round()),
        status: reporter.message,
      );
    });

    await ensureTaskRunning();
    reporter.updateMessage(t.download.statusFetchingChapterInfo);
    await updateCheckpoint(
      (payload) => payload.copyWith(
        stateCode: 'running',
        phaseCode: 'fetchingChapterInfo',
        completedImages: 0,
        reusedImages: 0,
        totalImages: 0,
        bytesPerSecond: 0,
      ),
      status: t.download.statusFetchingChapterInfo,
    );

    final requestChapterId = chapter.effectiveRequestId;
    final chapterExtern = Map<String, dynamic>.from(chapter.extern);
    logger.d(
      'download getChapter plugin=$pluginId comicId=$comicId chapter.id=${chapter.id} order=${chapter.order} requestChapterId=$requestChapterId storageChapterId=${chapter.effectiveStorageId} extern=$chapterExtern',
    );
    final response =
        external?.chapter ??
        await retryDownloadOperation<UnifiedPluginChapterResponse>(
          operation: '获取章节 ${chapter.displayName}',
          ensureTaskRunning: ensureTaskRunning,
          shouldRetryUntilSuccess: shouldRetryUntilSuccess,
          action: () => _getChapterByPlugin(
            from: from,
            pluginId: pluginId,
            comicId: comicId,
            chapterId: requestChapterId,
            runtimeName: runtimeName,
            extern: {...chapterExtern, 'chapterId': requestChapterId},
          ),
        );
    final jobs = <DownloadImageJob>[];
    for (final doc in response.chapter.docs) {
      jobs.add(
        DownloadImageJob(
          url: doc.url,
          path: doc.path,
          cartoonId: comicId,
          chapterId: response.chapter.epId,
          storageChapterId: chapter.effectiveStorageId,
          extern: {
            ...doc.extern,
            if (external != null)
              ExternalComicDownload.pictureHeadersKey: external.headers,
          },
        ),
      );
    }

    final initialProgressMessage = t.download.statusDownloadProgress(
      percent: 0,
    );
    await updateCheckpoint(
      (payload) => payload.copyWith(
        phaseCode: 'downloadingChapter',
        totalImages: jobs.length,
      ),
      status: initialProgressMessage,
    );
    reporter.updateMessage(initialProgressMessage, percent: 0);

    var lastPersistedImages = 0;
    var lastPersistedAt = DateTime.now();
    var lastReportedPercent = -1;
    try {
      await downloadImageJobs(
        from: from,
        jobs: jobs,
        qjsRuntimeName: runtimeName,
        qjsTaskGroupKey: taskKey,
        ensureTaskRunning: ensureTaskRunning,
        shouldRetryUntilSuccess: shouldRetryUntilSuccess,
        reporter: reporter,
        // 上游让插件决定并发；插件没表态时按用户设置走，表态了就把用户值压低。
        concurrency: resolveEffectiveImageConcurrency(
          pluginLimit: external != null
              ? null
              : await resolveDownloadConcurrency(
                  from: from,
                  pluginId: pluginId,
                ),
          userTarget: resolveConcurrency(),
        ),
        requestDelay: resolveRequestDelay(),
        speedMeter: speedMeter,
        onProgress:
            (
              completed,
              downloaded,
              reused,
              completedJob,
              jobSkipped,
              bytesPerSecond,
            ) async {
              if (completedJob.path.trim().isNotEmpty) {
                completedPaths.add(completedJob.path);
                // 真 404 的图记下来，落库时打跳过标记（不再按失败处理）。
                if (jobSkipped) skippedPaths.add(completedJob.path);
              }
              final currentPercent = jobs.isEmpty
                  ? 100
                  : (completed / jobs.length * 100).floor();
              final message = t.download.statusDownloadProgress(
                percent: currentPercent,
              );
              if (currentPercent > lastReportedPercent ||
                  completed == jobs.length) {
                lastReportedPercent = currentPercent;
                final progressMessage = downloadPagesProgressText(
                  completedImages: completed,
                  totalImages: jobs.length,
                  bytesPerSecond: bytesPerSecond,
                );
                // 实时进度只走内存通知流，避免高频写库引发 DownloadTask 表变更风暴。
                reporter.updateMessage(
                  progressMessage.isNotEmpty ? progressMessage : message,
                  percent: currentPercent,
                );
              }

              final now = DateTime.now();
              final shouldPersist =
                  completed == jobs.length ||
                  completed - lastPersistedImages >= 10 ||
                  now.difference(lastPersistedAt) >= const Duration(seconds: 3);
              if (!shouldPersist) return;
              lastPersistedImages = completed;
              lastPersistedAt = now;
              await updateCheckpoint(
                (payload) => payload.copyWith(
                  completedImages: completed,
                  reusedImages: reused,
                  totalImages: jobs.length,
                  bytesPerSecond: bytesPerSecond.round(),
                  imagePaths: completedPaths.toList(),
                ),
                status: message == lastEnqueuedStatus ? null : message,
              );
            },
      );
    } on DownloadTaskCancelledException {
      // 取消本章：删掉已下的散图后继续向上抛，队列会删任务记录并继续下一章；
      // 暂停则保留散图，恢复时复用。
      await cleanupChapterFilesOnStop();
      rethrow;
    }

    await updateCheckpoint(
      (payload) => payload.copyWith(phaseCode: 'committingChapter'),
    );
    await _saveUnifiedDownloadChapter(
      from: from,
      comicId: comicId,
      normalInfo: normalInfo,
      selectedChapter: chapter,
      chapterResponse: response,
      onlineCatalog: onlineCatalog,
      skippedPaths: skippedPaths,
      targetFolderPaths: task.targetFolderPaths,
    );
    if (external != null) {
      try {
        final comicInfo = normalInfo.comicInfo;
        final rawTags = <String>[
          for (final group in comicInfo.metadata)
            if (group.type == 'tags')
              for (final item in group.value)
                if (item.name.trim().isNotEmpty &&
                    item.name.trim() != '来自 Ptilo' &&
                    !item.name.trim().startsWith('Ptilo:'))
                  item.name.trim(),
        ];
        final pageUrls = response.chapter.docs
            .map((d) => d.url.trim())
            .where((u) => u.isNotEmpty)
            .toList();
        await DownloadAssetStore.saveSharedDownloadMetadata(
          source: from,
          workId: comicId,
          title: comicInfo.title,
          authorName: comicInfo.creator.name,
          tags: rawTags,
          pageCount: response.chapter.docs.length,
          previewUrl: comicInfo.cover.url,
          pageUrls: pageUrls,
          downloadedBy: 'rossi',
          originTags: const ['Rossi 下载'],
        );
      } catch (e) {
        logger.w('写入 Freya 共享下载元数据失败: from=$from comicId=$comicId, error=$e');
      }
    }

    await updateCheckpoint(
      (payload) => payload.copyWith(
        stateCode: 'completed',
        phaseCode: 'completed',
        completedImages: jobs.length,
        totalImages: jobs.length,
        bytesPerSecond: 0,
        imagePaths: completedPaths.toList(),
      ),
    );
    reporter.updateMessage(t.download.statusDownloadProgressComplete);
    await _markTaskCompleted(taskKey);
    // 单章节任务模型下每章完成都会重写一次整本元数据，写的是同一份目录描述文件。
    await _writeDownloadMetadataIfNeeded(from: from, comicId: comicId);
  } on DownloadTaskCancelledException {
    // 检查点之间的取消同样要清理散图（暂停时 cleanupChapterFilesOnStop 会跳过）。
    await cleanupChapterFilesOnStop();
    rethrow;
  } finally {
    running = false;
    progressTimer?.cancel();
  }
}

/// 按开关把元数据 JSON 落在下载目录里。
///
/// 放在标记完成**之后**，且失败只记日志：图片与数据库此时都已落盘，
/// 元数据写不进去不该把一次成功的下载报成失败。
Future<void> _writeDownloadMetadataIfNeeded({
  required String from,
  required String comicId,
}) async {
  if (!globalSetting.writeDownloadMetadataFile) return;
  try {
    await writeDownloadComicMetadata(buildDownloadTaskKey(from, comicId));
  } catch (e) {
    logger.w('写入下载元数据文件失败: from=$from comicId=$comicId, error=$e');
  }
}

Future<UnifiedPluginChapterResponse> _getChapterByPlugin({
  required String from,
  required String pluginId,
  required String comicId,
  required String chapterId,
  required String runtimeName,
  required Map<String, dynamic> extern,
}) async {
  return getComicChapterByPlugin(
    comicId,
    chapterId,
    from,
    pluginId: pluginId,
    runtimeName: runtimeName,
    extern: extern,
  );
}

Future<void> _saveUnifiedDownloadChapter({
  required String from,
  required String comicId,
  required normal.NormalComicAllInfo normalInfo,
  required DownloadChapter selectedChapter,
  required UnifiedPluginChapterResponse chapterResponse,
  List<Map<String, dynamic>>? onlineCatalog,
  Set<String> skippedPaths = const {},
  List<String> targetFolderPaths = const <String>[],
}) async {
  final key = buildDownloadTaskKey(from, comicId);
  final downloadPath = await getDownloadPath();
  final storageRoot = p.join(
    downloadPath,
    encodePath(path: normalizePluginId(from)),
    encodePath(path: comicId),
  );
  final targetFolderSyncIds = await _resolveTargetFolderSyncIds(
    targetFolderPaths,
  );
  // 读旧记录、合并章节 JSON、序列化整行与提交事务全部在后台 isolate 执行，
  // 避免数百章漫画的数 MB chapters/detailJson 在主线程同步编解码导致阅读滑动卡顿。
  final commitTask = _SaveUnifiedDownloadChapterTask(
    key: key,
    from: from,
    comicId: comicId,
    storageRoot: storageRoot,
    mainVersion: mainVersion,
    deviceId: syncDeviceId,
    targetFolderSyncIds: targetFolderSyncIds,
    normalInfoJson: normalInfo.toJson(),
    selected: <String, dynamic>{
      'id': selectedChapter.id,
      'displayName': selectedChapter.displayName,
      'order': selectedChapter.order,
      'requestId': selectedChapter.requestId,
      'storageId': selectedChapter.storageId,
      'groupTitle': selectedChapter.groupTitle,
      'extern': Map<String, dynamic>.from(selectedChapter.extern),
    },
    docs: chapterResponse.chapter.docs.map((d) => d.toMap()).toList(),
    epId: chapterResponse.chapter.epId,
    epName: chapterResponse.chapter.epName,
    onlineCatalog: onlineCatalog,
    skippedPaths: skippedPaths.toList(),
  );
  await _commitUnifiedDownloadChapter(commitTask);
}

/// 顶层隔离派发：仅捕获纯数据 [task]，避免外层函数共享 Context 带入不可发送对象。
Future<_ExistingDownloadSnapshot> _inspectExistingDownload(
  _InspectExistingDownloadTask task,
) {
  return database.runInIsolateWithDb(
    (db) => _inspectExistingDownloadInIsolate(db, task),
  );
}

Future<void> _refreshDownloadCatalog(_RefreshCatalogTask task) {
  return database.runInIsolateWithDb(
    (db) => _refreshDownloadCatalogInIsolate(db, task),
  );
}

Future<void> _commitUnifiedDownloadChapter(
  _SaveUnifiedDownloadChapterTask task,
) {
  return database.runInIsolateWithDb(
    (db) => _saveUnifiedDownloadChapterInIsolate(db, task),
  );
}

@visibleForTesting
Future<({bool exists, bool hasNormalInfo, bool inCatalog, int catalogLength})>
inspectExistingDownloadForTest({
  required String downloadKey,
  required DownloadChapter chapter,
}) async {
  final snapshot = await _inspectExistingDownload(
    _InspectExistingDownloadTask(downloadKey: downloadKey, chapter: chapter),
  );
  return (
    exists: snapshot.exists,
    hasNormalInfo: snapshot.normalInfo != null,
    inCatalog: snapshot.inCatalog,
    catalogLength: snapshot.onlineCatalog?.length ?? 0,
  );
}

@visibleForTesting
Future<void> refreshDownloadCatalogForTest({
  required String downloadKey,
  required List<Map<String, dynamic>> onlineCatalog,
}) {
  return _refreshDownloadCatalog(
    _RefreshCatalogTask(downloadKey: downloadKey, onlineCatalog: onlineCatalog),
  );
}

@visibleForTesting
Future<void> saveUnifiedDownloadChapterForTest({
  required String from,
  required String comicId,
  required normal.NormalComicAllInfo normalInfo,
  required DownloadChapter selectedChapter,
  required UnifiedPluginChapterResponse chapterResponse,
  List<Map<String, dynamic>>? onlineCatalog,
  Set<String> skippedPaths = const {},
  List<String> targetFolderPaths = const <String>[],
}) {
  return _saveUnifiedDownloadChapter(
    from: from,
    comicId: comicId,
    normalInfo: normalInfo,
    selectedChapter: selectedChapter,
    chapterResponse: chapterResponse,
    onlineCatalog: onlineCatalog,
    skippedPaths: skippedPaths,
    targetFolderPaths: targetFolderPaths,
  );
}

class _InspectExistingDownloadTask {
  const _InspectExistingDownloadTask({
    required this.downloadKey,
    required this.chapter,
  });

  final String downloadKey;
  final DownloadChapter chapter;
}

class _ExistingDownloadSnapshot {
  const _ExistingDownloadSnapshot({
    required this.exists,
    required this.normalInfo,
    required this.onlineCatalog,
    required this.inCatalog,
  });

  final bool exists;
  final normal.NormalComicAllInfo? normalInfo;
  final List<Map<String, dynamic>>? onlineCatalog;
  final bool inCatalog;
}

/// 在后台 isolate 检查已有下载记录并提取轻量元数据（剥离 downloadChapters 图片大数组）。
Future<_ExistingDownloadSnapshot> _inspectExistingDownloadInIsolate(
  Database db,
  _InspectExistingDownloadTask task,
) async {
  final detailJson = await db.downloads.getDetailJson(task.downloadKey);
  if (detailJson == null) {
    return const _ExistingDownloadSnapshot(
      exists: false,
      normalInfo: null,
      onlineCatalog: null,
      inCatalog: false,
    );
  }
  if (detailJson.trim().isEmpty) {
    return const _ExistingDownloadSnapshot(
      exists: true,
      normalInfo: null,
      onlineCatalog: null,
      inCatalog: false,
    );
  }
  final Object? decoded;
  try {
    decoded = jsonDecode(detailJson);
  } catch (_) {
    return const _ExistingDownloadSnapshot(
      exists: true,
      normalInfo: null,
      onlineCatalog: null,
      inCatalog: false,
    );
  }
  if (decoded is! Map) {
    return const _ExistingDownloadSnapshot(
      exists: true,
      normalInfo: null,
      onlineCatalog: null,
      inCatalog: false,
    );
  }
  final detailMap = Map<String, dynamic>.from(decoded);
  final rawExtern = detailMap['extern'];
  final extern = rawExtern is Map
      ? Map<String, dynamic>.from(rawExtern)
      : <String, dynamic>{};

  final rawCatalog = extern['chapterCatalog'];
  final onlineCatalog = <Map<String, dynamic>>[];
  final catalogChapters = <DownloadChapter>[];
  if (rawCatalog is List) {
    for (final item in rawCatalog) {
      if (item is Map) {
        final map = Map<String, dynamic>.from(item);
        onlineCatalog.add(map);
        final logicalKey = map['logicalKey']?.toString().trim() ?? '';
        final id = map['id']?.toString().trim() ?? '';
        final requestId = map['requestId']?.toString().trim() ?? '';
        final resolvedId = logicalKey.isNotEmpty
            ? logicalKey
            : (id.isNotEmpty ? id : requestId);
        catalogChapters.add(
          DownloadChapter(
            id: resolvedId,
            displayName: map['name']?.toString() ?? '',
            order: int.tryParse(map['order']?.toString() ?? '') ?? 0,
            requestId: requestId.isNotEmpty ? requestId : null,
            groupTitle: map['groupTitle']?.toString() ?? '',
            extern: const <String, dynamic>{},
            images: const <DownloadImage>[],
          ),
        );
      }
    }
  }
  final inCatalog = catalogChapters.any(
    (entry) => downloadChapterIdentityMatches(entry, task.chapter),
  );

  // 剥离大体积的 downloadChapters 与 recommend，只把轻量元信息带回主 isolate。
  extern.remove('downloadChapters');
  detailMap['extern'] = extern;
  detailMap['recommend'] = const <dynamic>[];
  normal.NormalComicAllInfo? normalInfo;
  try {
    normalInfo = normal.NormalComicAllInfo.fromJson(detailMap);
  } catch (_) {
    normalInfo = null;
  }

  return _ExistingDownloadSnapshot(
    exists: true,
    normalInfo: normalInfo,
    onlineCatalog: onlineCatalog.isEmpty ? null : onlineCatalog,
    inCatalog: inCatalog,
  );
}

class _RefreshCatalogTask {
  const _RefreshCatalogTask({
    required this.downloadKey,
    required this.onlineCatalog,
  });

  final String downloadKey;
  final List<Map<String, dynamic>> onlineCatalog;
}

Future<void> _refreshDownloadCatalogInIsolate(
  Database db,
  _RefreshCatalogTask task,
) async {
  final existing = await db.downloads.getByKey(task.downloadKey);
  if (existing == null) return;
  final decoded = jsonDecode(existing.detailJson);
  if (decoded is! Map) return;
  final detailMap = Map<String, dynamic>.from(decoded);
  final extern = Map<String, dynamic>.from(
    detailMap['extern'] as Map? ?? const {},
  );
  extern['chapterCatalog'] = task.onlineCatalog;
  detailMap['extern'] = extern;
  existing
    ..detailJson = jsonEncode(detailMap)
    ..updatedAt = DateTime.now().toUtc();
  await db.downloads.put(existing);
}

class _SaveUnifiedDownloadChapterTask {
  const _SaveUnifiedDownloadChapterTask({
    required this.key,
    required this.from,
    required this.comicId,
    required this.storageRoot,
    required this.mainVersion,
    required this.deviceId,
    required this.targetFolderSyncIds,
    required this.normalInfoJson,
    required this.selected,
    required this.docs,
    required this.epId,
    required this.epName,
    required this.onlineCatalog,
    required this.skippedPaths,
  });

  final String key;
  final String from;
  final String comicId;
  final String storageRoot;
  final String mainVersion;
  final String deviceId;
  final List<String?> targetFolderSyncIds;
  final Map<String, dynamic> normalInfoJson;
  final Map<String, dynamic> selected;
  final List<Map<String, dynamic>> docs;
  final String epId;
  final String epName;
  final List<Map<String, dynamic>>? onlineCatalog;
  final List<String> skippedPaths;
}

Future<void> _saveUnifiedDownloadChapterInIsolate(
  Database db,
  _SaveUnifiedDownloadChapterTask task,
) async {
  final now = DateTime.now().toUtc();
  final existing = await db.downloads.getByKey(task.key);
  final buildArgs = <String, dynamic>{
    'normalInfo': task.normalInfoJson,
    'existing': existing == null
        ? null
        : {
            'cover': comicImageToField(existing.cover),
            'chapters': existing.chapters,
            'detailJson': existing.detailJson,
            'titleOverride': existing.titleOverride,
            'coverOverride': comicImageOrNullToField(existing.coverOverride),
          },
    'selected': task.selected,
    'docs': task.docs,
    'epId': task.epId,
    'epName': task.epName,
    'from': task.from,
    'comicId': task.comicId,
    'mainVersion': task.mainVersion,
    'onlineCatalog': task.onlineCatalog,
    'skippedPaths': task.skippedPaths,
  };
  final built = _buildDownloadRecordJson(buildArgs);

  final record = UnifiedComicDownload(
    id: existing?.id ?? 0,
    uniqueKey: task.key,
    source: task.from,
    comicId: task.comicId,
    title: built['title'] as String,
    description: built['description'] as String,
    cover: comicImageFromField(built['cover']),
    titleOverride: built['titleOverride'] as String?,
    coverOverride: comicImageOrNullFromField(built['coverOverride']),
    creator: creatorFromField(built['creator']),
    titleMeta: comicTitleMetaFromField(built['titleMeta']),
    metadata: comicMetadataFromField(built['metadata']),
    totalViews: built['totalViews'] as int,
    totalLikes: built['totalLikes'] as int,
    totalComments: built['totalComments'] as int,
    isFavourite: built['isFavourite'] as bool,
    isLiked: built['isLiked'] as bool,
    allowComment: built['allowComment'] as bool,
    allowLike: built['allowLike'] as bool,
    allowFavorite: built['allowFavorite'] as bool,
    allowDownload: built['allowDownload'] as bool,
    chapters: built['chapters'] as String,
    detailJson: built['detail'] as String,
    storageRoot: task.storageRoot,
    createdAt: existing?.createdAt ?? now,
    updatedAt: now,
    downloadedAt: now,
    deleted: false,
    schemaVersion: 2,
  );
  await db.downloadTasks.saveDownloadRecordWithLinks(
    record: record,
    linkComicKey: task.key,
    targetFolderSyncIds: task.targetFolderSyncIds,
    deviceId: task.deviceId,
  );
}

/// 已有下载记录时，把它的下载书架链接搬到新选择的目标文件夹。
///
/// 只在用户显式指定了目标文件夹（[targetFolderPaths] 非空）时动作：
/// 旧行为是任何下载都挂在根目录，所以这里用「当前路径 != 目标路径」判断
/// 是否真的需要搬，避免每次续传都重复写链接。
Future<void> _relocateExistingDownloadIfNeeded({
  required String comicKey,
  required bool hasExistingRecord,
  required List<String> targetFolderPaths,
}) async {
  if (!hasExistingRecord || targetFolderPaths.isEmpty) return;
  final targetPath = targetFolderPaths.first.trim();
  try {
    final currentPath = await ComicLinkService.firstActivePath(
      comicKey,
      ComicFolderType.download,
    );
    // 没有 active 链接时不用搬：落库时会按目标文件夹补一条。
    if (currentPath == null) return;
    if (currentPath == targetPath) return;
    await ComicLinkService.moveComicFromAll(
      comicKey,
      targetPath.isEmpty ? null : targetPath,
      ComicFolderType.download,
    );
  } catch (e, st) {
    // 搬家失败不应阻塞下载本身，落库时还会再按目标文件夹校正一次。
    logger.w('切换下载目标文件夹失败: $comicKey -> $targetPath', error: e, stackTrace: st);
  }
}

/// 把目标文件夹路径解析成 syncId（`null` 表示下载书架根目录）。
///
/// 用户选了子文件夹、但下载完成前这些文件夹全被删掉时兜底成根目录，
/// 否则漫画会既没有链接也没有目录，变成一个点不到的孤儿下载。
Future<List<String?>> _resolveTargetFolderSyncIds(
  List<String> targetFolderPaths,
) async {
  final requested = <String>[
    for (final path in targetFolderPaths)
      if (path.trim().isNotEmpty) path.trim(),
  ];
  if (targetFolderPaths.isEmpty) return const <String?>[];

  final syncIds = <String?>[];
  for (final path in targetFolderPaths) {
    final trimmed = path.trim();
    if (trimmed.isEmpty) {
      // 空串是用户显式选择的根目录。
      syncIds.add(null);
      continue;
    }
    final syncId = await ComicFolderService.folderSyncIdByPath(
      trimmed,
      ComicFolderType.download,
    );
    if (syncId != null) syncIds.add(syncId);
  }
  if (requested.isNotEmpty && syncIds.isEmpty) {
    logger.w('目标下载文件夹全部失效，退回下载书架根目录: $requested');
    return const <String?>[null];
  }
  return syncIds;
}

/// 后台 isolate 里拼下载记录 JSON（纯计算，无 DB/IO/logger）。
Map<String, dynamic> _buildDownloadRecordJson(Map<String, dynamic> args) {
  final normalInfo = normal.NormalComicAllInfo.fromJson(
    Map<String, dynamic>.from(args['normalInfo'] as Map),
  );
  final existingRaw = args['existing'] as Map?;
  final titleOverride = existingRaw?['titleOverride']?.toString().trim() ?? '';
  final coverOverride = existingRaw?['coverOverride']?.toString().trim() ?? '';
  final selectedRaw = Map<String, dynamic>.from(args['selected'] as Map);
  final selected = DownloadChapter(
    id: selectedRaw['id'] as String,
    displayName: selectedRaw['displayName'] as String,
    order: selectedRaw['order'] as int,
    requestId: selectedRaw['requestId'] as String?,
    storageId: selectedRaw['storageId'] as String?,
    groupTitle: selectedRaw['groupTitle'] as String? ?? '',
    extern: Map<String, dynamic>.from(selectedRaw['extern'] as Map),
    images: const [],
  );
  final docs = (args['docs'] as List)
      .map(
        (m) => UnifiedPluginChapterDoc.fromMap(
          Map<String, dynamic>.from(m as Map),
        ),
      )
      .toList();
  final response = UnifiedPluginChapterResponse(
    source: '',
    comicId: '',
    chapterId: '',
    extern: const {},
    scheme: const {},
    chapter: UnifiedPluginChapter(
      epId: args['epId'] as String,
      epName: args['epName'] as String,
      order: 0,
      length: docs.length,
      epPages: docs.length.toString(),
      docs: docs,
      extern: const {},
    ),
  );

  final storedChapters = existingRaw == null
      ? <UnifiedComicDownloadStoredChapter>[]
      : resolveStoredDownloadChaptersFromJson(
          chaptersJson: existingRaw['chapters'] as String,
          detailJson: existingRaw['detailJson'] as String,
        ).toList();
  final skippedPaths = ((args['skippedPaths'] as List?) ?? const [])
      .map((e) => normalizeStoredAssetPath(e.toString()))
      .toSet();
  final storedChapter = _buildStoredChapter(
    selected,
    response,
    skippedPaths: skippedPaths,
  );
  final existingIndex = storedChapters.indexWhere(
    (item) => _storedChapterMatches(item, selected),
  );
  if (existingIndex >= 0) {
    storedChapters[existingIndex] = storedChapter;
  } else {
    storedChapters.add(storedChapter);
  }
  storedChapters.sort((a, b) => a.order.compareTo(b.order));

  final eps = buildDownloadEps(storedChapters);
  final onlineCatalog = args['onlineCatalog'] as List?;
  final detail = normalInfo.copyWith(
    eps: eps,
    recommend: const [],
    extern: {
      ...normalInfo.extern,
      if (onlineCatalog != null)
        'chapterCatalog': onlineCatalog
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList(),
      'downloadChapters': storedChapters.map((e) => e.toMap()).toList(),
    },
  );
  var coverMap = _normalizeStoredImageMap(
    _deepCopyMap(detail.comicInfo.cover.toJson()),
  );
  if (_isEmptyStoredImage(coverMap) && existingRaw != null) {
    try {
      coverMap = _normalizeStoredImageMap(
        Map<String, dynamic>.from(
          jsonDecode(existingRaw['cover'] as String) as Map,
        ),
      );
    } catch (_) {
      // 旧记录封面 JSON 损坏时继续使用当前详情的空封面（isolate 内不调用 logger）。
    }
  }
  final creatorMap = _normalizeStoredCreatorMap(
    _deepCopyMap(detail.comicInfo.creator.toJson()),
  );
  final titleMeta = _deepCopyMapList(
    detail.comicInfo.titleMeta.map((e) => e.toJson()).toList(),
  );
  final metadata = _normalizeMetadataForStorage(detail.comicInfo.metadata);
  final chapters = storedChapters.map((chapter) => chapter.toMap()).toList();

  final effectiveTitle = titleOverride.isNotEmpty
      ? titleOverride
      : detail.comicInfo.title;
  final effectiveCover = comicImageFromField(
    coverOverride.isNotEmpty ? coverOverride : coverMap,
  ).toJson();

  return <String, dynamic>{
    'title': effectiveTitle,
    'description': detail.comicInfo.description,
    'cover': effectiveCover,
    'titleOverride': titleOverride.isEmpty ? null : titleOverride,
    'coverOverride': coverOverride.isEmpty ? null : coverOverride,
    'creator': creatorMap,
    'titleMeta': titleMeta,
    'metadata': metadata,
    'totalViews': detail.totalViews,
    'totalLikes': detail.totalLikes,
    'totalComments': detail.totalComments,
    'isFavourite': detail.isFavourite,
    'isLiked': detail.isLiked,
    'allowComment': detail.allowComments,
    'allowLike': detail.allowLike,
    'allowFavorite': detail.allowCollected,
    'allowDownload': detail.allowDownload,
    'chapters': jsonEncode(chapters),
    'detail': jsonEncode(
      detail
          .copyWith(extern: {...detail.extern, 'version': args['mainVersion']})
          .toJson(),
    ),
    'imageCount': storedChapter.images.length,
    'storedCount': storedChapters.length,
  };
}

UnifiedComicDownloadStoredChapter _buildStoredChapter(
  DownloadChapter selectedChapter,
  UnifiedPluginChapterResponse response, {
  Set<String> skippedPaths = const {},
}) {
  // 注意：此函数会在后台 isolate 里运行，不要在这里打 logger/碰 IO。
  return UnifiedComicDownloadStoredChapter(
    // `id` 字段保持为本地存储 key，旧版本读取时仍按 storage key 理解。
    id: selectedChapter.effectiveStorageId,
    name: selectedChapter.displayName.trim().isNotEmpty
        ? selectedChapter.displayName
        : response.chapter.epName,
    order: selectedChapter.order,
    // `logicalKey` 写入宿主匹配 key，保证新版本通过适配器能还原出正确的 id。
    logicalKey: selectedChapter.id,
    taskChapterId: selectedChapter.effectiveRequestId,
    // 显式保存 storageChapterId，确保显式指定了 storage key 的插件能正确还原。
    storageChapterId: selectedChapter.effectiveStorageId,
    groupTitle: selectedChapter.groupTitle,
    images: response.chapter.docs.map((doc) {
      final imageName = _resolveImageDisplayName(doc);
      final imagePath = normalizeStoredAssetPath(doc.path);
      // 真 404 而跳过的图打标记：阅读器显示缺图占位，导出不再补下。
      final skipped = skippedPaths.contains(imagePath);
      return UnifiedComicDownloadImage(
        id: doc.id.isNotEmpty
            ? doc.id
            : _fallbackImageId(doc, response.chapter.epId),
        name: imageName,
        path: imagePath,
        url: doc.url,
        extern: skipped ? {...doc.extern, 'downloadSkipped': true} : doc.extern,
      );
    }).toList(),
  );
}

/// 章节身份只认 logical / request 系 key，storage 系 key
///（多分块可共享，如 EH 的 "Gallery"）绝不能作为判同依据。
bool _storedChapterMatches(
  UnifiedComicDownloadStoredChapter stored,
  DownloadChapter selected,
) {
  final storedIdentity = <String>{
    stored.logicalKey.trim(),
    stored.taskChapterId.trim(),
  }..remove('');
  if (storedIdentity.isEmpty && stored.storageChapterId.trim().isEmpty) {
    // 纯老数据：没有任何插件化字段时，id 才是匹配 key。
    final legacyId = stored.id.trim();
    if (legacyId.isNotEmpty) storedIdentity.add(legacyId);
  }
  final selectedIdentity = <String>{
    selected.id.trim(),
    selected.effectiveRequestId.trim(),
  }..remove('');
  if (storedIdentity.intersection(selectedIdentity).isNotEmpty) return true;
  // order 不再单独作为判同依据；双方都没有身份 key 时才用它兜底。
  return storedIdentity.isEmpty &&
      selectedIdentity.isEmpty &&
      stored.order > 0 &&
      stored.order == selected.order;
}

bool _isEmptyStoredImage(Map<String, dynamic> image) {
  final path = image['path']?.toString().trim() ?? '';
  final extern = Map<String, dynamic>.from(image['extern'] as Map? ?? const {});
  final externPath = extern['path']?.toString().trim() ?? '';
  return path.isEmpty && externPath.isEmpty;
}

Map<String, dynamic> _deepCopyMap(Object value) {
  final encoded = jsonEncode(value);
  final decoded = jsonDecode(encoded);
  return Map<String, dynamic>.from(decoded as Map);
}

List<Map<String, dynamic>> _deepCopyMapList(Object value) {
  final encoded = jsonEncode(value);
  final decoded = jsonDecode(encoded) as List;
  return decoded.map((item) => Map<String, dynamic>.from(item as Map)).toList();
}

List<Map<String, dynamic>> _normalizeMetadataForStorage(
  List<normal.ComicInfoMetadata> metadata,
) {
  final normalized = <Map<String, dynamic>>[];
  for (final item in metadata) {
    final values = item.value
        .map((entry) => entry.name.trim())
        .where((entry) => entry.isNotEmpty)
        .map((entry) => {'name': entry})
        .toList();
    if (values.isEmpty) {
      continue;
    }
    normalized.add({'type': item.type, 'name': item.name, 'value': values});
  }
  return normalized;
}

String _fallbackImageId(UnifiedPluginChapterDoc doc, String chapterId) {
  final candidate = doc.path.isNotEmpty ? doc.path : doc.name;
  final base = candidate.split(RegExp(r'[\\/]')).last.trim();
  final withoutExt = base.contains('.')
      ? base.substring(0, base.lastIndexOf('.'))
      : base;
  if (withoutExt.isNotEmpty) {
    return withoutExt.replaceAll(RegExp(r'[^a-zA-Z0-9_\-.]'), '_');
  }
  return '${chapterId}_${doc.id.hashCode.abs()}';
}

String _resolveImageDisplayName(UnifiedPluginChapterDoc doc) {
  if (doc.name.trim().isNotEmpty) {
    return doc.name.trim();
  }
  final pathName = p.basename(doc.path.trim());
  if (pathName.isNotEmpty) {
    return pathName;
  }
  return 'asset.bin';
}

Map<String, dynamic> _normalizeStoredImageMap(Map<String, dynamic> image) {
  final map = Map<String, dynamic>.from(image);
  final ext = Map<String, dynamic>.from(map['extern'] as Map? ?? const {});
  final topLevelRawPath = map['path']?.toString() ?? '';
  final extRawPath = ext['path']?.toString() ?? '';

  final normalizedTopLevelPath = normalizeStoredAssetPath(
    topLevelRawPath,
    allowEmpty: true,
  );
  final normalizedExtPath = normalizeStoredAssetPath(
    extRawPath,
    allowEmpty: true,
  );
  final mergedPath = normalizedTopLevelPath.isNotEmpty
      ? normalizedTopLevelPath
      : normalizedExtPath;

  map['path'] = mergedPath;
  ext['path'] = mergedPath;
  map['extern'] = ext;
  return map;
}

Map<String, dynamic> _normalizeStoredCreatorMap(Map<String, dynamic> creator) {
  final map = Map<String, dynamic>.from(creator);
  final avatar = Map<String, dynamic>.from(map['avatar'] as Map? ?? const {});
  if (avatar.isNotEmpty) {
    map['avatar'] = _normalizeStoredImageMap(avatar);
  }
  return map;
}

Future<void> _markTaskCompleted(String taskKey) async {
  const repository = DownloadTaskRepository();
  final task = await repository.findByTaskKey(taskKey);
  if (task == null) return;
  final payload = repository.readPayload(task);
  final globalSettings = await database.userSettings.get();
  await finalizeCompletedDownloadTask(
    taskId: task.id,
    taskKey: taskKey,
    completedImages: payload?.completedImages ?? 0,
    totalImages: payload?.totalImages ?? 0,
    keepDownloadHistory:
        globalSettings?.globalSetting.keepDownloadHistory ??
        globalSetting.keepDownloadHistory,
  );
}

/// 按用户设置保存完成记录，并先排空该任务仍在途的 checkpoint 写。
Future<void> finalizeCompletedDownloadTask({
  required int taskId,
  required String taskKey,
  required int completedImages,
  required int totalImages,
  required bool keepDownloadHistory,
}) async {
  const repository = DownloadTaskRepository();
  await repository.flushTaskWrites(taskKey);
  final task = await database.downloadTasks.getById(taskId);
  if (task == null) return;
  if (!keepDownloadHistory) {
    await database.downloadTasks.removeById(taskId);
    return;
  }
  final payload = repository.readPayload(task);
  task
    ..isCompleted = true
    ..isDownloading = false
    ..status = t.download.notificationCompleteTitle;
  if (payload != null) {
    task.taskInfo = payload.copyWith(
      stateCode: 'completed',
      phaseCode: 'completed',
      completedImages: completedImages,
      totalImages: totalImages,
      imagePaths: const [],
    );
  }
  await database.downloadTasks.put(task);
}
