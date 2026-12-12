part of 'reader_settings_sheet.dart';

class _ReaderSettingsInfoTab extends StatelessWidget {
  const _ReaderSettingsInfoTab();

  @override
  Widget build(BuildContext context) {
    final isCompact = MediaQuery.sizeOf(context).width < 600;
    final effective = context.watchTargetReadSetting();
    final spacing = isCompact ? 12.0 : 16.0;
    final placementSummary =
        '${effective.pageInfoVerticalPosition == ReaderInfoVerticalPosition.top ? t.reader.verticalPositionTop : t.reader.verticalPositionBottom} · '
        '${switch (effective.pageInfoHorizontalPosition) {
          ReaderInfoHorizontalPosition.left => t.reader.horizontalPositionLeft,
          ReaderInfoHorizontalPosition.center => t.reader.horizontalPositionCenter,
          ReaderInfoHorizontalPosition.right => t.reader.horizontalPositionRight,
        }}';

    return _SettingsTabContent(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const ReaderToolbarCustomizationSection(),
          SizedBox(height: spacing),
          const CurrentPageImageInfoSection(),
          SizedBox(height: spacing),
          const _PageInfoVisibilitySection(),
          SizedBox(height: spacing),
          if (isCompact)
            SettingsFoldout(
              title: t.reader.infoBarPosition,
              icon: AppGlyphs.gridPlus,
              summary: placementSummary,
              child: const _PageInfoPlacementSection(),
            )
          else
            const _PageInfoPlacementSection(),
          SizedBox(height: spacing),
          if (isCompact)
            SettingsFoldout(
              title: t.reader.infoBarStyle,
              icon: AppGlyphs.wand,
              summary:
                  '透明 ${effective.pageInfoOpacityPercent}% · ${effective.pageInfoFontSize}px',
              child: const _PageInfoAppearanceSection(),
            )
          else
            const _PageInfoAppearanceSection(),
          SizedBox(height: spacing),
          if (isCompact)
            SettingsFoldout(
              title: t.reader.bottomProgressBar,
              icon: AppGlyphs.sliders,
              child: const _BottomProgressBarSection(),
            )
          else
            const _BottomProgressBarSection(),
          SizedBox(height: spacing),
          const _ReaderChromeSection(),
        ],
      ),
    );
  }
}

class _PageInfoVisibilitySection extends StatelessWidget {
  const _PageInfoVisibilitySection();

  @override
  Widget build(BuildContext context) {
    final effective = context.watchTargetReadSetting();
    final allHidden =
        !effective.pageInfoShowPage &&
        !effective.pageInfoShowNetwork &&
        !effective.pageInfoShowBattery &&
        !effective.pageInfoShowTime;

    return _SettingsSection(
      title: t.reader.infoDisplay,
      children: [
        _SettingsSwitchTile(
          title: t.reader.pageNumber,
          subtitle: t.reader.pageNumberSubtitle,
          value: effective.pageInfoShowPage,
          onChanged: (value) {
            context.updateEffectiveReadSetting(
              effective,
              (current) => current.copyWith(pageInfoShowPage: value),
            );
          },
        ),
        _SettingsSwitchTile(
          title: t.reader.networkStatus,
          subtitle: t.reader.networkStatusSubtitle,
          value: effective.pageInfoShowNetwork,
          onChanged: (value) {
            context.updateEffectiveReadSetting(
              effective,
              (current) => current.copyWith(pageInfoShowNetwork: value),
            );
          },
        ),
        _SettingsSwitchTile(
          title: t.reader.battery,
          subtitle: t.reader.batterySubtitle,
          value: effective.pageInfoShowBattery,
          onChanged: (value) {
            context.updateEffectiveReadSetting(
              effective,
              (current) => current.copyWith(pageInfoShowBattery: value),
            );
          },
        ),
        _SettingsSwitchTile(
          title: t.reader.time,
          subtitle: t.reader.timeSubtitle,
          value: effective.pageInfoShowTime,
          onChanged: (value) {
            context.updateEffectiveReadSetting(
              effective,
              (current) => current.copyWith(pageInfoShowTime: value),
            );
          },
        ),
        if (allHidden)
          _SettingsNoticeCard(
            text: t.reader.allHiddenNotice,
            tone: CalmTone.warning,
          ),
      ],
    );
  }
}

class _PageInfoPlacementSection extends StatelessWidget {
  const _PageInfoPlacementSection();

