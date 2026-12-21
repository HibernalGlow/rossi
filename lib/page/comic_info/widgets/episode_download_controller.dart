import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/main.dart';
import 'package:zephyr/object_box/model.dart';
import 'package:zephyr/page/comic_info/cubit/episode_download_status_cubit.dart';
import 'package:zephyr/page/comic_info/cubit/episode_selection_cubit.dart';
import 'package:zephyr/page/comic_info/widgets/chapter_download_picker.dart';
import 'package:zephyr/page/download/adapters/download_chapter_adapter.dart';
import 'package:zephyr/page/download/models/download_chapter.dart';
import 'package:zephyr/service/download/download_battery_hint.dart';
import 'package:zephyr/service/download/download_delete_service.dart'
    show DeleteDownloadedChapterResult;
import 'package:zephyr/service/download/download_service_manager.dart';
import 'package:zephyr/service/download/models/download_task_json.dart';
import 'package:zephyr/ui/ui.dart';
import 'package:zephyr/widgets/toast.dart';

/// 漫画详情页章节下载状态 + 长按多选控制器。
///
/// 下载状态由 [statusCubit] 持有，多选态由 [selectionCubit] 持有，
/// 行级 UI 各自订阅。
/// 订阅本地下载记录和下载任务表，章节行按
/// 已下载 > 下载中 > 排队中 > 失败 > 未下载的优先级显示状态。
class EpisodeDownloadController {
  EpisodeDownloadController();

  static const _adapter = DownloadChapterAdapter();

  /// 多选态版本号 cubit：只在进入/切换/全选/清空/退出选择时 bump。
  /// 章节行用它做行级监听，下载进度 tick 只走 [statusCubit]，
  /// 不会触发选中 UI 的全列表重建。
  final EpisodeSelectionCubit selectionCubit = EpisodeSelectionCubit();

  /// 下载状态 cubit：下载记录 / 任务表变化时 emit，章节角标订阅它。
  final EpisodeDownloadStatusCubit statusCubit = EpisodeDownloadStatusCubit();

  String _from = '';
  String _comicId = '';
  String _comicTitle = '';
  bool _allowDownload = true;

  /// 封面元数据：随任务一起下发，任务列表/下载完成时无需再拉详情。
  String _coverUrl = '';
  String _coverPath = '';

  StreamSubscription? _recordSubscription;
  StreamSubscription? _taskSubscription;
  StreamSubscription? _serverTaskSubscription;
  bool _paused = false;

  /// 已下载章节 id（DownloadChapter.id 形式），只读 [statusCubit] 的状态。
  Set<String> get downloadedIds => statusCubit.state.downloadedIds;

  bool selectionMode = false;
  final Set<String> selectedIds = {};

  String get _recordKey => buildDownloadTaskKey(_from, _comicId);

  bool get downloadUiEnabled => _from.isNotEmpty && _comicId.isNotEmpty;

  /// 详情数据加载完成后调用；key 不变时无动作。
  void attach({
    required String from,
    required String comicId,
    required String comicTitle,
    required bool allowDownload,
    String coverUrl = '',
    String coverPath = '',
  }) {
    if (_from == from.trim() &&
        _comicId == comicId.trim() &&
        _comicTitle == comicTitle &&
        _allowDownload == allowDownload &&
        _coverUrl == coverUrl &&
        _coverPath == coverPath) {
      return;
    }
    _from = from.trim();
    _comicId = comicId.trim();
    _comicTitle = comicTitle;
    _allowDownload = allowDownload;
    _coverUrl = coverUrl;
    _coverPath = coverPath;
    // attach 在 _EpisodeBoard 的 initState/didUpdateWidget 里调用，
    // 这里同步算初值后 emit 一次；后续变化由订阅回调异步 emit。
    if (!_paused) {
      _resubscribe();
      unawaited(_loadInitial());
    }
  }

  /// 页面退到路由栈下层（例如进入阅读器）时暂停数据库订阅，
  /// 避免后台下载期间详情页继续反复查库与重建。
  void pause() {
    if (_paused) return;
    _paused = true;
    _cancelSubscriptions();
  }

  /// 页面重新回到栈顶时恢复订阅并拉取一次最新状态。
  void resume() {
    if (!_paused) return;
    _paused = false;
    if (!downloadUiEnabled) return;
    _resubscribe();
    unawaited(_loadInitial());
  }

  void _cancelSubscriptions() {
    unawaited(_recordSubscription?.cancel());
    unawaited(_taskSubscription?.cancel());
    unawaited(_serverTaskSubscription?.cancel());
    _recordSubscription = null;
    _taskSubscription = null;
    _serverTaskSubscription = null;
  }

