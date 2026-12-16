import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/network/server/breeze_server_client.dart';
import 'package:zephyr/network/server/breeze_server_ws.dart';
import 'package:zephyr/object_box/model.dart';
import 'package:zephyr/service/download/download_backend.dart';
import 'package:zephyr/service/download/download_delete_service.dart';
import 'package:zephyr/service/download/models/download_task_json.dart';

/// 内存版 breeze-server：维护任务表、下载库与资产。
class _FakeBreezeServer {
  _FakeBreezeServer();

  final Map<String, Map<String, dynamic>> tasks =
      <String, Map<String, dynamic>>{};
  final List<String> deletedChapters = <String>[];
  int deletedComics = 0;
  int enqueueCalls = 0;
  final List<List<String>> enqueueChapters = <List<String>>[];
  String? assetEtag;
  Uint8List assetBytes = Uint8List.fromList(const [9, 8, 7]);
  int assetRequests = 0;

  List<Map<String, dynamic>> chapters = [
    {'key': 'ep1', 'title': '第一话', 'order': 1, 'pageCount': 2},
    {'key': 'ep2', 'title': '第二话', 'order': 2, 'pageCount': 1},
  ];

  Map<String, dynamic> comicJson() => {
    'comic': {
      'source': 'breeze',
      'comicId': 'c1',
      'title': '测试漫画',
      'description': '简介',
      'cover': {'id': 'cover', 'url': 'https://img/cover.jpg', 'path': 'c.jpg'},
      'creator': {'id': 'author', 'name': '作者'},
      'titleMeta': const <Object>[],
      'metadata': const <Object>[],
      'totalViews': 1,
      'totalLikes': 2,
      'totalComments': 3,
      'isFavourite': false,
      'isLiked': false,
      'allowComment': true,
      'allowLike': true,
      'allowFavorite': true,
      'allowDownload': true,
      'storageRoot': '/data/downloads/breeze/c1',
      'createdAt': 1,
      'updatedAt': 2,
      'downloadedAt': 3,
      'chapterCount': chapters.length,
      'pageCount': 3,
      'chapters': chapters,
    },
  };

  Map<String, dynamic> chapterJson(String chapterKey) {
    final summary = chapters.firstWhere(
      (chapter) => chapter['key'] == chapterKey,
      orElse: () => chapters.isEmpty ? <String, dynamic>{} : chapters.first,
    );
    final count = (summary['pageCount'] as int?) ?? 1;
    return {
      'source': 'breeze',
      'comicId': 'c1',
      'comicTitle': '测试漫画',
      'chapter': {
        'key': chapterKey,
        'title': summary['title'],
        'order': summary['order'],
        'pageCount': count,
        'pages': List<Map<String, dynamic>>.generate(
          count,
          (index) => {
            'index': index,
            'url': 'https://img/$index.jpg',
            'path': '$index.jpg',
            'assetUrl':
                '/api/v1/downloads/assets?source=breeze&comicId=c1'
                '&chapterId=$chapterKey&path=$index.jpg',
          },
        ),
      },
    };
  }

  http.Client get client => MockClient((request) async {
    final path = Uri.decodeComponent(request.url.path);
    if (path == '/api/v1/downloads/comics') {
      return _json({
        'items': [comicJson()['comic']],
        'count': 1,
        'limit': 100,
        'offset': 0,
      });
    }
    if (path == '/api/v1/downloads/comics/breeze/c1') {
      if (request.method == 'DELETE') {
        deletedComics++;
        return _json({'deleted': true});
      }
      return _json(comicJson());
    }
    if (path.startsWith('/api/v1/downloads/comics/breeze/c1/chapters/')) {
      final chapterKey = path.split('/').last;
      if (request.method == 'DELETE') {
        deletedChapters.add(chapterKey);
        chapters = chapters
            .where((chapter) => chapter['key'] != chapterKey)
            .toList();
        return _json({'deleted': true});
      }
      return _json(chapterJson(chapterKey));
    }
    if (path == '/api/v1/downloads/tasks') {
      if (request.method == 'POST') {
        enqueueCalls++;
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        final wanted = (body['chapters'] as List? ?? const [])
            .map((chapter) => chapter.toString())
            .toList();
        enqueueChapters.add(wanted);
        final task = _task(
          chapters: wanted,
          status: 'queued',
          createdAt: enqueueCalls,
        );
        tasks['breeze:c1'] = task;
        return _json({'task': task}, status: 202);
      }
      return _json({'items': tasks.values.toList(), 'count': tasks.length});
    }
    if (path.endsWith('/cancel')) {
      final key = path.split('/')[5];
      final task = Map<String, dynamic>.from(tasks[key] ?? _task());
      task['status'] = 'cancelled';
      tasks[key] = task;
      return _json({'task': task});
    }
    if (path.endsWith('/retry')) {
      final key = path.split('/')[5];
      final task = Map<String, dynamic>.from(tasks[key] ?? _task());
      task['status'] = 'queued';
      tasks[key] = task;
      return _json({'task': task});
    }
    if (path.startsWith('/api/v1/downloads/tasks/') &&
        request.method == 'DELETE') {
      tasks.remove('breeze:c1');
      return _json({'deleted': true});
    }
    if (path == '/api/v1/downloads/assets') {
      assetRequests++;
      assetEtag = request.headers['If-None-Match'];
      return http.Response.bytes(
        assetBytes,
        200,
        headers: {'etag': '"asset-1"', 'content-type': 'image/jpeg'},
      );
    }
    return _json({
      'error': {'code': 404, 'message': 'not found: $path'},
    }, status: 404);
  });

