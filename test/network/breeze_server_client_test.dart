import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:zephyr/network/server/breeze_server_client.dart';

/// 记录收到的请求，方便断言路径 / 查询参数 / body。
class _Recorded {
  _Recorded(this.request, this.body);

  final http.Request request;
  final String body;
}

/// 用内存 handler 冒充 breeze-server。
class _FakeServer {
  final List<_Recorded> requests = <_Recorded>[];

  /// 路径（不含查询）→ 响应构造器。
  final Map<String, http.Response Function(http.Request request, String body)>
  routes = <String, http.Response Function(http.Request, String)>{
    '/api/v1/health': (_, _) => _json({
      'status': 'ok',
      'version': '0.1.0',
      'schemaVersion': 3,
      'uptimeSecs': 12,
      'dataDir': '/data',
      'downloadsRoot': '/data/downloads',
    }),
  };

  http.Client get client => MockClient((request) async {
    final body = request.body;
    requests.add(_Recorded(request, body));
    // 真实服务端（axum）会把路径参数解码，这里同样解码后再匹配路由。
    final handler = routes[Uri.decodeComponent(request.url.path)];
    if (handler == null) {
      return http.Response(
        jsonEncode({
          'error': {'code': 404, 'message': 'not found: ${request.url.path}'},
        }),
        404,
      );
    }
    return handler(request, body);
  });

  _Recorded requestTo(String path) => requests.firstWhere(
    (record) => Uri.decodeComponent(record.request.url.path) == path,
  );
}

http.Response _json(
  Object body, {
  int status = 200,
  Map<String, String>? headers,
}) {
  return http.Response(
    jsonEncode(body),
    status,
    headers: <String, String>{'content-type': 'application/json', ...?headers},
  );
}

Map<String, dynamic> _comicJson({
  String source = 'breeze',
  String comicId = 'c1',
  List<Map<String, dynamic>> chapters = const [
    {'key': 'ep1', 'title': '第一话', 'order': 1, 'pageCount': 2},
    {'key': 'ep2', 'title': '第二话', 'order': 2, 'pageCount': 1},
  ],
}) {
  return {
    'comic': {
      'source': source,
      'comicId': comicId,
      'title': '测试漫画',
      'description': '描述',
      'cover': {'id': 'cover', 'url': 'https://img/cover.jpg', 'path': 'c.jpg'},
      'creator': {'id': 'author', 'name': '作者'},
      'titleMeta': const <String>[],
      'metadata': const <String>[],
      'totalViews': 10,
      'totalLikes': 2,
      'totalComments': 1,
      'isFavourite': true,
      'isLiked': false,
      'allowComment': true,
      'allowLike': true,
      'allowFavorite': true,
      'allowDownload': true,
      'storageRoot': '/data/downloads/x',
      'createdAt': 1000,
      'updatedAt': 2000,
      'downloadedAt': 3000,
      'chapterCount': chapters.length,
      'pageCount': 3,
      'chapters': chapters,
    },
  };
}

Map<String, dynamic> _comicListJson() {
  final comic = _comicJson()['comic'] as Map<String, dynamic>;
  return {
    'items': [comic],
    'count': 1,
    'limit': 100,
    'offset': 0,
  };
}

Map<String, dynamic> _chapterJson({
  String chapterKey = 'ep1',
  String title = '第一话',
  int order = 1,
}) {
  return {
    'source': 'breeze',
    'comicId': 'c1',
    'comicTitle': '测试漫画',
    'chapter': {
      'key': chapterKey,
      'title': title,
      'order': order,
      'pageCount': 2,
      'pages': [
        {
          'index': 0,
          'url': 'https://img/1.jpg',
          'path': '1.jpg',
          'assetUrl':
              '/api/v1/downloads/assets?source=breeze&comicId=c1&chapterId=$chapterKey&path=1.jpg',
        },
        {
          'index': 1,
          'url': 'https://img/2.jpg',
          'path': '2.jpg',
          'assetUrl':
              '/api/v1/downloads/assets?source=breeze&comicId=c1&chapterId=$chapterKey&path=2.jpg',
        },
      ],
    },
  };
}

