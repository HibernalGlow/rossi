import 'package:zephyr/page/comic_info/json/normal/normal_comic_all_info.dart';
import 'package:zephyr/page/comic_read/model/unified_plugin_chapter.dart';
import 'package:zephyr/service/download/download_queue_manager.dart';
import 'package:zephyr/service/download/models/download_task_json.dart';
import 'package:zephyr/service/reader/external_reader_media.dart';

/// Adapts an external work to the native single-chapter queue. The stored
/// manifest survives restarts; live source resolvers are optional accelerators.
final class ExternalComicDownload {
  const ExternalComicDownload._(this.detail, this.chapter, this.headers);

  static const _manifestKey = 'venireExternalMediaV1';
  static const pictureHeadersKey = 'venireExternalPictureHeadersV1';
  static final _enqueuing = <String, Future<bool>>{};

  final NormalComicAllInfo detail;
  final UnifiedPluginChapterResponse chapter;
  final Map<String, String> headers;

  static DownloadTaskJson? taskFor(ExternalReaderMediaEntry entry) {
    if (entry.sourceId == 'webpage' ||
        entry.pageUrls.isEmpty ||
        entry.pageUrls.every((url) => url.trim().isEmpty)) {
      return null;
    }
    final launch = ExternalReaderMediaRegistry.instance.buildReadLaunch(entry);
    final ref = launch.chapterRefs.single;
    final page = launch.snapshot.chapter;
    final detail = NormalComicAllInfo(
      comicInfo: entry.toNormalComicInfo(),
      eps: [
        Ep(
          id: ref.id,
          name: ref.name,
          order: ref.order,
          requestId: ref.requestId,
          storageChapterId: ref.storageChapterId,
          logicalKey: ref.logicalKey,
        ),
      ],
      recommend: const [],
    );
    final response = UnifiedPluginChapterResponse(
      source: entry.sourceId,
      comicId: entry.comicId,
      chapterId: ref.id,
      extern: const {'isExternal': true},
      scheme: const {},
      chapter: UnifiedPluginChapter(
        epId: ref.id,
        epName: ref.name,
        order: ref.order,
        length: page.pages.length,
        epPages: page.pages.length.toString(),
        docs: [
          for (final doc in page.pages)
            UnifiedPluginChapterDoc(
              name: doc.name,
              path: doc.path,
              url: doc.url,
              id: doc.id,
              extern: doc.extern,
            ),
        ],
        extern: const {'isExternal': true},
      ),
    );
    return DownloadTaskJson(
      from: launch.snapshot.source,
      comicId: entry.comicId,
      comicName: ref.name,
      chapterRef: DownloadChapterTaskRef(
        chapterId: ref.id,
        requestId: ref.requestId,
        storageChapterId: ref.storageChapterId,
        logicalKey: ref.logicalKey,
        title: ref.name,
        order: ref.order,
        extern: {
          _manifestKey: {
            'detail': detail.toJson(),
            'chapter': response.toMap(),
            // Keep transport hints, not account credentials, in the task DB.
            'headers': {
              for (final h in entry.headers.entries)
                if (_persistableHeaders.contains(h.key.toLowerCase()))
                  h.key: h.value,
            },
          },
        },
      ),
    );
  }

  static const _persistableHeaders = {
    'accept',
    'accept-language',
    'origin',
    'referer',
    'user-agent',
  };

  static ExternalComicDownload? fromTask(DownloadTaskJson task) {
    final payload = task.chapterRef.extern[_manifestKey];
    if (payload == null) return null;
    final manifest = Map<String, dynamic>.from(payload as Map);
    return ExternalComicDownload._(
      NormalComicAllInfo.fromJson(
        Map<String, dynamic>.from(manifest['detail'] as Map),
      ),
      UnifiedPluginChapterResponse.fromMap(
        Map<String, dynamic>.from(manifest['chapter'] as Map),
        source: task.from,
      ),
      Map<String, String>.from(manifest['headers'] as Map),
    );
  }

  static Future<bool> enqueue(ExternalReaderMediaEntry entry) async {
    final task = taskFor(entry);
    if (task == null) return false;
    return _enqueuing.putIfAbsent(task.taskKey, () async {
      try {
        final media = ExternalReaderMediaRegistry.instance;
        // Downloading from a feed must not replace a live reader session's
        // page position or its source action callbacks.
        if (media.lookup(entry.sourceId, entry.comicId) == null) {
          media.register(entry);
        }
        await DownloadQueueManager.instance.ensureWatchingTasks();
        await startDownloadTask(task);
        return true;
      } finally {
        _enqueuing.remove(task.taskKey);
      }
    });
  }
}
