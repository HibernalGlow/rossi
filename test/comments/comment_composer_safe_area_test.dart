import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/page/comments/cubit/comments_cubit.dart';
import 'package:zephyr/page/comments/view/plugin_comments_scaffold.dart';
import 'package:venire_design_system/venire_design_system.dart';

import '../support/global_setting_test_helper.dart';

void main() {
  testWidgets('评论栏底色延伸到屏幕底边，输入框避开手势区和键盘', (tester) async {
    await LocaleSettings.setLocale(AppLocale.zhCn);
    addTearDown(LocaleSettings.useDeviceLocale);

    const safePadding = FakeViewPadding(top: 47, bottom: 34);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    tester.view.viewPadding = safePadding;
    tester.view.padding = safePadding;
    addTearDown(tester.view.reset);
    resetGlobalSettingForTest();

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: CalmTheme.build(brightness: Brightness.light),
          home: const PluginCommentsScaffold(
            from: '',
            comicId: 'test',
            comicTitle: 'Comments',
          ),
        ),
      ),
    );
    await tester.pump();

    // 不加载真实图源，直接呈现允许评论的离线状态。
    final cubit = tester
        .element(find.byType(CalmPageScaffold))
        .read<CommentsCubit>();
    cubit.emit(
      const CommentsViewState(canCommentComic: true, hasReachedMax: true),
    );
    await tester.pump();
    await tester.pump();

    final field = find.byType(CalmTextField);
    final bar = find
        .ancestor(
          of: field,
          matching: find.byWidgetPredicate(
            (w) =>
                w is Container &&
                w.decoration is BoxDecoration &&
                (w.decoration! as BoxDecoration).border is Border,
          ),
        )
        .first;
    expect(tester.getBottomLeft(bar).dy, 844);
    expect(tester.getBottomLeft(field).dy, lessThanOrEqualTo(844 - 34));

    await tester.tap(field);
    await tester.enterText(find.byType(EditableText), 'draft');
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    tester.view.padding = const FakeViewPadding(top: 47);
    await tester.pump();
    expect(tester.getBottomLeft(bar).dy, 544);
    expect(tester.getBottomLeft(field).dy, greaterThan(544 - 34));
    expect(
      tester.widget<EditableText>(find.byType(EditableText)).controller.text,
      'draft',
    );
  });

  testWidgets('没有评论输入条时列表末项停在手势区上方', (tester) async {
    await LocaleSettings.setLocale(AppLocale.zhCn);
    addTearDown(LocaleSettings.useDeviceLocale);

    const safePadding = FakeViewPadding(top: 47, bottom: 34);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    tester.view.viewPadding = safePadding;
    tester.view.padding = safePadding;
    addTearDown(tester.view.reset);
    resetGlobalSettingForTest();

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: CalmTheme.build(brightness: Brightness.light),
          home: const PluginCommentsScaffold(
            from: '',
            comicId: 'test',
            comicTitle: 'Comments',
          ),
        ),
      ),
    );
    await tester.pump();

    final cubit = tester
        .element(find.byType(CalmPageScaffold))
        .read<CommentsCubit>();
    cubit.emit(
      const CommentsViewState(hasReachedMax: false, canCommentComic: false),
    );
    await tester.pump();
    await tester.pump();

    final list = tester.widget<ListView>(find.byType(ListView).first);
    expect(list.padding, const EdgeInsets.fromLTRB(12, 12, 12, 46));
  });
}
