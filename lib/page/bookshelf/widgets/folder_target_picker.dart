import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:zephyr/config/global/global_setting.dart'
    show eInkInstantRoutes;
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/page/bookshelf/bloc/folder_shelf_state.dart';
import 'package:zephyr/page/bookshelf/method/shelf_load_isolate.dart';
import 'package:zephyr/page/bookshelf/widgets/create_folder_dialog.dart';
import 'package:zephyr/page/bookshelf/widgets/folder_shelf_item.dart';
import 'package:zephyr/main.dart';
import 'package:zephyr/object_box/model.dart';
import 'package:zephyr/page/bookshelf/service/comic_folder_service.dart';
import 'package:zephyr/page/bookshelf/service/folder_cover_service.dart';
import 'package:zephyr/type/pipe.dart';
import 'package:zephyr/ui/ui.dart';
import 'package:zephyr/util/text/chinese_convert.dart';
import 'package:zephyr/widgets/comic_simplify_entry/comic_simplify_entry_info.dart';
import 'package:zephyr/widgets/comic_simplify_entry/cover.dart';
import 'package:zephyr/widgets/toast.dart';

/// 文件夹目标选择器（书架移动/复制 + 详情页本地收藏共用，CalmUI 版）。
///
/// 路径以 `/a/b` 形式表示；根目录用 [kComicFolderRootPath]（空串）表示。
/// 返回选中的路径集合；返回 null 表示用户取消了选择。
/// [allowEmptyConfirm] 为 true 时允许空选确认（详情页用空选表示取消收藏）。
/// [sortAscending] 与书架文件夹的排序保持一致（true 为创建时间升序）。
/// [initialFolders] 与 [initialFolderCovers] 主要供测试或已预取数据的调用方注入；
/// 未传 [initialFolderCovers] 时会在弹窗打开后异步加载文件夹封面。
Future<Set<String>?> showFolderTargetPicker(
  BuildContext context, {
  required ComicFolderType type,
  Set<String> initialSelectedPaths = const {},
  bool multiSelect = true,
  bool rootEnabled = true,
  Set<String> disabledSyncIds = const {},
  bool allowCreateFolder = true,
  bool allowEmptyConfirm = false,
  String? title,
  String? currentSyncId,
  bool sortAscending = false,
  FolderShelfState? shelf,
  List<ComicFolder>? availableFolders,
  List<ComicFolder>? initialFolders,
  Map<String, ComicSimplifyEntryInfo>? initialFolderCovers,
}) async {
  final folders =
      initialFolders ??
      availableFolders ??
      await ComicFolderService.listAllFolders(
        type,
        sortAscending: sortAscending,
      );
  if (!context.mounted) return null;
  final syncIdMap = <String, ComicFolder>{
    for (final folder in folders) folder.syncId: folder,
  };
  final pathMap = <String, String>{
    for (final folder in folders)
      folder.syncId: ComicFolderService.folderPath(
        folder,
        syncIdMap: syncIdMap,
      ),
  };

  // 选中项放在 ValueNotifier 里：弹窗正文与底部「确定」按钮分处两棵子树，
  // 只有共享同一个可监听草稿，禁用态才能随勾选即时刷新。
  final selected = ValueNotifier<Set<String>>(
    Set<String>.from(initialSelectedPaths),
  );
  final result = await showCalmDialog<Set<String>>(
    context,
    title: title ?? t.bookshelf.selectTargetFolder,
    icon: Icons.drive_file_move_outline,
    maxWidth: 460,
    bodyBuilder: (dialogContext) => _FolderTargetPickerBody(
      type: type,
      shelf: shelf,
      initialFolders: folders,
      initialSyncIdMap: syncIdMap,
      initialPathMap: pathMap,
      initialFolderCovers: initialFolderCovers,
      multiSelect: multiSelect,
      rootEnabled: rootEnabled,
      allowCreateFolder: allowCreateFolder,
      disabledSyncIds: disabledSyncIds,
      currentSyncId: currentSyncId,
      sortAscending: sortAscending,
      selected: selected,
    ),
    actionsBuilder: (dialogContext) => [
      CalmButton(
        label: t.common.cancel,
        variant: CalmButtonVariant.ghost,
        onPressed: () => Navigator.of(dialogContext).pop(),
      ),
      ValueListenableBuilder<Set<String>>(
        valueListenable: selected,
        builder: (context, value, _) => CalmButton(
          label: t.common.ok,
          variant: CalmButtonVariant.primary,
          onPressed: allowEmptyConfirm || value.isNotEmpty
              ? () => Navigator.of(dialogContext).pop(Set<String>.from(value))
              : null,
        ),
      ),
    ],
  );
  selected.dispose();
  return result;
}

