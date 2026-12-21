import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:zephyr/service/reader/external_reader_media.dart';
import 'package:zephyr/service/reader/external_reader_media_resolver.dart';

void main() {
  late Directory tempDir;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('rossi_thumb_sync_test_');
  });

  tearDown(() {
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  });

  test('buildReadLaunch 将 pageThumbnailPaths 写入页面 extern.thumbnailPath', () {
    final thumb0 = File('${tempDir.path}${Platform.pathSeparator}thumb_0.jpg')
      ..writeAsBytesSync(<int>[1, 2, 3, 4]);

    final launch = ExternalReaderMediaRegistry.instance.buildReadLaunch(
      ExternalReaderMediaEntry(
        sourceId: 'danbooru',
        comicId: 'thumb-launch-1',
        title: 'Danbooru Sample',
        pageUrls: const [
          'https://example.invalid/original/0.png',
          'https://example.invalid/original/1.png',
        ],
        pageThumbnailPaths: {0: thumb0.path},
      ),
    );

    final pages = launch.snapshot.chapter.pages;
    expect(pages, hasLength(2));
    expect(pages[0].extern['thumbnailPath'], thumb0.path);
    expect(pages[1].extern.containsKey('thumbnailPath'), isFalse);
  });

  test('tryResolveCachedThumbnail 优先走纯缓存 thumbnailFileResolver，不调用 imageFileResolver', () async {
    final thumb = File('${tempDir.path}${Platform.pathSeparator}thumb_hit.jpg')
      ..writeAsBytesSync(<int>[0xFF, 0xD8, 0xFF, 0xD9]);
    var imageResolverCalls = 0;
    var thumbResolverCalls = 0;

    ExternalReaderMediaRegistry.instance.register(
      ExternalReaderMediaEntry(
        sourceId: 'danbooru',
        comicId: 'thumb-resolver-1',
        title: 'Danbooru Cache Only',
        pageUrls: const ['https://example.invalid/original/1.png'],
        imageFileResolver: (_) async {
          imageResolverCalls++;
          return thumb.path;
        },
        thumbnailFileResolver: (_) async {
          thumbResolverCalls++;
          return thumb.path;
        },
      ),
    );

    final hit = await ExternalReaderMediaResolver.tryResolveCachedThumbnail(
      url: 'https://example.invalid/sample/1.jpg',
      source: 'danbooru',
      comicId: 'thumb-resolver-1',
    );
    expect(hit, thumb.path);
    expect(thumbResolverCalls, 1);
    expect(imageResolverCalls, 0);
  });

  test('thumbnailFileResolver 未命中时直接返回 null，不会回退触发 imageFileResolver 下载', () async {
    var imageResolverCalls = 0;

    ExternalReaderMediaRegistry.instance.register(
      ExternalReaderMediaEntry(
        sourceId: 'danbooru',
        comicId: 'thumb-resolver-miss',
        title: 'Danbooru Cache Miss',
        pageUrls: const ['https://example.invalid/original/2.png'],
        imageFileResolver: (_) async {
          imageResolverCalls++;
          return null;
        },
        thumbnailFileResolver: (_) async => null,
      ),
    );

    final miss = await ExternalReaderMediaResolver.tryResolveCachedThumbnail(
      url: 'https://example.invalid/sample/2.jpg',
      source: 'danbooru',
      comicId: 'thumb-resolver-miss',
    );
    expect(miss, isNull);
    expect(imageResolverCalls, 0);
  });
}
