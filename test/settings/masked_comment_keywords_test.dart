import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/page/setting/global/content_network_setting_page.dart';
import 'package:venire_design_system/venire_design_system.dart';

import '../support/global_setting_test_helper.dart';

void main() {
  testWidgets('评论屏蔽词可增删且不影响搜索屏蔽词', (tester) async {
    await LocaleSettings.setLocale(AppLocale.zhCn);
    final store = resetGlobalSettingForTest();
    await tester.pumpWidget(
      ProviderScope(
        child: const MaterialApp(home: ContentNetworkSettingPage()),
      ),
    );
    await tester.pump();

    await tester.tap(find.text(t.settings.maskedCommentKeywords));
    await tester.pumpAndSettle();
    final dialog = find.byType(Dialog);
    expect(
      find.descendant(
        of: dialog,
        matching: find.text(t.settings.maskedCommentKeywordsEmpty),
      ),
      findsOneWidget,
    );

    await tester.enterText(
      find.descendant(of: dialog, matching: find.byType(TextField)),
      '广告',
    );
    await tester.tap(
      find.descendant(of: dialog, matching: find.byIcon(Icons.add_rounded)),
    );
    await tester.pump();

    expect(store.state.maskedCommentKeywords, <String>['广告']);
    expect(store.state.maskedKeywords, isEmpty);

    // 弹窗右上角的关闭按钮也是 close_rounded，这里必须精确点到「广告」标签上的删除键。
    await tester.tap(
      find.descendant(
        of: find.widgetWithText(CalmInputChip, '广告'),
        matching: find.byIcon(Icons.close_rounded),
      ),
    );
    await tester.pump();
    expect(store.state.maskedCommentKeywords, isEmpty);
  });
}
