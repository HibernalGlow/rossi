import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/main.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/object_box/model.dart';
import 'package:zephyr/page/bookshelf/bloc/folder_shelf_bloc.dart';
import 'package:zephyr/page/bookshelf/cubit/bookshelf_search_cubit.dart';
import 'package:zephyr/page/bookshelf/models/shelf_page_mode.dart';
import 'package:zephyr/page/bookshelf/service/comic_folder_service.dart';
import 'package:zephyr/page/bookshelf/service/comic_link_service.dart';
import 'package:zephyr/page/bookshelf/widgets/folder_shelf_item.dart';
import 'package:zephyr/page/bookshelf/widgets/folder_shelf_page.dart';
import 'package:zephyr/page/mobile_tab_scaffold.dart';
import 'package:zephyr/ui/ui.dart';
import 'package:zephyr/widgets/comic_simplify_entry/comic_simplify_entry.dart';
import 'package:zephyr/widgets/comic_simplify_entry/cover.dart';

import '../support/global_setting_test_helper.dart';
import '../test_helper.dart';

/// 记录 Flow 交给渲染层的实际顺序和透明度，避免只检查组件树顺序。
class _FlightPaintLog implements FlowPaintingContext {
  _FlightPaintLog(this.size, this.sizes);

  @override
  final Size size;
  final List<Size> sizes;
  final layers = <int, double>{};

  @override
  int get childCount => sizes.length;

  @override
  Size getChildSize(int i) => sizes[i];

  @override
  void paintChild(int i, {Matrix4? transform, double opacity = 1}) {
    layers[i] = opacity;
  }
}

