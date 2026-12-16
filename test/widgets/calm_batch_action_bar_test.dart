import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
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

  testWidgets('320px 窄屏下批量栏允许动作按钮换行且不溢出', (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_host(actionCount: 6));
    await tester.pump();
    await tester.pump();

    final bar = find.byType(CalmBatchActionBar);
    final barRect = tester.getRect(bar);
    expect(barRect.width, lessThanOrEqualTo(320.5));
    expect(find.byType(CalmButton), findsNWidgets(6));
    expect(tester.takeException(), isNull);
  });

  testWidgets('动作换行时计数、所有动作与关闭按钮均保留', (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_host(actionCount: 10));
    await tester.pump();
    await tester.pump();

    final countLabel = find.text('7 selected');
    final closeIcon = find.byIcon(Icons.close_rounded);

    expect(countLabel, findsOneWidget);
    expect(closeIcon, findsOneWidget);
    expect(find.byType(CalmButton), findsNWidgets(10));
    expect(find.byType(ShaderMask), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('显示本地化后的默认选择计数文案', (tester) async {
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
                onClose: () {},
                actions: _actions(3),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('2 selected'), findsOneWidget);
  });
}
