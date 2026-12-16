import 'package:auto_route/auto_route.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/config/router/router.gr.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/object_box/model.dart';
import 'package:zephyr/provider/comic_follow_provider.dart';
import 'package:zephyr/provider/global_setting_provider.dart';
import 'package:zephyr/provider/plugin_registry_provider.dart';
import 'package:zephyr/page/comic_follow/view/follow_display.dart';
import 'package:zephyr/page/comic_follow/view/search_subscription_view.dart';
import 'package:zephyr/page/search/widget/searchable_list_scaffold.dart';
import 'package:zephyr/type/enum.dart';
import 'package:zephyr/util/comic/comic_quick_read.dart';
import 'package:zephyr/widgets/comic_entry/models/models.dart';
import 'package:zephyr/widgets/comic_simplify_entry/comic_read_button.dart';
import 'package:zephyr/widgets/comic_simplify_entry/cover.dart';
import 'package:zephyr/widgets/error_view.dart';
import 'package:zephyr/widgets/popup_panel.dart';
import 'package:zephyr/widgets/common_popup.dart';
import 'package:zephyr/widgets/toast.dart';

import 'package:venire_design_system/venire_design_system.dart';

@RoutePage()
class ComicFollowPage extends ConsumerStatefulWidget {
  const ComicFollowPage({super.key});

  @override
  ConsumerState<ComicFollowPage> createState() => _ComicFollowPageState();
}

enum _FollowTopTab { comicFollow, searchSubscription }

class _ComicFollowPageState extends ConsumerState<ComicFollowPage> {
  _FollowTopTab _tab = _FollowTopTab.comicFollow;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(comicFollowNotifierProvider.notifier).refreshHistories();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(
      globalSettingNotifierProvider.select(
        (state) => state.showSearchSubscription,
      ),
      (previous, next) {
        if (!next && _tab == _FollowTopTab.searchSubscription && mounted) {
          setState(() => _tab = _FollowTopTab.comicFollow);
        }
      },
    );
    final showSubscription = ref.watch(
      globalSettingNotifierProvider.select(
        (state) => state.showSearchSubscription,
      ),
    );
    return _ComicFollowPageContent(
      tab: showSubscription ? _tab : _FollowTopTab.comicFollow,
      showSubscriptionTab: showSubscription,
      onTabChanged: (tab) {
        if (tab == _tab) return;
        setState(() => _tab = tab);
      },
    );
  }
}

/// 追更 / 搜索订阅页签共用原位搜索壳，卡片视觉与交互继续沿用 Rossi 实现。
class _ComicFollowPageContent extends StatelessWidget {
  const _ComicFollowPageContent({
    required this.tab,
    required this.showSubscriptionTab,
    required this.onTabChanged,
  });

  final _FollowTopTab tab;
  final bool showSubscriptionTab;
  final ValueChanged<_FollowTopTab> onTabChanged;

  @override
  Widget build(BuildContext context) {
    final isSubscription = tab == _FollowTopTab.searchSubscription;
    return SearchableListScaffold(
      title: isSubscription ? t.searchSubscription.title : t.comicFollow.title,
      maxContentWidth: 768,
      builder: (context, query) {
        if (!showSubscriptionTab) return _ComicFollowTabBody(query: query);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 2),
              child: Align(
                alignment: Alignment.centerLeft,
                child: DefaultTabController(
                  length: _FollowTopTab.values.length,
                  initialIndex: tab.index,
                  child: CalmSegmentedControl<_FollowTopTab>(
                    value: tab,
                    options: [
                      (
                        value: _FollowTopTab.comicFollow,
                        label: t.searchSubscription.comicFollowTab,
                        icon: Icons.notifications_active_outlined,
                      ),
                      (
                        value: _FollowTopTab.searchSubscription,
                        label: t.searchSubscription.title,
                        icon: Icons.manage_search_rounded,
                      ),
                    ],
                    onChanged: onTabChanged,
                  ),
                ),
              ),
            ),
            Expanded(
              child: isSubscription
                  ? SearchSubscriptionView(query: query)
                  : _ComicFollowTabBody(query: query),
            ),
          ],
        );
      },
    );
  }
}

