import 'package:auto_route/annotations.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/config/global/color_theme_types.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/icons/icons.dart';
import 'package:zephyr/page/setting/common/setting_ui.dart';
import 'package:zephyr/page/theme_color/theme_color.dart';

@RoutePage()
class ThemeColorPage extends StatefulWidget {
  const ThemeColorPage({super.key});

  @override
  State<ThemeColorPage> createState() => _ThemeColorPageState();
}

class _ThemeColorPageState extends State<ThemeColorPage> {
  late Color _currentColor;

  @override
  void initState() {
    super.initState();
    _currentColor = context.read<GlobalSettingCubit>().state.seedColor;
  }

  /// 当前主色恰好命中某套内置 Seed 时，让「推荐预设」对应项高亮。
  CalmSeed? get _selectedSeed {
    for (final seed in CalmSeed.values) {
      if (seed.swatch.toARGB32() == _currentColor.toARGB32()) return seed;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return SettingPageShell(
      title: t.settings.themeColor,
      description: t.settings.themeColorSubtitle,
      child: ListView(
        padding: kSettingPagePadding,
        children: [
          SettingSectionCard(
            title: t.settings.themeColor,
            icon: AppGlyphs.sparkle,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                child: CalmColorGrid(
                  selected: _selectedSeed,
                  onSelected: (seed) => _applyColor(seed.swatch),
                ),
              ),
            ],
          ),
          SettingSectionCard(
            title: t.common.custom,
            icon: AppGlyphs.palette,
            children: [
              Padding(
                padding: const EdgeInsets.all(12),
                child: ColorPickerPage(
                  currentColor: _currentColor,
                  onColorChanged: _applyColor,
                ),
              ),
            ],
          ),
          SettingSectionCard(
            title: t.settings.colorPresets,
            icon: AppGlyphs.palette,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 18),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    const spacing = 8.0;
                    final columns = (constraints.maxWidth / 76).floor().clamp(
                      4,
                      9,
                    );
                    final itemWidth =
                        (constraints.maxWidth - spacing * (columns - 1)) /
                        columns;
                    return Wrap(
                      spacing: spacing,
                      runSpacing: 10,
                      children: [
                        for (final colorInfo in colorThemeList)
                          ColorThemeItem(
                            colorInfo: colorInfo,
                            currentColor: _currentColor,
                            itemWidth: itemWidth,
                            onColorSelected: _applyColor,
                          ),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 32),
        ],
      ),
    );
  }

  void _applyColor(Color color) {
    setState(() {
      _currentColor = color;
    });
    context.read<GlobalSettingCubit>().updateState(
      (current) => current.copyWith(seedColor: color),
    );
  }
}
