import 'package:material_ui/material_ui.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/object_box/model.dart';
import 'package:zephyr/page/bookshelf/bloc/folder_shelf_state.dart';
import 'package:zephyr/page/bookshelf/widgets/folder_shelf_item.dart';
import 'package:zephyr/page/bookshelf/widgets/shelf_drag_selection.dart';
import 'package:zephyr/type/enum.dart';
import 'package:venire_design_system/venire_design_system.dart';
import 'package:zephyr/widgets/comic_simplify_entry/comic_simplify_entry.dart';
import 'package:zephyr/widgets/comic_simplify_entry/comic_simplify_entry_info.dart';

typedef FolderDraft = ({String name, Set<String> folders, Set<String> comics});
typedef _Item = ({
  String id,
  String title,
  ComicFolder? folder,
  ComicSimplifyEntryInfo? cover,
});

Future<FolderDraft?> showCreateFolderDialog(
  BuildContext context, {
  required Iterable<String> siblingNames,
  FolderShelfState? selection,
}) {
  final editorKey = GlobalKey<_FolderEditorState>();
  return showCalmDialog<FolderDraft>(
    context,
    title: t.bookshelf.newFolder,
    icon: Icons.create_new_folder_outlined,
    maxWidth: 520,
    bodyBuilder: (_) => _FolderEditor(
      key: editorKey,
      selection: selection,
      names: siblingNames.toSet(),
    ),
    actionsBuilder: (dialogContext) => [
      CalmButton(
        label: t.common.cancel,
        variant: CalmButtonVariant.ghost,
        onPressed: () => Navigator.of(dialogContext).pop(),
      ),
      CalmButton(
        label: t.common.ok,
        variant: CalmButtonVariant.primary,
        onPressed: () => editorKey.currentState?._submit(),
      ),
    ],
  );
}

class _FolderEditor extends StatefulWidget {
  const _FolderEditor({
    super.key,
    required this.selection,
    required this.names,
  });

  final Set<String> names;

  final FolderShelfState? selection;

  @override
  State<_FolderEditor> createState() => _FolderEditorState();
}

