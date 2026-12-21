part of '../comic_read.dart';

extension _ComicReadInitPart on _ComicReadPageState {
  void _initBookNavigation() {
    if (isLocalComicSource(widget.from, comicId)) {
      _bookNavigation = LocalBookNavigationController(
        path: comicId,
        navigationJson:
            widget.chapterExtern[LocalBookNavigationController.contextKey]
                as String?,
        notify: (message) => showInfoToast(message),
        open: (target) async {
          // 在旧页面卸载前保存进度；旧 controller 的 stop 是幂等的。
          await _historyController.stop();
          if (!mounted) return;
          final extern = <String, dynamic>{
            LocalBookNavigationController.contextKey: target.navigationJson,
          };
          _lifecycleController.preserveFullscreenOnBookSwitch();
          final selection = StringSelectCubit();
          if (WorkspaceNavigationBridge.instance.openReaderInLane(
            WorkspaceReaderTarget(
              comicId: target.path,
              from: widget.from,
              comicInfo: target.path,
              chapterExtern: extern,
              stringSelectCubit: selection,
            ),
          )) {
            return;
          }
          // 独立阅读页面替换当前路由，连续换书不会堆积返回栈。
          unawaited(
            context.router.replace(
              ComicReadRoute(
                comicId: target.path,
                order: 0,
                epsNumber: 1,
                from: widget.from,
                type: ComicEntryType.normal,
                comicInfo: target.path,
                chapterExtern: extern,
                stringSelectCubit: selection,
              ),
            ),
          );
        },
      );
      return;
    }

    final token =
        widget.chapterExtern[ShelfBookNavigationRegistry.contextKey] as String?;
    final entries = ShelfBookNavigationRegistry.instance.lookup(token);
    if (token == null || entries == null || entries.isEmpty) return;
    _shelfBookNavigation = ShelfBookNavigationController(
      entries: entries,
      currentKey: shelfBookNavigationIdentity(widget.from, comicId),
      notify: showInfoToast,
      open: (target) async {
        await _historyController.stop();
        if (!mounted) return;
        _lifecycleController.preserveFullscreenOnBookSwitch();
        await startComicQuickRead(
          context,
          comicId: target.comicId,
          from: target.from,
          navigationToken: token,
          replaceCurrent: true,
        );
      },
    );
  }

  bool get _isDesktopPlatform =>
      !kIsWeb &&
      (BreezePlatform.isWindows ||
          BreezePlatform.isLinux ||
          BreezePlatform.isMacOS);

  bool get _isMobilePlatform =>
      !kIsWeb && (BreezePlatform.isAndroid || BreezePlatform.isIOS);

  // 初始化输入控制器：键盘、手势、缩放。
  void _initInputController() {
    _inputController = ReaderInputController(
      ref: ref,
      context: context,
      readerCubit: context.read<ReaderCubit>(),
      pageController: _pageController,
      scrollController: scrollController,
      transformationController: _transformationController,
      onToggleMenu: _toggleVisibility,
      onSwitchBook:
          _bookNavigation?.switchBook ?? _shelfBookNavigation?.switchBook,
      onSwitchChapter: (previous) => _switchChapterByAction(previous: previous),
      onToggleDesktopFullscreen: _lifecycleController.toggleDesktopFullscreen,
      onRefreshState: () => _refreshState(() {}),
      isScrollLockedByMultiTouch: () => _isScrollLockedByMultiTouch,
      onUpdateScrollLock: (locked) {
        _refreshState(() {
          _isScrollLockedByMultiTouch = locked;
        });
      },
      buildColumnMode: (enableDoublePage) =>
          _columnModeWidget(enableDoublePage: enableDoublePage),
      buildRowMode: () => _rowModeWidget(),
    );
  }

