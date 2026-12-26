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

/// 阅读器非模态侧边快速调参抽屉（搭配 `VenireNonModalSideDrawer` 使用）。
///
/// 无全屏暗色遮罩，调参时左侧漫画正文实时可见：
/// - 护眼滤镜亮度压暗（`readFilterOpacityPercent`）
/// - 阅读留白/画幅缩放（`sidePaddingPercent`）
/// - 自动翻页间隔（`autoScrollPageIntervalMs`）
class RossiReaderQuickTuningDrawer extends StatelessWidget {
  const RossiReaderQuickTuningDrawer({super.key, required this.onClose});

  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final globalSettingCubit = context.read<GlobalSettingCubit>();
    final readSetting = context.watch<GlobalSettingCubit>().state.readSetting;

    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 8, 8),
            child: Row(
              children: [
                GlyphIcon(AppGlyphs.wand, size: 18, color: scheme.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    t.reader.tuningSection,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                  onPressed: onClose,
                  icon: const GlyphIcon(AppGlyphs.close, size: 18),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(14, 4, 14, 18),
              children: [
                VenireMetaphorSegmentedSlider<int, int>(
                  title: t.reader.filterIntensity,
                  variant: VenireMetaphorVariant.dotMatrixDensity,
                  selectedValue: _closestStop(
                    readSetting.readFilterEnabled
                        ? readSetting.readFilterOpacityPercent
                        : 0,
                    const [0, 15, 30, 45, 60, 80],
                  ),
                  stops: const [
                    VenireMetaphorStop(
                      value: 0,
                      label: '0%',
                      headline: '0',
                      subtitle: '%',
                    ),
                    VenireMetaphorStop(
                      value: 15,
                      label: '15%',
                      headline: '15',
                      subtitle: '%',
                    ),
                    VenireMetaphorStop(
                      value: 30,
                      label: '30%',
                      headline: '30',
                      subtitle: '%',
                    ),
                    VenireMetaphorStop(
                      value: 45,
                      label: '45%',
                      headline: '45',
                      subtitle: '%',
                    ),
                    VenireMetaphorStop(
                      value: 60,
                      label: '60%',
                      headline: '60',
                      subtitle: '%',
                    ),
                    VenireMetaphorStop(
                      value: 80,
                      label: '80%',
                      headline: '80',
                      subtitle: '%',
                    ),
                  ],
                  onChanged: (percent) {
                    globalSettingCubit.updateReadSetting(
                      (current) => current.copyWith(
                        readFilterEnabled: percent > 0,
                        readFilterOpacityPercent: percent,
                      ),
                    );
                  },
                ),
                const SizedBox(height: 16),
                VenireMetaphorSegmentedSlider<int, int>(
                  title: t.reader.sidePaddingPercent,
                  variant: VenireMetaphorVariant.dotMatrixDensity,
                  selectedValue: _closestStop(
                    readSetting.sidePaddingEnabled
                        ? readSetting.sidePaddingPercent
                        : 0,
                    const [0, 5, 10, 15, 20, 30],
                  ),
                  stops: const [
                    VenireMetaphorStop(
                      value: 0,
                      label: '0%',
                      headline: '0',
                      subtitle: '%',
                    ),
                    VenireMetaphorStop(
                      value: 5,
                      label: '5%',
                      headline: '5',
                      subtitle: '%',
                    ),
                    VenireMetaphorStop(
                      value: 10,
                      label: '10%',
                      headline: '10',
                      subtitle: '%',
                    ),
                    VenireMetaphorStop(
                      value: 15,
                      label: '15%',
                      headline: '15',
                      subtitle: '%',
                    ),
                    VenireMetaphorStop(
                      value: 20,
                      label: '20%',
                      headline: '20',
                      subtitle: '%',
                    ),
                    VenireMetaphorStop(
                      value: 30,
                      label: '30%',
                      headline: '30',
                      subtitle: '%',
                    ),
                  ],
                  onChanged: (percent) {
                    globalSettingCubit.updateReadSetting(
                      (current) => current.copyWith(
                        sidePaddingEnabled: percent > 0,
                        sidePaddingPercent: percent,
                      ),
                    );
                  },
                ),
                const SizedBox(height: 16),
                VenireMetaphorSegmentedSlider<int, int>(
                  title: t.reader.singlePageScrollInterval,
                  variant: VenireMetaphorVariant.morphTrail,
                  selectedValue: _closestStop(
                    readSetting.autoScrollPageIntervalMs,
                    const [1000, 2000, 3000, 5000, 8000, 10000],
                  ),
                  stops: const [
                    VenireMetaphorStop(
                      value: 1000,
                      label: '1s',
                      headline: '1',
                      subtitle: 's',
                    ),
                    VenireMetaphorStop(
                      value: 2000,
                      label: '2s',
                      headline: '2',
                      subtitle: 's',
                    ),
                    VenireMetaphorStop(
                      value: 3000,
                      label: '3s',
                      headline: '3',
                      subtitle: 's',
                    ),
                    VenireMetaphorStop(
                      value: 5000,
                      label: '5s',
                      headline: '5',
                      subtitle: 's',
                    ),
                    VenireMetaphorStop(
                      value: 8000,
                      label: '8s',
                      headline: '8',
                      subtitle: 's',
                    ),
                    VenireMetaphorStop(
                      value: 10000,
                      label: '10s',
                      headline: '10',
                      subtitle: 's',
                    ),
                  ],
                  onChanged: (intervalMs) {
                    globalSettingCubit.updateReadSetting(
                      (current) =>
                          current.copyWith(autoScrollPageIntervalMs: intervalMs),
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

int _closestStop(int value, List<int> stops) {
  return stops.reduce(
    (a, b) => (a - value).abs() <= (b - value).abs() ? a : b,
  );
}
