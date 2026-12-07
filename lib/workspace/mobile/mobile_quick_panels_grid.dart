import 'package:auto_route/auto_route.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/config/router/router.gr.dart';
import 'package:zephyr/cubit/plugin_registry_cubit.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/icons/icons.dart';
import 'package:zephyr/main.dart';
import 'package:zephyr/object_box/model.dart';
import 'package:zephyr/plugin/source_visibility.dart';
import 'package:zephyr/widgets/expressive/expressive_shape.dart';
import 'package:zephyr/workspace/mobile/mobile_workspace_motion.dart';
import 'package:zephyr/workspace/registry/workspace_card_registry.dart';
import 'package:zephyr/workspace/widgets/cards/expressive_widgets.dart';

/// 模块 B：桌面工作台核心 4 面板快达 Bento 矩阵。
///
/// 补齐旧版移动端缺失的「我的收藏」「离线下载」「图源扩展」，并与「本地文件」组成
/// 非对称圆角 2×2 网格；每个磁贴直接路由至 `WorkspaceMobileCardRoute` 复用原卡片。
class MobileQuickPanelsGrid extends StatelessWidget {
  const MobileQuickPanelsGrid({
    super.key,
    required this.favoriteCount,
    required this.downloadCount,
    required this.activeTaskCount,
  });

  final int favoriteCount;
  final int downloadCount;
  final int activeTaskCount;

  @override
  Widget build(BuildContext context) {
    final enabledPluginCount = _safeEnabledPluginCount(context);

    final downloadSubtitle = activeTaskCount > 0
        ? '${t.workspace.booksCount(n: downloadCount)} · ${t.workspace.tasksCount(n: activeTaskCount)}'
        : t.workspace.booksCount(n: downloadCount);

    final pluginSubtitle = enabledPluginCount == null
        ? t.workspace.imageSources
        : '$enabledPluginCount ${t.workspace.imageSources}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        MobileSectionHeader(
          title: t.workspace.fileManagement,
          subtitle: t.workspace.filesBrowseSubtitle,
        ),
        Row(
          children: [
            Expanded(
              child: MobileExpressiveBentoTile(
                title: t.workspace.localComics,
                subtitle: t.workspace.openFilesAction,
                icon: AppGlyphs.folderCopy,
                shape: ExpressiveButtonShape.cookie4Sided,
                tone: ExpressiveTone.primary,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(22),
                  topRight: Radius.circular(22),
                  bottomLeft: Radius.circular(22),
                  bottomRight: Radius.circular(8),
                ),
                onTap: () => context.pushRoute(
                  WorkspaceMobileCardRoute(
                    cardId: WorkspaceCardRegistry.localFolder,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: MobileExpressiveBentoTile(
                title: t.workspace.bookmarks,
                subtitle: t.workspace.booksCount(n: favoriteCount),
                icon: AppGlyphs.bookmark,
                shape: ExpressiveButtonShape.clover8Leaf,
                tone: ExpressiveTone.secondary,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(22),
                  topRight: Radius.circular(22),
                  bottomLeft: Radius.circular(8),
                  bottomRight: Radius.circular(22),
                ),
                onTap: () => context.pushRoute(
                  WorkspaceMobileCardRoute(
                    cardId: WorkspaceCardRegistry.favorite,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: MobileExpressiveBentoTile(
                title: t.workspace.downloadsOffline,
                subtitle: downloadSubtitle,
                icon: AppGlyphs.downloadDone,
                shape: ExpressiveButtonShape.arch,
                tone: ExpressiveTone.tertiary,
                active: activeTaskCount > 0,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(22),
                  topRight: Radius.circular(8),
                  bottomLeft: Radius.circular(22),
                  bottomRight: Radius.circular(22),
                ),
                onTap: () => context.pushRoute(
                  WorkspaceMobileCardRoute(
                    cardId: WorkspaceCardRegistry.download,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: MobileExpressiveBentoTile(
                title: t.workspace.sourceExtensions,
                subtitle: pluginSubtitle,
                icon: AppGlyphs.puzzle,
                shape: ExpressiveButtonShape.softBurst,
                tone: ExpressiveTone.primary,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(8),
                  topRight: Radius.circular(22),
                  bottomLeft: Radius.circular(22),
                  bottomRight: Radius.circular(22),
                ),
                onTap: () => context.pushRoute(
                  WorkspaceMobileCardRoute(
                    cardId: WorkspaceCardRegistry.plugins,
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  /// 在独立 widget 测试环境下 [PluginRegistryCubit] 可能未注入，安全读取避免报错。
  int? _safeEnabledPluginCount(BuildContext context) {
    try {
      final pluginStates = context.watch<PluginRegistryCubit>().state;
      final showRestricted = context
          .watch<GlobalSettingCubit>()
          .state
          .showRestrictedSources;
      return filterRestrictedPlugins(
        pluginStates.plugins.values.where((p) => p.isEnabled),
        showRestricted: showRestricted,
      ).length;
    } on ProviderNotFoundException {
      return null;
    }
  }
}

/// 包装实时数据库监听（收藏数 + 离线数 + 进行中下载任务数），消除全局静态变量。
class MobileQuickPanelsLive extends StatelessWidget {
  const MobileQuickPanelsLive({super.key, required this.downloadCount});

  final int downloadCount;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<UnifiedComicFavorite>>(
      stream: database.favorites.watchActive(),
      builder: (context, favSnap) {
        final favCount = favSnap.data?.length ?? 0;
        return StreamBuilder<List<DownloadTask>>(
          stream: database.downloadTasks.watchIncomplete(),
          builder: (context, taskSnap) {
            final activeTasks =
                taskSnap.data?.where((task) => !task.isCompleted).length ?? 0;
            return MobileQuickPanelsGrid(
              favoriteCount: favCount,
              downloadCount: downloadCount,
              activeTaskCount: activeTasks,
            );
          },
        );
      },
    );
  }
}
