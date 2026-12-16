import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/main.dart';
import 'package:zephyr/object_box/model.dart';
import 'package:zephyr/page/bookshelf/service/comic_folder_service.dart';
import 'package:zephyr/page/bookshelf/service/comic_link_service.dart';
import 'package:zephyr/page/bookshelf/widgets/folder_target_picker.dart';
import 'package:zephyr/page/comic_info/cubit/episode_download_status_cubit.dart';
import 'package:zephyr/page/comic_info/method/chapter_group.dart';
import 'package:zephyr/page/download/models/download_chapter.dart';
import 'package:zephyr/service/download/download_battery_hint.dart';
import 'package:zephyr/service/download/download_service_manager.dart';
import 'package:zephyr/service/download/models/download_task_json.dart';
import 'package:zephyr/ui/components/calm_scroll.dart';
import 'package:venire_design_system/venire_design_system.dart';
import 'package:zephyr/widgets/toast.dart';

/// 从未完成任务表构建「章节 key -> 任务快照」。
///
/// 详情页与书架快捷下载共用同一套映射，保证两处状态角标一致：
/// 只保留同插件同漫画的未完成任务，同 key 只取第一条。
Map<String, ChapterTaskSnap> buildChapterTaskSnaps(
  Iterable<DownloadTask> tasks, {
  required String from,
  required String comicId,
}) {
  final snaps = <String, ChapterTaskSnap>{};
  for (final task in tasks) {
    if (task.isCompleted) continue;
    if (task.comicId.trim() != comicId.trim()) continue;
    DownloadTaskJson? payload;
    try {
      payload = task.taskInfo;
    } catch (_) {
      continue;
    }
    if (payload == null || payload.from.trim() != from.trim()) continue;
    final key = payload.chapterKey;
    if (key.isEmpty || snaps.containsKey(key)) continue;
    double? progress;
    if (payload.totalImages > 0) {
      progress =
          (payload.completedImages.clamp(0, payload.totalImages) /
                  payload.totalImages)
              .clamp(0.0, 1.0)
              .toDouble();
    }
    snaps[key] = ChapterTaskSnap(
      isDownloading: task.isDownloading,
      isFailed: payload.stateCode == 'failed',
      progress: progress,
    );
  }
  return snaps;
}

/// 目标文件夹选择结果。
///
/// 三种状态必须区分开：服务器模式不需要询问文件夹（既不是取消也不是用户
/// 选了根目录），否则调用方要么误弹目录，要么把「服务器下载」当成取消。
class DownloadTargetSelection {
  const DownloadTargetSelection({this.path, this.cancelled = false});

  /// 未询问（服务器模式下载，目录由服务端决定）。
  const DownloadTargetSelection.unspecified() : path = null, cancelled = false;

  /// 用户取消。
  const DownloadTargetSelection.cancelled() : path = null, cancelled = true;

  /// 用户选择的路径（[kComicFolderRootPath] 表示下载书架根目录）。
  final String? path;

  final bool cancelled;

  /// 是否需要把目标路径写进任务 payload。
  bool get hasPath => path != null;

  /// 直接写进 `DownloadTaskJson.targetFolderPaths` 的列表。
  ///
  /// 空列表表示「未指定」，与旧任务完全一致；根目录是 `['']`。
  List<String> get taskFolderPaths =>
      path == null ? const <String>[] : <String>[path!];
}

/// 构造单章节下载任务（封面元数据与目标文件夹一并带上）。
DownloadTaskJson buildChapterDownloadTask({
  required String from,
  required String comicId,
  required String comicName,
  required DownloadChapter chapter,
  String coverUrl = '',
  String coverPath = '',
  List<String> targetFolderPaths = const <String>[],
}) {
  return DownloadTaskJson(
    from: from,
    comicId: comicId,
    comicName: comicName,
    chapterRef: DownloadChapterTaskRef(
      chapterId: chapter.id,
      requestId: chapter.effectiveRequestId,
      storageChapterId: chapter.effectiveStorageId,
      logicalKey: chapter.id,
      title: chapter.displayName,
      groupTitle: chapter.groupTitle,
      order: chapter.order,
      extern: Map<String, dynamic>.from(chapter.extern),
    ),
    targetFolderPaths: List<String>.from(targetFolderPaths),
    coverUrl: coverUrl,
    coverPath: coverPath,
  );
}

