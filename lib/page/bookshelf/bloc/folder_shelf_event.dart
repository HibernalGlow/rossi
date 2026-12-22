import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:zephyr/page/bookshelf/cubit/search_status.dart';

part 'folder_shelf_event.freezed.dart';

@freezed
sealed class FolderShelfEvent with _$FolderShelfEvent {
  const factory FolderShelfEvent.loadRequested({
    SearchStatusState? search,
    bool? hideFolders,
    bool? hideFolderComics,
  }) = FolderShelfLoadRequested;
  const factory FolderShelfEvent.loadMoreRequested() =
      FolderShelfLoadMoreRequested;
  const factory FolderShelfEvent.enterFolder(String path) =
      FolderShelfEnterFolder;
  const factory FolderShelfEvent.goBack() = FolderShelfGoBack;
  const factory FolderShelfEvent.goHome() = FolderShelfGoHome;
  const factory FolderShelfEvent.toggleSort() = FolderShelfToggleSort;
  const factory FolderShelfEvent.createFolder(String name) =
      FolderShelfCreateFolder;
  const factory FolderShelfEvent.deleteFolder(String path) =
      FolderShelfDeleteFolder;
  const factory FolderShelfEvent.renameFolder(String path, String newName) =
      FolderShelfRenameFolder;
  const factory FolderShelfEvent.reorderFolders(List<String> orderedSyncIds) =
      FolderShelfReorderFolders;
  const factory FolderShelfEvent.resetFolderOrder() =
      FolderShelfResetFolderOrder;
  const factory FolderShelfEvent.enterSelectionMode() =
      FolderShelfEnterSelectionMode;
  const factory FolderShelfEvent.exitSelectionMode() =
      FolderShelfExitSelectionMode;
  const factory FolderShelfEvent.toggleFolderSelection(String path) =
      FolderShelfToggleFolderSelection;
  const factory FolderShelfEvent.toggleComicSelection(String comicUniqueKey) =
      FolderShelfToggleComicSelection;
  const factory FolderShelfEvent.selectRange(
    Set<String> folders,
    Set<String> comics,
  ) = FolderShelfSelectRange;
  const factory FolderShelfEvent.dissolveFolders(Set<String> paths) =
      FolderShelfDissolveFolders;
  const factory FolderShelfEvent.selectAll() = FolderShelfSelectAll;
  const factory FolderShelfEvent.moveSelected(
    Set<String> targetPaths, {
    Set<String>? sourceFolderPaths,
    Set<String>? sourceComicKeys,
    String? createFolderName,
  }) = FolderShelfMoveSelected;
  const factory FolderShelfEvent.copySelected(Set<String> targetPaths) =
      FolderShelfCopySelected;
  const factory FolderShelfEvent.deleteSelected() = FolderShelfDeleteSelected;
}
