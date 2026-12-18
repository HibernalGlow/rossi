part of '../comic_read.dart';

extension _ComicReadViewPart on _ComicReadPageState {
  void _prefetchImagesAroundSlot(int globalSlot, ReadSettingState readSetting) {
    if (!mounted) return;
    final seamlessCubit = context.read<ReaderSeamlessCubit>();
    final count = readSetting.preloadImageCount.clamp(2, 10);
    _imagePrefetchController.prefetch(
      entries: seamlessCubit.resolveImageEntriesForPrefetch(
        globalSlot: globalSlot,
        readSetting: readSetting,
        count: count,
      ),
      comicId: comicId,
      from: widget.from,
      count: count,
    );
    if (widget.comicInfo case ExternalReaderChapterLaunch(:final session)) {
      _imagePrefetchController.prefetchExternalChapters(
        session,
        chapterCount: readSetting.preloadChapterCount,
        imageCount: count,
      );
    }
  }

  void _toggleSoloWidePages(ReadSettingState readSetting) {
    final seamlessCubit = context.read<ReaderSeamlessCubit>();
    final readerCubit = context.read<ReaderCubit>();
    final entries = isColumnReadMode(readSetting.readMode)
        ? seamlessCubit.buildColumnEntries(readSetting)
        : seamlessCubit.buildRowEntries(readSetting);
    final wasSolo = seamlessCubit.soloWidePagesEnabled;
    final nextSolo = !wasSolo;

    Set<int>? wideIndexes;
    final imageContext = _imageSizeContext;
    if (nextSolo && imageContext != null && imageContext.mounted) {
      final imageSizeState = imageContext.read<ImageSizeCubit>().state;
      wideIndexes = <int>{};
      for (var i = 0; i < entries.length; i++) {
        final entry = entries[i];
        if (entry.type != ReadModeEntryType.image) continue;
        final cacheKey = resolveStableSizeCacheIndex(
          chapterOrder: entry.chapterOrder,
          localPageIndex: entry.chapterPageIndex ?? 0,
        );
        if (!imageSizeState.resolvedIndices.contains(cacheKey)) continue;
        final size = imageSizeState.getSizeValue(cacheKey);
        if (size.width > 0 && size.height > 0 && size.width >= size.height) {
          wideIndexes.add(i);
        }
      }
    }

    final previousWideAt = seamlessCubit.soloWideAtOrNull;
    final changed = seamlessCubit.setSoloWidePages(
      enabled: nextSolo,
      wideIndexes: wideIndexes,
    );
    if (!changed) return;

    if (readSetting.doublePageMode) {
      final targetSlot = remapReadModeSlotIndexForPairingChange(
        entries: entries,
        slotIndex: readerCubit.state.currentSlot,
        wasDoublePage: true,
        wasLeadingBlank: readSetting.doublePageLeadingBlank,
        useDoublePage: true,
        useLeadingBlank: readSetting.doublePageLeadingBlank,
        wasSoloWidePages: wasSolo,
        useSoloWidePages: nextSolo,
        previousAnchorEntryIndex: seamlessCubit.spreadAnchorEntryIndex,
        nextAnchorEntryIndex: seamlessCubit.spreadAnchorEntryIndex,
        isLandscape: nextSolo ? seamlessCubit.soloWideAtOrNull : previousWideAt,
      );
      unawaited(_jumpToGlobalSlot(targetSlot));
    }
    showInfoToast(
      nextSolo
          ? (wideIndexes == null || wideIndexes.isEmpty
                ? '宽页独占已开启（待图片尺寸加载后生效）'
                : '宽页独占已开启（已识别 ${wideIndexes.length} 张宽页）')
          : '宽页独占已关闭',
    );
    _refreshState(() {});
  }

