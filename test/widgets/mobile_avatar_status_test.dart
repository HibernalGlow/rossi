import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/page/setting/common/plugin_user_info_card.dart';
import 'package:venire_design_system/venire_design_system.dart';
import 'package:zephyr/widgets/comic_simplify_entry/cover.dart';

void main() {
  testWidgets('账号图片占满圆形裁剪区域', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: PluginUserInfoCard(
            from: 'test',
            avatarUrl: 'avatar',
            avatarPath: '',
            lines: ['test'],
          ),
        ),
      ),
    );
    final cover = find.byType(CoverWidget);
    final clip = find.ancestor(of: cover, matching: find.byType(ClipOval));
    expect(tester.getSize(cover), const Size.square(56));
    expect(tester.getRect(cover), tester.getRect(clip));
    expect(tester.widget<CoverWidget>(cover).roundedCorner, isFalse);
  });

  for (final brightness in Brightness.values) {
    testWidgets('主题 $brightness 下状态栏跟随顶栏颜色且只留一次安全区', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      tester.view.padding = const FakeViewPadding(top: 47);
      tester.view.viewPadding = const FakeViewPadding(top: 47);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: CalmTheme.build(brightness: brightness),
          home: const CalmPageScaffold(title: 'test', body: SizedBox.expand()),
        ),
      );
      final status = find.byType(CalmStatusBar);
      expect(tester.getRect(status), const Rect.fromLTWH(0, 0, 390, 47));
      expect(tester.getTopLeft(find.byType(CalmAppBar)).dy, 47);
      final color = tester.element(status).calm.surface;
      expect(tester.widget<CalmStatusBar>(status).backgroundColor, color);
      final region = find.descendant(
        of: status,
        matching: find.byType(AnnotatedRegion<SystemUiOverlayStyle>),
      );
      final style = tester
          .widget<AnnotatedRegion<SystemUiOverlayStyle>>(region)
          .value;
      expect(style.statusBarBrightness, brightness);
      expect(
        style.statusBarIconBrightness,
        brightness == Brightness.light ? Brightness.dark : Brightness.light,
      );
    });
  }
}
