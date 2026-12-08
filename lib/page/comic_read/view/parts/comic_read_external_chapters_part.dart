part of '../comic_read.dart';

class _ExternalReaderChapterHost extends StatefulWidget {
  const _ExternalReaderChapterHost({
    super.key,
    required this.collection,
    required this.stringSelectCubit,
  });

  final ExternalReaderChapterCollection collection;
  final StringSelectCubit stringSelectCubit;

  @override
  State<_ExternalReaderChapterHost> createState() =>
      _ExternalReaderChapterHostState();
}

class _ExternalReaderChapterHostState
    extends State<_ExternalReaderChapterHost> {
  late final _session = ExternalReaderChapterSession(widget.collection);

  @override
  void dispose() {
    _session.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _session,
    builder: (context, _) {
      final entry = _session.entry;
      final chapter = _session.current;
      return ComicReadPage(
        key: ValueKey(chapter.id),
        comicId: entry.comicId,
        order: chapter.order,
        chapterId: chapter.id,
        requestId: chapter.requestId,
        logicalKey: chapter.logicalKey,
        storageChapterId: entry.comicId,
        chapterExtern: {
          if (entry.initialPage > 0)
            ExternalReaderMediaRegistry.initialPageKey: entry.initialPage,
        },
        epsNumber: _session.chapterRefs.length,
        from: entry.sourceId,
        stringSelectCubit: widget.stringSelectCubit,
        type: ComicEntryType.normal,
        comicInfo: _session.launch,
      );
    },
  );
}
