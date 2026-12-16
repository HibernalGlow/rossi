import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/main.dart';
import 'package:zephyr/model/comic_info_meta.dart';
import 'package:zephyr/object_box/model.dart';
import 'package:zephyr/page/bookshelf/cubit/bookshelf_search_cubit.dart';
import 'package:zephyr/page/bookshelf/models/shelf_page_mode.dart';
import 'package:zephyr/page/bookshelf/service/comic_link_service.dart';
import 'package:zephyr/page/bookshelf/widgets/folder_shelf_page.dart';
import 'package:zephyr/util/rust/rust_loader.dart';
import 'package:zephyr/widgets/comic_simplify_entry/cover.dart';

import '../support/global_setting_test_helper.dart';
import '../test_helper.dart';

/// 书架刷新必须能读到刚写入的封面；查询走异步 SQLite。
void main() {
  // 这些用例会走到提示条（要 `WidgetsBinding.instance`），先把 binding 建起来。
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await initRustLib(silent: true);
    await TestDatabaseHelper.setUpTestDatabase();
  });
  tearDownAll(() async {
    await TestDatabaseHelper.tearDownTestDatabase();
  });
  tearDown(TestDatabaseHelper.cleanComicFolderBoxes);

  Future<void> waitForCoverPath(WidgetTester tester, String path) async {
    for (var i = 0; i < 150; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
      // 推进 RefreshIndicator 的 snap 动画，onRefresh 才会真正触发。
      await tester.pump(const Duration(milliseconds: 200));
      final covers = find.byType(CoverWidget).evaluate();
      if (covers.any((e) => (e.widget as CoverWidget).path == path)) return;
    }
    throw StateError('等待封面 $path 超时');
  }

  Future<void> pumpShelf(
    WidgetTester tester, {
    required int refreshSignal,
  }) async {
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
          child: MaterialApp(
            home: Scaffold(
              body: FolderShelfPage(
                mode: ShelfPageMode.download,
                isActive: true,
                refreshSignal: refreshSignal,
              ),
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('下拉刷新读到主 isolate 更新后的封面', (tester) async {
    const uniqueKey = 'test:comic1';
    final record = createTestDownload(uniqueKey)
      ..cover = const ComicImage(
        id: 'c1',
        url: '',
        name: '',
        path: 'old.jpg',
        extern: {'path': 'old.jpg'},
      );
    await tester.runAsync(() async {
      await database.downloads.put(record);
      await ComicLinkService.addComic(
        uniqueKey,
        null,
        ComicFolderType.download,
      );
    });

    await pumpShelf(tester, refreshSignal: 0);
    await waitForCoverPath(tester, 'old.jpg');

    record
      ..cover = const ComicImage(
        id: 'c2',
        url: '',
        name: '',
        path: 'new.jpg',
        extern: {'path': 'new.jpg'},
      )
      ..updatedAt = DateTime.now().toUtc();
    await tester.runAsync(() => database.downloads.put(record));

    // 内容不足一屏也要能触发 RefreshIndicator：一次 300px 的「瞬移」不算一次
    // 真实拖动（RefreshIndicator 按逐步的 overscroll 判定），所以按手指的真实
    // 轨迹分几步走。起点就放在封面中心 —— 用户就是这样往下拉的。
    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(CoverWidget).first),
    );
    for (var step = 0; step < 6; step++) {
      await gesture.moveBy(const Offset(0, 60));
      await tester.pump(const Duration(milliseconds: 40));
    }
    await gesture.up();
    await tester.pump();
    await waitForCoverPath(tester, 'new.jpg');

    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('刷新按钮读到主 isolate 更新后的封面', (tester) async {
    const uniqueKey = 'test:comic1';
    final record = createTestDownload(uniqueKey)
      ..cover = const ComicImage(
        id: 'c1',
        url: '',
        name: '',
        path: 'old.jpg',
        extern: {'path': 'old.jpg'},
      );
    await tester.runAsync(() async {
      await database.downloads.put(record);
      await ComicLinkService.addComic(
        uniqueKey,
        null,
        ComicFolderType.download,
      );
    });

    await pumpShelf(tester, refreshSignal: 0);
    await waitForCoverPath(tester, 'old.jpg');

    // 主 isolate 更新封面（编辑页保存）。
    record
      ..cover = const ComicImage(
        id: 'c2',
        url: '',
        name: '',
        path: 'new.jpg',
        extern: {'path': 'new.jpg'},
      )
      ..updatedAt = DateTime.now().toUtc();
    await tester.runAsync(() => database.downloads.put(record));

    // 模拟书架刷新按钮：refreshSignal 变化。
    await pumpShelf(tester, refreshSignal: 1);
    await waitForCoverPath(tester, 'new.jpg');

    await tester.pump(const Duration(seconds: 5));
  });
}
