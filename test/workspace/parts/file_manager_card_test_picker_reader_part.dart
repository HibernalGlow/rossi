part of '../file_manager_card_test.dart';

/// Task 3.8：文件卡片选择并先交给旧 Reader 的交接、穿透/强制进目录、归档、相邻书与原位置恢复。
void _pickerReaderTests(_FileManagerApi Function() getApi) {
  testWidgets('图片选择把指定图片与相邻书上下文交给旧 Reader，退出后恢复原位置', (tester) async {
    final api = getApi();
    const navJson = '{"books":["/books","/books2"],"currentIndex":0}';
    api.snapshot = _snapshot(
      entries: [
        _entry('skip.cbz'),
        _entry('01.png', image: true),
        _entry('02.png', image: true),
      ],
    );
    api.openEntryOpenedPath = '/books';
    api.openEntryBookNavigationJson = navJson;
    final host = await _pumpCardWithRouter(
      tester,
      width: 700,
      picker: (
        context, {
        required images,
        checkAccess,
        required revision,
        required title,
        required cancel,
      }) async => 2,
    );
    const pickKey = ValueKey('rossi.pick-image');
    await tester.tap(find.byKey(pickKey));
    await tester.pumpAndSettle();

    expect(host.launched, hasLength(1));
    final args = host.launched.single;
    expect(args.comicId, '/books');
    expect(args.from, 'local_file_manager');
    expect(
      args.chapterExtern[LocalBookNavigationController.entryHintKey],
      '02.png',
    );
    expect(
      args.chapterExtern[LocalBookNavigationController.contextKey],
      navJson,
    );

    await tester.tap(find.byKey(const ValueKey('test-reader-close')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('file-manager-breadcrumb:/books')),
      findsOneWidget,
    );
    expect(tester.widget<TextButton>(find.byKey(pickKey)).onPressed, isNotNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('归档双击交给旧 Reader 且不带散图提示，退出后恢复原位置', (tester) async {
    final api = getApi();
    const navJson =
        '{"books":["/books/book.cbz","/books/book2.cbz"],"currentIndex":0}';
    api.openArchiveOpenedPath = '/books/book.cbz';
    api.openArchiveBookNavigationJson = navJson;
    final host = await _pumpCardWithRouter(tester, width: 700);

    await tester.tap(find.text('book.cbz'));
    await tester.pump(const Duration(milliseconds: 70));
    await tester.tap(find.text('book.cbz'));
    await tester.pumpAndSettle();

    expect(host.launched, hasLength(1));
    final args = host.launched.single;
    expect(args.comicId, '/books/book.cbz');
    expect(args.from, 'local_file_manager');
    expect(
      args.chapterExtern[LocalBookNavigationController.entryHintKey],
      isNull,
    );
    expect(
      args.chapterExtern[LocalBookNavigationController.contextKey],
      navJson,
    );

    await tester.tap(find.byKey(const ValueKey('test-reader-close')));
    await tester.pumpAndSettle();
    expect(find.text('book.cbz'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('穿透文件夹单击交给旧 Reader，双击强制进目录且不触发 Reader', (tester) async {
    final api = getApi();
    const navJson =
        '{"books":["/books/series/vol1","/books/series/vol2"],"currentIndex":0}';
    api.snapshot = _snapshot(folderPenetratable: true);
    api.openEntryOpenedPath = '/books/series/vol1';
    api.openEntryBookNavigationJson = navJson;
    final host = await _pumpCardWithRouter(tester, width: 700);
    final folder = find.text('series with a long name');

    // 双击：强制进目录，不打开 Reader
    await tester.tap(folder);
    await tester.pump(const Duration(milliseconds: 70));
    await tester.tap(folder);
    await tester.pumpAndSettle();
    expect(host.launched, isEmpty);

    // 单击：穿透打开书籍并带上相邻书上下文
    await tester.tap(folder);
    await tester.pumpAndSettle(const Duration(milliseconds: 400));
    expect(host.launched, hasLength(1));
    expect(host.launched.single.comicId, '/books/series/vol1');
    expect(
      host.launched.single.chapterExtern[
          LocalBookNavigationController.contextKey],
      navJson,
    );

    await tester.tap(find.byKey(const ValueKey('test-reader-close')));
    await tester.pumpAndSettle();
    expect(find.text('series with a long name'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