/// 选择下载目标文件夹：只在本地下载模式下询问。
///
/// 记忆规则与书架下载页一致（`rememberDownloadSort ? downloadSort : 'dd'`）；
/// 已经下载过的漫画默认选中它当前所在的文件夹，否则默认勾选根目录。
Future<DownloadTargetSelection> showDownloadTargetFolderPicker(
  BuildContext context, {
  required String from,
  required String comicId,
}) async {
  if (DownloadServiceManager.instance.mode != DownloadTargetMode.local) {
    return const DownloadTargetSelection.unspecified();
  }
  if (!context.mounted) return const DownloadTargetSelection.cancelled();

  final setting = globalSetting.bookshelfSetting;
  final rememberedSort = setting.rememberDownloadSort
      ? setting.downloadSort
      : 'dd';
  final sortAscending = rememberedSort == 'da';

  // 已下载过的漫画默认选它当前所在的文件夹，否则默认勾选根目录。
  var initialPath = kComicFolderRootPath;
  try {
    initialPath =
        await ComicLinkService.firstActivePath(
          buildDownloadTaskKey(from, comicId),
          ComicFolderType.download,
        ) ??
        kComicFolderRootPath;
  } catch (e, st) {
    logger.w(e, stackTrace: st);
  }
  final initialSelected = <String>{initialPath};
  if (!context.mounted) return const DownloadTargetSelection.cancelled();

  final picked = await showFolderTargetPicker(
    context,
    type: ComicFolderType.download,
    multiSelect: false,
    rootEnabled: true,
    allowCreateFolder: true,
    initialSelectedPaths: initialSelected,
    title: t.download.selectTargetFolder,
    sortAscending: sortAscending,
  );
  if (picked == null) return const DownloadTargetSelection.cancelled();
  return DownloadTargetSelection(
    path: picked.isEmpty ? kComicFolderRootPath : picked.first,
  );
}

/// 「选章节 -> 选目标文件夹 -> 入队」的完整下载流程。
///
/// 返回 true 表示任务已提交；false 表示用户取消或提交失败。
Future<bool> runComicChapterDownloadFlow(
  BuildContext context, {
  required String from,
  required String comicId,
  required String comicName,
  required List<DownloadChapter> chapters,
  required EpisodeDownloadStatusState status,
  EpisodeDownloadStatusCubit? statusCubit,
  String coverUrl = '',
  String coverPath = '',
  bool descending = false,
}) async {
  if (chapters.isEmpty) {
    showInfoToast(t.download.noDownloadableChapters);
    return false;
  }
  await maybeShowDownloadBatteryHint(context);
  if (!context.mounted) return false;
  final selected = await showChapterDownloadPicker(
    context,
    chapters: chapters,
    status: status,
    statusCubit: statusCubit,
    comicName: comicName,
    descending: descending,
  );
  if (selected == null || selected.isEmpty) return false;
  if (!context.mounted) return false;

  final target = await showDownloadTargetFolderPicker(
    context,
    from: from,
    comicId: comicId,
  );
  if (target.cancelled) return false;

  final tasks = <DownloadTaskJson>[
    for (final chapter in selected)
      buildChapterDownloadTask(
        from: from,
        comicId: comicId,
        comicName: comicName,
        chapter: chapter,
        coverUrl: coverUrl,
        coverPath: coverPath,
        targetFolderPaths: target.taskFolderPaths,
      ),
  ];
  try {
    await startDownloadTasks(tasks);
    if (context.mounted) {
      showInfoToast(t.download.taskQueued(count: tasks.length));
    }
    return true;
  } catch (e, st) {
    logger.e('批量下载启动失败', error: e, stackTrace: st);
    if (context.mounted) showErrorToast(e.toString());
    return false;
  }
}

