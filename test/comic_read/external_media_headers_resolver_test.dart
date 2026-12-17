import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:zephyr/service/download/external_comic_download.dart';
import 'package:zephyr/service/reader/external_reader_media.dart';

void main() {
  test(
    'Reader headers resolve per URL and discard collection cookies',
    () async {
      const imageUrl = 'https://image-cdn.example.test/one.jpg';
      const videoUrl = 'https://video-cdn.example.test/live?id=clip';
      final requestedUrls = <String>[];
      final entry = ExternalReaderMediaEntry(
        sourceId: 'webpage',
        comicId: 'web_42',
        title: 'Article',
        pageUrls: const [imageUrl, videoUrl],
        videoUrls: const {videoUrl},
        headers: const {
          'Referer': 'https://example.test/article',
          'Cookie': 'collection_cookie=must-not-leak',
          'Authorization': 'collection_token=must-not-leak',
        },
        mediaHeadersResolver: (url) async {
          requestedUrls.add(url);
          return switch (url) {
            imageUrl => const {
              'User-Agent': 'Browser UA',
              'Cookie': 'image_session=image-secret',
              'Authorization': 'resource_token=must-not-leak',
            },
            videoUrl => const {
              'User-Agent': 'Browser UA',
              'Cookie': 'video_session=video-secret',
            },
            _ => null,
          };
        },
      );

      final imageHeaders = await entry.resolveHeadersFor(imageUrl);
      final videoHeaders = await entry.resolveHeadersFor(videoUrl);
      final otherHeaders = await entry.resolveHeadersFor(
        'https://video-cdn.example.test/other.mp4',
      );
      final invalidHeaders = await entry.resolveHeadersFor('blob:https://x/id');

      expect(requestedUrls, [
        imageUrl,
        videoUrl,
        'https://video-cdn.example.test/other.mp4',
      ]);
      expect(imageHeaders, {
        'Referer': 'https://example.test/article',
        'User-Agent': 'Browser UA',
        'Cookie': 'image_session=image-secret',
      });
      expect(videoHeaders['Cookie'], 'video_session=video-secret');
      expect(otherHeaders, {'Referer': 'https://example.test/article'});
      expect(invalidHeaders, isEmpty);
      expect(
        jsonEncode(entry.toNormalComicInfo().toJson()),
        isNot(contains('image-secret')),
      );
      final launch = ExternalReaderMediaRegistry.instance.buildReadLaunch(
        entry,
      );
      expect(launch.snapshot.chapter.pages[1].extern['isVideo'], isTrue);
      expect(launch.snapshot.chapter.pages[1].name, endsWith('.mp4'));
    },
  );

  test('webpage media cannot enter a durable download manifest', () {
    final entry = ExternalReaderMediaEntry(
      sourceId: 'webpage',
      comicId: 'web_43',
      title: 'Article',
      pageUrls: const ['https://cdn.example.test/one.jpg'],
      mediaHeadersResolver: (_) => const {
        'User-Agent': 'ua-secret',
        'Referer': 'https://private.example.test/session',
        'Cookie': 'session=download-secret',
      },
    );

    expect(ExternalComicDownload.taskFor(entry), isNull);
  });
}