  // 初始化阅读动作控制器：键盘、点击、自动阅读、音量键共用入口。
  void _initActionController() {
    _actionController = ReaderActionController(
      context: context,
      ref: ref,
      scrollController: scrollController,
      pageController: _pageController,
      onBeforeTurnPage: _inputController.restoreScaleBeforeTurnPage,
      isUserScrolling: () =>
          _isUserScrollActive || _inputController.isUserInteracting,
      canAdvanceNext: () {
        final seamlessCubit = context.read<ReaderSeamlessCubit>();
        return seamlessCubit.isSeamlessEnabled()
            ? seamlessCubit.canLoadNextChapter()
            : _jumpChapter.haveNext;
      },
      onBoundaryChapterSwitch: (previous) =>
          _handleBoundaryChapterSwitch(previous: previous),
    );
  }

  // 初始化自动阅读控制器。
  void _initAutoReadController() {
    _autoReadController = ReaderAutoReadController();
  }

  // 初始化系统 UI 控制器。
  void _initSystemUiController() {
    _systemUiController = ReaderSystemUiController();
  }

  // 初始化音量键翻页控制，并监听设置项热更新。
  void _initVolumeController() {
    _volumeController = ReaderVolumeController();
    _volumeController.listen();
  }

  void _setVolumeControllerAction() {
    _volumeController.setActionController(_actionController);
  }

  void _initVolumeKeyPageTurnSubscription() {
    _volumeKeyPageTurnSubscription = ref.listenManual(
      globalSettingNotifierProvider.select(
        (state) => state.readSetting.volumeKeyPageTurn,
      ),
      (previous, next) {
        if (!mounted) return;
        _syncVolumeInterception();
      },
    );
    // 本漫覆盖改了音量键也要重同步（读侧已是有效值）。
    _perComicVolumeKeySubscription = ref.listenManual(
      comicReadPreferenceNotifierProvider.select(
        (state) => state.override?.setting.volumeKeyPageTurn,
      ),
      (previous, next) {
        if (!mounted) return;
        _syncVolumeInterception();
      },
    );
  }

  /// 显示状态栏开关变化时重应用系统栏（全局+本漫覆盖）。
  void _initShowStatusBarSubscription() {
    _showStatusBarSubscription = ref.listenManual(
      globalSettingNotifierProvider.select(
        (state) => state.readSetting.showStatusBar,
      ),
      (previous, next) {
        if (!mounted) return;
        _syncSystemUi(force: true);
      },
    );
    _perComicShowStatusBarSubscription = ref.listenManual(
      comicReadPreferenceNotifierProvider.select(
        (state) => state.override?.setting.showStatusBar,
      ),
      (previous, next) {
        if (!mounted) return;
        _syncSystemUi(force: true);
      },
    );
  }

  /// 进入阅读页时按当前屏幕方向同步一次自动双页模式（不跳页）。
  void _syncAutoDoublePageOnEntry() {
    if (!_isMobilePlatform || !mounted) return;
    final setting = ref.readEffectiveReadSetting();
    if (!setting.autoDoublePageInLandscape) return;
    if (setting.doublePageMode == _lastLandscape) return;
    _setAutoDoublePageMode(_lastLandscape);
  }

  /// 开关打开时立即按当前方向生效；关闭时保留当前模式。
  void _initAutoDoublePageSubscription() {
    _autoDoublePageSubscription = ref.listenManual(
      globalSettingNotifierProvider.select(
        (state) => state.readSetting.autoDoublePageInLandscape,
      ),
      (previous, enabled) {
        if (!mounted || !enabled || !_isMobilePlatform) return;
        unawaited(_applyAutoDoublePage(_lastLandscape, jump: true));
      },
    );
  }

  /// 统一监听全局与本漫有效阅读设置变化（阅读模式、双页、首页留白、衔接卡片），
  /// 切换前后按条目身份映射并锁定视口自动观察，避免位置归零或偏移。
  void _initEffectiveReadSettingSubscription() {
    _effectiveGlobalSettingSubscription = ref.listenManual(
      globalSettingNotifierProvider,
      (previous, next) => _handleEffectiveReadSettingMaybeChanged(),
    );
    _effectivePerComicSettingSubscription = ref.listenManual(
      comicReadPreferenceNotifierProvider.select((state) => state.override),
      (previous, next) => _handleEffectiveReadSettingMaybeChanged(),
    );
  }

