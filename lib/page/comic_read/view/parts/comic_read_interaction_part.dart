part of '../comic_read.dart';

extension _ComicReadInteractionPart on _ComicReadPageState {
  Widget _columnModeWidget({required bool enableDoublePage}) {
    final readSetting = ref.readEffectiveReadSetting();
    final isRtl = isReverseRowReadMode(readSetting.readMode);
    final seamlessCubit = context.read<ReaderSeamlessCubit>();
    final seamlessEnabled = seamlessCubit.isSeamlessEnabled();
    final entries = seamlessCubit.buildColumnEntries(readSetting);
    final canLoadPrev = seamlessEnabled
        ? seamlessCubit.canLoadPreviousChapter()
        : _jumpChapter.havePrev;
    final canLoadNext = seamlessEnabled
        ? seamlessCubit.canLoadNextChapter()
        : _jumpChapter.haveNext;

    final allowBoundarySwitch = readSetting.pageTurnBoundarySwitchChapter;

    return VerticalPullNavigator(
      havePrev: allowBoundarySwitch && canLoadPrev,
      haveNext: allowBoundarySwitch && canLoadNext,
      onPrev: () async {
        if (!mounted) return;
        if (seamlessEnabled) {
          final result = await seamlessCubit.triggerBoundary(
            previous: true,
            readSetting: readSetting,
          );
          if (result.targetGlobalSlot != null && mounted) {
            await _jumpToGlobalSlot(
              result.targetGlobalSlot!,
              prependedSlotCount: result.prependedSlotCount,
            );
            SwitchToastService.instance.notifyChapterSwitch(previous: true);
          }
          return;
        }
        await _jumpChapter.jumpToChapter(context, true);
      },
      onNext: () async {
        if (!mounted) return;
        if (seamlessEnabled) {
          final result = await seamlessCubit.triggerBoundary(
            previous: false,
            readSetting: readSetting,
          );
          if (result.targetGlobalSlot != null && mounted) {
            await _jumpToGlobalSlot(
              result.targetGlobalSlot!,
              prependedSlotCount: result.prependedSlotCount,
            );
            SwitchToastService.instance.notifyChapterSwitch(previous: false);
          }
          return;
        }
        await _jumpChapter.jumpToChapter(context, false);
      },
      builder: (context, physics) {
        return ColumnModeWidget(
          comicId: comicId,
          entries: entries,
          enableDoublePage: enableDoublePage,
          isRtl: isRtl,
          soloWidePages: seamlessCubit.soloWidePagesEnabled,
          isWidePageAt: seamlessCubit.soloWideAtOrNull,
          anchorEntryIndex: seamlessCubit.spreadAnchorEntryIndex,
          observerController: observerController,
          scrollController: scrollController,
          from: widget.from,
          parentPhysics: physics,
          disableScroll: _isScrollLockedByMultiTouch,
          preserveScrollPhysics: _inputController.zoomedContinuousScrollActive,
          volumeController: _volumeController,
          shouldIgnoreSlotSync: () =>
              !_isUserScrollActive &&
              (_suppressViewportSlotSync || !_historyController.isSkipped),
          onUserScrollActiveChanged: (active) {
            _isUserScrollActive = active;
            ReaderActivityGate.instance.setScrolling(active);
          },
          onGlobalSlotChanged: seamlessEnabled
              ? (globalSlot) async {
                  _prefetchImagesAroundSlot(globalSlot, readSetting);
                  // 自然翻页只走这条回调，`_jumpToGlobalSlot` 不参与；
                  // 不同步到会话总线的话「切换提示 → 翻页提示」开关永远不会触发。
                  ReaderSessionCoordinator.instance.updateProgress(
                    currentSlot: globalSlot,
                    totalSlots: seamlessCubit.resolveTotalSlots(readSetting),
                  );
                  final result = await seamlessCubit.onGlobalSlotObserved(
                    globalSlot,
                    readSetting,
                  );
                  _prefetchImagesAroundSlot(globalSlot, readSetting);
                  if (result.targetGlobalSlot != null && mounted) {
                    await _jumpToGlobalSlot(
                      result.targetGlobalSlot!,
                      prependedSlotCount: result.prependedSlotCount,
                    );
                  }
                }
              : (globalSlot) {
                  _prefetchImagesAroundSlot(globalSlot, readSetting);
                  ReaderSessionCoordinator.instance.updateProgress(
                    currentSlot: globalSlot,
                    totalSlots: seamlessCubit.resolveTotalSlots(readSetting),
                  );
                },
          onTransitionAction: seamlessEnabled
              ? (nextOrder) async {
                  final result = await seamlessCubit.onTransitionAction(
                    nextOrder,
                    readSetting,
                    context.read<ReaderCubit>().state.currentSlot,
                  );
                  if (result.targetGlobalSlot != null && mounted) {
                    await _jumpToGlobalSlot(
                      result.targetGlobalSlot!,
                      prependedSlotCount: result.prependedSlotCount,
                    );
                  }
                }
              : (_) {},
        );
      },
    );
  }

