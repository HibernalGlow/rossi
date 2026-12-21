import 'package:zephyr/network/http/picture/picture_result.dart';
import 'package:zephyr/service/download/download_asset_store.dart';
import 'package:zephyr/service/download/download_cancel_signal.dart';
import 'package:zephyr/service/reader/external_reader_media.dart';
import 'package:zephyr/service/reader/external_reader_media_resolver.dart';
import 'package:zephyr/video/model/video_media_kind.dart' show isVideoName;

/// External image reads, background warmup and downloads share one transfer.
/// Cancelling a queue task stops its final copy, not an active reader's fetch.
final class ExternalPictureFile {
  const ExternalPictureFile._();

  static final _pending = <(String, String), Future<String>>{};

  static Future<String> resolve({
    required DownloadAssetStore store,
    required String url,
    Map<String, String> fallbackHeaders = const {},
    bool streamVideo = true,
    bool isVideo = false,
  }) async {
    if (ExternalReaderMediaResolver.isPlaceholder(url, store.from)) {
      return '404';
    }
    final path = await store.canonicalCachePath();
    final key = (path, '$url|$streamVideo|$isVideo');
    final current = _pending[key];
    if (current != null) return current;
    final operation = _resolve(
      store,
      url,
      path,
      fallbackHeaders,
      streamVideo: streamVideo,
      isVideo: isVideo,
    );
    _pending[key] = operation;
    try {
      return await operation;
    } finally {
      _pending.remove(key);
    }
  }

  static Future<String> _resolve(
    DownloadAssetStore store,
    String url,
    String path,
    Map<String, String> fallbackHeaders, {
    required bool streamVideo,
    required bool isVideo,
  }) async {
    final existing = await store.findExisting();
    if (existing != null) return existing.path;
    final local = await ExternalReaderMediaResolver.tryResolveLocal(
      url: url,
      source: store.from,
      comicId: store.cartoonId,
    );
    if (local != null) return local;
    final uri = Uri.tryParse(url);
    if (uri == null ||
        !['http', 'https'].contains(uri.scheme) ||
        uri.host.isEmpty) {
      throw StateError('External media requires its source resolver');
    }
    // 外站视频页直接交回 URL，由 VideoPageSurface 在线流式播放（带来源 headers）。
    // 整段 fetchBytes 会把「点开视频」变成「等整段下载」，大文件还会撑爆内存。
    final entry = ExternalReaderMediaRegistry.instance.lookup(
      store.from,
      store.cartoonId,
    );
    final isVideoTarget =
        isVideo ||
        (entry?.videoUrls.contains(url) ?? false) ||
        isVideoName(uri.path) ||
        uri.queryParameters['venire_media'] == 'video';
    if (streamVideo && isVideoTarget) {
      return url;
    }
    final bytes = await ExternalReaderMediaResolver.fetchBytes(
      url: url,
      source: store.from,
      comicId: store.cartoonId,
      fallbackHeaders: fallbackHeaders,
    );
    if (bytes.isEmpty) throw DownloadPictureEmptyDataException(url);
    await DownloadAssetStore.writeBytesAtomically(bytes, finalPath: path);
    return path;
  }

  /// Chooses the on-disk extension for an external page.
  ///
  /// Virtual Ugoira URLs (`ptilo-ugoira://<id>`) carry no extension, so the
  /// resolved file decides (normally the Rust-encoded GIF); otherwise the URL
  /// decides, preserving images, animations and videos.
  static String extensionFor(String url, String sourcePath) {
    final lowerUrl = url.toLowerCase();
    final parsed = Uri.tryParse(url);
    if (lowerUrl.startsWith('ptilo-ugoira://')) {
      final sourceExt = sourcePath.toLowerCase().split('.').last;
      return const ['gif', 'mp4', 'webp'].contains(sourceExt)
          ? sourceExt
          : 'gif';
    }
    if (parsed?.queryParameters['venire_media'] == 'video') {
      final sourceExt = sourcePath.toLowerCase().split('.').last;
      return const ['mp4', 'webm', 'mov', 'mkv', 'm4v'].contains(sourceExt)
          ? sourceExt
          : 'mp4';
    }
    if (lowerUrl.contains('.mp4')) return 'mp4';
    if (lowerUrl.contains('.webm')) return 'webm';
    if (lowerUrl.contains('.gif')) return 'gif';
    if (lowerUrl.contains('.webp')) return 'webp';
    if (lowerUrl.contains('.png')) return 'png';
    return 'jpg';
  }

  static Future<DownloadPictureResult> download({
    required DownloadAssetStore store,
    required String url,
    required Map<String, String> headers,
    required String taskKey,
  }) async {
    try {
      final source = await raceWithDownloadCancel(
        taskKey,
        // 下载必须落盘：不能走视频页的 URL 直通分支。
        resolve(
          store: store,
          url: url,
          fallbackHeaders: headers,
          streamVideo: false,
        ),
      );
      if (source == '404') throw DownloadPictureNotFoundException(url);
      if (isDownloadCancelSignaled(taskKey)) {
        throw const DownloadTaskCancelledException();
      }
      // Reuse a Ptilo-indexed custom/categorized file in place without duplicating it.
      final indexed = await store.findSharedIndexedPixivPage();
      if (indexed != null && indexed.path == source) {
        return DownloadPictureResult(
          status: DownloadPictureResultStatus.existing,
          path: source,
          location: DownloadAssetLocation.canonicalDownload,
        );
      }
      final extension = extensionFor(url, source);
      final shared = store.sharedExternalAssetPath(extension);
      final otherShared = (extension == 'png' || extension == 'jpg')
          ? store.sharedExternalAssetPath(extension == 'png' ? 'jpg' : 'png')
          : null;
      final path = (otherShared != null && source == otherShared)
          ? source
          : shared ?? await store.canonicalDownloadPath();
      if (path != source) {
        await store.copyFileAtomically(
          sourcePath: source,
          finalPath: path,
          taskId: taskKey,
        );
      }
      try {
        await store.registerSharedDownloadAsset(
          filePath: path,
          format: extension,
          sourceUrl: url,
        );
      } catch (_) {
        // 共享索引写入失败不阻断已落盘的下载图片。
      }
      return DownloadPictureResult(
        status: DownloadPictureResultStatus.existing,
        path: path,
        location: DownloadAssetLocation.canonicalDownload,
      );
    } on DownloadTaskCancelledException {
      rethrow;
    } catch (error, stack) {
      return DownloadPictureResult(
        status: DownloadPictureResultStatus.failed,
        error: error,
        errorStackTrace: stack,
      );
    }
  }
}
