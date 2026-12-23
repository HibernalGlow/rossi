part of 'reader_settings_sheet.dart';

/// 阅读设置 sheet 内通用的“读目标值 + 按目标写”。
/// 读：[watchTargetReadSetting]——本漫 tab 读有效值（patch 已合并），其余只读全局。
/// 写：按当前编辑目标路由——改全局走 `GlobalSettingCubit`，
/// 改本漫走 `ComicReadPreferenceCubit.updateField`，只写变化的 key。
/// 需要震动反馈由调用方自己加；需要跳页（如切阅读模式）也由调用方自己调。
///
/// 写目标只看 [_PerComicScope]：外层恒包 `perComic: false`，
/// 第四个“本漫”tab 内层包 `perComic: true`，里面所有控件读写全钉本漫。
/// 加新设置项只写一遍 Section，第四 tab 复用同一个，不写第二遍。
extension EffectiveReadSettingX on BuildContext {
  /// 当前编辑目标是不是本漫：只看最近的 [_PerComicScope]，不回退读 cubit。
  ///
  /// 旧漫画的绑定状态漏不进全局页——全局入口与前三个 tab 恒为 false。
  bool get isEditingPerComic => _PerComicScope.maybeOf(this)?.perComic ?? false;

  /// 当前编辑目标的值：本漫 tab 读有效值，其余只读全局。
  ///
  /// 设置 UI 一律读这个，保证“显示什么就改什么”；渲染层继续用
  /// [ComicReadPreferenceContextX.watchEffectiveReadSetting]。
  ReadSettingState watchTargetReadSetting() {
    if (isEditingPerComic) return watchEffectiveReadSetting();
    return watch<GlobalSettingCubit>().state.readSetting;
  }

  /// 按编辑目标写入：本漫→patch（只含变化 key），全局→全局设置。
  Future<Set<String>> updateEffectiveReadSetting(
    ReadSettingState effective,
    ReadSettingState Function(ReadSettingState current) fn,
  ) {
    if (isEditingPerComic) {
      return read<ComicReadPreferenceCubit>().updateField(effective, fn);
    }
    read<GlobalSettingCubit>().updateReadSetting(fn);
    return Future.value(const <String>{});
  }
}

/// 钉死子树写目标：`perComic: true` 包住本漫 tab，里面全写本漫。
class _PerComicScope extends InheritedWidget {
  final bool perComic;

  const _PerComicScope({required this.perComic, required super.child});

  static _PerComicScope? maybeOf(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<_PerComicScope>();
  }

  @override
  bool updateShouldNotify(_PerComicScope oldWidget) {
    return perComic != oldWidget.perComic;
  }
}

/// 上游 Section 的呈现适配；业务回调与本漫写入路由仍来自原调用方。
class _SettingsSection extends StatelessWidget {
  final String title;
  final List<Widget> children;
  final Widget? trailing;

  const _SettingsSection({
    required this.title,
    required this.children,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final content = <Widget>[];
    for (var i = 0; i < children.length;) {
      final child = children[i];
      if (child is _SettingsSwitchTile) {
        final toggles = <_SettingsSwitchTile>[];
        while (i < children.length && children[i] is _SettingsSwitchTile) {
          toggles.add(children[i++] as _SettingsSwitchTile);
        }
        content.add(
          toggles.length == 1 ? toggles.single : _settingsToggleGroup(toggles),
        );
      } else if (child is _SettingsSliderCard) {
        final sliders = <_SettingsSliderCard>[];
        while (i < children.length && children[i] is _SettingsSliderCard) {
          sliders.add(children[i++] as _SettingsSliderCard);
        }
        if (sliders.length == 1) {
          content.add(sliders.single);
        } else {
          content.add(_SettingsSliderGrid(sliders: sliders));
        }
      } else {
        i++;
        final bool isChoiceRow =
            (child is Wrap &&
                child.children.isNotEmpty &&
                child.children.every((w) => w is _SettingsChoiceChip)) ||
            (child is _SettingsChipRow &&
                child.children.isNotEmpty &&
                child.children.every((w) => w is _SettingsChoiceChip));
        final List<_SettingsChoiceChip>? choices = switch (child) {
          Wrap(:final children) when isChoiceRow =>
            children.cast<_SettingsChoiceChip>(),
          _SettingsChipRow(:final children) when isChoiceRow =>
            children.cast<_SettingsChoiceChip>(),
          _ => null,
        };
        content.add(
          choices != null
              ? Padding(
                  padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
                  child: _SettingsChoiceGroup(choices: choices),
                )
              : child is _SettingsDropdownTile
              ? child
              : Padding(
                  padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
                  child: child,
                ),
        );
      }
    }
    return SettingsSection(
      title: title,
      icon: _settingsGlyph(title),
      trailing: trailing,
      children: [SettingsCardGroup(children: content)],
    );
  }
}

class _SettingsChoiceChip extends StatelessWidget {
  final String title;
  final bool selected;
  final VoidCallback onTap;
  final Glyph? icon;

