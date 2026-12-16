import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:venire_design_system/venire_design_system.dart';

void main() {
  Widget buildApp(
    void Function(BuildContext context) onReady, {
    Size size = const Size(400, 800),
  }) {
    return MediaQuery(
      data: MediaQueryData(size: size),
      child: MaterialApp(
        theme: CalmTheme.build(brightness: Brightness.light),
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: ElevatedButton(
                onPressed: () => onReady(context),
                child: const Text('trigger'),
              ),
            ),
          ),
        ),
      ),
    );
  }

  tearDown(() {
    CalmToast.dismiss(immediate: true);
  });

  testWidgets('stacks multiple toasts without overwriting and caps at 4', (
    tester,
  ) async {
    var count = 0;
    await tester.pumpWidget(
      buildApp((ctx) {
        count++;
        CalmToast.show(ctx, title: '通知 $count', description: '内容 $count');
      }, size: const Size(900, 800)),
    );

    // 连续触发 3 条通知，应当同时堆叠显示而不互相覆盖。
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.text('trigger'));
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('通知 1'), findsOneWidget);
    expect(find.text('通知 2'), findsOneWidget);
    expect(find.text('通知 3'), findsOneWidget);

    final rect1 = tester.getRect(find.text('通知 1'));
    final rect2 = tester.getRect(find.text('通知 2'));
    final rect3 = tester.getRect(find.text('通知 3'));
    expect(rect2.top, greaterThan(rect1.bottom));
    expect(rect3.top, greaterThan(rect2.bottom));

    // 再触发 2 条（共 5 条），第 1 条应当平滑退场，最多保留 4 条活跃通知。
    await tester.tap(find.text('trigger'));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(find.text('trigger'));
    await tester.pumpAndSettle();

    expect(find.text('通知 1'), findsNothing);
    expect(find.text('通知 2'), findsOneWidget);
    expect(find.text('通知 3'), findsOneWidget);
    expect(find.text('通知 4'), findsOneWidget);
    expect(find.text('通知 5'), findsOneWidget);
  });

  testWidgets('supports synchronous multi-toast calls in the same frame', (
    tester,
  ) async {
    await tester.pumpWidget(
      buildApp((ctx) {
        CalmToast.show(ctx, title: '同步通知 A');
        CalmToast.show(ctx, title: '同步通知 B');
      }),
    );

    await tester.tap(find.text('trigger'));
    await tester.pumpAndSettle();

    expect(find.text('同步通知 A'), findsOneWidget);
    expect(find.text('同步通知 B'), findsOneWidget);
  });

  testWidgets('can swipe horizontally left or right to dismiss a toast', (
    tester,
  ) async {
    await tester.pumpWidget(
      buildApp((ctx) {
        CalmToast.show(ctx, title: '左滑通知');
        CalmToast.show(ctx, title: '右滑通知');
        CalmToast.show(ctx, title: '保留通知');
      }),
    );

    await tester.tap(find.text('trigger'));
    await tester.pumpAndSettle();

    // 向左划掉第一条。
    await tester.drag(find.text('左滑通知'), const Offset(-160, 0));
    await tester.pumpAndSettle();
    expect(find.text('左滑通知'), findsNothing);
    expect(find.text('右滑通知'), findsOneWidget);
    expect(find.text('保留通知'), findsOneWidget);

    // 向右划掉第二条。
    await tester.drag(find.text('右滑通知'), const Offset(160, 0));
    await tester.pumpAndSettle();
    expect(find.text('右滑通知'), findsNothing);
    expect(find.text('保留通知'), findsOneWidget);
  });

  testWidgets(
    'can swipe upward to dismiss, while short or downward drag snaps back',
    (tester) async {
      await tester.pumpWidget(
        buildApp((ctx) {
          CalmToast.show(ctx, title: '上滑通知');
        }),
      );

      await tester.tap(find.text('trigger'));
      await tester.pumpAndSettle();

      // 轻微横向拖动未达阈值，松手后回弹保留。
      await tester.drag(find.text('上滑通知'), const Offset(20, 0));
      await tester.pumpAndSettle();
      expect(find.text('上滑通知'), findsOneWidget);

      // 向下拖动不关闭，松手后回弹保留。
      await tester.drag(find.text('上滑通知'), const Offset(0, 80));
      await tester.pumpAndSettle();
      expect(find.text('上滑通知'), findsOneWidget);

      // 向上划掉应当关闭。
      await tester.drag(find.text('上滑通知'), const Offset(0, -60));
      await tester.pumpAndSettle();
      expect(find.text('上滑通知'), findsNothing);
    },
  );

  testWidgets(
    'close button, action button, and auto-dismiss timer work properly',
    (tester) async {
      var actionCalled = false;
      await tester.pumpWidget(
        buildApp((ctx) {
          CalmToast.show(
            ctx,
            title: '可关闭通知',
            duration: const Duration(seconds: 3),
          );
          CalmToast.show(
            ctx,
            title: '带操作通知',
            actionLabel: '撤销',
            onAction: () => actionCalled = true,
            duration: const Duration(seconds: 3),
          );
          CalmToast.show(
            ctx,
            title: '自动消失通知',
            duration: const Duration(seconds: 2),
          );
        }),
      );

      await tester.tap(find.text('trigger'));
      await tester.pumpAndSettle();

      // 点击第一条的关闭按钮 x。
      await tester.tap(find.byIcon(Icons.close_rounded).first);
      await tester.pumpAndSettle();
      expect(find.text('可关闭通知'), findsNothing);
      expect(find.text('带操作通知'), findsOneWidget);
      expect(find.text('自动消失通知'), findsOneWidget);

      // 点击操作按钮。
      await tester.tap(find.text('撤销'));
      await tester.pumpAndSettle();
      expect(actionCalled, isTrue);
      expect(find.text('带操作通知'), findsNothing);
      expect(find.text('自动消失通知'), findsOneWidget);

      // 悬停在最后一条上时应当暂停自动消失。
      final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await gesture.addPointer(location: Offset.zero);
      addTearDown(gesture.removePointer);
      await gesture.moveTo(tester.getCenter(find.text('自动消失通知')));
      await tester.pump(const Duration(seconds: 3));
      expect(find.text('自动消失通知'), findsOneWidget);

      // 移开鼠标后恢复倒计时并在到期后自动消失。
      await gesture.moveTo(const Offset(10, 700));
      await tester.pumpAndSettle(const Duration(seconds: 3));
      expect(find.text('自动消失通知'), findsNothing);
    },
  );
}
