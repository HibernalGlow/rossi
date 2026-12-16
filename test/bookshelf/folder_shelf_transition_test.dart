import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/config/global/global_setting.dart'
    show eInkInstantRoutes;
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/object_box/model.dart';
import 'package:zephyr/page/bookshelf/bloc/folder_shelf_bloc.dart';
import 'package:zephyr/page/bookshelf/cubit/bookshelf_search_cubit.dart';
import 'package:zephyr/page/bookshelf/models/shelf_page_mode.dart';
import 'package:zephyr/page/bookshelf/service/comic_folder_service.dart';
import 'package:zephyr/page/bookshelf/widgets/folder_shelf_item.dart';
import 'package:zephyr/page/bookshelf/widgets/folder_shelf_page.dart';

import '../support/global_setting_test_helper.dart';
import '../test_helper.dart';

void main() {
  setUpAll(() async {
    await TestDatabaseHelper.setUpTestDatabase();
  });
  tearDownAll(() async {
    await TestDatabaseHelper.tearDownTestDatabase();
  });
  tearDown(TestDatabaseHelper.cleanComicFolderBoxes);

  Future<void> pumpShelf(WidgetTester tester) async {
    await LocaleSettings.setLocale(AppLocale.zhCn);
    addTearDown(() => LocaleSettings.useDeviceLocale());
    resetGlobalSettingForTest();

    await tester.pumpWidget(
      ProviderScope(
        child: MultiBlocProvider(
          providers: [
            BlocProvider<BookshelfSearchCubit>(
              create: (_) => BookshelfSearchCubit(),
            ),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: FolderShelfPage(
                mode: ShelfPageMode.favorite,
                isActive: true,
              ),
            ),
          ),
        ),
      ),
    );
  }

  FolderShelfBloc shelfBlocOf(WidgetTester tester) {
    final finder = find.byWidgetPredicate(
      (widget) => widget is BlocConsumer<FolderShelfBloc, FolderShelfState>,
    );
    return BlocProvider.of<FolderShelfBloc>(tester.element(finder));
  }

  Finder itemText(String text) => find.descendant(
    of: find.byType(FolderShelfItem),
    matching: find.text(text),
  );

  Future<void> waitForItemText(WidgetTester tester, String text) async {
    for (var i = 0; i < 150; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
      if (itemText(text).evaluate().isNotEmpty) return;
    }
    throw StateError('等待列表项 "$text" 出现超时');
  }

  Future<void> waitForLoadedPath(
    WidgetTester tester,
    String expectedPath,
  ) async {
    for (var i = 0; i < 150; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
      final state = shelfBlocOf(tester).state;
      if (!state.isLoading && state.currentPath == expectedPath) return;
    }
    throw StateError('等待路径 "$expectedPath" 加载完成超时');
  }

  testWidgets('进入与退出文件夹触发双向滑入淡入过渡，并在结束后释放快照', (tester) async {
    await tester.runAsync(() async {
      await ComicFolderService.createFolder(
        '',
        'parent',
        ComicFolderType.favorite,
      );
      await ComicFolderService.createFolder(
        '/parent',
        'child',
        ComicFolderType.favorite,
      );
    });

    await pumpShelf(tester);
    await waitForItemText(tester, 'parent');
    final restLeft = tester.getTopLeft(itemText('parent')).dx;

    // 1. 进入文件夹：旧视图快照向左滑出，新视图从右侧滑入。
    await tester.tap(itemText('parent'));
    await waitForLoadedPath(tester, '/parent');

    // 动画启动首帧即包含旧视图快照（RawImage）与新文件夹内容。
    expect(find.byType(RawImage), findsOneWidget);
    final enterStartLeft = tester.getTopLeft(itemText('child')).dx;
    await tester.pump(const Duration(milliseconds: 110));
    final enterMidLeft = tester.getTopLeft(itemText('child')).dx;
    expect(enterMidLeft, lessThan(enterStartLeft));
    expect(enterMidLeft, greaterThan(restLeft));

    // 动画结束后快照清除并释放，目标停在最终位置。
    await tester.pumpAndSettle();
    expect(find.byType(RawImage), findsNothing);
    expect(tester.getTopLeft(itemText('child')).dx, closeTo(restLeft, 0.1));

    // 2. 退出文件夹：子视图快照向右滑出，父视图从左侧滑入。
    expect(await tester.binding.handlePopRoute(), isTrue);
    await waitForLoadedPath(tester, '');

    expect(find.byType(RawImage), findsOneWidget);
    final exitStartLeft = tester.getTopLeft(itemText('parent')).dx;
    expect(exitStartLeft, lessThan(restLeft));
    await tester.pump(const Duration(milliseconds: 110));
    final exitMidLeft = tester.getTopLeft(itemText('parent')).dx;
    expect(exitMidLeft, greaterThan(exitStartLeft));
    expect(exitMidLeft, lessThanOrEqualTo(restLeft));

    await tester.pumpAndSettle();
    expect(find.byType(RawImage), findsNothing);
    expect(tester.getTopLeft(itemText('parent')).dx, closeTo(restLeft, 0.1));
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('开启电子墨水屏瞬间切换时跳过文件夹过渡动画', (tester) async {
    eInkInstantRoutes = true;
    addTearDown(() => eInkInstantRoutes = false);

    await tester.runAsync(() async {
      await ComicFolderService.createFolder(
        '',
        'parent',
        ComicFolderType.favorite,
      );
      await ComicFolderService.createFolder(
        '/parent',
        'child',
        ComicFolderType.favorite,
      );
    });

    await pumpShelf(tester);
    await waitForItemText(tester, 'parent');
    final restLeft = tester.getTopLeft(itemText('parent')).dx;

    await tester.tap(itemText('parent'));
    await waitForLoadedPath(tester, '/parent');
    expect(find.byType(RawImage), findsNothing);
    expect(tester.getTopLeft(itemText('child')).dx, closeTo(restLeft, 0.1));

    expect(await tester.binding.handlePopRoute(), isTrue);
    await waitForLoadedPath(tester, '');
    expect(find.byType(RawImage), findsNothing);
    expect(tester.getTopLeft(itemText('parent')).dx, closeTo(restLeft, 0.1));
    await tester.pump(const Duration(seconds: 5));
  });
}
