import 'dart:async';
import 'dart:io';

import 'package:mime/mime.dart';
import 'package:path/path.dart' as p;
import 'package:venire_media_player/venire_media_player.dart'
    show assessWebMediaSource;
import 'package:zephyr/service/reader/external_reader_media.dart';
import 'package:zephyr/util/storage/get_path.dart';

/// One browser selection. No queue record, request metadata, or restart state.
/// The browser and Reader share this instance so a second click joins the
/// current transfer. Retrying a partial failure skips already saved pages.
final class WebMediaDownload {
  static const _timeout = Duration(seconds: 30);
  final _completed = <int>{};
  Directory? _destination;
  HttpClient? _client;
  Future<bool>? _active;
  bool _closed = false;

  Future<bool> save(ExternalReaderMediaEntry entry) {
    if (_closed || entry.sourceId != 'webpage' || entry.pageUrls.isEmpty) {
      return Future.value(false);
    }
    return _active ??= _save(entry).whenComplete(() => _active = null);
  }

  void close() {
    _closed = true;
    _client?.close(force: true);
    _client = null;
    _completed.clear();
    _destination = null;
  }

  Future<bool> _save(ExternalReaderMediaEntry entry) async {
    try {
      final seen = <String>{};
      var success = true;
      for (var i = 0; i < entry.pageUrls.length; i++) {
        if (_closed) return false;
        final url = entry.pageUrls[i];
        if (!seen.add(url) || _completed.contains(i)) continue;
        try {
          if (await _saveOne(entry, url, i)) {
            _completed.add(i);
          } else {
            success = false;
          }
        } on Object {
          // Network and filesystem exceptions can contain sensitive URLs.
          success = false;
        } finally {
          _client?.close(force: true);
          _client = null;
        }
      }
      return !_closed && success;
    } on Object {
      return false;
    }
  }

  Future<bool> _saveOne(
    ExternalReaderMediaEntry entry,
    String url,
    int index,
  ) async {
    final uri = Uri.tryParse(url);
    if (uri == null ||
        (uri.scheme != 'https' && uri.scheme != 'http') ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty) {
      return false;
    }
    final source = assessWebMediaSource(url);
    if (!source.transferable || source.isHls || source.resolvedExtension == 'mpd') {
      return false;
    }
    final client = _client = HttpClient()..connectionTimeout = _timeout;
    final request = await client.getUrl(uri).timeout(_timeout);
    // Redirects must never receive credentials for the original URI.
    request.followRedirects = false;
    final headers = await entry.resolveHeadersFor(url).timeout(_timeout);
    if (_closed) return false;
    for (final header in headers.entries) {
      final name = header.key.toLowerCase();
      if (name == 'referer' ||
          name == 'user-agent' ||
          (name == 'cookie' && entry.mediaHeadersResolver != null)) {
        request.headers.set(name, header.value);
      }
    }
    final response = await request.close().timeout(_timeout);
    if (_closed || response.statusCode != HttpStatus.ok) return false;
    final declared = response.headers.contentType?.mimeType.toLowerCase();
    final mime = declared == null || declared == 'application/octet-stream'
        ? lookupMimeType(uri.path)
        : declared;
    final isVideo = entry.videoUrls.contains(url);
    if (mime == null ||
        !mime.startsWith(isVideo ? 'video/' : 'image/') ||
        mime == 'image/svg+xml') {
      return false;
    }
    final extension = extensionFromMime(mime);
    if (extension == null || !RegExp(r'^[a-z0-9]{2,8}$').hasMatch(extension)) {
      return false;
    }
    // Only accepted responses can create a directory. Never use a page title
    // or a signed URL as a file or folder name.
    final destination = _destination ??= await Directory(
      await getDownloadPath(),
    ).createTemp('webpage-');
    if (_closed) return false;
    final name = (index + 1).toString().padLeft(4, '0');
    final file = File(p.join(destination.path, '$name.$extension'));
    final partial = File('${file.path}.part');
    try {
      final sink = partial.openWrite();
      try {
        await sink.addStream(response.timeout(_timeout));
      } finally {
        await sink.close();
      }
      final size = await partial.length();
      if (_closed || size == 0) return false;
      await partial.rename(file.path);
      return true;
    } finally {
      if (await partial.exists()) await partial.delete();
    }
  }
}
