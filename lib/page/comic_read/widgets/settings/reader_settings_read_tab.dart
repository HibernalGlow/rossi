part of 'reader_settings_sheet.dart';

class _ReaderSettingsReadTab extends StatelessWidget {
  final ValueChanged<bool>? onLandscapeChanged;
  final String source;
  final String comicId;

  const _ReaderSettingsReadTab({
    this.onLandscapeChanged,
    this.source = '',
    this.comicId = '',
  });

  @override
  Widget build(BuildContext context) {
    return _SettingsTabContent(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _ReadModeSection(onLandscapeChanged: onLandscapeChanged),
          const SizedBox(height: 18),
          const _ThemeModeSection(),
          const SizedBox(height: 18),
          const _ReadBackgroundSection(),
          const SizedBox(height: 18),
          const _AutoReadSection(),
          const SizedBox(height: 18),
          const _PreloadSection(),
          const SizedBox(height: 18),
          const _ImageDecodeSection(),
          const SizedBox(height: 18),
          const _ReadExperienceSection(),
        ],
      ),
    );
  }
}

/// 阅读模式区：同一套组件，全局 tab 和本漫 tab 共用。
///
/// 读目标值、显示有效值（本漫 tab 无覆盖时显示的即全局值，不搞特殊状态）；
/// 写走 scope 路由（全局 tab 写全局，本漫 tab 写 patch）。
class _ReadModeSection extends ConsumerWidget {
  final ValueChanged<bool>? onLandscapeChanged;

  const _ReadModeSection({this.onLandscapeChanged});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final globalSettingNotifier = ref.read(
      globalSettingNotifierProvider.notifier,
    );
    final isDesktopPlatform =
        !kIsWeb &&
        (BreezePlatform.isWindows ||
            BreezePlatform.isLinux ||
            BreezePlatform.isMacOS);
    final isMobilePlatform =
        !kIsWeb && (BreezePlatform.isAndroid || BreezePlatform.isIOS || isOhos);
    // 本漫 tab 读有效值：无覆盖时显示的即全局值，不搞特殊状态；
    // 点选即写覆盖（点当前高亮的值 = 再确认一次，无变化不写库）。
    final effective = ref.watchTargetReadSetting();
    final readMode = effective.readMode;

    Future<void> selectReadMode(int mode) async {
      HapticFeedback.selectionClick();
      await ref.updateEffectiveReadSetting(
        effective,
        (current) => current.copyWith(readMode: mode),
      );
    }

    final hasPerComicOverride =
        ref.watch(
          comicReadPreferenceNotifierProvider.select((state) => state.override),
        ) !=
        null;