  Widget _rowModeWidget() {
    final readSetting = ref.watchEffectiveReadSetting();
    final seamlessCubit = context.read<ReaderSeamlessCubit>();
    final seamlessEnabled = seamlessCubit.isSeamlessEnabled();
    final entries = seamlessCubit.buildRowEntries(readSetting);
    final canLoadPrev = seamlessEnabled
        ? seamlessCubit.canLoadPreviousChapter()
        : _jumpChapter.havePrev;
    final canLoadNext = seamlessEnabled
        ? seamlessCubit.canLoadNextChapter()
        : _jumpChapter.haveNext;
    return RowModeWidget(
      key: ValueKey(readSetting.readMode.toString()),
      comicId: comicId,
      entries: entries,
      soloWidePages: seamlessCubit.soloWidePagesEnabled,
      isWidePageAt: seamlessCubit.soloWideAtOrNull,
      anchorEntryIndex: seamlessCubit.spreadAnchorEntryIndex,
      pageController: _pageController,
      scrollPhysics: _isScrollLockedByMultiTouch
          ? const NeverScrollableScrollPhysics()
          : ref.watch(
              globalSettingNotifierProvider.select(
                (state) => state.eInkSetting.shouldRemoveScrollBounce,
              ),
            )
          ? const ClampingScrollPhysics()
          : const BouncingScrollPhysics(),
      onPageDragStart: _inputController.restoreScaleForPageDrag,
      from: widget.from,
      jumpChapter: _jumpChapter,
      volumeController: _volumeController,
      havePrev: canLoadPrev,
      haveNext: canLoadNext,
      onGlobalSlotChanged: seamlessEnabled
          ? (globalSlot) async {
              _prefetchImagesAroundSlot(globalSlot, readSetting);
              // 见列模式同名回调处的注释：自然翻页必须显式喂会话总线。
              ReaderSessionCoordinator.instance.updateProgress(
                currentSlot: globalSlot,
                totalSlots: seamlessCubit.resolveTotalSlots(readSetting),
              );
              final result = await seamlessCubit.onGlobalSlotObserved(
                globalSlot,
                readSetting,
              );
              _prefetchImagesAroundSlot(globalSlot, readSetting);
              if (result.targetGlobalSlot != null && mounted) {
                await _jumpToGlobalSlot(
                  result.targetGlobalSlot!,
                  prependedSlotCount: result.prependedSlotCount,
                );
              }
            }
          : (globalSlot) {
              _prefetchImagesAroundSlot(globalSlot, readSetting);
              ReaderSessionCoordinator.instance.updateProgress(
                currentSlot: globalSlot,
                totalSlots: seamlessCubit.resolveTotalSlots(readSetting),
              );
            },
      onEdgePrevious: seamlessEnabled
          ? () async {
              final result = await seamlessCubit.triggerBoundary(
                previous: true,
                readSetting: readSetting,
              );
              if (result.targetGlobalSlot != null && mounted) {
                await _jumpToGlobalSlot(
                  result.targetGlobalSlot!,
                  prependedSlotCount: result.prependedSlotCount,
                );
                SwitchToastService.instance.notifyChapterSwitch(previous: true);
              }
            }
          : null,
      onEdgeNext: seamlessEnabled
          ? () async {
              final result = await seamlessCubit.triggerBoundary(
                previous: false,
                readSetting: readSetting,
              );
              if (result.targetGlobalSlot != null && mounted) {
                await _jumpToGlobalSlot(
                  result.targetGlobalSlot!,
                  prependedSlotCount: result.prependedSlotCount,
                );
                SwitchToastService.instance.notifyChapterSwitch(
                  previous: false,
                );
              }
            }
          : null,
      onTransitionAction: seamlessEnabled
          ? (nextOrder) async {
              final result = await seamlessCubit.onTransitionAction(
                nextOrder,
                readSetting,
                context.read<ReaderCubit>().state.currentSlot,
              );
              if (result.targetGlobalSlot != null && mounted) {
                await _jumpToGlobalSlot(
                  result.targetGlobalSlot!,
                  prependedSlotCount: result.prependedSlotCount,
                );
              }
            }
          : (_) {},
    );
  }

