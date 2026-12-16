import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/page/setting/global/global_setting.dart';
import 'package:zephyr/ui/ui.dart';

import '../support/global_setting_test_helper.dart';

void main() {
  testWidgets('全局设置页按功能正确分组且分组标题不与条目重名', (tester) async {
    await LocaleSettings.setLocale(AppLocale.zhCn);
    resetGlobalSettingForTest();

    await tester.pumpWidget(
      ProviderScope(child: const MaterialApp(home: GlobalSettingPage())),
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

    // 逐组滚动到可见再断言：ListView 会回收离屏分组，不能一次滚到底再回头找。
    Future<void> scrollTo(String text) async {
      await tester.scrollUntilVisible(
        find.text(text),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.text(text), findsOneWidget);
    }

    // 第 2 组：常规与网络（书架设置、应用行为、内容与网络）
    await scrollTo(t.settings.sectionGeneralAndNetwork);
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
    await scrollTo(t.settings.sectionDataAndStorage);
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

    // 第 4 组：远程下载（服务器地址、连接测试、下载位置）
    await scrollTo(t.settings.sectionRemoteDownload);
    expect(find.text(t.settings.serverUrl), findsOneWidget);
    expect(find.text(t.settings.serverUrlTest), findsOneWidget);
    expect(find.text(t.settings.downloadTarget), findsOneWidget);

    // 第 5 组：高级选项（调试）
    await scrollTo(t.settings.sectionAdvanced);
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

  testWidgets('GlobalSettingPage 在非开发模式下隐藏 C/S 与远程下载入口', (tester) async {
    await LocaleSettings.setLocale(AppLocale.zhCn);
    resetGlobalSettingForTest();

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: ThemeData.light(useMaterial3: true),
          home: const GlobalSettingPage(showServerEntriesOverride: false),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(t.settings.sectionRemoteDownload), findsNothing);
    expect(find.text(t.settings.clientModeTitle), findsNothing);
    expect(find.text(t.settings.serverUrl), findsNothing);
    expect(find.text(t.settings.downloadTarget), findsNothing);
  });
}