/// 书架文件夹返回：进子文件夹后按系统返回逐级回退，到根放行。
///
/// 回归背景：书架 tab 嵌在 PersistentTabView 内部 Navigator 里，文件夹下钻
/// 是 bloc 状态而非路由 push；该库在非首页 tab 按返回时内部 `canPop == false`
/// 就直接切回首页，tab 内部的 PopScope 永远收不到事件（三导航时代书架是
/// tab 0，库走 maybePop 转发，所以没暴露）。
/// 修复用 LocalHistoryEntry 把「待处理返回」注册到 tab 内部路由上：
/// 有 entry → 库正常 pop → entry 消费 → bloc 回退一级；
/// 到根（entry 已清）→ 放行，库按既有逻辑切 tab/退应用。
///
/// 注意：testWidgets 测试体跑在 FakeAsync zone，真异步（SQLite IO）
/// 必须包在 tester.runAsync 里走真实时间，否则零 CPU 卡死；
/// pump 只负责刷 microtask + 重建帧。
void main() {
  // setUpAll 跑在真实 zone，可以直接做真异步初始化。
  setUpAll(() async {
    await TestDatabaseHelper.setUpTestDatabase();
  });
  tearDownAll(() async {
    await TestDatabaseHelper.tearDownTestDatabase();
  });
  tearDown(TestDatabaseHelper.cleanComicFolderBoxes);

  /// 等指定 finder 出现/消失的通用轮询（真实等待 + pump 刷重建）。
  Future<void> waitFor(
    WidgetTester tester,
    Finder finder,
    String timeoutMessage,
  ) async {
    for (var i = 0; i < 150; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
      await tester.pump();
      if (finder.evaluate().isNotEmpty) return;
    }
    throw StateError(timeoutMessage);
  }

  /// 等指定文案出现：真实等待让后台查询回包，pump 刷重建。
  /// loading 态有 shimmer 无限动画，不能用 pumpAndSettle。
  Future<void> waitForText(WidgetTester tester, String text) async {
    await waitFor(tester, find.text(text), '等待 "$text" 出现超时');
  }

  /// 列表区域（[FolderShelfItem] 行）内的文案。
  ///
  /// 进子文件夹后面包屑（CalmBreadcrumb）会显示当前文件夹名，直接 find.text
  /// 会命中面包屑而不是列表行，所以文件夹行的断言必须限定到列表项子树。
  Finder itemText(String text) => find.descendant(
    of: find.byType(FolderShelfItem),
    matching: find.text(text),
  );

  /// 等列表行文案出现（面包屑里的同名路径段不算）。
  Future<void> waitForItemText(WidgetTester tester, String text) async {
    await waitFor(tester, itemText(text), '等待列表项 "$text" 出现超时');
  }

  /// 等列表行文案消失（load 完成后文件夹行不再出现；面包屑不算）。
  Future<void> waitForItemTextGone(WidgetTester tester, String text) async {
    for (var i = 0; i < 150; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
      await tester.pump();
      if (itemText(text).evaluate().isEmpty) return;
    }
    throw StateError('等待列表项 "$text" 消失超时');
  }

  Future<void> pumpShelf(
    WidgetTester tester, {
    ShelfPageMode mode = ShelfPageMode.favorite,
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
            home: Scaffold(body: FolderShelfPage(mode: mode, isActive: true)),
          ),
        ),
      ),
    );
  }

  /// 取页面内部的 bloc：FolderShelfPage 自己创建 BlocProvider，
  /// 从 BlocConsumer 的 context 向上读。
  FolderShelfBloc shelfBlocOf(WidgetTester tester) {
    final finder = find.byWidgetPredicate(
      (widget) => widget is BlocConsumer<FolderShelfBloc, FolderShelfState>,
    );
    return BlocProvider.of<FolderShelfBloc>(tester.element(finder));
  }

  /// 主列表（GridView / CustomScrollView）的滚动位置；空态/加载态返回 null。
  double? shelfOffset(WidgetTester tester) {
    final finder = find.descendant(
      of: find.byWidgetPredicate(
        (widget) => widget is GridView || widget is CustomScrollView,
      ),
      matching: find.byType(Scrollable),
    );
    if (finder.evaluate().isEmpty) return null;
    return tester.state<ScrollableState>(finder).position.pixels;
  }

  /// 等 bloc 进入某路径且 load 完成（isLoading 结束）。
  Future<void> waitForShelfPath(
    WidgetTester tester,
    bool Function(String path) predicate,
  ) async {
    for (var i = 0; i < 150; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
      await tester.pump();
      final state = shelfBlocOf(tester).state;
      if (!state.isLoading && predicate(state.currentPath)) return;
    }
    throw StateError('等待书架路径超时（当前 "${shelfBlocOf(tester).state.currentPath}"）');
  }

  /// 等列表滚动位置回到 [expected]（帧后恢复是异步的，多推几帧）。
  Future<void> waitForShelfOffset(WidgetTester tester, double expected) async {
    for (var i = 0; i < 100; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      final current = shelfOffset(tester);
      if (current != null && (current - expected).abs() <= 0.5) return;
    }
    throw StateError('等待滚动偏移 $expected 超时（当前 ${shelfOffset(tester)}）');
  }

  /// 当前视口内第一个匹配名称的文件夹行（按名称正则挑一个把名字取出来）。
  /// 缓存区里的行也会被构建，必须按卡片中心是否落在列表视口内过滤。
  String visibleFolderName(WidgetTester tester, RegExp pattern) {
    final viewport = tester.getRect(find.byType(GridView));
    for (final item in tester.widgetList<FolderShelfItem>(
      find.byType(FolderShelfItem),
    )) {
      final name = item.folder.name;
      if (!pattern.hasMatch(name)) continue;
      final rect = tester.getRect(find.byWidget(item));
      if (viewport.contains(rect.center)) return name;
    }
    throw StateError('当前视口内没有文件夹行');
  }

  /// 根目录向下滚动一段，返回停稳后的偏移（必须 > 0）。
  Future<double> scrollRootDown(WidgetTester tester) async {
    await tester.fling(find.byType(GridView), const Offset(0, -1200), 2000);
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    final offset = shelfOffset(tester);
    expect(offset, isNotNull);
    expect(offset!, greaterThan(0));
    return offset;
  }

  /// 建 [count] 个根文件夹（f00/f01...），每个挂一个子文件夹 [childName]。
  Future<void> seedFolders(
    ComicFolderType type,
    int count, {
    String childName = 'inner',
  }) async {
    final prefix = type == ComicFolderType.download ? 'd' : 'f';
    for (var i = 0; i < count; i++) {
      final name = '$prefix${i.toString().padLeft(2, '0')}';
      await ComicFolderService.createFolder('', name, type);
      await ComicFolderService.createFolder('/$name', childName, type);
    }
  }

  testWidgets('长路径自动滚动到当前文件夹', (tester) async {
    const child = 'current > folder';
    final parent = List.filled(80, 'W').join();
    await tester.runAsync(() async {
      const type = ComicFolderType.favorite;
      await ComicFolderService.createFolder('', parent, type);
      await ComicFolderService.createFolder('/$parent', child, type);
    });
    await pumpShelf(tester);
    for (final name in [parent, child]) {
      await waitForItemText(tester, name);
      await tester.tap(itemText(name));
    }
    await waitForShelfPath(tester, (path) => path == '/$parent/$child');
    await tester.pumpAndSettle();
    final label = find.descendant(
      of: find.byType(CalmBreadcrumb),
      matching: find.text(child),
    );
    final viewport = find
        .ancestor(of: label, matching: find.byType(SingleChildScrollView))
        .first;
    final visible = tester.getRect(viewport);
    final target = tester.getRect(label);
    expect(target.left, greaterThanOrEqualTo(visible.left - 1));
    expect(target.right, closeTo(visible.right, 1));
  });

  testWidgets('进两级文件夹后返回逐级回退，到根放行', (tester) async {
    await tester.runAsync(() async {
      final parent = await ComicFolderService.createFolder(
        '',
        'parent',
        ComicFolderType.favorite,
      );
      final all = await database.folders.getAll();
      final parentPath = ComicFolderService.folderPath(
        parent,
        syncIdMap: {for (final f in all) f.syncId: f},
      );
      await ComicFolderService.createFolder(
        parentPath,
        'child',
        ComicFolderType.favorite,
      );
    });

    await pumpShelf(tester);
    await waitForItemText(tester, 'parent');

    // 进 parent，再进 child。
    // 下面全部断言限定在列表行（FolderShelfItem）：进子文件夹后面包屑
    // CalmBreadcrumb 会同时显示当前文件夹名，未限定的 find.text 会误命中。
    await tester.tap(itemText('parent'));
    await waitForItemText(tester, 'child');
    expect(itemText('parent'), findsNothing);

    await tester.tap(itemText('child'));
    // child 为空文件夹：load 完成后文件夹行消失（显示空态）。
    await waitForItemTextGone(tester, 'child');

    // 第一次返回：child -> parent（entry 消费，路由仍在）。
    var consumed = await tester.binding.handlePopRoute();
    expect(consumed, isTrue);
    await waitForItemText(tester, 'child');

    // 第二次返回：parent -> 根。
    consumed = await tester.binding.handlePopRoute();
    expect(consumed, isTrue);
    await waitForItemText(tester, 'parent');

    // 到根：entry 已清，不再拦截，放行给导航（路由本身不被 pop）。
    consumed = await tester.binding.handlePopRoute();
    expect(consumed, isFalse);
    await tester.pump();
    expect(itemText('parent'), findsOneWidget);
    // 放行测试体结束时的 FakeAsync 检查：把一次性 Timer 跑完。
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('根目录直接返回不拦截', (tester) async {
    await tester.runAsync(() async {
      await ComicFolderService.createFolder(
        '',
        'solo',
        ComicFolderType.favorite,
      );
    });

    await pumpShelf(tester);
    await waitForText(tester, 'solo');

    final consumed = await tester.binding.handlePopRoute();
    expect(consumed, isFalse);
    await tester.pump();
    expect(find.text('solo'), findsOneWidget);
    // 放行测试体结束时的 FakeAsync 检查：把一次性 Timer 跑完。
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('进文件夹时列表先回顶再渲染', (tester) async {
    await tester.runAsync(() async {
      for (var i = 0; i < 40; i++) {
        await ComicFolderService.createFolder(
          '',
          'f${i.toString().padLeft(2, '0')}',
          ComicFolderType.favorite,
        );
      }
    });

    await pumpShelf(tester);
    // 默认倒序，最晚建的 f39 在最前（懒加载只渲染可见行，等 f00 必超时）。
    await waitForText(tester, 'f39');

    double offset() => tester
        .state<ScrollableState>(find.byType(Scrollable).first)
        .position
        .pixels;

    // 向下滚一段：offset > 0。fling 有惯性，多推几帧等它停稳再点，
    // 否则 tap 会打偏（hitTestWarning）根本没进文件夹。
    await tester.fling(find.byType(GridView), const Offset(0, -2000), 2000);
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(offset(), greaterThan(0));

    // 点当前可见的任一文件夹：路径变化 → 回顶。
    final visibleName = tester
        .widgetList<Text>(find.byType(Text))
        .map((w) => w.data ?? '')
        .firstWhere((s) => RegExp(r'^f\d\d$').hasMatch(s));
    await tester.tap(find.text(visibleName));
    // 进子文件夹后面包屑仍显示文件夹名，不能用文本消失断言；
    // 等 bloc 路径切过去，再断言已回顶。
    String currentPath() => tester
        .state<ScrollableState>(find.byType(Scrollable).first)
        .context
        .read<FolderShelfBloc>()
        .state
        .currentPath;
    for (var i = 0; i < 150; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
      await tester.pump();
      if (currentPath().isNotEmpty) break;
    }
    expect(currentPath(), isNotEmpty);
    await tester.pump();
    expect(offset(), 0);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('收藏：返回根目录恢复滚动位置，重进子目录回到顶部', (tester) async {
    await tester.runAsync(() async {
      await seedFolders(ComicFolderType.favorite, 40);
    });

    await pumpShelf(tester);
    await waitForText(tester, 'f39');

    final initialOffset = await scrollRootDown(tester);
    expect(initialOffset, greaterThan(0));

    // 视口内挑一个文件夹：卡片都在视口外时 ensureVisible 会把它拉进来。
    final folderName = visibleFolderName(tester, RegExp(r'^f\d\d$'));
    await Scrollable.ensureVisible(
      tester.element(itemText(folderName)),
      duration: Duration.zero,
    );
    await tester.pump();
    final rootOffset = shelfOffset(tester)!;
    expect(rootOffset, greaterThan(0));

    // 进子文件夹：新列表从顶部开始。
    await tester.tap(itemText(folderName));
    await waitForShelfPath(tester, (path) => path == '/$folderName');
    await waitForItemText(tester, 'inner');
    expect(shelfOffset(tester), 0);

    // 系统返回：子目录 -> 根，恢复根目录偏移。
    expect(await tester.binding.handlePopRoute(), isTrue);
    await waitForShelfPath(tester, (path) => path.isEmpty);
    await waitForItemText(tester, folderName);
    await waitForShelfOffset(tester, rootOffset);

    // 再进同一子目录：必须仍然从 0 开始，不能带上次的位置。
    await tester.tap(itemText(folderName));
    await waitForShelfPath(tester, (path) => path == '/$folderName');
    await waitForItemText(tester, 'inner');
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      expect(shelfOffset(tester), 0);
    }
    await tester.pump(const Duration(seconds: 5));
  });

  for (final mode in [ShelfPageMode.favorite, ShelfPageMode.history]) {
    testWidgets('${mode.name} 从多选按钮拖选、回拖和滑动反选', (tester) async {
      final history = mode == ShelfPageMode.history;
      await tester.runAsync(() async {
        if (!history) return seedFolders(ComicFolderType.favorite, 3);
        for (var i = 0; i < 12; i++) {
          await database.histories.put(
            createTestHistory('test:h$i')..comicId = 'h$i',
          );
        }
      });
      await pumpShelf(tester, mode: mode);
      final cards = history
          ? find.byType(ComicSimplifyEntry)
          : find.byType(FolderShelfItem);
      await waitFor(tester, cards, '等待书架卡片');
      final first = tester.getCenter(cards.first);
      final second = tester.getCenter(cards.at(1));
      final bloc = shelfBlocOf(tester);
      final press = await tester.startGesture(first);
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle();
      await press.moveTo(second);
      await press.up();
      await tester.pump();
      expect(bloc.state.selectionMode, isFalse);

      final button = find.text(t.bookshelf.multiSelect).hitTestable().last;
      final drag = await tester.startGesture(tester.getCenter(button));
      await drag.moveTo(second);
      await tester.pump();
      expect(bloc.state.selectedCount, 2);
      await drag.moveTo(first);
      await tester.pump();
      expect(bloc.state.selectedCount, 1);
      await drag.moveTo(second);
      await drag.up();
      await tester.pumpAndSettle();
      expect(bloc.state.selectedCount, 2);
      await tester.dragFrom(first, second - first);
      await tester.pumpAndSettle();
      expect(bloc.state.selectedCount, 0);

      if (history) {
        final nextRow = cards
            .evaluate()
            .map((e) => tester.getCenter(find.byWidget(e.widget)))
            .firstWhere((p) => p.dy > first.dy + 10);
        await tester.dragFrom(
          tester.getTopRight(cards.first) + const Offset(-20, 20),
          Offset(0, nextRow.dy - first.dy),
        );
        await tester.pumpAndSettle();
        expect(bloc.state.selectedCount, greaterThan(2));
        await tester.pump(const Duration(seconds: 5));
      }
    });
  }

  Future<void> tapAndSettle(WidgetTester tester, Finder target) async {
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  Future<void> selectFirstFolder(WidgetTester tester) async {
    await tester.runAsync(() => seedFolders(ComicFolderType.favorite, 2));
    await pumpShelf(tester);
    await waitForItemText(tester, 'f00');
    await tester.longPress(itemText('f00'));
    await tester.pumpAndSettle();
    await tapAndSettle(
      tester,
      find.text(t.bookshelf.multiSelect).hitTestable(),
    );
    expect(shelfBlocOf(tester).state.selectedFolderPaths, {'/f00'});
  }

  Future<void> openFolderAction(WidgetTester tester, String label) async {
    await tapAndSettle(
      tester,
      find.byIcon(Icons.folder_outlined).hitTestable(),
    );
    await tapAndSettle(tester, find.text(label).hitTestable());
  }

  testWidgets('多选创建时从首帧起按写入顺序叠放，飞行不改变封面布局尺寸', (tester) async {
    const keys = {'test:a', 'test:b', 'test:c'};
    await tester.runAsync(() async {
      for (final key in keys) {
        await database.favorites.put(
          createTestFavorite(key)..comicId = key.split(':').last,
        );
        await ComicLinkService.addComic(key, null, ComicFolderType.favorite);
      }
    });
    await pumpShelf(tester);
    final covers = find.byType(CoverWidget);
    await waitFor(tester, covers, '等待漫画加载');
    final bloc = shelfBlocOf(tester);
    bloc.add(const FolderShelfSelectRange({}, keys));
    await tester.pumpAndSettle();
    final starts = [for (var i = 0; i < 3; i++) tester.getCenter(covers.at(i))];
    final top = bloc.state.comics.first.id;
    await openFolderAction(tester, t.bookshelf.newFolder);
    await tester.tap(find.text(t.common.ok).hitTestable());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    final overlay = find.byType(Flow);
    await waitFor(tester, overlay, '等待飞行首帧');
    final layers = tester.widget<Flow>(overlay).children;
    expect(layers, hasLength(3));
    for (var i = 0; i < layers.length; i++) {
      final center = tester.getCenter(find.byWidget(layers[i]));
      expect((center - starts.reversed.elementAt(i)).distance, lessThan(.01));
    }
    final sizes = [
      for (final layer in layers) tester.getSize(find.byWidget(layer)),
    ];

    await tester.pump();
    for (var ms = 0; ms <= 240; ms += 10) {
      if (ms > 0) await tester.pump(const Duration(milliseconds: 10));
      final log = _FlightPaintLog(tester.getSize(overlay), sizes);
      tester.widget<Flow>(overlay).delegate.paintChildren(log);
      final drawn = log.layers;
      expect(drawn.keys, orderedEquals(drawn.keys.toList()..sort()));
      expect(drawn.keys.last, 2);
      if (drawn.length > 1) expect(drawn[2], 1);
      if (ms == 0) expect(drawn.keys, orderedEquals([0, 1, 2]));
      if (ms == 240) expect(drawn.keys, orderedEquals([2]));
    }
    expect(layers.map((layer) => tester.getSize(find.byWidget(layer))), sizes);
    await tester.pumpAndSettle();
    expect(overlay, findsNothing);
    expect(bloc.state.folderCovers.values.single.id, top);
  });

  testWidgets('仅点叉号移除待添加项，补选后创建并保留子目录', (tester) async {
    await selectFirstFolder(tester);
    await openFolderAction(tester, t.bookshelf.newFolder);
    expect(itemText(t.bookshelf.folderActions), findsOneWidget);
    await tester.enterText(find.byType(EditableText), 'group');
    await tester.pump();
    expect(itemText('group'), findsOneWidget);
    expect(
      tester.getBottomLeft(itemText('group')).dy,
      lessThan(tester.getTopLeft(find.byType(EditableText)).dy),
    );
    expect(find.byIcon(Icons.add_rounded).hitTestable(), findsNothing);
    final pending = find.byTooltip('f00').hitTestable();
    await tapAndSettle(tester, pending.last);
    expect(pending, findsOneWidget);
    await tapAndSettle(
      tester,
      find.descendant(of: pending, matching: find.byIcon(Icons.close)),
    );
    expect(pending, findsNothing);
    await tapAndSettle(
      tester,
      find.byTooltip(t.bookshelf.addItems).hitTestable(),
    );
    for (final name in ['f00', 'f01']) {
      await tapAndSettle(tester, find.byTooltip(name).hitTestable().last);
    }
    await tapAndSettle(tester, find.text(t.common.ok).hitTestable());
    await waitForItemText(tester, 'group');
    await tester.pumpAndSettle();
    expect(shelfBlocOf(tester).state.selectionMode, isFalse);
    await tester.runAsync(() async {
      for (final folder in ['f00', 'f01']) {
        expect(
          await ComicFolderService.folderSyncIdByPath(
            '/group/$folder/inner',
            ComicFolderType.favorite,
          ),
          isNotNull,
        );
      }
    });
  });

  testWidgets('移动目标进入和返回时淡入，取消不改变选择', (tester) async {
    await selectFirstFolder(tester);
    await openFolderAction(tester, t.bookshelf.moveTo);
    await waitFor(tester, find.byTooltip('/f01'), '等待目标卡片');
    await tester.pumpAndSettle();
    expect(itemText('f01').hitTestable(), findsOneWidget);
    await tester.tap(find.byTooltip('/f01'));
    await tester.pump();
    final breadcrumb = find.byType(CalmBreadcrumb);
    final fade = find.ancestor(
      of: breadcrumb,
      matching: find.byType(FadeTransition),
    );
    final opacity = tester.widget<FadeTransition>(fade.first).opacity;
    expect(find.byTooltip('/f01'), findsNothing);
    expect(opacity.value, 0);
    await tester.pump(const Duration(milliseconds: 60));
    expect(opacity.value, inExclusiveRange(0, 1));
    await tester.pump(const Duration(milliseconds: 60));
    expect(opacity.value, 1);
    expect(itemText('inner').hitTestable(), findsOneWidget);
    await tester.tap(
      find.descendant(of: breadcrumb, matching: find.text(t.common.root)),
    );
    await tester.pump();
    expect(opacity.value, 0);
    await tester.pumpAndSettle();
    expect(opacity.value, 1);
    expect(find.byTooltip('/f01'), findsOneWidget);
    await tester.tap(find.text(t.common.cancel).hitTestable());
    await tester.pumpAndSettle();
    expect(shelfBlocOf(tester).state.selectedFolderPaths, {'/f00'});
  });

  testWidgets('普通创建留空自动避开同名文件夹', (tester) async {
    await tester.runAsync(() async {
      for (final name in ['文件夹', '文件夹 (2)']) {
        await ComicFolderService.createFolder(
          '',
          name,
          ComicFolderType.favorite,
        );
      }
    });
    await pumpShelf(tester);
    await waitForItemText(tester, '文件夹');
    await tapAndSettle(tester, find.text(t.common.more));
    await tapAndSettle(tester, find.text(t.bookshelf.newFolder).hitTestable());
    final changes = <FolderShelfState>[];
    final subscription = shelfBlocOf(tester).stream.listen(changes.add);
    addTearDown(subscription.cancel);
    expect(itemText('文件夹 (3)'), findsOneWidget);
    expect(find.byTooltip(t.bookshelf.addItems), findsNothing);
    await tapAndSettle(tester, find.text(t.common.ok).hitTestable());
    await waitForItemText(tester, '文件夹 (3)');
    await tester.pumpAndSettle();
    expect(changes.any((state) => state.isLoading), isFalse);
  });

  testWidgets('空文件夹可关闭多选并返回上一级', (tester) async {
    await tester.runAsync(
      () => ComicFolderService.createFolder(
        '',
        'empty',
        ComicFolderType.favorite,
      ),
    );
    await pumpShelf(tester);
    await waitForItemText(tester, 'empty');
    await tester.tap(itemText('empty'));
    await waitForText(tester, t.comicList.nothingHere);

    await tester.tap(find.text(t.common.more));
    await tester.pumpAndSettle();
    await tester.tap(find.text(t.bookshelf.multiSelect));
    await tester.pumpAndSettle();
    expect(shelfBlocOf(tester).state.selectionMode, isTrue);
    await tester.tap(find.byIcon(Icons.close_rounded).hitTestable());
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.arrow_back_rounded).hitTestable());
    await waitForItemText(tester, 'empty');
    expect(shelfBlocOf(tester).state.isRoot, isTrue);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('多选操作条抬到悬浮底栏之上，不被遮挡', (tester) async {
    await tester.runAsync(() async {
      await database.favorites.put(createTestFavorite('test:c1'));
      await ComicLinkService.addComic(
        'test:c1',
        null,
        ComicFolderType.favorite,
      );
    });

    await LocaleSettings.setLocale(AppLocale.zhCn);
    addTearDown(() => LocaleSettings.useDeviceLocale());
    resetGlobalSettingForTest();
    // 用真实 MobileTabScaffold：底栏 extendBody + _TabNavigator 移除底部
    // 安全区，正是操作条先前被盖住的现场。
    await tester.pumpWidget(
      ProviderScope(
        child: MultiBlocProvider(
          providers: [
            BlocProvider<BookshelfSearchCubit>(
              create: (_) => BookshelfSearchCubit(),
            ),
          ],
          child: MaterialApp(
            home: MobileTabScaffold(
              pages: [
                FolderShelfPage(mode: ShelfPageMode.favorite, isActive: true),
              ],
              items: const [
                CalmNavItem(
                  icon: Icons.adjust,
                  activeIcon: Icons.circle,
                  label: '导航',
                ),
              ],
              index: 0,
              onChanged: (_) {},
              exitOnBack: false,
            ),
          ),
        ),
      ),
    );

    final bloc = shelfBlocOf(tester);
    for (var i = 0; i < 150; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
      await tester.pump();
      if (!bloc.state.isLoading && bloc.state.comics.length == 1) break;
    }
    expect(bloc.state.comics.length, 1);

    bloc.add(const FolderShelfToggleComicSelection('test:c1'));
    await waitFor(tester, find.byType(CalmBatchActionBar), '多选操作条出现');
    await tester.pump(const Duration(milliseconds: 300));

    final barRect = tester.getRect(find.byType(CalmBatchActionBar));
    // 操作条必须整体停在底栏胶囊（图标所在区域）之上。
    // 浮动导航用同位置的底层和裁切前景绘制图标。
    final navIconTop = tester.getTopLeft(find.byIcon(Icons.circle).first).dy;
    expect(barRect.bottom, lessThan(navIconTop));
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('收藏：从空文件夹返回也恢复根目录滚动位置', (tester) async {
    await tester.runAsync(() async {
      for (var i = 0; i < 40; i++) {
        await ComicFolderService.createFolder(
          '',
          'f${i.toString().padLeft(2, '0')}',
          ComicFolderType.favorite,
        );
      }
      // empty 建得最晚 → 倒序排在最顶，滚动后在视口外，直接发事件进入。
      await ComicFolderService.createFolder(
        '',
        'empty',
        ComicFolderType.favorite,
      );
    });

    await pumpShelf(tester);
    await waitForText(tester, 'f39');
    final rootOffset = await scrollRootDown(tester);

    shelfBlocOf(tester).add(const FolderShelfEnterFolder('/empty'));
    await waitForShelfPath(tester, (path) => path == '/empty');
    // 空文件夹是空态单列滚动视图，不挂主列表控制器。
    expect(shelfOffset(tester), isNull);

    expect(await tester.binding.handlePopRoute(), isTrue);
    await waitForShelfPath(tester, (path) => path.isEmpty);
    await waitForShelfOffset(tester, rootOffset);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('下载：面包屑返回与 GoBack 都恢复根目录滚动位置', (tester) async {
    await tester.runAsync(() async {
      await seedFolders(ComicFolderType.download, 40, childName: 'sub');
    });

    await pumpShelf(tester, mode: ShelfPageMode.download);
    await waitForText(tester, 'd39');

    final initialOffset = await scrollRootDown(tester);
    expect(initialOffset, greaterThan(0));

    final folderName = visibleFolderName(tester, RegExp(r'^d\d\d?$'));
    await Scrollable.ensureVisible(
      tester.element(itemText(folderName)),
      duration: Duration.zero,
    );
    await tester.pump();
    final rootOffset = shelfOffset(tester)!;
    expect(rootOffset, greaterThan(0));

    // 面包屑返回按钮：GoBack 回根并恢复。
    await tester.tap(itemText(folderName));
    await waitForShelfPath(tester, (path) => path == '/$folderName');
    await waitForItemText(tester, 'sub');
    expect(shelfOffset(tester), 0);
    // 面包屑滑入动画 220ms，等它停稳再点。
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byIcon(Icons.arrow_back_rounded));
    await waitForShelfPath(tester, (path) => path.isEmpty);
    await waitForShelfOffset(tester, rootOffset);

    // 再进一次，直接发 GoBack 事件：同样恢复。
    await tester.tap(itemText(folderName));
    await waitForShelfPath(tester, (path) => path == '/$folderName');
    await waitForItemText(tester, 'sub');
    shelfBlocOf(tester).add(const FolderShelfGoBack());
    await waitForShelfPath(tester, (path) => path.isEmpty);
    await waitForShelfOffset(tester, rootOffset);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('多级目录：逐级返回分别恢复各级滚动位置', (tester) async {
    await tester.runAsync(() async {
      // parent 先建 → 倒序排在最后一行，滚到底才可见。
      await ComicFolderService.createFolder(
        '',
        'parent',
        ComicFolderType.favorite,
      );
      for (var i = 0; i < 30; i++) {
        await ComicFolderService.createFolder(
          '',
          'f${i.toString().padLeft(2, '0')}',
          ComicFolderType.favorite,
        );
      }
      for (var i = 0; i < 30; i++) {
        await ComicFolderService.createFolder(
          '/parent',
          'c${i.toString().padLeft(2, '0')}',
          ComicFolderType.favorite,
        );
      }
    });

    await pumpShelf(tester);
    await waitForText(tester, 'f29');

    // 根目录滚到底，parent 是最后一行。
    await tester.fling(find.byType(GridView), const Offset(0, -4000), 3000);
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    if (itemText('parent').evaluate().isEmpty) {
      await tester.fling(find.byType(GridView), const Offset(0, -2000), 2000);
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }
    await Scrollable.ensureVisible(
      tester.element(itemText('parent')),
      duration: Duration.zero,
    );
    await tester.pump();
    final rootOffset = shelfOffset(tester)!;
    expect(rootOffset, greaterThan(0));

    // 进 parent：从顶部开始，随后在 parent 内向下滚动。
    await tester.tap(itemText('parent'));
    await waitForShelfPath(tester, (path) => path == '/parent');
    await waitForItemText(tester, 'c29');
    expect(shelfOffset(tester), 0);

    await tester.fling(find.byType(GridView), const Offset(0, -800), 2000);
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    final childName = visibleFolderName(tester, RegExp(r'^c\d\d$'));
    await Scrollable.ensureVisible(
      tester.element(itemText(childName)),
      duration: Duration.zero,
    );
    await tester.pump();
    final parentOffset = shelfOffset(tester)!;
    expect(parentOffset, greaterThan(0));

    // 进子目录（空文件夹）。
    await tester.tap(itemText(childName));
    await waitForShelfPath(tester, (path) => path == '/parent/$childName');
    expect(shelfOffset(tester), isNull);

    // 子目录 -> parent：恢复 parent 偏移。
    expect(await tester.binding.handlePopRoute(), isTrue);
    await waitForShelfPath(tester, (path) => path == '/parent');
    await waitForShelfOffset(tester, parentOffset);

    // parent -> 根：恢复根目录偏移。
    expect(await tester.binding.handlePopRoute(), isTrue);
    await waitForShelfPath(tester, (path) => path.isEmpty);
    await waitForShelfOffset(tester, rootOffset);
    await tester.pump(const Duration(seconds: 5));
  });
}