    return _SettingsSection(
      title: t.reader.readingMode,
      // 本漫 tab 有覆盖时标题右边挂“跟随全局”：删整行本漫设置，回到全局值。
      trailing: !context.isEditingPerComic || !hasPerComicOverride
          ? null
          : CalmButton(
              label: t.reader.perComicFollowGlobal,
              variant: CalmButtonVariant.ghost,
              size: CalmButtonSize.xs,
              icon: Icons.restart_alt_rounded,
              onPressed: () async {
                HapticFeedback.selectionClick();
                await ref
                    .read(comicReadPreferenceNotifierProvider.notifier)
                    .clearOverride();
              },
            ),
      children: [
        _SettingsChipRow([
          _SettingsChoiceChip(
            title: t.reader.webtoon,
            selected: readMode == 0,
            onTap: () => selectReadMode(0),
          ),
          _SettingsChoiceChip(
            title: t.reader.singlePageLtr,
            selected: readMode == 1,
            onTap: () => selectReadMode(1),
          ),
          _SettingsChoiceChip(
            title: t.reader.singlePageRtl,
            selected: readMode == 2,
            onTap: () => selectReadMode(2),
          ),
        ]),
        // 横屏阅读是设备级开关，只写全局；本漫 tab 里隐藏。
        if (!isDesktopPlatform &&
            onLandscapeChanged != null &&
            !context.isEditingPerComic)
          _SettingsSwitchTile(
            title: t.reader.landscapeReader,
            subtitle: t.reader.landscapeReaderSubtitle,
            value: effective.landscapeReader,
            onChanged: (value) {
              globalSettingNotifier.updateReadSetting(
                (current) => current.copyWith(landscapeReader: value),
              );
              onLandscapeChanged!(value);
            },
          ),
        if (!isDesktopPlatform)
          _SettingsSwitchTile(
            title: t.reader.showStatusBar,
            subtitle: t.reader.showStatusBarSubtitle,
            value: effective.showStatusBar,
            onChanged: (value) {
              globalSettingNotifier.updateReadSetting(
                (current) => current.copyWith(showStatusBar: value),
              );
            },
          ),
        _SettingsSwitchTile(
          title: t.reader.doublePage,
          subtitle: t.reader.doublePageSubtitle,
          value: effective.doublePageMode,
          onChanged: (value) async {
            HapticFeedback.selectionClick();
            await ref.updateEffectiveReadSetting(
              effective,
              (current) => current.copyWith(doublePageMode: value),
            );
          },
        ),
        if (isMobilePlatform && !context.isEditingPerComic)
          _SettingsSwitchTile(
            title: t.reader.autoDoublePage,
            subtitle: t.reader.autoDoublePageSubtitle,
            value: effective.autoDoublePageInLandscape,
            onChanged: (value) {
              HapticFeedback.selectionClick();
              globalSettingNotifier.updateReadSetting(
                (current) => current.copyWith(autoDoublePageInLandscape: value),
              );
            },
          ),
        if (effective.doublePageMode && effective.readMode != 0)
          _SettingsSwitchTile(
            title: t.reader.doublePageSeamless,
            subtitle: t.reader.doublePageSeamlessSubtitle,
            value: effective.doublePageSeamless,
            onChanged: (value) async {
              HapticFeedback.selectionClick();
              await ref.updateEffectiveReadSetting(
                effective,
                (current) => current.copyWith(doublePageSeamless: value),
              );
            },
          ),
        if (effective.doublePageMode)
          _SettingsSwitchTile(
            title: t.reader.doublePageLeadingBlank,
            subtitle: t.reader.doublePageLeadingBlankSubtitle,
            value: effective.doublePageLeadingBlank,
            onChanged: (value) async {
              HapticFeedback.selectionClick();
              await ref.updateEffectiveReadSetting(
                effective,
                (current) => current.copyWith(doublePageLeadingBlank: value),
              );
            },
          ),
      ],
    );
  }
}

class _ThemeModeSection extends ConsumerWidget {
  const _ThemeModeSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final globalSettingState = ref.watch(globalSettingNotifierProvider);
    final globalSettingNotifier = ref.read(
      globalSettingNotifierProvider.notifier,
    );

    return _SettingsSection(
      title: t.reader.themeMode,
      children: [
        _SettingsChipRow([
          _SettingsChoiceChip(
            title: t.common.lightMode,
            selected: globalSettingState.themeMode == ThemeMode.light,
            onTap: () {
              if (globalSettingState.themeMode == ThemeMode.light) {
                return;
              }
              globalSettingNotifier.updateState(
                (current) => current.copyWith(themeMode: ThemeMode.light),
              );
            },
          ),
          _SettingsChoiceChip(
            title: t.common.darkMode,
            selected: globalSettingState.themeMode == ThemeMode.dark,
            onTap: () {
              if (globalSettingState.themeMode == ThemeMode.dark) {
                return;
              }
              globalSettingNotifier.updateState(
                (current) => current.copyWith(themeMode: ThemeMode.dark),
              );
            },
          ),
          _SettingsChoiceChip(
            title: t.common.followSystem,
            selected: globalSettingState.themeMode == ThemeMode.system,
            onTap: () {
              if (globalSettingState.themeMode == ThemeMode.system) {
                return;
              }
              globalSettingNotifier.updateState(
                (current) => current.copyWith(themeMode: ThemeMode.system),
              );
            },
          ),
        ]),
      ],
    );
  }
}

