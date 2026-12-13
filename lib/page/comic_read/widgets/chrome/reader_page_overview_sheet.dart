import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:venire_design_system/venire_design_system.dart'
    show
        ConnectedButtonGroup,
        ConnectedButtonItem,
        ConnectedButtonOption,
        ConnectedButtonSize,
        ConnectedButtonStyle;
import 'package:venire_shapes/venire_shapes.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/icons/icons.dart';
import 'package:zephyr/page/comic_read/widgets/chrome/animated_frame_strip.dart';
import 'package:zephyr/reader/animated_frame_controller.dart';
import 'package:zephyr/service/reader/reader_session_coordinator.dart';
import 'package:zephyr/widgets/common_popup.dart';
import 'package:zephyr/widgets/popup_panel.dart';
import 'package:zephyr/workspace/widgets/cards/page_list_card.dart';

/// 全部页面 / 动图完整内容总览与快速跳转面板。
///
/// 当当前阅读页为多帧动图（如 Pixiv Ugoira / GIF / APNG）时，自动切换为「动图完整内容」视图：
/// 顶部展示动图元信息卡（格式、总图片/帧数、分辨率、总时长、平均帧率与文件大小），
/// 下方按帧展示每一张分帧画面，支持搜索、百分比快跳与点击精准定位到指定帧。
Future<void> showReaderPageOverviewSheet(
  BuildContext context, {
  ValueChanged<int>? onJumpToSlot,
  String? chapterLabel,
  VoidCallback? onSelectChapter,
}) {
  final navigator = Navigator.of(context);
  final renderObject = navigator.context.findRenderObject();
  final origin = PopupPointerOrigin.last;
  final size = MediaQuery.sizeOf(context);
  final anchor = origin != null && renderObject is RenderBox
      ? renderObject.globalToLocal(origin)
      : Offset(size.width / 2, size.height - 48);

  return navigator.push<void>(
    CommonPopupRoute<void>(
      anchorOf: () => Rect.fromCenter(center: anchor, width: 64, height: 40),
      placement: PopupPlacement.bottomCenter,
      barrierLabel: t.common.close,
      animate: !MediaQuery.disableAnimationsOf(context),
      builder: (_) => _ReaderPageOverviewSheet(
        onJumpToSlot: onJumpToSlot,
        chapterLabel: chapterLabel,
        onSelectChapter: onSelectChapter,
      ),
    ),
  );
}

class _ReaderPageOverviewSheet extends StatefulWidget {
  const _ReaderPageOverviewSheet({
    this.onJumpToSlot,
    this.chapterLabel,
    this.onSelectChapter,
  });

  final ValueChanged<int>? onJumpToSlot;
  final String? chapterLabel;
  final VoidCallback? onSelectChapter;

  @override
  State<_ReaderPageOverviewSheet> createState() =>
      _ReaderPageOverviewSheetState();
}

class _ReaderPageOverviewSheetState extends State<_ReaderPageOverviewSheet> {
  late final PageListPanelController _controller = PageListPanelController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  AnimatedFrameSession? get _animatedSession {
    final session = ReaderAnimatedFrameController.instance.activeSession;
    return (session != null && session.frameCount > 1) ? session : null;
  }

  void _jumpAndClose(int index) {
    final animated = _animatedSession;
    if (animated != null) {
      HapticFeedback.selectionClick();
      animated.seekToFrame(index, pause: true);
      if (mounted) {
        Navigator.of(context).maybePop();
      }
      return;
    }
    final coordinator = ReaderSessionCoordinator.instance;
    final maxSlot = coordinator.totalSlots > 0 ? coordinator.totalSlots - 1 : 0;
    final clamped = index.clamp(0, maxSlot);
    HapticFeedback.selectionClick();
    final callback = widget.onJumpToSlot;
    if (callback != null) {
      callback(clamped);
    } else {
      coordinator.jumpTo(clamped);
    }
    if (mounted) {
      Navigator.of(context).maybePop();
    }
  }

