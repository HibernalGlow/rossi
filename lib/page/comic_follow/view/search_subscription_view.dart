import 'package:auto_route/auto_route.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/config/router/router.gr.dart';
import 'package:zephyr/provider/plugin_registry_provider.dart';
import 'package:zephyr/provider/search_subscription_provider.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/object_box/model.dart';
import 'package:zephyr/page/comic_follow/view/search_subscription_display.dart';
import 'package:zephyr/page/search/cubit/search_cubit.dart';
import 'package:zephyr/page/search_result/bloc/search_bloc.dart';
import 'package:zephyr/type/enum.dart';
import 'package:zephyr/ui/components/calm_scroll.dart';
import 'package:venire_design_system/venire_design_system.dart';
import 'package:zephyr/widgets/comic_entry/models/models.dart';
import 'package:zephyr/widgets/comic_simplify_entry/cover.dart';
import 'package:zephyr/widgets/error_view.dart';
import 'package:zephyr/widgets/toast.dart';

/// 搜索订阅列表：摘要条 + 筛选行 + 单列卡片。
///
/// 由 [ComicFollowPage] 的顶层切换器挂载，`query` 来自
/// `SearchableListScaffold` 的原位搜索框。
class SearchSubscriptionView extends ConsumerWidget {
  const SearchSubscriptionView({super.key, this.query = ''});

