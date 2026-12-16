part of 'bottom.dart';

extension _BottomControlsLayoutPart on _BottomWidgetState {
  Widget _buildThumbnailStrip({
    required int totalPages,
    required int currentSlot,
    required String comicId,
    required String from,
    required PageSource? localSource,
    required List<Doc> docs,
    required ValueChanged<int> onSelectPage,
    required bool rightToLeft,
    bool embedded = false,
    double height = 104,
  }) {
    final settings = context.read<GlobalSettingCubit>().state;
    final animatedSession =
        ReaderAnimatedFrameController.instance.activeSession;
    final useAnimatedFrames =
        animatedSession != null && animatedSession.frameCount > 1;
    return MediaQuery(
      data: MediaQuery.of(context).copyWith(
        disableAnimations:
            MediaQuery.disableAnimationsOf(context) ||
            settings.readSetting.noAnimation ||
            settings.eInkSetting.enabled,
      ),
      child: useAnimatedFrames
          ? AnimatedFrameThumbnailStrip(
              session: animatedSession,
              height: height,
              embedded: embedded,
              originalAspectRatio:
                  settings.readSetting.thumbnailStripOriginalAspectRatio,
              onOpenOverview: () => showReaderPageOverviewSheet(
                context,
                onJumpToSlot: _jumpToSlot,
                onSelectChapter: chapterRefs.length > 1
                    ? _selectJumpChapter
                    : null,
              ),
            )
          : BottomThumbnailStrip(
              totalPages: totalPages,
              currentSlot: currentSlot,
              comicId: comicId,
              from: from,
              localSource: localSource,
              docs: docs,
              onSelectPage: onSelectPage,
              rightToLeft: rightToLeft,
              embedded: embedded,
              height: height,
              originalAspectRatio:
                  settings.readSetting.thumbnailStripOriginalAspectRatio,
            ),
    );
  }