Map<String, dynamic> _taskJson({
  String status = 'queued',
  List<String> chapters = const ['ep1'],
  int doneChapters = 0,
  int totalChapters = 0,
  String? error,
}) {
  return {
    'key': 'breeze:c1',
    'source': 'breeze',
    'comicId': 'c1',
    'title': '测试漫画',
    'chapters': chapters,
    'status': status,
    'doneChapters': doneChapters,
    'totalChapters': totalChapters,
    'pagesDone': 4,
    'error': error,
    'createdAt': 5000,
    'startedAt': null,
    'finishedAt': null,
  };
}

void main() {
  group('BreezeServerClient 请求构造', () {
    test('health 解析版本与 schema 版本', () async {
      final server = _FakeServer();
      final client = BreezeServerClient(
        baseUrl: 'http://127.0.0.1:8080',
        httpClient: server.client,
      );

      final health = await client.health();

      expect(health.isOk, isTrue);
      expect(health.version, '0.1.0');
      expect(health.schemaVersion, 3);
      expect(server.requestTo('/api/v1/health').request.method, 'GET');
    });

    test('listDownloadedComics 带上 limit / offset 并解析章节摘要', () async {
      final server = _FakeServer();
      server.routes['/api/v1/downloads/comics'] = (_, _) =>
          _json(_comicListJson());
      final client = BreezeServerClient(
        baseUrl: 'http://127.0.0.1:8080/',
        httpClient: server.client,
      );

      final comics = await client.listDownloadedComics(limit: 20, offset: 5);

      expect(comics, hasLength(1));
      expect(comics.single.title, '测试漫画');
      expect(comics.single.chapters.map((c) => c.key), ['ep1', 'ep2']);
      final query = server
          .requestTo('/api/v1/downloads/comics')
          .request
          .url
          .queryParameters;
      expect(query, {'limit': '20', 'offset': '5'});
    });

    test('getDownloadedComic 命中 404 时返回 null', () async {
      final server = _FakeServer();
      final client = BreezeServerClient(
        baseUrl: 'http://127.0.0.1:8080',
        httpClient: server.client,
      );

      expect(await client.getDownloadedComic('breeze', 'missing'), isNull);
    });

    test('getDownloadedComic 解析漫画元数据', () async {
      final server = _FakeServer();
      server.routes['/api/v1/downloads/comics/breeze/c1'] = (_, _) =>
          _json(_comicJson());
      final client = BreezeServerClient(
        baseUrl: 'http://127.0.0.1:8080',
        httpClient: server.client,
      );

      final comic = await client.getDownloadedComic('breeze', 'c1');

      expect(comic, isNotNull);
      expect(comic!.uniqueKey, 'breeze:c1');
      expect(comic.downloadedAtMs, 3000);
      expect(comic.findChapter('ep2')?.order, 2);
      expect(comic.findChapterByOrder(1)?.title, '第一话');
    });

    test('getDownloadedChapter 解析分页与资产 URL 参数', () async {
      final server = _FakeServer();
      server.routes['/api/v1/downloads/comics/breeze/c1/chapters/ep1'] = (
        _,
        _,
      ) => _json(_chapterJson());
      final client = BreezeServerClient(
        baseUrl: 'http://127.0.0.1:8080',
        httpClient: server.client,
      );

      final chapter = await client.getDownloadedChapter('breeze', 'c1', 'ep1');

      expect(chapter, isNotNull);
      expect(chapter!.key, 'ep1');
      expect(chapter.pages, hasLength(2));
      expect(chapter.pages.first.assetKey, '1.jpg');
      expect(chapter.pages.first.assetChapterId, 'ep1');
      expect(chapter.findPage('2.jpg')?.index, 1);
    });

    test('deleteDownloadedComic / deleteDownloadedChapter 走 DELETE', () async {
      final server = _FakeServer();
      server.routes['/api/v1/downloads/comics/breeze/c1'] = (_, _) =>
          _json({'deleted': true});
      server.routes['/api/v1/downloads/comics/breeze/c1/chapters/ep1'] = (
        _,
        _,
      ) => _json({'deleted': true});
      final client = BreezeServerClient(
        baseUrl: 'http://127.0.0.1:8080',
        httpClient: server.client,
      );

      expect(await client.deleteDownloadedComic('breeze', 'c1'), isTrue);
      expect(
        await client.deleteDownloadedChapter('breeze', 'c1', 'ep1'),
        isTrue,
      );
      expect(
        server.requestTo('/api/v1/downloads/comics/breeze/c1').request.method,
        'DELETE',
      );
    });

    test('buildAssetUrl 按 query 转义并带上 etag', () {
      final client = BreezeServerClient(baseUrl: 'http://127.0.0.1:8080');

      final url = client.buildAssetUrl(
        source: 'breeze',
        comicId: 'c 1',
        chapterId: 'ch/1',
        path: 'a b.webp',
        etag: '"v1"',
      );

      expect(url, contains('/api/v1/downloads/assets'));
      expect(url, contains('comicId=c%201'));
      expect(url, contains('chapterId=ch%2F1'));
      expect(url, contains('path=a%20b.webp'));
      expect(url, contains('etag=%22v1%22'));
    });

    test('fetchDownloadAsset 返回字节与 etag', () async {
      final server = _FakeServer();
      server.routes['/api/v1/downloads/assets'] = (_, _) => http.Response.bytes(
        Uint8List.fromList([1, 2, 3]),
        200,
        headers: {'etag': '"abc"', 'content-type': 'image/jpeg'},
      );
      final client = BreezeServerClient(
        baseUrl: 'http://127.0.0.1:8080',
        httpClient: server.client,
      );

      final asset = await client.fetchDownloadAsset(
        source: 'breeze',
        comicId: 'c1',
        chapterId: 'ep1',
        path: '1.jpg',
      );

      expect(asset.bytes, [1, 2, 3]);
      expect(asset.etag, '"abc"');
      expect(asset.notModified, isFalse);
    });

    test('fetchDownloadAsset 命中 304 时标记 notModified', () async {
      final server = _FakeServer();
      server.routes['/api/v1/downloads/assets'] = (request, _) {
        expect(request.headers['If-None-Match'], '"abc"');
        return http.Response('', 304, headers: {'etag': '"abc"'});
      };
      final client = BreezeServerClient(
        baseUrl: 'http://127.0.0.1:8080',
        httpClient: server.client,
      );

      final asset = await client.fetchDownloadAsset(
        source: 'breeze',
        comicId: 'c1',
        chapterId: 'ep1',
        path: '1.jpg',
        etag: '"abc"',
      );

      expect(asset.notModified, isTrue);
      expect(asset.bytes, isEmpty);
    });

    test('fetchDownloadAsset 的 404 抛可识别的异常', () async {
      final server = _FakeServer();
      final client = BreezeServerClient(
        baseUrl: 'http://127.0.0.1:8080',
        httpClient: server.client,
      );

      await expectLater(
        client.fetchDownloadAsset(
          source: 'breeze',
          comicId: 'c1',
          chapterId: 'ep1',
          path: '1.jpg',
        ),
        throwsA(
          isA<BreezeServerException>()
              .having((e) => e.isNotFound, 'isNotFound', isTrue)
              .having((e) => e.statusCode, 'statusCode', 404),
        ),
      );
    });

    test('openExportStream 返回可读的字节流', () async {
      final zipBytes = Uint8List.fromList(List<int>.generate(64, (i) => i));
      final server = _FakeServer();
      server.routes['/api/v1/downloads/comics/breeze/c1/export'] = (_, _) =>
          http.Response.bytes(
            zipBytes,
            200,
            headers: {
              'content-type': 'application/zip',
              'content-disposition': 'attachment; filename="测试漫画.zip"',
            },
          );
      final client = BreezeServerClient(
        baseUrl: 'http://127.0.0.1:8080',
        httpClient: server.client,
      );

      final response = await client.openExportStream(
        source: 'breeze',
        comicId: 'c1',
        chapters: const ['ep1', 'ep2'],
      );
      final bytes = await response.stream.toBytes();

      expect(response.statusCode, 200);
      expect(bytes, zipBytes);
      final query = server
          .requestTo('/api/v1/downloads/comics/breeze/c1/export')
          .request
          .url
          .queryParameters;
      expect(query['format'], 'zip');
      expect(query['chapters'], 'ep1,ep2');
    });

    test('openExportStream 非 2xx 抛异常', () async {
      final server = _FakeServer();
      server.routes['/api/v1/downloads/comics/breeze/c1/export'] = (_, _) =>
          _json({
            'error': {'code': 404, 'message': 'no chapters selected'},
          }, status: 404);
      final client = BreezeServerClient(
        baseUrl: 'http://127.0.0.1:8080',
        httpClient: server.client,
      );

      await expectLater(
        client.openExportStream(source: 'breeze', comicId: 'c1'),
        throwsA(
          isA<BreezeServerException>().having(
            (e) => e.message,
            'message',
            'no chapters selected',
          ),
        ),
      );
    });
  });

  group('BreezeServerClient 下载队列', () {
    test('listDownloadTasks 解析 TaskView 列表', () async {
      final server = _FakeServer();
      server.routes['/api/v1/downloads/tasks'] = (_, _) => _json({
        'items': [
          _taskJson(status: 'running', doneChapters: 1, totalChapters: 2),
        ],
        'count': 1,
      });
      final client = BreezeServerClient(
        baseUrl: 'http://127.0.0.1:8080',
        httpClient: server.client,
      );

      final tasks = await client.listDownloadTasks();

      expect(tasks, hasLength(1));
      expect(tasks.single.isRunning, isTrue);
      expect(tasks.single.chapterProgress, 0.5);
    });

    test('enqueueDownloadTask 发送章节并解析 202 响应', () async {
      final server = _FakeServer();
      server.routes['/api/v1/downloads/tasks'] = (_, _) =>
          _json({'task': _taskJson()}, status: 202);
      final client = BreezeServerClient(
        baseUrl: 'http://127.0.0.1:8080',
        httpClient: server.client,
      );

      final task = await client.enqueueDownloadTask(
        source: 'breeze',
        comicId: 'c1',
        title: '测试漫画',
        chapters: const ['ep1', 'ep2'],
      );

      expect(task.key, 'breeze:c1');
      expect(task.chapters, ['ep1']);
      final body = jsonDecode(
        server.requestTo('/api/v1/downloads/tasks').body,
      ) as Map<String, dynamic>;
      expect(body['source'], 'breeze');
      expect(body['comicId'], 'c1');
      expect(body['title'], '测试漫画');
      expect(body['chapters'], ['ep1', 'ep2']);
    });

    test('cancel / retry / delete 任务使用正确方法与路径', () async {
      final server = _FakeServer();
      server.routes['/api/v1/downloads/tasks/breeze:c1/cancel'] = (_, _) =>
          _json({'task': _taskJson(status: 'cancelled')});
      server.routes['/api/v1/downloads/tasks/breeze:c1/retry'] = (_, _) =>
          _json({'task': _taskJson(status: 'queued')});
      server.routes['/api/v1/downloads/tasks/breeze:c1'] = (_, _) =>
          _json({'deleted': true});
      final client = BreezeServerClient(
        baseUrl: 'http://127.0.0.1:8080',
        httpClient: server.client,
      );

      expect(
        (await client.cancelDownloadTask('breeze:c1')).isCancelled,
        isTrue,
      );
      expect((await client.retryDownloadTask('breeze:c1')).isActive, isTrue);
      expect(await client.deleteDownloadTask('breeze:c1'), isTrue);
      expect(
        server.requestTo('/api/v1/downloads/tasks/breeze:c1').request.method,
        'DELETE',
      );
    });

    test('未配置地址时所有请求都抛可读异常', () async {
      final client = BreezeServerClient(baseUrl: '');

      await expectLater(client.health(), throwsA(isA<BreezeServerException>()));
    });
  });
}
