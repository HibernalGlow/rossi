import 'dart:io';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/object_box/model.dart';
import 'package:zephyr/page/comic_edit/method/comic_edit_document.dart';
import 'package:zephyr/page/comic_edit/method/comic_edit_service.dart';
import 'package:zephyr/widgets/toast.dart';

class ComicEditState {
  const ComicEditState({
    this.loading = true,
    this.busy = false,
    this.imageRevision = 0,
    this.locked = false,
    this.error = '',
    this.record,
    this.document,
    this.selectedChapterId = '',
    this.selectedImagePaths = const <String>{},
  });

  final bool loading;
  final bool busy;
  final Object imageRevision;
  final bool locked;
  final String error;
  final UnifiedComicDownload? record;
  final ComicEditDocument? document;
  final String selectedChapterId;
  final Set<String> selectedImagePaths;

  List<Map<String, dynamic>> get chapters =>
      document?.chapterMaps ?? const <Map<String, dynamic>>[];

  String get title => document?.title ?? record?.title ?? '';

  Map<String, dynamic> get cover =>
      document?.cover ?? const <String, dynamic>{};

  Map<String, dynamic>? get selectedChapter {
    final id = selectedChapterId;
    for (final chapter in chapters) {
      if (comicEditChapterId(chapter) == id) return chapter;
    }
    return chapters.isEmpty ? null : chapters.first;
  }

  List<Map<String, dynamic>> get selectedImages {
    final chapter = selectedChapter;
    if (chapter == null) return const <Map<String, dynamic>>[];
    return ((chapter['images'] as List?) ?? const <dynamic>[])
        .whereType<Map>()
        .map((image) => Map<String, dynamic>.from(image))
        .toList();
  }

  ComicEditState copyWith({
    bool? loading,
    bool? busy,
    Object? imageRevision,
    bool? locked,
    String? error,
    UnifiedComicDownload? record,
    ComicEditDocument? document,
    String? selectedChapterId,
    Set<String>? selectedImagePaths,
  }) {
    return ComicEditState(
      loading: loading ?? this.loading,
      busy: busy ?? this.busy,
      imageRevision: imageRevision ?? this.imageRevision,
      locked: locked ?? this.locked,
      error: error ?? this.error,
      record: record ?? this.record,
      document: document ?? this.document,
      selectedChapterId: selectedChapterId ?? this.selectedChapterId,
      selectedImagePaths: selectedImagePaths ?? this.selectedImagePaths,
    );
  }
}

class ComicEditCubit extends Cubit<ComicEditState> {
  ComicEditCubit({required this.from, required this.comicId})
    : super(const ComicEditState());

  final String from;
  final String comicId;

  static const _service = ComicEditService();

  Future<void> load() async {
    if (isClosed || state.busy) return;
    emit(state.copyWith(loading: true, error: ''));
    try {
      final record = await _service.findRecord(from, comicId);
      if (isClosed) return;
      if (record == null) {
        emit(ComicEditState(loading: false, error: t.comicEdit.notFound));
        return;
      }
      if (await _service.hasIncompleteDownload(from, comicId)) {
        if (isClosed) return;
        emit(state.copyWith(loading: false, locked: true, record: record));
        return;
      }
      final document = _service.loadDocument(record);
      emit(
        state.copyWith(
          loading: false,
          locked: false,
          imageRevision: Object(),
          record: record,
          document: document,
          selectedChapterId: _resolveSelectedChapter(
            document,
            state.selectedChapterId,
          ),
          selectedImagePaths: const <String>{},
        ),
      );
    } catch (e) {
      if (!isClosed) emit(state.copyWith(loading: false, error: e.toString()));
    }
  }

  Future<void> saveTitle(String value) async {
    if (value.trim().isEmpty) {
      emit(state.copyWith(error: t.comicEdit.titleEmpty));
      return;
    }
    await _run(
      () => _service.updateTitle(from: from, comicId: comicId, title: value),
      successMessage: t.comicEdit.saveSuccess,
    );
  }

  Future<void> saveCover(File file) {
    return _run(
      () => _service.updateCover(from: from, comicId: comicId, source: file),
      successMessage: t.comicEdit.coverUpdated,
      bumpImageRevision: true,
    );
  }

