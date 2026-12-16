import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:venire_design_system/venire_design_system.dart';

/// 造一批 xs 尺寸动作按钮：真机上就是这种密度，最容易在窄屏被挤成两行。
List<Widget> _actions(int count) {
  return [
    for (var i = 0; i < count; i++)
      CalmButton(
        label: '动作$i',
        variant: CalmButtonVariant.ghost,
        size: CalmButtonSize.xs,
        onPressed: () {},
      ),
  ];
}

Widget _host({
  required int actionCount,
  double width = 320,
  VoidCallback? onClose,
}) {
  return MaterialApp(
    theme: CalmTheme.build(
      brightness: Brightness.light,
      layoutMode: CalmLayoutMode.phone,
    ),
    home: Scaffold(
      body: Center(
        child: SizedBox(
          width: width,
          child: CalmBatchActionBar(
            selectedCount: 7,
            onClose: onClose ?? () {},
            actions: _actions(actionCount),
          ),
        ),
      ),
    ),
  );
}

void main() {
  setUp(() async {
    WidgetController.hitTestWarningShouldBeFatal = true;
    addTearDown(() => WidgetController.hitTestWarningShouldBeFatal = false);
    await LocaleSettings.setLocale(AppLocale.zhCn);
    addTearDown(LocaleSettings.useDeviceLocale);
  });

  testWidgets('320px 窄屏下严格单行：按钮不换行、胶囊条不超宽', (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_host(actionCount: 6));
    await tester.pump();
    await tester.pump();

    final bar = find.byType(CalmBatchActionBar);
    final barRect = tester.getRect(bar);
    expect(barRect.width, lessThanOrEqualTo(320.5));
    // 高度上限 = 单行按钮 + 上下内边距；换行会直接顶破这个上界。
    final buttonHeight = tester.getSize(find.byType(CalmButton).first).height;
    expect(barRect.height, lessThanOrEqualTo(buttonHeight + 20));

    // 所有动作按钮同处一行：顶部 y 一致。
    final buttonTops = <double>{
      for (final element in find.byType(CalmButton).evaluate())
        tester.getTopLeft(find.byWidget(element.widget)).dy.roundToDouble(),
    };
    expect(buttonTops.length, 1);
  });

  testWidgets('中间动作区可横向滚动，计数与关闭按钮始终可见', (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_host(actionCount: 10));
    await tester.pump();
    await tester.pump();

    final firstAction = find.text('动作0').first;
    final countLabel = find.text('已选 7 项');
    final closeIcon = find.byIcon(Icons.close_rounded);

    expect(countLabel, findsOneWidget);
    expect(closeIcon, findsOneWidget);
    final countLeftBefore = tester.getTopLeft(countLabel).dx;
    final closeRightBefore = tester.getRect(closeIcon).right;
    final firstActionLeftBefore = tester.getTopLeft(firstAction).dx;

    // 内容超宽时右侧应有渐隐提示（ShaderMask）。
    expect(find.byType(ShaderMask), findsOneWidget);

    await tester.drag(
      find.byType(SingleChildScrollView),
      const Offset(-160, 0),
    );
    await tester.pumpAndSettle();

    // 动作区滚动了……
    expect(tester.getTopLeft(firstAction).dx, lessThan(firstActionLeftBefore));
    // ……但固定的计数与关闭按钮没动。
    expect(tester.getTopLeft(countLabel).dx, countLeftBefore);
    expect(tester.getRect(closeIcon).right, closeRightBefore);

    // 滚到最右后，右边缘渐隐消失、左边缘出现，仍有 ShaderMask。
    expect(find.byType(ShaderMask), findsOneWidget);
  });

  testWidgets('自定义 selectedLabel 覆盖默认计数文案', (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        theme: CalmTheme.build(brightness: Brightness.light),
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 320,
              child: CalmBatchActionBar(
                selectedCount: 2,
                selectedLabel: '已选 2 张',
                onClose: () {},
                actions: _actions(3),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('已选 2 张'), findsOneWidget);
    expect(find.text('已选 2 项'), findsNothing);
  });
}