  @override
  Widget build(BuildContext context) {
    final effective = context.watchTargetReadSetting();
    final isHorizontalCenter =
        effective.pageInfoHorizontalPosition ==
        ReaderInfoHorizontalPosition.center;

    return _SettingsSection(
      title: t.reader.infoBarPosition,
      children: [
        _SettingsChipRow([
          _SettingsChoiceChip(
            title: t.reader.verticalPositionTop,
            selected:
                effective.pageInfoVerticalPosition ==
                ReaderInfoVerticalPosition.top,
            onTap: () {
              context.updateEffectiveReadSetting(
                effective,
                (current) => current.copyWith(
                  pageInfoVerticalPosition: ReaderInfoVerticalPosition.top,
                ),
              );
            },
          ),
          _SettingsChoiceChip(
            title: t.reader.verticalPositionBottom,
            selected:
                effective.pageInfoVerticalPosition ==
                ReaderInfoVerticalPosition.bottom,
            onTap: () {
              context.updateEffectiveReadSetting(
                effective,
                (current) => current.copyWith(
                  pageInfoVerticalPosition: ReaderInfoVerticalPosition.bottom,
                ),
              );
            },
          ),
        ]),
        if (effective.pageInfoVerticalPosition ==
            ReaderInfoVerticalPosition.top)
          _SettingsSwitchTile(
            title: t.reader.showInStatusBar,
            subtitle: t.reader.showInStatusBarSubtitle,
            value: effective.pageInfoTopInStatusBar,
            onChanged: (value) {
              logger.d('pageInfoTopInStatusBar: $value');
              context.updateEffectiveReadSetting(
                effective,
                (current) => current.copyWith(pageInfoTopInStatusBar: value),
              );
            },
          ),
        _SettingsChipRow([
          _SettingsChoiceChip(
            title: t.reader.horizontalPositionLeft,
            selected:
                effective.pageInfoHorizontalPosition ==
                ReaderInfoHorizontalPosition.left,
            onTap: () {
              context.updateEffectiveReadSetting(
                effective,
                (current) => current.copyWith(
                  pageInfoHorizontalPosition: ReaderInfoHorizontalPosition.left,
                ),
              );
            },
          ),
          _SettingsChoiceChip(
            title: t.reader.horizontalPositionCenter,
            selected:
                effective.pageInfoHorizontalPosition ==
                ReaderInfoHorizontalPosition.center,
            onTap: () {
              context.updateEffectiveReadSetting(
                effective,
                (current) => current.copyWith(
                  pageInfoHorizontalPosition:
                      ReaderInfoHorizontalPosition.center,
                ),
              );
            },
          ),
          _SettingsChoiceChip(
            title: t.reader.horizontalPositionRight,
            selected:
                effective.pageInfoHorizontalPosition ==
                ReaderInfoHorizontalPosition.right,
            onTap: () {
              context.updateEffectiveReadSetting(
                effective,
                (current) => current.copyWith(
                  pageInfoHorizontalPosition:
                      ReaderInfoHorizontalPosition.right,
                ),
              );
            },
          ),
        ]),
        _SettingsSliderCard(
          title: t.reader.edgePadding,
          value: effective.pageInfoEdgePadding.clamp(0, 48),
          min: 0,
          max: 48,
          divisions: 48,
          suffix: t.reader.pixels,
          enabled: !isHorizontalCenter,
          onChanged: (value) {
            context.updateEffectiveReadSetting(
              effective,
              (current) => current.copyWith(pageInfoEdgePadding: value),
            );
          },
        ),
        if (isHorizontalCenter)
          _SettingsNoticeCard(text: t.reader.edgePaddingDisabled),
      ],
    );
  }
}

class _PageInfoAppearanceSection extends StatelessWidget {
  const _PageInfoAppearanceSection();

  @override
  Widget build(BuildContext context) {
    final effective = context.watchTargetReadSetting();

    return _SettingsSection(
      title: t.reader.infoBarStyle,
      children: [
        _SettingsSliderCard(
          title: t.reader.backgroundOpacity,
          value: effective.pageInfoOpacityPercent.clamp(20, 100),
          min: 20,
          max: 100,
          divisions: 80,
          suffix: t.reader.percent,
          onChanged: (value) {
            context.updateEffectiveReadSetting(
              effective,
              (current) => current.copyWith(pageInfoOpacityPercent: value),
            );
          },
        ),
        _SettingsSliderCard(
          title: t.reader.fontSize,
          value: effective.pageInfoFontSize.clamp(10, 20),
          min: 10,
          max: 20,
          divisions: 10,
          suffix: t.reader.pixels,
          onChanged: (value) {
            context.updateEffectiveReadSetting(
              effective,
              (current) => current.copyWith(pageInfoFontSize: value),
            );
          },
        ),
      ],
    );
  }
}
