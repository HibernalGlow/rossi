import 'package:flutter/foundation.dart'
    show TargetPlatform, debugDefaultTargetPlatformOverride;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:venire_design_system/venire_design_system.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/page/bookshelf/models/shelf_page_mode.dart';
import 'package:zephyr/page/bookshelf/widgets/bookshelf_filter_panel.dart';

void main() {
  setUp(() async {
    await LocaleSettings.setLocale(AppLocale.zhCn);
    addTearDown(LocaleSettings.useDeviceLocale);
  });

  testWidgets('应用排序、图源及两个目录选项并返回草稿', (tester) async {
    BookshelfFilterResult? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                result = await showDialog<BookshelfFilterResult>(
                  context: context,
                  builder: (_) => const BookshelfFilterPanel(
                    mode: ShelfPageMode.favorite,
                    initialSort: 'dd',
                    initialSources: {'a', 'b'},
                    sourceOptions: [
                      FilterSourceOption(pluginId: 'a', title: '源a'),
                      FilterSourceOption(pluginId: 'b', title: '源b'),
                    ],
                    initialHideFolders: false,
                    initialHideFolderComics: false,
                  ),
                );
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(t.bookshelf.sortAsc));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilterChip, '源b'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(t.bookshelf.hideFolders));
    await tester.pumpAndSettle();
    await tester.tap(find.text(t.bookshelf.hideFolderComics));
    await tester.pumpAndSettle();
    await tester.tap(find.text(t.common.apply));
    await tester.pumpAndSettle();

    expect(result, isNotNull);
    expect(result!.sort, 'da');
    expect(result!.sources, {'a'});
    expect(result!.hideFolders, isTrue);
    expect(result!.hideFolderComics, isTrue);
  });

  testWidgets('取消筛选不返回已修改草稿', (tester) async {
    BookshelfFilterResult? result;
    var completed = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                result = await showDialog<BookshelfFilterResult>(
                  context: context,
                  builder: (_) => const BookshelfFilterPanel(
                    mode: ShelfPageMode.download,
                    initialSort: 'dd',
                    initialSources: {'local'},
                    sourceOptions: [
                      FilterSourceOption(pluginId: 'local', title: '本地漫画'),
                    ],
                    initialHideFolders: false,
                    initialHideFolderComics: false,
                  ),
                );
                completed = true;
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(t.bookshelf.hideFolders));
    await tester.pumpAndSettle();
    await tester.tap(find.text(t.common.cancel));
    await tester.pumpAndSettle();

    expect(completed, isTrue);
    expect(result, isNull);
  });

  testWidgets('窄屏内容可滚动且目录选项可达', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 420);
    addTearDown(tester.view.reset);
    BookshelfFilterResult? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                result = await showDialog<BookshelfFilterResult>(
                  context: context,
                  builder: (_) => const BookshelfFilterPanel(
                    mode: ShelfPageMode.favorite,
                    initialSort: 'dd',
                    initialSources: {'local'},
                    sourceOptions: [
                      FilterSourceOption(pluginId: 'local', title: '本地漫画'),
                    ],
                    initialHideFolders: true,
                    initialHideFolderComics: false,
                  ),
                );
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.byType(SingleChildScrollView), findsAtLeastNWidgets(1));
    final hideComics = find.text(t.bookshelf.hideFolderComics);
    await tester.ensureVisible(hideComics);
    await tester.pumpAndSettle();
    expect(hideComics, findsOneWidget);
    await tester.tap(find.text(t.common.apply));
    await tester.pumpAndSettle();
    expect(result?.hideFolders, isTrue);
  });

  testWidgets('历史模式不显示目录筛选开关', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: BookshelfFilterPanel(
            mode: ShelfPageMode.history,
            initialSort: 'dd',
            initialSources: {'local'},
            sourceOptions: [
              FilterSourceOption(pluginId: 'local', title: '本地漫画'),
            ],
            initialHideFolders: false,
            initialHideFolderComics: false,
          ),
        ),
      ),
    );
    expect(find.text(t.bookshelf.hideFolders), findsNothing);
    expect(find.text(t.bookshelf.hideFolderComics), findsNothing);
  });

  testWidgets('图源全选和取消全选按当前可用项切换', (tester) async {
    BookshelfFilterResult? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                result = await showDialog<BookshelfFilterResult>(
                  context: context,
                  builder: (_) => const BookshelfFilterPanel(
                    mode: ShelfPageMode.favorite,
                    initialSort: 'dd',
                    initialSources: {'a', 'b'},
                    sourceOptions: [
                      FilterSourceOption(pluginId: 'a', title: '源a'),
                      FilterSourceOption(pluginId: 'b', title: '源b'),
                    ],
                    initialHideFolders: false,
                    initialHideFolderComics: false,
                  ),
                );
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(t.bookshelf.deselectAll));
    await tester.pumpAndSettle();
    await tester.tap(find.text(t.common.selectAll));
    await tester.pumpAndSettle();
    await tester.tap(find.text(t.common.apply));
    await tester.pumpAndSettle();

    expect(result?.sources, {'a', 'b'});
  });

  testWidgets('应用筛选时忽略已失效的图源 ID', (tester) async {
    BookshelfFilterResult? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                result = await showDialog<BookshelfFilterResult>(
                  context: context,
                  builder: (_) => const BookshelfFilterPanel(
                    mode: ShelfPageMode.favorite,
                    initialSort: 'dd',
                    initialSources: {'a', 'removed-source'},
                    sourceOptions: [
                      FilterSourceOption(pluginId: 'a', title: '源a'),
                      FilterSourceOption(pluginId: 'b', title: '源b'),
                    ],
                    initialHideFolders: false,
                    initialHideFolderComics: false,
                  ),
                );
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(t.common.apply));
    await tester.pumpAndSettle();

    expect(result?.sources, {'a'});
  });

  testWidgets('初始图源全失效时按零选中显示且仍可应用', (tester) async {
    BookshelfFilterResult? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                result = await showDialog<BookshelfFilterResult>(
                  context: context,
                  builder: (_) => const BookshelfFilterPanel(
                    mode: ShelfPageMode.favorite,
                    initialSort: 'dd',
                    initialSources: {'removed-a', 'removed-b'},
                    sourceOptions: [
                      FilterSourceOption(pluginId: 'a', title: '源a'),
                      FilterSourceOption(pluginId: 'b', title: '源b'),
                    ],
                    initialHideFolders: false,
                    initialHideFolderComics: false,
                  ),
                );
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<FilterChip>(find.widgetWithText(FilterChip, '源a')).selected,
      isFalse,
    );
    expect(
      tester.widget<FilterChip>(find.widgetWithText(FilterChip, '源b')).selected,
      isFalse,
    );
    expect(find.text(t.common.selectAll), findsOneWidget);
    expect(find.text(t.common.apply), findsOneWidget);

    await tester.tap(find.text(t.common.apply));
    await tester.pumpAndSettle();

    expect(result?.sources, isEmpty);
  });

  testWidgets('没有可用图源时仍可应用空图源集合', (tester) async {
    BookshelfFilterResult? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                result = await showDialog<BookshelfFilterResult>(
                  context: context,
                  builder: (_) => const BookshelfFilterPanel(
                    mode: ShelfPageMode.history,
                    initialSort: 'dd',
                    initialSources: {},
                    sourceOptions: [],
                    initialHideFolders: false,
                    initialHideFolderComics: false,
                  ),
                );
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text(t.bookshelf.source), findsOneWidget);
    await tester.tap(find.text(t.common.apply));
    await tester.pumpAndSettle();

    expect(result?.sources, isEmpty);
  });

  testWidgets('手机书架列数可选固定列并通过重置恢复自动', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    tester.view.display.size = const Size(390, 844);
    addTearDown(tester.view.reset);
    addTearDown(tester.view.display.resetSize);
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    BookshelfFilterResult? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                result = await showDialog<BookshelfFilterResult>(
                  context: context,
                  builder: (_) => const BookshelfFilterPanel(
                    mode: ShelfPageMode.favorite,
                    initialSort: 'dd',
                    initialSources: {'local'},
                    sourceOptions: [
                      FilterSourceOption(pluginId: 'local', title: '本地漫画'),
                    ],
                    initialHideFolders: false,
                    initialHideFolderComics: false,
                    initialGridColumns: 3,
                  ),
                );
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text(t.bookshelf.gridColumns), findsOneWidget);
    final fourColumns = find.widgetWithText(
      CalmFilterChip,
      t.bookshelf.gridColumnsCount(count: 4),
    );
    await tester.tap(fourColumns);
    await tester.pumpAndSettle();
    expect(tester.widget<CalmFilterChip>(fourColumns).selected, isTrue);

    await tester.tap(find.text(t.common.reset));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<CalmFilterChip>(
            find.widgetWithText(CalmFilterChip, t.bookshelf.gridColumnsAuto),
          )
          .selected,
      isTrue,
    );
    await tester.tap(find.text(t.common.apply));
    await tester.pumpAndSettle();
    expect(result?.gridColumns, 0);
  });

  testWidgets('桌面书架筛选不显示手机网格列数设置', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1000, 800);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: BookshelfFilterPanel(
            mode: ShelfPageMode.favorite,
            initialSort: 'dd',
            initialSources: {'local'},
            sourceOptions: [
              FilterSourceOption(pluginId: 'local', title: '本地漫画'),
            ],
            initialHideFolders: false,
            initialHideFolderComics: false,
          ),
        ),
      ),
    );
    expect(find.text(t.bookshelf.gridColumns), findsNothing);
  });
}
