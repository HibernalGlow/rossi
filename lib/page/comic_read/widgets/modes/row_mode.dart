import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/cubit/comic_read_preference_cubit.dart';
import 'package:zephyr/main.dart';
import 'package:zephyr/page/comic_read/controller/reader_volume_controller.dart';
import 'package:zephyr/page/comic_read/cubit/reader_cubit.dart';
import 'package:zephyr/page/comic_read/cubit/reader_presentation_cubit.dart';
import 'package:zephyr/page/comic_read/method/jump_chapter.dart';
import 'package:zephyr/page/comic_read/method/reader_landscape_split.dart';
import 'package:zephyr/page/comic_read/widgets/dialogs/button_dialog.dart';
import 'package:zephyr/page/comic_read/widgets/layout/read_layout.dart';
import 'package:zephyr/page/comic_read/widgets/modes/read_mode_slot_builder.dart';
import 'package:zephyr/page/comic_read/widgets/modes/read_mode_transition_style.dart';
import 'package:zephyr/page/comic_read/widgets/modes/read_mode_utils.dart';
import 'package:zephyr/service/download/reader_activity_gate.dart';
import 'package:zephyr/service/reader/reader_chapter_jump_preference.dart';
import 'package:zephyr/service/reader/switch_toast_service.dart';
import 'package:zephyr/util/context/context_extensions.dart';
import 'package:zephyr/i18n/strings.g.dart';

class RowModeWidget extends StatefulWidget {
  final List<ReadModeEntry> entries;
  final String comicId;
  final PageController pageController;
  final ScrollPhysics scrollPhysics;
  final VoidCallback? onPageDragStart;
  final String from;
  final JumpChapter jumpChapter;
  final ReaderVolumeController volumeController;
  final bool havePrev;
  final bool haveNext;
  final ValueChanged<int> onGlobalSlotChanged;
  final Future<void> Function()? onEdgePrevious;
  final Future<void> Function()? onEdgeNext;
  final ValueChanged<int> onTransitionAction;

  /// 横长页拆分的判据，由阅读页算好后传下来。
  ///
  /// 不在这里算：`ReaderCubit.totalSlots`（进度条分母）用的是同一份集合，
  /// 两处各算一次就会漂移。默认 `disabled` ⇒ 不传就是拆分前的行为。
  final LandscapeSplitPlan splitPlan;

  /// 双页宽页（见开き）独占开关与判定回调，由阅读页传入以与 Cubit 保持同源。
  final bool soloWidePages;
  final bool Function(int entryIndex)? isWidePageAt;
  final int? anchorEntryIndex;

  const RowModeWidget({
    super.key,
    required this.entries,
    required this.comicId,
    required this.pageController,
    this.scrollPhysics = const BouncingScrollPhysics(),
    this.onPageDragStart,
    required this.from,
    required this.jumpChapter,
    required this.volumeController,
    required this.havePrev,
    required this.haveNext,
    required this.onGlobalSlotChanged,
    this.onEdgePrevious,
    this.onEdgeNext,
    required this.onTransitionAction,
    this.splitPlan = LandscapeSplitPlan.disabled,
    this.soloWidePages = false,
    this.isWidePageAt,
    this.anchorEntryIndex,
  });

  @override
  State<RowModeWidget> createState() => _RowModeWidgetState();
}

class _RowModeWidgetState extends State<RowModeWidget> {
  Timer? _pageChangedTimer;
  bool isJumping = false;

  List<ReadModeEntry>? _cachedEntries;
  bool? _cachedDoublePage;
  bool? _cachedLeadingBlank;
  bool? _cachedSoloWidePages;
  bool Function(int entryIndex)? _cachedIsWidePageAt;
  int? _cachedAnchorEntryIndex;
  LandscapeSplitPlan? _cachedSplitPlan;
  List<ReadModeDoublePageSlot> _cachedDoublePageSlots =
      const <ReadModeDoublePageSlot>[];
  List<ReadModeSlotItem> _cachedSinglePageItems = const <ReadModeSlotItem>[];