  void _handleEffectiveReadSettingMaybeChanged() {
    if (!mounted) return;
    final nextSetting = ref.readEffectiveReadSetting();
    final prevSetting = _lastEffectiveReadSetting;
    _lastEffectiveReadSetting = nextSetting;
    if (prevSetting == null) return;

    final layoutChanged =
        prevSetting.readMode != nextSetting.readMode ||
        prevSetting.doublePageMode != nextSetting.doublePageMode ||
        prevSetting.doublePageLeadingBlank !=
            nextSetting.doublePageLeadingBlank ||
        prevSetting.showChapterTransitionCard !=
            nextSetting.showChapterTransitionCard;
    if (!layoutChanged) return;

    if (!_lifecycleController.hasBootstrappedReadState) return;
    final seamlessCubit = context.read<ReaderSeamlessCubit>();
    if (seamlessCubit.state.loadedChapters.isEmpty) return;

    // 首次历史恢复尚未落位且仍在第 0 槽时，交给 handleHistoryScroll 按最新设置恢复，
    // 避免本漫覆盖异步 bind() 完成时抢先钉死在 0 槽。
    final readerCubit = context.read<ReaderCubit>();
    final currentSlot = readerCubit.state.currentSlot;
    if (_isHistory &&
        !_historyController.isSkipped &&
        currentSlot == 0 &&
        _historyController.getHistoryPageIndex() > 1) {
      return;
    }

    final targetSlot = seamlessCubit.remapGlobalSlot(
      currentGlobalSlot: currentSlot,
      fromSetting: prevSetting,
      toSetting: nextSetting,
    );
    _applyRemappedSlotAfterSettingChange(
      targetGlobalSlot: targetSlot,
      readSetting: nextSetting,
    );
  }

