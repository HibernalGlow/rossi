import 'package:material_ui/material_ui.dart';
import 'package:zephyr/config/global/color_theme_types.dart';
import 'package:zephyr/icons/icons.dart';
import 'package:zephyr/ui/ui.dart';
import 'package:zephyr/util/theme/expressive_theme_controller.dart';
import 'package:zephyr/util/theme/tweakcn_color.dart';

/// 预设色块：
/// - 默认 Expressive 主题：圆形样本 + 主色描边与自适应对比度勾选；
/// - 可选 CalmUI 原版主题：柔和圆角色卡 + 选中描边与角标。
class ColorThemeItem extends StatelessWidget {
  const ColorThemeItem({
    super.key,
    required this.colorInfo,
    required this.currentColor,
    required this.onColorSelected,
    this.swatchSize = 46,
    this.itemWidth = 72,
  });

  final ColorThemeInfo colorInfo;
  final Color currentColor;
  final ValueChanged<Color> onColorSelected;
  final double swatchSize;
  final double itemWidth;

  @override
  Widget build(BuildContext context) {
    final selected = currentColor.toARGB32() == colorInfo.color.toARGB32();
    if (ExpressiveThemeController.instance.isCalmTheme) {
      final c = context.calm;
      final m = context.calmMetrics;
      return MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          onTap: () => onColorSelected(colorInfo.color),
          child: SizedBox(
            width: itemWidth,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 140),
                  width: swatchSize,
                  height: swatchSize,
                  decoration: BoxDecoration(
                    color: colorInfo.color,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: selected ? c.accent : c.border,
                      width: selected ? 2.4 : 1,
                    ),
                    boxShadow: selected ? c.shadowSm : null,
                  ),
                  child: selected
                      ? Align(
                          alignment: Alignment.bottomRight,
                          child: Container(
                            width: 17,
                            height: 17,
                            decoration: BoxDecoration(
                              color: c.accent,
                              shape: BoxShape.circle,
                              border: Border.all(color: c.surface, width: 1.6),
                            ),
                            alignment: Alignment.center,
                            child: Icon(
                              Icons.check_rounded,
                              size: 10,
                              color: c.accentFg,
                            ),
                          ),
                        )
                      : null,
                ),
                const SizedBox(height: 6),
                Text(
                  colorInfo.localizedLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  textHeightBehavior: kCalmTextHeightBehavior,
                  strutStyle: calmStrut(m.caption),
                  style: TextStyle(
                    fontSize: m.caption,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                    color: selected ? c.accent : c.text2,
                    height: 1.2,
                    leadingDistribution: TextLeadingDistribution.even,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final swatch = colorInfo.color;
    return SizedBox(
      width: itemWidth,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: swatchSize + 6,
            height: swatchSize + 6,
            child: Tooltip(
              message: colorInfo.localizedLabel,
              child: InkWell(
                onTap: () => onColorSelected(swatch),
                customBorder: const CircleBorder(),
                child: Center(
                  child: Container(
                    width: swatchSize,
                    height: swatchSize,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: swatch,
                      border: Border.all(
                        color: selected
                            ? colorScheme.primary
                            : colorScheme.outlineVariant,
                        width: selected ? 2 : 1,
                      ),
                    ),
                    child: selected
                        ? GlyphIcon(
                            AppGlyphs.check,
                            size: 18,
                            color: contrastOn(swatch),
                          )
                        : null,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            colorInfo.localizedLabel,
            style: textTheme.labelSmall?.copyWith(
              color: selected
                  ? colorScheme.primary
                  : colorScheme.onSurfaceVariant,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
