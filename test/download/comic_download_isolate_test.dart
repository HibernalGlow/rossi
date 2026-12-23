import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:cbor/simple.dart' as cbor;
import 'package:flutter_test/flutter_test.dart';
import 'package:zephyr/main.dart';
import 'package:zephyr/network/http/plugin/qjs_image_runtime.dart';
import 'package:zephyr/object_box/model.dart';
import 'package:zephyr/page/comic_info/json/normal/normal_comic_all_info.dart'
    as normal;
import 'package:zephyr/page/comic_read/model/unified_plugin_chapter.dart';
import 'package:zephyr/page/download/models/download_chapter.dart';
import 'package:zephyr/service/download/comic_download_task.dart';
import 'package:zephyr/service/download/download_notification_reporter.dart';
import 'package:zephyr/service/download/models/download_task_json.dart';
import 'package:zephyr/util/storage/get_path.dart';

import '../test_helper.dart';

normal.NormalComicAllInfo _buildTestNormalInfo() {
  return const normal.NormalComicAllInfo(
    comicInfo: normal.ComicInfo(
      id: 'comic-1',
      title: '测试漫画',
      titleMeta: <normal.ComicInfoActionItem>[],
      description: '简介',
      cover: normal.ComicImage(
        id: 'cover-1',
        url: 'https://example.com/cover.jpg',
        name: 'cover.jpg',
        path: 'cover.jpg',
      ),
      metadata: <normal.ComicInfoMetadata>[],
    ),
    eps: <normal.Ep>[
      normal.Ep(id: 'ep-1', name: '第1话', order: 1),
      normal.Ep(id: 'ep-2', name: '第2话', order: 2),
    ],
    recommend: <normal.Recommend>[],
  );
}

UnifiedPluginChapterResponse _buildChapterResponse(
  String epId,
  String epName,
  int order,
) {
  return UnifiedPluginChapterResponse(
    source: 'test_plugin',
    comicId: 'comic-1',
    chapterId: epId,
    extern: const <String, dynamic>{},
    scheme: const <String, dynamic>{},
    chapter: UnifiedPluginChapter(
      epId: epId,
      epName: epName,
      order: order,
      length: 2,
      epPages: '2',
      docs: <UnifiedPluginChapterDoc>[
        UnifiedPluginChapterDoc(
          id: '$epId-p1',
          name: '01.jpg',
          path: '$epId/01.jpg',
          url: 'https://example.com/$epId/01.jpg',
          extern: const <String, dynamic>{},
        ),
        UnifiedPluginChapterDoc(
          id: '$epId-p2',
          name: '02.jpg',
          path: '$epId/02.jpg',
          url: 'https://example.com/$epId/02.jpg',
          extern: const <String, dynamic>{},
        ),
      ],
      extern: const <String, dynamic>{},
    ),
  );
}