/// 选择器正文：文件夹搜索框 + 树形列表（带封面缩略图）+ 新建文件夹入口。
class _FolderTargetPickerBody extends StatefulWidget {
  const _FolderTargetPickerBody({
    required this.type,
    required this.shelf,
    required this.initialFolders,
    required this.initialSyncIdMap,
    required this.initialPathMap,
    required this.initialFolderCovers,
    required this.multiSelect,
    required this.rootEnabled,
    required this.allowCreateFolder,
    required this.disabledSyncIds,
    required this.currentSyncId,
    required this.sortAscending,
    required this.selected,
  });

  final ComicFolderType type;
  final FolderShelfState? shelf;
  final List<ComicFolder> initialFolders;
  final Map<String, ComicFolder> initialSyncIdMap;
  final Map<String, String> initialPathMap;
  final Map<String, ComicSimplifyEntryInfo>? initialFolderCovers;
  final bool multiSelect;
  final bool rootEnabled;
  final bool allowCreateFolder;
  final Set<String> disabledSyncIds;
  final String? currentSyncId;
  final bool sortAscending;
  final ValueNotifier<Set<String>> selected;

  @override
  State<_FolderTargetPickerBody> createState() =>
      _FolderTargetPickerBodyState();
}

class _FolderTargetPickerBodyState extends State<_FolderTargetPickerBody>
    with SingleTickerProviderStateMixin {
  late final _reveal = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 120),
    value: 1,
  );
  late final _opacity = _reveal.drive(CurveTween(curve: Curves.easeOut));

  late List<ComicFolder> _folders = widget.initialFolders;
  late Map<String, ComicFolder> _syncIdMap = widget.initialSyncIdMap;
  late Map<String, String> _pathMap = widget.initialPathMap;
  late Map<String, ComicSimplifyEntryInfo> _folderCovers =
      widget.initialFolderCovers ?? const <String, ComicSimplifyEntryInfo>{};

  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  String _path = kComicFolderRootPath;
  final _previews = <String, Future<ShelfLoadResult>>{};

  /// 展开状态按路径存：新建文件夹后路径集合会重建，用路径做 key 才不会丢。
  late final Set<String> _expandedPaths = _initialExpandedPaths();

  @override
  void initState() {
    super.initState();
    if (widget.initialFolderCovers == null && _folders.isNotEmpty) {
      unawaited(_loadFolderCovers(_folders));
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _reveal.dispose();
    super.dispose();
  }

  void _openPath(String path) {
    if (path == _path) return;
    setState(() => _path = path);
    if (eInkInstantRoutes || MediaQuery.disableAnimationsOf(context)) {
      _reveal.value = 1;
    } else {
      _reveal.forward(from: 0);
    }
  }

  /// 预选中子文件夹时把祖先链一并展开，否则用户看到「已勾选」却找不到它。
  Set<String> _initialExpandedPaths() {
    final expanded = <String>{};
    for (final path in widget.selected.value) {
      var candidate = _parentPathOf(path);
      while (candidate.isNotEmpty) {
        expanded.add(candidate);
        candidate = _parentPathOf(candidate);
      }
    }
    return expanded;
  }

  static String _parentPathOf(String path) {
    if (path.isEmpty) return '';
    final trimmed = path.endsWith('/')
        ? path.substring(0, path.length - 1)
        : path;
    final index = trimmed.lastIndexOf('/');
    if (index <= 0) return kComicFolderRootPath;
    return trimmed.substring(0, index);
  }

  Future<void> _loadFolderCovers(List<ComicFolder> folders) async {
    try {
      final covers = await FolderCoverService.resolveFolderCovers(
        folders,
        widget.type,
      );
      if (!mounted) return;
      setState(() => _folderCovers = covers);
    } catch (e, st) {
      logger.w('加载目标文件夹封面失败', error: e, stackTrace: st);
    }
  }

  Future<void> _reloadFolders() async {
    final folders = await ComicFolderService.listAllFolders(
      widget.type,
      sortAscending: widget.sortAscending,
    );
    final syncIdMap = {for (final folder in folders) folder.syncId: folder};
    final pathMap = {
      for (final folder in folders)
        folder.syncId: ComicFolderService.folderPath(
          folder,
          syncIdMap: syncIdMap,
        ),
    };
    _folders = folders;
    _syncIdMap = syncIdMap;
    _pathMap = pathMap;
    await _loadFolderCovers(folders);
  }

  void _onSearchChanged(String value) {
    // 输入框通过 controller 同步清空或用户敲字都走这里更新过滤态。
    final normalized = value.trim();
    if (normalized == _searchQuery) return;
    setState(() => _searchQuery = normalized);
  }

  void _togglePath(String path) {
    final current = widget.selected.value;
    if (!widget.multiSelect) {
      widget.selected.value = <String>{path};
      return;
    }
    widget.selected.value = current.contains(path)
        ? (Set<String>.from(current)..remove(path))
        : (Set<String>.from(current)..add(path));
  }

  Future<void> _createFolderAtRoot() => _createFolder(kComicFolderRootPath);

  /// 在 [parentPath] 下新建文件夹；成功后展开父级并选中新文件夹。
  Future<void> _createFolder(String parentPath) async {
    final name = (await showCreateFolderDialog(
      context,
      siblingNames: _folders
          .where((f) => _parentPathOf(_pathMap[f.syncId]!) == parentPath)
          .map((f) => f.name),
    ))?.name;
    if (name == null || name.trim().isEmpty) return;
    try {
      final folder = await ComicFolderService.createFolder(
        parentPath,
        name.trim(),
        widget.type,
      );
      await _reloadFolders();
      if (!mounted) return;
      final newPath = ComicFolderService.folderPath(
        folder,
        syncIdMap: _syncIdMap,
      );
      setState(() {
        if (parentPath != kComicFolderRootPath) _expandedPaths.add(parentPath);
      });
      widget.selected.value = widget.multiSelect
          ? (Set<String>.from(widget.selected.value)..add(newPath))
          : <String>{newPath};
    } catch (e) {
      logger.e(e);
      showErrorToast(e.toString());
    }
  }

  bool _isForbiddenSyncId(String syncId) {
    final isCurrentPath =
        widget.currentSyncId != null && syncId == widget.currentSyncId;
    return isCurrentPath || widget.disabledSyncIds.contains(syncId);
  }

  List<_VisibleFolderTreeItem> _flattenVisibleTree(List<FolderNode> forest) {
    final items = <_VisibleFolderTreeItem>[];
    void visit(FolderNode node, int depth) {
      final path = _pathMap[node.folder.syncId] ?? '/${node.folder.name}';
      items.add(_VisibleFolderTreeItem(node: node, depth: depth, path: path));
      if (node.children.isNotEmpty && _expandedPaths.contains(path)) {
        for (final child in node.children) {
          visit(child, depth + 1);
        }
      }
    }

    for (final root in forest) {
      visit(root, 0);
    }
    return items;
  }

  List<ComicFolder> _filterFolders(String normalizedKeyword) {
    return _folders.where((folder) {
      final path = _pathMap[folder.syncId] ?? '/${folder.name}';
      return normalizeSearchText(folder.name).contains(normalizedKeyword) ||
          normalizeSearchText(path).contains(normalizedKeyword);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final normalizedKeyword = normalizeSearchText(_searchQuery);
    final isSearching = normalizedKeyword.isNotEmpty;
    final visibleNodes = isSearching || widget.shelf != null
        ? const <_VisibleFolderTreeItem>[]
        : _flattenVisibleTree(buildFolderForest(_folders));
    final matchedFolders = isSearching
        ? _filterFolders(normalizedKeyword)
        : const <ComicFolder>[];
    final listMaxHeight = math.min(
      360.0,
      MediaQuery.sizeOf(context).height * 0.45,
    );
    return ValueListenableBuilder<Set<String>>(
      valueListenable: widget.selected,
      builder: (context, selectedPaths, _) {
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: CalmTextField(
                controller: _searchController,
                hintText: t.bookshelf.searchFolder,
                prefixIcon: Icons.search_rounded,
                onChanged: _onSearchChanged,
              ),
            ),
            if (!isSearching) ...[
              _RootTargetTile(
                selected: selectedPaths.contains(kComicFolderRootPath),
                enabled: widget.rootEnabled,
                multiSelect: widget.multiSelect,
                onTap: () => _togglePath(kComicFolderRootPath),
                onCreateFolder: widget.allowCreateFolder
                    ? _createFolderAtRoot
                    : null,
              ),
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 4),
                child: CalmDivider(),
              ),
            ],
            if (!isSearching && widget.shelf != null)
              FadeTransition(
                opacity: _opacity,
                child: _previewGrid(widget.shelf!, selectedPaths),
              )
            else
              ConstrainedBox(
                constraints: BoxConstraints(maxHeight: listMaxHeight),
                child: isSearching && matchedFolders.isEmpty
                    ? _buildEmptySearchResult(context)
                    : ListView.builder(
                        shrinkWrap: true,
                        padding: EdgeInsets.zero,
                        itemCount: isSearching
                            ? matchedFolders.length
                            : visibleNodes.length,
                        itemBuilder: (context, index) {
                          if (isSearching) {
                            final folder = matchedFolders[index];
                            final path =
                                _pathMap[folder.syncId] ?? '/${folder.name}';
                            final parentPath = _parentPathOf(path);
                            final isForbidden = _isForbiddenSyncId(
                              folder.syncId,
                            );
                            final isSelected =
                                selectedPaths.contains(path) && !isForbidden;
                            return _FolderTargetRow(
                              folder: folder,
                              subtitle: parentPath.isEmpty
                                  ? null
                                  : parentPath.let(convertChineseForDisplay),
                              coverInfo: _folderCovers[folder.syncId],
                              selected: isSelected,
                              forbidden: isForbidden,
                              singleSelect: !widget.multiSelect,
                              onSelect: () => _togglePath(path),
                              onCreateSubfolder: widget.allowCreateFolder
                                  ? () => _createSubfolder(path)
                                  : null,
                            );
                          }
                          final item = visibleNodes[index];
                          final folder = item.node.folder;
                          final isForbidden = _isForbiddenSyncId(folder.syncId);
                          final isSelected =
                              selectedPaths.contains(item.path) && !isForbidden;
                          return Padding(
                            padding: EdgeInsets.only(left: item.depth * 18.0),
                            child: _FolderTargetRow(
                              folder: folder,
                              coverInfo: _folderCovers[folder.syncId],
                              selected: isSelected,
                              forbidden: isForbidden,
                              singleSelect: !widget.multiSelect,
                              showExpandSlot: true,
                              hasChildren: item.node.children.isNotEmpty,
                              isExpanded: _expandedPaths.contains(item.path),
                              onToggleExpand: () => setState(() {
                                if (_expandedPaths.contains(item.path)) {
                                  _expandedPaths.remove(item.path);
                                } else {
                                  _expandedPaths.add(item.path);
                                }
                              }),
                              onSelect: () => _togglePath(item.path),
                              onCreateSubfolder: widget.allowCreateFolder
                                  ? () => _createSubfolder(item.path)
                                  : null,
                            ),
                          );
                        },
                      ).withWindowsWheel(),
              ),
          ],
        );
      },
    );
  }

  // 移动和复制按层级展示真实卡片。计数、自动封面和手动封面复用书架的批量查询。
  Widget _previewGrid(FolderShelfState shelf, Set<String> selected) {
    final parts = _path.split('/').skip(1).toList();
    final children = _folders
        .where((f) => _parentPathOf(_pathMap[f.syncId]!) == _path)
        .toList();
    final parents = {for (final f in _folders) f.parentSyncId};
    if (children.isEmpty && parts.isEmpty) return const SizedBox.shrink();
    final useCurrent =
        shelf.currentPath == _path &&
        !shelf.hideFolders &&
        (shelf.search?.keyword.trim().isEmpty ?? true);
    final future = useCurrent
        ? null
        : _previews.putIfAbsent(_path, () {
            final task = ShelfLoadTask(
              mode: shelf.mode.name,
              currentPath: _path,
              keyword: '',
              sort: widget.sortAscending ? 'da' : 'dd',
              sources: shelf.search?.sources ?? const [],
              foldersOnly: true,
            );
            return database.runInIsolateWithDb(
              (db) => loadShelfInIsolate(db, task),
            );
          });
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (parts.isNotEmpty)
          CalmBreadcrumb(
            segments: [t.common.root, ...parts],
            onTapSegment: (index) =>
                _openPath(index == 0 ? '' : '/${parts.take(index).join('/')}'),
          ),
        if (children.isNotEmpty)
          SizedBox(
            height: (MediaQuery.sizeOf(context).height * .44)
                .clamp(160.0, 400.0)
                .toDouble(),
            child: FutureBuilder<ShelfLoadResult>(
              key: ValueKey(_path),
              future: future,
              builder: (context, snapshot) => GridView.builder(
                primary: false,
                padding: const EdgeInsets.all(8),
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 154,
                  childAspectRatio: .75,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                ),
                itemCount: children.length,
                itemBuilder: (context, index) {
                  final folder = children[index];
                  final id = folder.syncId;
                  final path = _pathMap[id]!;
                  final forbidden = widget.disabledSyncIds.contains(id);
                  final disabled = forbidden || id == widget.currentSyncId;
                  return Stack(
                    fit: StackFit.expand,
                    children: [
                      Opacity(
                        opacity: disabled ? .45 : 1,
                        child: FolderShelfItem(
                          folder: folder,
                          comicCount: useCurrent
                              ? shelf.folderComicCounts[path]
                              : snapshot.data?.folderComicCounts[path],
                          coverInfo: useCurrent
                              ? shelf.folderCovers[path]
                              : snapshot.data?.folderCovers[path],
                          selectionMode: !disabled,
                          isSelected: selected.contains(path),
                          onTap: disabled ? null : () => _togglePath(path),
                        ),
                      ),
                      if (parents.contains(id) && !forbidden)
                        Positioned(
                          top: 4,
                          left: 4,
                          child: CalmIconButton(
                            size: 32,
                            icon: Icons.chevron_right_rounded,
                            tooltip: path,
                            onPressed: () => _openPath(path),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildEmptySearchResult(BuildContext context) {
    final c = context.calm;
    final m = context.calmMetrics;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.folder_off_outlined, size: 28, color: c.text3),
          const SizedBox(height: 8),
          Text(
            t.bookshelf.noMatchingFolder,
            style: TextStyle(fontSize: m.bodyCompact, color: c.text3),
          ),
        ],
      ),
    );
  }

  /// 子文件夹按钮：父级未展开时先展开，再弹出命名框。
  void _createSubfolder(String parentPath) {
    if (!_expandedPaths.contains(parentPath)) {
      setState(() => _expandedPaths.add(parentPath));
    }
    _createFolder(parentPath);
  }
}

class _VisibleFolderTreeItem {
  const _VisibleFolderTreeItem({
    required this.node,
    required this.depth,
    required this.path,
  });

  final FolderNode node;
  final int depth;
  final String path;
}

class _RootTargetTile extends StatelessWidget {
  const _RootTargetTile({
    required this.selected,
    required this.enabled,
    required this.multiSelect,
    required this.onTap,
    this.onCreateFolder,
  });

  final bool selected;
  final bool enabled;
  final bool multiSelect;
  final VoidCallback onTap;

  /// 在根目录新建文件夹；与文件夹行右侧的「新建子文件夹」同一种样式。
  final VoidCallback? onCreateFolder;

  @override
  Widget build(BuildContext context) {
    final c = context.calm;
    final m = context.calmMetrics;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 140),
      decoration: BoxDecoration(
        color: selected ? c.accentSoft : c.accentSoft.withValues(alpha: 0),
        borderRadius: BorderRadius.circular(12),
      ),
      child: CalmListTile(
        title: t.common.root,
        leading: Icon(
          Icons.home_outlined,
          size: m.iconButtonIconSize,
          color: c.text2,
        ),
        onTap: enabled ? onTap : null,
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (onCreateFolder != null) ...[
              CalmIconButton(
                icon: Icons.create_new_folder_outlined,
                tooltip: t.bookshelf.createFolder,
                size: m.isMobile ? 30 : 26,
                iconSize: m.isMobile ? 16 : 14,
                onPressed: onCreateFolder,
              ),
              SizedBox(width: m.isMobile ? 12 : 10),
            ],
            multiSelect
                ? CalmCheckbox(
                    value: selected,
                    onChanged: enabled ? (_) => onTap() : null,
                  )
                : _CalmRadioDot(selected: selected, enabled: enabled),
          ],
        ),
      ),
    );
  }
}

