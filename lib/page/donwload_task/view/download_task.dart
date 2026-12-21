import 'dart:async';

import 'package:auto_route/annotations.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' hide Page;
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/main.dart';
import 'package:zephyr/object_box/model.dart';
import 'package:zephyr/page/search/widget/searchable_list_scaffold.dart';
import 'package:zephyr/provider/global_setting_provider.dart';
import 'package:zephyr/page/donwload_task/bloc/dowload_task_bloc.dart';
import 'package:zephyr/page/donwload_task/models/download_task_group.dart';
import 'package:zephyr/service/download/download_queue_manager.dart';
import 'package:zephyr/service/download/download_task_progress.dart';
import 'package:zephyr/type/enum.dart';
import 'package:zephyr/ui/ui.dart';
import 'package:zephyr/widgets/comic_simplify_entry/cover.dart';
import 'package:zephyr/widgets/toast.dart';

@RoutePage()
class DownloadTaskPage extends StatelessWidget {
  const DownloadTaskPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => DowloadTaskBloc()..add(DowloadTaskEvent.started()),
      child: const _DownloadTaskView(),
    );
  }
}

enum _TaskSort {
  oldest(Icons.arrow_upward_rounded),
  newest(Icons.arrow_downward_rounded),
  title(Icons.sort_by_alpha_rounded);

  const _TaskSort(this.icon);
  final IconData icon;
}

// 本地取消流程会临时置位 isCompleted，服务端失败、取消也会结束任务。
bool _isCompleted(DownloadTask task) {
  final payload = readTaskPayload(task);
  return task.isCompleted &&
      payload?.stateCode == 'completed' &&
      payload?.phaseCode != 'cancelled';
}

bool _isCancelled(DownloadTask task) {
  final payload = readTaskPayload(task);
  return payload?.phaseCode == 'cancelled';
}

class _DownloadTaskView extends ConsumerStatefulWidget {
  const _DownloadTaskView();

  @override
  ConsumerState<_DownloadTaskView> createState() => _DownloadTaskViewState();
}

class _DownloadTaskViewState extends ConsumerState<_DownloadTaskView> {
  _TaskSort _queueSort = _TaskSort.oldest;
  _TaskSort _historySort = _TaskSort.newest;
  int _tab = 0;

  StreamSubscription<List<DownloadTask>>? _completedSubscription;
  List<DownloadTask> _localCompleted = const <DownloadTask>[];
  bool _completedLoaded = false;
  bool _completedHasError = false;

  @override
  void initState() {
    super.initState();
    _completedSubscription = database.downloadTasks.watchCompleted().listen(
      (tasks) {
        if (!mounted) return;
        setState(() {
          _localCompleted = tasks.where(_isCompleted).toList();
          _completedLoaded = true;
          _completedHasError = false;
        });
      },
      onError: (_) {
        if (!mounted) return;
        setState(() {
          _completedLoaded = true;
          _completedHasError = true;
        });
      },
    );
  }

  @override
  void dispose() {
    _completedSubscription?.cancel();
    super.dispose();
  }

  Future<void> _confirmCancelAll(
    BuildContext context, {
    required int count,
  }) async {
    final bloc = context.read<DowloadTaskBloc>();
    final confirmed = await showCalmDialog<bool>(
      context,
      title: t.download.cancelAll,
      icon: Icons.cancel_outlined,
      tone: CalmTone.danger,
      bodyBuilder: (dialogContext) => Text(
        t.download.cancelAllConfirm(count: count),
        style: TextStyle(
          fontSize: dialogContext.calmMetrics.body,
          color: dialogContext.calm.text2,
          height: 1.5,
        ),
      ),
      actionsBuilder: (dialogContext) => [
        CalmButton(
          label: t.common.cancel,
          variant: CalmButtonVariant.ghost,
          onPressed: () => Navigator.of(dialogContext).pop(false),
        ),
        CalmButton(
          label: t.common.ok,
          variant: CalmButtonVariant.danger,
          onPressed: () => Navigator.of(dialogContext).pop(true),
        ),
      ],
    );
    if (confirmed == true) {
      bloc.add(const DowloadTaskEvent.cancelAll());
      showInfoToast(t.download.tasksCancelled);
    }
  }