/// 漫画追更页保留 Rossi 的摘要、筛选和卡片样式，状态由 Riverpod notifier 驱动。
class _ComicFollowTabBody extends ConsumerWidget {
  const _ComicFollowTabBody({required this.query});

  final String query;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(comicFollowNotifierProvider);
    switch (state.status) {
      case ComicFollowStatus.initial:
      case ComicFollowStatus.loading:
        return const Center(child: CalmLoading());
      case ComicFollowStatus.failure:
        return ErrorView(
          errorMessage: t.comicFollow.loadFailed(result: state.result),
          onRetry: () =>
              ref.read(comicFollowNotifierProvider.notifier).loadFromDatabase(),
        );
      case ComicFollowStatus.success:
        if (state.items.isEmpty) return _buildEmptyView(context);
        return _buildContent(context, ref, state, query);
    }
  }

  Widget _buildEmptyView(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(
                color: scheme.primaryContainer,
                shape: BoxShape.circle,
              ),
              child: GlyphIcon(
                AppGlyphs.bell,
                size: 44,
                color: scheme.onPrimaryContainer,
              ),
            ),
            const SizedBox(height: 20),
            Text(
              t.comicFollow.empty,
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Text(
              t.comicFollow.emptyHint,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContent(
    BuildContext context,
    WidgetRef ref,
    ComicFollowState state,
    String query,
  ) {
    final visibleItems = state.visibleItems(query);
    // 页面外壳已按 768 限宽居中，这里只做纵向三段式布局。
    return Column(
      children: [
        _SummaryBar(state: state),
        _FilterRow(state: state),
        Expanded(
          child: visibleItems.isEmpty && query.isNotEmpty
              ? Center(
                  child: CalmEmptyState(
                    icon: Icons.search_off_rounded,
                    title: t.search.noResults,
                  ),
                )
              : visibleItems.isEmpty && state.filter == ComicFollowFilter.unread
              ? _buildFilteredEmptyView(context, ref)
              : _FollowList(items: visibleItems),
        ),
      ],
    );
  }

  Widget _buildFilteredEmptyView(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          GlyphIcon(
            AppGlyphs.checkCircle,
            size: 56,
            color: scheme.outlineVariant,
          ),
          const SizedBox(height: 16),
          Text(
            t.comicFollow.noUnread,
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 12),
          TextButton(
            onPressed: () => ref
                .read(comicFollowNotifierProvider.notifier)
                .setFilter(ComicFollowFilter.all),
            child: Text(t.comicFollow.showAll),
          ),
        ],
      ),
    );
  }
}

/// 顶部摘要条：更新计数 + 检测按钮 + 全部已读。
class _SummaryBar extends ConsumerWidget {
  const _SummaryBar({required this.state});