class _AutoReadSection extends ConsumerWidget {
  const _AutoReadSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final effective = ref.watchTargetReadSetting();

    return _SettingsSection(
      title: t.reader.autoRead,
      children: [
        _SettingsSwitchTile(
          title: t.reader.autoRead,
          subtitle: t.reader.autoReadSubtitle,
          value: effective.autoScroll,
          onChanged: (value) {
            HapticFeedback.selectionClick();
            ref.updateEffectiveReadSetting(
              effective,
              (current) => current.copyWith(autoScroll: value),
            );
          },
        ),
        if (effective.autoScroll)
          _SettingsSwitchTile(
            title: t.reader.autoReadHidePauseButton,
            subtitle: t.reader.autoReadHidePauseButtonSubtitle,
            value: effective.autoScrollHidePauseButton,
            onChanged: (value) {
              HapticFeedback.selectionClick();
              ref.updateEffectiveReadSetting(
                effective,
                (current) => current.copyWith(autoScrollHidePauseButton: value),
              );
            },
          ),
        if (effective.autoScroll)
          _SettingsSwitchTile(
            title: t.reader.autoReadSmooth,
            subtitle: t.reader.autoReadSmoothSubtitle,
            value: effective.autoScrollSmooth,
            onChanged: (value) {
              HapticFeedback.selectionClick();
              ref.updateEffectiveReadSetting(
                effective,
                (current) => current.copyWith(autoScrollSmooth: value),
              );
            },
          ),
        if (effective.autoScroll)
          _SettingsSliderCard(
            title: t.reader.webtoonScrollDistance,
            value: effective.autoScrollColumnDistancePercent.clamp(10, 100),
            min: 10,
            max: 100,
            divisions: 90,
            suffix: t.reader.screenHeightPercent,
            onChanged: (value) {
              final percent = value.clamp(10, 100);
              HapticFeedback.selectionClick();
              ref.updateEffectiveReadSetting(
                effective,
                (current) =>
                    current.copyWith(autoScrollColumnDistancePercent: percent),
              );
            },
          ),
        if (effective.autoScroll)
          _SettingsSliderCard(
            title: t.reader.webtoonScrollInterval,
            value: effective.autoScrollColumnIntervalMs.clamp(300, 5000),
            min: 300,
            max: 5000,
            divisions: 47,
            suffix: t.reader.milliseconds,
            onChanged: (value) {
              final intervalMs = value.clamp(300, 5000);
              HapticFeedback.selectionClick();
              ref.updateEffectiveReadSetting(
                effective,
                (current) =>
                    current.copyWith(autoScrollColumnIntervalMs: intervalMs),
              );
            },
          ),
        if (effective.autoScroll)
          _SettingsSliderCard(
            title: t.reader.singlePageScrollInterval,
            value: effective.autoScrollPageIntervalMs.clamp(800, 10000),
            min: 800,
            max: 10000,
            divisions: 92,
            suffix: t.reader.milliseconds,
            onChanged: (value) {
              final intervalMs = value.clamp(800, 10000);
              HapticFeedback.selectionClick();
              ref.updateEffectiveReadSetting(
                effective,
                (current) =>
                    current.copyWith(autoScrollPageIntervalMs: intervalMs),
              );
            },
          ),
      ],
    );
  }
}

class _PreloadSection extends ConsumerWidget {
  const _PreloadSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final effective = ref.watchTargetReadSetting();

