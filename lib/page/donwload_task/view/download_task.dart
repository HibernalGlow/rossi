import 'dart:async';

import 'package:auto_route/annotations.dart';
import 'package:material_ui/material_ui.dart' hide Page;
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:venire_design_system/venire_design_system.dart';
import 'package:venire_shared_download/venire_shared_download.dart';
import 'package:zephyr/object_box/model.dart';
import 'package:zephyr/page/donwload_task/bloc/dowload_task_bloc.dart';
import 'package:zephyr/page/donwload_task/models/download_queue_overview.dart';
import 'package:zephyr/page/donwload_task/models/download_task_comic_scope.dart';
import 'package:zephyr/page/donwload_task/models/download_task_view_filter.dart';
import 'package:zephyr/page/donwload_task/widgets/download_batch_actions.dart';
import 'package:zephyr/workspace/widgets/chrome/workspace_swimlane_kanban_dialog.dart';
import 'package:zephyr/page/donwload_task/widgets/download_queue_control_bar.dart';
import 'package:zephyr/page/donwload_task/widgets/download_settings_card.dart';
import 'package:zephyr/page/donwload_task/widgets/download_task_tiles.dart';
import 'package:zephyr/page/donwload_task/widgets/offline_comic_section.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/service/download/download_queue_manager.dart';
import 'package:zephyr/service/download/rossi_shared_download_site_bridge.dart';
import 'package:zephyr/widgets/toast.dart';
import 'package:zephyr/main.dart';
import 'package:zephyr/icons/icons.dart';

enum _DownloadSiteScope { all, rossi, external }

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

class _DownloadTaskView extends StatefulWidget {
  const _DownloadTaskView();

  @override
  State<_DownloadTaskView> createState() => _DownloadTaskViewState();
}

class _DownloadTaskViewState extends State<_DownloadTaskView> {
  /// 建一次、订阅一次：任务行每秒都在刷新，每次 build 造一条新流会反复重订阅。
  final Stream<List<UnifiedComicDownload>> _offlineStream =
      watchOfflineComics();

  StreamSubscription<void>? _sharedSitesSub;

  /// 站点范围：全部站点 / Rossi 漫画 / Ptilo & 外站。
  _DownloadSiteScope _siteScope = _DownloadSiteScope.all;

  /// 状态筛选是「先只看哪一类」的临时视角，不写盘：它跟着这次来找什么，
  /// 下次进页默认还是全看。
  DownloadTaskViewFilter _filter = DownloadTaskViewFilter.all;

  /// 「先看哪一本」是同一档临时视角，同样不写盘。null = 不按漫画筛。
  String? _selectedComicId;

