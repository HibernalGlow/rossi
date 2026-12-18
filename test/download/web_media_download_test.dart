import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:zephyr/service/download/external_comic_download.dart';
import 'package:zephyr/service/download/web_media_download.dart';
import 'package:zephyr/service/reader/external_reader_media.dart';
import 'package:zephyr/util/storage/get_path.dart';

void main() {
  late Directory output;
  late HttpServer server;
  late WebMediaDownload download;
  late String origin;
  List<File> files() =>
      output.listSync(recursive: true).whereType<File>().toList();

  setUp(() async {
    output = await Directory.systemTemp.createTemp('rossi-web-test-');
    debugDownloadRootPath = output.path;
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    origin = 'http://127.0.0.1:${server.port}';
    download = WebMediaDownload();
  });

  tearDown(() async {
    download.close();
    await server.close(force: true);
    debugDownloadRootPath = null;
    await output.delete(recursive: true);
  });

  test('joins concurrent transfers, retries only failed pages and isolates credentials', () async {
    final hits = <String>[];
    final cookies = <String?>[];
    final requested = <String>[];
    final image = '$origin/image?signature=private';
    final video = '$origin/clip';
    final other = '$origin/other';
    var failVideo = true;
    server.listen((request) async {
      final path = request.uri.path;
      hits.add(path);
      cookies.add(request.headers.value('cookie'));
      expect(request.headers.value('authorization'), isNull);
      expect(request.headers.value('user-agent'), 'test-agent');
      expect(request.headers.value('referer'), 'https://example.test/');
      final response = request.response;
      if (path == '/clip' && failVideo) {
        response.statusCode = HttpStatus.forbidden;
        failVideo = false;
      } else {
        response.headers.contentType = ContentType.parse(
          path == '/clip' ? 'video/mp4' : 'image/png',
        );
        response.add([1, 2, 3]);
      }
      await response.close();
    });
    final entry = ExternalReaderMediaEntry(
      sourceId: 'webpage',
      comicId: 'selection-1',
      title: '../../private',
      pageUrls: [image, video, other, image],
      videoUrls: {video},
      headers: const {
        'Cookie': 'shared=private',
        'Authorization': 'private',
        'User-Agent': 'test-agent',
        'Referer': 'https://example.test/',
      },
      mediaHeadersResolver: (url) {
        requested.add(url);
        return {
          if (url == image) 'Cookie': 'session=image',
          if (url == video) 'Cookie': 'session=video',
          'Authorization': 'private',
        };
      },
    );
    expect(ExternalComicDownload.taskFor(entry), isNull);
    final first = download.save(entry);
    expect(download.save(entry), same(first));
    expect(await first, isFalse);
    expect(files(), hasLength(2));
    expect(await download.save(entry), isTrue);
    expect(await download.save(entry), isTrue);
    expect(hits, ['/image', '/clip', '/other', '/clip']);
    expect(requested, [image, video, other, video]);
    expect(cookies, ['session=image', 'session=video', null, 'session=video']);
    expect(
      files().map((file) => p.basename(file.path)),
      unorderedEquals(['0001.png', '0002.mp4', '0003.png']),
    );
    for (final file in files()) {
      expect(file.path, isNot(contains('private')));
      expect(file.readAsBytesSync(), [1, 2, 3]);
    }
    download.close();
    expect(await download.save(entry), isFalse);
    expect(hits, hasLength(4));
  });

  test(
    'redirects, rejected sources, HTML and empty media never become files',
    () async {
      final hits = <String>[];
      server.listen((request) async {
        hits.add(request.uri.path);
        expect(request.headers.value('cookie'), isNull);
        final response = request.response;
        switch (request.uri.path) {
          case '/redirect':
            response.statusCode = HttpStatus.found;
            response.headers.set('location', '$origin/unselected');
          case '/empty':
            response.headers.contentType = ContentType.parse('image/jpeg');
          default:
            response.headers.contentType = ContentType.html;
            response.write('login page');
        }
        await response.close();
      });
      final entry = ExternalReaderMediaEntry(
        sourceId: 'webpage',
        comicId: 'selection-2',
        title: 'Rejected',
        pageUrls: [
          'file:///tmp/rejected',
          'blob:https://example.test/a',
          '$origin/stream.m3u8',
          '$origin/redirect',
          '$origin/empty',
          '$origin/login.jpg',
        ],
        headers: const {'Cookie': 'shared=private'},
      );
      expect(await download.save(entry), isFalse);
      expect(hits, ['/redirect', '/empty', '/login.jpg']);
      expect(files(), isEmpty);
    },
  );

  test('closing in flight aborts stream, cleans partial file and skips later pages', () async {
    final started = Completer<void>();
    final hits = <String>[];
    server.listen((request) async {
      hits.add(request.uri.path);
      final response = request.response;
      response.headers.contentType = ContentType.parse('image/png');
      response.add([1, 2, 3]);
      await response.flush();
      started.complete();
    });
    final entry = ExternalReaderMediaEntry(
      sourceId: 'webpage',
      comicId: 'selection-3',
      title: 'Cancellation',
      pageUrls: ['$origin/first', '$origin/second'],
    );
    final saving = download.save(entry);
    await started.future.timeout(const Duration(seconds: 5));
    for (var i = 0; i < 100 && files().isEmpty; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    expect(files().single.path, endsWith('.part'));
    download.close();
    download.close();
    expect(await saving.timeout(const Duration(seconds: 5)), isFalse);
    expect(hits, ['/first']);
    expect(files(), isEmpty);
  });
}