  Future<void> saveCoverFromImage(String chapterId, String imagePath) {
    return _run(
      () => _service.updateCoverFromImage(
        from: from,
        comicId: comicId,
        chapterId: chapterId,
        imagePath: imagePath,
      ),
      successMessage: t.comicEdit.coverUpdated,
      bumpImageRevision: true,
    );
  }

  Future<void> renameChapter(String chapterId, String name) async {
    if (name.trim().isEmpty) {
      emit(state.copyWith(error: t.comicEdit.chapterNameEmpty));
      return;
    }
    await _run(
      () => _service.renameChapter(
        from: from,
        comicId: comicId,
        chapterId: chapterId,
        name: name,
      ),
      successMessage: t.comicEdit.chapterRenamed,
    );
  }

  Future<void> addChapter(String name) async {
    if (name.trim().isEmpty) {
      emit(state.copyWith(error: t.comicEdit.chapterNameEmpty));
      return;
    }
    await _run(
      () => _service.addChapter(from: from, comicId: comicId, name: name),
      successMessage: t.comicEdit.chapterAdded,
      selectChapter: (document) => document.chapterMaps.isEmpty
          ? ''
          : comicEditChapterId(document.chapterMaps.last),
    );
  }

  Future<void> deleteChapter(String chapterId) async {
    if (chapterId.trim().isEmpty) return;
    await _run(
      () => _service.deleteChapter(
        from: from,
        comicId: comicId,
        chapterId: chapterId,
      ),
      successMessage: t.comicEdit.chapterDeleted,
      bumpImageRevision: true,
    );
  }

  Future<void> setChapterVolume(String chapterId, String groupTitle) async {
    await _run(
      () => _service.setChapterVolume(
        from: from,
        comicId: comicId,
        chapterId: chapterId,
        groupTitle: groupTitle,
      ),
      successMessage: t.comicEdit.volumeUpdated,
    );
  }

  Future<void> importImagesToChapter(String chapterId, List<File> files) async {
    if (files.isEmpty || chapterId.isEmpty) return;
    await _run(
      () => _service.importImagesToChapter(
        from: from,
        comicId: comicId,
        chapterId: chapterId,
        files: files,
      ),
      successMessage: t.comicEdit.imagesImported(count: files.length),
      selectChapter: (_) => chapterId,
      bumpImageRevision: true,
    );
  }

  Future<void> importChaptersFromPath({
    required String sourcePath,
    required bool isDirectory,
    String? cleanupRoot,
    String uncategorizedName = '未分类',
  }) async {
    await _run(
      () => _service.importChaptersFromPath(
        from: from,
        comicId: comicId,
        sourcePath: sourcePath,
        isDirectory: isDirectory,
        cleanupRoot: cleanupRoot,
        uncategorizedName: uncategorizedName,
      ),
      successMessage: t.comicEdit.chaptersImported,
      bumpImageRevision: true,
    );
  }

  Future<void> reorderChapters(int oldIndex, int newIndex) async {
    if (isClosed || state.busy || state.loading || state.locked) return;
    final chapters = state.chapters;
    if (oldIndex < 0 || oldIndex >= chapters.length) return;
    if (newIndex < 0 || newIndex >= chapters.length) return;
    if (oldIndex == newIndex) return;

    final ordered = chapters.map(comicEditChapterId).toList();
    final moved = ordered.removeAt(oldIndex);
    ordered.insert(newIndex, moved);

    final document = state.document;
    if (document == null) return;
    emit(state.copyWith(document: document.reorderChapters(ordered)));
    await _run(
      () => _service.reorderChapters(
        from: from,
        comicId: comicId,
        orderedChapterIds: ordered,
      ),
    );
    if (!isClosed && state.error.isNotEmpty) {
      await load();
    }
  }

  void selectChapter(String chapterId) {
    if (isClosed || chapterId == state.selectedChapterId) return;
    emit(
      state.copyWith(
        selectedChapterId: chapterId,
        selectedImagePaths: const <String>{},
      ),
    );
  }