  const _SettingsChoiceChip({
    required this.title,
    required this.selected,
    required this.onTap,
    this.icon,
  });

  @override
  Widget build(BuildContext context) =>
      SettingsChoiceChip(title: title, selected: selected, onTap: onTap);
}

/// 互斥选项统一使用 Venire [ConnectedButtonGroup.singleSelect] 单行横向连接按钮组，
/// 消除移动端窄屏下被迫竖向堆叠 3~4 行造成的高度浪费。
class _SettingsChoiceGroup extends StatelessWidget {
  const _SettingsChoiceGroup({required this.choices});
  final List<_SettingsChoiceChip> choices;

  @override
  Widget build(BuildContext context) {
    final selectedIndex = choices.indexWhere((choice) => choice.selected);
    final compact = choices.length >= 4;
    return ConnectedButtonGroup.singleSelect<int>(
      equalWidth: true,
      size: ConnectedButtonSize.xs,
      height: 36,
      style: ConnectedButtonStyle.tonal,
      spacing: 2,
      collapseLabelsOnOverflow: false,
      selected: selectedIndex >= 0 ? selectedIndex : null,
      options: [
        for (var i = 0; i < choices.length; i++)
          ConnectedButtonOption<int>(
            value: i,
            icon: compact
                ? null
                : GlyphIcon(
                    choices[i].icon ?? _settingsGlyph(choices[i].title),
                    size: 15,
                  ),
            label: Text(
              choices[i].title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            tooltip: choices[i].title,
          ),
      ],
      onChanged: (index) {
        HapticFeedback.selectionClick();
        choices[index].onTap();
      },
    );
  }
}

/// 连续多个数值滑块在宽屏自动两列并排，窄屏自然堆叠，消除垂直浪费。
class _SettingsSliderGrid extends StatelessWidget {
  const _SettingsSliderGrid({required this.sliders});
  final List<_SettingsSliderCard> sliders;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 440) {
          return Column(mainAxisSize: MainAxisSize.min, children: sliders);
        }
        final rows = <Widget>[];
        for (var i = 0; i < sliders.length; i += 2) {
          if (i + 1 < sliders.length) {
            rows.add(
              Row(
                children: [
                  Expanded(child: sliders[i]),
                  Expanded(child: sliders[i + 1]),
                ],
              ),
            );
          } else {
            rows.add(sliders[i]);
          }
        }
        return Column(mainAxisSize: MainAxisSize.min, children: rows);
      },
    );
  }
}

