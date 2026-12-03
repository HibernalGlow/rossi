import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/widgets/navigation/panel_switcher_tabs.dart';
import 'package:zephyr/widgets/motion/action_bubble.dart';
import 'package:zephyr/widgets/spring_lens/spring_lens_bar.dart';

void main() {
  testWidgets('书架页签悬停与点击仅使用自己的高亮，不触发第二层粉色气泡', (tester) async {
    var selected = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: StatefulBuilder(
              builder: (context, setState) => ActionBubbleRegion(
                child: PanelSwitcherTabs(
                  items: const [
                    PanelSwitcherItem(label: '收藏'),
                    PanelSwitcherItem(label: '历史'),
                    PanelSwitcherItem(label: '下载'),
                  ],
                  selectedIndex: selected,
                  onSelected: (value) => setState(() => selected = value),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(tester.getCenter(find.text('历史')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('历史'));
    await tester.pumpAndSettle();
    expect(selected, 1);
    // 页签只该有自己的 lens 高亮；外面即使包了 ActionBubbleRegion，
    // 也不该被页签的悬停点亮出第二层气泡。
    final bubbles = tester
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .map((paint) => paint.foregroundPainter)
        .whereType<ActionBubblePainter>()
        .toList();
    expect(bubbles, isEmpty, reason: '页签悬停不该触发外层粉色气泡');
    final lens = tester
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .map((paint) => paint.painter)
        .whereType<SpringLensPainter>()
        .single;
    expect(lens.position, closeTo(1, .001));
    expect(lens.corner, 999, reason: '文字页签的 lens 是胶囊');
    expect(lens.shadow, isNull, reason: '胶囊页签靠容器描边，不叠投影');
    expect(find.text('收藏'), findsOneWidget);
    expect(find.text('下载'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
