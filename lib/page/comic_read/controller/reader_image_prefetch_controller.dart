import 'dart:async';
import 'dart:collection';

import 'package:zephyr/main.dart';
import 'package:zephyr/network/http/picture/picture.dart';
import 'package:zephyr/page/comic_read/widgets/modes/read_mode_utils.dart';
import 'package:zephyr/service/reader/external_reader_chapters.dart';
import 'package:zephyr/service/reader/external_reader_media.dart';
import 'package:zephyr/type/enum.dart';
import 'package:zephyr/util/storage/path_util.dart';

/// Warms the ordinary reader cache without building image widgets or running SR.
class ReaderImagePrefetchController {
  ReaderImagePrefetchController({this.cachePicture = getCachePicture});

  final ReaderPrefetchCacheLoader cachePicture;
  final Set<(String, String, String, String)> _requestedKeys = {};
  final _pending = Queue<Future<void> Function()>();
  var _running = 0;
  bool _disposed = false;
  (int, int)? _externalWindow;
  Future<void>? _externalWarmup;

  void prefetch({
    required Iterable<ReadModeEntry> entries,
    required String comicId,
    required String from,
    required int count,
  }) {
    if (_disposed || count <= 0 || isLocalComicSource(from, comicId)) return;
    for (final entry in entries.take(count)) {
      final doc = entry.doc;
      final chapterId = entry.chapterId;
      if (doc == null ||
          chapterId == null ||
          chapterId.isEmpty ||
          doc.extern['isLocalGpu'] == true ||
          isLocalComicSource(from, doc.fileServer)) {
        continue;
      }
      final storageId = doc.storageChapterId.trim();
      final key = (
        from,
        comicId,
        storageId.isEmpty ? chapterId : storageId,
        doc.path,
      );
      if (!_requestedKeys.add(key)) continue;
      _pending.add(() async {
        try {
          final cachedPath = await cachePicture(
            from: from,
            url: doc.fileServer,
            path: doc.path,
            cartoonId: comicId,
            chapterId: chapterId,
            storageChapterId: storageId,
            pictureType: PictureType.page,
            extern: doc.extern,
            applyRealSr: false,
          );
          if (cachedPath == '404') _requestedKeys.remove(key);
        } catch (error, stack) {
          _requestedKeys.remove(key);
          logger.d(
            'Reader image prefetch failed',
            error: error,
            stackTrace: stack,
          );
        }
      });
    }
    _drain();
  }

  void _drain() {
    while (!_disposed && _running < 3 && _pending.isNotEmpty) {
      _running++;
      unawaited(
        _pending.removeFirst()().whenComplete(() {
          _running--;
          _drain();
        }),
      );
    }
  }

  /// External works use discrete chapter jumps: unlike a plugin comic, each
  /// chapter has a separate cache key, resolver and request headers.
  void prefetchExternalChapters(
    ExternalReaderChapterSession session, {
    required int chapterCount,
    required int imageCount,
  }) {
    final window = (chapterCount.clamp(1, 3), imageCount.clamp(2, 10));
    if (_disposed || _externalWarmup != null || _externalWindow == window)
      return;
    _externalWindow = window;
    _externalWarmup = _warmExternalChapters(
      session,
      window,
    ).whenComplete(() => _externalWarmup = null);
  }

  Future<void> _warmExternalChapters(
    ExternalReaderChapterSession session,
    (int, int) window,
  ) async {
    final anchor = session.current;
    for (var offset = 1; offset <= window.$1 && !_disposed; offset++) {
      try {
        final next = await session.prepareFollowingChapter(anchor, offset);
        if (_disposed || next == null) return;
        final (chapter: chapter, entry: work) = next;
        final snapshot = ExternalReaderMediaRegistry.instance
            .buildReadLaunch(work, chapter: chapter)
            .snapshot;
        final info = snapshot.toNormalEpInfo(
          logicalChapterId: chapter.logicalKey,
          storageChapterId: work.comicId,
        );
        prefetch(
          entries: info.docs.indexed.map(
            (page) => ReadModeEntry.image(
              doc: page.$2,
              chapterId: chapter.id,
              chapterOrder: chapter.order,
              chapterTitle: chapter.name,
              chapterPageIndex: page.$1,
            ),
          ),
          comicId: work.comicId,
          from: work.sourceId,
          count: window.$2,
        );
      } catch (error, stack) {
        logger.d(
          'Reader chapter prefetch failed',
          error: error,
          stackTrace: stack,
        );
        // The normal chapter jump can still retry a failed resolve.
        return;
      }
    }
  }

  void dispose() {
    _disposed = true;
    _pending.clear();
    _requestedKeys.clear();
  }
}

typedef ReaderPrefetchCacheLoader = Future<String> Function({
  required String from,
  required String url,
  required String path,
  required String cartoonId,
  required String chapterId,
  required String storageChapterId,
  required PictureType pictureType,
  required Map<String, dynamic> extern,
  required bool applyRealSr,
});