/// 章节多选下载面板：返回选中的章节（保持传入的正序），取消返回 null。
Future<List<DownloadChapter>?> showChapterDownloadPicker(
  BuildContext context, {
  required List<DownloadChapter> chapters,
  required EpisodeDownloadStatusState status,
  EpisodeDownloadStatusCubit? statusCubit,
  String comicName = '',
  bool descending = false,
  List<String> initiallySelectedIds = const <String>[],
}) {
  final isBottomSheet = MediaQuery.sizeOf(context).width < 600;
  return showCalmDialog<List<DownloadChapter>>(
    context,
    title: t.download.downloadChapters,
    icon: Icons.download_rounded,
    maxWidth: 680,
    bodyBuilder: (ctx) {
      final maxHeight =
          MediaQuery.sizeOf(ctx).height * (isBottomSheet ? 0.86 : 0.80);
      return ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: statusCubit == null
            ? _ChapterDownloadPicker(
                chapters: chapters,
                status: status,
                comicName: comicName,
                initiallyDescending: descending,
                initiallySelectedIds: initiallySelectedIds,
                isBottomSheet: isBottomSheet,
              )
            : BlocBuilder<
                EpisodeDownloadStatusCubit,
                EpisodeDownloadStatusState
              >(
                bloc: statusCubit,
                builder: (_, liveStatus) => _ChapterDownloadPicker(
                  chapters: chapters,
                  status: liveStatus,
                  comicName: comicName,
                  initiallyDescending: descending,
                  initiallySelectedIds: initiallySelectedIds,
                  isBottomSheet: isBottomSheet,
                ),
              ),
      );
    },
    actionsBuilder: (_) => const [],
  );
}

class _ChapterDownloadPicker extends StatefulWidget {
  const _ChapterDownloadPicker({
    required this.chapters,
    required this.status,
    required this.comicName,
    required this.initiallyDescending,
    required this.initiallySelectedIds,
    required this.isBottomSheet,
  });

  final List<DownloadChapter> chapters;
  final EpisodeDownloadStatusState status;
  final String comicName;
  final bool initiallyDescending;
  final List<String> initiallySelectedIds;
  final bool isBottomSheet;

  @override
  State<_ChapterDownloadPicker> createState() => _ChapterDownloadPickerState();
}

class _ChapterDownloadPickerState extends State<_ChapterDownloadPicker> {
  late bool _descending = widget.initiallyDescending;
  late final Set<String> _selected = <String>{
    for (final chapter in widget.chapters)
      if (widget.initiallySelectedIds.contains(chapter.id) &&
          _selectable(chapter))
        chapter.id,
  };

  @override
  void didUpdateWidget(covariant _ChapterDownloadPicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 后台下载完成/入队时剔除已不可选章节，避免计数与可下载集合不一致。
    if (!identical(oldWidget.status, widget.status)) {
      _selected.removeWhere((id) {
        for (final chapter in widget.chapters) {
          if (chapter.id == id) return !_selectable(chapter);
        }
        return true;
      });
    }
  }

  /// 可下载章节：未下载且不在队列里（失败的可重试）。
  bool _selectable(DownloadChapter chapter) {
    final status = widget.status.statusOf(chapter);
    return status == ChapterDownloadStatus.notDownloaded ||
        status == ChapterDownloadStatus.failed;
  }

  List<DownloadChapter> get _ordered {
    if (!_descending) return widget.chapters;
    return widget.chapters.reversed.toList(growable: false);
  }

  List<DownloadChapter> get _downloadable =>
      widget.chapters.where(_selectable).toList(growable: false);

  int get _downloadedCount => widget.chapters
      .where(
        (chapter) =>
            widget.status.statusOf(chapter) == ChapterDownloadStatus.downloaded,
      )
      .length;

  bool get _allDownloadableSelected {
    final downloadable = _downloadable;
    if (downloadable.isEmpty) return false;
    return downloadable.every((chapter) => _selected.contains(chapter.id));
  }

  void _toggle(DownloadChapter chapter) {
    if (!_selectable(chapter)) return;
    setState(() {
      if (_selected.contains(chapter.id)) {
        _selected.remove(chapter.id);
      } else {
        _selected.add(chapter.id);
      }
    });
  }

  /// 全选只选可下载章节，绝不把已下载 / 下载中 / 排队中拖进队列。
  void _toggleSelectAll() {
    if (_allDownloadableSelected) {
      setState(_selected.clear);
      return;
    }
    setState(() {
      _selected
        ..clear()
        ..addAll(_downloadable.map((chapter) => chapter.id));
    });
  }

  void _toggleGroup(List<DownloadChapter> group) {
    final selectable = group.where(_selectable).toList(growable: false);
    if (selectable.isEmpty) return;
    final allSelected = selectable.every(
      (chapter) => _selected.contains(chapter.id),
    );
    setState(() {
      for (final chapter in selectable) {
        if (allSelected) {
          _selected.remove(chapter.id);
        } else {
          _selected.add(chapter.id);
        }
      }
    });
  }

