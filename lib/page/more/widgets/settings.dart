import 'package:auto_route/auto_route.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/config/router/router.gr.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/icons/icons.dart';
import 'package:zephyr/page/comic_follow/cubit/comic_follow_cubit.dart';
import 'package:zephyr/page/setting/common/setting_ui.dart';
import 'package:zephyr/service/update/check_update.dart';
import 'package:zephyr/service/update/json/github_release_json.dart';
import 'package:zephyr/service/venire_workspace_scope.dart';
import 'package:venire_design_system/venire_design_system.dart';
import 'package:zephyr/util/theme/expressive_theme_controller.dart';
import 'package:zephyr/widgets/expressive/expressive_shape.dart';
import 'package:zephyr/workspace/widgets/cards/expressive_widgets.dart';

import 'package:venire_design_system/icons.dart';
class SettingsWidget extends StatelessWidget {
  const SettingsWidget({super.key});

  Widget _badge(Glyph icon, int seed, ExpressiveTone tone) {
    return ExpressiveShapeBadge(
      icon: icon,
      seed: seed,
      role: ExpressiveShapeRole.iconBadge,
      size: 38,
      tone: tone,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (ExpressiveThemeController.instance.isCalmTheme) {
      return _buildCalm(context);
    }
    return _buildExpressive(context);
  }

  Widget _buildExpressive(BuildContext context) {
    final venireBridge = VenireWorkspaceScope.maybeOf(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (venireBridge != null)
            SettingSectionCard(
              title: 'Venire 工作区',
              icon: AppGlyphs.apps,
              children: [
                for (final target in venireBridge.targets)
                  if (!target.active)
                    ListTile(
                      leading: _badge(
                        AppGlyphs.apps,
                        17,
                        ExpressiveTone.primary,
                      ),
                      title: Text('切换到 ${target.title}'),
                      subtitle: Text(
                        target.subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: const GlyphIcon(AppGlyphs.chevronForward),
                      onTap: () => venireBridge.onSwitchModule(target.id),
                    ),
                ListTile(
                  leading: _badge(
                    AppGlyphs.palette,
                    29,
                    ExpressiveTone.tertiary,
                  ),
                  title: const Text('工作区与主题外观'),
                  subtitle: Text(
                    '当前：${venireBridge.activeModuleId} · ${venireBridge.activePreset?.label ?? '默认'}',
                  ),
                  trailing: const GlyphIcon(AppGlyphs.chevronForward),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const VenireWorkspaceSwitchRoutePage(),
                    ),
                  ),
                ),
              ],
            ),
          SettingSectionCard(
            title: t.more.common,
            icon: AppGlyphs.apps,
            children: [
              ListTile(
                leading: _badge(AppGlyphs.download, 11, ExpressiveTone.primary),
                title: Text(t.more.downloadTasks),
                trailing: const GlyphIcon(AppGlyphs.chevronForward),
                onTap: () => context.pushRoute(DownloadTaskRoute()),
              ),
              ListTile(
                leading: _badge(AppGlyphs.sync, 23, ExpressiveTone.secondary),
                title: Text(t.more.sync),
                trailing: const GlyphIcon(AppGlyphs.chevronForward),
                onTap: () => context.pushRoute(SyncSettingRoute()),
              ),
              BlocSelector<ComicFollowCubit, ComicFollowState, int>(
                selector: (state) => state.updateCount,
                builder: (context, updateCount) {
                  return ListTile(
                    leading: _badge(
                      AppGlyphs.bell,
                      37,
                      ExpressiveTone.tertiary,
                    ),
                    title: Text(t.more.comicFollow),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (updateCount > 0) _NewBadge(count: updateCount),
                        const GlyphIcon(AppGlyphs.chevronForward),
                      ],
                    ),
                    onTap: () => context.pushRoute(ComicFollowRoute()),
                  );
                },
              ),
              BlocSelector<GlobalSettingCubit, GlobalSettingState, bool>(
                selector: (state) => state.showSearchBookmark,
                builder: (context, showSearchBookmark) {
                  if (!showSearchBookmark) {
                    return const SizedBox.shrink();
                  }
                  return ListTile(
                    leading: _badge(
                      AppGlyphs.bookmark,
                      53,
                      ExpressiveTone.primary,
                    ),
                    title: Text(t.searchBookmark.title),
                    trailing: const GlyphIcon(AppGlyphs.chevronForward),
                    onTap: () => context.pushRoute(const SearchBookmarkRoute()),
                  );
                },
              ),
              ListTile(
                leading: _badge(
                  AppGlyphs.settings,
                  71,
                  ExpressiveTone.secondary,
                ),
                title: Text(t.settings.globalTitle),
                trailing: const GlyphIcon(AppGlyphs.chevronForward),
                onTap: () => context.pushRoute(GlobalSettingRoute()),
              ),
            ],
          ),
          SettingSectionCard(
            title: t.more.others,
            icon: AppGlyphs.more,
            children: [
              // 检测到可用更新时在「更新日志」条目挂 NEW 徽标；只做提示，不额外发通知。
              ValueListenableBuilder<GithubReleaseJson?>(
                valueListenable: pendingAppUpdate,
                builder: (context, pendingUpdate, _) {
                  return ListTile(
                    leading: _badge(
                      AppGlyphs.history,
                      89,
                      ExpressiveTone.tertiary,
                    ),
                    title: Text(t.more.changelog),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (pendingUpdate != null) const _NewBadge(),
                        const GlyphIcon(AppGlyphs.chevronForward),
                      ],
                    ),
                    onTap: () => context.pushRoute(ChangelogRoute()),
                  );
                },
              ),
              ListTile(
                leading: _badge(AppGlyphs.info, 101, ExpressiveTone.primary),
                title: Text(t.about.title),
                trailing: const GlyphIcon(AppGlyphs.chevronForward),
                onTap: () => context.pushRoute(AboutRoute()),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCalm(BuildContext context) {
    final venireBridge = VenireWorkspaceScope.maybeOf(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (venireBridge != null) ...[
          settingSectionTitle(
            context,
            'Venire 工作区',
            icon: Icons.workspaces_outlined,
          ),
          settingCardGroup([
            for (final target in venireBridge.targets)
              if (!target.active)
                settingActionTile(
                  icon: Icons.grid_view_rounded,
                  title: '切换到 ${target.title}',
                  onTap: () => venireBridge.onSwitchModule(target.id),
                ),
            settingActionTile(
              icon: Icons.palette_outlined,
              title: '工作区与主题外观',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const VenireWorkspaceSwitchRoutePage(),
                ),
              ),
            ),
          ]),
        ],
        settingSectionTitle(
          context,
          t.more.common,
          icon: Icons.widgets_outlined,
        ),
        settingCardGroup([
          settingActionTile(
            icon: Icons.download_outlined,
            title: t.more.downloadTasks,
            onTap: () => context.pushRoute(DownloadTaskRoute()),
          ),
          settingActionTile(
            icon: Icons.sync_outlined,
            title: t.more.sync,
            onTap: () => context.pushRoute(SyncSettingRoute()),
          ),
          BlocSelector<ComicFollowCubit, ComicFollowState, int>(
            selector: (state) => state.updateCount,
            builder: (context, updateCount) {
              return _ChevronTile(
                icon: Icons.notifications_active_outlined,
                title: t.more.comicFollow,
                badge: updateCount > 0 ? _NewBadge(count: updateCount) : null,
                onTap: () => context.pushRoute(ComicFollowRoute()),
              );
            },
          ),
          BlocSelector<GlobalSettingCubit, GlobalSettingState, bool>(
            selector: (state) => state.showSearchBookmark,
            builder: (context, showSearchBookmark) {
              if (!showSearchBookmark) {
                return const SizedBox.shrink();
              }
              return settingActionTile(
                icon: Icons.bookmark_outline,
                title: t.searchBookmark.title,
                onTap: () => context.pushRoute(const SearchBookmarkRoute()),
              );
            },
          ),
          settingActionTile(
            icon: Icons.settings_outlined,
            title: t.settings.globalTitle,
            onTap: () => context.pushRoute(GlobalSettingRoute()),
          ),
        ]),
        settingSectionTitle(context, t.more.others, icon: Icons.more_horiz),
        settingCardGroup([
          ValueListenableBuilder<GithubReleaseJson?>(
            valueListenable: pendingAppUpdate,
            builder: (context, pendingUpdate, _) {
              return _ChevronTile(
                icon: Icons.history_rounded,
                title: t.more.changelog,
                badge: pendingUpdate != null ? const _NewBadge() : null,
                onTap: () => context.pushRoute(ChangelogRoute()),
              );
            },
          ),
          settingActionTile(
            icon: Icons.info_outline_rounded,
            title: t.about.title,
            onTap: () => context.pushRoute(AboutRoute()),
          ),
        ]),
      ],
    );
  }
}

