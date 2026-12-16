import 'package:auto_route/auto_route.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/widgets/comic_cover_transition.dart';
import 'package:zephyr/config/router/router.gr.dart';
import 'package:zephyr/provider/comic_follow_provider.dart';
import 'package:zephyr/provider/global_setting_provider.dart';
import 'package:zephyr/provider/plugin_registry_provider.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/object_box/model.dart';
import 'package:zephyr/page/comic_follow/view/follow_display.dart';
import 'package:zephyr/page/comic_follow/view/search_subscription_view.dart';
import 'package:zephyr/page/search/widget/searchable_list_scaffold.dart';
import 'package:zephyr/type/enum.dart';
import 'package:zephyr/ui/ui.dart';
import 'package:zephyr/widgets/comic_entry/models/models.dart';
import 'package:zephyr/widgets/comic_simplify_entry/cover.dart';
import 'package:zephyr/widgets/error_view.dart';
import 'package:zephyr/widgets/toast.dart';

@RoutePage()
class ComicFollowPage extends ConsumerStatefulWidget {
  const ComicFollowPage({super.key});

  @override
  ConsumerState<ComicFollowPage> createState() => _ComicFollowPageState();
}

/// 追更页顶层切换：漫画追更 / 搜索订阅。
///
/// 用独立的分段控件而不是嵌套 `TabBarView`：内层「全部 / 未更新」已经有自己的
/// 控制器，再叠一层可滑动 TabBarView 会抢手势。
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
        // 开关在别处被关闭时立即退回漫画追更，避免页面停留在已隐藏的页签。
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