  void _ensureSlotCache({
    required bool isDoublePage,
    required bool leadingBlank,
    required LandscapeSplitPlan split,
    required bool soloWidePages,
    required bool Function(int entryIndex)? isWidePageAt,
    required int? anchorEntryIndex,
  }) {
    if (identical(_cachedEntries, widget.entries) &&
        _cachedDoublePage == isDoublePage &&
        _cachedLeadingBlank == leadingBlank &&
        _cachedSoloWidePages == soloWidePages &&
        identical(_cachedIsWidePageAt, isWidePageAt) &&
        _cachedAnchorEntryIndex == anchorEntryIndex &&
        identical(_cachedSplitPlan, split)) {
      return;
    }
    _cachedEntries = widget.entries;
    _cachedDoublePage = isDoublePage;
    _cachedLeadingBlank = leadingBlank;
    _cachedSoloWidePages = soloWidePages;
    _cachedIsWidePageAt = isWidePageAt;
    _cachedAnchorEntryIndex = anchorEntryIndex;
    _cachedSplitPlan = split;
    // 判据为空时连列表展开都不做：`isLandscape: null` 让遍历走原来那条条目序列。
    final isLandscape = split.enabled && !split.isEmpty
        ? split.isSplitAt
        : (soloWidePages ? isWidePageAt : null);
    if (isDoublePage) {
      _cachedDoublePageSlots = buildReadModeDoublePageSlots(
        widget.entries,
        insertLeadingBlank: leadingBlank,
        splitLandscapePages: split.enabled,
        soloWidePages: soloWidePages,
        anchorEntryIndex: anchorEntryIndex,
        direction: split.direction,
        isLandscape: isLandscape,
      );
      _cachedSinglePageItems = const <ReadModeSlotItem>[];
    } else {
      _cachedDoublePageSlots = const <ReadModeDoublePageSlot>[];
      _cachedSinglePageItems = buildReadModeSinglePageSlots(
        widget.entries,
        splitLandscapePages: split.enabled,
        direction: split.direction,
        isLandscape: isLandscape,
      );
    }
  }

