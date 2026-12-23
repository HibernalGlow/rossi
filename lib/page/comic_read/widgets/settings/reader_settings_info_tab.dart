part of 'reader_settings_sheet.dart';

class _ReaderSettingsInfoTab extends StatelessWidget {
  const _ReaderSettingsInfoTab();

  @override
  Widget build(BuildContext context) {
    final isCompact = MediaQuery.sizeOf(context).width < 600;
    final effective = context.watchTargetReadSetting();
    final spacing = isCompact ? 10.0 : 12.0;

    return _SettingsTabContent(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _ReaderHudLivePreview(setting: effective),
          SizedBox(height: spacing),
          const VenireCompactBentoRow(
            breakpoint: 580,
            spacing: 10,
            left: _PageInfoVisibilitySection(),
            right: _PageInfoAppearanceSection(),
          ),
          SizedBox(height: spacing),
          const _PageInfoPlacementSection(),
          SizedBox(height: spacing),
          const VenireCompactBentoRow(
            breakpoint: 580,
            spacing: 10,
            left: _BottomProgressBarSection(),
            right: _ReaderChromeSection(),
          ),
          SizedBox(height: spacing),
          const ReaderToolbarCustomizationSection(),
          SizedBox(height: spacing),
          const CurrentPageImageInfoSection(),
        ],
      ),
    );
  }
}

/// 阅读器界面实时预览舞台（对标 Ptilo `VenirePreviewStage`）：
/// 同步映射顶栏透明度、侧边留白、信息条位置/边距/透明度/字号/字段、底部进度条与荧光、缩略图栏。
class _ReaderHudLivePreview extends StatelessWidget {
  const _ReaderHudLivePreview({required this.setting});

  final ReadSettingState setting;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final infoParts = <String>[
      if (setting.pageInfoShowPage) '14 / 32',
      if (setting.pageInfoShowNetwork) 'Wi-Fi',
      if (setting.pageInfoShowBattery) '86%',
      if (setting.pageInfoShowTime) '21:10',
    ];
    final infoText = infoParts.join(' · ');
    final infoAlpha = (setting.pageInfoOpacityPercent.clamp(20, 100) / 100.0);
    final infoFontSize = (setting.pageInfoFontSize.clamp(10, 20) * 0.72).clamp(
      8.0,
      14.0,
    );
    final isTop =
        setting.pageInfoVerticalPosition == ReaderInfoVerticalPosition.top;
    final hPos = setting.pageInfoHorizontalPosition;
    final hPad = hPos == ReaderInfoHorizontalPosition.center
        ? 0.0
        : (setting.pageInfoEdgePadding.clamp(0, 48) * 0.45).clamp(2.0, 22.0);
    final infoAlignment = switch ((isTop, hPos)) {
      (true, ReaderInfoHorizontalPosition.left) => Alignment.topLeft,
      (true, ReaderInfoHorizontalPosition.center) => Alignment.topCenter,
      (true, ReaderInfoHorizontalPosition.right) => Alignment.topRight,
      (false, ReaderInfoHorizontalPosition.left) => Alignment.bottomLeft,
      (false, ReaderInfoHorizontalPosition.center) => Alignment.bottomCenter,
      (false, ReaderInfoHorizontalPosition.right) => Alignment.bottomRight,
    };
    final sidePadFraction = setting.sidePaddingEnabled
        ? (setting.sidePaddingPercent.clamp(0, 30) / 100.0)
        : 0.0;
    final topBarAlpha = setting.transparentTopBar
        ? (clampReaderTopBarOpacityPercent(setting.topBarScrimOpacityPercent) /
                  100.0)
              .clamp(0.08, 0.95)
        : 0.88;

