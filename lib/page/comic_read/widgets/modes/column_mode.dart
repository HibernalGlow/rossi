import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:scrollview_observer/scrollview_observer.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/cubit/comic_read_preference_cubit.dart';
import 'package:zephyr/page/comic_read/controller/reader_volume_controller.dart';
import 'package:zephyr/page/comic_read/cubit/reader_cubit.dart';
import 'package:zephyr/page/comic_read/cubit/reader_presentation_cubit.dart';
import 'package:zephyr/page/comic_read/widgets/layout/read_layout.dart';
import 'package:zephyr/page/comic_read/widgets/modes/read_mode_slot_builder.dart';
import 'package:zephyr/page/comic_read/widgets/modes/read_mode_transition_style.dart';
import 'package:zephyr/page/comic_read/widgets/modes/read_mode_utils.dart';

class ColumnModeWidget extends StatefulWidget {
  final List<ReadModeEntry> entries;
  final bool enableDoublePage;
  final bool isRtl;
  final String comicId;
  final ListObserverController observerController;
  final ScrollController scrollController;
  final String from;
  final ScrollPhysics? parentPhysics;
  final bool disableScroll;
  final bool preserveScrollPhysics;
  final ReaderVolumeController volumeController;
  final ValueChanged<bool> onUserScrollActiveChanged;
  final bool Function()? shouldIgnoreSlotSync;
  final ValueChanged<int> onGlobalSlotChanged;
  final ValueChanged<int> onTransitionAction;

  /// 双页宽页（见开き）独占开关与判定回调。
  final bool soloWidePages;
  final bool Function(int entryIndex)? isWidePageAt;
  final int? anchorEntryIndex;

  const ColumnModeWidget({
    super.key,
    required this.entries,
    required this.enableDoublePage,
    required this.isRtl,
    required this.comicId,
    required this.observerController,
    required this.scrollController,
    required this.from,
    this.parentPhysics,
    this.disableScroll = false,
    this.preserveScrollPhysics = false,
    required this.volumeController,
    required this.onUserScrollActiveChanged,
    this.shouldIgnoreSlotSync,
    required this.onGlobalSlotChanged,
    required this.onTransitionAction,
    this.soloWidePages = false,
    this.isWidePageAt,
    this.anchorEntryIndex,
  });

  @override
  State<ColumnModeWidget> createState() => _ColumnModeWidgetState();
}

class _ColumnModeWidgetState extends State<ColumnModeWidget> {
  bool get _isDoublePage => widget.enableDoublePage;

  List<ReadModeEntry>? _cachedEntries;
  bool? _cachedDoublePage;
  bool? _cachedLeadingBlank;
  bool? _cachedSoloWidePages;
  bool Function(int entryIndex)? _cachedIsWidePageAt;
  int? _cachedAnchorEntryIndex;
  List<ReadModeDoublePageSlot> _cachedDoublePageSlots =
      const <ReadModeDoublePageSlot>[];
  int? _lastObservedSlot;

  List<ReadModeDoublePageSlot> _resolveDoublePageSlots(bool leadingBlank) {
    if (!_isDoublePage) return const <ReadModeDoublePageSlot>[];
    if (identical(_cachedEntries, widget.entries) &&
        _cachedDoublePage == _isDoublePage &&
        _cachedLeadingBlank == leadingBlank &&
        _cachedSoloWidePages == widget.soloWidePages &&
        identical(_cachedIsWidePageAt, widget.isWidePageAt) &&
        _cachedAnchorEntryIndex == widget.anchorEntryIndex) {
      return _cachedDoublePageSlots;
    }
    _cachedEntries = widget.entries;
    _cachedDoublePage = _isDoublePage;
    _cachedLeadingBlank = leadingBlank;
    _cachedSoloWidePages = widget.soloWidePages;
    _cachedIsWidePageAt = widget.isWidePageAt;
    _cachedAnchorEntryIndex = widget.anchorEntryIndex;
    _cachedDoublePageSlots = buildReadModeDoublePageSlots(
      widget.entries,
      insertLeadingBlank: leadingBlank,
      soloWidePages: widget.soloWidePages,
      anchorEntryIndex: widget.anchorEntryIndex,
      isLandscape: widget.soloWidePages ? widget.isWidePageAt : null,
    );
    return _cachedDoublePageSlots;
  }

