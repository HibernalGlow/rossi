import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:venire_design_system/venire_design_system.dart'
    show
        VenireMetaphorSegmentedSlider,
        VenireMetaphorStop,
        VenireMetaphorVariant;
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/icons/icons.dart';
import 'package:zephyr/page/comic_read/widgets/settings/reader_settings_primitives.dart';
import 'package:zephyr/page/comic_read/widgets/settings/sections/auto_trim_section.dart';
import 'package:zephyr/widgets/expressive/expressive_blob.dart';
import 'package:zephyr/widgets/expressive/expressive_shape.dart';
import 'package:zephyr/workspace/widgets/cards/expressive_widgets.dart';

/// 滤镜 / 墨水屏 / 禁用动画：三颗都会让画面和原图不一样。
///
/// 读写都走 `GlobalSettingCubit.state.readSetting`，与阅读设置面板那一排是
/// **同一个 cubit 的同一份状态**，所以两边不需要任何同步。
class ImageTuningSection extends StatelessWidget {
  const ImageTuningSection({super.key});

  @override
  Widget build(BuildContext context) {
    final globalSettingCubit = context.read<GlobalSettingCubit>();
    final readSetting = context.watch<GlobalSettingCubit>().state.readSetting;

    return SettingsSection(
      title: t.reader.tuningSection,
      icon: AppGlyphs.wand,
      children: [
        const AutoTrimSection(),
        SettingsCardGroup(
          seed: expressiveBlobSeed('image_tuning_switches_group'),
          children: [
            SettingsSwitchTile(
              title: t.reader.disableAnimation,
              subtitle: t.reader.disableAnimationSubtitle,
              icon: AppGlyphs.motion,
              badgeShape: ExpressiveButtonShape.softBurst,
              badgeTone: ExpressiveTone.tertiary,
              value: readSetting.noAnimation,
              onChanged: (value) {
                globalSettingCubit.updateReadSetting(
                  (current) => current.copyWith(noAnimation: value),
                );
              },
            ),
            SettingsSwitchTile(
              title: t.reader.readFilter,
              subtitle: t.reader.readFilterSubtitle,
              icon: AppGlyphs.moon,
              badgeShape: ExpressiveButtonShape.clover4Leaf,
              badgeTone: ExpressiveTone.primary,
              value: readSetting.readFilterEnabled,
              onChanged: (value) {
                globalSettingCubit.updateReadSetting(
                  (current) => current.copyWith(readFilterEnabled: value),
                );
              },
            ),
            SettingsAnimatedCollapse(
              isExpanded: readSetting.readFilterEnabled,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: VenireMetaphorSegmentedSlider<int, int>(
                  title: t.reader.filterIntensity,
                  variant: VenireMetaphorVariant.dotMatrixDensity,
                  selectedValue: _closestIntStop(
                    readSetting.readFilterOpacityPercent,
                    const [0, 15, 30, 45, 60, 80],
                  ),
                  stops: const [
                    VenireMetaphorStop(value: 0, label: '0%', headline: '0', subtitle: '%'),
                    VenireMetaphorStop(value: 15, label: '15%', headline: '15', subtitle: '%'),
                    VenireMetaphorStop(value: 30, label: '30%', headline: '30', subtitle: '%'),
                    VenireMetaphorStop(value: 45, label: '45%', headline: '45', subtitle: '%'),
                    VenireMetaphorStop(value: 60, label: '60%', headline: '60', subtitle: '%'),
                    VenireMetaphorStop(value: 80, label: '80%', headline: '80', subtitle: '%'),
                  ],
                  onChanged: (percent) {
                    globalSettingCubit.updateReadSetting(
                      (current) =>
                          current.copyWith(readFilterOpacityPercent: percent),
                    );
                  },
                ),
              ),
            ),
            SettingsSwitchTile(
              title: t.reader.einkOptimization,
              subtitle: t.reader.einkOptimizationSubtitle,
              icon: AppGlyphs.contrast,
              badgeShape: ExpressiveButtonShape.puffyDiamond,
              badgeTone: ExpressiveTone.secondary,
              value: readSetting.einkOptimization,
              onChanged: (value) {
                globalSettingCubit.updateReadSetting(
                  (current) => current.copyWith(einkOptimization: value),
                );
              },
            ),
            SettingsAnimatedCollapse(
              isExpanded: readSetting.einkOptimization,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: VenireMetaphorSegmentedSlider<int, int>(
                  title: t.reader.einkDelay,
                  variant: VenireMetaphorVariant.morphTrail,
                  selectedValue: _closestIntStop(
                    readSetting.einkDelayMs,
                    const [50, 100, 150, 200, 300, 500],
                  ),
                  stops: const [
                    VenireMetaphorStop(value: 50, label: '50ms', headline: '50', subtitle: 'ms'),
                    VenireMetaphorStop(value: 100, label: '100ms', headline: '100', subtitle: 'ms'),
                    VenireMetaphorStop(value: 150, label: '150ms', headline: '150', subtitle: 'ms'),
                    VenireMetaphorStop(value: 200, label: '200ms', headline: '200', subtitle: 'ms'),
                    VenireMetaphorStop(value: 300, label: '300ms', headline: '300', subtitle: 'ms'),
                    VenireMetaphorStop(value: 500, label: '500ms', headline: '500', subtitle: 'ms'),
                  ],
                  onChanged: (delayMs) {
                    globalSettingCubit.updateReadSetting(
                      (current) => current.copyWith(einkDelayMs: delayMs),
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

int _closestIntStop(int value, List<int> stops) {
  return stops.reduce(
    (a, b) => (a - value).abs() <= (b - value).abs() ? a : b,
  );
}