    return VenirePreviewStage(
      key: const ValueKey('reader_hud_live_preview'),
      title: t.reader.tabScreen,
      subtitle:
          '${isTop ? t.reader.verticalPositionTop : t.reader.verticalPositionBottom} · '
          '${switch (hPos) {
            ReaderInfoHorizontalPosition.left => t.reader.horizontalPositionLeft,
            ReaderInfoHorizontalPosition.center => t.reader.horizontalPositionCenter,
            ReaderInfoHorizontalPosition.right => t.reader.horizontalPositionRight,
          }} · '
          '${setting.pageInfoOpacityPercent}% · ${setting.pageInfoFontSize}px',
      icon: Icons.visibility_rounded,
      stageMinHeight: 96,
      showTestHint: false,
      stage: LayoutBuilder(
        builder: (context, constraints) {
          final stageW = constraints.maxWidth;
          final sidePx = (stageW * sidePadFraction * 0.5).clamp(
            0.0,
            stageW * 0.22,
          );
          return Container(
            height: 96,
            decoration: BoxDecoration(
              color: const Color(0xFF101216),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: scheme.outlineVariant.withValues(alpha: 0.35),
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: Stack(
              fit: StackFit.expand,
              children: [
                // 模拟漫画画页与侧边留白
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: sidePx),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          scheme.surfaceContainerHighest.withValues(
                            alpha: 0.22,
                          ),
                          scheme.primaryContainer.withValues(alpha: 0.14),
                        ],
                      ),
                    ),
                    child: Center(
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 42,
                            height: 54,
                            decoration: BoxDecoration(
                              color: scheme.onSurface.withValues(alpha: 0.08),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: scheme.onSurface.withValues(alpha: 0.12),
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Container(
                            width: 42,
                            height: 54,
                            decoration: BoxDecoration(
                              color: scheme.onSurface.withValues(alpha: 0.06),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: scheme.onSurface.withValues(alpha: 0.10),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                // 模拟顶栏
                Positioned(
                  left: 0,
                  right: 0,
                  top: 0,
                  child: Container(
                    height: 18,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    color: scheme.surfaceContainerHigh.withValues(
                      alpha: topBarAlpha,
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 28,
                          height: 4,
                          decoration: BoxDecoration(
                            color: scheme.onSurface.withValues(alpha: 0.55),
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                        const Spacer(),
                        Container(
                          width: 10,
                          height: 4,
                          decoration: BoxDecoration(
                            color: scheme.primary.withValues(alpha: 0.72),
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                // 模拟信息条
                if (infoText.isNotEmpty)
                  Align(
                    alignment: infoAlignment,
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        hPos == ReaderInfoHorizontalPosition.left ? hPad : 6,
                        isTop ? (setting.pageInfoTopInStatusBar ? 2 : 22) : 6,
                        hPos == ReaderInfoHorizontalPosition.right ? hPad : 6,
                        !isTop
                            ? (setting.showThumbnailStrip
                                  ? 24
                                  : (setting.showBottomProgressBar ? 10 : 6))
                            : 6,
                      ),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2.5,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: infoAlpha),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.14),
                          ),
                        ),
                        child: Text(
                          infoText,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: tt.labelSmall?.copyWith(
                            fontSize: infoFontSize,
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                            height: 1.1,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ),
                  ),
                // 模拟缩略图栏
                if (setting.showThumbnailStrip)
                  Positioned(
                    left: 8,
                    right: 8,
                    bottom: setting.showBottomProgressBar ? 8 : 4,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        for (var i = 0; i < 6; i++) ...[
                          if (i > 0) const SizedBox(width: 4),
                          Container(
                            width: setting.thumbnailStripOriginalAspectRatio
                                ? (i.isEven ? 10 : 14)
                                : 12,
                            height: 12,
                            decoration: BoxDecoration(
                              color: i == 2
                                  ? scheme.primary.withValues(alpha: 0.85)
                                  : scheme.onSurface.withValues(alpha: 0.18),
                              borderRadius: BorderRadius.circular(3),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                // 模拟底部进度条与荧光
                if (setting.showBottomProgressBar)
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: Container(
                      height: 3.5,
                      color: scheme.onSurface.withValues(alpha: 0.14),
                      alignment: Alignment.centerLeft,
                      child: FractionallySizedBox(
                        widthFactor: 0.44,
                        child: Container(
                          decoration: BoxDecoration(
                            color: scheme.primary,
                            boxShadow: setting.bottomProgressBarGlow
                                ? [
                                    BoxShadow(
                                      color: scheme.primary.withValues(
                                        alpha: 0.78,
                                      ),
                                      blurRadius: 8,
                                      spreadRadius: 1,
                                    ),
                                  ]
                                : null,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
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

    final verticalGroup = _SettingsChoiceGroup(
      choices: [
        _SettingsChoiceChip(
          title: t.reader.verticalPositionTop,
          icon: AppGlyphs.vAlignTop,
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
          icon: AppGlyphs.vAlignBottom,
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
      ],
    );

    final horizontalGroup = _SettingsChoiceGroup(
      choices: [
        _SettingsChoiceChip(
          title: t.reader.horizontalPositionLeft,
          icon: AppGlyphs.alignLeft,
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
          icon: AppGlyphs.alignCenter,
          selected:
              effective.pageInfoHorizontalPosition ==
              ReaderInfoHorizontalPosition.center,
          onTap: () {
            context.updateEffectiveReadSetting(
              effective,
              (current) => current.copyWith(
                pageInfoHorizontalPosition: ReaderInfoHorizontalPosition.center,
              ),
            );
          },
        ),
        _SettingsChoiceChip(
          title: t.reader.horizontalPositionRight,
          icon: AppGlyphs.alignRight,
          selected:
              effective.pageInfoHorizontalPosition ==
              ReaderInfoHorizontalPosition.right,
          onTap: () {
            context.updateEffectiveReadSetting(
              effective,
              (current) => current.copyWith(
                pageInfoHorizontalPosition: ReaderInfoHorizontalPosition.right,
              ),
            );
          },
        ),
      ],
    );

    return SettingsSection(
      title: t.reader.infoBarPosition,
      icon: AppGlyphs.gridPlus,
      children: [
        SettingsCardGroup(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 4),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  if (constraints.maxWidth >= 520) {
                    return Row(
                      children: [
                        Expanded(flex: 2, child: verticalGroup),
                        const SizedBox(width: 8),
                        Expanded(flex: 3, child: horizontalGroup),
                      ],
                    );
                  }
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      verticalGroup,
                      const SizedBox(height: 6),
                      horizontalGroup,
                    ],
                  );
                },
              ),
            ),
            SettingsSliderCard(
              title: t.reader.edgePadding,
              icon: AppGlyphs.resize,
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
            if (effective.pageInfoVerticalPosition ==
                ReaderInfoVerticalPosition.top)
              SettingsToggleGroup(
                options: [
                  SettingsToggleOption(
                    title: t.reader.showInStatusBar,
                    description: t.reader.showInStatusBarSubtitle,
                    icon: AppGlyphs.vAlignTop,
                    selected: effective.pageInfoTopInStatusBar,
                    onChanged: (value) {
                      logger.d('pageInfoTopInStatusBar: $value');
                      context.updateEffectiveReadSetting(
                        effective,
                        (current) =>
                            current.copyWith(pageInfoTopInStatusBar: value),
                      );
                    },
                  ),
                ],
              ),
            if (isHorizontalCenter)
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 0, 10, 8),
                child: Text(
                  t.reader.edgePaddingDisabled,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
          ],
        ),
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