  void _applyRemappedSlotAfterSettingChange({
    required int targetGlobalSlot,
    required ReadSettingState readSetting,
  }) {
    if (!mounted) return;
    final readerCubit = context.read<ReaderCubit>();
    final seamlessCubit = context.read<ReaderSeamlessCubit>();
    final totalSlots = seamlessCubit.resolveTotalSlots(readSetting);
    final maxSlot = (totalSlots - 1).clamp(0, 999999999);
    final safeTarget = totalSlots > 0 ? targetGlobalSlot.clamp(0, maxSlot) : 0;

    final generation = ++_slotSyncGeneration;
    _suppressViewportSlotSync = true;

    readerCubit.updateTotalSlots(totalSlots);
    readerCubit.updateCurrentSlot(safeTarget);
    readerCubit.updateSliderChanged(safeTarget.toDouble());
    seamlessCubit.applyCurrentChapterByGlobalSlot(safeTarget, readSetting);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || generation != _slotSyncGeneration) return;
      unawaited(
        _performPostLayoutSlotJump(
          safeTarget: safeTarget,
          readSetting: readSetting,
          generation: generation,
        ),
      );
    });
  }

  Future<void> _waitPostFrame() {
    final completer = Completer<void>();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!completer.isCompleted) completer.complete();
    });
    WidgetsBinding.instance.ensureVisualUpdate();
    return completer.future;
  }

  /// 先按已知尺寸估算列模式跳转偏移，再由观察器在目标项布局后精确修正。
  void _jumpColumnRoughOffset(int safeTarget, ReadSettingState readSetting) {
    if (!mounted || !scrollController.hasClients) return;
    if (safeTarget <= 0) {
      scrollController.jumpTo(0.0);
      return;
    }

    final imageContext = _imageSizeContext;
    if (imageContext == null || !imageContext.mounted) return;
    final imageSizeCubit = imageContext.read<ImageSizeCubit>();
    final seamlessCubit = context.read<ReaderSeamlessCubit>();
    final contentWidth = getConstrainedImageWidth(
      containerWidth: MediaQuery.sizeOf(context).width,
      enableSidePadding: readSetting.sidePaddingEnabled,
      sidePaddingPercent: readSetting.sidePaddingPercent,
    );
    final estimatedHeight = seamlessCubit.estimateColumnHeightBeforeGlobalSlot(
      safeTarget,
      readSetting,
      imageSizeCubit,
      contentWidth,
    );
    if (estimatedHeight <= 0) return;
    final newOffset = estimatedHeight + getReaderTopOffset(context);
    scrollController.jumpTo(
      newOffset.clamp(
        scrollController.position.minScrollExtent,
        scrollController.position.maxScrollExtent,
      ),
    );
  }

  Future<void> _performPostLayoutSlotJump({
    required int safeTarget,
    required ReadSettingState readSetting,
    required int generation,
  }) async {
    if (!mounted || generation != _slotSyncGeneration) return;

    if (!isColumnReadMode(readSetting.readMode)) {
      try {
        if (_pageController.hasClients) {
          _pageController.jumpToPage(safeTarget);
        }
        await _waitPostFrame();
      } finally {
        if (mounted && generation == _slotSyncGeneration) {
          _suppressViewportSlotSync = false;
          _prefetchImagesAroundSlot(safeTarget, readSetting);
        }
      }
      return;
    }

    try {
      // 布局/分槽变化后旧缓存的索引像素偏移已失效，必须清空后再跳。
      observerController.clearScrollIndexCache();
      if (!scrollController.hasClients) return;

      _jumpColumnRoughOffset(safeTarget, readSetting);
      if (safeTarget <= 0) {
        await _waitPostFrame();
        return;
      }

      // 等一帧让 ListView 在粗略偏移处完成子节点布局，
      // 否则 observerController.jumpTo 会基于旧视口子项步进并覆盖粗略偏移。
      await _waitPostFrame();
      if (!mounted ||
          generation != _slotSyncGeneration ||
          !scrollController.hasClients ||
          _isUserScrollActive) {
        return;
      }

      await observerController.jumpTo(
        index: safeTarget,
        offset: (offset) => getReaderTopOffset(context),
      );
      await _waitPostFrame();
    } finally {
      if (mounted && generation == _slotSyncGeneration) {
        _suppressViewportSlotSync = false;
        _prefetchImagesAroundSlot(safeTarget, readSetting);
      }
    }
  }

  /// 屏幕方向翻转：自动双页开启时切换模式，位置保持交由设置变更监听统一处理。
  void _handleOrientationMetrics() {
    if (!_isMobilePlatform) return;
    final landscape = isLandscapeWithOutContext();
    if (landscape == _lastLandscape) return;
    _lastLandscape = landscape;
    if (!mounted) return;
    if (!ref.readEffectiveReadSetting().autoDoublePageInLandscape) return;
    unawaited(_applyAutoDoublePage(landscape, jump: true));
  }

  Future<void> _applyAutoDoublePage(bool enable, {required bool jump}) async {
    if (!_isMobilePlatform || !mounted) return;
    final setting = ref.readEffectiveReadSetting();
    if (!setting.autoDoublePageInLandscape) return;
    if (setting.doublePageMode == enable) return;

    _setAutoDoublePageMode(enable);
  }

  void _setAutoDoublePageMode(bool enable) {
    if (!mounted) return;
    ref
        .read(globalSettingNotifierProvider.notifier)
        .updateReadSetting(
          (current) => current.copyWith(doublePageMode: enable),
        );
  }

  // 初始化历史记录控制器，处理进度恢复与落盘。
  void _initHistoryController() {
    // 周期性保存的回调可能在 widget 卸载后仍被触发一次。这里只捕获进程级
    // 单例与 keepAlive 的 notifier 实例，闭包里不再碰 BuildContext / WidgetRef。
    final comicReadNotifier = ref.read(
      comicReadPreferenceNotifierProvider.notifier,
    );
    final readerCubit = context.read<ReaderCubit>();
    final seamlessCubit = context.read<ReaderSeamlessCubit>();

    ReadSettingState readEffectiveSetting() =>
        ComicReadPreferenceService.resolveEffective(
          GlobalSettingStore.instance.state.readSetting,
          comicReadNotifier.currentState.override,
        );

    _historyController = ReaderHistoryController(
      comicId: comicId,
      order: widget.order,
      from: widget.from,
      comicInfo: widget.comicInfo,
      stringSelectCubit: context.read<StringSelectCubit>(),
      getStoredPageIndex: () {
        final setting = readEffectiveSetting();
        final globalSlotIndex = readerCubit.state.currentSlot;
        final slotIndex = seamlessCubit.isSeamlessEnabled()
            ? seamlessCubit.mapGlobalToLocalSlot(globalSlotIndex)
            : globalSlotIndex;
        final enableDoublePage = setting.doublePageMode;
        return getStoredHistoryPageIndex(
          slotIndex: slotIndex,
          enableDoublePage: enableDoublePage,
          insertLeadingBlank:
              enableDoublePage && setting.doublePageLeadingBlank,
        );
      },
      getCurrentChapterOrder: () => _jumpChapter.order,
      getEpInfo: () => epInfo,
      isHistoryEntry: () => _isHistory,
      jumpToGlobalSlot: (target) => _jumpToGlobalSlot(target),
      entryHintName:
          widget.chapterExtern[LocalBookNavigationController.entryHintKey]
              as String?,
      initialPageIndex:
          widget.chapterExtern[ExternalReaderMediaRegistry.initialPageKey]
              as int?,
    );

    unawaited(_historyController.init());
  }

  // 初始化生命周期控制器，订阅菜单/设置变化并执行首帧同步。
  void _initLifecycleController() {
    _lifecycleController = ReaderLifecycleController(
      context: context,
      ref: ref,
      readerCubit: context.read<ReaderCubit>(),
      systemUiController: _systemUiController,
      volumeController: _volumeController,
      autoReadController: _autoReadController,
      historyController: _historyController,
      onRefreshState: () => _refreshState(() {}),
      onSyncSystemUi: ({force = false}) => _syncSystemUi(force: force),
      onFlushImageSizeCache: () {
        final imageContext = _imageSizeContext;
        if (imageContext != null && imageContext.mounted) {
          unawaited(imageContext.read<ImageSizeCubit>().flushNow());
        }
      },
      isDesktopPlatform: () => _isDesktopPlatform,
    );
  }

  // 根据当前章节 order 同步 JumpChapter 和 epInfo，供章节选择器/上下章跳转使用。
  void _syncJumpChapterState({required int order}) {
    final seamlessCubit = context.read<ReaderSeamlessCubit>();
    final ref = seamlessCubit.chapterRefByOrder(order);
    final chapter = seamlessCubit.state.loadedChapters.firstWhere(
      (item) => item.order == order,
      orElse: () => seamlessCubit.state.loadedChapters.first,
    );
    if (ref != null) {
      _jumpChapter.order = order;
      _jumpChapter.chapterId = ref.id;
      _jumpChapter.requestId = ref.requestId;
      _jumpChapter.storageChapterId = ref.storageChapterId;
      _jumpChapter.logicalKey = ref.logicalKey;
      _jumpChapter.chapterExtern = Map<String, dynamic>.from(ref.extern);
      final index = seamlessCubit.catalogIndexByOrder(order);
      _jumpChapter.havePrev = index > 0;
      _jumpChapter.haveNext = index < seamlessCubit.catalogLength - 1;
    }
    epInfo = chapter.epInfo;
  }

  // 章节跳转器集中初始化，后续查找和替换更快。
  void _initJumpChapter(bool isMenuVisible) {
    _jumpChapter = JumpChapter.create(
      _type,
      isMenuVisible,
      comicInfo,
      widget.order,
      widget.chapterId,
      widget.requestId,
      widget.storageChapterId,
      widget.logicalKey,
      Map<String, dynamic>.from(widget.chapterExtern),
      widget.epsNumber,
      comicId,
      widget.from,
    );
  }
}