    return _SettingsSection(
      title: t.reader.preload,
      children: [
        _SettingsDropdownTile(
          title: t.reader.preloadImageCount,
          subtitle: t.reader.preloadImageCountSubtitle,
          value: effective.preloadImageCount.clamp(2, 10).toInt(),
          values: List<int>.generate(9, (index) => index + 2),
          onChanged: (value) {
            HapticFeedback.selectionClick();
            ref.updateEffectiveReadSetting(
              effective,
              (current) => current.copyWith(preloadImageCount: value),
            );
          },
        ),
        _SettingsDropdownTile(
          title: t.reader.preloadChapterCount,
          subtitle: t.reader.preloadChapterCountSubtitle,
          value: effective.preloadChapterCount.clamp(1, 3).toInt(),
          values: List<int>.generate(3, (index) => index + 1),
          onChanged: (value) {
            HapticFeedback.selectionClick();
            ref.updateEffectiveReadSetting(
              effective,
              (current) => current.copyWith(preloadChapterCount: value),
            );
          },
        ),
      ],
    );
  }
}

class _ImageDecodeSection extends ConsumerWidget {
  const _ImageDecodeSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final effective = ref.watchTargetReadSetting();

    Future<void> selectDecodeMode(ReaderImageDecodeMode mode) async {
      if (effective.imageDecodeMode == mode) return;
      HapticFeedback.selectionClick();
      await ref.updateEffectiveReadSetting(
        effective,
        (current) => current.copyWith(imageDecodeMode: mode),
      );
    }

    return _SettingsSection(
      title: t.reader.imageDecodeMode,
      children: [
        _SettingsChipRow([
          _SettingsChoiceChip(
            title: t.reader.imageDecodeSmart,
            selected: effective.imageDecodeMode == ReaderImageDecodeMode.smart,
            onTap: () => selectDecodeMode(ReaderImageDecodeMode.smart),
          ),
          _SettingsChoiceChip(
            title: t.reader.imageDecodeScreen,
            selected:
                effective.imageDecodeMode == ReaderImageDecodeMode.screenFit,
            onTap: () => selectDecodeMode(ReaderImageDecodeMode.screenFit),
          ),
          _SettingsChoiceChip(
            title: t.reader.imageDecodeOriginal,
            selected:
                effective.imageDecodeMode == ReaderImageDecodeMode.original,
            onTap: () => selectDecodeMode(ReaderImageDecodeMode.original),
          ),
        ]),
        _SettingsNoticeCard(
          text: switch (effective.imageDecodeMode) {
            ReaderImageDecodeMode.smart => t.reader.imageDecodeSmartSubtitle,
            ReaderImageDecodeMode.screenFit =>
              t.reader.imageDecodeScreenSubtitle,
            ReaderImageDecodeMode.original =>
              t.reader.imageDecodeOriginalSubtitle,
          },
        ),
      ],
    );
  }
}

class _ReadBackgroundSection extends ConsumerWidget {
  const _ReadBackgroundSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final effective = ref.watchTargetReadSetting();

    Future<void> selectBackground(ReaderBackgroundMode mode) async {
      if (effective.readerBackgroundMode == mode) return;
      HapticFeedback.selectionClick();
      await ref.updateEffectiveReadSetting(
        effective,
        (current) => current.copyWith(readerBackgroundMode: mode),
      );
    }

    return _SettingsSection(
      title: t.reader.background,
      children: [
        _SettingsChipRow([
          _SettingsChoiceChip(
            title: t.reader.auto,
            selected:
                effective.readerBackgroundMode == ReaderBackgroundMode.auto,
            onTap: () => selectBackground(ReaderBackgroundMode.auto),
          ),
          _SettingsChoiceChip(
            title: t.reader.black,
            selected:
                effective.readerBackgroundMode == ReaderBackgroundMode.black,
            onTap: () => selectBackground(ReaderBackgroundMode.black),
          ),
          _SettingsChoiceChip(
            title: t.reader.white,
            selected:
                effective.readerBackgroundMode == ReaderBackgroundMode.white,
            onTap: () => selectBackground(ReaderBackgroundMode.white),
          ),
          _SettingsChoiceChip(
            title: t.reader.grey,
            selected:
                effective.readerBackgroundMode == ReaderBackgroundMode.grey,
            onTap: () => selectBackground(ReaderBackgroundMode.grey),
          ),
        ]),
      ],
    );
  }
}