  Future<void> _switchChapterByAction({required bool previous}) async {
    if (_isChapterSwitching || !mounted) return;
    _isChapterSwitching = true;
    try {
      await _jumpChapterWithOptionalConfirm(
        previous: previous,
        userInitiated: true,
      );
    } finally {
      _isChapterSwitching = false;
    }
  }

  Future<void> _handleBoundaryChapterSwitch({required bool previous}) async {
    if (_isChapterSwitching || !mounted) return;
    _isChapterSwitching = true;
    try {
      final readSetting = ref.readEffectiveReadSetting();
      final seamlessCubit = context.read<ReaderSeamlessCubit>();
      if (seamlessCubit.isSeamlessEnabled()) {
        final canLoad = previous
            ? seamlessCubit.canLoadPreviousChapter()
            : seamlessCubit.canLoadNextChapter();
        if (!canLoad) {
          if (previous) {
            SwitchToastService.instance.notifyFirstPage();
          } else {
            SwitchToastService.instance.notifyLastPage();
          }
          return;
        }
        final result = await seamlessCubit.triggerBoundary(
          previous: previous,
          readSetting: readSetting,
        );
        if (!mounted) return;
        if (result.targetGlobalSlot != null) {
          await _jumpToGlobalSlot(
            result.targetGlobalSlot!,
            prependedSlotCount: result.prependedSlotCount,
          );
          SwitchToastService.instance.notifyChapterSwitch(previous: previous);
        } else if (!previous && result.didLoad) {
          final currentSlot = context.read<ReaderCubit>().state.currentSlot;
          final totalSlots = seamlessCubit.resolveTotalSlots(readSetting);
          if (currentSlot + 1 < totalSlots) {
            await _jumpToGlobalSlot(currentSlot + 1);
            SwitchToastService.instance.notifyChapterSwitch(previous: false);
          }
        }
        return;
      }
      await _jumpChapterWithOptionalConfirm(
        previous: previous,
        userInitiated: false,
      );
    } finally {
      _isChapterSwitching = false;
    }
  }

  Future<void> _jumpChapterWithOptionalConfirm({
    required bool previous,
    bool userInitiated = false,
  }) async {
    final hasTarget = previous ? _jumpChapter.havePrev : _jumpChapter.haveNext;
    if (!hasTarget) {
      if (userInitiated) {
        SwitchToastService.instance.notifyChapterBoundary(
          previous: previous,
          userInitiated: true,
        );
      } else if (previous) {
        SwitchToastService.instance.notifyFirstPage();
      } else {
        SwitchToastService.instance.notifyLastPage();
      }
      return;
    }
    if (ReaderChapterJumpPreference.confirmBeforeJump.value) {
      final confirmed = await buttonDialog(
        context,
        t.reader.jumpToChapterTitle,
        t.reader.jumpToChapterMessage(
          chapter: previous ? t.reader.previousChapter : t.reader.nextChapter,
        ),
        useRootNavigator: comicInfo is ExternalReaderChapterLaunch
            ? false
            : null,
      );
      if (!confirmed || !mounted) return;
    }
    await _jumpChapter.jumpToChapter(context, previous);
  }
}
