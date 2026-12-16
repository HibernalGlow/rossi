import 'dart:math' as math;
import 'dart:ui';

import 'package:auto_route/auto_route.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:uuid/uuid.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zephyr/cubit/string_select.dart';
import 'package:zephyr/provider/global_setting_provider.dart';
import 'package:zephyr/page/comic_info/comic_info.dart';
import 'package:zephyr/page/download/adapters/download_chapter_adapter.dart';
import 'package:zephyr/page/comic_read/cubit/reader_cubit.dart';
import 'package:zephyr/page/comic_read/method/jump_chapter.dart';
import 'package:zephyr/page/comic_read/widgets/dialogs/button_dialog.dart';
import 'package:zephyr/page/comic_read/widgets/settings/reader_settings_sheet.dart';
import 'package:zephyr/type/enum.dart';
import 'package:zephyr/ui/ui.dart';
import 'package:zephyr/util/context/context_extensions.dart';
import 'package:zephyr/config/router/router.dart';
import 'package:zephyr/config/router/router.gr.dart';
import 'package:zephyr/i18n/strings.g.dart';

class BottomWidget extends ConsumerStatefulWidget {
  final ComicEntryType type;
  final dynamic comicInfo;
  final Widget sliderWidget;
  final int order;
  final int epsNumber;
  final String comicId;
  final String from;
  final JumpChapter jumpChapter;
  final ValueChanged<bool>? onLandscapeChanged;

  const BottomWidget({
    super.key,
    required this.type,
    required this.comicInfo,
    required this.sliderWidget,
    required this.order,
    required this.epsNumber,
    required this.comicId,
    required this.from,
    required this.jumpChapter,
    this.onLandscapeChanged,
  });

  @override
  ConsumerState<BottomWidget> createState() => _BottomWidgetState();
}

class _BottomWidgetState extends ConsumerState<BottomWidget> {
  bool get isDownload =>
      widget.type == ComicEntryType.download ||
      widget.type == ComicEntryType.historyAndDownload;

  JumpChapter get jumpChapter => widget.jumpChapter;

  final Duration _animationDuration = const Duration(milliseconds: 300); // 动画时长

  late ComicEntryType tempType;
  late String comicId;
  List<UnifiedComicChapterRef> chapterRefs = [];
  late bool _isChapterPickerReversed;

  @override
  void initState() {
    super.initState();

    tempType = widget.type;
    comicId = widget.comicId;
    if (tempType == ComicEntryType.historyAndDownload) {
      tempType = ComicEntryType.download;
    }
    if (tempType == ComicEntryType.history) {
      tempType = ComicEntryType.normal;
    }
    chapterRefs = resolveUnifiedComicChapters(widget.comicInfo, widget.from);
    _isChapterPickerReversed = ref
        .read(globalSettingNotifierProvider)
        .bookshelfSetting
        .reverseChapters;
  }

  @override
  void didUpdateWidget(covariant BottomWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(widget.comicInfo, oldWidget.comicInfo) ||
        widget.from != oldWidget.from) {
      chapterRefs = resolveUnifiedComicChapters(widget.comicInfo, widget.from);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isMenuVisible = context.select(
      (ReaderCubit cubit) => cubit.state.isMenuVisible,
    );
    // 墨水屏：控制条滑动的中间帧只会攒成残影，直接出图。
    final animationDuration =
        ref.watch(
          globalSettingNotifierProvider.select(
            (state) => state.eInkSetting.enabled,
          ),
        )
        ? Duration.zero
        : _animationDuration;
    final bottomSafeHeight = context.bottomSafeHeight;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final isWideLayout = screenWidth >= 840;
    final topMaxWidth = (screenWidth * 0.56).clamp(380.0, 720.0).toDouble();
    final bottomMaxWidth = (screenWidth * (screenWidth >= 1200 ? 0.62 : 0.74))
        .clamp(560.0, 980.0)
        .toDouble();
    final isCompactLayout =
        screenWidth >= 600 && MediaQuery.sizeOf(context).height <= 600;

    return Positioned(
      bottom: 0,
      left: 0,
      right: 0,
      child: IgnorePointer(
        ignoring: !isMenuVisible,
        child: AnimatedSlide(
          duration: animationDuration,
          curve: Curves.easeOutCubic,
          offset: isMenuVisible ? Offset.zero : const Offset(0, 1),
          child: Padding(
            padding: EdgeInsets.only(bottom: 6 + bottomSafeHeight),
            child: isCompactLayout
                ? _buildCompactControls(
                    maxWidth: bottomMaxWidth,
                    isWideLayout: isWideLayout,
                  )
                : _buildRegularControls(
                    topMaxWidth: topMaxWidth,
                    bottomMaxWidth: bottomMaxWidth,
                    isWideLayout: isWideLayout,
                  ),
          ),
        ),
      ),
    );
  }

