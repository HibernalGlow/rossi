import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/main.dart';
import 'package:zephyr/object_box/model.dart';
import 'package:zephyr/network/http/picture/picture.dart';
import 'package:zephyr/service/app_identity/freya_paths.dart';
import 'package:zephyr/service/download/download_queue_manager.dart';
import 'package:zephyr/service/download/external_comic_download.dart';
import 'package:zephyr/service/download/models/download_task_json.dart';
import 'package:zephyr/service/reader/external_reader_media.dart';
import 'package:zephyr/src/rust/frb_generated.dart';

import '../test_helper.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('native queue reuses a source file and keeps reading during a shared transfer', () async {
    SharedPreferences.setMockInitialValues({});
    await RustLib.init();
    await TestDatabaseHelper.setUpTestDatabase();
    final root = TestDatabaseHelper.tempPath;
    setFreyaSnapshotForTest(
      FreyaStorageSnapshot.fromJson({
        'status': 'active',
        'project_root': root,
        'database_dir': root,
        'downloads_dir': '$root/downloads',
        'shared_downloads_dir': '$root/.freya/shared/downloads',
        'cache_dir': '$root/cache',
      }),
    );
    final manager = DownloadQueueManager.instance;
    addTearDown(() async {
      manager.stopWatchingTasks();
      resetFreyaPathsForTest();
      await TestDatabaseHelper.tearDownTestDatabase();
    });
    final sourceFile = File('$root/ptilo-page0.jpg');
    await sourceFile.writeAsBytes([1, 2, 3]);
    final pending = Completer<void>();
    final reachedNetwork = Completer<void>();
    final requests = <String>[];
    final restoredReferer = Completer<String?>();
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() async {
      if (!pending.isCompleted) pending.complete();
      await server.close(force: true);
    });
    server.listen((request) async {
      requests.add(request.uri.path);
      if (request.uri.path == '/1.jpg') {
        if (!reachedNetwork.isCompleted) reachedNetwork.complete();
        await pending.future;
      }
      if (request.uri.path == '/restored.png') {
        restoredReferer.complete(request.headers.value('referer'));
      }
      request.response.add([4, 5, 6]);
      await request.response.close();
    });
    final entry = ExternalReaderMediaEntry(
      sourceId: 'external-queue-test',
      comicId: '001',
      title: 'Shared download',
      pageUrls: [
        for (var i = 0; i < 2; i++) 'http://127.0.0.1:${server.port}/$i.jpg',
      ],
      headers: const {
        'Referer': 'https://example.test',
        'Authorization': 'not-for-the-task-db',
      },
      imageFileResolver: (url) async =>
          url.endsWith('/0.jpg') ? sourceFile.path : null,
    );
    final task = ExternalComicDownload.taskFor(entry)!;
    final serialized = jsonEncode(task.toJson());
    expect(serialized, isNot(contains('not-for-the-task-db')));
    final snapshot = ExternalComicDownload.fromTask(
      DownloadTaskJson.fromJson(jsonDecode(serialized) as Map<String, dynamic>),
    )!;
    expect(snapshot.chapter.chapter.docs.map((doc) => doc.url), entry.pageUrls);
    expect(snapshot.headers, {'Referer': 'https://example.test'});
    expect(
      await Future.wait([
        ExternalComicDownload.enqueue(entry),
        ExternalComicDownload.enqueue(entry),
      ]),
      [true, true],
    );
    await reachedNetwork.future.timeout(const Duration(seconds: 12));

    Future<String> readPage(int index) => getCachePicture(
      from: entry.sourceId,
      cartoonId: entry.comicId,
      chapterId: 'collection::001',
      storageChapterId: entry.comicId,
      path: '${entry.comicId}_p$index.jpg',
      url: entry.pageUrls[index],
      applyRealSr: false,
    );
    final first = await readPage(0);
    expect(await File(first).readAsBytes(), [1, 2, 3]);
    final missing = readPage(1);
    final paused = manager.progressStream
        .firstWhere((event) => event.message == t.reader.downloadStatusPaused)
        .timeout(const Duration(seconds: 8));
    manager.pauseTask(task.taskKey);
    await paused;
    // The transfer was not cancelled for the reader, and the queue must not
    // publish page 2 while paused. Resume can pick it up from the reader cache.
    expect(requests, ['/1.jpg']);
    pending.complete();
    expect(await File(await missing).readAsBytes(), [4, 5, 6]);
    expect(await readPage(1), startsWith('$root/cache/'));
    final completion = manager.progressStream
        .firstWhere((event) => event.isCompleted || event.isFailed)
        .timeout(const Duration(seconds: 12));
    manager.resumeTask(task.taskKey);
    final done = await completion;
    expect(done.isCompleted, isTrue, reason: done.message);
    final record = await database.downloads.getByKey(
      buildDownloadTaskKey(entry.sourceId, entry.comicId),
    );
    expect(record, isNotNull);
    final downloaded = await readPage(1);
    expect(downloaded, startsWith('$root/downloads/'));
    expect(await File(downloaded).readAsBytes(), [4, 5, 6]);
    expect(await readPage(0), startsWith('$root/downloads/'));
    expect(requests, ['/1.jpg']);

    // Simulate startup with a stored HTTP task and no live reader resolver,
    // where page 0 was already downloaded by Ptilo into a custom categorized
    // directory and registered in `.freya/shared/metadata/pixiv_downloads/42.json`.
    final restoredEntry = ExternalReaderMediaEntry(
      sourceId: 'pixiv',
      comicId: '42',
      title: 'Stored task',
      pageUrls: [
        'http://127.0.0.1:${server.port}/from-ptilo.jpg',
        'http://127.0.0.1:${server.port}/restored.png',
      ],
      headers: const {'Referer': 'https://example.test/restored'},
    );
    final shared = '$root/.freya/shared/downloads/pixiv/42';
    final customCategorized = '$root/custom_ptilo/Artist_10/R-18';
    await Directory(customCategorized).create(recursive: true);
    final ptiloFile = File('$customCategorized/42_Stored_task_p1.jpg');
    await ptiloFile.writeAsBytes([7, 8, 9]);
    final indexDir = Directory('$root/.freya/shared/metadata/pixiv_downloads');
    await indexDir.create(recursive: true);
    await File('${indexDir.path}/42.json').writeAsString(
      jsonEncode({
        'illustId': 42,
        'pages': {'0': ptiloFile.path},
      }),
    );
    Future<String> readSharedPage(int index) => getCachePicture(
      from: 'pixiv',
      cartoonId: '42',
      chapterId: 'unrelated-collection::42',
      storageChapterId: '42',
      path: '42_p$index.jpg',
      url: restoredEntry.pageUrls[index],
      applyRealSr: false,
    );
    expect(await readSharedPage(0), ptiloFile.path);
    final stored = jsonDecode(
      jsonEncode(ExternalComicDownload.taskFor(restoredEntry)!.toJson()),
    ) as Map<String, dynamic>;
    manager.stopWatchingTasks();
    await database.downloadTasks.put(
      DownloadTask()
        ..comicId = restoredEntry.comicId
        ..comicName = restoredEntry.title
        ..isCompleted = false
        ..isDownloading = false
        ..status = t.download.statusWaiting
        ..taskInfo = DownloadTaskJson.fromJson(stored),
    );
    final restoredCompletion = manager.progressStream
        .firstWhere((event) => event.isCompleted || event.isFailed)
        .timeout(const Duration(seconds: 12));
    await manager.ensureWatchingTasks();
    final restored = await restoredCompletion;
    expect(restored.isCompleted, isTrue, reason: restored.message);
    expect(await restoredReferer.future, 'https://example.test/restored');
    expect(await readSharedPage(0), ptiloFile.path);
    expect(await File('$shared/42_p0.jpg').exists(), isFalse);
    expect(await readSharedPage(1), '$shared/42_p1.png');
    expect(await ptiloFile.readAsBytes(), [7, 8, 9]);
    expect(requests, ['/1.jpg', '/restored.png']);
  });
}