class _FolderEditorState extends State<_FolderEditor> {
  final _grid = ScrollController();
  final _name = TextEditingController();
  final _items = <_Item>[];
  final _selected = <_Item>{};
  bool _adding = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final state = widget.selection;
    if (state == null) return;
    for (final folder in state.folders) {
      final path = '${state.currentPath}/${folder.name}';
      _items.add((
        id: path,
        title: folder.name,
        folder: folder,
        cover: state.folderCovers[path],
      ));
    }
    for (final comic in state.comics) {
      _items.add((
        id: comicFavoriteKey(comic.from, comic.id),
        title: comic.title,
        folder: null,
        cover: comic,
      ));
    }
    _selected.addAll(
      _items.where(
        (item) =>
            (item.folder != null
                    ? state.selectedFolderPaths
                    : state.selectedComicKeys)
                .contains(item.id),
      ),
    );
  }

  @override
  void dispose() {
    _grid.dispose();
    _name.dispose();
    super.dispose();
  }

  String get _folderName {
    final text = _name.text.trim();
    final base = text.isEmpty ? t.bookshelf.folderActions : text;
    var candidate = base;
    var suffix = 1;
    while (widget.names.contains(candidate)) {
      candidate = '$base (${++suffix})';
    }
    return candidate;
  }

  void _submit() {
    final name = _folderName;
    if (name.contains('/')) {
      setState(() => _error = t.bookshelf.folderNameSlash);
      return;
    }
    Navigator.of(context).pop<FolderDraft>((
      name: name,
      folders: {
        for (final item in _selected)
          if (item.folder != null) item.id,
      },
      comics: {
        // 自动封面使用最近加入的一本，按逆序写入使首本与预览一致。
        for (final item in _items.reversed)
          if (item.folder == null && _selected.contains(item)) item.id,
      },
    ));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.calm;
    final size = MediaQuery.sizeOf(context);
    final availableHeight =
        size.height - MediaQuery.viewInsetsOf(context).bottom;
    final previewWidth = (availableHeight * .23).clamp(128.0, 176.0).toDouble();
    final pending = _items.where(_selected.contains).toList();
    final items = _adding ? _items : pending;
    final positions = {
      for (var i = 0; i < items.length; i++) ValueKey(items[i]): i,
    };
    final preview = pending
        .where((item) => item.folder == null)
        .map((item) => item.cover)
        .whereType<ComicSimplifyEntryInfo>()
        .firstOrNull;
    final count = pending.fold<int>(
      0,
      (total, item) =>
          total +
          (item.folder == null
              ? 1
              : widget.selection?.folderComicCounts[item.id] ?? 0),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: _name,
            builder: (context, _, _) => Center(
              child: SizedBox(
                width: previewWidth,
                child: FolderShelfItem(
                  folder: ComicFolder(
                    syncId: '',
                    uniqueKey: '',
                    name: _folderName,
                    typeData: ComicFolderType.favorite.name,
                    versionVector: const {},
                    createdAt: 0,
                    updatedAt: 0,
                  ),
                  coverInfo: preview,
                  comicCount: count > 0 ? count : null,
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          CalmTextField(
            controller: _name,
            hintText: t.bookshelf.folderName,
            errorText: _error,
            onChanged: (_) {
              if (_error != null) setState(() => _error = null);
            },
            onSubmitted: (_) => _submit(),
          ),
          if (widget.selection != null) ...[
            const SizedBox(height: 12),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: Tooltip(
                message: _adding ? t.common.ok : t.bookshelf.addItems,
                child: CalmButton(
                  variant: CalmButtonVariant.ghost,
                  onPressed: () {
                    FocusScope.of(context).unfocus();
                    setState(() => _adding = !_adding);
                  },
                  label:
                      '${_adding ? t.bookshelf.addItems : t.bookshelf.pendingItems} · ${pending.length}',
                ),
              ),
            ),
            if (items.isNotEmpty)
              SizedBox(
                height: (availableHeight * .36).clamp(120.0, 320.0).toDouble(),
                child: ShelfDragSelection<_Item>(
                  controller: _grid,
                  ids: items,
                  selectionMode: _adding,
                  selected: () => {..._selected},
                  onChanged: (items) => setState(() {
                    _selected
                      ..clear()
                      ..addAll(items);
                  }),
                  child: GridView.builder(
                    controller: _grid,
                    findChildIndexCallback: (key) => positions[key],
                    primary: false,
                    gridDelegate:
                        const SliverGridDelegateWithMaxCrossAxisExtent(
                          maxCrossAxisExtent: 138,
                          childAspectRatio: .75,
                          crossAxisSpacing: 8,
                          mainAxisSpacing: 8,
                        ),
                    itemCount: items.length,
                    itemBuilder: (_, index) {
                      final item = items[index];
                      final selected = _selected.contains(item);
                      return ShelfDragItem(
                        key: ValueKey(item),
                        index: index,
                        child: Tooltip(
                          message: item.title,
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: _adding
                                ? () => setState(() {
                                    if (selected) {
                                      _selected.remove(item);
                                    } else {
                                      _selected.add(item);
                                    }
                                  })
                                : null,
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                IgnorePointer(
                                  child: item.folder != null
                                      ? FolderShelfItem(
                                          folder: item.folder!,
                                          coverInfo: item.cover,
                                          comicCount: widget
                                              .selection
                                              ?.folderComicCounts[item.id],
                                        )
                                      : ComicSimplifyEntry(
                                          info: item.cover!,
                                          type: ComicEntryType.favorite,
                                        ),
                                ),
                                Positioned(
                                  top: _adding ? 4 : 0,
                                  right: _adding ? 4 : 0,
                                  child: _adding
                                      ? CircleAvatar(
                                          radius: 10,
                                          backgroundColor: selected
                                              ? c.accent
                                              : c.surface,
                                          child: Icon(
                                            selected ? Icons.check : Icons.add,
                                            color: selected
                                                ? c.accentFg
                                                : c.text,
                                            size: 15,
                                          ),
                                        )
                                      : IconButton(
                                          tooltip: t.common.remove,
                                          alignment: Alignment.topRight,
                                          padding: const EdgeInsets.all(4),
                                          onPressed: () => setState(() {
                                            _selected.remove(item);
                                          }),
                                          icon: CircleAvatar(
                                            radius: 10,
                                            backgroundColor: c.surface,
                                            child: Icon(
                                              Icons.close,
                                              color: c.text,
                                              size: 15,
                                            ),
                                          ),
                                        ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
          ],
        ],
      ),
      ],
    );
  }
}
