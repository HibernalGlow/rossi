import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/object_box/model.dart';
import 'package:zephyr/page/bookshelf/cubit/search_status.dart';
import 'package:zephyr/page/bookshelf/models/shelf_page_mode.dart';
import 'package:zephyr/widgets/comic_simplify_entry/comic_simplify_entry_info.dart';

part 'folder_shelf_state.freezed.dart';

const String kFolderShelfRootPath = '';

@freezed
abstract class FolderShelfState with _$FolderShelfState {
  const factory FolderShelfState({
    required ShelfPageMode mode,
    @Default(kFolderShelfRootPath) String currentPath,

    /// 隐藏文件夹（平铺模式）：不展示文件夹层级，漫画跨文件夹混排。
    @Default(false) bool hideFolders,

    /// 隐藏文件夹及其内部漫画：仅展示根目录漫画。
    @Default(false) bool hideFolderComics,
    @Default(<ComicFolder>[]) List<ComicFolder> folders,
    @Default(<String, int>{}) Map<String, int> folderComicCounts,
    @Default(<String, ComicSimplifyEntryInfo>{})
    Map<String, ComicSimplifyEntryInfo> folderCovers,
    @Default(<ComicSimplifyEntryInfo>[]) List<ComicSimplifyEntryInfo> comics,
    @Default(<String, String>{}) Map<String, String> comicSearchTexts,
    @Default(<String>{}) Set<String> unreadComicKeys,
    SearchStatusState? search,
    @Default(false) bool isLoading,
    @Default(false) bool isLoadingMore,

    /// 下一页的原始行偏移（链接/历史）。
    @Default(0) int nextOffset,

    /// 是否还有更多页。
    @Default(false) bool hasMore,
    String? error,
    @Default(false) bool sortAscending,
    @Default(false) bool selectionMode,
    @Default(<String>{}) Set<String> selectedFolderPaths,
    @Default(<String>{}) Set<String> selectedComicKeys,
  }) = _FolderShelfState;

  const FolderShelfState._();

  bool get isRoot => currentPath == kFolderShelfRootPath;

  bool get hasSelection =>
      selectedFolderPaths.isNotEmpty || selectedComicKeys.isNotEmpty;

  int get selectedCount =>
      selectedFolderPaths.length + selectedComicKeys.length;

  List<String> get breadcrumbSegments => [
    _modeLabel(mode),
    ...currentPath.split('/').where((part) => part.isNotEmpty),
  ];

  String get breadcrumbTitle => breadcrumbSegments.join(' / ');

  static String _modeLabel(ShelfPageMode mode) {
    return switch (mode) {
      ShelfPageMode.favorite => t.bookshelf.favorite,
      ShelfPageMode.history => t.bookshelf.history,
      ShelfPageMode.download => t.bookshelf.download,
    };
  }
}
