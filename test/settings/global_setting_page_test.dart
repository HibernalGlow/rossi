import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/page/setting/global/global_setting.dart';
import 'package:zephyr/ui/ui.dart';

class _TestGlobalSettingCubit extends GlobalSettingCubit {
  @override
  void updateState(GlobalSettingState Function(GlobalSettingState) updates) {
    emit(updates(state));
  }
}

void main() {
  testWidgets('全局设置页按功能正确分组且分组标题不与条目重名', (tester) async {
    await LocaleSettings.setLocale(AppLocale.zhCn);
    final cubit = _TestGlobalSettingCubit();

    await tester.pumpWidget(
      BlocProvider<GlobalSettingCubit>.value(
        value: cubit,
        child: const MaterialApp(home: GlobalSettingPage()),
      ),
    );
    await tester.pumpAndSettle();

    // 第 1 组：显示与阅读（外观、阅读、图片超分、墨水屏）
    expect(find.text(t.settings.sectionDisplayAndReading), findsOneWidget);
    final displayCard = find.byType(CalmCard).at(0);
    expect(
      find.descendant(
        of: displayCard,
        matching: find.text(t.settings.appearance),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(of: displayCard, matching: find.text(t.reader.settings)),
      findsOneWidget,
    );
    expect(
      find.descendant(of: displayCard, matching: find.text(t.settings.realSr)),
      findsOneWidget,
    );
    expect(
      find.descendant(of: displayCard, matching: find.text(t.settings.eink)),
      findsOneWidget,
    );

    // 向下滚动以覆盖其余分组
    await tester.scrollUntilVisible(
      find.text(t.settings.sectionAdvanced),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    expect(find.text(t.settings.sectionGeneralAndNetwork), findsOneWidget);
    expect(find.text(t.settings.sectionDataAndStorage), findsOneWidget);
    expect(find.text(t.settings.sectionAdvanced), findsOneWidget);

    // 第 2 组：常规与网络（书架设置、应用行为、内容与网络）
    final generalCard = find.ancestor(
      of: find.text(t.settings.bookshelf),
      matching: find.byType(CalmCard),
    );
    expect(
      find.descendant(
        of: generalCard,
        matching: find.text(t.settings.appBehavior),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: generalCard,
        matching: find.text(t.settings.contentAndNetwork),
      ),
      findsOneWidget,
    );

    // 第 3 组：数据与存储（存储）
    final storageCard = find.ancestor(
      of: find.text(t.settings.storage),
      matching: find.byType(CalmCard),
    );
    expect(storageCard, findsOneWidget);
    expect(
      find.descendant(
        of: storageCard,
        matching: find.text(t.settings.bookshelf),
      ),
      findsNothing,
    );

    // 第 4 组：高级选项（调试）
    final advancedCard = find.ancestor(
      of: find.text(t.settings.debug),
      matching: find.byType(CalmCard),
    );
    expect(advancedCard, findsOneWidget);
    expect(
      find.descendant(of: advancedCard, matching: find.text(t.settings.realSr)),
      findsNothing,
    );
  });
}
