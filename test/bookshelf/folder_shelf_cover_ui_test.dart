import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/main.dart';
import 'package:zephyr/model/comic_info_meta.dart';
import 'package:zephyr/object_box/model.dart';
import 'package:zephyr/page/bookshelf/bloc/folder_shelf_bloc.dart';
import 'package:zephyr/page/bookshelf/cubit/bookshelf_search_cubit.dart';
import 'package:zephyr/page/bookshelf/models/shelf_page_mode.dart';
import 'package:zephyr/page/bookshelf/service/comic_folder_service.dart';
import 'package:zephyr/page/bookshelf/service/comic_link_service.dart';
import 'package:zephyr/page/bookshelf/widgets/folder_shelf_item.dart';
import 'package:zephyr/page/bookshelf/widgets/folder_shelf_page.dart';
import 'package:zephyr/util/rust/rust_loader.dart';
import 'package:zephyr/provider/global_setting_provider.dart';
import 'package:zephyr/widgets/comic_simplify_entry/cover.dart';

import '../support/global_setting_test_helper.dart';
import '../test_helper.dart';

void main() {
  setUpAll(() async {
    await initRustLib(silent: true);
    await TestDatabaseHelper.setUpTestDatabase();
  });
  tearDownAll(TestDatabaseHelper.tearDownTestDatabase);
  tearDown(TestDatabaseHelper.cleanComicFolderBoxes);

  Future<void> waitFor(
    WidgetTester tester,
    bool Function() condition, {
    required String description,
  }) async {
    for (var i = 0; i < 120; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pump();
      if (condition()) return;
    }
    throw StateError('等待 $description 超时');
  }

  Future<GlobalSettingStore> pumpShelf(WidgetTester tester) async {
    await LocaleSettings.setLocale(AppLocale.zhCn);
    addTearDown(LocaleSettings.useDeviceLocale);
    final global = resetGlobalSettingForTest();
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
    return global;
  }

  testWidgets('文件夹卡片显示自动封面', (tester) async {
    await tester.runAsync(() async {
      await ComicFolderService.createFolder(
        '',
        'CoverFolder',
        ComicFolderType.favorite,
      );
      final favorite = createTestFavorite('test:folder-cover')
        ..cover = const ComicImage(
          id: 'cover-id',
          url: '',
          name: '',
          path: 'folder-cover.jpg',
          extern: {'path': 'folder-cover.jpg'},
        );
      await database.favorites.put(favorite);
      await ComicLinkService.addComic(
        favorite.uniqueKey,
        '/CoverFolder',
        ComicFolderType.favorite,
      );
    });

    await pumpShelf(tester);
    await waitFor(
      tester,
      () => find
          .byType(CoverWidget)
          .evaluate()
          .any(
            (element) =>
                (element.widget as CoverWidget).path == 'folder-cover.jpg',
          ),
      description: '文件夹自动封面',
    );
    expect(find.text('CoverFolder'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('插入文件夹后补位的漫画沿用原封面状态', (tester) async {
    const type = ComicFolderType.favorite;
    await tester.runAsync(() async {
      final comic = createTestFavorite('test:reflow')..comicId = 'reflow';
      await database.favorites.put(comic);
      await ComicLinkService.addComic(comic.uniqueKey, null, type);
    });
    await pumpShelf(tester);
    final cover = find.byType(CoverWidget);
    await waitFor(tester, () => cover.evaluate().isNotEmpty, description: '封面');
    final original = tester.state(cover);
    final origin = tester.getTopLeft(cover);
    final bloc = tester.element(cover).read<FolderShelfBloc>();
    bloc.add(const FolderShelfCreateFolder('Before'));
    await waitFor(
      tester,
      () => find.text('Before').evaluate().isNotEmpty,
      description: '新文件夹',
    );
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(cover), isNot(origin));
    expect(tester.state(cover), same(original));
  });

  testWidgets('筛选的隐藏文件夹开关立即生效并平铺文件夹内漫画', (tester) async {
    late UnifiedComicFavorite rootComic;
    late UnifiedComicFavorite folderComic;
    await tester.runAsync(() async {
      await ComicFolderService.createFolder(
        '',
        'HideMe',
        ComicFolderType.favorite,
      );
      rootComic = createTestFavorite('test:root-comic');
      folderComic = createTestFavorite('test:folder-comic');
      await database.favorites.putMany([rootComic, folderComic]);
      await ComicLinkService.addComic(
        rootComic.uniqueKey,
        null,
        ComicFolderType.favorite,
      );
      await ComicLinkService.addComic(
        folderComic.uniqueKey,
        '/HideMe',
        ComicFolderType.favorite,
      );
    });

    final global = await pumpShelf(tester);
    await waitFor(
      tester,
      () => find.text('HideMe').evaluate().isNotEmpty,
      description: '文件夹出现',
    );
    expect(find.text(rootComic.title), findsOneWidget);
    // 文件夹内漫画只在进入文件夹后才出现。
    expect(find.text(folderComic.title), findsNothing);

    global.updateBookshelfSetting(
      (setting) => setting.copyWith(hideFavoriteFolders: true),
    );
    await waitFor(
      tester,
      () => find.text('HideMe').evaluate().isEmpty,
      description: '文件夹隐藏',
    );
    expect(find.text(rootComic.title), findsOneWidget);
    // 平铺模式：文件夹内的漫画直接混排到根列表。
    expect(find.text(folderComic.title), findsOneWidget);

    global.updateBookshelfSetting(
      (setting) => setting.copyWith(hideFavoriteFolderComics: true),
    );
    await waitFor(
      tester,
      () => find.text(folderComic.title).evaluate().isEmpty,
      description: '文件夹内漫画隐藏',
    );
    expect(find.text('HideMe'), findsNothing);
    expect(find.text(rootComic.title), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('文件夹卡片显示含子文件夹的漫画总数', (tester) async {
    await tester.runAsync(() async {
      await ComicFolderService.createFolder(
        '',
        'test',
        ComicFolderType.favorite,
      );
      await ComicFolderService.createFolder(
        '/test',
        'test1',
        ComicFolderType.favorite,
      );
      Future<void> addComics(String prefix, int count, String path) async {
        for (var i = 0; i < count; i++) {
          final favorite = createTestFavorite('$prefix:$i');
          await database.favorites.put(favorite);
          await ComicLinkService.addComic(
            favorite.uniqueKey,
            path,
            ComicFolderType.favorite,
          );
        }
      }

      await addComics('folder-total:root', 5, '/test');
      await addComics('folder-total:child', 3, '/test/test1');
    });

    await pumpShelf(tester);
    await waitFor(
      tester,
      () => find.text('8 本').evaluate().isNotEmpty,
      description: '文件夹递归漫画数徽章',
    );
    expect(find.text('8 本'), findsOneWidget);
    expect(find.text('5 本'), findsNothing);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('详情模式下文件夹封面缩进在卡片内且不超出高度', (tester) async {
    await tester.runAsync(() async {
      await ComicFolderService.createFolder(
        '',
        'DetailFolder',
        ComicFolderType.favorite,
      );
      final favorite = createTestFavorite('test:detail-folder-cover')
        ..cover = const ComicImage(
          id: 'detail-cover-id',
          url: '',
          name: '',
          path: 'detail-folder-cover.jpg',
          extern: {'path': 'detail-folder-cover.jpg'},
        );
      await database.favorites.put(favorite);
      await ComicLinkService.addComic(
        favorite.uniqueKey,
        '/DetailFolder',
        ComicFolderType.favorite,
      );
    });

    final global = await pumpShelf(tester);
    global.updateBookshelfSetting(
      (setting) => setting.copyWith(detailLayout: true),
    );
    await waitFor(
      tester,
      () => find
          .byType(CoverWidget)
          .evaluate()
          .any(
            (element) =>
                (element.widget as CoverWidget).path ==
                'detail-folder-cover.jpg',
          ),
      description: '详情模式文件夹封面',
    );

    final itemRect = tester.getRect(find.byType(FolderShelfItem));
    final coverFinder = find.descendant(
      of: find.byType(FolderShelfItem),
      matching: find.byType(CoverWidget),
    );
    final coverRect = tester.getRect(coverFinder);
    final coverWidget = tester.widget<CoverWidget>(coverFinder);

    expect(itemRect.height, 64);
    expect(coverRect.size, const Size(42, 56));
    expect(coverRect.top, greaterThan(itemRect.top));
    expect(coverRect.bottom, lessThan(itemRect.bottom));
    expect(coverRect.left, greaterThan(itemRect.left));
    expect(coverWidget.roundedCorner, isFalse);
    await tester.pump(const Duration(seconds: 5));
  });
}