  void _confirm() {
    // 始终按正序返回，避免用户在倒序视图下全选后从最后一话倒着下载。
    final selected = [
      for (final chapter in widget.chapters)
        if (_selected.contains(chapter.id) && _selectable(chapter)) chapter,
    ];
    Navigator.of(context).pop(selected);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.calm;
    final radius = widget.isBottomSheet
        ? const BorderRadius.vertical(top: Radius.circular(24))
        : BorderRadius.circular(20);
    return Container(
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: radius,
        boxShadow: c.shadowMd,
      ),
      foregroundDecoration: BoxDecoration(
        borderRadius: radius,
        border: Border.all(color: c.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.isBottomSheet) _buildDragHandle(c),
          _buildHeader(context),
          CalmDivider(),
          _buildToolbar(context),
          Flexible(child: _buildChapterList(context)),
          CalmDivider(),
          _buildBottomBar(context),
          if (widget.isBottomSheet)
            SizedBox(height: MediaQuery.paddingOf(context).bottom),
        ],
      ),
    );
  }

  Widget _buildDragHandle(CalmColors c) {
    return Center(
      child: Container(
        margin: const EdgeInsets.only(top: 10),
        width: 36,
        height: 4,
        decoration: BoxDecoration(
          color: c.borderStrong,
          borderRadius: BorderRadius.circular(999),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    final c = context.calm;
    final m = context.calmMetrics;
    final subtitle = widget.comicName.trim();
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 14, 12, 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  t.download.downloadChapters,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textHeightBehavior: kCalmTextHeightBehavior,
                  strutStyle: calmStrut(m.sectionTitle),
                  style: TextStyle(
                    fontSize: m.sectionTitle,
                    fontWeight: FontWeight.w600,
                    color: c.text,
                    height: 1.25,
                    leadingDistribution: TextLeadingDistribution.even,
                  ),
                ),
                if (subtitle.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textHeightBehavior: kCalmTextHeightBehavior,
                    strutStyle: calmStrut(m.caption),
                    style: TextStyle(
                      fontSize: m.caption,
                      color: c.text3,
                      height: 1.3,
                      leadingDistribution: TextLeadingDistribution.even,
                    ),
                  ),
                ],
              ],
            ),
          ),
          CalmIconButton(
            icon: Icons.close_rounded,
            tooltip: t.common.cancel,
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
    );
  }

  Widget _buildToolbar(BuildContext context) {
    final c = context.calm;
    final m = context.calmMetrics;
    final downloadableCount = _downloadable.length;
    final allSelected = _allDownloadableSelected;
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 8, 12, 8),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          _CountPill(
            label: t.download.downloadedProgress(
              done: _downloadedCount,
              total: widget.chapters.length,
            ),
            tone: _downloadedCount >= widget.chapters.length
                ? CalmBadgeTone.success
                : CalmBadgeTone.neutral,
          ),
          _CountPill(
            label: t.download.selectedChapters(count: _selected.length),
            tone: _selected.isEmpty
                ? CalmBadgeTone.neutral
                : CalmBadgeTone.tonal,
          ),
          if (downloadableCount == 0)
            Text(
              t.download.allDownloaded,
              textHeightBehavior: kCalmTextHeightBehavior,
              strutStyle: calmStrut(m.caption),
              style: TextStyle(
                fontSize: m.caption,
                color: c.success,
                height: 1.3,
                leadingDistribution: TextLeadingDistribution.even,
              ),
            )
          else
            CalmButton(
              label: allSelected ? t.bookshelf.deselectAll : t.common.selectAll,
              icon: allSelected
                  ? Icons.deselect_rounded
                  : Icons.select_all_rounded,
              variant: CalmButtonVariant.ghost,
              size: CalmButtonSize.xs,
              onPressed: _toggleSelectAll,
            ),
          CalmButton(
            label: _descending
                ? t.download.orderDescending
                : t.download.orderAscending,
            icon: _descending
                ? Icons.arrow_downward_rounded
                : Icons.arrow_upward_rounded,
            variant: CalmButtonVariant.ghost,
            size: CalmButtonSize.xs,
            onPressed: () => setState(() => _descending = !_descending),
          ),
        ],
      ),
    );
  }

  Widget _buildChapterList(BuildContext context) {
    final ordered = _ordered;
    if (ordered.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: CalmEmptyState(
          icon: Icons.list_alt_rounded,
          title: t.download.noDownloadableChapters,
        ),
      );
    }
    // 窄屏单列、宽屏双列：双列用「每行两个章节」的扁平列表实现，
    // 这样分组标题可以整行插入，不受 GridView 行高约束。
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 520 ? 2 : 1;
        final entries = _buildEntries(ordered, columns);
        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(14, 4, 14, 12),
          itemCount: entries.length,
          itemBuilder: (context, index) => entries[index],
        ).withWindowsWheel();
      },
    );
  }

  List<Widget> _buildEntries(List<DownloadChapter> ordered, int columns) {
    final entries = <Widget>[];
    final groups = groupIndicesByTitle(
      ordered.length,
      (index) =>
          resolveChapterGroupTitle(groupTitle: ordered[index].groupTitle),
    );
    final grouped = groups.length > 1;
    for (final group in groups) {
      if (grouped) {
        final groupChapters = [for (final index in group.items) ordered[index]];
        final selectableInGroup = groupChapters
            .where(_selectable)
            .toList(growable: false);
        final allGroupSelected =
            selectableInGroup.isNotEmpty &&
            selectableInGroup.every((c) => _selected.contains(c.id));
        entries.add(
          _GroupHeader(
            title: chapterGroupDisplayTitle(
              group.title,
              t.comicInfo.untitledGroup,
            ),
            count: group.items.length,
            allSelected: allGroupSelected,
            hasSelectable: selectableInGroup.isNotEmpty,
            onToggle: () => _toggleGroup(groupChapters),
          ),
        );
      }
      for (var i = 0; i < group.items.length; i += columns) {
        final end = i + columns > group.items.length
            ? group.items.length
            : i + columns;
        final rowIndices = group.items.sublist(i, end);
        entries.add(
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Row(
              children: [
                for (var column = 0; column < columns; column++) ...[
                  if (column > 0) const SizedBox(width: 8),
                  Expanded(
                    child: column < rowIndices.length
                        ? _ChapterTile(
                            chapter: ordered[rowIndices[column]],
                            status: widget.status.statusOf(
                              ordered[rowIndices[column]],
                            ),
                            selected: _selected.contains(
                              ordered[rowIndices[column]].id,
                            ),
                            onTap: () => _toggle(ordered[rowIndices[column]]),
                          )
                        : const SizedBox.shrink(),
                  ),
                ],
              ],
            ),
          ),
        );
      }
    }
    return entries;
  }

  Widget _buildBottomBar(BuildContext context) {
    final c = context.calm;
    final m = context.calmMetrics;
    final count = _selected.length;
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 10, 12, 10),
      child: Row(
        children: [
          Expanded(
            child: Text(
              t.download.selectedChapters(count: count),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textHeightBehavior: kCalmTextHeightBehavior,
              strutStyle: calmStrut(m.bodyCompact),
              style: TextStyle(
                fontSize: m.bodyCompact,
                fontWeight: FontWeight.w600,
                color: count == 0 ? c.text3 : c.accent,
                height: 1.2,
                leadingDistribution: TextLeadingDistribution.even,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          const SizedBox(width: 8),
          CalmButton(
            label: t.common.cancel,
            variant: CalmButtonVariant.ghost,
            size: CalmButtonSize.sm,
            onPressed: () => Navigator.of(context).pop(),
          ),
          const SizedBox(width: 8),
          CalmButton(
            label: t.download.nextWithCount(count: count),
            icon: Icons.arrow_forward_rounded,
            variant: CalmButtonVariant.primary,
            size: CalmButtonSize.sm,
            onPressed: count == 0 ? null : _confirm,
          ),
        ],
      ),
    );
  }
}