  void _updateStatus({
    Set<String>? downloadedIds,
    Map<String, ChapterTaskSnap>? taskSnaps,
  }) {
    if (statusCubit.isClosed) return;
    statusCubit.update(downloadedIds: downloadedIds, taskSnaps: taskSnaps);
  }

  void _resubscribe() {
    _cancelSubscriptions();
    if (!downloadUiEnabled || _paused) return;

    final recordKey = _recordKey;
    final comicId = _comicId;
    final from = _from;
    // 只订阅已下载章节 id：整条记录（含 chapters/detailJson）留在 worker 侧，
    // 图片信息多的漫画不会在 UI isolate 解析大 JSON。
    _recordSubscription = DownloadServiceManager.instance
        .watchDownloadedChapterIds(from: from, comicId: comicId)
        .listen((ids) {
          if (recordKey != _recordKey || _paused) return;
          _updateStatus(downloadedIds: ids);
        });

    // 只订阅当前漫画的未完成任务，避免其他漫画大量排队时全表拉取解码。
    _taskSubscription = database.downloadTasks
        .watchIncompleteByComicId(comicId)
        .listen((tasks) {
          if (comicId != _comicId || _paused) return;
          _updateStatus(taskSnaps: _buildTaskSnaps(tasks));
        });

    // 服务端任务（下载到服务器模式）同样映射成章节快照，进度实时来自 WebSocket。
    _serverTaskSubscription = DownloadServiceManager.instance.serverTaskStream
        ?.listen((tasks) {
          if (comicId != _comicId || _paused) return;
          _updateStatus(
            taskSnaps: _buildTaskSnaps(_tasksOfComic(tasks, comicId)),
          );
        });
  }

  Future<void> _loadInitial() async {
    final recordKey = _recordKey;
    final comicId = _comicId;
    final from = _from;
    final downloadedIds = await DownloadServiceManager.instance
        .downloadedChapterIds(from: from, comicId: comicId);
    final tasks = await database.downloadTasks.listByComicId(comicId);
    if (recordKey != _recordKey || comicId != _comicId || _paused) return;
    _updateStatus(
      downloadedIds: downloadedIds,
      taskSnaps: _buildTaskSnaps(tasks),
    );
  }

  static List<DownloadTask> _tasksOfComic(
    List<DownloadTask> tasks,
    String comicId,
  ) {
    return tasks.where((task) => task.comicId.trim() == comicId).toList();
  }

  Map<String, ChapterTaskSnap> _buildTaskSnaps(List<DownloadTask> tasks) =>
      buildChapterTaskSnaps(tasks, from: _from, comicId: _comicId);

  bool isDownloaded(DownloadChapter chapter) =>
      statusCubit.state.isDownloaded(chapter);

  ChapterDownloadStatus statusOf(DownloadChapter chapter) =>
      statusCubit.state.statusOf(chapter);

  double? progressOf(DownloadChapter chapter) =>
      statusCubit.state.progressOf(chapter);

  // ---------- 多选 ----------

  void _notifySelection() {
    // 选中变化只 bump 版本号：行级选中 UI 订阅 selectionCubit，
    // 下载角标订阅 statusCubit，互不影响。
    selectionCubit.bump();
  }

  void enterSelection(String chapterId) {
    selectionMode = true;
    selectedIds
      ..clear()
      ..add(chapterId);
    _notifySelection();
  }

  void toggleSelect(String chapterId) {
    if (selectedIds.contains(chapterId)) {
      selectedIds.remove(chapterId);
      if (selectedIds.isEmpty) {
        selectionMode = false;
      }
    } else {
      selectedIds.add(chapterId);
    }
    _notifySelection();
  }

  void selectAll(Iterable<String> chapterIds) {
    selectedIds
      ..clear()
      ..addAll(chapterIds);
    _notifySelection();
  }

  void clearSelection() {
    selectedIds.clear();
    _notifySelection();
  }

  void exitSelection() {
    selectionMode = false;
    selectedIds.clear();
    _notifySelection();
  }

  // ---------- 动作 ----------

  DownloadTaskJson _buildTask(
    DownloadChapter chapter, {
    List<String> targetFolderPaths = const <String>[],
  }) {
    return buildChapterDownloadTask(
      from: _from,
      comicId: _comicId,
      comicName: _comicTitle,
      chapter: chapter,
      coverUrl: _coverUrl,
      coverPath: _coverPath,
      targetFolderPaths: targetFolderPaths,
    );
  }

  /// 选中的可下载章节（未下载且无未完成任务）。
  List<DownloadChapter> downloadableOf(List<DownloadChapter> chapters) {
    return chapters.where((chapter) {
      final status = statusOf(chapter);
      return status == ChapterDownloadStatus.notDownloaded ||
          status == ChapterDownloadStatus.failed;
    }).toList();
  }

