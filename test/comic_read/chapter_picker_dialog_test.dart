import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/page/comic_info/comic_info.dart';
import 'package:zephyr/page/comic_read/widgets/chrome/bottom.dart';
import 'package:venire_design_system/venire_design_system.dart';

class _PickerOutcome {
  bool completed = false;
  UnifiedComicChapterRef? selected;
}

class _PickerHost extends StatelessWidget {
  const _PickerHost({
    required this.outcome,
    required this.refs,
    required this.initialIndex,
    required this.initialReversed,
    this.onReversedChanged,
  });

  final _PickerOutcome outcome;
  final List<UnifiedComicChapterRef> refs;
  final int initialIndex;
  final bool initialReversed;
  final ValueChanged<bool>? onReversedChanged;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: ElevatedButton(
          onPressed: () async {
            final selected = await showReaderChapterPickerDialog(
              context,
              refs: refs,
              initialIndex: initialIndex,
              initialReversed: initialReversed,
              onReversedChanged: onReversedChanged,
            );
            outcome
              ..completed = true
              ..selected = selected;
          },
          child: const Text('open'),
        ),
      ),
    );
  }
}

List<UnifiedComicChapterRef> _buildRefs(int count, {bool grouped = false}) {
  return [
    for (var i = 0; i < count; i++)
      UnifiedComicChapterRef(
        id: 'ep_$i',
        name: '第 ${i + 1} 话',
        order: i + 1,
        groupTitle: grouped ? (i < count ~/ 2 ? '正篇' : '番外') : '',
      ),
  ];
}

void main() {
  setUp(() async {
    WidgetController.hitTestWarningShouldBeFatal = true;
    addTearDown(() => WidgetController.hitTestWarningShouldBeFatal = false);
    await LocaleSettings.setLocale(AppLocale.zhCn);
    addTearDown(LocaleSettings.useDeviceLocale);
  });

  Future<_PickerOutcome> openDialog(
    WidgetTester tester, {
    required List<UnifiedComicChapterRef> refs,
    int initialIndex = 0,
    bool initialReversed = false,
    ValueChanged<bool>? onReversedChanged,
    Size size = const Size(390, 844),
    CalmLayoutMode? layoutMode,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final outcome = _PickerOutcome();
    await tester.pumpWidget(
      MaterialApp(
        key: UniqueKey(),
        theme: layoutMode == null
            ? CalmTheme.build(brightness: Brightness.light)
            : CalmTheme.build(
                brightness: Brightness.light,
                layoutMode: layoutMode,
              ),
        home: _PickerHost(
          outcome: outcome,
          refs: refs,
          initialIndex: initialIndex,
          initialReversed: initialReversed,
          onReversedChanged: onReversedChanged,
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    return outcome;
  }

  testWidgets('正序打开定位当前章，点击倒序后从末话开始并可定位回当前章', (tester) async {
    final refs = _buildRefs(40);
    final reversedEvents = <bool>[];

    final outcome = await openDialog(
      tester,
      refs: refs,
      initialIndex: 2,
      onReversedChanged: reversedEvents.add,
    );

    expect(find.text('40 话'), findsOneWidget);
    expect(find.text('第 3 话'), findsOneWidget);
    expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);

    await tester.tap(find.text(t.reader.chapterOrderDesc));
    await tester.pumpAndSettle();

    expect(reversedEvents, [true]);
    expect(find.text('第 40 话'), findsOneWidget);
    expect(find.text('第 1 话'), findsNothing);

    await tester.tap(find.byIcon(Icons.my_location_rounded));
    await tester.pumpAndSettle();

    expect(find.text('第 3 话'), findsOneWidget);
    expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);

    await tester.tap(find.text(t.reader.chapterOrderAsc));
    await tester.pumpAndSettle();

    expect(reversedEvents, [true, false]);
    expect(find.text('第 1 话'), findsOneWidget);

    await tester.tap(find.text('第 1 话'));
    await tester.pumpAndSettle();

    expect(outcome.completed, isTrue);
    expect(outcome.selected?.id, 'ep_0');
  });

  testWidgets('以倒序初始打开并支持分组章节翻转', (tester) async {
    final refs = _buildRefs(6, grouped: true);

    final outcome = await openDialog(
      tester,
      refs: refs,
      initialIndex: 1,
      initialReversed: true,
      size: const Size(1200, 800),
      layoutMode: CalmLayoutMode.desktop,
    );

    expect(find.text('番外'), findsOneWidget);
    expect(find.text('正篇'), findsOneWidget);
    expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);

    final group1Y = tester.getTopLeft(find.text('正篇')).dy;
    final group2Y = tester.getTopLeft(find.text('番外')).dy;
    final ep6Y = tester.getTopLeft(find.text('第 6 话')).dy;
    final ep4Y = tester.getTopLeft(find.text('第 4 话')).dy;
    expect(group2Y, lessThan(group1Y));
    expect(ep6Y, lessThan(ep4Y));

    await tester.tap(find.text(t.common.cancel));
    await tester.pumpAndSettle();

    expect(outcome.completed, isTrue);
    expect(outcome.selected, isNull);
  });

  testWidgets('单章节与极矮窗口不报错不溢出', (tester) async {
    final refs = _buildRefs(1);

    final outcome = await openDialog(
      tester,
      refs: refs,
      initialIndex: 0,
      size: const Size(360, 220),
    );

    expect(find.text('1 话'), findsOneWidget);
    expect(find.text(t.reader.chapterOrderDesc), findsNothing);

    await tester.tap(find.text('第 1 话'));
    await tester.pumpAndSettle();

    expect(outcome.completed, isTrue);
    expect(outcome.selected?.id, 'ep_0');
  });
}
