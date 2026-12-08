import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:zephyr/page/comic_read/controller/reader_image_prefetch_controller.dart';
import 'package:zephyr/page/comic_read/json/common_ep_info_json/common_ep_info_json.dart';
import 'package:zephyr/page/comic_read/widgets/modes/read_mode_utils.dart';
import 'package:zephyr/service/reader/external_reader_chapters.dart';
import 'package:zephyr/service/reader/external_reader_media.dart';

void main() {
  test(
    'current and following chapters share a three-image cache queue',
    () async {
      final calls = <(String, String, String, String)>[];
      final downloads = <Completer<String>>[];
      final controller = ReaderImagePrefetchController(
        cachePicture:
            ({
              required from,
              required url,
              required path,
              required cartoonId,
              required chapterId,
              required storageChapterId,
              required pictureType,
              required extern,
              required applyRealSr,
            }) {
              expect(applyRealSr, isFalse);
              calls.add((from, cartoonId, storageChapterId, url));
              final done = Completer<String>();
              downloads.add(done);
              return done.future;
            },
      );
      addTearDown(controller.dispose);
      final current = _work('source-A', 'A');
      final following = _work('source-B', 'B');
      final loadFollowing = Completer<ExternalReaderMediaEntry>();
      var resolutions = 0;
      var pagination = 0;
      final session = ExternalReaderChapterSession(
        ExternalReaderChapterCollection(
          title: 'Catalog',
          chapters: [
            ExternalReaderChapter(
              key: 'chapter-A',
              title: 'A',
              resolve: () async => current,
            ),
          ],
          first: current,
          loadFailedLabel: 'Load failed',
          loadMore: () async {
            pagination++;
            return (
              chapters: [
                ExternalReaderChapter(
                  key: 'chapter-B',
                  title: 'B',
                  resolve: () {
                    resolutions++;
                    return loadFollowing.future;
                  },
                ),
                ExternalReaderChapter(
                  key: 'chapter-C',
                  title: 'C',
                  resolve: () async => _work('source-C', 'C'),
                ),
              ],
              hasMore: false,
            );
          },
        ),
      );
      addTearDown(session.dispose);

      void warm() {
        controller.prefetch(
          entries: [
            for (var i = 1; i < current.pageUrls.length; i++)
              ReadModeEntry.image(
                doc: Doc(
                  originalName: 'A-$i.jpg',
                  id: 'A-$i',
                  fileServer: current.pageUrls[i],
                  path: 'A-$i.jpg',
                  storageChapterId: 'chapter-A',
                ),
                chapterId: 'chapter-A',
                chapterOrder: 1,
                chapterTitle: 'A',
                chapterPageIndex: i,
              ),
          ],
          comicId: current.comicId,
          from: current.sourceId,
          count: 3,
        );
        controller.prefetchExternalChapters(
          session,
          chapterCount: 1,
          imageCount: 3,
        );
      }

      warm();
      warm();
      await Future<void>.delayed(Duration.zero);
      expect(calls.map((call) => call.$4), current.pageUrls.skip(1));
      expect(pagination, 1);
      expect(resolutions, 1);
      loadFollowing.complete(following);
      await Future<void>.delayed(Duration.zero);
      expect(session.entry, same(current));
      expect(calls, hasLength(3));
      expect(
        ExternalReaderMediaRegistry.instance
            .lookup(following.sourceId, following.comicId)
            ?.headers,
        following.headers,
      );
      for (var i = 0; i < 6; i++) {
        downloads[i].complete('/cached.jpg');
        await Future<void>.delayed(Duration.zero);
      }
      expect(calls.skip(3), [
        for (final url in following.pageUrls.take(3))
          ('source-B', 'B', 'B', url),
      ]);
      await session.openAdjacent(previous: false);
      expect(session.entry, same(following));
      expect(resolutions, 1);
    },
  );

  test('foreground chapter jump joins an in-flight chapter preload', () async {
    final current = _work('source-A', 'A');
    final following = _work('source-B', 'B');
    final result = Completer<ExternalReaderMediaEntry>();
    var resolutions = 0;
    final session = ExternalReaderChapterSession(
      ExternalReaderChapterCollection(
        title: 'Catalog',
        chapters: [
          ExternalReaderChapter(
            key: 'A',
            title: 'A',
            resolve: () async => current,
          ),
          ExternalReaderChapter(
            key: 'B',
            title: 'B',
            resolve: () {
              resolutions++;
              return result.future;
            },
          ),
        ],
        first: current,
        loadFailedLabel: 'Failed',
      ),
    );
    addTearDown(session.dispose);
    final preloading = session.prepareFollowingChapter(session.current, 1);
    final opening = session.openChapter('B');
    result.complete(following);
    expect((await preloading)?.entry, same(following));
    await opening;
    expect(resolutions, 1);
    expect(session.entry, same(following));
  });
}

ExternalReaderMediaEntry _work(String source, String id) =>
    ExternalReaderMediaEntry(
      sourceId: source,
      comicId: id,
      title: id,
      pageUrls: List.generate(
        4,
        (index) => 'https://example.invalid/$id/$index.jpg',
      ),
      headers: {'Referer': 'https://example.invalid/$id'},
    );
