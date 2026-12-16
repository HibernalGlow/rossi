import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/object_box/model.dart';
import 'package:zephyr/page/bookshelf/widgets/folder_shelf_item.dart';
import 'package:zephyr/type/enum.dart';
import 'package:venire_design_system/venire_design_system.dart';
import 'package:zephyr/widgets/comic_entry/comic_entry.dart';
import 'package:zephyr/widgets/comic_entry/models/models.dart';
import 'package:zephyr/widgets/comic_simplify_entry/comic_simplify_entry.dart';
import 'package:zephyr/widgets/comic_simplify_entry/comic_simplify_entry_info.dart';

ComicSimplifyEntryInfo _comicInfo() {
  return const ComicSimplifyEntryInfo(
    title: '测试漫画',
    id: 'comic_1',
    fileServer: 'https://example.com',
    path: '/cover.jpg',
    pictureType: PictureType.cover,
    source: 'test',
    from: 'test',
    author: '作者',
    metadata: ['完结'],
  );
}

ComicFolder _folder() {
  return ComicFolder(
    id: 1,
    syncId: 'folder_1',
    uniqueKey: '|测试文件夹|favorite',
    name: '测试文件夹',
    typeData: 'favorite',
    versionVector: const {'local': 1},
    createdAt: 0,
    updatedAt: 0,
  );
}

UnifiedComicListItem _unifiedItem() {
  return const UnifiedComicListItem(
    source: 'test',
    id: 'comic_1',
    title: '测试漫画',
    subtitle: '作者',
    finished: true,
    likesCount: 10,
    viewsCount: 20,
    updatedAt: '2026-01-01',
    cover: UnifiedComicCover(
      id: 'cover_1',
      url: 'https://example.com',
      path: '/cover.jpg',
      extern: <String, dynamic>{},
    ),
    metadata: <UnifiedComicMetadata>[],
    raw: <String, dynamic>{},
    extern: <String, dynamic>{},
  );
}

List<BoxDecoration> _shadowDecorationsOf(WidgetTester tester, Finder root) {
  final containers = tester.widgetList<Container>(
    find.descendant(of: root, matching: find.byType(Container)),
  );
  final animated = tester.widgetList<AnimatedContainer>(
    find.descendant(of: root, matching: find.byType(AnimatedContainer)),
  );
  final result = <BoxDecoration>[];
  for (final widget in containers) {
    final decoration = widget.decoration;
    if (decoration is BoxDecoration &&
        decoration.boxShadow != null &&
        decoration.boxShadow!.isNotEmpty) {
      result.add(decoration);
    }
  }
  for (final widget in animated) {
    final decoration = widget.decoration;
    if (decoration is BoxDecoration &&
        decoration.boxShadow != null &&
        decoration.boxShadow!.isNotEmpty) {
      result.add(decoration);
    }
  }
  return result;
}

void main() {
  testWidgets('简略与详情模式下的漫画卡片与文件夹均有非空投影', (tester) async {
    final comic = _comicInfo();
    final folder = _folder();

    await tester.pumpWidget(
      MaterialApp(
        theme: CalmTheme.build(brightness: Brightness.light),
        home: Scaffold(
          body: SingleChildScrollView(
            child: Column(
              children: [
                SizedBox(
                  width: 150,
                  child: ComicSimplifyEntry(
                    info: comic,
                    type: ComicEntryType.normal,
                    detailed: false,
                  ),
                ),
                SizedBox(
                  width: 360,
                  child: ComicSimplifyEntry(
                    info: comic,
                    type: ComicEntryType.normal,
                    detailed: true,
                  ),
                ),
                SizedBox(
                  width: 150,
                  child: FolderShelfItem(folder: folder, detailed: false),
                ),
                SizedBox(
                  width: 360,
                  child: FolderShelfItem(folder: folder, detailed: true),
                ),
                ComicFixedSizeHorizontalList(entries: [comic], itemWidth: 120),
                ComicEntryWidget(comic: _unifiedItem()),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(
      _shadowDecorationsOf(
        tester,
        find.byWidgetPredicate((w) => w is ComicSimplifyEntry && !w.detailed),
      ),
      isNotEmpty,
    );
    expect(
      _shadowDecorationsOf(
        tester,
        find.byWidgetPredicate((w) => w is ComicSimplifyEntry && w.detailed),
      ),
      isNotEmpty,
    );
    expect(
      _shadowDecorationsOf(
        tester,
        find.byWidgetPredicate((w) => w is FolderShelfItem && !w.detailed),
      ),
      isNotEmpty,
    );
    expect(
      _shadowDecorationsOf(
        tester,
        find.byWidgetPredicate((w) => w is FolderShelfItem && w.detailed),
      ),
      isNotEmpty,
    );
    expect(
      _shadowDecorationsOf(tester, find.byType(ComicFixedSizeHorizontalList)),
      isNotEmpty,
    );
    expect(
      _shadowDecorationsOf(tester, find.byType(ComicEntryWidget)),
      isNotEmpty,
    );
  });

  testWidgets('深色模式下投影强度高于浅色模式以保证可见性', (tester) async {
    late List<BoxShadow> lightShadows;
    late List<BoxShadow> darkShadows;

    await tester.pumpWidget(
      MaterialApp(
        key: UniqueKey(),
        theme: CalmTheme.build(brightness: Brightness.light),
        home: Builder(
          builder: (context) {
            lightShadows = buildComicCardShadow(context);
            return const SizedBox.shrink();
          },
        ),
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        key: UniqueKey(),
        theme: CalmTheme.build(brightness: Brightness.dark),
        home: Builder(
          builder: (context) {
            darkShadows = buildComicCardShadow(context);
            return const SizedBox.shrink();
          },
        ),
      ),
    );

    expect(darkShadows.first.color.a, greaterThan(lightShadows.first.color.a));
  });
}