  Future<void> _confirmClearCompleted(BuildContext context) async {
    final bloc = context.read<DowloadTaskBloc>();
    final confirmed = await showCalmDialog<bool>(
      context,
      title: t.download.clearCompleted,
      icon: Icons.delete_sweep_outlined,
      tone: CalmTone.danger,
      bodyBuilder: (dialogContext) => Text(
        t.download.clearCompletedConfirm,
        style: TextStyle(
          fontSize: dialogContext.calmMetrics.body,
          color: dialogContext.calm.text2,
          height: 1.5,
        ),
      ),
      actionsBuilder: (dialogContext) => [
        CalmButton(
          label: t.common.cancel,
          variant: CalmButtonVariant.ghost,
          onPressed: () => Navigator.of(dialogContext).pop(false),
        ),
        CalmButton(
          label: t.common.delete,
          variant: CalmButtonVariant.danger,
          onPressed: () => Navigator.of(dialogContext).pop(true),
        ),
      ],
    );
    if (confirmed == true) {
      bloc.add(const DowloadTaskEvent.clearCompleted());
      showInfoToast(t.download.completedCleared);
    }
  }

  @override
  Widget build(BuildContext context) {
    return _buildScaffold(
      context,
      keepDownloadHistory: ref.watch(
        globalSettingNotifierProvider.select(
          (state) => state.keepDownloadHistory,
        ),
      ),
    );
  }