class _ReadExperienceSection extends ConsumerWidget {
  const _ReadExperienceSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final effective = ref.watchTargetReadSetting();

    return _SettingsSection(
      title: t.reader.readingExperience,
      children: [
        _SettingsSwitchTile(
          title: t.reader.disableAnimation,
          subtitle: t.reader.disableAnimationSubtitle,
          value: effective.noAnimation,
          onChanged: (value) {
            HapticFeedback.selectionClick();
            ref.updateEffectiveReadSetting(
              effective,
              (current) => current.copyWith(noAnimation: value),
            );
          },
        ),
        _SettingsSwitchTile(
          title: t.reader.showChapterTransitionCard,
          subtitle: t.reader.showChapterTransitionCardSubtitle,
          value: effective.showChapterTransitionCard,
          onChanged: (value) {
            HapticFeedback.selectionClick();
            ref.updateEffectiveReadSetting(
              effective,
              (current) => current.copyWith(showChapterTransitionCard: value),
            );
          },
        ),
        _SettingsSwitchTile(
          title: t.reader.readFilter,
          subtitle: t.reader.readFilterSubtitle,
          value: effective.readFilterEnabled,
          onChanged: (value) {
            HapticFeedback.selectionClick();
            ref.updateEffectiveReadSetting(
              effective,
              (current) => current.copyWith(readFilterEnabled: value),
            );
          },
        ),
        if (effective.readFilterEnabled)
          _SettingsSliderCard(
            title: t.reader.filterIntensity,
            value: effective.readFilterOpacityPercent.clamp(0, 100),
            min: 0,
            max: 100,
            divisions: 100,
            suffix: t.reader.percent,
            onChanged: (value) {
              final percent = value.clamp(0, 100);
              ref.updateEffectiveReadSetting(
                effective,
                (current) =>
                    current.copyWith(readFilterOpacityPercent: percent),
              );
            },
          ),
        _SettingsSwitchTile(
          title: t.reader.einkOptimization,
          subtitle: t.reader.einkOptimizationSubtitle,
          value: effective.einkOptimization,
          onChanged: (value) {
            HapticFeedback.selectionClick();
            ref.updateEffectiveReadSetting(
              effective,
              (current) => current.copyWith(einkOptimization: value),
            );
          },
        ),
        if (effective.einkOptimization)
          _SettingsSliderCard(
            title: t.reader.einkDelay,
            value: effective.einkDelayMs.clamp(50, 500),
            min: 50,
            max: 500,
            divisions: 45,
            suffix: t.reader.milliseconds,
            onChanged: (value) {
              final delayMs = value.clamp(50, 500);
              ref.updateEffectiveReadSetting(
                effective,
                (current) => current.copyWith(einkDelayMs: delayMs),
              );
            },
          ),
        _SettingsSwitchTile(
          title: t.reader.sidePadding,
          subtitle: t.reader.sidePaddingSubtitle,
          value: effective.sidePaddingEnabled,
          onChanged: (value) {
            HapticFeedback.selectionClick();
            ref.updateEffectiveReadSetting(
              effective,
              (current) => current.copyWith(sidePaddingEnabled: value),
            );
          },
        ),
        if (effective.sidePaddingEnabled)
          _SettingsSliderCard(
            title: t.reader.sidePaddingPercent,
            value: effective.sidePaddingPercent.clamp(0, 30),
            min: 0,
            max: 30,
            divisions: 30,
            suffix: t.reader.percent,
            onChanged: (value) {
              final percent = value.clamp(0, 30);
              ref.updateEffectiveReadSetting(
                effective,
                (current) => current.copyWith(sidePaddingPercent: percent),
              );
            },
          ),
      ],
    );
  }
}
