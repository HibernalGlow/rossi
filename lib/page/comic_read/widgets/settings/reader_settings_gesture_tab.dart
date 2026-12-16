part of 'reader_settings_sheet.dart';

class _ReaderSettingsGestureTab extends StatelessWidget {
  final bool isAndroidPhone;

  const _ReaderSettingsGestureTab({required this.isAndroidPhone});

  @override
  Widget build(BuildContext context) {
    return _SettingsTabContent(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _TapPageTurnModeSection(),
          const SizedBox(height: 18),
          const _WebtoonTapPageTurnSection(),
          const SizedBox(height: 18),
          const _WebtoonScrollSection(),
          const SizedBox(height: 18),
          const _DoubleTapSection(),
          if (isAndroidPhone) const SizedBox(height: 18),
          if (isAndroidPhone) const _VolumeKeyPageTurnSection(),
          const SizedBox(height: 18),
          const _ZoomedScrollSection(),
        ],
      ),
    );
  }
}

/// 条漫放大后把单指纵向拖动交给列表继续滚动。
///
/// 只影响条漫模式；列表锁定滚动时仍保留父级物理，
/// 由 ReaderInputController 内的转交逻辑手动驱动。
class _ZoomedScrollSection extends ConsumerWidget {
  const _ZoomedScrollSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final effective = ref.watchTargetReadSetting();

    return _SettingsSection(
      title: t.reader.experimentalFeatures,
      children: [
        _SettingsSwitchTile(
          title: t.reader.zoomedContinuousScroll,
          subtitle: t.reader.zoomedContinuousScrollSubtitle,
          value: effective.zoomedContinuousScroll,
          onChanged: (value) {
            ref.updateEffectiveReadSetting(
              effective,
              (current) => current.copyWith(zoomedContinuousScroll: value),
            );
          },
        ),
      ],
    );
  }
}

class _TapPageTurnModeSection extends ConsumerWidget {
  const _TapPageTurnModeSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final effective = ref.watchTargetReadSetting();
    final mode = effective.tapPageTurnMode;

    return _SettingsSection(
      title: t.reader.pageMode,
      children: [
        _SettingsChipRow([
          _SettingsChoiceChip(
            title: t.reader.fullscreen,
            selected: mode == ReaderTapPageTurnMode.fullScreen,
            onTap: () {
              if (mode == ReaderTapPageTurnMode.fullScreen) {
                return;
              }
              ref.updateEffectiveReadSetting(
                effective,
                (current) => current.copyWith(
                  tapPageTurnMode: ReaderTapPageTurnMode.fullScreen,
                ),
              );
            },
          ),
          _SettingsChoiceChip(
            title: t.reader.leftHandMode,
            selected: mode == ReaderTapPageTurnMode.leftHand,
            onTap: () {
              if (mode == ReaderTapPageTurnMode.leftHand) {
                return;
              }
              ref.updateEffectiveReadSetting(
                effective,
                (current) => current.copyWith(
                  tapPageTurnMode: ReaderTapPageTurnMode.leftHand,
                ),
              );
            },
          ),
          _SettingsChoiceChip(
            title: t.reader.rightHandMode,
            selected: mode == ReaderTapPageTurnMode.rightHand,
            onTap: () {
              if (mode == ReaderTapPageTurnMode.rightHand) {
                return;
              }
              ref.updateEffectiveReadSetting(
                effective,
                (current) => current.copyWith(
                  tapPageTurnMode: ReaderTapPageTurnMode.rightHand,
                ),
              );
            },
          ),
        ]),
        _SettingsSwitchTile(
          title: t.reader.reverseHorizontalPageTurn,
          subtitle: t.reader.reverseHorizontalPageTurnSubtitle,
          value: effective.reverseHorizontalPageTurn,
          onChanged: (value) {
            ref.updateEffectiveReadSetting(
              effective,
              (current) => current.copyWith(reverseHorizontalPageTurn: value),
            );
          },
        ),
      ],
    );
  }
}

class _WebtoonTapPageTurnSection extends ConsumerWidget {
  const _WebtoonTapPageTurnSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final effective = ref.watchTargetReadSetting();