  @override
  void initState() {
    super.initState();
    _sharedSitesSub = SharedDownloadSiteRegistry.instance.onChanged.listen((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _sharedSitesSub?.cancel();
    super.dispose();
  }

  List<SharedDownloadSiteTask> _externalSiteTasks() {
    final out = <SharedDownloadSiteTask>[];
    for (final provider in SharedDownloadSiteRegistry.instance.providers) {
      if (provider.siteId == RossiSharedDownloadSiteBridge.kSiteId) continue;
      out.addAll(provider.tasks);
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<DowloadTaskBloc, DowloadTaskState>(
      builder: (context, state) {
        final batchTargets = state.maybeWhen(
          loaded: (tasks, _) => tasks,
          orElse: () => const <DownloadTask>[],
        );
        final externalTasksHeader = _externalSiteTasks();
        final store = RossiTopWorkspaceConfigStore.forSurface('download_tasks');
        final totalCount = batchTargets.length + externalTasksHeader.length;
        final siteTabOptions = <VenireTopWorkspaceTabOption<_DownloadSiteScope>>[
          VenireTopWorkspaceTabOption<_DownloadSiteScope>(
            value: _DownloadSiteScope.all,
            label: '全部站点',
            badgeText: '($totalCount)',
            iconBuilder: (_) => const GlyphIcon(AppGlyphs.globe, size: 14),
          ),
          VenireTopWorkspaceTabOption<_DownloadSiteScope>(
            value: _DownloadSiteScope.rossi,
            label: 'Rossi 漫画',
            badgeText: '(${batchTargets.length})',
            iconBuilder: (_) => const GlyphIcon(AppGlyphs.book, size: 14),
          ),
          VenireTopWorkspaceTabOption<_DownloadSiteScope>(
            value: _DownloadSiteScope.external,
            label: 'Ptilo & 外站',
            badgeText: '(${externalTasksHeader.length})',
            iconBuilder: (_) => const GlyphIcon(AppGlyphs.download, size: 14),
          ),
        ];

        Future<void> openTopCustomizer() async {
          final result =
              await showVenireTopWorkspaceCustomizer<_DownloadSiteScope>(
                context,
                title: t.download.title,
                initialConfig: store.config,
                actionSpecs: buildDownloadBatchActionSpecs(
                  context,
                  batchTargets,
                ),
                tabs: siteTabOptions,
                initialSelectedTab: _siteScope,
                supportsInlineSearch: false,
              );
          if (result != null && mounted) {
            await store.update(result);
          }
        }

        return Scaffold(
          body: Column(
            children: [
              ListenableBuilder(
                listenable: store,
                builder: (context, _) {
                  final surfaceConfig = store.config;
                  final theme = Theme.of(context);
                  final scheme = theme.colorScheme;
                  final canPop = Navigator.maybeOf(context)?.canPop() ?? false;
                  return GestureDetector(
                    behavior: HitTestBehavior.translucent,
                    onLongPress: openTopCustomizer,
                    onSecondaryTap: openTopCustomizer,
                    child: Container(
                      decoration: BoxDecoration(
                        border: Border(
                          bottom: BorderSide(
                            color: scheme.outlineVariant.withValues(
                              alpha: 0.22,
                            ),
                          ),
                        ),
                      ),
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                      child: VenireAdaptiveMergeBar(
                        mergeRows: surfaceConfig.mergeHeaderRows,
                        spacing: 10,
                        runSpacing: 8,
                        leading: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (canPop) ...[
                              IconButton(
                                tooltip: t.common.back,
                                onPressed: () =>
                                    Navigator.maybeOf(context)?.maybePop(),
                                icon: const GlyphIcon(
                                  AppGlyphs.arrowBack,
                                  size: 18,
                                ),
                                visualDensity: VisualDensity.compact,
                              ),
                              const SizedBox(width: 2),
                            ],
                            Text(
                              t.download.title,
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                        primary: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child:
                              VenireAdaptiveSegmentedTabs<_DownloadSiteScope>(
                                options: siteTabOptions,
                                selected: _siteScope,
                                onChanged: (next) =>
                                    setState(() => _siteScope = next),
                                mode: surfaceConfig.tabDisplayMode,
                                size: ConnectedButtonSize.xs,
                                height: 32,
                                spacing: 2,
                              ),
                        ),
                        secondary: DownloadBatchActions(
                          tasks: batchTargets,
                          rules: surfaceConfig.actions,
                          displayMode: surfaceConfig.actionDisplayMode,
                          onOpenCustomize: openTopCustomizer,
                        ),
                      ),
                    ),
                  );
                },
              ),
              Expanded(
                child: state.when(
            initial: () => const Center(child: M3ELoadingIndicator()),
            loaded: (tasks, pendingCount) {
              final externalTasks = _externalSiteTasks();
              final showRossi = _siteScope != _DownloadSiteScope.external;
              final showExternal = _siteScope != _DownloadSiteScope.rossi;

              final overview = summarizeDownloadQueue(tasks);
              final comics = downloadTasksGroupedByComic([
                for (final task in tasks)
                  (comicId: task.comicId, comicName: task.comicName),
              ]);
              final selectedComicId =
                  comics.any((group) => group.comicId == _selectedComicId)
                  ? _selectedComicId
                  : null;
              final visibleTasks = tasks
                  .where(
                    (task) =>
                        downloadTaskMatchesComicScope(
                          selectedComicId: selectedComicId,
                          comicId: task.comicId,
                        ) &&
                        downloadTaskMatchesViewFilter(
                          filter: _filter,
                          isDownloading: task.isDownloading,
                          stateCode: downloadTaskStateCode(task),
                        ),
                  )
                  .toList();
              final downloadingTasks = visibleTasks
                  .where((t) => t.isDownloading)
                  .toList();
              final pendingTasks = visibleTasks
                  .where((t) => !t.isDownloading)
                  .toList();
              final failedTasks = pendingTasks
                  .where((t) => downloadTaskStateCode(t) == 'failed')
                  .toList();
              final waitingTasks = pendingTasks
                  .where((t) => downloadTaskStateCode(t) != 'failed')
                  .toList();

              List<Widget> taskSection({
                required Widget header,
                required List<DownloadTask> rows,
                required bool withRetry,
              }) {
                if (rows.isEmpty) return const [];
                return [
                  SliverToBoxAdapter(child: header),
                  SliverList(
                    delegate: SliverChildBuilderDelegate((context, index) {
                      final task = rows[index];
                      return DownloadTaskRow(
                        key: ValueKey(task.id),
                        task: task,
                        onRetry:
                            withRetry && downloadTaskStateCode(task) == 'failed'
                            ? () async {
                                await DownloadQueueManager.instance.retryTask(
                                  task.id,
                                );
                              }
                            : null,
                        onDelete: () {
                          context.read<DowloadTaskBloc>().add(
                            DowloadTaskEvent.taskDeleted(task.id),
                          );
                          showInfoToast(t.download.taskDeleted);
                        },
                      );
                    }, childCount: rows.length),
                  ),
                ];
              }

              final errorColor = Theme.of(context).colorScheme.error;

              return StreamBuilder<List<UnifiedComicDownload>>(
                stream: _offlineStream,
                builder: (context, snapshot) {
                  final offlineRecords = snapshot.data ?? const [];
                  return CustomScrollView(
                    slivers: [
                      if (showRossi)
                        const SliverToBoxAdapter(child: DownloadSettingsCard()),
                      if (showRossi && tasks.isNotEmpty)
                        SliverToBoxAdapter(
                          child: DownloadQueueControlBar(
                            overview: overview,
                            filter: _filter,
                            onFilterChanged: (next) =>
                                setState(() => _filter = next),
                            comics: comics,
                            selectedComicId: selectedComicId,
                            onComicScopeChanged: (next) =>
                                setState(() => _selectedComicId = next),
                          ),
                        ),
                      if (showRossi &&
                          tasks.isNotEmpty &&
                          visibleTasks.isEmpty)
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                            child: Text(
                              t.download.filterNoMatches,
                              style: const TextStyle(
                                color: Colors.grey,
                                fontSize: 14,
                              ),
                            ),
                          ),
                        ),
                      if (showRossi &&
                          tasks.isEmpty &&
                          (!showExternal || externalTasks.isEmpty))
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                            child: Text(
                              t.download.noTasks,
                              style: const TextStyle(
                                color: Colors.grey,
                                fontSize: 14,
                              ),
                            ),
                          ),
                        ),
                      if (showRossi) ...[
                        ...taskSection(
                          header: _TaskSectionHeader(
                            title: t.download.downloading,
                            color: Colors.blue,
                          ),
                          rows: downloadingTasks,
                          withRetry: false,
                        ),
                        ...taskSection(
                          header: _TaskSectionHeader(
                            title: t.download.failedTasks(
                              count: failedTasks.length,
                            ),
                            color: errorColor,
                            trailing: TextButton.icon(
                              onPressed: DownloadQueueManager
                                  .instance
                                  .retryAllFailedTasks,
                              icon: GlyphIcon(
                                AppGlyphs.refresh,
                                size: 16,
                                color: errorColor,
                              ),
                              label: Text(
                                t.download.retryFailedParts,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: errorColor,
                                ),
                              ),
                            ),
                          ),
                          rows: failedTasks,
                          withRetry: true,
                        ),
                        ...taskSection(
                          header: _TaskSectionHeader(
                            title: _filter == DownloadTaskViewFilter.paused
                                ? t.download.pausedTasks(
                                    count: waitingTasks.length,
                                  )
                                : t.download.pending(
                                    count: waitingTasks.length,
                                  ),
                            color: Colors.grey,
                          ),
                          rows: waitingTasks,
                          withRetry: false,
                        ),
                      ],
                      if (showExternal) ..._externalSiteSlivers(
                        context,
                        externalTasks,
                        standaloneEmptyHint:
                            _siteScope == _DownloadSiteScope.external,
                      ),
                      if (showRossi)
                        ...offlineComicSlivers(context, offlineRecords),
                    ],
                  );
                },
              );
            },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

List<Widget> _externalSiteSlivers(
  BuildContext context,
  List<SharedDownloadSiteTask> tasks, {
  required bool standaloneEmptyHint,
}) {
  final scheme = Theme.of(context).colorScheme;
  if (tasks.isEmpty) {
    if (!standaloneEmptyHint) return const <Widget>[];
    return [
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 12),
          child: Text(
            '暂无 Ptilo / 外站下载任务，在 Ptilo 中发起的下载会实时同步到此。',
            style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13),
          ),
        ),
      ),
    ];
  }

  return [
    SliverToBoxAdapter(
      child: _TaskSectionHeader(
        title: 'Ptilo & 外站下载 (${tasks.length})',
        color: scheme.primary,
      ),
    ),
    SliverList(
      delegate: SliverChildBuilderDelegate((context, index) {
        final task = tasks[index];
        return _SharedExternalDownloadTile(
          key: ValueKey<String>(task.taskId),
          task: task,
        );
      }, childCount: tasks.length),
    ),
  ];
}

class _SharedExternalDownloadTile extends StatelessWidget {
  const _SharedExternalDownloadTile({super.key, required this.task});

  final SharedDownloadSiteTask task;

  String _statusLabel(String status) => switch (status) {
    'downloading' => '下载中',
    'queued' => '排队中',
    'paused' => '已暂停',
    'completed' => '已完成',
    'failed' => '失败',
    'cancelled' => '已取消',
    _ => status,
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isPaused = task.status == 'paused';
    final isFinished =
        task.status == 'completed' || task.status == 'cancelled';
    final isFailed = task.status == 'failed';
    final progress = task.progress.clamp(0.0, 1.0);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: scheme.outlineVariant.withValues(alpha: 0.35),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2,
                  ),
                  decoration: ShapeDecoration(
                    color: scheme.secondaryContainer,
                    shape: const StadiumBorder(),
                  ),
                  child: Text(
                    task.siteDisplayName,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.onSecondaryContainer,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    task.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  _statusLabel(task.status),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: isFailed ? scheme.error : scheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(width: 8),
                ConnectedButtonGroup(
                  size: ConnectedButtonSize.xs,
                  style: ConnectedButtonStyle.tonal,
                  displayMode: ConnectedButtonDisplayMode.iconOnly,
                  height: 28,
                  spacing: 2,
                  items: [
                    if (!isFinished && !isFailed)
                      ConnectedButtonItem(
                        icon: GlyphIcon(
                          isPaused ? AppGlyphs.play : AppGlyphs.pause,
                          size: 14,
                        ),
                        tooltip: isPaused ? '恢复' : '暂停',
                        onPressed: () => SharedDownloadSiteRegistry.instance
                            .togglePauseTask(task.taskId),
                      ),
                    if (isFailed)
                      ConnectedButtonItem(
                        icon: const GlyphIcon(AppGlyphs.refresh, size: 14),
                        tooltip: '重试',
                        onPressed: () => SharedDownloadSiteRegistry.instance
                            .retryTask(task.taskId),
                      ),
                    ConnectedButtonItem(
                      icon: GlyphIcon(
                        AppGlyphs.close,
                        size: 14,
                        color: scheme.error,
                      ),
                      tooltip: '取消 / 移除',
                      onPressed: () => SharedDownloadSiteRegistry.instance
                          .cancelTask(task.taskId),
                    ),
                  ],
                ),
              ],
            ),
            if (task.status == 'downloading' || task.status == 'queued') ...[
              const SizedBox(height: 8),
              M3EProgressIndicator.linear(
                value: progress > 0 ? progress : null,
              ),
            ],
            if (isFailed &&
                task.errorMessage != null &&
                task.errorMessage!.trim().isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                task.errorMessage!,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.error,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// 分区标题：左边状态名与计数，右边放该区的批量动作（失败区的「重试失败项」）。
class _TaskSectionHeader extends StatelessWidget {
  const _TaskSectionHeader({
    required this.title,
    required this.color,
    this.trailing,
  });

  final String title;
  final Color color;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 8, 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// 单行任务标题：漫画名 + 章节名（宽度不足时省略，不再撑高整张卡片）。
Widget _taskTitle(BuildContext context, DownloadTask task) {
  final c = context.calm;
  final m = context.calmMetrics;
  return Text(
    _chapterTaskTitle(task),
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
  );
}

/// 单章节任务标题：漫画名 + 章节名（老任务无章节名时只显示漫画名）。
String _chapterTaskTitle(DownloadTask task) {
  String? chapterTitle;
  try {
    chapterTitle = task.taskInfo?.chapterRef.title.trim();
  } catch (e, st) {
    logger.e(e, stackTrace: st);
    chapterTitle = null;
  }
  if (chapterTitle == null || chapterTitle.isEmpty) return task.comicName;
  return '${task.comicName} $chapterTitle';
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
