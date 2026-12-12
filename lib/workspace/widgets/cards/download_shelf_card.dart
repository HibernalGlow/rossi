import 'package:auto_route/auto_route.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/config/router/router.gr.dart';
import 'package:zephyr/main.dart';
import 'package:zephyr/object_box/model.dart';
import 'package:zephyr/page/donwload_task/view/download_task.dart';
import 'package:zephyr/workspace/widgets/collapsible_card.dart';
import 'package:zephyr/icons/icons.dart';
import 'package:zephyr/i18n/strings.g.dart';

import 'package:venire_design_system/venire_design_system.dart' show M3EProgressIndicator;

/// 真实下载卡片（监听 ObjectBox 下载任务库与已下载离线统计）
class DownloadShelfCard extends StatelessWidget {
  final bool isExpanded;
  final VoidCallback onToggle;

  /// 卡片在面板轨道上的位置动作，由宿主（面板 / 抽屉）传入。
  final VoidCallback? onMoveUp;
  final VoidCallback? onMoveDown;
  final VoidCallback? onHide;
  final bool isStandalone;

  const DownloadShelfCard({
    super.key,
    required this.isExpanded,
    required this.onToggle,
    this.onMoveUp,
    this.onMoveDown,
    this.onHide,
    this.isStandalone = false,
  });

  @override
  Widget build(BuildContext context) {
    // 专属下载面板直接展示下载管理，跳过摘要入口。
    if (isStandalone) return const DownloadTaskPage();

    final theme = Theme.of(context);

    final streamWidget = FutureBuilder<int>(
      future: database.downloads.count(),
      initialData: 0,
      builder: (context, countSnap) {
        final downloadedCount = countSnap.data ?? 0;
        return StreamBuilder<List<DownloadTask>>(
          stream: database.downloadTasks.watchIncomplete(),
          builder: (context, snapshot) {
            final tasks = snapshot.data ?? [];
            final activeTasks = tasks.where((t) => t.isDownloading).toList();
            final pendingTasks = tasks
                .where((t) => !t.isCompleted && !t.isDownloading)
                .toList();

            if (isStandalone) {
              final taskList = tasks.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 24.0),
                        child: Text(
                          '暂无下载任务',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    )
                  : ListView.builder(
                      itemCount: tasks.length,
                      itemBuilder: (context, index) =>
                          _buildActiveTaskItem(context, tasks[index]),
                    );

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 概览统计条
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surface,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _buildStatItem(
                          context,
                          '已离线漫画',
                          t.workspace.booksCount(n: downloadedCount),
                          AppGlyphs.box,
                          onTap: () =>
                              context.pushRoute(const DownloadTaskRoute()),
                        ),
                        Container(
                          height: 24,
                          width: 1,
                          color: theme.colorScheme.outlineVariant.withValues(
                            alpha: 0.3,
                          ),
                        ),
                        _buildStatItem(
                          context,
                          t.workspace.runningTasks,
                          t.workspace.tasksCount(
                            n: activeTasks.length + pendingTasks.length,
                          ),
                          AppGlyphs.downloading,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Row(
                      children: [
                        Text(
                          t.workspace.downloadTaskList,
                          style: theme.textTheme.labelMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const Spacer(),
                        TextButton.icon(
                          onPressed: () =>
                              context.pushRoute(const DownloadTaskRoute()),
                          icon: const GlyphIcon(
                            AppGlyphs.openExternal,
                            size: 14,
                          ),
                          label: Text(t.workspace.manageAll),
                          style: TextButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 6),
                  Expanded(child: taskList),
                ],
              );
            }

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 概览统计条
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surface,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _buildStatItem(
                        context,
                        '已离线漫画',
                        t.workspace.booksCount(n: downloadedCount),
                        AppGlyphs.box,
                        onTap: () =>
                            context.pushRoute(const DownloadTaskRoute()),
                      ),
                      Container(
                        height: 24,
                        width: 1,
                        color: theme.colorScheme.outlineVariant.withValues(
                          alpha: 0.3,
                        ),
                      ),
                      _buildStatItem(
                        context,
                        t.workspace.runningTasks,
                        t.workspace.tasksCount(
                          n: activeTasks.length + pendingTasks.length,
                        ),
                        AppGlyphs.downloading,
                      ),
                    ],
                  ),
                ),

                if (activeTasks.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(
                    '正在下载',
                    style: theme.textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 6),
                  ...activeTasks
                      .take(3)
                      .map((task) => _buildActiveTaskItem(context, task)),
                ] else if (tasks.isEmpty) ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16.0),
                    child: Center(
                      child: Text(
                        '暂无下载任务',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            );
          },
        );
      },
    );

    if (isStandalone) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: streamWidget,
      );
    }

    return CollapsibleCard(
      cardId: 'download',
      title: t.workspace.downloadsOfflineEn,
      icon: AppGlyphs.downloadDone,
      isExpanded: isExpanded,
      onToggle: onToggle,
      onMoveUp: onMoveUp,
      onMoveDown: onMoveDown,
      onHide: onHide,
      trailing: TextButton.icon(
        onPressed: () => context.pushRoute(const DownloadTaskRoute()),
        icon: const GlyphIcon(AppGlyphs.openExternal, size: 14),
        label: const Text('管理'),
        style: TextButton.styleFrom(
          visualDensity: VisualDensity.compact,
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        ),
      ),
      child: streamWidget,
    );
  }

  Widget _buildStatItem(
    BuildContext context,
    String label,
    String value,
    Glyph icon, {
    VoidCallback? onTap,
  }) {
    final theme = Theme.of(context);
    final row = Row(
      children: [
        GlyphIcon(icon, size: 20, color: theme.colorScheme.primary),
        const SizedBox(width: 8),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            Text(
              value,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ],
    );

    // 「已离线漫画」那一格点下去就是离线清单（下载管理页里的那一区），
    // 省掉「先找管理按钮再进去」的一步。
    if (onTap == null) return row;
    return GestureDetector(onTap: onTap, child: row);
  }

  Widget _buildActiveTaskItem(BuildContext context, DownloadTask task) {
    final theme = Theme.of(context);
    final isDownloading = task.isDownloading;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: theme.colorScheme.outlineVariant.withValues(alpha: 0.3),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    task.comicName,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Text(
                  task.status.isNotEmpty
                      ? task.status
                      : (isDownloading ? '下载中' : '等待中'),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.primary,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: const M3EProgressIndicator.linear(strokeWidth: 4),
            ),
          ],
        ),
      ),
    );
  }
}