  void _submitJumpInput() {
    final raw = _controller.jumpPageController.text.trim();
    final number = int.tryParse(raw);
    if (number == null) return;
    final animated = _animatedSession;
    if (animated != null) {
      if (animated.frameCount <= 0) return;
      _jumpAndClose(number - 1);
      return;
    }
    final coordinator = ReaderSessionCoordinator.instance;
    if (coordinator.totalSlots <= 0) return;
    _jumpAndClose(number - 1);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final coordinator = ReaderSessionCoordinator.instance;
    final animatedCtrl = ReaderAnimatedFrameController.instance;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isCompact = constraints.maxWidth < 600;
        final sheetWidth = isCompact
            ? constraints.maxWidth
            : constraints.maxWidth.clamp(460.0, 780.0);
        final sheetHeight = constraints.maxHeight * (isCompact ? 0.84 : 0.82);

        return Align(
          alignment: isCompact ? Alignment.bottomCenter : Alignment.center,
          child: SizedBox(
            width: sheetWidth,
            height: sheetHeight,
            child: Material(
              key: const ValueKey('reader-page-overview-sheet'),
              color: scheme.surfaceContainerLow,
              elevation: 4,
              borderRadius: isCompact
                  ? const BorderRadius.vertical(top: Radius.circular(28))
                  : BorderRadius.circular(28),
              clipBehavior: Clip.antiAlias,
              child: SafeArea(
                top: false,
                child: ListenableBuilder(
                  listenable: Listenable.merge([
                    coordinator,
                    _controller,
                    animatedCtrl,
                  ]),
                  builder: (context, _) {
                    final animated = _animatedSession;
                    if (animated != null) {
                      return ListenableBuilder(
                        listenable: animated,
                        builder: (context, _) => _buildSheetBody(
                          context: context,
                          scheme: scheme,
                          isCompact: isCompact,
                          currentIndex: animated.currentFrameIndex,
                          totalCount: animated.frameCount,
                          animatedSession: animated,
                        ),
                      );
                    }
                    return _buildSheetBody(
                      context: context,
                      scheme: scheme,
                      isCompact: isCompact,
                      currentIndex: coordinator.currentSlot,
                      totalCount: coordinator.totalSlots,
                      animatedSession: null,
                    );
                  },
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildSheetBody({
    required BuildContext context,
    required ColorScheme scheme,
    required bool isCompact,
    required int currentIndex,
    required int totalCount,
    required AnimatedFrameSession? animatedSession,
  }) {
    final currentDisplay = totalCount > 0
        ? (currentIndex + 1).clamp(1, totalCount)
        : 0;
    final isAnimated = animatedSession != null;

    return Column(
      children: [
        if (isCompact)
          Padding(
            padding: const EdgeInsets.only(top: 10, bottom: 2),
            child: Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: scheme.outlineVariant.withValues(alpha: 0.7),
                borderRadius: BorderRadius.circular(999),
              ),
            ),
          ),
        _buildHeader(
          context: context,
          currentPage: currentDisplay,
          totalSlots: totalCount,
          isCompact: isCompact,
          isAnimated: isAnimated,
        ),
        if (animatedSession != null)
          AnimatedImageInfoCard(session: animatedSession),
        _buildQuickBar(
          context: context,
          totalSlots: totalCount,
          currentSlot: currentIndex,
          isAnimated: isAnimated,
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
            child: animatedSession != null
                ? _buildAnimatedFramesBody(context, animatedSession)
                : PageListCard(
                    isExpanded: true,
                    onToggle: () {},
                    isStandalone: true,
                    controller: _controller,
                    showSearchToolbar: false,
                    showJumpToolbar: false,
                    onPageSelected: _jumpAndClose,
                  ),
          ),
        ),
      ],
    );
  }

  Widget _buildHeader({
    required BuildContext context,
    required int currentPage,
    required int totalSlots,
    required bool isCompact,
    bool isAnimated = false,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Padding(
      padding: EdgeInsets.fromLTRB(16, isCompact ? 6 : 14, 12, 8),
      child: Row(
        children: [
          Expanded(
            child: Row(
              children: [
                Flexible(
                  child: Text(
                    isAnimated ? '动图完整内容' : '全部页面',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (totalSlots > 0) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: scheme.secondaryContainer,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      isAnimated
                          ? '$currentPage / $totalSlots 帧'
                          : '$currentPage / $totalSlots',
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: scheme.onSecondaryContainer,
                        fontWeight: FontWeight.w600,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ],
                if (widget.onSelectChapter != null) ...[
                  const SizedBox(width: 6),
                  ActionChip(
                    visualDensity: VisualDensity.compact,
                    avatar: const GlyphIcon(AppGlyphs.layoutList, size: 15),
                    label: Text(
                      widget.chapterLabel?.isNotEmpty == true
                          ? widget.chapterLabel!
                          : t.reader.selectChapter,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    onPressed: () {
                      Navigator.of(context).maybePop();
                      widget.onSelectChapter?.call();
                    },
                  ),
                ],
              ],
            ),
          ),
          ConnectedButtonGroup.singleSelect<PageListViewMode>(
            size: ConnectedButtonSize.s,
            height: 36,
            spacing: 2,
            style: ConnectedButtonStyle.tonal,
            selected: _controller.viewMode,
            onChanged: _controller.setViewMode,
            options: const [
              ConnectedButtonOption(
                value: PageListViewMode.thumbnails,
                icon: GlyphIcon(AppGlyphs.dashboard, size: 17),
                tooltip: '缩略图网格',
              ),
              ConnectedButtonOption(
                value: PageListViewMode.details,
                icon: GlyphIcon(AppGlyphs.viewAgenda, size: 17),
                tooltip: '图文详情',
              ),
              ConnectedButtonOption(
                value: PageListViewMode.list,
                icon: GlyphIcon(AppGlyphs.layoutList, size: 17),
                tooltip: '紧凑列表',
              ),
            ],
          ),
          const SizedBox(width: 8),
          VenireShapedButton(
            key: const ValueKey('reader-page-overview-close'),
            surface: VenireShapeSurface.hero,
            salt: 5,
            size: 40,
            backgroundColor: scheme.primaryContainer,
            foregroundColor: scheme.onPrimaryContainer,
            tooltip: t.common.close,
            onPressed: () => Navigator.of(context).maybePop(),
            icon: const GlyphIcon(AppGlyphs.close, size: 19),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickBar({
    required BuildContext context,
    required int totalSlots,
    required int currentSlot,
    bool isAnimated = false,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final showPercentAnchors = totalSlots >= 8;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 38,
                  child: TextField(
                    controller: _controller.searchController,
                    style: theme.textTheme.bodyMedium,
                    decoration: InputDecoration(
                      hintText: isAnimated ? '筛选帧号（如 12）' : '筛选页码或文件名',
                      hintStyle: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                      prefixIcon: const GlyphIcon(AppGlyphs.search, size: 17),
                      suffixIcon: _controller.searchQuery.isNotEmpty
                          ? IconButton(
                              icon: const GlyphIcon(AppGlyphs.close, size: 16),
                              onPressed: _controller.searchController.clear,
                            )
                          : null,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 10),
                      filled: true,
                      fillColor: scheme.surfaceContainerHigh,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 68,
                height: 38,
                child: TextField(
                  controller: _controller.jumpPageController,
                  keyboardType: TextInputType.number,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                  decoration: InputDecoration(
                    hintText: isAnimated ? '帧号' : '页码',
                    hintStyle: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                    filled: true,
                    fillColor: scheme.surfaceContainerHigh,
                  ),
                  onSubmitted: (_) => _submitJumpInput(),
                ),
              ),
              const SizedBox(width: 6),
              SizedBox(
                height: 38,
                child: FilledButton.tonal(
                  onPressed: totalSlots > 0 ? _submitJumpInput : null,
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    shape: RoundedSuperellipseBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: const Text('跳转'),
                ),
              ),
            ],
          ),
          if (showPercentAnchors) ...[
            const SizedBox(height: 8),
            ConnectedButtonGroup(
              size: ConnectedButtonSize.xs,
              height: 32,
              spacing: 2,
              equalWidth: true,
              style: ConnectedButtonStyle.tonal,
              items: [
                ConnectedButtonItem(
                  label: Text(isAnimated ? '首帧' : '首页'),
                  selected: currentSlot == 0,
                  onPressed: () => _jumpAndClose(0),
                ),
                ConnectedButtonItem(
                  label: const Text('25%'),
                  onPressed: () =>
                      _jumpAndClose(((totalSlots - 1) * 0.25).round()),
                ),
                ConnectedButtonItem(
                  label: const Text('50%'),
                  onPressed: () =>
                      _jumpAndClose(((totalSlots - 1) * 0.5).round()),
                ),
                ConnectedButtonItem(
                  label: const Text('75%'),
                  onPressed: () =>
                      _jumpAndClose(((totalSlots - 1) * 0.75).round()),
                ),
                ConnectedButtonItem(
                  label: Text(isAnimated ? '末帧' : '末页'),
                  selected: currentSlot == totalSlots - 1,
                  onPressed: () => _jumpAndClose(totalSlots - 1),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildAnimatedFramesBody(
    BuildContext context,
    AnimatedFrameSession session,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final query = _controller.searchQuery.trim();
    final frames = session.frames;
    final filtered = <AnimatedFrameItem>[
      for (final frame in frames)
        if (query.isEmpty || '${frame.index + 1}'.contains(query)) frame,
    ];
    final currentIndex = session.currentFrameIndex;
    final resolution = session.metadata?.resolutionLabel ?? '—';

    switch (_controller.viewMode) {
      case PageListViewMode.thumbnails:
        return LayoutBuilder(
          builder: (context, constraints) {
            final columns = (constraints.maxWidth / 116).floor().clamp(3, 6);
            return GridView.builder(
              key: const ValueKey('reader-overview-animated-grid'),
              padding: const EdgeInsets.all(8),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: columns,
                childAspectRatio: 1.0,
                crossAxisSpacing: 8,
                mainAxisSpacing: 8,
              ),
              itemCount: filtered.length,
              itemBuilder: (context, i) {
                final frame = filtered[i];
                final isActive = frame.index == currentIndex;
                final radius = isActive ? 14.0 : 10.0;
                return Material(
                  color: scheme.surfaceContainer,
                  borderRadius: BorderRadius.circular(radius),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => _jumpAndClose(frame.index),
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(radius),
                        border: Border.all(
                          color: isActive
                              ? scheme.primary
                              : scheme.outlineVariant.withValues(alpha: 0.35),
                          width: isActive ? 2.2 : 1.0,
                        ),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(radius - 1.5),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            RawImage(image: frame.image, fit: BoxFit.cover),
                            Positioned(
                              bottom: 6,
                              left: 6,
                              right: 6,
                              child: Center(
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 7,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isActive
                                        ? scheme.primary
                                        : Colors.black.withValues(alpha: 0.68),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    '#${frame.index + 1} · ${frame.durationMs}ms',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: isActive
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                      color: isActive
                                          ? scheme.onPrimary
                                          : Colors.white,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            );
          },
        );
      case PageListViewMode.details:
        return ListView.builder(
          padding: const EdgeInsets.all(6),
          itemCount: filtered.length,
          itemBuilder: (context, i) {
            final frame = filtered[i];
            final isActive = frame.index == currentIndex;
            return ListTile(
              dense: true,
              selected: isActive,
              leading: SizedBox(
                width: 48,
                height: 48,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: RawImage(image: frame.image, fit: BoxFit.cover),
                ),
              ),
              title: Text('第 ${frame.index + 1} 帧'),
              subtitle: Text('停留 ${frame.durationMs}ms · $resolution'),
              trailing: isActive ? const Text('当前') : null,
              onTap: () => _jumpAndClose(frame.index),
            );
          },
        );
      case PageListViewMode.list:
        return ListView.builder(
          padding: const EdgeInsets.all(6),
          itemCount: filtered.length,
          itemBuilder: (context, i) {
            final frame = filtered[i];
            final isActive = frame.index == currentIndex;
            return ListTile(
              dense: true,
              selected: isActive,
              title: Text('#${frame.index + 1}  ·  ${frame.durationMs}ms'),
              trailing: isActive
                  ? GlyphIcon(
                      AppGlyphs.checkCircle,
                      size: 15,
                      color: scheme.primary,
                    )
                  : null,
              onTap: () => _jumpAndClose(frame.index),
            );
          },
        );
    }
  }
}