class _CountPill extends StatelessWidget {
  const _CountPill({required this.label, required this.tone});

  final String label;
  final CalmBadgeTone tone;

  @override
  Widget build(BuildContext context) {
    return CalmBadge(label: label, tone: tone);
  }
}

class _GroupHeader extends StatelessWidget {
  const _GroupHeader({
    required this.title,
    required this.count,
    required this.allSelected,
    required this.hasSelectable,
    required this.onToggle,
  });

  final String title;
  final int count;
  final bool allSelected;
  final bool hasSelectable;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final c = context.calm;
    final m = context.calmMetrics;
    return Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 2),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textHeightBehavior: kCalmTextHeightBehavior,
              strutStyle: calmStrut(m.label),
              style: TextStyle(
                fontSize: m.label,
                fontWeight: FontWeight.w600,
                color: c.text2,
                height: 1.2,
                leadingDistribution: TextLeadingDistribution.even,
              ),
            ),
          ),
          CalmBadge(
            label: t.download.groupChapterCount(count: count),
            tone: CalmBadgeTone.neutral,
          ),
          const SizedBox(width: 4),
          CalmIconButton(
            icon: allSelected
                ? Icons.deselect_rounded
                : Icons.select_all_rounded,
            tooltip: allSelected
                ? t.download.deselectGroup
                : t.download.selectGroup,
            size: m.isMobile ? 30 : 26,
            iconSize: m.isMobile ? 16 : 14,
            onPressed: hasSelectable ? onToggle : null,
          ),
        ],
      ),
    );
  }
}

