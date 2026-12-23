import 'package:material_ui/material_ui.dart';

/// 用实际字体和字号测量。短版由数据源提供，保留 Skwir 对同名译文的区分。
class LibraryTagText extends StatelessWidget {
  const LibraryTagText({
    super.key,
    required this.text,
    required this.short,
    required this.style,
  });
  final String text;
  final String short;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        var label = text;
        if (short.isNotEmpty && short != text && constraints.hasBoundedWidth) {
          final painter = TextPainter(
            text: TextSpan(text: text, style: style),
            textDirection: Directionality.of(context),
            textScaler: MediaQuery.textScalerOf(context),
            maxLines: 1,
          )..layout(maxWidth: constraints.maxWidth);
          if (painter.didExceedMaxLines ||
              painter.maxIntrinsicWidth > constraints.maxWidth) {
            label = short;
          }
          painter.dispose();
        }
        return Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: style,
        );
      },
    );
  }
}
