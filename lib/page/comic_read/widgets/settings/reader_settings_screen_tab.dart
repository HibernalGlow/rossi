part of 'reader_settings_sheet.dart';

class _BottomProgressBarSection extends StatelessWidget {
  const _BottomProgressBarSection();

  @override
  Widget build(BuildContext context) {
    final readSetting = context.watchTargetReadSetting();

    return SettingsSection(
      title: t.reader.bottomProgressBar,
      icon: AppGlyphs.linearScale,
      children: [
        SettingsCardGroup(
          children: [
            SettingsToggleGroup(
              options: [
                SettingsToggleOption(
                  title: t.reader.bottomProgressBar,
                  description: t.reader.bottomProgressBarSubtitle,
                  icon: AppGlyphs.linearScale,
                  selected: readSetting.showBottomProgressBar,
                  onChanged: (value) {
                    context.updateEffectiveReadSetting(
                      readSetting,
                      (current) =>
                          current.copyWith(showBottomProgressBar: value),
                    );
                  },
                ),
                if (readSetting.showBottomProgressBar)
                  SettingsToggleOption(
                    title: t.reader.bottomProgressBarGlow,
                    description: t.reader.bottomProgressBarGlowSubtitle,
                    icon: AppGlyphs.sparkle,
                    selected: readSetting.bottomProgressBarGlow,
                    onChanged: (value) {
                      context.updateEffectiveReadSetting(
                        readSetting,
                        (current) =>
                            current.copyWith(bottomProgressBarGlow: value),
                      );
                    },
                  ),
              ],
            ),
          ],
        ),
      ],
    );
  }
}

class _ReaderChromeSection extends StatelessWidget {
  const _ReaderChromeSection();

  @override
  Widget build(BuildContext context) {
    final readSetting = context.watchTargetReadSetting();

    return SettingsSection(
      title: t.reader.chromeSection,
      icon: AppGlyphs.cropSquare,
      children: [
        SettingsCardGroup(
          children: [
            SettingsToggleGroup(
              options: [
                SettingsToggleOption(
                  title: t.reader.thumbnailStrip,
                  description: t.reader.thumbnailStripSubtitle,
                  icon: AppGlyphs.photos,
                  selected: readSetting.showThumbnailStrip,
                  onChanged: (value) {
                    context.updateEffectiveReadSetting(
                      readSetting,
                      (current) => current.copyWith(showThumbnailStrip: value),
                    );
                  },
                ),
                if (readSetting.showThumbnailStrip)
                  SettingsToggleOption(
                    title: t.reader.thumbnailStripOriginalAspectRatio,
                    description:
                        t.reader.thumbnailStripOriginalAspectRatioSubtitle,
                    icon: AppGlyphs.aspectRatio,
                    selected: readSetting.thumbnailStripOriginalAspectRatio,
                    onChanged: (value) {
                      context.updateEffectiveReadSetting(
                        readSetting,
                        (current) => current.copyWith(
                          thumbnailStripOriginalAspectRatio: value,
                        ),
                      );
                    },
                  ),
                SettingsToggleOption(
                  title: t.reader.transparentTopBar,
                  description: t.reader.transparentTopBarSubtitle,
                  icon: AppGlyphs.blur,
                  selected: readSetting.transparentTopBar,
                  onChanged: (value) {
                    context.updateEffectiveReadSetting(
                      readSetting,
                      (current) => current.copyWith(transparentTopBar: value),
                    );
                  },
                ),
                SettingsToggleOption(
                  title: t.reader.sidePadding,
                  description: t.reader.sidePaddingSubtitle,
                  icon: AppGlyphs.resize,
                  selected: readSetting.sidePaddingEnabled,
                  onChanged: (value) {
                    context.updateEffectiveReadSetting(
                      readSetting,
                      (current) => current.copyWith(sidePaddingEnabled: value),
                    );
                  },
                ),
              ],
            ),
            SettingsAnimatedCollapse(
              isExpanded: readSetting.transparentTopBar,
              showDivider: false,
              child: SettingsSliderCard(
                title: t.reader.transparentTopBarOpacity,
                icon: AppGlyphs.blur,
                value: clampReaderTopBarOpacityPercent(
                  readSetting.topBarScrimOpacityPercent,
                ),
                min: ReaderTopBarStyleLimits.minOpacityPercent,
                max: ReaderTopBarStyleLimits.maxOpacityPercent,
                divisions: 100,
                suffix: t.reader.percent,
                onChanged: (value) {
                  final percent = clampReaderTopBarOpacityPercent(value);
                  context.updateEffectiveReadSetting(
                    readSetting,
                    (current) =>
                        current.copyWith(topBarScrimOpacityPercent: percent),
                  );
                },
              ),
            ),
            SettingsAnimatedCollapse(
              isExpanded: readSetting.sidePaddingEnabled,
              showDivider: false,
              child: SettingsSliderCard(
                title: t.reader.sidePaddingPercent,
                icon: AppGlyphs.resize,
                value: readSetting.sidePaddingPercent.clamp(0, 30),
                min: 0,
                max: 30,
                divisions: 30,
                suffix: t.reader.percent,
                onChanged: (value) {
                  final percent = value.clamp(0, 30);
                  context.updateEffectiveReadSetting(
                    readSetting,
                    (current) => current.copyWith(sidePaddingPercent: percent),
                  );
                },
              ),
            ),
          ],
        ),
      ],
    );
  }
}
