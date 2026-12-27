import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zephyr/main.dart' show database;
import 'package:zephyr/page/comic_read/method/local_read_source_adapter.dart';
import 'package:zephyr/reader/local_page_source.dart';
import 'package:zephyr/reader/page_source.dart';
import 'package:zephyr/service/reader/reader_history_service.dart';
import 'package:zephyr/service/reader/reader_local_copy_preference.dart';
import 'package:zephyr/util/storage/get_path.dart';

import '../test_helper.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('plugins.flutter.io/path_provider');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late Directory root;
  late Directory cache;
  late Directory book;
  late File page;

  setUpAll(TestDatabaseHelper.setUpTestDatabase);
  tearDownAll(TestDatabaseHelper.tearDownTestDatabase);
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    ReaderLocalCopyPreference.resetForTest();
    root = await Directory(TestDatabaseHelper.tempPath).createTemp('local-');
    cache = await Directory(p.join(root.path, 'cache')).create();
    debugCacheRootPath = cache.path;
    messenger.setMockMethodCallHandler(channel, (_) async => cache.path);
    book = await Directory(p.join(root.path, '原书')).create();
    page = await File('rust/wulfperl/tests/data/avif/420-limited-1.avif')
        .copy(p.join(book.path, '2.avif'));
    await page.copy(p.join(book.path, '10.avif'));
  });

  tearDown(() async {
    await LocalReadSession.instance.dispose();
    messenger.setMockMethodCallHandler(channel, null);
    debugCacheRootPath = null;
    await root.delete(recursive: true);
  });

  Future<PageSource> open(
    String path, {
    bool enabled = true,
    Directory? destination,
  }) async {
    final opened = await LocalPageSource.openForReading(
      path,
      copyToInternal: enabled,
      cancelled: () => false,
      cacheRoot: destination ?? cache,
    ) as PageSourceOpened;
    addTearDown(opened.source.close);
    return opened.source;
  }

  test('默认使用内置盘副本并保留原书标识、封面和历史键，手动关闭后重开直接读取', () async {
    await ReaderLocalCopyPreference.ensureLoaded();
    expect(ReaderLocalCopyPreference.enabled.value, isTrue);
    final direct = await open(book.path, enabled: false);
    expect(direct.rasterTargetFor(0)!.path, book.path);
    expect(await cache.list().isEmpty, isTrue);
    ReaderLocalCopyPreference.resetForTest();
    final info = await getLocalComicEpInfo(book.path);
    final source = LocalReadSession.instance.currentSource!;
    final copy = source.rasterTargetFor(0)!.path;
    expect(p.isWithin(cache.path, copy), isTrue);
    expect(source.path, book.path);
    expect(
      (source as LocalPageSource).translationCacheScope,
      (direct as LocalPageSource).translationCacheScope,
    );
    expect(info.epId, book.path);
    expect(
      info.docs.every(
        (doc) =>
            doc.fileServer == book.path &&
            doc.storageChapterId == book.path &&
            doc.extern['localPath'] == book.path,
      ),
      isTrue,
    );
    expect(await ensureLocalComicCover(book.path), page.path);
    final history = ReaderHistoryService();
    await history.loadHistory(
      source: 'local',
      comicId: book.path,
      comicInfo: book.path,
    );
    history.markLoaded();
    history.startPeriodicSave(
      () => HistorySnapshot(pageIndex: 3, chapterOrder: 0, epInfo: info),
    );
    await history.stop();
    await LocalReadSession.instance.dispose(expectedPath: book.path);
    expect(await Directory(copy).exists(), isFalse);
    expect(
      (await database.histories.getByKey('local:${book.path}'))?.pageIndex,
      3,
    );
    expect(await database.histories.getByKey('local:$copy'), isNull);
    // 重开会产生另一份副本，仍然按原路径恢复上次阅读位置。
    final reopened = await getLocalComicEpInfo(book.path);
    final next = LocalReadSession.instance.currentSource!.rasterTargetFor(0)!;
    expect(next.path, isNot(copy));
    expect(p.isWithin(cache.path, next.path), isTrue);
    final resumed = ReaderHistoryService();
    await resumed.loadHistory(
      source: 'local',
      comicId: reopened.epId,
      comicInfo: book.path,
    );
    expect(resumed.lastPageIndex, 3);
    await resumed.stop();
    await LocalReadSession.instance.dispose(expectedPath: book.path);
    expect(await Directory(next.path).exists(), isFalse);
    await ReaderLocalCopyPreference.save(false);
    ReaderLocalCopyPreference.resetForTest();
    await getLocalComicEpInfo(book.path);
    expect(ReaderLocalCopyPreference.enabled.value, isFalse);
    expect(
      LocalReadSession.instance.currentSource!.rasterTargetFor(0)!.path,
      book.path,
    );
  });

  test('文件夹只复制页表内容，原件移动后仍能解码 AVIF，重开读到更新', () async {
    await File(p.join(book.path, 'notes.txt')).writeAsString('private');
    final source = await open(book.path);
    final copy = source.rasterTargetFor(0)!.path;
    expect(source.pages.map((p) => p.name), ['2.avif', '10.avif']);
    expect(await File(p.join(copy, 'notes.txt')).exists(), isFalse);
    expect(await source.getPageFilePath(0), p.join(copy, '2.avif'));
    final bytes = await page.readAsBytes();
    await page.delete();
    expect(await source.getPageBytes(0), bytes);
    expect(
      await source.load(0, intent: PageLoadIntent.prefetch),
      isA<PageLoaded>(),
    );
    await File('rust/wulfperl/tests/data/avif/alpha.avif').copy(page.path);
    final next = await open(book.path);
    await source.close();
    expect(await Directory(copy).exists(), isFalse);
    expect(await next.getPageBytes(0), await page.readAsBytes());
    expect(await next.getPageBytes(0), isNot(bytes));
  });

  test('CBZ 完整复制，原件移走后仍可读取，关闭只删除副本', () async {
    final archive = Archive()
      ..addFile(ArchiveFile.bytes('2.avif', await page.readAsBytes()));
    final file = await File(p.join(root.path, '原书.cbz'))
        .writeAsBytes(ZipEncoder().encode(archive));
    final source = await open(file.path);
    final copy = File(source.rasterTargetFor(0)!.path);
    expect(source.path, file.path);
    expect(p.isWithin(cache.path, copy.path), isTrue);
    expect(await copy.readAsBytes(), await file.readAsBytes());
    final moved = await file.rename('${file.path}.moved');
    expect(await source.load(0), isA<PageLoaded>());
    await source.close();
    expect(await copy.exists(), isFalse);
    expect(await moved.exists(), isTrue);
  });

  test('缓存不可写回退原文件，取消复制不会留下半份书', () async {
    final source = await open(book.path, destination: Directory(page.path));
    expect(source.rasterTargetFor(0)!.path, book.path);
    var checks = 0;
    await expectLater(
      LocalPageSource.openForReading(
        book.path,
        copyToInternal: true,
        cancelled: () => ++checks >= 3,
        cacheRoot: cache,
      ),
      throwsStateError,
    );
    expect(
      await Directory(p.join(cache.path, 'rossi_reader_copies')).list().isEmpty,
      isTrue,
    );
    expect(await page.exists(), isTrue);
  });
}