/// 单选态圆点：与 [CalmCheckbox] 同尺寸，保证单选/多选两种模式行高一致。
class _CalmRadioDot extends StatelessWidget {
  const _CalmRadioDot({required this.selected, required this.enabled});

  final bool selected;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final c = context.calm;
    final m = context.calmMetrics;
    return AnimatedOpacity(
      opacity: enabled ? 1 : 0.45,
      duration: const Duration(milliseconds: 140),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        width: m.checkboxSize,
        height: m.checkboxSize,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: selected ? c.accent : c.accent.withValues(alpha: 0),
          border: Border.all(
            color: selected ? c.accent : c.borderStrong,
            width: 1.6,
          ),
        ),
        alignment: Alignment.center,
        child: AnimatedScale(
          scale: selected ? 1 : 0,
          duration: const Duration(milliseconds: 140),
          child: Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              color: c.accentFg,
              shape: BoxShape.circle,
            ),
          ),
        ),
      ),
    );
  }
}

class FolderNode {
  final ComicFolder folder;
  final List<FolderNode> children;

  FolderNode(this.folder) : children = [];
}

/// 按 [folders] 的现有顺序组树：同级保持数据库排序（与书架文件夹一致），
/// 先建全部节点再挂父子，避免子文件夹因创建时间晚于父级而被提前遇到并丢失。
List<FolderNode> buildFolderForest(List<ComicFolder> folders) {
  final nodes = <String, FolderNode>{
    for (final folder in folders) folder.syncId: FolderNode(folder),
  };
  final roots = <FolderNode>[];
  for (final folder in folders) {
    final node = nodes[folder.syncId]!;
    final parentSyncId = folder.parentSyncId;
    final parent = parentSyncId == null || parentSyncId.isEmpty
        ? null
        : nodes[parentSyncId];
    if (parent == null) {
      roots.add(node);
    } else {
      parent.children.add(node);
    }
  }
  return roots;
}