  void toggleImage(String path) {
    if (isClosed) return;
    final next = Set<String>.from(state.selectedImagePaths);
    if (!next.add(path)) {
      next.remove(path);
    }
    emit(state.copyWith(selectedImagePaths: next));
  }

  void selectAllImages() {
    if (isClosed) return;
    final paths = state.selectedImages
        .map((image) => image['path']?.toString() ?? '')
        .where((path) => path.isNotEmpty)
        .toSet();
    emit(state.copyWith(selectedImagePaths: paths));
  }

  void clearSelection() {
    if (isClosed || state.selectedImagePaths.isEmpty) return;
    emit(state.copyWith(selectedImagePaths: const <String>{}));
  }

  Future<void> reorderImages(List<String> orderedPaths) async {
    if (isClosed || state.busy || state.loading || state.locked) return;
    final document = state.document;
    final chapterId = state.selectedChapterId;
    if (document == null || chapterId.isEmpty) return;

    final currentPaths = state.selectedImages
        .map((image) => image['path']?.toString() ?? '')
        .where((path) => path.isNotEmpty)
        .toList();
    if (_listEquals(currentPaths, orderedPaths)) return;

    final optimistic = document.reorderImages(chapterId, orderedPaths);
    emit(
      state.copyWith(
        document: optimistic,
        selectedImagePaths: const <String>{},
      ),
    );
    await _run(
      () => _service.reorderImages(
        from: from,
        comicId: comicId,
        chapterId: chapterId,
        orderedPaths: orderedPaths,
      ),
    );
    if (!isClosed && state.error.isNotEmpty) {
      await load();
    }
  }

  Future<void> deleteSelectedImages() async {
    final paths = state.selectedImagePaths.toList();
    if (paths.isEmpty) return;
    final chapterId = state.selectedChapterId;
    await _run(
      () => _service.deleteImages(
        from: from,
        comicId: comicId,
        chapterId: chapterId,
        imagePaths: paths,
      ),
      successMessage: t.comicEdit.deletedCount(count: paths.length),
      bumpImageRevision: true,
    );
  }

  Future<void> moveSelectedToChapter(String targetChapterId) async {
    final paths = state.selectedImagePaths.toList();
    if (paths.isEmpty) return;
    final sourceChapterId = state.selectedChapterId;
    await _run(
      () => _service.moveImages(
        from: from,
        comicId: comicId,
        sourceChapterId: sourceChapterId,
        targetChapterId: targetChapterId,
        imagePaths: paths,
      ),
      successMessage: t.comicEdit.movedCount(count: paths.length),
      selectChapter: (_) => targetChapterId,
      bumpImageRevision: true,
    );
  }

  Future<void> _run(
    Future<ComicEditDocument> Function() action, {
    String? successMessage,
    String Function(ComicEditDocument document)? selectChapter,
    bool bumpImageRevision = false,
  }) async {
    if (isClosed || state.busy || state.loading || state.locked) return;
    emit(state.copyWith(busy: true, error: ''));
    try {
      final document = await action();
      if (isClosed) return;
      final record = await _service.findRecord(from, comicId);
      if (isClosed) return;
      final selectedChapterId =
          selectChapter?.call(document) ??
          _resolveSelectedChapter(document, state.selectedChapterId);
      emit(
        state.copyWith(
          busy: false,
          record: record,
          document: document,
          imageRevision: bumpImageRevision ? Object() : null,
          selectedChapterId: selectedChapterId,
          selectedImagePaths: const <String>{},
        ),
      );
      if (successMessage != null) {
        showSuccessToast(successMessage);
      }
    } on ComicEditLockedException {
      if (!isClosed) emit(state.copyWith(busy: false, locked: true));
    } catch (e) {
      if (!isClosed) emit(state.copyWith(busy: false, error: e.toString()));
    }
  }

  String _resolveSelectedChapter(ComicEditDocument document, String current) {
    final chapters = document.chapterMaps;
    if (chapters.isEmpty) return '';
    for (final chapter in chapters) {
      if (comicEditChapterId(chapter) == current) return current;
    }
    return comicEditChapterId(chapters.first);
  }

  bool _listEquals(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}