  @override
  void dispose() {
    widget.onUserScrollActiveChanged(false);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final basePhysics = widget.parentPhysics != null
        ? widget.parentPhysics!.applyTo(const AlwaysScrollableScrollPhysics())
        : const AlwaysScrollableScrollPhysics();
    // 锁定时仍挂父级物理：列表自身不接手势，但手工 drag 进来的
    // 滚动需要父级的边界回弹和松手惯性。
    final physics = !widget.disableScroll
        ? basePhysics
        : widget.preserveScrollPhysics
        ? NeverScrollableScrollPhysics(parent: basePhysics)
        : const NeverScrollableScrollPhysics();

    final readSetting = context.watchEffectiveReadSetting();
    final hideTop = !readSetting.comicReadTopContainer;
    final padding = MediaQuery.paddingOf(context);
    final viewPadding = MediaQuery.viewPaddingOf(context);
    final screenHeight = MediaQuery.sizeOf(context).height;
    final backgroundColor = readSetting.resolveReaderBackgroundColor(
      Theme.of(context).brightness,
    );
    final sidePaddingEnabled = readSetting.sidePaddingEnabled;
    final sidePaddingPercent = readSetting.sidePaddingPercent;
    final topInset = padding.top > 0 ? padding.top : viewPadding.top;
    final bottomInset = padding.bottom > 0
        ? padding.bottom
        : viewPadding.bottom;

    final double topPadding = hideTop ? 0 : topInset;
    final double bottomPadding = bottomInset + 50;
    final presentation = context.select((ReaderPresentationCubit c) => c.state);
    final doublePageSlots = _resolveDoublePageSlots(
      readSetting.doublePageLeadingBlank,
    );
    final slotCount = _isDoublePage
        ? doublePageSlots.length
        : widget.entries.length;

    return LayoutBuilder(
      builder: (context, constraints) {
        final containerWidth = constraints.maxWidth;
        final contentWidth = getConstrainedImageWidth(
          containerWidth: containerWidth,
          enableSidePadding: sidePaddingEnabled,
          sidePaddingPercent: sidePaddingPercent,
        );
        // 条漫里视口高度只喂给 `fit-height` 那一档；其余模式的固定轴是宽度。
        final viewportHeight = constraints.maxHeight > 0
            ? constraints.maxHeight
            : screenHeight;
        const transitionStyle = ReadModeTransitionStyle.column;

        final listView = ListView.builder(
          padding: EdgeInsets.only(top: topPadding, bottom: bottomPadding),
          physics: physics,
          itemCount: slotCount,
          itemBuilder: (ctx, index) => buildReadModeSlot(
            context: ctx,
            slotIndex: index,
            singleItem: _isDoublePage
                ? null
                : ReadModeSlotItem(
                    entryIndex: index,
                    entry: widget.entries[index],
                  ),
            doublePageSlot: _isDoublePage ? doublePageSlots[index] : null,
            axis: ReadModeAxis.column,
            containerWidth: containerWidth,
            contentWidth: contentWidth,
            viewportHeight: viewportHeight,
            presentation: presentation,
            backgroundColor: backgroundColor,
            isRtl: widget.isRtl,
            comicId: widget.comicId,
            from: widget.from,
            onTransitionAction: widget.onTransitionAction,
            transitionStyle: transitionStyle,
          ),
          // Flutter 3.50 推荐 scrollCacheExtent，但 OHOS fork(3.47) 没有；
          // cacheExtent 两端都可用，保留并忽略弃用提示。
          // ignore: deprecated_member_use
          cacheExtent: screenHeight * 2,
          controller: widget.scrollController,
          addRepaintBoundaries: true,
        );

        // 维护"用户正在滚动"标记：仅由真实拖拽（dragDetails 非空）开始，
        // 直到松手后的惯性/回弹完全结束（ScrollEnd）才复位，供自动滚动让位。
        return NotificationListener<ScrollNotification>(
          onNotification: (notification) {
            if (notification is ScrollStartNotification &&
                notification.dragDetails != null) {
              widget.onUserScrollActiveChanged(true);
            } else if (notification is ScrollEndNotification) {
              widget.onUserScrollActiveChanged(false);
            }
            return false;
          },
          child: ListViewObserver(
            controller: widget.observerController,
            onObserve: (resultMap) {
              if (widget.shouldIgnoreSlotSync?.call() ?? false) {
                _lastObservedSlot = null;
                return;
              }
              final all = resultMap.displayingChildIndexList;
              if (all.isEmpty || slotCount <= 0) return;

              final int middleValue = all[all.length ~/ 2];
              final clampedPageIndex = middleValue.clamp(0, slotCount - 1);
              final cubit = context.read<ReaderCubit>();

              if (_lastObservedSlot != clampedPageIndex) {
                _lastObservedSlot = clampedPageIndex;
                widget.onGlobalSlotChanged(clampedPageIndex);
                if (cubit.state.currentSlot != clampedPageIndex) {
                  cubit.updateCurrentSlot(clampedPageIndex);
                }
              }

              if (cubit.state.isMenuVisible) {
                cubit.updateMenuVisible(visible: false);
                widget.volumeController.enableInterception();
              }
            },
            child: listView,
          ),
        );
      },
    );
  }
}
