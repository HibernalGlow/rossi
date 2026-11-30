import 'package:material_ui/material_ui.dart';
// flutter_colorpicker 仍基于已弃用的 package:flutter/material.dart：它的
// TextField 校验的是 legacy Material 祖先，而应用已迁移到 material_ui。
// MaterialUiCompatibilityBridge 只桥接 Theme/Localizations，因此这里补一个
// 透明的 legacy Material，避免 "No Material widget found"。
// ignore: deprecated_member_use
import 'package:flutter/material.dart' as legacy;
import 'package:flutter_colorpicker/flutter_colorpicker.dart';

/// 自定义取色器（色环），外层放在 CalmCard 里即可与设置页风格统一。
class ColorPickerPage extends StatelessWidget {
  const ColorPickerPage({
    super.key,
    required this.currentColor,
    required this.onColorChanged,
  });

  final Color currentColor;
  final ValueChanged<Color> onColorChanged;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        // 手机窄屏下色环收敛尺寸，避免撑破卡片；桌面端上限 240。
        final ringSize = constraints.maxWidth.clamp(150.0, 240.0);
        return Center(
          // 透明 Material 只提供 legacy 祖先，不改变卡片背景与命中测试。
          child: legacy.Material(
            type: legacy.MaterialType.transparency,
            child: HueRingPicker(
              pickerColor: currentColor,
              onColorChanged: onColorChanged,
              displayThumbColor: true,
              enableAlpha: false,
              portraitOnly: true,
              colorPickerHeight: ringSize,
              hueRingStrokeWidth: 18,
              pickerAreaBorderRadius: BorderRadius.circular(999),
            ),
          ),
        );
      },
    );
  }
}