/// 追更 / 搜索订阅两页共用同一个 `SearchableListScaffold`，原位搜索框对当前
/// 页签生效：追更按标题 + 作者过滤，订阅按关键词 + 最新一本标题 + 图源过滤。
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
        if (!showSubscriptionTab) {
          return _ComicFollowTabBody(query: query);
        }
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
                  child: CalmSegmentedTabBar<_FollowTopTab>(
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

/// 漫画追更页：顶部摘要条（更新数 + 检测 + 全部已读）+ 筛选行 + 单列列表。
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
        if (state.items.isEmpty) {
          return _buildEmptyView(context);
        }
        return _buildContent(context, ref, state, query);
    }
  }

  Widget _buildEmptyView(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: CalmEmptyState(
            icon: Icons.notifications_none_outlined,
            title: t.comicFollow.empty,
            subtitle: t.comicFollow.emptyHint,
          ),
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
    return CalmControlledTabs(
      index: state.filter.index,
      length: ComicFollowFilter.values.length,
      builder: (context, controller) => Column(
        children: [
          _SummaryBar(state: state),
          _FilterRow(state: state, controller: controller),
          Expanded(
            child: TabBarView(
              controller: controller,
              physics: const NeverScrollableScrollPhysics(),
              children: [
                for (final filter in ComicFollowFilter.values)
                  Builder(
                    builder: (context) {
                      final items = state
                          .copyWith(filter: filter)
                          .visibleItems(query);
                      if (items.isEmpty && query.isNotEmpty) {
                        return Center(
                          child: CalmEmptyState(
                            icon: Icons.search_off_rounded,
                            title: t.search.noResults,
                          ),
                        );
                      }
                      return items.isEmpty && filter == ComicFollowFilter.unread
                          ? _buildFilteredEmptyView(context, ref)
                          : _FollowList(items: items);
                    },
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilteredEmptyView(BuildContext context, WidgetRef ref) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: CalmEmptyState(
            icon: Icons.check_circle_outline_rounded,
            title: t.comicFollow.noUnread,
            action: CalmButton(
              label: t.comicFollow.showAll,
              icon: Icons.done_all_rounded,
              variant: CalmButtonVariant.tonal,
              onPressed: () => ref
                  .read(comicFollowNotifierProvider.notifier)
                  .setFilter(ComicFollowFilter.all),
            ),
          ),
        ),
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
              child: Icon(
                unread > 0
                    ? Icons.notifications_active_outlined
                    : Icons.notifications_none_outlined,
                size: m.isMobile ? 20 : 17,
                color: unread > 0 ? c.accent : c.text3,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textHeightBehavior: kCalmTextHeightBehavior,
                    strutStyle: calmStrut(m.bodyLarge),
                    style: TextStyle(
                      fontSize: m.bodyLarge,
                      fontWeight: FontWeight.w600,
                      color: c.text,
                      height: 1.2,
                      leadingDistribution: TextLeadingDistribution.even,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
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
            if (!state.isCheckingUpdates && unread > 0) ...[
              const SizedBox(width: 4),
              CalmIconButton(
                icon: Icons.done_all_rounded,
                tooltip: t.comicFollow.markAllReadHint,
                onPressed: () => _markAllAsRead(context, ref),
              ),
            ],
            const SizedBox(width: 2),
            CalmIconButton(
              icon: Icons.refresh_rounded,
              tooltip: t.common.refresh,
              onPressed: state.isCheckingUpdates
                  ? null
                  : () => ref
                        .read(comicFollowNotifierProvider.notifier)
                        .checkUpdates(),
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
  const _FilterRow({required this.state, required this.controller});
  final TabController controller;

  final ComicFollowState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(comicFollowNotifierProvider.notifier);
    final sortLabel = state.sort == ComicFollowSort.lastRead
        ? t.comicFollow.lastRead
        : t.comicFollow.lastUpdate;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
      child: Row(
        children: [
          CalmSegmentedTabBar<ComicFollowFilter>(
            controller: controller,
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
          CalmSortMenu<ComicFollowSort>(
            entries: [
              CalmPopupMenuEntry.item(
                value: ComicFollowSort.lastRead,
                label: t.comicFollow.lastRead,
                icon: Icons.history_rounded,
              ),
              CalmPopupMenuEntry.item(
                value: ComicFollowSort.update,
                label: t.comicFollow.lastUpdate,
                icon: Icons.update_rounded,
              ),
            ],
            onSelected: notifier.setSort,
            label: sortLabel,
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
      onRefresh: () =>
          ref.read(comicFollowNotifierProvider.notifier).checkUpdates(),
      child: ComicCoverSurface(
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
        ).withWindowsWheel(),
      ),
    );
  }
}

/// 新版列表卡片：封面 + 标题 + 来源/作者 + 进度条 + 最新/在读 + 底行时间。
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
        child: Icon(Icons.delete_outline_rounded, color: c.danger),
      ),
      confirmDismiss: (_) => _askUnfollow(context),
      onDismissed: (_) => _removeFollow(ref),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => _openDetail(context, ref),
          onLongPress: () => _onLongPress(context, ref),
          child: CalmCard(
            padding: EdgeInsets.zero,
            color: hasUnreadUpdate
                ? Color.alphaBlend(c.accent.withValues(alpha: 0.05), c.surface)
                : c.surface,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: Stack(
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildCover(cover),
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
      await _removeFollow(ref);
    }
  }

  Widget _buildCover(UnifiedComicCover cover) {
    return Padding(
      padding: const EdgeInsets.all(8),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: CoverWidget(
          fileServer: cover.url,
          path: cover.cachePath,
          id: follow.comicId,
          pictureType: PictureType.cover,
          from: follow.source,
          width: _coverWidth,
          height: _coverHeight,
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

  /// 来源插件名 + 作者，插件名走全局注册表的 infos，热切换。
  Widget _buildSourceLine(BuildContext context, WidgetRef ref) {
    final c = context.calm;
    final m = context.calmMetrics;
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
        Icon(Icons.source_outlined, size: m.isMobile ? 16 : 12, color: c.text3),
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
    if (follow.lastCheckFailed) {
      return GestureDetector(
        onTap: () => _retry(ref),
        child: Row(
          children: [
            Icon(
              Icons.error_outline_rounded,
              size: m.isMobile ? 17 : 13,
              color: c.danger,
            ),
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
        Icon(
          hasUnreadUpdate
              ? Icons.fiber_new_outlined
              : Icons.check_circle_outline_rounded,
          size: m.isMobile ? 17 : 13,
          color: hasUnreadUpdate ? c.accent : c.text3,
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
    final chapter = history?.chapterTitle.trim() ?? '';
    final label = chapter.isEmpty
        ? t.comicFollow.notRead
        : t.comicFollow.lastReadChapter(chapter: chapter);
    return Row(
      children: [
        Icon(Icons.history_rounded, size: m.isMobile ? 17 : 13, color: c.text3),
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
            onPressed: () => _retry(ref),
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
        coverFlight: CoverWidget.flightFrom(context, title: follow.title),
        comicId: follow.comicId,
        from: follow.source,
        type: ComicEntryType.normal,
      ),
    );
    if (context.mounted) {
      await ref.read(comicFollowNotifierProvider.notifier).refreshHistories();
    }
  }

  /// 单项重试：失败由 notifier 写回 lastCheckFailed。
  Future<void> _retry(WidgetRef ref) {
    return ref
        .read(comicFollowNotifierProvider.notifier)
        .checkUpdateForItem(follow);
  }

  Future<bool?> _askUnfollow(BuildContext context) {
    return showCalmDialog<bool>(
      context,
      title: t.comicFollow.unfollow,
      icon: Icons.delete_outline_rounded,
      tone: CalmTone.danger,
      bodyBuilder: (dialogContext) => Text(
        t.comicFollow.unfollowConfirm(title: follow.title),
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
  }

  Future<void> _removeFollow(WidgetRef ref) async {
    await ref
        .read(comicFollowNotifierProvider.notifier)
        .removeFollow(follow.source, follow.comicId);
    showSuccessToast(t.comicFollow.unfollowed);
  }
}