  /// 选中的已下载章节。
  List<DownloadChapter> downloadedOf(List<DownloadChapter> chapters) {
    return chapters
        .where(
          (chapter) => statusOf(chapter) == ChapterDownloadStatus.downloaded,
        )
        .toList();
  }

  /// 选中的可取消下载章节（下载中或排队中）。
  List<DownloadChapter> cancellableOf(List<DownloadChapter> chapters) {
    return chapters.where((chapter) {
      final status = statusOf(chapter);
      return status == ChapterDownloadStatus.downloading ||
          status == ChapterDownloadStatus.queued;
    }).toList();
  }

  Future<void> downloadSingle(
    BuildContext context,
    DownloadChapter chapter,
  ) async {
    final status = statusOf(chapter);
    if (status == ChapterDownloadStatus.downloaded) return;
    if (status != ChapterDownloadStatus.notDownloaded &&
        status != ChapterDownloadStatus.failed) {
      return;
    }
    await maybeShowDownloadBatteryHint(context);
    if (!context.mounted) return;
    try {
      await startDownloadTask(_buildTask(chapter));
      if (context.mounted) showInfoToast(t.download.taskStarted);
    } catch (e) {
      logger.e('单章下载启动失败', error: e);
      if (context.mounted) showErrorToast(e.toString());
    }
  }

  /// 批量下载选中章节。
  ///
  /// [targetFolderPaths] 为 null 时按当前下载模式先问一次目标文件夹
  /// （只有本地下载才会弹窗，服务器模式直接返回「未指定」）。
  Future<void> downloadChapters(
    BuildContext context,
    List<DownloadChapter> chapters, {
    List<String>? targetFolderPaths,
  }) async {
    final targets = downloadableOf(chapters);
    if (targets.isEmpty) {
      showInfoToast(t.download.selectChaptersPrompt);
      return;
    }
    await maybeShowDownloadBatteryHint(context);
    if (!context.mounted) return;
    var folderPaths = targetFolderPaths;
    if (folderPaths == null) {
      final target = await showDownloadTargetFolderPicker(
        context,
        from: _from,
        comicId: _comicId,
      );
      if (target.cancelled) return;
      folderPaths = target.taskFolderPaths;
    }
    try {
      await startDownloadTasks([
        for (final chapter in targets)
          _buildTask(chapter, targetFolderPaths: folderPaths),
      ]);
      if (context.mounted) {
        showInfoToast(t.download.taskStarted);
      }
    } catch (e) {
      logger.e('多选下载启动失败', error: e);
      if (context.mounted) showErrorToast(e.toString());
    }
  }

  /// 「下载章节」入口：章节多选 -> 目标文件夹 -> 入队。
  ///
  /// 与 [downloadChapters] 的区别是它不依赖长按多选，直接把整本目录交给
  /// 选择器，用户可全选、按组选、切正倒序。
  Future<bool> pickChaptersAndDownload(
    BuildContext context,
    List<DownloadChapter> chapters, {
    bool descending = false,
  }) async {
    return runComicChapterDownloadFlow(
      context,
      from: _from,
      comicId: _comicId,
      comicName: _comicTitle,
      chapters: chapters,
      status: statusCubit.state,
      statusCubit: statusCubit,
      coverUrl: _coverUrl,
      coverPath: _coverPath,
      descending: descending,
    );
  }

  Future<void> cancelChapter(
    BuildContext context,
    DownloadChapter chapter,
  ) async {
    final confirmed = await _confirm(
      context,
      t.download.cancelTask,
      t.download.cancelTaskConfirm(comicName: _chapterLabel(chapter)),
    );
    if (!confirmed) return;
    await DownloadServiceManager.instance.cancelChapter(
      from: _from,
      comicId: _comicId,
      chapterKey: chapter.id,
    );
  }

  /// 批量取消选中的下载中 / 排队中章节。
  Future<void> cancelChapters(
    BuildContext context,
    List<DownloadChapter> chapters,
  ) async {
    final targets = cancellableOf(chapters);
    if (targets.isEmpty) return;
    final confirmed = await _confirm(
      context,
      t.download.cancelDownload,
      targets.length == 1
          ? t.download.cancelTaskConfirm(
              comicName: _chapterLabel(targets.first),
            )
          : t.download.cancelSelectedConfirm(count: targets.length),
    );
    if (!confirmed) return;
    await DownloadServiceManager.instance.cancelChapters(
      from: _from,
      comicId: _comicId,
      chapterKeys: targets.map((chapter) => chapter.id),
    );
    if (context.mounted) {
      showInfoToast(t.download.tasksCancelled);
    }
  }

