import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:venire_design_system/venire_design_system.dart';
import 'package:zephyr/widgets/desktop/custom_title_bar.dart';

void main() {
  testWidgets('自定义标题栏文字不继承 MaterialApp 兜底文字样式', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: CalmTheme.build(brightness: Brightness.light),
        // 与 main.dart 一致：标题栏放在 builder 里、Navigator 之上，
        // 此时没有 Material 祖先，普通 Text 会继承 MaterialApp 的兜底黄线样式。
        builder: (context, child) => Column(
          children: [
            const CustomTitleBar(),
            Expanded(child: child ?? const SizedBox.shrink()),
          ],
        ),
        home: const Scaffold(body: SizedBox.shrink()),
      ),
    );

    final title = find.byWidgetPredicate(
      (widget) => widget is RichText && widget.text.toPlainText() == 'Breeze',
    );
    expect(title, findsOneWidget);

    final style = tester.widget<RichText>(title).text.style;
    expect(style?.decoration, isNot(TextDecoration.underline));
    expect(style?.decorationColor, isNot(const Color(0xFFFFFF00)));
    expect(style?.fontFamily, isNot('monospace'));
  });
}