  final ComicFollowState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.calm;
    final m = context.calmMetrics;
    final unread = state.updateCount;
    final title = unread == 1
        ? t.comicFollow.updatedComicsSingle
        : unread > 1
        ? t.comicFollow.updatedComicsMultiple(count: unread)
        : t.comicFollow.noUnread;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 2),
      child: CalmCard(
        padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
        child: Row(
          children: [
            Container(
              width: m.isMobile ? 40 : 34,
              height: m.isMobile ? 40 : 34,
              decoration: BoxDecoration(
                color: unread > 0 ? c.accentSoft : c.surface2,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: GlyphIcon(
                AppGlyphs.bell,
                size: m.isMobile ? 20 : 17,
                color: unread > 0 ? c.accent : c.text3,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: Theme.of(context).textTheme.titleSmall
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    state.isCheckingUpdates
                        ? t.common.loading
                        : t.comicFollow.checkTime(
                            time: formatFollowCheckTime(_latestCheck(state)),
                          ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textHeightBehavior: kCalmTextHeightBehavior,
                    strutStyle: calmStrut(m.micro),
                    style: TextStyle(
                      fontSize: m.micro,
                      color: c.text3,
                      height: 1.2,
                      leadingDistribution: TextLeadingDistribution.even,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
            if (!state.isCheckingUpdates && unread > 0)
              IconButton(
                tooltip: t.comicFollow.markAllReadHint,
                icon: const GlyphIcon(AppGlyphs.checkDouble),
                onPressed: () => _markAllAsRead(context, ref),
              ),
            IconButton(
              tooltip: t.common.refresh,
              onPressed: state.isCheckingUpdates
                  ? null
                  : () => ref
                        .read(comicFollowNotifierProvider.notifier)
                        .checkUpdates(userInitiated: true),
              icon: state.isCheckingUpdates
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: M3ELoadingIndicator(size: 20),
                    )
                  : const GlyphIcon(AppGlyphs.refresh),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _markAllAsRead(BuildContext context, WidgetRef ref) async {
    await ref.read(comicFollowNotifierProvider.notifier).markAllAsRead();
    if (context.mounted) {
      showSuccessToast(t.comicFollow.markAllReadDone);
    }
  }

  DateTime _latestCheck(ComicFollowState state) {
    var latest = state.items.first.updateTime;
    for (final item in state.items) {
      if (item.updateTime.isAfter(latest)) {
        latest = item.updateTime;
      }
    }
    return latest;
  }
}

/// 筛选行：全部 / 未读 胶囊分段控件 + 排序菜单。
class _FilterRow extends ConsumerWidget {
  const _FilterRow({required this.state});

  final ComicFollowState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(comicFollowNotifierProvider.notifier);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
      child: Row(
        children: [
          CalmSegmentedControl<ComicFollowFilter>(
            value: state.filter,
            options: [
              (
                value: ComicFollowFilter.all,
                label: t.comicFollow.all,
                icon: Icons.list_alt_rounded,
              ),
              (
                value: ComicFollowFilter.unread,
                label: t.comicFollow.unread,
                icon: Icons.fiber_new_outlined,
              ),
            ],
            onChanged: notifier.setFilter,
          ),
          const Spacer(),
          CommonPopupBox<void>(
            targetBuilder: (open) => Material(
              type: MaterialType.transparency,
              child: InkWell(
                onTap: open,
                borderRadius: BorderRadius.circular(12),
                child: Tooltip(
                  message: t.comicFollow.sort,
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          state.sort == ComicFollowSort.lastRead
                              ? t.comicFollow.lastRead
                              : t.comicFollow.lastUpdate,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant,
                              ),
                        ),
                        const SizedBox(width: 4),
                        const GlyphIcon(AppGlyphs.sort, size: 18),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            // 排序键各带一颗：最后阅读 = 历史，最近更新 = 日期
            // （与文件管理器排序菜单里「修改日期」那颗同一语义）。
            popupBuilder: (_) => CommonPopupMenu(
              items: [
                CommonPopupMenuItem(
                  label: t.comicFollow.lastRead,
                  glyph: AppGlyphs.history,
                  checked: state.sort == ComicFollowSort.lastRead,
                  onPressed: () => notifier.setSort(ComicFollowSort.lastRead),
                ),
                CommonPopupMenuItem(
                  label: t.comicFollow.lastUpdate,
                  glyph: AppGlyphs.calendar,
                  checked: state.sort == ComicFollowSort.update,
                  onPressed: () => notifier.setSort(ComicFollowSort.update),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 单列列表：下拉刷新。
class _FollowList extends ConsumerWidget {
  const _FollowList({required this.items});

  final List<ComicFollow> items;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(comicFollowNotifierProvider);
    return RefreshIndicator(
      onRefresh: () => ref
          .read(comicFollowNotifierProvider.notifier)
          .checkUpdates(userInitiated: true),
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 2, 16, 88),
        itemCount: items.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (context, index) {
          final follow = items[index];
          return _FollowCard(
            key: ValueKey(follow.uniqueKey),
            follow: follow,
            history: state.historyFor(follow),
            hasUnreadUpdate: state.hasUnreadUpdate(follow),
            unreadChapterCount: state.unreadChapterCount(follow),
          );
        },
      ),
    );
  }
}

/// 新版列表卡片：封面 + 标题 + 来源/作者 + 进度条 + 最新/在读 + 底行时间。
/// 追更页卡片封面上的「直接阅读」叠层。
///
/// 走的是与卡片族同一套口径：用户的总开关（设置 → 书架 → 卡片角标 → 阅读按钮）
/// 关掉就不画，起读入口也是同一个 `startComicQuickRead`（有进度就续读）。
/// 圆圈直径不写死，交给 `ComicReadButton` 按封面盒子短边算。
Widget? _comicFollowReadOverlay(BuildContext context, ComicFollow follow) {
  if (!comicCardSetting.readButtonEnabled) return null;
  return Positioned.fill(
    child: ComicReadButton(
      onTap: () => startComicQuickRead(
        context,
        comicId: follow.comicId,
        from: follow.source,
      ),
    ),
  );
}

class _FollowCard extends ConsumerWidget {
  const _FollowCard({
    super.key,
    required this.follow,
    required this.history,
    required this.hasUnreadUpdate,
    required this.unreadChapterCount,
  });

  final ComicFollow follow;
  final UnifiedComicHistory? history;
  final bool hasUnreadUpdate;
  final int unreadChapterCount;

  static const _coverWidth = 84.0;
  static const _coverHeight = 112.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.calm;
    final scheme = Theme.of(context).colorScheme;
    final cover = resolveFollowCover(follow);

    return Dismissible(
      key: ValueKey('dismiss-${follow.uniqueKey}'),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 22),
        decoration: BoxDecoration(
          color: c.dangerSoft,
          borderRadius: BorderRadius.circular(18),
        ),
        child: GlyphIcon(AppGlyphs.delete, color: scheme.onErrorContainer),
      ),
      confirmDismiss: (_) => _askUnfollow(context),
      onDismissed: (_) => _removeFollow(context, ref),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => _openDetail(context, ref),
          onLongPress: () => _onLongPress(context, ref),
          child: CalmCard(
            padding: EdgeInsets.zero,
            color: hasUnreadUpdate
                ? scheme.primaryContainer.withValues(alpha: 0.35)
                : scheme.surfaceContainerLow,
            radius: 16,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Stack(
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildCover(context, cover),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _buildTitleRow(context),
                              const SizedBox(height: 4),
                              _buildSourceLine(context, ref),
                              const SizedBox(height: 8),
                              _buildProgress(context),
                              const SizedBox(height: 8),
                              _buildLatestLine(context, ref),
                              const SizedBox(height: 2),
                              _buildReadingLine(context),
                              const SizedBox(height: 6),
                              _buildBottomRow(context, ref),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  // 未读更新：左侧 3px 柔和主色竖条，替代厚重描边。
                  if (hasUnreadUpdate)
                    Positioned(
                      left: 0,
                      top: 0,
                      bottom: 0,
                      width: 3,
                      child: ColoredBox(color: c.accent),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// 长按走“菜单式”二次确认：先弹取消追更确认框，确认后真正移除并 toast。
  Future<void> _onLongPress(BuildContext context, WidgetRef ref) async {
    final confirmed = await _askUnfollow(context);
    if (confirmed == true && context.mounted) {
      await _removeFollow(context, ref);
    }
  }

  Widget _buildCover(BuildContext context, UnifiedComicCover cover) {
    return Padding(
      padding: const EdgeInsets.all(8),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: SizedBox(
          width: _coverWidth,
          height: _coverHeight,
          child: Stack(
            fit: StackFit.expand,
            children: [
              CoverWidget(
                fileServer: cover.url,
                path: cover.cachePath,
                id: follow.comicId,
                pictureType: PictureType.cover,
                from: follow.source,
                roundedCorner: false,
                width: _coverWidth,
                height: _coverHeight,
              ),
              ?_comicFollowReadOverlay(context, follow),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTitleRow(BuildContext context) {
    final c = context.calm;
    final m = context.calmMetrics;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Text(
            follow.title,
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
        ),
        if (hasUnreadUpdate) ...[
          const SizedBox(width: 8),
          CalmBadge(
            label: t.comicFollow.newChaptersShort(diff: unreadChapterCount),
            tone: CalmBadgeTone.accent,
            dot: true,
          ),
        ],
      ],
    );
  }

  /// 来源插件名 + 作者，插件名走全局 cubit 的 infos，热切换。
  Widget _buildSourceLine(BuildContext context, WidgetRef ref) {
    final c = context.calm;
    final m = context.calmMetrics;
    final scheme = Theme.of(context).colorScheme;
    final pluginLabel = ref.watch(
      pluginRegistryProvider.select(
        (registry) => registry.pluginName(follow.source),
      ),
    );
    final parts = [
      if (pluginLabel.isNotEmpty) pluginLabel,
      ?parseFollowCreatorName(follow.creator),
    ];
    if (parts.isEmpty) {
      return const SizedBox.shrink();
    }
    return Row(
      children: [
        GlyphIcon(AppGlyphs.globe, size: 13, color: scheme.outline),
        const SizedBox(width: 4),
        Expanded(
          child: Text(
            parts.join(' · '),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textHeightBehavior: kCalmTextHeightBehavior,
            strutStyle: calmStrut(m.caption),
            style: TextStyle(
              fontSize: m.caption,
              color: c.text2,
              height: 1.2,
              leadingDistribution: TextLeadingDistribution.even,
            ),
          ),
        ),
      ],
    );
  }

  /// 阅读进度条：读到 order / 最新总数。
  Widget _buildProgress(BuildContext context) {
    final c = context.calm;
    final m = context.calmMetrics;
    final readOrder = history?.chapterOrder ?? 0;
    final total = follow.detectedChapterCount;
    final progress = followReadProgress(
      readOrder: readOrder,
      detectedTotal: total,
    );
    final label = readOrder > 0
        ? t.comicFollow.readProgress(read: readOrder, total: total)
        : t.comicFollow.readProgressUnknown(total: total);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CalmProgressBar(
          value: total > 0 ? progress : null,
          height: 4,
          color: hasUnreadUpdate ? c.accent : c.borderStrong,
        ),
        const SizedBox(height: 4),
        Text(
          label,
          textHeightBehavior: kCalmTextHeightBehavior,
          strutStyle: calmStrut(m.micro),
          style: TextStyle(
            fontSize: m.micro,
            color: c.text3,
            height: 1.2,
            leadingDistribution: TextLeadingDistribution.even,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }

  Widget _buildLatestLine(BuildContext context, WidgetRef ref) {
    final c = context.calm;
    final m = context.calmMetrics;
    final scheme = Theme.of(context).colorScheme;
    if (follow.lastCheckFailed) {
      return GestureDetector(
        onTap: () => _retry(context, ref),
        child: Row(
          children: [
            GlyphIcon(AppGlyphs.error, size: 14, color: scheme.error),
            const SizedBox(width: 4),
            Expanded(
              child: Text(
                t.comicFollow.checkFailedTapRetry,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textHeightBehavior: kCalmTextHeightBehavior,
                strutStyle: calmStrut(m.caption),
                style: TextStyle(
                  fontSize: m.caption,
                  color: c.danger,
                  fontWeight: FontWeight.w600,
                  height: 1.2,
                  leadingDistribution: TextLeadingDistribution.even,
                ),
              ),
            ),
          ],
        ),
      );
    }
    final title = follow.detectedChapterTitle.trim();
    final latest = title.isEmpty
        ? t.comicFollow.latestCount(count: follow.detectedChapterCount)
        : t.comicFollow.latestChapter(
            count: follow.detectedChapterCount,
            chapter: title,
          );
    return Row(
      children: [
        GlyphIcon(
          hasUnreadUpdate ? AppGlyphs.sparkle : AppGlyphs.checkCircle,
          size: 14,
          color: hasUnreadUpdate ? scheme.primary : scheme.outline,
        ),
        const SizedBox(width: 4),
        Expanded(
          child: Text(
            latest,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textHeightBehavior: kCalmTextHeightBehavior,
            strutStyle: calmStrut(m.caption),
            style: TextStyle(
              fontSize: m.caption,
              color: hasUnreadUpdate ? c.text : c.text2,
              fontWeight: hasUnreadUpdate ? FontWeight.w600 : FontWeight.normal,
              height: 1.2,
              leadingDistribution: TextLeadingDistribution.even,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildReadingLine(BuildContext context) {
    final c = context.calm;
    final m = context.calmMetrics;
    final scheme = Theme.of(context).colorScheme;
    final chapter = history?.chapterTitle.trim() ?? '';
    final label = chapter.isEmpty
        ? t.comicFollow.notRead
        : t.comicFollow.lastReadChapter(chapter: chapter);
    return Row(
      children: [
        GlyphIcon(AppGlyphs.history, size: 14, color: scheme.outline),
        const SizedBox(width: 4),
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textHeightBehavior: kCalmTextHeightBehavior,
            strutStyle: calmStrut(m.caption),
            style: TextStyle(
              fontSize: m.caption,
              color: c.text2,
              height: 1.2,
              leadingDistribution: TextLeadingDistribution.even,
            ),
          ),
        ),
      ],
    );
  }

  /// 底行：相对更新时间 + 相对上次阅读；失败时重试按钮。
  /// 需要 context 触发 cubit 单项检测：旧 _retry 是无 context 的空实现。
  Widget _buildBottomRow(BuildContext context, WidgetRef ref) {
    final c = context.calm;
    final m = context.calmMetrics;
    return Row(
      children: [
        Expanded(
          child: Text(
            _relativeUpdate(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textHeightBehavior: kCalmTextHeightBehavior,
            strutStyle: calmStrut(m.micro),
            style: TextStyle(
              fontSize: m.micro,
              color: c.text3,
              height: 1.2,
              leadingDistribution: TextLeadingDistribution.even,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
        if (history?.chapterTitle.trim().isNotEmpty == true)
          Text(
            _relativeRead(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textHeightBehavior: kCalmTextHeightBehavior,
            strutStyle: calmStrut(m.micro),
            style: TextStyle(
              fontSize: m.micro,
              color: c.text3,
              height: 1.2,
              leadingDistribution: TextLeadingDistribution.even,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        if (follow.lastCheckFailed) ...[
          const SizedBox(width: 6),
          CalmButton(
            label: t.comicFollow.retry,
            icon: Icons.refresh_rounded,
            size: CalmButtonSize.xs,
            variant: CalmButtonVariant.tonal,
            onPressed: () => _retry(context, ref),
          ),
        ],
      ],
    );
  }

  String _relativeUpdate() {
    final diff = DateTime.now().toLocal().difference(
      follow.updateTime.toLocal(),
    );
    if (diff.inMinutes < 1) {
      return t.comicFollow.updatedJustNow;
    }
    if (diff.inHours < 1) {
      return t.comicFollow.updatedMinutesAgo(minutes: diff.inMinutes);
    }
    if (diff.inDays < 1) {
      return t.comicFollow.updatedHoursAgo(hours: diff.inHours);
    }
    return t.comicFollow.updatedDaysAgo(days: diff.inDays);
  }

  String _relativeRead() {
    final lastRead = history?.lastReadAt;
    if (lastRead == null) {
      return '';
    }
    final diff = DateTime.now().toLocal().difference(lastRead.toLocal());
    if (diff.inMinutes < 1) {
      return t.comicFollow.lastReadJustNow;
    }
    if (diff.inHours < 1) {
      return t.comicFollow.lastReadMinutesAgo(minutes: diff.inMinutes);
    }
    if (diff.inDays < 1) {
      return t.comicFollow.lastReadHoursAgo(hours: diff.inHours);
    }
    return t.comicFollow.lastReadDaysAgo(days: diff.inDays);
  }

  Future<void> _openDetail(BuildContext context, WidgetRef ref) async {
    await context.pushRoute(
      ComicInfoRoute(
        comicId: follow.comicId,
        from: follow.source,
        type: ComicEntryType.normal,
      ),
    );
    if (context.mounted) {
      await ref.read(comicFollowNotifierProvider.notifier).refreshHistories();
    }
  }

  /// 单项重试：失败状态由 notifier 写回，并按用户主动操作发出通知。
  Future<void> _retry(BuildContext context, WidgetRef ref) {
    return ref
        .read(comicFollowNotifierProvider.notifier)
        .checkUpdateForItem(follow);
  }

  Future<bool?> _askUnfollow(BuildContext context) {
    return showPopupPanel<bool>(
      context: context,
      presentation: PopupPresentation.modal,
      builder: (dialogContext) => PopupPanel(
        title: Text(t.comicFollow.unfollow),
        content: Text(t.comicFollow.unfollowConfirm(title: follow.title)),
        actions: [
          TextButton(
            onPressed: () => dialogContext.pop(false),
            child: Text(t.common.cancel),
          ),
          TextButton(
            onPressed: () => dialogContext.pop(true),
            child: Text(t.common.ok),
          ),
        ],
      ),
    );
  }

  Future<void> _removeFollow(BuildContext context, WidgetRef ref) async {
    await ref
        .read(comicFollowNotifierProvider.notifier)
        .removeFollow(follow.source, follow.comicId);
    showSuccessToast(t.comicFollow.unfollowed);
  }
}
