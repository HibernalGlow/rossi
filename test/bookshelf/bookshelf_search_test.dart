import 'package:flutter/rendering.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/page/bookshelf/bloc/folder_shelf_bloc.dart';
import 'package:zephyr/page/bookshelf/models/shelf_page_mode.dart';
import 'package:zephyr/page/bookshelf/view/bookshelf_page.dart';
import 'package:zephyr/page/bookshelf/widgets/folder_shelf_page.dart';
import 'package:zephyr/page/search/widget/search_input_dialog.dart';
import 'package:venire_design_system/venire_design_system.dart';

import '../support/global_setting_test_helper.dart';
import '../test_helper.dart';

void main() {
  setUpAll(TestDatabaseHelper.setUpTestDatabase);
  tearDownAll(TestDatabaseHelper.tearDownTestDatabase);

  for (final width in [390.0, 1000.0]) {
    testWidgets('书架搜索 ($width)：三个标签都原位编辑并刷新查询', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 844);
      addTearDown(tester.view.reset);
      resetGlobalSettingForTest();
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: CalmTheme.build(brightness: Brightness.light),
            home: const BookshelfPage(),
          ),
        ),
      );

      for (final (mode, label) in [
        (ShelfPageMode.favorite, t.bookshelf.favorite),
        (ShelfPageMode.history, t.bookshelf.history),
        (ShelfPageMode.download, t.bookshelf.download),
      ]) {
        await tester.tap(find.text(label).first);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        if (width < 600) {
          await tester.tap(find.byTooltip(t.common.search));
          await tester.pump();
        }
        final field = find.byType(TextField);
        final editor = tester.element(field);
        final focus = tester.widget<TextField>(field).focusNode!;
        focus.unfocus();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        Offset hintOrigin() {
          final hint = tester.renderObject<RenderParagraph>(
            find.descendant(
              of: field,
              matching: find.text(t.bookshelf.searchList),
            ),
          );
          return hint.localToGlobal(
            hint
                .getBoxesForSelection(
                  const TextSelection(baseOffset: 0, extentOffset: 1),
                )
                .first
                .toRect()
                .topLeft,
          );
        }

        final idle = hintOrigin();
        await tester.tap(field);
        await tester.pump();
        for (var i = 0; i < 12; i++) {
          await tester.pump(const Duration(milliseconds: 16));
          expect(tester.element(field), same(editor));
          expect(hintOrigin(), offsetMoreOrLessEquals(idle, epsilon: 0.01));
        }

        final query = '书架 ${mode.name}';
        await tester.enterText(field, query);
        await tester.pump(const Duration(milliseconds: 510));
        await tester.pump();
        final page = find.byWidgetPredicate(
          (w) => w is FolderShelfPage && w.mode == mode,
        );
        final body = find.descendant(
          of: page,
          matching: find.byType(
            BlocConsumer<FolderShelfBloc, FolderShelfState>,
          ),
        );
        final bloc = tester.element(body).read<FolderShelfBloc>();
        Future<void> waitForQuery(String keyword) async {
          for (var attempt = 0; attempt < 150; attempt++) {
            if (!bloc.state.isLoading &&
                bloc.state.search?.keyword == keyword) {
              return;
            }
            await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 100)),
            );
            await tester.pump();
          }
          fail('书架未加载关键词 "$keyword"：${bloc.state.error}');
        }

        await waitForQuery(query);
        await tester.testTextInput.receiveAction(TextInputAction.search);
        await tester.pump();
        expect(focus.hasFocus, isTrue);
        expect(tester.widget<TextField>(field).controller!.text, query);
        await tester.tap(find.byIcon(Icons.clear_rounded).first);
        await tester.pump();
        expect(tester.widget<TextField>(field).controller!.text, isEmpty);
        await waitForQuery('');
        if (width < 600) {
          final toolbar = find
              .ancestor(
                of: find.byType(SearchQueryField),
                matching: find.byType(Row),
              )
              .first;
          await tester.tap(
            find.descendant(
              of: toolbar,
              matching: find.byTooltip(t.common.back),
            ),
          );
          await tester.pump();
          expect(field, findsNothing);
        }
      }
    });
  }
}
