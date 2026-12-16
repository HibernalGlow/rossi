import 'package:material_ui/material_ui.dart';
// flutter_colorpicker 仍基于已弃用的 package:flutter/material.dart：它的
// TextField 校验的是 legacy Material 祖先，而应用已迁移到 material_ui。
// MaterialUiCompatibilityBridge 只桥接 Theme/Localizations，因此这里补一个
// 透明的 legacy Material，避免 "No Material widget found"。
// ignore: deprecated_member_use
import 'package:flutter/material.dart' as legacy;
import 'package:flutter_colorpicker/flutter_colorpicker.dart';
import 'package:material_ui/material_ui.dart';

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
  State<ColorPickerPage> createState() => _ColorPickerPageState();
}

class _ColorPickerPageState extends State<ColorPickerPage> {
  static const double _pickerSize = 250.0;
  static const double _hueRingStrokeWidth = 20.0;

  late HSVColor _hsvColor = HSVColor.fromColor(widget.currentColor);
  final TextEditingController _hexController = TextEditingController();

  /// 上一次已经写进输入框的颜色，用于区分「取色器变了」和「用户正在打字」。
  Color? _hexShownColor;

  @override
  void didUpdateWidget(covariant ColorPickerPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 只在外部颜色真的换了时重新同步，否则把饱和度拉到 0 后转色环会被弹回 0 度。
    if (widget.currentColor != oldWidget.currentColor) {
      _hsvColor = HSVColor.fromColor(widget.currentColor);
    }
  }

  @override
  void dispose() {
    _hexController.dispose();
    super.dispose();
  }

  void _changeColor(HSVColor hsvColor) {
    setState(() => _hsvColor = hsvColor);
    widget.onColorChanged(_hsvColor.toColor());
  }

  void _changeHex(String value) {
    final Color? color = colorFromHex(value, enableAlpha: false);
    if (color == null) return;
    _hexShownColor = color;
    setState(() => _hsvColor = HSVColor.fromColor(color));
    widget.onColorChanged(color);
  }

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