  Widget _buildRegularControls({
    required double topMaxWidth,
    required double bottomMaxWidth,
    required bool isWideLayout,
    required int totalSlots,
    required int currentSlot,
    required PageSource? localSource,
    required List<Doc> docs,
    required bool showThumbnailStrip,
    required bool rightToLeft,
    required double screenWidth,
  }) {
    final animatedSession =
        ReaderAnimatedFrameController.instance.activeSession;
    final hasAnimatedFrames =
        animatedSession != null && animatedSession.frameCount > 1;
    final showProgressArea = totalSlots > 1 || hasAnimatedFrames;
    final showStrip = showThumbnailStrip && showProgressArea;
    final isNarrowMobile = screenWidth < 600;
    Widget buildSliderRow(bool embedded) {
      if (totalSlots <= 1 && hasAnimatedFrames) {
        return Row(
          children: [
            AnimatedFrameProgressBar(
              session: animatedSession,
              embedded: embedded,
              onOpenOverview: () => showReaderPageOverviewSheet(
                context,
                onJumpToSlot: _jumpToSlot,
                onSelectChapter: chapterRefs.length > 1
                    ? _selectJumpChapter
                    : null,
              ),
            ),
          ],
        );
      }
      return Row(children: [widget.sliderBuilder(embedded)]);
    }

    return AnimatedSize(
      // 展开/收起时让面板「长出来」，而不是整块跳一下。
      duration:
          context.read<GlobalSettingCubit>().state.readSetting.noAnimation ||
              context.read<GlobalSettingCubit>().state.eInkSetting.enabled
          ? Duration.zero
          : ExpressiveMotion.duration(
              context,
              ExpressiveMotion.spatialDuration,
            ),
      curve: ExpressiveMotion.spatialCurve,
      alignment: Alignment.bottomCenter,
      child: Column(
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
                child: _buildControlButtons(
                  totalSlots: totalSlots,
                  showThumbnailStrip: showThumbnailStrip,
                  screenWidth: screenWidth,
                ),
              ),
            ),
          ),
          if (showProgressArea) ...[
            SizedBox(height: isNarrowMobile ? 8 : 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Align(
                alignment: Alignment.center,
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: isWideLayout ? bottomMaxWidth : double.infinity,
                  ),
                  child: GestureDetector(
                    behavior: HitTestBehavior.translucent,
                    onVerticalDragEnd: (details) {
                      final vy = details.primaryVelocity ?? 0;
                      if (vy > 220 && showStrip) {
                        HapticFeedback.selectionClick();
                        _setThumbnailStripVisible(false);
                      } else if (vy < -220) {
                        HapticFeedback.selectionClick();
                        if (!showStrip) {
                          _setThumbnailStripVisible(true);
                        } else {
                          showReaderPageOverviewSheet(
                            context,
                            onJumpToSlot: _jumpToSlot,
                            onSelectChapter: chapterRefs.length > 1
                                ? _selectJumpChapter
                                : null,
                          );
                        }
                      }
                    },
                    child: showStrip
                        // 缩略图与进度共用 Expressive 表面，保留两份操作入口。
                        ? Material(
                            color:
                                context.theme.colorScheme.surfaceContainerLow,
                            elevation: 3,
                            borderRadius: BorderRadius.circular(28),
                            clipBehavior: Clip.antiAlias,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                _buildThumbnailStrip(
                                  embedded: true,
                                  height: isNarrowMobile
                                      ? 84
                                      : _BottomWidgetState._fusedStripHeight,
                                  totalPages: totalSlots,
                                  currentSlot: currentSlot,
                                  comicId: comicId,
                                  from: widget.from,
                                  localSource: localSource,
                                  docs: docs,
                                  onSelectPage: _jumpToSlot,
                                  rightToLeft: rightToLeft,
                                ),
                                VenireDivider(
                                  height: 1,
                                  thickness: 1,
                                  indent: 10,
                                  endIndent: 10,
                                  color: context
                                      .theme
                                      .colorScheme
                                      .outlineVariant
                                      .withValues(alpha: 0.4),
                                ),
                                buildSliderRow(true),
                              ],
                            ),
                          )
                        : buildSliderRow(false),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildCompactControls({
    required double maxWidth,
    required bool isWideLayout,
    required int totalSlots,
    required int currentSlot,
    required PageSource? localSource,
    required List<Doc> docs,
    required bool showThumbnailStrip,
    required bool rightToLeft,
    required double screenWidth,
  }) {
    // 紧凑横屏（宽 ≥600 且高 ≤600）里按钮与进度条被迫同排，玻璃没法只包住
    // 进度条那一半 —— 强行合并会把按钮也糊进面板。这里让缩略图条保持
    // 独立浮条，只有显隐状态跟着全局设置走。
    final animatedSession =
        ReaderAnimatedFrameController.instance.activeSession;
    final hasAnimatedFrames =
        animatedSession != null && animatedSession.frameCount > 1;
    final showProgressArea = totalSlots > 1 || hasAnimatedFrames;
    final showStrip = showThumbnailStrip && showProgressArea;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (showStrip) ...[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Align(
              alignment: Alignment.center,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: isWideLayout ? maxWidth : double.infinity,
                ),
                child: _buildThumbnailStrip(
                  totalPages: totalSlots,
                  currentSlot: currentSlot,
                  comicId: comicId,
                  from: widget.from,
                  localSource: localSource,
                  docs: docs,
                  onSelectPage: _jumpToSlot,
                  rightToLeft: rightToLeft,
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
        ],
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Align(
            alignment: Alignment.center,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: isWideLayout ? maxWidth : double.infinity,
              ),
              child: LayoutBuilder(
                builder: (context, constraints) => Row(
                  mainAxisAlignment: showProgressArea
                      ? MainAxisAlignment.start
                      : MainAxisAlignment.center,
                  children: [
                    Flexible(
                      flex: 0,
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: showProgressArea
                              ? math.min(340, constraints.maxWidth * 0.52)
                              : constraints.maxWidth,
                        ),
                        child: _buildControlButtons(
                          totalSlots: totalSlots,
                          showThumbnailStrip: showThumbnailStrip,
                          screenWidth: screenWidth,
                        ),
                      ),
                    ),
                    if (showProgressArea) ...[
                      const SizedBox(width: 10),
                      if (totalSlots <= 1 && hasAnimatedFrames)
                        AnimatedFrameProgressBar(
                          session: animatedSession,
                          embedded: false,
                          onOpenOverview: () => showReaderPageOverviewSheet(
                            context,
                            onJumpToSlot: _jumpToSlot,
                            onSelectChapter: chapterRefs.length > 1
                                ? _selectJumpChapter
                                : null,
                          ),
                        )
                      else
                        widget.sliderBuilder(false),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildHostedVideoControls({
    required ReaderVideoControls controls,
    required bool integrated,
    required bool visible,
    required bool showReaderControls,
    required double maxWidth,
    required bool isWideLayout,
    required int totalSlots,
    required int currentSlot,
    required PageSource? localSource,
    required List<Doc> docs,
    required bool showThumbnailStrip,
    required bool rightToLeft,
    required bool isCompactLayout,
    required double topMaxWidth,
    required double screenWidth,
  }) {
    if (!integrated) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (controls.visible || controls.pinned || controls.panelsOpen.value)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Align(
                alignment: Alignment.bottomCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1080),
                  child: controls.builder(false, visible),
                ),
              ),
            ),
          if (showReaderControls) ...[
            const SizedBox(height: 8),
            if (isCompactLayout)
              _buildCompactControls(
                maxWidth: maxWidth,
                isWideLayout: isWideLayout,
                totalSlots: totalSlots,
                currentSlot: currentSlot,
                localSource: localSource,
                docs: docs,
                showThumbnailStrip: showThumbnailStrip,
                rightToLeft: rightToLeft,
                screenWidth: screenWidth,
              )
            else
              _buildRegularControls(
                topMaxWidth: topMaxWidth,
                bottomMaxWidth: maxWidth,
                isWideLayout: isWideLayout,
                totalSlots: totalSlots,
                currentSlot: currentSlot,
                localSource: localSource,
                docs: docs,
                showThumbnailStrip: showThumbnailStrip,
                rightToLeft: rightToLeft,
                screenWidth: screenWidth,
              ),
          ],
        ],
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: Align(
        alignment: Alignment.bottomCenter,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: isWideLayout ? maxWidth : double.infinity,
          ),
          child: KeyedSubtree(
            key: const ValueKey('reader-video-bottom-bar'),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                KeyedSubtree(
                  key: const ValueKey('reader-video-toolbar'),
                  child: _buildControlButtons(
                    totalSlots: totalSlots,
                    showThumbnailStrip: showThumbnailStrip,
                    screenWidth: screenWidth,
                  ),
                ),
                const SizedBox(height: 6),
                controls.builder(true, visible),
                if (showThumbnailStrip && totalSlots > 1) ...[
                  const SizedBox(height: 6),
                  Material(
                    color: context.theme.colorScheme.surfaceContainerLow,
                    elevation: 3,
                    borderRadius: BorderRadius.circular(24),
                    clipBehavior: Clip.antiAlias,
                    child: _buildThumbnailStrip(
                      embedded: true,
                      height: _BottomWidgetState._fusedStripHeight,
                      totalPages: totalSlots,
                      currentSlot: currentSlot,
                      comicId: comicId,
                      from: widget.from,
                      localSource: localSource,
                      docs: docs,
                      onSelectPage: _jumpToSlot,
                      rightToLeft: rightToLeft,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
