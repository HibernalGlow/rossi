import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/widgets/startup_failure_app.dart';

void main() {
  testWidgets('启动失败页显示阶段、异常和操作按钮', (tester) async {
    await tester.pumpWidget(
      StartupFailureApp(
        stage: '打开数据库（含旧数据导入）',
        error: StateError('boom'),
        stackTrace: StackTrace.current,
      ),
    );
    await tester.pump();

    final details = tester.widget<SelectableText>(find.byType(SelectableText));
    expect(details.data, contains('打开数据库（含旧数据导入）'));
    expect(details.data, contains('boom'));
    expect(find.text('复制错误'), findsOneWidget);
    expect(find.text('关闭应用'), findsOneWidget);
  });
}