    return _SettingsSection(
      title: t.reader.webtoonTapPageTurn,
      children: [
        _SettingsSwitchTile(
          title: t.reader.enableWebtoonTapPageTurn,
          subtitle: t.reader.webtoonTapPageTurnSubtitle,
          value: effective.tapPageTurnInWebtoon,
          onChanged: (value) {
            ref.updateEffectiveReadSetting(
              effective,
              (current) => current.copyWith(tapPageTurnInWebtoon: value),
            );
          },
        ),
      ],
    );
  }
}

/// 仅保存在本机偏好（[localPreferenceProvider]）的条漫滑动限速设置，不随配置同步。
class _WebtoonScrollSection extends ConsumerWidget {
  const _WebtoonScrollSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final webtoon = ref.watch(
      localPreferenceProvider.select((state) => state.webtoon),
    );

    return _SettingsSection(
      title: t.reader.webtoonScrollSection,
      children: [
        _SettingsSwitchTile(
          title: t.reader.webtoonScrollLimit,
          subtitle: t.reader.webtoonScrollLimitSubtitle,
          value: webtoon.limitEnabled,
          onChanged: (value) {
            HapticFeedback.selectionClick();
            unawaited(
              ref
                  .read(localPreferenceProvider.notifier)
                  .setWebtoonScroll(limitEnabled: value),
            );
          },
        ),
        if (webtoon.limitEnabled)
          _SettingsSliderCard(
            title: t.reader.webtoonScrollSpeed,
            value: webtoon.speedPercent,
            min: minWebtoonScrollSpeedPercent,
            max: maxWebtoonScrollSpeedPercent,
            divisions:
                maxWebtoonScrollSpeedPercent - minWebtoonScrollSpeedPercent,
            suffix: t.reader.percent,
            onChanged: (value) {
              unawaited(
                ref
                    .read(localPreferenceProvider.notifier)
                    .setWebtoonScroll(speedPercent: value),
              );
            },
          ),
      ],
    );
  }
}

class _DoubleTapSection extends ConsumerWidget {
  const _DoubleTapSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final effective = ref.watchTargetReadSetting();

    return _SettingsSection(
      title: t.reader.doubleTapAction,
      children: [
        _SettingsSwitchTile(
          title: t.reader.doubleTapZoom,
          subtitle: t.reader.doubleTapZoomSubtitle,
          value: effective.doubleTapZoom,
          onChanged: (value) {
            ref.updateEffectiveReadSetting(
              effective,
              (current) => current.copyWith(
                doubleTapZoom: value,
                doubleTapOpenMenu: value ? false : current.doubleTapOpenMenu,
              ),
            );
          },
        ),
        _SettingsSwitchTile(
          title: t.reader.doubleTapOpenMenu,
          subtitle: t.reader.doubleTapOpenMenuSubtitle,
          value: effective.doubleTapOpenMenu,
          onChanged: (value) {
            ref.updateEffectiveReadSetting(
              effective,
              (current) => current.copyWith(
                doubleTapOpenMenu: value,
                doubleTapZoom: value ? false : current.doubleTapZoom,
              ),
            );
          },
        ),
      ],
    );
  }
}

class _VolumeKeyPageTurnSection extends ConsumerWidget {
  const _VolumeKeyPageTurnSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final effective = ref.watchTargetReadSetting();

    return _SettingsSection(
      title: t.reader.volumeKeyPageTurn,
      children: [
        _SettingsSwitchTile(
          title: t.reader.enableVolumeKeyPageTurn,
          subtitle: t.reader.volumeKeyPageTurnSubtitle,
          value: effective.volumeKeyPageTurn,
          onChanged: (value) {
            ref.updateEffectiveReadSetting(
              effective,
              (current) => current.copyWith(volumeKeyPageTurn: value),
            );
          },
        ),
        if (effective.volumeKeyPageTurn)
          _SettingsSliderCard(
            title: t.reader.webtoonScrollDistance,
            value: effective.volumeKeyPageTurnDistancePercent.clamp(10, 100),
            min: 10,
            max: 100,
            divisions: 90,
            suffix: t.reader.screenHeightPercent,
            onChanged: (value) {
              final percent = value.clamp(10, 100);
              ref.updateEffectiveReadSetting(
                effective,
                (current) =>
                    current.copyWith(volumeKeyPageTurnDistancePercent: percent),
              );
            },
          ),
      ],
    );
  }
}
