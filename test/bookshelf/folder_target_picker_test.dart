import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/object_box/model.dart';
import 'package:zephyr/page/bookshelf/widgets/folder_target_picker.dart';
import 'package:zephyr/type/enum.dart';
import 'package:venire_design_system/venire_design_system.dart';
import 'package:zephyr/widgets/comic_simplify_entry/comic_simplify_entry_info.dart';
import 'package:zephyr/widgets/comic_simplify_entry/cover.dart';

ComicFolder _folder(
  String syncId,
  String name, {
  String? parentSyncId,
  int createdAt = 0,
}) {
  return ComicFolder(
    syncId: syncId,
    parentSyncId: parentSyncId,
    uniqueKey: '$parentSyncId|$name|favorite',
    name: name,
    typeData: ComicFolderType.favorite.name,
    versionVector: const <String, int>{'test': 1},
    createdAt: createdAt,
    updatedAt: createdAt,
  );
}

ComicSimplifyEntryInfo _cover(String id, String path) {
  return ComicSimplifyEntryInfo(
    title: 'Cover $id',
    id: id,
    fileServer: '',
    path: path,
    pictureType: PictureType.cover,
    from: 'test',
  );
}

void main() {
  test('buildFolderForest preserves database order among siblings', () {
    final forest = buildFolderForest([
      _folder('new', '新建文件夹', createdAt: 30),
      _folder('old', '旧文件夹', createdAt: 10),
      _folder('mid', '中间文件夹', createdAt: 20),
    ]);

    expect(forest.map((node) => node.folder.syncId), ['new', 'old', 'mid']);
  });

  test(
    'buildFolderForest applies remembered path sort direction when supplied',
    () {
      final folders = [
        _folder('b', 'B', createdAt: 20),
        _folder('a', 'A', createdAt: 10),
      ];

      final ascending = buildFolderForest(
        folders,
        pathMap: const {'a': '/A', 'b': '/B'},
        sortAscending: true,
      );
      final descending = buildFolderForest(
        folders,
        pathMap: const {'a': '/A', 'b': '/B'},
        sortAscending: false,
      );

      expect(ascending.map((node) => node.folder.syncId), ['a', 'b']);
      expect(descending.map((node) => node.folder.syncId), ['b', 'a']);
    },
  );

  test('child listed before its parent is still nested under it', () {
    final forest = buildFolderForest([
      // 子文件夹创建时间晚于父级，降序排列时会先出现。
      _folder('child', '子文件夹', parentSyncId: 'parent', createdAt: 20),
      _folder('parent', '父文件夹', createdAt: 10),
    ]);

    expect(forest.map((node) => node.folder.syncId), ['parent']);
    expect(forest.single.children.map((node) => node.folder.syncId), ['child']);
  });

  test('orphan folder without a parent falls back to root', () {
    final forest = buildFolderForest([
      _folder('orphan', '孤儿文件夹', parentSyncId: 'missing', createdAt: 20),
    ]);

    expect(forest.map((node) => node.folder.syncId), ['orphan']);
  });

  group('showFolderTargetPicker widget', () {
    setUp(() async {
      await LocaleSettings.setLocale(AppLocale.zhCn);
      addTearDown(LocaleSettings.useDeviceLocale);
    });

    Future<Set<String>?> openPicker(
      WidgetTester tester, {
      required List<ComicFolder> folders,
      Map<String, ComicSimplifyEntryInfo> folderCovers = const {},
      bool multiSelect = true,
    }) async {
      Set<String>? picked;
      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () async {
                    picked = await showFolderTargetPicker(
                      context,
                      type: ComicFolderType.favorite,
                      multiSelect: multiSelect,
                      allowCreateFolder: false,
                      initialFolders: folders,
                      initialFolderCovers: folderCovers,
                    );
                  },
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      return picked;
    }

    testWidgets('弹窗展示文件夹封面缩略图与默认图标回退', (tester) async {
      final folders = [
        _folder('f1', '有封面文件夹', createdAt: 20),
        _folder('f2', '无封面文件夹', createdAt: 10),
      ];
      final covers = {'f1': _cover('c1', 'folder-cover.jpg')};

      await openPicker(tester, folders: folders, folderCovers: covers);

      expect(find.text('有封面文件夹'), findsOneWidget);
      expect(find.text('无封面文件夹'), findsOneWidget);

      final coverWidgets = tester
          .widgetList<CoverWidget>(find.byType(CoverWidget))
          .toList();
      expect(coverWidgets, hasLength(1));
      expect(coverWidgets.single.path, 'folder-cover.jpg');
      expect(find.byIcon(Icons.folder_rounded), findsOneWidget);
    });

    testWidgets('新建文件夹入口位于根目录行右侧', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () => showFolderTargetPicker(
                    context,
                    type: ComicFolderType.favorite,
                    allowCreateFolder: true,
                    initialFolders: [_folder('f1', '文件夹', createdAt: 10)],
                    initialFolderCovers: const {},
                  ),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      final rootTile = find.byWidgetPredicate(
        (w) => w is CalmListTile && w.title == t.common.root,
      );
      expect(rootTile, findsOneWidget);
      expect(
        find.descendant(
          of: rootTile,
          matching: find.byIcon(Icons.create_new_folder_outlined),
        ),
        findsOneWidget,
      );
      // 原先列表上方的独立「新建收藏夹」按钮已移除。
      expect(
        find.widgetWithText(CalmButton, t.bookshelf.createFolder),
        findsNothing,
      );
    });

    testWidgets('搜索框按名称与路径过滤文件夹，支持空结果提示与选择确认', (tester) async {
      final folders = [
        _folder('p1', '日本', createdAt: 30),
        _folder('c1', '社团A', parentSyncId: 'p1', createdAt: 20),
        _folder('p2', '欧美', createdAt: 10),
      ];

      Set<String>? picked;
      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () async {
                    picked = await showFolderTargetPicker(
                      context,
                      type: ComicFolderType.favorite,
                      multiSelect: true,
                      allowCreateFolder: false,
                      initialFolders: folders,
                      initialFolderCovers: const {},
                    );
                  },
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      // 默认树形模式下子文件夹未展开，只显示顶层目录与根目录。
      expect(find.text(t.common.root), findsOneWidget);
      expect(find.text('日本'), findsOneWidget);
      expect(find.text('欧美'), findsOneWidget);
      expect(find.text('社团A'), findsNothing);

      // 搜索子文件夹名称：平铺命中并显示父路径副标题。
      await tester.enterText(find.byType(CalmTextField), '社团');
      await tester.pumpAndSettle();

      expect(find.text('社团A'), findsOneWidget);
      expect(find.text('/日本'), findsOneWidget);
      expect(find.text('欧美'), findsNothing);
      expect(find.text(t.common.root), findsNothing);

      // 搜索不存在的关键词显示空结果提示。
      await tester.enterText(find.byType(CalmTextField), '不存在');
      await tester.pumpAndSettle();
      expect(find.text(t.bookshelf.noMatchingFolder), findsOneWidget);

      // 按路径过滤命中后勾选并确认返回完整路径。
      await tester.enterText(find.byType(CalmTextField), '日本/社团');
      await tester.pumpAndSettle();
      await tester.tap(find.text('社团A'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(CalmButton, t.common.ok));
      await tester.pumpAndSettle();

      expect(picked, equals({'/日本/社团A'}));
    });
  });
}