  Widget _buildScaffold(
    BuildContext context, {
    required bool keepDownloadHistory,
  }) {
    final labels = {
      _TaskSort.oldest: t.searchBookmark.sortOldest,
      _TaskSort.newest: t.searchBookmark.sortNewest,
      _TaskSort.title: t.download.sortComicName,
    };

    return BlocBuilder<DowloadTaskBloc, DowloadTaskState>(
      builder: (context, state) {
        final queueTasks = state.when(
          initial: () => const <DownloadTask>[],
          loaded: (tasks, _) => tasks
              .where((task) => !_isCompleted(task) && !_isCancelled(task))
              .toList(),
        );
        final serverCompleted = state.when(
          initial: () => const <DownloadTask>[],
          loaded: (tasks, _) => tasks.where(_isCompleted).toList(),
        );
        final hasCompleted =
            _localCompleted.isNotEmpty || serverCompleted.isNotEmpty;

        return SearchableListScaffold(
          title: t.download.title,
          maxContentWidth: 768,
          actions: [
            if (_tab == 0)
              CalmIconButton(
                icon: Icons.cancel_outlined,
                tooltip: t.download.cancelAll,
                onPressed: queueTasks.isNotEmpty
                    ? () => _confirmCancelAll(context, count: queueTasks.length)
                    : null,
              ),
            if (_tab == 1)
              CalmIconButton(
                icon: Icons.delete_sweep_outlined,
                tooltip: t.download.clearCompleted,
                onPressed: hasCompleted
                    ? () => _confirmClearCompleted(context)
                    : null,
              ),
          ],
          builder: (context, query) => CalmControlledTabs(
            length: 2,
            index: _tab,
            builder: (context, controller) => Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
                  child: SizedBox(
                    width: double.infinity,
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        CalmSegmentedTabBar<int>(
                          controller: controller,
                          options: [
                            (
                              value: 0,
                              label: t.download.queue,
                              icon: Icons.download_rounded,
                            ),
                            (
                              value: 1,
                              label: t.download.completed,
                              icon: Icons.history_rounded,
                            ),
                          ],
                          onChanged: (index) => setState(() => _tab = index),
                        ),
                        CalmSortMenu<_TaskSort>(
                          label: labels[_tab == 0 ? _queueSort : _historySort]!,
                          entries: [
                            for (final sort in _TaskSort.values)
                              CalmPopupMenuEntry.item(
                                value: sort,
                                label: labels[sort]!,
                                icon: sort.icon,
                              ),
                          ],
                          onSelected: (sort) => setState(() {
                            if (_tab == 0) {
                              _queueSort = sort;
                            } else {
                              _historySort = sort;
                            }
                          }),
                        ),
                      ],
                    ),
                  ),
                ),
                Expanded(
                  child: state.when(
                    initial: () => const Center(child: CalmLoading()),
                    loaded: (tasks, _) => TabBarView(
                      controller: controller,
                      physics: const NeverScrollableScrollPhysics(),
                      children: [
                        _TaskList(
                          key: const ValueKey('download-queue-tab'),
                          tasks: tasks
                              .where(
                                (task) =>
                                    !_isCompleted(task) && !_isCancelled(task),
                              )
                              .toList(),
                          sort: _queueSort,
                          query: query,
                        ),
                        _CompletedTab(
                          key: const ValueKey('download-completed-tab'),
                          loaded: _completedLoaded,
                          hasError: _completedHasError,
                          tasks: <DownloadTask>[
                            ..._localCompleted,
                            ...serverCompleted,
                          ],
                          sort: _historySort,
                          query: query,
                          keepDownloadHistory: keepDownloadHistory,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// 已完成标签页：顶部「保留下载历史」快捷开关 + 已完成任务列表。
class _CompletedTab extends StatefulWidget {
  const _CompletedTab({
    super.key,
    required this.loaded,
    required this.hasError,
    required this.tasks,
    required this.sort,
    required this.query,
    required this.keepDownloadHistory,
  });

  final bool loaded;
  final bool hasError;
  final List<DownloadTask> tasks;
  final _TaskSort sort;
  final String query;
  final bool keepDownloadHistory;

  @override
  State<_CompletedTab> createState() => _CompletedTabState();
}

class _CompletedTabState extends State<_CompletedTab>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Column(
      children: [
        _KeepHistoryToggleBar(enabled: widget.keepDownloadHistory),
        Expanded(
          child: widget.hasError
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 420),
                      child: CalmEmptyState(
                        icon: Icons.error_outline_rounded,
                        title: t.common.loadingFailed,
                      ),
                    ),
                  ),
                )
              : !widget.loaded
              ? const Center(child: CalmLoading())
              : _TaskList(
                  tasks: widget.tasks,
                  sort: widget.sort,
                  query: widget.query,
                  history: true,
                  keepDownloadHistory: widget.keepDownloadHistory,
                ),
        ),
      ],
    );
  }
}

/// 「保留下载历史」快捷开关条，与设置页共享同一项配置。
class _KeepHistoryToggleBar extends ConsumerWidget {
  const _KeepHistoryToggleBar({required this.enabled});

  final bool enabled;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.calm;
    final m = context.calmMetrics;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      child: CalmCard(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          children: [
            Icon(
              Icons.history_rounded,
              size: m.isMobile ? 18 : 16,
              color: enabled ? c.accent : c.text3,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                t.settings.keepDownloadHistory,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textHeightBehavior: kCalmTextHeightBehavior,
                strutStyle: calmStrut(m.bodyCompact),
                style: TextStyle(
                  fontSize: m.bodyCompact,
                  fontWeight: FontWeight.w500,
                  color: c.text,
                  height: 1.25,
                  leadingDistribution: TextLeadingDistribution.even,
                ),
              ),
            ),
            const SizedBox(width: 8),
            CalmSwitch(
              value: enabled,
              onChanged: (value) {
                ref
                    .read(globalSettingNotifierProvider.notifier)
                    .updateState(
                      (current) => current.copyWith(keepDownloadHistory: value),
                    );
                if (!value) {
                  unawaited(
                    DownloadQueueManager.instance.clearCompletedTasks(),
                  );
                }
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _TaskList extends StatefulWidget {
  const _TaskList({
    super.key,
    required this.tasks,
    required this.sort,
    required this.query,
    this.history = false,
    this.keepDownloadHistory = true,
  });

  final List<DownloadTask> tasks;
  final _TaskSort sort;
  final String query;
  final bool history;
  final bool keepDownloadHistory;

  @override
  State<_TaskList> createState() => _TaskListState();
}

class _TaskListState extends State<_TaskList>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  /// 展开状态按 groupKey 存，与任务列表刷新解耦：进度 tick 重建卡片时
  /// 用户展开过的组不会被收起。
  final Map<String, bool> _expanded = <String, bool>{};

  bool _isExpanded(String groupKey, {required bool fallback}) =>
      _expanded[groupKey] ?? fallback;

  void _toggle(String groupKey, {required bool fallback}) {
    setState(() {
      _expanded[groupKey] = !_isExpanded(groupKey, fallback: fallback);
    });
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final query = widget.query;
    final filtered = query.isEmpty
        ? widget.tasks
        : widget.tasks
              .where(
                (task) =>
                    task.comicName.toLowerCase().contains(query) ||
                    (readTaskPayload(task)?.chapterRef.title
                            .toLowerCase()
                            .contains(query) ??
                        false),
              )
              .toList();
    final sort = widget.sort;
    final visible = filtered.toList()
      ..sort((a, b) {
        if (a.isDownloading != b.isDownloading) {
          return a.isDownloading ? -1 : 1;
        }
        if (sort == _TaskSort.title) {
          final byTitle = a.comicName.toLowerCase().compareTo(
            b.comicName.toLowerCase(),
          );
          if (byTitle != 0) return byTitle;
        }
        // 本地任务 ID 自增为正，服务端合成 ID 递减为负。
        if (a.id.isNegative != b.id.isNegative) return a.id.isNegative ? 1 : -1;
        final order = a.id.abs().compareTo(b.id.abs());
        return sort == _TaskSort.newest ? -order : order;
      });

    if (visible.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: CalmEmptyState(
              icon: query.isEmpty
                  ? (widget.history
                        ? Icons.history_rounded
                        : Icons.download_outlined)
                  : Icons.search_off_rounded,
              title: query.isEmpty
                  ? (widget.history
                        ? t.download.noCompletedTasks
                        : t.download.noTasks)
                  : t.search.noResults,
              subtitle:
                  query.isEmpty && widget.history && !widget.keepDownloadHistory
                  ? t.download.historyDisabledHint
                  : null,
            ),
          ),
        ),
      );
    }

    final groups = groupDownloadTasks(visible);
    return CustomScrollView(
      slivers: [
        if (groups.downloadingGroups.isNotEmpty)
          ..._buildSection(
            context,
            title: t.download.downloading,
            countText: '${groups.downloadingGroups.length}',
            groups: groups.downloadingGroups,
            defaultExpanded: true,
          ),
        if (groups.pendingGroups.isNotEmpty)
          ..._buildSection(
            context,
            title: widget.history
                ? t.download.completed
                : t.download.pending(count: groups.pendingGroups.length),
            countText: widget.history ? '${groups.pendingGroups.length}' : null,
            groups: groups.pendingGroups,
            defaultExpanded: query.isNotEmpty,
            dimHeader: true,
          ),
        const SliverToBoxAdapter(child: SizedBox(height: 24)),
      ],
    ).withWindowsWheel();
  }

  List<Widget> _buildSection(
    BuildContext context, {
    required String title,
    required String? countText,
    required List<DownloadTaskGroup> groups,
    required bool defaultExpanded,
    bool dimHeader = false,
  }) {
    return [
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
          child: CalmSectionHeader(
            title: title,
            countText: countText,
            accentColor: dimHeader ? context.calm.text3 : null,
          ),
        ),
      ),
      SliverList(
        delegate: SliverChildBuilderDelegate((context, index) {
          final group = groups[index];
          return _ComicDownloadGroupCard(
            key: ValueKey(group.groupKey),
            group: group,
            expanded: _isExpanded(group.groupKey, fallback: defaultExpanded),
            onToggle: () => _toggle(group.groupKey, fallback: defaultExpanded),
            history: widget.history,
          );
        }, childCount: groups.length),
      ),
    ];
  }
}