  Map<String, dynamic> _task({
    List<String> chapters = const ['ep1'],
    String status = 'queued',
    int createdAt = 1,
  }) {
    return {
      'key': 'breeze:c1',
      'source': 'breeze',
      'comicId': 'c1',
      'title': '测试漫画',
      'chapters': chapters,
      'status': status,
      'doneChapters': 0,
      'totalChapters': 0,
      'pagesDone': 0,
      'error': null,
      'createdAt': createdAt,
      'startedAt': null,
      'finishedAt': null,
    };
  }
}

http.Response _json(Object body, {int status = 200}) {
  return http.Response(
    jsonEncode(body),
    status,
    headers: {'content-type': 'application/json'},
  );
}

RemoteDownloadBackend _backend(_FakeBreezeServer server) {
  return RemoteDownloadBackend(
    client: BreezeServerClient(
      baseUrl: 'http://127.0.0.1:8080',
      httpClient: server.client,
    ),
  );
}

void main() {
  setUpAll(() async {
    await LocaleSettings.setLocale(AppLocale.zhCn);
  });

  group('RemoteDownloadBackend 任务', () {
    test('enqueueAll 提交章节并映射成可展示的 DownloadTask', () async {
      final server = _FakeBreezeServer();
      final backend = _backend(server);
      addTearDown(backend.dispose);

      final emitted = <List<DownloadTask>>[];
      final subscription = backend.taskStream.listen(emitted.add);
      addTearDown(subscription.cancel);

      await backend.enqueueAll([_taskJson('ep1'), _taskJson('ep2')]);

      expect(server.enqueueCalls, 1);
      // 同一本漫画只提交一个任务，章节取并集。
      expect(server.enqueueChapters.single, ['ep1', 'ep2']);
      await Future<void>.delayed(Duration.zero);
      expect(emitted, isNotEmpty);
      final mapped = emitted.last.single;
      expect(mapped.comicName, '测试漫画');
      expect(mapped.id, isNegative);
      expect(mapped.taskInfo?.stateCode, 'running');
      expect(backend.taskKeyOfId(mapped.id), 'breeze:c1');
    });

    test('运行中的任务追加章节时先取消再用并集重新入队', () async {
      final server = _FakeBreezeServer();
      // 已有运行中的任务，只包含 ep1。
      server.tasks['breeze:c1'] = server._task(
        chapters: const ['ep1'],
        status: 'running',
      );
      final backend = _backend(server);
      addTearDown(backend.dispose);

      await backend.enqueueAll([_taskJson('ep2')]);

      expect(server.enqueueCalls, 1);
      expect(server.enqueueChapters.single, ['ep1', 'ep2']);
      expect(server.tasks['breeze:c1']?['status'], 'queued');
    });

    test('排队中的任务追加章节时直接重新提交，由服务端合并', () async {
      final server = _FakeBreezeServer();
      server.tasks['breeze:c1'] = server._task(
        chapters: const ['ep1'],
        status: 'queued',
      );
      final backend = _backend(server);
      addTearDown(backend.dispose);

      await backend.enqueueAll([_taskJson('ep2')]);

      // 只发一次 enqueue，不取消旧任务（服务端负责合并）。
      expect(server.enqueueCalls, 1);
      expect(server.enqueueChapters.single, ['ep2']);
      expect(server.tasks['breeze:c1']?['status'], 'queued');
    });

    test('服务端章节为空（整本）时不再追加', () async {
      final server = _FakeBreezeServer();
      server.tasks['breeze:c1'] = server._task(
        chapters: const <String>[],
        status: 'running',
      );
      final backend = _backend(server);
      addTearDown(backend.dispose);

      await backend.enqueueAll([_taskJson('ep3')]);

      expect(server.enqueueCalls, 0);
    });

    test('cancelChapter 只取消仍在排队 / 运行的任务', () async {
      final server = _FakeBreezeServer();
      final backend = _backend(server);
      addTearDown(backend.dispose);

      // 没有任务时是安全的空操作。
      await backend.cancelChapter(
        from: 'breeze',
        comicId: 'c1',
        chapterKey: 'ep1',
      );
      expect(server.tasks, isEmpty);

      server.tasks['breeze:c1'] = server._task(status: 'running');
      await backend.cancelChapter(
        from: 'breeze',
        comicId: 'c1',
        chapterKey: 'ep1',
      );
      expect(server.tasks['breeze:c1']?['status'], 'cancelled');
    });
  });

  group('RemoteDownloadBackend 下载库', () {
    test('downloadedChapterIds 同时给出章节 key 与 order', () async {
      final backend = _backend(_FakeBreezeServer());
      addTearDown(backend.dispose);

      final ids = await backend.downloadedChapterIds(
        from: 'breeze',
        comicId: 'c1',
      );

      expect(ids, containsAll(<String>['ep1', 'ep2', '1', '2']));
    });

    test('lookupDownloadedChapter 支持 key / order / 回退首章', () async {
      final backend = _backend(_FakeBreezeServer());
      addTearDown(backend.dispose);

      final byKey = await backend.lookupDownloadedChapter(
        from: 'breeze',
        comicId: 'c1',
        chapterKeys: const ['ep2'],
      );
      expect(byKey.chapter?.id, 'ep2');
      expect(byKey.chapter?.order, 2);
      expect(byKey.chapterCount, 2);
      expect(byKey.record, isNull);

      final byOrder = await backend.lookupDownloadedChapter(
        from: 'breeze',
        comicId: 'c1',
        order: 1,
      );
      expect(byOrder.chapter?.id, 'ep1');

      final fallback = await backend.lookupDownloadedChapter(
        from: 'breeze',
        comicId: 'c1',
        chapterKeys: const ['missing'],
        fallbackFirst: true,
        includeRecord: true,
      );
      expect(fallback.chapter?.id, 'ep1');
      expect(fallback.record, isNotNull);
      expect(fallback.record!.uniqueKey, 'breeze:c1');
      expect(fallback.record!.title, '测试漫画');
      expect(jsonDecode(fallback.record!.chapters), hasLength(2));
    });

    test('未收录的漫画返回空结果', () async {
      final backend = _backend(_FakeBreezeServer());
      addTearDown(backend.dispose);

      final ids = await backend.downloadedChapterIds(
        from: 'breeze',
        comicId: 'missing',
      );
      final lookup = await backend.lookupDownloadedChapter(
        from: 'breeze',
        comicId: 'missing',
        chapterKeys: const ['ep1'],
      );

      expect(ids, isEmpty);
      expect(lookup.chapter, isNull);
      expect(lookup.chapterCount, 0);
    });

    test('删除单章；最后一章退化为整本删除', () async {
      final server = _FakeBreezeServer();
      final backend = _backend(server);
      addTearDown(backend.dispose);

      final single = await backend.deleteDownloadedChapter(
        from: 'breeze',
        comicId: 'c1',
        chapterKey: 'ep1',
      );
      expect(single, DeleteDownloadedChapterResult.chapterDeleted);
      expect(server.deletedChapters, ['ep1']);

      // 现在只剩 ep2 → 删除它应该整本删除。
      final last = await backend.deleteDownloadedChapter(
        from: 'breeze',
        comicId: 'c1',
        chapterKey: 'ep2',
      );
      expect(last, DeleteDownloadedChapterResult.wholeComicDeleted);
      expect(server.deletedComics, 1);
    });

    test('fetchAssetBytes 用 assetUrl 里的 path 取字节', () async {
      final server = _FakeBreezeServer();
      final backend = _backend(server);
      addTearDown(backend.dispose);

      final bytes = await backend.fetchAssetBytes(
        source: 'breeze',
        comicId: 'c1',
        path: '1.jpg',
        storageChapterKey: 'ep1',
      );

      expect(bytes, Uint8List.fromList(const [9, 8, 7]));
      expect(server.assetRequests, 1);
      expect(server.assetEtag, isNull);
    });

    test('服务端没有这张图时返回 null', () async {
      final backend = _backend(_FakeBreezeServer());
      addTearDown(backend.dispose);

      expect(
        await backend.fetchAssetBytes(
          source: 'breeze',
          comicId: 'c1',
          path: 'missing.jpg',
          storageChapterKey: 'ep1',
        ),
        isNull,
      );
    });

    test('readChapterPages 把服务端分页转换成阅读器 Doc', () async {
      final backend = _backend(_FakeBreezeServer());
      addTearDown(backend.dispose);

      final info = await backend.readChapterPages(
        from: 'breeze',
        comicId: 'c1',
        order: 1,
      );

      expect(info, isNotNull);
      expect(info!.docs, hasLength(2));
      expect(info.docs.first.path, '0.jpg');
      expect(info.docs.first.fileServer, 'https://img/0.jpg');
      expect(info.docs.first.storageChapterId, 'ep1');
      expect(info.epId, 'ep1');
      expect(info.epPages, '2');
    });
  });

  group('RemoteDownloadBackend WebSocket', () {
    test('download.progress 帧实时更新任务进度', () async {
      final server = _FakeBreezeServer();
      final sockets = <WebSocket>[];
      final httpServer = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() async => httpServer.close(force: true));
      httpServer.listen((request) async {
        sockets.add(await WebSocketTransformer.upgrade(request));
      });

      final ws = BreezeServerWsClient(
        baseUrl: 'http://127.0.0.1:${httpServer.port}',
        reconnectDelay: const Duration(milliseconds: 100),
        pingInterval: Duration.zero,
      );
      ws.start();
      final backend = RemoteDownloadBackend(
        client: BreezeServerClient(
          baseUrl: 'http://127.0.0.1:8080',
          httpClient: server.client,
        ),
        ws: ws,
      );
      addTearDown(() async {
        await backend.dispose();
        await ws.dispose();
      });

      final updates = <DownloadTask>[];
      final subscription = backend.taskStream.listen((tasks) {
        updates.addAll(tasks);
      });
      addTearDown(subscription.cancel);

      // 等 WebSocket 服务端真正拿到连接后再推事件。
      final connectDeadline = DateTime.now().add(const Duration(seconds: 5));
      while (sockets.isEmpty && DateTime.now().isBefore(connectDeadline)) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      expect(sockets, isNotEmpty);
      sockets.first.add(
        jsonEncode({
          'kind': 'download.progress',
          'at': 1,
          'data': {
            'key': 'breeze:c1',
            'source': 'breeze',
            'comicId': 'c1',
            'title': '测试漫画',
            'chapters': const ['ep1'],
            'status': 'running',
            'doneChapters': 1,
            'totalChapters': 4,
            'pagesDone': 6,
            'error': null,
            'createdAt': 1,
            'startedAt': 2,
            'finishedAt': null,
          },
        }),
      );

      final deadline = DateTime.now().add(const Duration(seconds: 5));
      while (updates.isEmpty && DateTime.now().isBefore(deadline)) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }

      expect(updates, isNotEmpty);
      final task = updates.last;
      expect(task.isDownloading, isTrue);
      expect(task.taskInfo?.completedImages, 1);
      expect(task.taskInfo?.totalImages, 4);
      expect(task.taskInfo?.chapterRef.extern['serverTaskKey'], 'breeze:c1');
    });
  });
}

/// 构造一个章节下载任务 payload。
DownloadTaskJson _taskJson(String chapterKey) {
  return DownloadTaskJson(
    from: 'breeze',
    comicId: 'c1',
    comicName: '测试漫画',
    chapterRef: DownloadChapterTaskRef(
      chapterId: chapterKey,
      logicalKey: chapterKey,
      requestId: chapterKey,
      storageChapterId: chapterKey,
      title: '第 $chapterKey 话',
      order: 1,
    ),
  );
}
