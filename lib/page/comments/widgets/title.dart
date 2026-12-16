import 'package:material_ui/material_ui.dart';
import 'package:venire_design_system/venire_design_system.dart';

/// 可横向滚动的单行标题（长标题不换行、不截断，鼠标可横向拖动）。
class ScrollableTitle extends StatelessWidget {
  const ScrollableTitle({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final c = context.calm;
    final m = context.calmMetrics;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Text(
        text,
        textHeightBehavior: kCalmTextHeightBehavior,
        strutStyle: calmStrut(m.appBarTitle),
        style: TextStyle(
          fontSize: m.appBarTitle,
          fontWeight: FontWeight.w600,
          color: c.text,
          height: 1.2,
          leadingDistribution: TextLeadingDistribution.even,
        ),
      ),
    );
  }
}
