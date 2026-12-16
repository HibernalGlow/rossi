import 'package:material_ui/material_ui.dart';

/// 列/行模式过渡卡片的样式配置。
class ReadModeTransitionStyle {
  const ReadModeTransitionStyle._({
    required this.fixedCardSize,
    required this.outerPadding,
    required this.cardPadding,
    required this.minHeight,
    required this.lineSpacing,
  });

  /// 行模式：卡片在水平内边距中自适应。
  static const row = ReadModeTransitionStyle._(
    fixedCardSize: null,
    outerPadding: EdgeInsets.symmetric(horizontal: 20, vertical: 24),
    cardPadding: EdgeInsets.symmetric(horizontal: 24, vertical: 24),
    minHeight: 0,
    lineSpacing: 14,
  );

  /// 列模式：紧凑横向卡片，宽度对齐阅读列并在垂直方向保持舒适留白。
  static const column = ReadModeTransitionStyle._(
    fixedCardSize: null,
    outerPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 24),
    cardPadding: EdgeInsets.symmetric(horizontal: 22, vertical: 22),
    minHeight: 0,
    lineSpacing: 14,
  );

  final Size? fixedCardSize;
  final EdgeInsets? outerPadding;
  final EdgeInsets cardPadding;
  final double minHeight;
  final double lineSpacing;
}