  /// 删除单个已下载章节。返回 true 表示整本记录被删（调用方需 pop 页面）。
  ///
  /// 删的是最后一章时弹两次确认：先确认删章节，再确认连整本下载记录一起删。
  Future<bool> deleteSingle(
    BuildContext context,
    DownloadChapter chapter,
  ) async {
    final confirmed = await _confirm(
      context,
      t.comicEntry.deleteDownload,
      t.comicEntry.deleteDownloadConfirm(title: _chapterLabel(chapter)),
    );
    if (!confirmed) return false;
    if (!context.mounted) return false;
    if (isDownloaded(chapter) && downloadedIds.length <= 1) {
      final confirmedWhole = await _confirm(
        context,
        t.comicEntry.deleteDownload,
        t.download.deleteLastChapterContent,
      );
      if (!confirmedWhole) return false;
    }
    final result = await DownloadServiceManager.instance
        .deleteDownloadedChapter(
          from: _from,
          comicId: _comicId,
          chapterKey: chapter.id,
        );
    return result == DeleteDownloadedChapterResult.wholeComicDeleted;
  }

  /// 删除多个已下载章节。返回 true 表示整本记录被删（调用方需 pop 页面）。
  Future<bool> deleteChapters(
    BuildContext context,
    List<DownloadChapter> chapters,
  ) async {
    final targets = downloadedOf(chapters);
    if (targets.isEmpty) return false;
    final isWhole =
        targets.length >= downloadedIds.length && downloadedIds.isNotEmpty;
    final confirmed = await _confirm(
      context,
      t.comicEntry.deleteDownload,
      isWhole
          ? t.comicEntry.deleteDownloadConfirm(title: _comicTitle)
          : t.comicEntry.deleteDownloadConfirm(
              title: targets.length == 1
                  ? _chapterLabel(targets.first)
                  : t.download.selectedChapters(count: targets.length),
            ),
    );
    if (!confirmed) return false;
    if (isWhole) {
      await DownloadServiceManager.instance.deleteWholeComicDownload(
        from: _from,
        comicId: _comicId,
      );
      return true;
    }
    for (final chapter in targets) {
      try {
        await DownloadServiceManager.instance.deleteDownloadedChapter(
          from: _from,
          comicId: _comicId,
          chapterKey: chapter.id,
        );
      } catch (e) {
        logger.w('删除下载章节失败: ${chapter.id}', error: e);
      }
    }
    return false;
  }

  String _chapterLabel(DownloadChapter chapter) {
    final name = chapter.displayName.trim();
    return name.isEmpty ? _comicTitle : '$_comicTitle $name';
  }

  Future<bool> _confirm(
    BuildContext context,
    String title,
    String content,
  ) async {
    final result = await showCalmDialog<bool>(
      context,
      title: title,
      icon: Icons.help_outline_rounded,
      bodyBuilder: (ctx) {
        final c = ctx.calm;
        final m = ctx.calmMetrics;
        return Align(
          alignment: Alignment.centerLeft,
          child: Text(
            content,
            textHeightBehavior: kCalmTextHeightBehavior,
            style: TextStyle(fontSize: m.body, height: 1.5, color: c.text2),
          ),
        );
      },
      actionsBuilder: (ctx) => [
        CalmButton(
          label: t.common.cancel,
          variant: CalmButtonVariant.ghost,
          onPressed: () => Navigator.of(ctx).pop(false),
        ),
        CalmButton(
          label: t.common.ok,
          variant: CalmButtonVariant.primary,
          onPressed: () => Navigator.of(ctx).pop(true),
        ),
      ],
    );
    return result == true;
  }

  /// 最近一次适配的章节列表（底栏全选等用，与列表显示顺序一致）。
  List<DownloadChapter> lastChapters = const [];
  List<dynamic> _lastEpsRefs = const [];

  /// 从在线章节列表构建 DownloadChapter（供 UI 层调用）。
  ///
  /// 带元素级缓存：displayEps 每次 build 都是新 List，但里面 Ep 实例
  /// 不变时（下载进度 tick 触发的重建）直接复用上次结果，避免
  /// O(N) 的 fromEp + extern Map 拷贝。倒序切换会改变元素顺序，
  /// 自然 miss 并按新顺序重建。
  List<DownloadChapter> adaptEps(List<dynamic> eps) {
    if (_lastEpsRefs.length == eps.length && eps.isNotEmpty) {
      var same = true;
      for (var i = 0; i < eps.length; i++) {
        if (!identical(_lastEpsRefs[i], eps[i])) {
          same = false;
          break;
        }
      }
      if (same) return lastChapters;
    }
    lastChapters = eps.map((e) => _adapter.fromEp(e)).toList();
    _lastEpsRefs = List<dynamic>.from(eps, growable: false);
    return lastChapters;
  }

  void dispose() {
    unawaited(_recordSubscription?.cancel());
    unawaited(_taskSubscription?.cancel());
    unawaited(_serverTaskSubscription?.cancel());
    unawaited(selectionCubit.close());
    unawaited(statusCubit.close());
  }
}
