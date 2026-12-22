import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/object_box/model.dart';
import 'package:zephyr/page/bookshelf/widgets/folder_order_dialog.dart';
import 'package:zephyr/ui/ui.dart';

ComicFolder _folder(
  String syncId,
  String name, {
  int? sortOrder,
  int createdAt = 0,
}) {
  return ComicFolder(
    syncId: syncId,
    uniqueKey: '|$name|favorite',
    name: name,
    typeData: ComicFolderType.favorite.name,
    versionVector: const <String, int>{'test': 1},
    createdAt: createdAt,
    updatedAt: createdAt,
    sortOrder: sortOrder,
  );
}

void main() {
  setUp(() async {
    await LocaleSettings.setLocale(AppLocale.zhCn);
    addTearDown(LocaleSettings.useDeviceLocale);
  });

  Future<FolderOrderResult?> openDialog(
    WidgetTester tester, {
    required List<ComicFolder> folders,
    required Future<void> Function() interact,
    Map<String, int> counts = const <String, int>{},
  }) async {
    FolderOrderResult? result;
    await tester.pumpWidget(
      MaterialApp(
        key: UniqueKey(),
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () async {
                  result = await showFolderOrderDialog(
                    context,
                    folders: folders,
                    currentPath: '',
                    subtitle: '收藏',
                    folderComicCounts: counts,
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
    await interact();
    await tester.pumpAndSettle();
    return result;
  }

  testWidgets(
    'pin to top reorders folders and apply returns new syncId order',
    (tester) async {
      final result = await openDialog(
        tester,
        folders: [
          _folder('f1', '收藏夹 A'),
          _folder('f2', '收藏夹 B'),
          _folder('f3', '收藏夹 C'),
        ],
        counts: const <String, int>{'/收藏夹 A': 3, '/收藏夹 C': 5},
        interact: () async {
          expect(find.text('收藏夹 A'), findsOneWidget);
          expect(find.text('收藏夹 B'), findsOneWidget);
          expect(find.text('收藏夹 C'), findsOneWidget);
          expect(find.text('3 本'), findsOneWidget);
          expect(find.text('5 本'), findsOneWidget);

          // 尚未设置自定义顺序且未改动时，「恢复默认」按钮不可点击。
          final resetButtonBefore = tester.widget<CalmButton>(
            find.widgetWithText(CalmButton, t.bookshelf.resetFolderOrder),
          );
          expect(resetButtonBefore.onPressed, isNull);

          // 第 0 行没有置顶按钮，第 1/2 行各有一个，点击最后一个把「收藏夹 C」置顶。
          final pinButtons = find.byIcon(Icons.vertical_align_top_rounded);
          expect(pinButtons, findsNWidgets(2));
          await tester.tap(pinButtons.last);
          await tester.pumpAndSettle();

          await tester.tap(find.text(t.common.apply));
        },
      );

      expect(result, isA<FolderOrderApply>());
      expect((result as FolderOrderApply).orderedSyncIds, ['f3', 'f1', 'f2']);
    },
  );

  testWidgets(
    'reset button enabled when custom sortOrder exists and returns reset',
    (tester) async {
      final result = await openDialog(
        tester,
        folders: [
          _folder('f1', '收藏夹 A', sortOrder: 0),
          _folder('f2', '收藏夹 B', sortOrder: 1),
        ],
        interact: () async {
          final resetButton = tester.widget<CalmButton>(
            find.widgetWithText(CalmButton, t.bookshelf.resetFolderOrder),
          );
          expect(resetButton.onPressed, isNotNull);

          await tester.tap(find.text(t.bookshelf.resetFolderOrder));
        },
      );

      expect(result, isA<FolderOrderReset>());
    },
  );

  testWidgets('cancel returns null', (tester) async {
    final result = await openDialog(
      tester,
      folders: [_folder('f1', '收藏夹 A'), _folder('f2', '收藏夹 B')],
      interact: () async {
        await tester.tap(find.text(t.common.cancel));
      },
    );

    expect(result, isNull);
  });
}