  final String query;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(searchSubscriptionNotifierProvider);
    switch (state.status) {
      case SearchSubscriptionStatus.initial:
      case SearchSubscriptionStatus.loading:
        return const Center(child: CalmLoading());
      case SearchSubscriptionStatus.failure:
        return ErrorView(
          errorMessage: t.searchSubscription.loadFailed(result: state.result),
          onRetry: () => ref
              .read(searchSubscriptionNotifierProvider.notifier)
              .loadFromDatabase(),
        );
      case SearchSubscriptionStatus.success:
        if (state.items.where((item) => !item.deleted).isEmpty) {
          return _buildEmptyView(context);
        }
        return _buildContent(context, ref, state);
    }
  }

  Widget _buildEmptyView(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: CalmEmptyState(
            icon: Icons.manage_search_rounded,
            title: t.searchSubscription.empty,
            subtitle: t.searchSubscription.emptyHint,
          ),
        ),
      ),
    );
  }

  Widget _buildContent(
    BuildContext context,
    WidgetRef ref,
    SearchSubscriptionState state,
  ) {
    return DefaultTabController(
      length: SearchSubscriptionFilter.values.length,
      initialIndex: state.filter.index,
      child: Builder(
        builder: (context) {
          final controller = DefaultTabController.of(context);
          return Column(
            children: [
              _SummaryBar(state: state),
              _FilterRow(state: state, controller: controller),
              Expanded(
                child: TabBarView(
                  controller: controller,
                  physics: const NeverScrollableScrollPhysics(),
                  children: [
                    for (final filter in SearchSubscriptionFilter.values)
                      Builder(
                        builder: (context) =>
                            _buildList(context, ref, state, filter),
                      ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildList(
    BuildContext context,
    WidgetRef ref,
    SearchSubscriptionState state,
    SearchSubscriptionFilter filter,
  ) {
    final items = state.copyWith(filter: filter).visibleItems(query);
    if (items.isEmpty) {
      if (query.trim().isNotEmpty) {
        return Center(
          child: CalmEmptyState(
            icon: Icons.search_off_rounded,
            title: t.search.noResults,
          ),
        );
      }
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: CalmEmptyState(
              icon: Icons.check_circle_outline_rounded,
              title: t.searchSubscription.noUnread,
              action: CalmButton(
                label: t.searchSubscription.showAll,
                icon: Icons.done_all_rounded,
                variant: CalmButtonVariant.tonal,
                onPressed: () => ref
                    .read(searchSubscriptionNotifierProvider.notifier)
                    .setFilter(SearchSubscriptionFilter.all),
              ),
            ),
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () =>
          ref.read(searchSubscriptionNotifierProvider.notifier).checkUpdates(),
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 2, 16, 88),
        itemCount: items.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (context, index) {
          final subscription = items[index];
          return _SubscriptionCard(
            key: ValueKey(subscription.uniqueKey),
            subscription: subscription,
          );
        },
      ).withWindowsWheel(),
    );
  }
}

/// 顶部摘要条：未读订阅数 + 最近检测时间 + 全部已读 + 刷新检测。
class _SummaryBar extends ConsumerWidget {
  const _SummaryBar({required this.state});

  final SearchSubscriptionState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.calm;
    final m = context.calmMetrics;
    final unread = state.updateCount;
    final title = unread == 1
        ? t.searchSubscription.updatedSingle
        : unread > 1
        ? t.searchSubscription.updatedMultiple(count: unread)
        : t.searchSubscription.noUnread;
    final lastCheck = state.lastCheckTime;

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
                    : Icons.manage_search_rounded,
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
                        : lastCheck == null
                        ? t.searchSubscription.neverChecked
                        : t.searchSubscription.checkTime(
                            time: formatSearchSubscriptionTime(lastCheck),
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
              const SizedBox(width: 6),
              CalmIconButton(
                icon: Icons.done_all_rounded,
                tooltip: t.searchSubscription.markAllReadHint,
                onPressed: () => _markAllAsRead(context, ref),
              ),
            ],
            const SizedBox(width: 6),
            CalmIconButton(
              icon: Icons.refresh_rounded,
              tooltip: t.searchSubscription.refreshHint,
              onPressed: state.isCheckingUpdates
                  ? null
                  : () => ref
                        .read(searchSubscriptionNotifierProvider.notifier)
                        .checkUpdates(),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _markAllAsRead(BuildContext context, WidgetRef ref) async {
    await ref.read(searchSubscriptionNotifierProvider.notifier).markAllAsRead();
    if (context.mounted) {
      showSuccessToast(t.searchSubscription.markAllReadDone);
    }
  }
}

/// 筛选行：全部 / 有更新未读 胶囊分段控件 + 排序菜单。
class _FilterRow extends ConsumerWidget {
  const _FilterRow({required this.state, required this.controller});

  final TabController controller;
  final SearchSubscriptionState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(searchSubscriptionNotifierProvider.notifier);
    final sortLabel = switch (state.sort) {
      SearchSubscriptionSort.recentCheck =>
        t.searchSubscription.sortRecentCheck,
      SearchSubscriptionSort.recentUpdate =>
        t.searchSubscription.sortRecentUpdate,
      SearchSubscriptionSort.subscribed => t.searchSubscription.sortSubscribed,
    };

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
      child: Row(
        children: [
          CalmSegmentedControl<SearchSubscriptionFilter>(
            value: state.filter,
            options: [
              (
                value: SearchSubscriptionFilter.all,
                label: t.searchSubscription.all,
                icon: Icons.list_alt_rounded,
              ),
              (
                value: SearchSubscriptionFilter.unread,
                label: t.searchSubscription.unread,
                icon: Icons.fiber_new_outlined,
              ),
            ],
            onChanged: (value) {
              notifier.setFilter(value);
              controller.animateTo(value.index);
            },
          ),
          const Spacer(),
          CalmPopupMenuButton<SearchSubscriptionSort>(
            entries: [
              CalmPopupMenuEntry.item(
                value: SearchSubscriptionSort.recentCheck,
                label: t.searchSubscription.sortRecentCheck,
                icon: Icons.update_rounded,
              ),
              CalmPopupMenuEntry.item(
                value: SearchSubscriptionSort.recentUpdate,
                label: t.searchSubscription.sortRecentUpdate,
                icon: Icons.fiber_new_outlined,
              ),
              CalmPopupMenuEntry.item(
                value: SearchSubscriptionSort.subscribed,
                label: t.searchSubscription.sortSubscribed,
                icon: Icons.bookmark_added_outlined,
              ),
            ],
            onSelected: notifier.setSort,
            child: CalmButton(
              label: sortLabel,
              icon: Icons.sort_rounded,
              variant: CalmButtonVariant.ghost,
              size: CalmButtonSize.xs,
            ),
          ),
        ],
      ),
    );
  }
}

/// 单条订阅卡片：封面 + 标题 + 插件 + 最新一本 + 红点 + 时间 + 单条刷新 + 删除。
class _SubscriptionCard extends ConsumerWidget {
  const _SubscriptionCard({super.key, required this.subscription});

  final SearchSubscription subscription;

  static const _coverWidth = 84.0;
  static const _coverHeight = 112.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.calm;
    final hasUpdate = hasSearchSubscriptionUpdate(subscription);
    final unreadChapters = searchSubscriptionUnreadChapters(subscription);
    final cover = resolveSearchSubscriptionCover(subscription);

    return Consumer(
      builder: (context, ref, _) {
        final pluginName = ref.watch(
          pluginRegistryProvider.select(
            (registry) => registry.pluginName(subscription.source),
          ),
        );
        final title = resolveSearchSubscriptionTitle(
          subscription,
          pluginName: pluginName,
          emptyLabel: t.searchSubscription.title,
        );

        return Dismissible(
          key: ValueKey('dismiss-${subscription.uniqueKey}'),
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
          confirmDismiss: (_) => _askUnsubscribe(context, title),
          onDismissed: (_) => _remove(context, ref),
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => _openSearchResult(context),
              onLongPress: () => _confirmAndRemove(context, ref, title),
              child: CalmCard(
                padding: EdgeInsets.zero,
                color: hasUpdate
                    ? Color.alphaBlend(
                        c.accent.withValues(alpha: 0.05),
                        c.surface,
                      )
                    : c.surface,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: Stack(
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildCover(context, cover),
                          Expanded(
                            child: ConstrainedBox(
                              // 右侧内容较少时对齐封面高度（112 + 上下各 8），让底行贴底，
                              // 避免刷新 / 删除按钮悬在卡片中间。
                              constraints: const BoxConstraints(
                                minHeight: _coverHeight + 16,
                              ),
                              child: Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  12,
                                  10,
                                  12,
                                  8,
                                ),
                                child: Column(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        _buildTitleRow(
                                          context,
                                          title: title,
                                          hasUpdate: hasUpdate,
                                          unreadChapters: unreadChapters,
                                        ),
                                        const SizedBox(height: 4),
                                        _buildSourceLine(context, pluginName),
                                        const SizedBox(height: 8),
                                        _buildLatestLine(
                                          context,
                                          ref,
                                          hasUpdate: hasUpdate,
                                        ),
                                      ],
                                    ),
                                    Padding(
                                      padding: const EdgeInsets.only(top: 6),
                                      child: _buildBottomRow(context, ref),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (hasUpdate)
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
      },
    );
  }

  Widget _buildCover(BuildContext context, UnifiedComicCover cover) {
    final c = context.calm;
    final hasCover = cover.url.trim().isNotEmpty;
    return Padding(
      padding: const EdgeInsets.all(8),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: hasCover
            ? CoverWidget(
                fileServer: cover.url,
                path: cover.cachePath,
                id: cover.id,
                pictureType: PictureType.cover,
                from: subscription.source,
                roundedCorner: false,
                width: _coverWidth,
                height: _coverHeight,
              )
            : Container(
                width: _coverWidth,
                height: _coverHeight,
                alignment: Alignment.center,
                color: c.surface2,
                child: Icon(
                  Icons.manage_search_rounded,
                  size: 26,
                  color: c.text3,
                ),
              ),
      ),
    );
  }

  Widget _buildTitleRow(
    BuildContext context, {
    required String title,
    required bool hasUpdate,
    required int unreadChapters,
  }) {
    final c = context.calm;
    final m = context.calmMetrics;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Text(
            title,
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
        if (hasUpdate) ...[
          const SizedBox(width: 8),
          CalmBadge(
            label: unreadChapters > 0
                ? t.searchSubscription.unreadCountBadge(count: unreadChapters)
                : t.searchSubscription.updatedBadge,
            tone: CalmBadgeTone.accent,
            dot: true,
          ),
        ],
      ],
    );
  }

  Widget _buildSourceLine(BuildContext context, String pluginName) {
    final c = context.calm;
    final m = context.calmMetrics;
    final label = pluginName.trim().isEmpty
        ? subscription.source.trim()
        : pluginName.trim();
    if (label.isEmpty) return const SizedBox.shrink();
    return Row(
      children: [
        Icon(Icons.source_outlined, size: m.isMobile ? 16 : 12, color: c.text3),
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

  Widget _buildLatestLine(
    BuildContext context,
    WidgetRef ref, {
    required bool hasUpdate,
  }) {
    final c = context.calm;
    final m = context.calmMetrics;
    if (subscription.lastCheckFailed) {
      return GestureDetector(
        onTap: () => _refreshSingle(context, ref),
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
                t.searchSubscription.checkFailedTapRetry,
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

    final latestTitle = subscription.detectedFirstComicTitle.trim();
    final chapters = subscription.detectedFirstChapterCount > 0
        ? '${subscription.detectedFirstChapterCount}'
              '${t.searchSubscription.chapterUnit}'
        : '';
    final label = [
      latestTitle,
      chapters,
    ].where((e) => e.isNotEmpty).join(' · ');
    return Row(
      children: [
        Icon(
          hasUpdate
              ? Icons.fiber_new_outlined
              : Icons.check_circle_outline_rounded,
          size: m.isMobile ? 17 : 13,
          color: hasUpdate ? c.accent : c.text3,
        ),
        const SizedBox(width: 4),
        Expanded(
          child: Text(
            label.isEmpty ? t.searchSubscription.neverChecked : label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textHeightBehavior: kCalmTextHeightBehavior,
            strutStyle: calmStrut(m.caption),
            style: TextStyle(
              fontSize: m.caption,
              color: hasUpdate ? c.text : c.text2,
              fontWeight: hasUpdate ? FontWeight.w600 : FontWeight.normal,
              height: 1.2,
              leadingDistribution: TextLeadingDistribution.even,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildBottomRow(BuildContext context, WidgetRef ref) {
    final c = context.calm;
    final m = context.calmMetrics;
    return Row(
      children: [
        Expanded(
          child: Text(
            _relativeCheck(),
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
        const SizedBox(width: 8),
        CalmIconButton(
          icon: Icons.refresh_rounded,
          tooltip: t.searchSubscription.refreshHint,
          size: m.isMobile ? 34 : 30,
          iconSize: m.isMobile ? 18 : 15,
          onPressed: () => _refreshSingle(context, ref),
        ),
        const SizedBox(width: 8),
        CalmIconButton(
          icon: Icons.delete_outline_rounded,
          tooltip: t.searchSubscription.deleteHint,
          size: m.isMobile ? 34 : 30,
          iconSize: m.isMobile ? 18 : 15,
          onPressed: () => _confirmAndRemove(
            context,
            ref,
            resolveSearchSubscriptionTitle(
              subscription,
              pluginName: '',
              emptyLabel: t.searchSubscription.title,
            ),
          ),
        ),
      ],
    );
  }

  String _relativeCheck() {
    final diff = DateTime.now().toLocal().difference(
      subscription.updateTime.toLocal(),
    );
    if (diff.inMinutes < 1) {
      return t.searchSubscription.checkedJustNow;
    }
    if (diff.inHours < 1) {
      return t.searchSubscription.checkedMinutesAgo(minutes: diff.inMinutes);
    }
    if (diff.inDays < 1) {
      return t.searchSubscription.checkedHoursAgo(hours: diff.inHours);
    }
    return t.searchSubscription.checkedDaysAgo(days: diff.inDays);
  }

  Future<void> _refreshSingle(BuildContext context, WidgetRef ref) async {
    final notifier = ref.read(searchSubscriptionNotifierProvider.notifier);
    await notifier.checkUpdateForItem(subscription);
    if (!context.mounted) return;
    // 以落库后的最新状态为准：失败（插件不可用 / 网络抖动）时给重试提示，
    // 不能报「暂无更新」。
    final latest = notifier.subscriptionFor(subscription.uniqueKey);
    if (latest?.lastCheckFailed == true) {
      showWarningToast(t.searchSubscription.checkFailedTapRetry);
      return;
    }
    showSuccessToast(
      latest?.hasUpdate == true
          ? t.searchSubscription.updatedBadge
          : t.searchSubscription.checkDone,
    );
  }

  Future<void> _confirmAndRemove(
    BuildContext context,
    WidgetRef ref,
    String title,
  ) async {
    final confirmed = await _askUnsubscribe(context, title);
    if (confirmed == true && context.mounted) {
      await _remove(context, ref);
    }
  }

  Future<bool?> _askUnsubscribe(BuildContext context, String title) {
    return showCalmDialog<bool>(
      context,
      title: t.searchSubscription.unsubscribe,
      icon: Icons.delete_outline_rounded,
      tone: CalmTone.danger,
      bodyBuilder: (dialogContext) => Text(
        t.searchSubscription.deleteConfirm(title: title),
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

  Future<void> _remove(BuildContext context, WidgetRef ref) async {
    await ref
        .read(searchSubscriptionNotifierProvider.notifier)
        .removeSubscription(subscription);
    if (context.mounted) {
      showSuccessToast(t.searchSubscription.deleted);
    }
  }

  /// 打开订阅对应的一次搜索：从第 1 页、用干净输入 extern 重放。
  void _openSearchResult(BuildContext context) {
    context.pushRoute(
      SearchResultRoute(
        searchEvent: SearchEvent().copyWith(
          searchStates: SearchStates.initial().copyWith(
            from: subscription.source,
            searchKeyword: subscription.keyword,
            pluginExtern: Map<String, dynamic>.from(subscription.extern),
            inputPluginExtern: Map<String, dynamic>.from(subscription.extern),
          ),
        ),
      ),
    );
  }
}
