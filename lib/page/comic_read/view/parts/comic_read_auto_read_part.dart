part of '../comic_read.dart';

extension _ComicReadAutoReadPart on _ComicReadPageState {
  // 每次构建时同步自动阅读状态：开关、模式、间隔变化都会重配。
  void _syncAutoRead({
    required ReadSettingState readSetting,
    required int readMode,
  }) {
    _autoReadController.sync(
      readSetting: readSetting,
      readMode: readMode,
      canTick: () {
        final readerState = context.read<ReaderCubit>().state;
        return !readerState.isMenuVisible &&
            !readerState.isSliderRolling &&
            !readerState.isComicRolling;
      },
      onTick: _actionController.onAutoReadTick,
    );
  }

  // 仅暂停计时，不改动用户设置项本身。
  void _toggleAutoReadPaused() {
    _refreshState(() {});
    final effective = ref.readEffectiveReadSetting();
    _autoReadController.togglePaused(
      readSetting: effective,
      readMode: effective.readMode,
      canTick: () {
        final readerState = context.read<ReaderCubit>().state;
        return !readerState.isMenuVisible &&
            !readerState.isSliderRolling &&
            !readerState.isComicRolling;
      },
      onTick: _actionController.onAutoReadTick,
    );
  }

  // 自动阅读悬浮控制按钮。
  Widget _autoReadControlWidget() {
    // 外层同时订阅本漫覆盖：本漫改了 autoScroll 也要 rebuild。
    return Consumer(
      builder: (context, ref, _) {
        // 只在覆盖值真的变化时重建。
        ref.watch(
          comicReadPreferenceNotifierProvider.select(
            (state) => state.override?.setting,
          ),
        );
        // 只在影响自动阅读按钮的全局项变化时重建。
        final (leftHandMode, eInkInstant) = ref.watch(
          globalSettingNotifierProvider.select(
            (state) => (state.leftHandModeEnabled, state.eInkSetting.enabled),
          ),
        );
        final readSetting = ref.watchEffectiveReadSetting();
        // 有效值变化就重配 ticker：改设置即时生效（全局/本漫统一）。
        // sync 内部有 configChanged 判断，无变化不重配，无副作用。
        _syncAutoRead(readSetting: readSetting, readMode: readSetting.readMode);
        if (readSetting.autoScroll == false ||
            readSetting.autoScrollHidePauseButton) {
          return const Positioned.fill(
            child: IgnorePointer(child: SizedBox.shrink()),
          );
        }

        return BlocSelector<ReaderCubit, ReaderState, bool>(
          selector: (state) => state.isMenuVisible,
          builder: (context, isMenuVisible) {
            final bottomSafe = context.bottomSafeHeight;
            return AnimatedPositioned(
              duration: eInkInstant
                  ? Duration.zero
                  : const Duration(milliseconds: 300),
              curve: Curves.easeOutCubic,
              left: leftHandMode ? 14 : null,
              right: leftHandMode ? null : 14,
              bottom: (isMenuVisible ? 122.0 : 14.0) + bottomSafe,
              child: FloatingActionButton.small(
                heroTag: 'comic_auto_read_toggle',
                tooltip: _autoReadController.isPaused
                    ? t.reader.resumeAutoRead
                    : t.reader.pauseAutoRead,
                onPressed: _toggleAutoReadPaused,
                child: AnimatedSwitcher(
                  duration: eInkInstant
                      ? Duration.zero
                      : const Duration(milliseconds: 220),
                  transitionBuilder: (child, animation) {
                    return ScaleTransition(scale: animation, child: child);
                  },
                  child: Icon(
                    _autoReadController.isPaused
                        ? Icons.play_arrow_rounded
                        : Icons.pause_rounded,
                    key: ValueKey(_autoReadController.isPaused),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}