  Widget _buildRegularControls({
    required double topMaxWidth,
    required double bottomMaxWidth,
    required bool isWideLayout,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Align(
            alignment: Alignment.center,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: isWideLayout ? topMaxWidth : double.infinity,
              ),
              child: _buildControlButtons(),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Align(
            alignment: Alignment.center,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: isWideLayout ? bottomMaxWidth : double.infinity,
              ),
              child: Row(children: [widget.sliderWidget]),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCompactControls({
    required double maxWidth,
    required bool isWideLayout,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: Align(
        alignment: Alignment.center,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: isWideLayout ? maxWidth : double.infinity,
          ),
          child: Row(
            children: [
              _buildControlButtons(),
              const SizedBox(width: 12),
              widget.sliderWidget,
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildControlButtons() {
    final c = context.calm;
    Widget divider() => Container(
      width: 1,
      height: 18,
      margin: const EdgeInsets.symmetric(horizontal: 4),
      color: c.borderStrong,
    );

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        boxShadow: c.shadowMd,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(999),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: c.surface.withValues(alpha: 0.94),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: c.border),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                ChapterNavigationButton(
                  icon: Icons.skip_previous_rounded,
                  tooltip: t.reader.previousChapter,
                  isEnabled: jumpChapter.havePrev,
                  onTap: () => _jumpToChapter(true),
                ),
                divider(),
                FloatingActionIconButton(
                  icon: Icons.home_rounded,
                  tooltip: t.reader.backToHome,
                  onPressed: () => popToRoot(context),
                ),
                const SizedBox(width: 2),
                FloatingActionIconButton(
                  icon: Icons.list_alt_rounded,
                  tooltip: t.reader.selectChapter,
                  isEnabled: chapterRefs.isNotEmpty,
                  onPressed: _selectJumpChapter,
                ),
                const SizedBox(width: 2),
                FloatingActionIconButton(
                  icon: Icons.tune_rounded,
                  tooltip: t.reader.settings,
                  onPressed: _openSettingsPanel,
                ),
                divider(),
                ChapterNavigationButton(
                  icon: Icons.skip_next_rounded,
                  tooltip: t.reader.nextChapter,
                  isEnabled: jumpChapter.haveNext,
                  onTap: () => _jumpToChapter(false),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _openSettingsPanel() {
    showReaderSettingsSheet(
      context,
      onLandscapeChanged: widget.onLandscapeChanged,
      source: widget.from,
      comicId: widget.comicId,
    );
  }

  Future<void> _jumpToChapter(bool isPrev) async {
    final dialogMessage = isPrev
        ? t.reader.previousChapter
        : t.reader.nextChapter;
    final result = await buttonDialog(
      context,
      t.reader.jumpToChapterTitle,
      t.reader.jumpToChapterMessage(chapter: dialogMessage),
    );
    if (!result) return;
    if (!mounted) return;
    jumpChapter.jumpToChapter(context, isPrev);
  }

  Future<void> _selectJumpChapter() async {
    final router = AutoRouter.of(context);
    final initialIndex = jumpChapter.currentChapterIndexIn(chapterRefs);
    final result = await showReaderChapterPickerDialog(
      context,
      refs: chapterRefs,
      initialIndex: initialIndex,
      initialReversed: _isChapterPickerReversed,
      onReversedChanged: (reversed) {
        _isChapterPickerReversed = reversed;
      },
    );
    if (result != null && mounted) {
      if (initialIndex >= 0 &&
          initialIndex < chapterRefs.length &&
          identical(result, chapterRefs[initialIndex])) {
        return;
      }
      final chapter = const DownloadChapterAdapter().fromChapterRef(result);
      router.replace(
        ComicReadRoute(
          key: Key(Uuid().v4()),
          comicInfo: widget.comicInfo,
          comicId: comicId,
          type: tempType,
          order: chapter.order,
          chapterId: chapter.id,
          requestId: result.requestId.trim(),
          storageChapterId: result.storageChapterId.trim(),
          logicalKey: chapter.id,
          chapterExtern: Map<String, dynamic>.from(chapter.extern),
          epsNumber: widget.epsNumber,
          from: widget.from,
          stringSelectCubit: context.read<StringSelectCubit>(),
        ),
      );
    }
  }
}

/// 打开阅读器章节选择弹窗，支持正序/倒序切换与定位当前章节。
Future<UnifiedComicChapterRef?> showReaderChapterPickerDialog(
  BuildContext context, {
  required List<UnifiedComicChapterRef> refs,
  required int initialIndex,
  bool initialReversed = false,
  ValueChanged<bool>? onReversedChanged,
}) {
  return showCalmDialog<UnifiedComicChapterRef>(
    context,
    title: t.reader.selectChapter,
    icon: Icons.list_alt_rounded,
    barrierDismissible: true, // 点击遮罩或向下拖动均可关闭
    bodyBuilder: (dialogContext) => _ChapterPickerDialog(
      refs: refs,
      initialIndex: initialIndex,
      initialReversed: initialReversed,
      onReversedChanged: onReversedChanged,
      onSelected: (ep) => Navigator.of(dialogContext).pop(ep),
    ),
    actionsBuilder: (dialogContext) => [
      CalmButton(
        label: t.common.cancel,
        variant: CalmButtonVariant.ghost,
        onPressed: () => Navigator.of(dialogContext).pop(),
      ),
    ],
  );
}

class _ChapterPickerDialog extends StatefulWidget {
  final List<UnifiedComicChapterRef> refs;
  final int initialIndex;
  final bool initialReversed;
  final ValueChanged<bool>? onReversedChanged;
  final ValueChanged<UnifiedComicChapterRef> onSelected;

  const _ChapterPickerDialog({
    required this.refs,
    required this.initialIndex,
    required this.onSelected,
    this.initialReversed = false,
    this.onReversedChanged,
  });

  @override
  State<_ChapterPickerDialog> createState() => _ChapterPickerDialogState();
}

class _ChapterPickerDialogState extends State<_ChapterPickerDialog> {
  // 行高只是估算（用于对话框高度与首屏定位）；
  // 精确定位靠 _targetKey + ensureVisible。移动端行随字阶变高，估算同步放大，
  // 否则首屏会停在当前章节上方太远的位置。
  double get _estimatedRowHeight => context.calmMetrics.isMobile ? 48.0 : 34.0;
  double get _estimatedGroupHeaderHeight =>
      context.calmMetrics.isMobile ? 42.0 : 30.0;
  static const int _maxRevealAttempts = 3;

  GlobalKey? _targetKey;
  ScrollController? _scrollController;
  int _revealAttempts = 0;

  late bool _isReversed;

  /// 扁平行：组头（不可点）与章节交错，单组时无组头。
  late List<_PickerRow> _rows;
  late int _initialRow;

  bool get _hasValidInitial =>
      widget.initialIndex >= 0 && widget.initialIndex < widget.refs.length;

  int _resolveInitialRow() {
    if (!_hasValidInitial) return -1;
    return _rows.indexWhere(
      (row) =>
          row is _PickerChapterRow && row.globalIndex == widget.initialIndex,
    );
  }

  static List<_PickerRow> _buildRows(
    List<UnifiedComicChapterRef> refs, {
    required bool reversed,
  }) {
    final ordered = [
      for (var i = 0; i < refs.length; i++)
        (
          ref: refs[reversed ? refs.length - 1 - i : i],
          globalIndex: reversed ? refs.length - 1 - i : i,
        ),
    ];
    final groups =
        groupChaptersByTitle<({UnifiedComicChapterRef ref, int globalIndex})>(
          ordered,
          (item) => resolveChapterGroupTitle(groupTitle: item.ref.groupTitle),
        );
    if (groups.length <= 1) {
      return [
        for (final item in ordered)
          _PickerChapterRow(ref: item.ref, globalIndex: item.globalIndex),
      ];
    }
    final rows = <_PickerRow>[];
    for (final group in groups) {
      rows.add(_PickerGroupRow(title: group.title));
      for (final item in group.items) {
        rows.add(
          _PickerChapterRow(ref: item.ref, globalIndex: item.globalIndex),
        );
      }
    }
    return rows;
  }

  double _estimatedOffsetForRow(int row) {
    var offset = 0.0;
    for (var i = 0; i < row && i < _rows.length; i++) {
      offset += _rows[i] is _PickerGroupRow
          ? _estimatedGroupHeaderHeight
          : _estimatedRowHeight;
    }
    return offset;
  }

  @override
  void initState() {
    super.initState();
    _isReversed = widget.initialReversed;
    _rows = _buildRows(widget.refs, reversed: _isReversed);
    _initialRow = _resolveInitialRow();
    // 原来是 List.generate(refs.length) 建 N 个 GlobalKey，
    // 全局注册 + 阻碍复用；现在只给当前章节留 1 个。
    if (_hasValidInitial) {
      _targetKey = GlobalKey();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_scrollController != null) return;
    _scrollController = CalmScrollController(
      initialScrollOffset: _initialRow >= 0
          ? _estimatedOffsetForRow(_initialRow)
          : 0.0,
    );
    if (_initialRow >= 0) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _revealInitial(animate: false),
      );
    }
  }

  @override
  void didUpdateWidget(covariant _ChapterPickerDialog oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(widget.refs, oldWidget.refs) ||
        widget.initialIndex != oldWidget.initialIndex) {
      _rows = _buildRows(widget.refs, reversed: _isReversed);
      _initialRow = _resolveInitialRow();
      if (_hasValidInitial && _targetKey == null) {
        _targetKey = GlobalKey();
      } else if (!_hasValidInitial) {
        _targetKey = null;
      }
    }
  }

  void _setReversed(bool reversed) {
    if (_isReversed == reversed) return;
    setState(() {
      _isReversed = reversed;
      _rows = _buildRows(widget.refs, reversed: _isReversed);
      _initialRow = _resolveInitialRow();
    });
    widget.onReversedChanged?.call(_isReversed);
    final controller = _scrollController;
    if (controller != null && controller.hasClients) {
      controller.jumpTo(0);
    }
  }

  void _scrollToCurrent({bool animate = true}) {
    if (!_hasValidInitial || _initialRow < 0) return;
    _revealAttempts = 0;
    _revealInitial(animate: animate);
  }

  /// 定位到当前章节。目标行还没建出来时先跳到估算位置，
  /// 下一帧再精确定位；超过次数就停在估算位置附近，不死循环。
  void _revealInitial({bool animate = false}) {
    if (!mounted || _revealAttempts >= _maxRevealAttempts) return;
    _revealAttempts++;
    final key = _targetKey;
    final controller = _scrollController;
    if (key == null || controller == null || _initialRow < 0) return;
    final targetContext = key.currentContext;
    if (targetContext == null) {
      if (controller.hasClients) {
        final max = controller.position.maxScrollExtent;
        controller.jumpTo(_estimatedOffsetForRow(_initialRow).clamp(0.0, max));
      }
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _revealInitial(animate: animate),
      );
      return;
    }
    Scrollable.ensureVisible(
      targetContext,
      alignment: 0.5,
      alignmentPolicy: ScrollPositionAlignmentPolicy.explicit,
      duration: animate ? const Duration(milliseconds: 220) : Duration.zero,
      curve: Curves.easeOutCubic,
    );
  }

  @override
  void dispose() {
    _scrollController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.calm;
    final m = context.calmMetrics;
    // 定高（按估算行高撑，封顶 50% 屏高）：ListView 高度有界，
    // 不用 shrinkWrap 也能懒加载，只建可视行。
    final screenSize = MediaQuery.sizeOf(context);
    final maxHeight = screenSize.height * 0.5;
    final minHeight = math.min(80.0, maxHeight);
    final listHeight = (_estimatedOffsetForRow(_rows.length) + 16).clamp(
      minHeight,
      maxHeight,
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                t.comicInfo.episodeCount(count: widget.refs.length),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: m.label,
                  color: c.text3,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
            if (_hasValidInitial) ...[
              CalmIconButton(
                icon: Icons.my_location_rounded,
                ghost: true,
                size: m.isMobile ? 32 : 28,
                iconSize: m.isMobile ? 16 : 14,
                tooltip: t.reader.locateCurrentChapter,
                onPressed: () => _scrollToCurrent(animate: true),
              ),
              const SizedBox(width: 6),
            ],
            if (widget.refs.length > 1)
              CalmSegmentedControl<bool>(
                value: _isReversed,
                onChanged: _setReversed,
                options: [
                  (
                    value: false,
                    label: t.reader.chapterOrderAsc,
                    icon: Icons.north_rounded,
                  ),
                  (
                    value: true,
                    label: t.reader.chapterOrderDesc,
                    icon: Icons.south_rounded,
                  ),
                ],
              ),
          ],
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: listHeight,
          child: ListView.builder(
            controller: _scrollController,
            itemCount: _rows.length,
            itemBuilder: (context, i) {
              final row = _rows[i];
              if (row is _PickerGroupRow) {
                return Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
                  child: CalmSectionHeader(
                    title: chapterGroupDisplayTitle(
                      row.title,
                      t.comicInfo.untitledGroup,
                    ),
                  ),
                );
              }
              final chapterRow = row as _PickerChapterRow;
              final ref = chapterRow.ref;
              final isCurrent = i == _initialRow;
              final title = ref.name.trim().isNotEmpty
                  ? ref.name
                  : t.reader.chapterOrder(order: ref.order);
              return Container(
                key: isCurrent ? _targetKey : null,
                margin: const EdgeInsets.symmetric(vertical: 1),
                decoration: BoxDecoration(
                  color: isCurrent ? c.accentSoft : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                  border: isCurrent ? Border.all(color: c.accentBorder) : null,
                ),
                child: CalmListTile(
                  title: title,
                  onTap: () => widget.onSelected(ref),
                  trailing: isCurrent
                      ? Icon(
                          Icons.check_circle_rounded,
                          size: m.isMobile ? 20 : 16,
                          color: c.accent,
                        )
                      : null,
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

sealed class _PickerRow {
  const _PickerRow();
}

/// 组头行（不可点）。单组时无此行。
class _PickerGroupRow extends _PickerRow {
  const _PickerGroupRow({required this.title});

  final String title;
}

/// 章节行，[globalIndex] 对应 refs 下标（用于定位当前章）。
class _PickerChapterRow extends _PickerRow {
  const _PickerChapterRow({required this.ref, required this.globalIndex});

  final UnifiedComicChapterRef ref;
  final int globalIndex;
}

class ChapterNavigationButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final bool isEnabled;
  final VoidCallback onTap;

  const ChapterNavigationButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.isEnabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return _CalmCircleIconButton(
      tooltip: tooltip,
      isEnabled: isEnabled,
      onPressed: onTap,
      icon: icon,
    );
  }
}

class FloatingActionIconButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final bool isEnabled;
  final VoidCallback onPressed;

  const FloatingActionIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    this.isEnabled = true,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return _CalmCircleIconButton(
      tooltip: tooltip,
      isEnabled: isEnabled,
      onPressed: onPressed,
      icon: icon,
    );
  }
}

/// 阅读器操作栏上的轻盈透明图标按钮：静息态无底色，避免「胶囊套圆钮」的视觉拥挤；
/// 悬停与按下时给出柔和圆底反馈，禁用态压暗。
class _CalmCircleIconButton extends StatefulWidget {
  final String tooltip;
  final bool isEnabled;
  final VoidCallback onPressed;
  final IconData icon;

  const _CalmCircleIconButton({
    required this.tooltip,
    required this.isEnabled,
    required this.onPressed,
    required this.icon,
  });

  @override
  State<_CalmCircleIconButton> createState() => _CalmCircleIconButtonState();
}

class _CalmCircleIconButtonState extends State<_CalmCircleIconButton> {
  bool _hovered = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final c = context.calm;
    final m = context.calmMetrics;
    final enabled = widget.isEnabled;
    final bg = !enabled
        ? c.surfaceHover.withValues(alpha: 0)
        : _pressed
        ? c.accentSoft
        : _hovered
        ? c.surfaceHover
        : c.surfaceHover.withValues(alpha: 0);
    final fg = !enabled
        ? c.text3.withValues(alpha: 0.45)
        : (_hovered || _pressed)
        ? c.accent
        : c.text2;

    Widget child = MouseRegion(
      cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      onEnter: enabled ? (_) => setState(() => _hovered = true) : null,
      onExit: (_) => setState(() {
        _hovered = false;
        _pressed = false;
      }),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: enabled ? widget.onPressed : null,
        onTapDown: enabled ? (_) => setState(() => _pressed = true) : null,
        onTapUp: (_) => setState(() => _pressed = false),
        onTapCancel: () => setState(() => _pressed = false),
        child: CalmPressFeedback(
          enabled: enabled,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            width: m.isMobile ? 44 : 38,
            height: m.isMobile ? 42 : 36,
            decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
            alignment: Alignment.center,
            child: Icon(widget.icon, size: m.isMobile ? 22 : 19, color: fg),
          ),
        ),
      ),
    );

    if (widget.tooltip.isNotEmpty) {
      child = Tooltip(message: widget.tooltip, child: child);
    }
    return child;
  }
}
