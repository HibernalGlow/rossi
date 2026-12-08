import 'package:flutter/foundation.dart';
import 'package:zephyr/page/comic_info/method/get_plugin_detail.dart';
import 'package:zephyr/page/comic_read/model/plugin_read_launch.dart';
import 'package:zephyr/service/reader/external_reader_media.dart';

/// A catalog row is independent of its image list and source credentials.
final class ExternalReaderChapter {
  const ExternalReaderChapter({
    required this.key,
    required this.title,
    required this.resolve,
  });

  final String key;
  final String title;
  final Future<ExternalReaderMediaEntry> Function() resolve;
}

typedef ExternalReaderChapterBatch = ({
  List<ExternalReaderChapter> chapters,
  bool hasMore,
});

/// The route or lane owns this catalog; the first work is already resolved.
final class ExternalReaderChapterCollection {
  const ExternalReaderChapterCollection({
    required this.title,
    required this.chapters,
    required this.first,
    required this.loadFailedLabel,
    this.loadMore,
  });

  final String title;
  final List<ExternalReaderChapter> chapters;
  final ExternalReaderMediaEntry first;
  final String loadFailedLabel;
  final Future<ExternalReaderChapterBatch> Function()? loadMore;
}

/// Keeps the catalog and active work together across native chapter jumps.
/// Chapter jumps keep the route/lane mounted and reset only the chapter viewer,
/// so image, progress, and source actions stay scoped to that work.
final class ExternalReaderChapterSession extends ChangeNotifier {
  ExternalReaderChapterSession(this.collection)
    : _entry = collection.first,
      _hasMore = collection.loadMore != null {
    _append(collection.chapters);
    assert(_refs.isNotEmpty);
    _registry.register(_entry);
  }

  final ExternalReaderChapterCollection collection;
  final _registry = ExternalReaderMediaRegistry.instance;
  final _works = <ExternalReaderChapter>[];
  final _refs = <UnifiedComicChapterRef>[];
  final _indices = <String, int>{};
  final _resolved = <int, ExternalReaderMediaEntry>{};
  final _resolving = <int, Future<ExternalReaderMediaEntry>>{};
  late List<UnifiedComicChapterRef> _chapterRefs = List.unmodifiable(_refs);
  ExternalReaderMediaEntry _entry;
  int _index = 0;
  bool _hasMore;
  bool _disposed = false;
  bool _opening = false;
  Future<void>? _loadingMore;

  ExternalReaderMediaEntry get entry => _entry;
  List<UnifiedComicChapterRef> get chapterRefs => _chapterRefs;
  UnifiedComicChapterRef get current => _refs[_index];
  bool get hasMore => _hasMore;
  bool get havePrevious => _index > 0;
  bool get haveNext => _index + 1 < _refs.length || _hasMore;

  ExternalReaderChapterLaunch get launch => ExternalReaderChapterLaunch(
    session: this,
    snapshot: _registry
        .buildReadLaunch(_entry, chapter: current, chapterRefs: chapterRefs)
        .snapshot,
  );

  Future<void> openAdjacent({required bool previous}) async {
    if (_opening || _disposed) return;
    final index = _index + (previous ? -1 : 1);
    if (index < 0) return;
    _opening = true;
    try {
      while (!_disposed && index >= _works.length && _hasMore) {
        await loadMore();
      }
      if (!_disposed && index < _works.length) await _open(index);
    } finally {
      _opening = false;
    }
  }

  Future<void> openChapter(String key) async {
    final index = _indices[key];
    if (_opening || _disposed || index == null) return;
    _opening = true;
    try {
      await _open(index);
    } finally {
      _opening = false;
    }
  }

  Future<void> _open(int index) async {
    if (index == _index) return;
    final resolved = await _resolve(index);
    if (_disposed) return;
    _registry.register(resolved);
    _entry = resolved;
    _index = index;
    notifyListeners();
  }

  /// Resolve the next work without changing the active work or its actions.
  /// Chapter jumps share pending requests and reuse completed preloads.
  Future<({UnifiedComicChapterRef chapter, ExternalReaderMediaEntry entry})?>
  prepareFollowingChapter(UnifiedComicChapterRef anchor, int offset) async {
    final anchorIndex = _indices[anchor.id];
    if (_disposed || anchorIndex == null || anchorIndex != _index) return null;
    final index = anchorIndex + offset;
    if (offset <= 0) return null;
    while (index >= _works.length && _hasMore) {
      await loadMore();
      if (_disposed || anchorIndex != _index) return null;
    }
    if (index >= _works.length) return null;
    final entry = await _resolve(index);
    if (_disposed || anchorIndex != _index) return null;
    _registry.register(entry);
    return (chapter: _refs[index], entry: entry);
  }

  Future<ExternalReaderMediaEntry> _resolve(int index) {
    if (index == _index) return Future.value(_entry);
    final cached = _resolved.remove(index);
    if (cached != null) {
      _resolved[index] = cached;
      return Future.value(cached);
    }
    return _resolving.putIfAbsent(index, () async {
      try {
        final entry = await Future.sync(_works[index].resolve);
        if (!_disposed) {
          // A catalog can have hundreds of works. Keep only a small window
          // of resolved page lists, independent of the catalog size.
          _resolved[index] = entry;
          if (_resolved.length > 8) _resolved.remove(_resolved.keys.first);
        }
        return entry;
      } finally {
        _resolving.remove(index);
      }
    });
  }

  Future<void> loadMore() {
    if (_disposed || !_hasMore) return Future.value();
    return _loadingMore ??= _fetchMore().whenComplete(
      () => _loadingMore = null,
    );
  }

  Future<void> _fetchMore() async {
    final page = await collection.loadMore!();
    if (_disposed) return;
    _append(page.chapters);
    _hasMore = page.hasMore;
    notifyListeners();
  }

  void _append(List<ExternalReaderChapter> chapters) {
    for (final work in chapters) {
      if (_indices.containsKey(work.key)) continue;
      _indices[work.key] = _works.length;
      _works.add(work);
      _refs.add(
        UnifiedComicChapterRef(
          id: work.key,
          name: work.title,
          order: _works.length,
          requestId: work.key,
          logicalKey: work.key,
          storageChapterId: work.key,
        ),
      );
    }
    _chapterRefs = List.unmodifiable(_refs);
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

/// Uses the ordinary prefetched snapshot path, never the plugin fallback.
final class ExternalReaderChapterLaunch extends PluginReadLaunch {
  ExternalReaderChapterLaunch({required this.session, required super.snapshot})
    : super(
        comicId: session.entry.comicId,
        chapterRefs: session.chapterRefs,
        fetchedChapterKeys: {session.current.requestId},
      );

  final ExternalReaderChapterSession session;
}
