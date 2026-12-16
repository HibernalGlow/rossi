import 'package:material_ui/material_ui.dart';
import 'package:zephyr/widgets/comic_cover_transition.dart';
import 'package:zephyr/widgets/comic_simplify_entry/comic_simplify_entry_grid.dart';
import 'package:zephyr/widgets/comic_simplify_entry/comic_simplify_entry_info.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/type/enum.dart';
import 'package:zephyr/ui/components/calm_scroll.dart';
import 'package:venire_design_system/venire_design_system.dart';

class PluginComicGridSliver extends StatelessWidget {
  const PluginComicGridSliver({
    super.key,
    required this.entries,
    this.type = ComicEntryType.normal,
    this.refresh,
    this.onDeleteSuccess,
    required this.hasReachedMax,
    required this.isLoadingMore,
    required this.loadMoreFailed,
    required this.onRetryLoadMore,
    required this.onLoadMore,
    this.controller,
    this.physics,
    this.shrinkWrap = false,
    this.onEntryTap,
    this.onEntryLongPress,
    this.onEntrySecondaryTapDown,
    this.isEntrySelected,
    this.selectionMode = false,
    this.highlightEntryId,
    this.dimOthers = true,
    this.collectionTargetId,
    this.collectionTargetName,
    this.detailed = false,
    this.bottomPadding = 0,
  });

  final List<ComicSimplifyEntryInfo> entries;
  final ComicEntryType type;
  final VoidCallback? refresh;
  final ValueChanged<String>? onDeleteSuccess;
  final bool hasReachedMax;
  final bool isLoadingMore;
  final bool loadMoreFailed;
  final VoidCallback onRetryLoadMore;
  final VoidCallback onLoadMore;
  final ScrollController? controller;
  final ScrollPhysics? physics;
  final bool shrinkWrap;
  final ValueChanged<ComicSimplifyEntryInfo>? onEntryTap;
  final void Function(
    ComicSimplifyEntryInfo info,
    LongPressStartDetails details,
  )?
  onEntryLongPress;
  final void Function(ComicSimplifyEntryInfo info, TapDownDetails details)?
  onEntrySecondaryTapDown;
  final bool Function(ComicSimplifyEntryInfo entry)? isEntrySelected;
  final bool selectionMode;
  final String? highlightEntryId;
  final bool dimOthers;
  final String? collectionTargetId;
  final String? collectionTargetName;
  final bool detailed;
  final double bottomPadding;

  @override
  Widget build(BuildContext context) {
    final view = CustomScrollView(
      controller: controller,
      physics: physics,
      shrinkWrap: shrinkWrap,
      slivers: [
        BaseComicGridSliver(
          entries: entries,
          type: type,
          refresh: refresh,
          onDeleteSuccess: onDeleteSuccess,
          onEntryTap: onEntryTap,
          onEntryLongPress: onEntryLongPress,
          onEntrySecondaryTapDown: onEntrySecondaryTapDown,
          isEntrySelected: isEntrySelected,
          selectionMode: selectionMode,
          highlightEntryId: highlightEntryId,
          dimOthers: dimOthers,
          detailed: detailed,
          collectionTargetId: collectionTargetId,
          collectionTargetName: collectionTargetName,
        ),
        if (hasReachedMax)
          SliverToBoxAdapter(
            child: CalmBottomLoader(
              status: CalmBottomLoaderStatus.noMore,
              noMoreText: t.oldHome.noMore,
            ),
          ),
        if (isLoadingMore)
          SliverToBoxAdapter(
            child: CalmBottomLoader(status: CalmBottomLoaderStatus.loading),
          ),
        if (loadMoreFailed)
          SliverToBoxAdapter(
            child: CalmBottomLoader(
              status: CalmBottomLoaderStatus.error,
              errorText: t.oldHome.loadMoreFailed,
              onRetry: onRetryLoadMore,
            ),
          ),
        if (!hasReachedMax && !isLoadingMore && !loadMoreFailed)
          SliverToBoxAdapter(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 14, top: 6),
                child: CalmButton(
                  label: t.oldHome.loadMore,
                  icon: Icons.keyboard_arrow_down_rounded,
                  variant: CalmButtonVariant.ghost,
                  size: CalmButtonSize.sm,
                  onPressed: onLoadMore,
                ),
              ),
            ),
          ),
        if (bottomPadding > 0)
          SliverToBoxAdapter(child: SizedBox(height: bottomPadding)),
      ],
    );
    return ComicCoverSurface(
      child: controller == null ? view.withWindowsWheel() : view,
    );
  }
}