/// 带尾部徽章与柔和右箭头的设置行（CalmUI 原版主题）。
class _ChevronTile extends StatelessWidget {
  const _ChevronTile({
    required this.icon,
    required this.title,
    required this.onTap,
    this.badge,
  });

  final IconData icon;
  final String title;
  final VoidCallback onTap;
  final Widget? badge;

  @override
  Widget build(BuildContext context) {
    return CalmListTile(
      leading: settingTileIcon(icon),
      title: title,
      onTap: onTap,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ?badge,
          GlyphIcon(AppGlyphs.chevronForward, size: context.calmMetrics.isMobile ? 20 : 18, color: context.calm.text3),
        ],
      ),
    );
  }
}

/// 本地化的 NEW 徽标：追更未读数达到 99 时显示 99+。
class _NewBadge extends StatelessWidget {
  const _NewBadge({this.count});

  final int? count;

  @override
  Widget build(BuildContext context) {
    if (ExpressiveThemeController.instance.isCalmTheme) {
      return Padding(
        padding: const EdgeInsets.only(right: 6),
        child: CalmBadge(
          label: (count ?? 0) >= 99 ? '99+' : t.more.newBadge,
          tone: CalmBadgeTone.danger,
        ),
      );
    }
    final theme = Theme.of(context);
    return Container(
      margin: const EdgeInsets.only(right: 8),
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: ShapeDecoration(
        color: theme.colorScheme.error,
        shape: const StadiumBorder(),
      ),
      child: Text(
        (count ?? 0) >= 99 ? '99+' : t.more.newBadge,
        style: theme.textTheme.labelSmall?.copyWith(
          color: theme.colorScheme.onError,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}