Glyph _settingsGlyph(String title) {
  final icons = <String, Glyph>{
    t.reader.readingMode: AppGlyphs.openBook,
    t.reader.webtoon: AppGlyphs.layoutList,
    t.reader.singlePageLtr: AppGlyphs.chevronForward,
    t.reader.singlePageRtl: AppGlyphs.chevronBack,
    t.reader.doublePage: AppGlyphs.columnsTwo,
    t.reader.doublePageSeamless: AppGlyphs.link,
    t.reader.doublePageLeadingBlank: AppGlyphs.add,
    t.reader.readingDirectionToggleSetting: AppGlyphs.sync,
    t.reader.swipePreview: AppGlyphs.photos,
    t.reader.readWhileDownloading: AppGlyphs.downloading,
    t.reader.themeMode: AppGlyphs.themeAuto,
    t.common.lightMode: AppGlyphs.sun,
    t.common.darkMode: AppGlyphs.moon,
    t.common.followSystem: AppGlyphs.brightnessAuto,
    t.reader.pageNumber: AppGlyphs.article,
    t.reader.networkStatus: AppGlyphs.networkCheck,
    t.reader.battery: AppGlyphs.battery6,
    t.reader.time: AppGlyphs.clock,
    t.reader.infoDisplay: AppGlyphs.info,
    t.reader.infoBarPosition: AppGlyphs.gridPlus,
    t.reader.infoBarStyle: AppGlyphs.wand,
    t.reader.verticalPositionTop: AppGlyphs.vAlignTop,
    t.reader.verticalPositionBottom: AppGlyphs.vAlignBottom,
    t.reader.horizontalPositionLeft: AppGlyphs.alignLeft,
    t.reader.horizontalPositionCenter: AppGlyphs.alignCenter,
    t.reader.horizontalPositionRight: AppGlyphs.alignRight,
    t.reader.edgePadding: AppGlyphs.resize,
    t.reader.backgroundOpacity: AppGlyphs.blur,
    t.reader.fontSize: AppGlyphs.textSize,
    t.reader.bottomProgressBar: AppGlyphs.linearScale,
    t.reader.bottomProgressBarGlow: AppGlyphs.sparkle,
    t.reader.chromeSection: AppGlyphs.cropSquare,
    t.reader.thumbnailStrip: AppGlyphs.photos,
    t.reader.transparentTopBar: AppGlyphs.blur,
    t.reader.pageMode: AppGlyphs.touch,
    t.reader.fullscreen: AppGlyphs.fullscreen,
    t.reader.leftHandMode: AppGlyphs.hand,
    t.reader.rightHandMode: AppGlyphs.hand,
    t.reader.doubleTapAction: AppGlyphs.touch,
    t.reader.doubleTapZoom: AppGlyphs.zoomIn,
    t.reader.doubleTapOpenMenu: AppGlyphs.menu,
    t.common.off: AppGlyphs.close,
    t.reader.webtoonTapPageTurn: AppGlyphs.touch,
    t.reader.volumeKeyPageTurn: AppGlyphs.volumeDown,
    t.reader.imageDecodeMode: AppGlyphs.photos,
    t.reader.imageDecodeSmart: AppGlyphs.sparkle,
    t.reader.imageDecodeScreen: AppGlyphs.cropSquare,
    t.reader.imageDecodeOriginal: AppGlyphs.photos,
    t.reader.preload: AppGlyphs.cloudDownload,
    t.reader.autoRead: AppGlyphs.playCircle,
    t.reader.background: AppGlyphs.palette,
    t.reader.readingExperience: AppGlyphs.sparkle,
    t.reader.disableAnimation: AppGlyphs.motion,
    t.reader.readFilter: AppGlyphs.eye,
    t.reader.einkOptimization: AppGlyphs.contrast,
    t.reader.sidePadding: AppGlyphs.resize,
  };
  return icons[title] ?? inferSettingsGlyph(title);
}

class _SettingsSwitchTile extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _SettingsSwitchTile({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) => SettingsSwitchTile(
    title: title,
    subtitle: subtitle,
    value: value,
    onChanged: onChanged,
  );
}

class _SettingsDropdownTile extends StatelessWidget {
  final String title;
  final String subtitle;
  final int value;
  final List<int> values;
  final ValueChanged<int> onChanged;

  const _SettingsDropdownTile({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.values,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) => SettingsDropdownTile<int>(
    title: title,
    subtitle: subtitle,
    value: value,
    values: values,
    onChanged: onChanged,
  );
}

class _SettingsSliderCard extends StatelessWidget {
  final String title;
  final int value;
  final int min;
  final int max;
  final int divisions;
  final String suffix;
  final ValueChanged<int> onChanged;

  const _SettingsSliderCard({
    required this.title,
    required this.value,
    required this.min,
    required this.max,
    required this.divisions,
    required this.suffix,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) => SettingsSliderCard(
    title: title,
    value: value,
    min: min,
    max: max,
    divisions: divisions,
    suffix: suffix,
    onChanged: onChanged,
  );
}

class _SettingsNoticeCard extends StatelessWidget {
  final String text;
  final CalmTone tone;

  const _SettingsNoticeCard({required this.text, this.tone = CalmTone.info});

  @override
  Widget build(BuildContext context) {
    if (tone == CalmTone.info) {
      return SettingsNoticeCard(text: text);
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 4, 0, 8),
      child: CalmStatusBanner(title: text, tone: tone),
    );
  }
}

class _SettingsChipRow extends StatelessWidget {
  final List<Widget> children;

  const _SettingsChipRow(this.children);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 11),
      child: Wrap(spacing: 8, runSpacing: 8, children: children),
    );
  }
}

Widget _settingsToggleGroup(List<_SettingsSwitchTile> toggles) =>
    SettingsToggleGroup(
      options: [
        for (final toggle in toggles)
          SettingsToggleOption(
            title: toggle.title,
            description: toggle.subtitle,
            icon: _settingsGlyph(toggle.title),
            selected: toggle.value,
            onChanged: toggle.onChanged,
          ),
      ],
    );