class _ChapterTile extends StatelessWidget {
  const _ChapterTile({
    required this.chapter,
    required this.status,
    required this.selected,
    required this.onTap,
  });

  final DownloadChapter chapter;
  final ChapterDownloadStatus status;
  final bool selected;
  final VoidCallback onTap;

  bool get _selectable =>
      status == ChapterDownloadStatus.notDownloaded ||
      status == ChapterDownloadStatus.failed;

  @override
  Widget build(BuildContext context) {
    final c = context.calm;
    final m = context.calmMetrics;
    final downloaded = status == ChapterDownloadStatus.downloaded;
    final busy =
        status == ChapterDownloadStatus.downloading ||
        status == ChapterDownloadStatus.queued;
    final failed = status == ChapterDownloadStatus.failed;
    final dimmed = downloaded || busy;

    final background = downloaded
        ? c.surface2
        : selected
        ? c.accentSoft
        : c.accentSoft.withValues(alpha: 0);
    final borderColor = selected
        ? c.accentBorder
        : (dimmed ? c.border.withValues(alpha: 0) : c.border);
    final titleColor = downloaded
        ? c.text3
        : busy
        ? c.text3
        : c.text;

    final badge = switch (status) {
      ChapterDownloadStatus.downloaded => CalmBadge(
        label: t.download.chapterDownloaded,
        tone: CalmBadgeTone.neutral,
        icon: Icons.check_circle_rounded,
      ),
      ChapterDownloadStatus.downloading => CalmBadge(
        label: t.download.chapterDownloading,
        tone: CalmBadgeTone.tonal,
      ),
      ChapterDownloadStatus.queued => CalmBadge(
        label: t.download.chapterQueued,
        tone: CalmBadgeTone.neutral,
      ),
      ChapterDownloadStatus.failed => CalmBadge(
        label: t.download.chapterFailed,
        tone: CalmBadgeTone.danger,
      ),
      ChapterDownloadStatus.notDownloaded => null,
    };

    return MouseRegion(
      cursor: _selectable ? SystemMouseCursors.click : SystemMouseCursors.basic,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _selectable ? onTap : null,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: borderColor),
          ),
          child: Row(
            children: [
              if (_selectable)
                CalmCheckbox(
                  value: selected,
                  onChanged: (_) => onTap(),
                  size: m.isMobile ? null : 18.0,
                )
              else
                Icon(
                  downloaded
                      ? Icons.check_circle_rounded
                      : Icons.hourglass_top_rounded,
                  size: m.isMobile ? 18 : 16,
                  color: downloaded ? c.success : c.text3,
                ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  chapter.displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textHeightBehavior: kCalmTextHeightBehavior,
                  strutStyle: calmStrut(m.bodyCompact),
                  style: TextStyle(
                    fontSize: m.bodyCompact,
                    fontWeight: failed ? FontWeight.w500 : FontWeight.w400,
                    color: failed ? c.danger : titleColor,
                    height: 1.25,
                    leadingDistribution: TextLeadingDistribution.even,
                  ),
                ),
              ),
              if (badge != null) ...[const SizedBox(width: 6), badge],
            ],
          ),
        ),
      ),
    );
  }
}
