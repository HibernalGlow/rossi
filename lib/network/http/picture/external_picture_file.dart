import 'package:zephyr/network/http/picture/picture_result.dart';
import 'package:zephyr/service/download/download_asset_store.dart';
import 'package:zephyr/service/download/download_cancel_signal.dart';
import 'package:zephyr/service/reader/external_reader_media_resolver.dart';

/// External image reads, background warmup and downloads share one transfer.
/// Cancelling a queue task stops its final copy, not an active reader's fetch.
final class ExternalPictureFile {
  const ExternalPictureFile._();

  static final _pending = <(String, String), Future<String>>{};

  static Future<String> resolve({
    required DownloadAssetStore store,
    required String url,
    Map<String, String> fallbackHeaders = const {},
  }) async {
    if (ExternalReaderMediaResolver.isPlaceholder(url, store.from)) {
      return '404';
    }
    final path = await store.canonicalCachePath();
    final key = (path, url);
    final current = _pending[key];
    if (current != null) return current;
    final operation = _resolve(store, url, path, fallbackHeaders);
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
    Map<String, String> fallbackHeaders,
  ) async {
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

  static Future<DownloadPictureResult> download({
    required DownloadAssetStore store,
    required String url,
    required Map<String, String> headers,
    required String taskKey,
  }) async {
    try {
      final source = await raceWithDownloadCancel(
        taskKey,
        resolve(store: store, url: url, fallbackHeaders: headers),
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
      // Preserve extension for images, Ugoira animations, and videos.
      final lowerUrl = url.toLowerCase();
      final extension = lowerUrl.contains('.mp4')
          ? 'mp4'
          : lowerUrl.contains('.webm')
          ? 'webm'
          : lowerUrl.contains('.gif')
          ? 'gif'
          : lowerUrl.contains('.webp')
          ? 'webp'
          : lowerUrl.contains('.png')
          ? 'png'
          : 'jpg';
      final shared = store.sharedPixivPagePath(extension);
      final otherShared = (extension == 'png' || extension == 'jpg')
          ? store.sharedPixivPagePath(extension == 'png' ? 'jpg' : 'png')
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