  Widget _comicReadAppBar() {
    final cubit = context.read<ReaderCubit>();
    final readSetting = ref.readEffectiveReadSetting();
    final seamlessCubit = context.read<ReaderSeamlessCubit>();
    final fullscreenScope = ReaderFullscreenScope.maybeOf(context);
    final isFullscreen = fullscreenScope != null
        ? fullscreenScope.isFullscreen
        : _lifecycleController.isDesktopFullscreen;
    final onToggleFullscreen = fullscreenScope != null
        ? fullscreenScope.onToggleFullscreen
        : (_isDesktopPlatform
              ? () => unawaited(_lifecycleController.toggleDesktopFullscreen())
              : null);

    return ComicReadAppBar(
      title: epInfo.epName,
      from: widget.from,
      comicId: widget.comicId,
      type: widget.type,
      comicInfo: widget.comicInfo,
      isDesktopFullscreen: isFullscreen,
      onToggleFullscreen: onToggleFullscreen,
      changePageIndex: (int value) {
        cubit.updateCurrentSlot(value);
        cubit.updateSliderChanged(0.0);
      },
      onLandscapeChanged: _setReaderLandscape,
      onToggleAutoRead: _toggleAutoReadPaused,
      isAutoReadPaused: () => _autoReadController.isPaused,
      onToggleSlideshowPaused: _toggleSlideshowPaused,
      onSwitchBook: _shelfBookNavigation?.switchBook,
      canSwitchToPreviousBook: _shelfBookNavigation?.canGoPrevious ?? false,
      canSwitchToNextBook: _shelfBookNavigation?.canGoNext ?? false,
      soloWidePages: seamlessCubit.soloWidePagesEnabled,
      onToggleSoloWidePages: () => _toggleSoloWidePages(readSetting),
    );
  }

  Widget _pageCountWidget() {
    final readSetting = ref.watchEffectiveReadSetting();
    final seamlessCubit = context.read<ReaderSeamlessCubit>();
    final seamlessEnabled = seamlessCubit.isSeamlessEnabled();
    return PageCountWidget(
      epPages: epInfo.epPages,
      getCurrentChapterStartSlot: seamlessEnabled
          ? () => seamlessCubit.currentChapterStartSlot
          : null,
      getCurrentChapterSlotCount: seamlessEnabled
          ? () => seamlessCubit.effectiveCurrentChapterSlotCount()
          : null,
      isTransitionSlot: seamlessEnabled
          ? (globalSlot) =>
                seamlessCubit.isTransitionSlot(globalSlot, readSetting)
          : null,
    );
  }

  /// 视口底边的常驻翻页进度条。
  ///
  /// 章内页码口径与 [_pageCountWidget] **同源**（同一个本章起始槽位、同一个本章
  /// 页数），两颗各自有开关、同时开着时读数一致。
  Widget _readerProgressBarWidget() {
    final seamlessCubit = context.read<ReaderSeamlessCubit>();
    final seamlessEnabled = seamlessCubit.isSeamlessEnabled();
    return ReaderProgressBarWidget(
      epPages: epInfo.epPages,
      getCurrentChapterStartSlot: seamlessEnabled
          ? () => seamlessCubit.currentChapterStartSlot
          : null,
      getCurrentChapterSlotCount: seamlessEnabled
          ? () => seamlessCubit.effectiveCurrentChapterSlotCount()
          : null,
    );
  }

  Widget _bottomWidget(BuildContext innerContext) {
    final readSetting = ref.readEffectiveReadSetting();
    final seamlessCubit = context.read<ReaderSeamlessCubit>();
    final seamlessEnabled = seamlessCubit.isSeamlessEnabled();
    // 传构造器而不是造好的 widget：展开缩略图时进度条要**去掉自己的玻璃**
    // 融进同一块面板（见 `chrome/bottom.dart`），形态由父级决定。
    Widget buildSlider(bool embedded) => SliderWidget(
      embedded: embedded,
      getCurrentChapterSlotCount: seamlessEnabled
          ? () => seamlessCubit.effectiveCurrentChapterSlotCount()
          : null,
      mapGlobalToLocalSlot: seamlessEnabled
          ? seamlessCubit.mapGlobalToLocalSlot
          : null,
      mapLocalToGlobalSlot: seamlessEnabled
          ? seamlessCubit.mapLocalToGlobalSlot
          : null,
      isTransitionSlot: seamlessEnabled
          ? (globalSlot) =>
                seamlessCubit.isTransitionSlot(globalSlot, readSetting)
          : null,
      // 跳页只有这一条路：里面会钳位、同步 currentSlot/章节/阅读进度，行模式跳完
      // 还要回读实际页、没落地就补一跳。滑块自己 jumpToPage 会静默不落地。
      onJumpToSlot: _jumpToGlobalSlot,
    );

    return BottomWidget(
      type: _type,
      comicInfo: comicInfo,
      sliderBuilder: (embedded) => buildSlider(embedded),
      order: widget.order,
      epsNumber: widget.epsNumber,
      comicId: comicId,
      from: widget.from,
      jumpChapter: _jumpChapter,
      onLandscapeChanged: _setReaderLandscape,
    );
  }
}