  @override
  void dispose() {
    _pageChangedTimer?.cancel();
    ReaderActivityGate.instance.setScrolling(false);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final readSetting = context.watchEffectiveReadSetting();
    final readMode = readSetting.readMode;
    // 顶栏缩放/旋转面板的那一份状态：一个 route 一份，换书即归零。
    final presentation = context.select((ReaderPresentationCubit c) => c.state);
    final isDoublePage = readSetting.doublePageMode;
    final split = widget.splitPlan;
    _ensureSlotCache(
      isDoublePage: isDoublePage,
      leadingBlank: readSetting.doublePageLeadingBlank,
      split: split,
      soloWidePages: widget.soloWidePages,
      isWidePageAt: widget.isWidePageAt,
      anchorEntryIndex: widget.anchorEntryIndex,
    );
    final doublePageSlots = _cachedDoublePageSlots;
    final singlePageItems = _cachedSinglePageItems;
    // 单页原先直接拿 `entries.length` 当槽位数 —— 拆分后一页占两格，
    // 那个写法会让最后一格越界，也会让进度条分母与画面不一致。
    final slotCount = isDoublePage
        ? doublePageSlots.length
        : singlePageItems.length;
    final backgroundColor = readSetting.resolveReaderBackgroundColor(
      Theme.of(context).brightness,
    );
    final jumpChapter = widget.jumpChapter;
    const offset = 4;
    const transitionStyle = ReadModeTransitionStyle.row;

    return NotificationListener<ScrollNotification>(
      onNotification: (ScrollNotification notification) {
        if (notification is ScrollStartNotification &&
            notification.dragDetails != null) {
          ReaderActivityGate.instance.setScrolling(true);
          widget.onPageDragStart?.call();
        } else if (notification is ScrollEndNotification) {
          ReaderActivityGate.instance.setScrolling(false);
        }

        void jumpToPrev() {
          isJumping = true;
          if (widget.onEdgePrevious != null) {
            widget.onEdgePrevious!().whenComplete(() {
              isJumping = false;
            });
            return;
          }
          logger.d("👋 检测到在第一页尝试获取【上一话】 (Overscroll Start)");
          if (!ReaderChapterJumpPreference.confirmBeforeJump.value) {
            jumpChapter.jumpToChapter(context, true).whenComplete(() {
              isJumping = false;
            });
            return;
          }
          buttonDialog(
            context,
            t.reader.jumpToChapterTitle,
            t.reader.jumpToChapterMessage(chapter: t.reader.previousChapter),
          ).then((value) async {
            if (value && context.mounted) {
              await jumpChapter.jumpToChapter(context, true);
            }
            isJumping = false;
          });
        }

        void jumpToNext() {
          isJumping = true;
          if (widget.onEdgeNext != null) {
            widget.onEdgeNext!().whenComplete(() {
              isJumping = false;
            });
            return;
          }
          logger.d("🛑 检测到在最后一页尝试获取【下一话】 (Overscroll End)");
          if (!ReaderChapterJumpPreference.confirmBeforeJump.value) {
            jumpChapter.jumpToChapter(context, false).whenComplete(() {
              isJumping = false;
            });
            return;
          }
          buttonDialog(
            context,
            t.reader.jumpToChapterTitle,
            t.reader.jumpToChapterMessage(chapter: t.reader.nextChapter),
          ).then((value) async {
            if (value && context.mounted) {
              await jumpChapter.jumpToChapter(context, false);
            }
            isJumping = false;
          });
        }

        if (notification is ScrollUpdateNotification && !isJumping) {
          final metrics = notification.metrics;
          final currentPixels = metrics.pixels;
          final maxPixels = metrics.maxScrollExtent;
          final threshold = MediaQuery.sizeOf(context).width / offset;
          final allowBoundarySwitch = readSetting.pageTurnBoundarySwitchChapter;

          if (currentPixels < 0) {
            if (currentPixels < -threshold &&
                allowBoundarySwitch &&
                widget.havePrev) {
              jumpToPrev();
            }
          }

          if (currentPixels > maxPixels) {
            if (currentPixels > maxPixels + threshold) {
              if (allowBoundarySwitch && widget.haveNext) {
                jumpToNext();
              } else {
                // 已到本书最后一页或已关闭翻页末尾切章：越界回弹的每帧都会走到这里，
                // 由 SwitchToastService 内部 500ms 去重压回一条。
                SwitchToastService.instance.notifyLastPage();
              }
            }
          }
        }

        return false;
      },
      child: PageView.custom(
        physics: widget.scrollPhysics,
        reverse: isReverseRowReadMode(readMode),
        controller: widget.pageController,
        onPageChanged: (page) {
          if (context.read<ReaderCubit>().state.isSliderRolling) {
            _pageChangedTimer?.cancel();
            _pageChangedTimer = Timer(const Duration(milliseconds: 100), () {
              _onPageChanged(page);
            });
          } else {
            _onPageChanged(page);
          }
        },
        childrenDelegate: SliverChildBuilderDelegate(
          (context, index) {
            return LayoutBuilder(
              builder: (context, constraints) {
                final pageWidth = constraints.maxWidth;
                final contentWidth = getConstrainedImageWidth(
                  containerWidth: pageWidth,
                  enableSidePadding: readSetting.sidePaddingEnabled,
                  sidePaddingPercent: readSetting.sidePaddingPercent,
                );

                return buildReadModeSlot(
                  context: context,
                  slotIndex: index,
                  singleItem: isDoublePage ? null : singlePageItems[index],
                  doublePageSlot: isDoublePage ? doublePageSlots[index] : null,
                  axis: ReadModeAxis.row,
                  containerWidth: pageWidth,
                  contentWidth: contentWidth,
                  viewportHeight: constraints.maxHeight,
                  presentation: presentation,
                  backgroundColor: backgroundColor,
                  isRtl: isReverseRowReadMode(readMode),
                  comicId: widget.comicId,
                  from: widget.from,
                  onTransitionAction: widget.onTransitionAction,
                  transitionStyle: transitionStyle,
                  seamlessDoublePage:
                      isDoublePage && readSetting.doublePageSeamless,
                );
              },
            );
          },
          childCount: slotCount,
          addAutomaticKeepAlives: false,
          addRepaintBoundaries: true,
        ),
        scrollDirection: Axis.horizontal,
        pageSnapping: true,
        allowImplicitScrolling: true,
        restorationId: null,
        clipBehavior: Clip.none,
        hitTestBehavior: HitTestBehavior.opaque,
        scrollBehavior: const MaterialScrollBehavior(),
        padEnds: true,
      ),
    );
  }

  void _onPageChanged(int page) {
    final cubit = context.read<ReaderCubit>();
    cubit.updateCurrentSlot(page);
    widget.onGlobalSlotChanged(page);
    if (!cubit.state.isComicRolling) {
      final maxIndex = (cubit.state.totalSlots - 1).clamp(
        0,
        double.maxFinite.toInt(),
      );
      cubit.updateSliderChanged(
        (cubit.state.currentSlot).clamp(0, maxIndex).toDouble(),
      );
      cubit.updateMenuVisible(visible: false);
      widget.volumeController.enableInterception();
    }
  }
}