void collectForbiddenSyncIds(
  String syncId,
  List<ComicFolder> allFolders,
  Set<String> result,
) {
  if (!result.add(syncId)) return;
  for (final child in allFolders) {
    if (child.parentSyncId == syncId) {
      collectForbiddenSyncIds(child.syncId, allFolders, result);
    }
  }
}

/// 弹窗中的单个文件夹行（树形模式与搜索模式共用）。
class _FolderTargetRow extends StatelessWidget {
  const _FolderTargetRow({
    required this.folder,
    this.subtitle,
    this.coverInfo,
    required this.selected,
    required this.forbidden,
    required this.singleSelect,
    this.showExpandSlot = false,
    this.hasChildren = false,
    this.isExpanded = false,
    this.onToggleExpand,
    required this.onSelect,
    this.onCreateSubfolder,
  });

  final ComicFolder folder;
  final String? subtitle;
  final ComicSimplifyEntryInfo? coverInfo;
  final bool selected;
  final bool forbidden;
  final bool singleSelect;
  final bool showExpandSlot;
  final bool hasChildren;
  final bool isExpanded;
  final VoidCallback? onToggleExpand;
  final VoidCallback onSelect;
  final VoidCallback? onCreateSubfolder;

  @override
  Widget build(BuildContext context) {
    final c = context.calm;
    final m = context.calmMetrics;
    final expandSlotSize = m.isMobile ? 28.0 : 24.0;
    final thumb = _FolderCoverThumbnail(
      syncId: folder.syncId,
      coverInfo: coverInfo,
      selected: selected,
    );

    return AnimatedContainer(
      duration: const Duration(milliseconds: 140),
      decoration: BoxDecoration(
        color: selected ? c.accentSoft : c.accentSoft.withValues(alpha: 0),
        borderRadius: BorderRadius.circular(12),
      ),
      child: CalmListTile(
        title: folder.name.let(convertChineseForDisplay),
        subtitle: subtitle,
        borderRadius: 12,
        leading: showExpandSlot
            ? Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (hasChildren)
                    CalmIconButton(
                      icon: isExpanded
                          ? Icons.expand_more_rounded
                          : Icons.chevron_right_rounded,
                      size: expandSlotSize,
                      iconSize: m.isMobile ? 18 : 16,
                      onPressed: onToggleExpand,
                    )
                  else
                    SizedBox(width: expandSlotSize),
                  const SizedBox(width: 4),
                  thumb,
                ],
              )
            : thumb,
        onTap: forbidden ? null : onSelect,
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (onCreateSubfolder != null && !forbidden) ...[
              CalmIconButton(
                icon: Icons.create_new_folder_outlined,
                tooltip: t.bookshelf.createSubfolder,
                size: m.isMobile ? 30 : 26,
                iconSize: m.isMobile ? 16 : 14,
                onPressed: onCreateSubfolder,
              ),
              SizedBox(width: m.isMobile ? 12 : 10),
            ],
            Opacity(
              opacity: forbidden ? 0.45 : 1,
              child: singleSelect
                  ? _CalmRadioDot(selected: selected, enabled: !forbidden)
                  : CalmCheckbox(
                      value: selected,
                      onChanged: forbidden ? null : (_) => onSelect(),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 文件夹列表行左侧的 3:4 封面缩略图；无封面时回退到柔和文件夹图标底。
class _FolderCoverThumbnail extends StatelessWidget {
  const _FolderCoverThumbnail({
    required this.syncId,
    required this.coverInfo,
    required this.selected,
  });

  final String syncId;
  final ComicSimplifyEntryInfo? coverInfo;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final c = context.calm;
    final info = coverInfo;
    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: SizedBox(
        width: 30,
        height: 40,
        child: info == null
            ? ColoredBox(
                color: selected ? c.accentSoft : c.surface2,
                child: Icon(Icons.folder_rounded, size: 18, color: c.accent),
              )
            : CoverWidget(
                key: ValueKey(
                  'picker-folder-cover-$syncId-${info.from}:${info.id}:${info.path}',
                ),
                fileServer: info.fileServer,
                path: info.path,
                id: info.id,
                pictureType: info.pictureType,
                from: info.from,
                roundedCorner: false,
                width: 30,
                height: 40,
              ),
      ),
    );
  }
}

Widget buildFolderTreeTile({
  required BuildContext context,
  required FolderNode node,
  required Map<String, String> pathMap,
  required Set<String> expandedPaths,
  required Set<String> forbiddenSyncIds,
  required Set<String> selectedPaths,
  Map<String, ComicSimplifyEntryInfo> folderCovers = const {},
  bool singleSelect = false,
  String? currentSyncId,
  required ValueChanged<String> onToggleExpand,
  required ValueChanged<String> onSelect,

  /// 在该节点下新建子文件夹；为 null 时不在行上提供入口。
  ValueChanged<String>? onCreateSubfolder,
}) {
  final path = pathMap[node.folder.syncId] ?? '/${node.folder.name}';
  final syncId = node.folder.syncId;
  final isExpanded = expandedPaths.contains(path);
  final isCurrentPath = currentSyncId != null && syncId == currentSyncId;
  final isForbidden = isCurrentPath || forbiddenSyncIds.contains(syncId);
  final hasChildren = node.children.isNotEmpty;
  final isSelected = selectedPaths.contains(path) && !isForbidden;

  return Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _FolderTargetRow(
        folder: node.folder,
        coverInfo: folderCovers[syncId],
        selected: isSelected,
        forbidden: isForbidden,
        singleSelect: singleSelect,
        showExpandSlot: true,
        hasChildren: hasChildren,
        isExpanded: isExpanded,
        onToggleExpand: () => onToggleExpand(path),
        onSelect: () => onSelect(path),
        onCreateSubfolder: onCreateSubfolder == null
            ? null
            : () => onCreateSubfolder(path),
      ),
      if (isExpanded)
        Padding(
          padding: const EdgeInsets.only(left: 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: node.children
                .map(
                  (child) => buildFolderTreeTile(
                    context: context,
                    node: child,
                    pathMap: pathMap,
                    expandedPaths: expandedPaths,
                    forbiddenSyncIds: forbiddenSyncIds,
                    selectedPaths: selectedPaths,
                    folderCovers: folderCovers,
                    singleSelect: singleSelect,
                    currentSyncId: currentSyncId,
                    onToggleExpand: onToggleExpand,
                    onSelect: onSelect,
                    onCreateSubfolder: onCreateSubfolder,
                  ),
                )
                .toList(),
          ),
        ),
    ],
  );
}