void main() {
  setUpAll(() async {
    await TestDatabaseHelper.setUpTestDatabase();
    debugDownloadRootPath = '${TestDatabaseHelper.tempPath}/downloads';
    debugCacheRootPath = '${TestDatabaseHelper.tempPath}/cache';
  });

  tearDownAll(() async {
    debugDownloadRootPath = null;
    debugCacheRootPath = null;
    await TestDatabaseHelper.tearDownTestDatabase();
  });

  tearDown(() async {
    await TestDatabaseHelper.cleanComicFolderBoxes();
    await database.downloadTasks.removeAll();
  });

  test('download isolate helpers do not capture unsendable Timer/StreamController from caller context', () async {
    // 模拟 unifiedDownloadTask 真实场景：同作用域存在捕获 Timer + StreamController +
    // DownloadNotificationReporter 的兄弟闭包（Dart 会共享同一个函数 Context）。
    final timer = Timer(const Duration(minutes: 5), () {});
    final controller = StreamController<String>.broadcast();
    final reporter = DownloadNotificationReporter();
    reporter.setOnUpdate((comicName, message, percent) {
      if (timer.isActive && !controller.isClosed) {
        controller.add('$comicName:$message:$percent');
      }
    });

    void siblingClosure() {
      reporter.updateMessage('progress', percent: 50);
    }

    try {
      siblingClosure();

      const chapter1 = DownloadChapter(
        id: 'ep-1',
        displayName: '第1话',
        order: 1,
        requestId: 'ep-1',
        storageId: 'ep-1',
        extern: <String, dynamic>{},
        images: <DownloadImage>[],
      );
      const chapter2 = DownloadChapter(
        id: 'ep-2',
        displayName: '第2话',
        order: 2,
        requestId: 'ep-2',
        storageId: 'ep-2',
        extern: <String, dynamic>{},
        images: <DownloadImage>[],
      );

      final before = await inspectExistingDownloadForTest(
        downloadKey: 'test_plugin:comic-1',
        chapter: chapter1,
      );
      expect(before.exists, isFalse);
      expect(before.hasNormalInfo, isFalse);

      await saveUnifiedDownloadChapterForTest(
        from: 'test_plugin',
        comicId: 'comic-1',
        normalInfo: _buildTestNormalInfo(),
        selectedChapter: chapter1,
        chapterResponse: _buildChapterResponse('ep-1', '第1话', 1),
        onlineCatalog: const <Map<String, dynamic>>[
          <String, dynamic>{
            'id': 'ep-1',
            'logicalKey': 'ep-1',
            'requestId': 'ep-1',
            'name': '第1话',
            'order': 1,
          },
        ],
      );

      final afterFirst = await inspectExistingDownloadForTest(
        downloadKey: 'test_plugin:comic-1',
        chapter: chapter1,
      );
      expect(afterFirst.exists, isTrue);
      expect(afterFirst.hasNormalInfo, isTrue);
      expect(afterFirst.inCatalog, isTrue);
      expect(afterFirst.catalogLength, 1);

      final missingFromCatalog = await inspectExistingDownloadForTest(
        downloadKey: 'test_plugin:comic-1',
        chapter: chapter2,
      );
      expect(missingFromCatalog.exists, isTrue);
      expect(missingFromCatalog.inCatalog, isFalse);

      await refreshDownloadCatalogForTest(
        downloadKey: 'test_plugin:comic-1',
        onlineCatalog: const <Map<String, dynamic>>[
          <String, dynamic>{
            'id': 'ep-1',
            'logicalKey': 'ep-1',
            'requestId': 'ep-1',
            'name': '第1话',
            'order': 1,
          },
          <String, dynamic>{
            'id': 'ep-2',
            'logicalKey': 'ep-2',
            'requestId': 'ep-2',
            'name': '第2话',
            'order': 2,
          },
        ],
      );

      final afterRefresh = await inspectExistingDownloadForTest(
        downloadKey: 'test_plugin:comic-1',
        chapter: chapter2,
      );
      expect(afterRefresh.inCatalog, isTrue);
      expect(afterRefresh.catalogLength, 2);

      await saveUnifiedDownloadChapterForTest(
        from: 'test_plugin',
        comicId: 'comic-1',
        normalInfo: _buildTestNormalInfo(),
        selectedChapter: chapter2,
        chapterResponse: _buildChapterResponse('ep-2', '第2话', 2),
      );

      final stored = await database.downloads.getByKey('test_plugin:comic-1');
      expect(stored, isNotNull);
      final chapters = jsonDecode(stored!.chapters) as List<dynamic>;
      expect(chapters.length, 2);
    } finally {
      timer.cancel();
      await controller.close();
    }
  });

  test(
    'histories.putInWorker persists UnifiedComicHistory via worker isolate',
    () async {
      final history = createTestHistory('test_plugin:hist-1')
        ..source = 'test_plugin'
        ..comicId = 'hist-1'
        ..title = '历史测试漫画'
        ..chapterId = 'ep-1'
        ..chapterTitle = '第1话'
        ..chapterOrder = 1
        ..pageIndex = 7;

      final id = await database.histories.putInWorker(history);
      expect(id, greaterThan(0));
      expect(history.id, id);

      final loaded = await database.histories.getByKey('test_plugin:hist-1');
      expect(loaded, isNotNull);
      expect(loaded!.pageIndex, 7);
      expect(loaded.chapterTitle, '第1话');
    },
  );

  test('decodeQjsFetchImageBytesInWorkerForTest round-trips TransferableTypedData through worker pool', () async {
    final payloadBytes = Uint8List.fromList(
      List<int>.generate(4096, (i) => i % 251),
    );
    final encoded = Uint8List.fromList(
      cbor.cbor.encode(<String, Object?>{
        'version': 1,
        'bytes': payloadBytes,
        'statusCode': 200,
        'responseBodyLength': payloadBytes.length,
        'error': null,
      }),
    );

    final decoded = await decodeQjsFetchImageBytesInWorkerForTest(
      encoded,
      source: 'plugin-worker-test',
    );
    expect(decoded.source, 'plugin-worker-test');
    expect(decoded.statusCode, 200);
    expect(decoded.responseBodyLength, payloadBytes.length);
    expect(decoded.error, isNull);
    expect(decoded.bytes, payloadBytes);
  });

  test(
    'downloadTasks.listIncomplete decodes >32KB JSON payload in worker pool',
    () async {
      final batch = <DownloadTask>[
        for (var i = 0; i < 80; i++)
          DownloadTask()
            ..comicId = 'bulk-comic'
            ..comicName = '大量章节漫画'
            ..status = '排队中'
            ..isDownloading = false
            ..isCompleted = false
            ..taskInfo = DownloadTaskJson(
              from: 'test_plugin',
              comicId: 'bulk-comic',
              comicName: '大量章节漫画',
              chapterRef: DownloadChapterTaskRef(
                chapterId: 'ep-$i',
                logicalKey: 'ep-$i',
                requestId: 'ep-$i',
                storageChapterId: 'ep-$i',
                title: '第 ${i + 1} 话 - 较长章节标题用于测试大列表 worker 解码',
                order: i + 1,
              ),
              stateCode: 'queued',
            ),
      ];
      await database.downloadTasks.putMany(batch);

      final loaded = await database.downloadTasks.listIncomplete();
      expect(loaded.length, 80);
      expect(loaded.first.comicId, 'bulk-comic');
      expect(loaded.last.taskInfo?.chapterRef.order, 80);
    },
  );
}