/// 单本漫画的下载分组卡片：头部概览 + 可展开的章节明细。
class _ComicDownloadGroupCard extends StatelessWidget {
  const _ComicDownloadGroupCard({
    super.key,
    required this.group,
    required this.expanded,
    required this.onToggle,
    this.history = false,
  });

  final DownloadTaskGroup group;
  final bool expanded;
  final VoidCallback onToggle;
  final bool history;

  @override
  Widget build(BuildContext context) {
    final c = context.calm;
    final m = context.calmMetrics;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 5, 16, 5),
      child: CalmCard(
        padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 整块头部都可点：手机上比只点右侧箭头好按。
            InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: onToggle,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _GroupCover(group: group),
                  const SizedBox(width: 10),
                  Expanded(child: _buildHeader(context)),
                  const SizedBox(width: 4),
                  if (history)
                    CalmIconButton(
                      icon: Icons.delete_outline_rounded,
                      tooltip: t.download.removeGroupRecords,
                      size: m.isMobile ? 30 : 26,
                      iconSize: m.isMobile ? 16 : 14,
                      onPressed: () {
                        final bloc = context.read<DowloadTaskBloc>();
                        bloc.add(
                          DowloadTaskEvent.tasksDeleted(
                            group.tasks.map((task) => task.id).toList(),
                          ),
                        );
                        showInfoToast(t.download.taskDeleted);
                      },
                    )
                  else
                    CalmIconButton(
                      icon: Icons.close_rounded,
                      tooltip: t.download.cancelGroup,
                      size: m.isMobile ? 30 : 26,
                      iconSize: m.isMobile ? 16 : 14,
                      onPressed: () => _confirmCancelGroup(context),
                    ),
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: AnimatedRotation(
                      turns: expanded ? 0.5 : 0,
                      duration: const Duration(milliseconds: 180),
                      curve: Curves.easeOutCubic,
                      child: Icon(
                        Icons.expand_more_rounded,
                        size: m.isMobile ? 22 : 19,
                        color: c.text3,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            AnimatedSize(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOutCubic,
              alignment: Alignment.topCenter,
              child: expanded
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const SizedBox(height: 8),
                        CalmDivider(),
                        const SizedBox(height: 2),
                        for (final task in group.tasks)
                          _ChapterTaskRow(
                            key: ValueKey('task-${task.id}'),
                            task: task,
                          ),
                      ],
                    )
                  : const SizedBox(width: double.infinity),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    final c = context.calm;
    final m = context.calmMetrics;
    final active = group.activeTask;
    final payload = active == null ? null : readTaskPayload(active);
    final progressMessage = payload == null
        ? ''
        : downloadTaskPayloadProgressMessage(payload);
    final completed = history || (active != null && _isCompleted(active));
    final statusMessage = progressMessage.isNotEmpty
        ? progressMessage
        : (active?.status ?? '');
    final (badgeLabel, badgeTone) = _badgeOf(completed);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          group.comicName.trim().isEmpty ? group.comicId : group.comicName,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textHeightBehavior: kCalmTextHeightBehavior,
          strutStyle: calmStrut(m.bodyLarge),
          style: TextStyle(
            fontSize: m.bodyLarge,
            fontWeight: FontWeight.w600,
            color: c.text,
            height: 1.25,
            leadingDistribution: TextLeadingDistribution.even,
          ),
        ),
        const SizedBox(height: 4),
        Wrap(
          spacing: 6,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            CalmBadge(label: badgeLabel, tone: badgeTone),
            Text(
              t.download.groupChapterCount(count: group.chapterCount),
              textHeightBehavior: kCalmTextHeightBehavior,
              strutStyle: calmStrut(m.caption),
              style: TextStyle(
                fontSize: m.caption,
                color: c.text3,
                height: 1.2,
                leadingDistribution: TextLeadingDistribution.even,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            if (group.failedCount > 0)
              CalmBadge(
                label: t.download.groupFailedCount(count: group.failedCount),
                tone: CalmBadgeTone.danger,
              ),
          ],
        ),
        if (!completed && statusMessage.isNotEmpty) ...[
          const SizedBox(height: 3),
          Text(
            statusMessage,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textHeightBehavior: kCalmTextHeightBehavior,
            strutStyle: calmStrut(m.caption),
            style: TextStyle(
              fontSize: m.caption,
              color: c.text2,
              height: 1.2,
              leadingDistribution: TextLeadingDistribution.even,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
        if (!completed &&
            (group.overallProgress != null || group.hasDownloading)) ...[
          const SizedBox(height: 7),
          CalmProgressBar(value: group.overallProgress, height: 4),
        ],
      ],
    );
  }

  (String, CalmBadgeTone) _badgeOf(bool completed) {
    if (completed) {
      return (t.download.completed, CalmBadgeTone.success);
    }
    if (group.hasDownloading) {
      return (t.download.downloading, CalmBadgeTone.tonal);
    }
    if (group.allFailed) {
      return (t.download.failed, CalmBadgeTone.danger);
    }
    return (t.download.statusWaiting, CalmBadgeTone.warning);
  }

  Future<void> _confirmCancelGroup(BuildContext context) async {
    final bloc = context.read<DowloadTaskBloc>();
    final title = group.comicName.trim().isEmpty
        ? group.comicId
        : group.comicName;
    final confirmed = await showCalmDialog<bool>(
      context,
      title: t.download.cancelGroup,
      icon: Icons.cancel_outlined,
      tone: CalmTone.danger,
      bodyBuilder: (dialogContext) => Text(
        t.download.cancelGroupConfirm(
          comicName: title,
          count: group.chapterCount,
        ),
        style: TextStyle(
          fontSize: dialogContext.calmMetrics.body,
          color: dialogContext.calm.text2,
          height: 1.5,
        ),
      ),
      actionsBuilder: (dialogContext) => [
        CalmButton(
          label: t.common.cancel,
          variant: CalmButtonVariant.ghost,
          onPressed: () => Navigator.of(dialogContext).pop(false),
        ),
        CalmButton(
          label: t.common.ok,
          variant: CalmButtonVariant.danger,
          onPressed: () => Navigator.of(dialogContext).pop(true),
        ),
      ],
    );
    if (confirmed == true) {
      bloc.add(
        DowloadTaskEvent.groupCancelled(
          group.tasks.map((task) => task.id).toList(),
        ),
      );
      showInfoToast(t.download.tasksCancelled);
    }
  }
}

/// 分组封面：先用任务 payload 里的封面，缺失时回落到本地库轻量查询。
class _GroupCover extends StatefulWidget {
  const _GroupCover({required this.group});

  final DownloadTaskGroup group;

  @override
  State<_GroupCover> createState() => _GroupCoverState();
}

class _GroupCoverState extends State<_GroupCover> {
  /// groupKey -> 库里查到的 (url, path)（null 表示查过但没有，用占位图）。
  static final Map<String, ({String url, String path})?> _coverCache =
      <String, ({String url, String path})?>{};

  String _coverUrl = '';
  String _coverPath = '';

  @override
  void initState() {
    super.initState();
    _syncFromGroup();
  }

  @override
  void didUpdateWidget(covariant _GroupCover oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.group.groupKey != widget.group.groupKey ||
        oldWidget.group.coverUrl != widget.group.coverUrl ||
        oldWidget.group.coverPath != widget.group.coverPath) {
      _syncFromGroup();
    }
  }

  void _syncFromGroup() {
    final url = widget.group.coverUrl.trim();
    final path = widget.group.coverPath.trim();
    if (url.isNotEmpty || path.isNotEmpty) {
      _coverUrl = url;
      _coverPath = path;
      return;
    }
    _coverUrl = '';
    _coverPath = '';
    _resolveFromDatabase();
  }

  Future<void> _resolveFromDatabase() async {
    final key = widget.group.groupKey;
    if (_coverCache.containsKey(key)) {
      final cached = _coverCache[key];
      if (cached != null && mounted) {
        setState(() {
          _coverUrl = cached.url;
          _coverPath = cached.path;
        });
      }
      return;
    }
    ({String url, String path})? resolved;
    try {
      // 下载表只读轻量书架投影，避免把大 JSON（chapters/detailJson）拉进 UI isolate。
      final downloadRows = await database.downloads.getShelfByKeys([key]);
      if (downloadRows.isNotEmpty) {
        final cover = downloadRows.first.cover;
        final u = cover.url.trim();
        final p = cover.path.trim();
        if (u.isNotEmpty || p.isNotEmpty) resolved = (url: u, path: p);
      }
      if (resolved == null) {
        final fav = await database.favorites.getByKey(key);
        if (fav != null) {
          final u = fav.cover.url.trim();
          final p = fav.cover.path.trim();
          if (u.isNotEmpty || p.isNotEmpty) resolved = (url: u, path: p);
        }
      }
      if (resolved == null) {
        final hist = await database.histories.getByKey(key);
        if (hist != null) {
          final u = hist.cover.url.trim();
          final p = hist.cover.path.trim();
          if (u.isNotEmpty || p.isNotEmpty) resolved = (url: u, path: p);
        }
      }
    } catch (e, st) {
      logger.w('下载任务封面回落查询失败: $key', error: e, stackTrace: st);
      resolved = null;
    }
    _coverCache[key] = resolved;
    if (!mounted || resolved == null || widget.group.groupKey != key) return;
    setState(() {
      _coverUrl = resolved!.url;
      _coverPath = resolved.path;
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.calm;
    final m = context.calmMetrics;
    final width = m.isMobile ? 48.0 : 52.0;
    final height = m.isMobile ? 64.0 : 70.0;
    final radius = BorderRadius.circular(8);
    final hasCover = _coverUrl.isNotEmpty || _coverPath.isNotEmpty;
    return ClipRRect(
      borderRadius: radius,
      child: SizedBox(
        width: width,
        height: height,
        child: !hasCover
            ? Container(
                decoration: BoxDecoration(
                  color: c.surface2,
                  borderRadius: radius,
                ),
                alignment: Alignment.center,
                child: Icon(
                  Icons.auto_stories_outlined,
                  size: m.isMobile ? 22 : 20,
                  color: c.text3,
                ),
              )
            : CoverWidget(
                fileServer: _coverUrl,
                path: _coverPath,
                id: widget.group.comicId,
                pictureType: PictureType.cover,
                from: widget.group.from,
                roundedCorner: false,
                width: width,
                height: height,
              ),
      ),
    );
  }
}

/// 单章节任务行：状态图标 + 标题 + 进度/失败详情 + 行内操作。
class _ChapterTaskRow extends StatelessWidget {
  const _ChapterTaskRow({super.key, required this.task});

  final DownloadTask task;

  @override
  Widget build(BuildContext context) {
    final c = context.calm;
    final m = context.calmMetrics;
    final payload = readTaskPayload(task);
    final progress = payload == null
        ? null
        : downloadTaskPayloadProgressFraction(payload);
    final progressMessage = payload == null
        ? ''
        : downloadTaskPayloadProgressMessage(payload);
    final failed = payload?.stateCode == 'failed';
    final failureMessage = failed
        ? (payload?.lastErrorMessage.trim() ?? '')
        : '';
    final chapterTitle = payload?.chapterRef.title.trim() ?? '';
    final completed = _isCompleted(task);
    final statusMessage = completed
        ? t.download.completed
        : progressMessage.isNotEmpty
        ? progressMessage
        : task.status;

    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: task.isDownloading
                ? SizedBox.square(
                    dimension: m.isMobile ? 16 : 14,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      strokeCap: StrokeCap.round,
                      value: progress,
                      valueColor: AlwaysStoppedAnimation<Color>(c.accent),
                      backgroundColor: c.accent.withValues(alpha: 0.18),
                    ),
                  )
                : Icon(
                    _statusIcon(),
                    size: m.isMobile ? 18 : 16,
                    color: _statusColor(c),
                  ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  chapterTitle.isEmpty ? task.comicName : chapterTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textHeightBehavior: kCalmTextHeightBehavior,
                  strutStyle: calmStrut(m.bodyCompact),
                  style: TextStyle(
                    fontSize: m.bodyCompact,
                    fontWeight: FontWeight.w500,
                    color: failed ? c.danger : c.text,
                    height: 1.25,
                    leadingDistribution: TextLeadingDistribution.even,
                  ),
                ),
                if (statusMessage.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    statusMessage,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textHeightBehavior: kCalmTextHeightBehavior,
                    strutStyle: calmStrut(m.caption),
                    style: TextStyle(
                      fontSize: m.caption,
                      color: failed ? c.danger : c.text3,
                      height: 1.2,
                      leadingDistribution: TextLeadingDistribution.even,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
                if (failureMessage.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  MouseRegion(
                    cursor: SystemMouseCursors.click,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () =>
                          _showDownloadFailureDetails(context, failureMessage),
                      child: Text(
                        failureMessage,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: m.caption,
                          color: c.danger,
                          height: 1.35,
                        ),
                      ),
                    ),
                  ),
                ],
                if (!completed && progress != null) ...[
                  const SizedBox(height: 5),
                  CalmProgressBar(value: progress, height: 3),
                ],
              ],
            ),
          ),
          const SizedBox(width: 6),
          if (task.isDownloading)
            CalmIconButton(
              icon: Icons.close_rounded,
              tooltip: t.download.cancelTask,
              size: m.isMobile ? 30 : 26,
              iconSize: m.isMobile ? 16 : 14,
              onPressed: () => _confirmCancelChapter(context),
            )
          else ...[
            if (failed)
              CalmIconButton(
                icon: Icons.refresh_rounded,
                tooltip: t.common.retry,
                size: m.isMobile ? 30 : 26,
                iconSize: m.isMobile ? 16 : 14,
                onPressed: () => context.read<DowloadTaskBloc>().add(
                  DowloadTaskEvent.taskRetried(task.id),
                ),
              ),
            CalmIconButton(
              icon: Icons.delete_outline_rounded,
              tooltip: t.common.delete,
              size: m.isMobile ? 30 : 26,
              iconSize: m.isMobile ? 16 : 14,
              onPressed: () {
                context.read<DowloadTaskBloc>().add(
                  DowloadTaskEvent.taskDeleted(task.id),
                );
                showInfoToast(t.download.taskDeleted);
              },
            ),
          ],
        ],
      ),
    );
  }

  IconData _statusIcon() {
    if (_isCompleted(task)) return Icons.check_rounded;
    if (task.isDownloading) return Icons.downloading_rounded;
    final payload = readTaskPayload(task);
    if (payload?.stateCode == 'failed') return Icons.error_outline_rounded;
    return Icons.hourglass_empty_rounded;
  }

  Color _statusColor(CalmColors c) {
    if (_isCompleted(task)) return c.success;
    if (task.isDownloading) return c.accent;
    final payload = readTaskPayload(task);
    if (payload?.stateCode == 'failed') return c.danger;
    return c.warning;
  }

  Future<void> _confirmCancelChapter(BuildContext context) async {
    final bloc = context.read<DowloadTaskBloc>();
    final chapterTitle = readTaskPayload(task)?.chapterRef.title.trim() ?? '';
    final targetLabel = chapterTitle.isEmpty
        ? task.comicName
        : '${task.comicName} $chapterTitle';
    final confirmed = await showCalmDialog<bool>(
      context,
      title: t.download.cancelTask,
      icon: Icons.cancel_outlined,
      tone: CalmTone.danger,
      bodyBuilder: (dialogContext) => Text(
        t.download.cancelTaskConfirm(comicName: targetLabel),
        style: TextStyle(
          fontSize: dialogContext.calmMetrics.body,
          color: dialogContext.calm.text2,
          height: 1.5,
        ),
      ),
      actionsBuilder: (dialogContext) => [
        CalmButton(
          label: t.common.cancel,
          variant: CalmButtonVariant.ghost,
          onPressed: () => Navigator.of(dialogContext).pop(false),
        ),
        CalmButton(
          label: t.common.ok,
          variant: CalmButtonVariant.danger,
          onPressed: () => Navigator.of(dialogContext).pop(true),
        ),
      ],
    );
    if (confirmed == true) {
      bloc.add(DowloadTaskEvent.taskCancelled(task.id));
    }
  }
}

void _showDownloadFailureDetails(BuildContext context, String message) {
  showCalmDialog<void>(
    context,
    title: t.download.notificationFailedTitle,
    icon: Icons.error_outline_rounded,
    tone: CalmTone.danger,
    maxWidth: 720,
    bodyBuilder: (dialogContext) => SelectableText(
      message,
      style: TextStyle(
        fontSize: dialogContext.calmMetrics.bodyCompact,
        color: dialogContext.calm.text2,
        height: 1.5,
      ),
    ),
    actionsBuilder: (dialogContext) => [
      CalmButton(
        label: t.common.ok,
        variant: CalmButtonVariant.primary,
        onPressed: () => Navigator.of(dialogContext).pop(),
      ),
    ],
  );
}
