import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/page/search/widget/history.dart';
import 'package:zephyr/ui/ui.dart';

import '../support/global_setting_test_helper.dart';

void _seedSearchHistory(List<String> history) {
  resetGlobalSettingForTest().updateState(
    (current) => current.copyWith(searchHistory: history),
  );
}

Widget _app(String keyword) {
  return ProviderScope(
    child: MaterialApp(
      home: Scaffold(body: HistoryWidget(keyword: keyword)),
    ),
  );
}

// 历史词条已迁到 CalmUI 的 CalmInputChip（label 为 String），
// finder 随之换成同名控件；下面的排序/过滤断言保持不变。
List<String> _chipLabels(WidgetTester tester) => tester
    .widgetList<CalmInputChip>(find.byType(CalmInputChip))
    .map((chip) => chip.label)
    .toList();

void main() {
  setUp(() async {
    await LocaleSettings.setLocale(AppLocale.zhCn);
    addTearDown(() => LocaleSettings.useDeviceLocale());
  });

  testWidgets('输入关键词时只显示匹配的历史，清空后恢复', (tester) async {
    _seedSearchHistory(['One Piece', 'Naruto', 'Bleach']);
    await tester.pumpWidget(_app(''));
    await tester.pump();
    expect(_chipLabels(tester), ['One Piece', 'Naruto', 'Bleach']);

    await tester.pumpWidget(_app('ONE'));
    await tester.pump();
    expect(_chipLabels(tester), ['One Piece']);

    await tester.pumpWidget(_app(''));
    await tester.pump();
    expect(_chipLabels(tester), ['One Piece', 'Naruto', 'Bleach']);
  });

  testWidgets('前缀命中优先，无匹配时显示提示', (tester) async {
    _seedSearchHistory(['xx naruto', 'naruto shippuden']);
    await tester.pumpWidget(_app('naruto'));
    await tester.pump();
    expect(_chipLabels(tester), ['naruto shippuden', 'xx naruto']);

    await tester.pumpWidget(_app('zzz'));
    await tester.pump();
    expect(find.byType(CalmInputChip), findsNothing);
    expect(find.text(t.search.noMatchingHistory), findsOneWidget);
  });

  testWidgets('完全没有历史时显示暂无记录', (tester) async {
    _seedSearchHistory(const <String>[]);
    await tester.pumpWidget(_app('zzz'));
    await tester.pump();

    expect(find.text(t.search.noHistory), findsOneWidget);
    expect(find.text(t.search.noMatchingHistory), findsNothing);
  });

  testWidgets('超长历史词条在窄屏下自动裁剪不溢出', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final longKeyword = '关于我在异世界转生变成史莱姆顺便拯救整个大陆顺带看漫画的那些超长标题合集' * 2;
    _seedSearchHistory([longKeyword, '短词']);
    await tester.pumpWidget(_app(''));
    await tester.pump();

    expect(tester.takeException(), isNull);
    final chipRect = tester.getRect(find.byType(CalmInputChip).first);
    expect(chipRect.width, lessThanOrEqualTo(320));
  });
}
