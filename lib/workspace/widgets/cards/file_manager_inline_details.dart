import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:venire_bento_detail/venire_bento_detail.dart';
import 'package:venire_design_system/venire_design_system.dart'
    show M3ELoadingIndicator;
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/icons/icons.dart';
import 'package:zephyr/workspace/widgets/cards/file_manager_tag_editor.dart';
import 'package:zephyr/src/rust/api/file_manager/types.dart';
import 'package:zephyr/workspace/widgets/library_view/editorial/library_editorial_tile.dart';
import 'package:zephyr/workspace/widgets/library_view/library_entry.dart';

/// 文件管理器展墙原地展开：
/// 底层统一复用 `venire_bento_detail` 的 [VenireBentoDetailSurface]（inline 模式），
/// 顶部 Hero Bento 卡承载路径、统计胶囊与文件操作，下方目录浏览器 Bento 卡承载树快照与缩略图切换。
/// 树行是核心快照，展开箭头与正文打开分开；不保存第二份目录展开状态。
class FileManagerInlineDetails extends StatefulWidget {
  const FileManagerInlineDetails({
    super.key,
    required this.entry,
    required this.tree,
    required this.onClose,
    required this.onToggle,
    required this.onOpen,
    required this.rowBuilder,
    this.statisticsLabel,
    this.isFavorite = false,
    this.onToggleFavorite,
    this.onEditTags,
    this.onTagTap,
    this.onTagExclude,
    this.activeFilterTags = const {},
    this.excludedFilterTags = const {},
    this.onDelete,
    this.onDeletePermanently,
    this.trashRestoreSupported = false,
    this.childRowWrapper,
  });
  final FileManagerEntry entry;
  final FileManagerTreeSnapshot? tree;
  final VoidCallback onClose;
  final ValueChanged<String> onToggle;
  final ValueChanged<FileManagerEntry> onOpen;
  final LibraryEntry Function(FileManagerEntry) rowBuilder;
  final String? statisticsLabel;
  final bool isFavorite;
  final VoidCallback? onToggleFavorite;
  final VoidCallback? onEditTags;
  final ValueChanged<String>? onTagTap;
  final ValueChanged<String>? onTagExclude;
  final Set<String> activeFilterTags;
  final Set<String> excludedFilterTags;
  final VoidCallback? onDelete;
  final VoidCallback? onDeletePermanently;
  final bool trashRestoreSupported;
  final Widget Function(BuildContext, FileManagerEntry, Widget)?
  childRowWrapper;
  @override
  State<FileManagerInlineDetails> createState() =>
      _FileManagerInlineDetailsState();
}

class _FileManagerInlineDetailsState extends State<FileManagerInlineDetails> {
  bool _thumbnails = false;

  @override
  Widget build(BuildContext context) {
    final entry = widget.entry;
    final tree = widget.tree;
    final parent = tree?.rows
        .where((r) => p.equals(r.path, entry.path))
        .firstOrNull;
    final children = <FileManagerTreeRow>[];
    if (tree != null && parent != null && parent.expanded) {
      final start = tree.rows.indexOf(parent);
      for (var i = start + 1; i < tree.rows.length; i++) {
        final row = tree.rows[i];
        if (row.depth <= parent.depth) break;
        if (row.entry != null) children.add(row);
      }
    }
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return VenireBentoDetailSurface(
      mode: VenireBentoDetailMode.inline,
      headerLeading: Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          color: entry.isDir
              ? scheme.primaryContainer
              : scheme.secondaryContainer,
          borderRadius: BorderRadius.circular(10),
        ),
        alignment: Alignment.center,
        child: GlyphIcon(
          entry.isDir ? AppGlyphs.folder : AppGlyphs.article,
          size: 18,
          color: entry.isDir
              ? scheme.onPrimaryContainer
              : scheme.onSecondaryContainer,
        ),
      ),
      title: entry.name,
      headerTrailing: [
        if (widget.statisticsLabel != null)
          DetailMiniPill(label: widget.statisticsLabel!, highlighted: true),
      ],
      onClose: widget.onClose,
      closeTooltip: t.workspace.collapseInformation,
      showBottomCollapse: false,
      heroModule: DetailBentoSurface(
        variant: DetailBentoVariant.hero,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            SelectableText(
              entry.path,
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            if (entry.tags?.isNotEmpty ?? false) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  Text(
                    '标签 (${entry.tags!.length})',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (widget.onTagTap != null) ...[
                    const SizedBox(width: 8),
                    Text(
                      widget.onTagExclude != null ? '点击筛选 · 右键排除' : '点击筛选',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant.withValues(alpha: 0.72),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 4),
              FileManagerTagChips(
                tags: entry.tags!,
                grouped: true,
                collapseThreshold: 16,
                onTap: widget.onTagTap,
                onExclude: widget.onTagExclude,
                activeTags: widget.activeFilterTags,
                excludedTags: widget.excludedFilterTags,
              ),
            ],
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.tonalIcon(
                  onPressed: () => widget.onOpen(entry),
                  icon: GlyphIcon(
                    entry.isDir ? AppGlyphs.folder : AppGlyphs.openExternal,
                  ),
                  label: Text(entry.isDir ? t.workspace.enterFolder : '打开'),
                ),
                if (widget.onEditTags != null)
                  FilledButton.tonalIcon(
                    onPressed: widget.onEditTags,
                    icon: const GlyphIcon(AppGlyphs.bookmark),
                    label: Text(t.settings.fileTagEdit),
                  ),
                if (widget.onToggleFavorite != null)
                  FilledButton.tonalIcon(
                    onPressed: widget.onToggleFavorite,
                    icon: const GlyphIcon(AppGlyphs.star),
                    label: Text(
                      widget.isFavorite
                          ? t.shelfMenu.removeFavorite
                          : t.shelfMenu.addFavorite,
                    ),
                  ),
                if (widget.onDelete != null)
                  FilledButton.tonalIcon(
                    onPressed: widget.onDelete,
                    style: FilledButton.styleFrom(
                      foregroundColor: scheme.error,
                    ),
                    icon: const GlyphIcon(AppGlyphs.delete),
                    label: Text(
                      widget.trashRestoreSupported
                          ? t.workspace.moveToTrash
                          : t.common.delete,
                    ),
                  ),
                if (widget.onDeletePermanently != null)
                  TextButton.icon(
                    onPressed: widget.onDeletePermanently,
                    style: TextButton.styleFrom(foregroundColor: scheme.error),
                    icon: const GlyphIcon(AppGlyphs.delete),
                    label: Text(t.workspace.deleteForever),
                  ),
              ],
            ),
          ],
        ),
      ),
      fullWidthModules: [
        if (entry.isDir)
          VenireBentoDetailModuleCard(
            variant: DetailBentoVariant.extension,
            title: entry.name,
            countText: children.isNotEmpty ? '${children.length}' : null,
            trailing: [
              DetailMiniPill(
                label: t.workspace.internalThumbnails,
                leadingIcon: _thumbnails
                    ? Icons.grid_view_rounded
                    : Icons.view_list_rounded,
                highlighted: _thumbnails,
                onTap: () => setState(() => _thumbnails = !_thumbnails),
              ),
              if (parent != null)
                DetailMiniPill(
                  label: parent.expanded
                      ? t.workspace.collapseChildren
                      : t.workspace.expandChildren,
                  trailingIcon: parent.expanded
                      ? Icons.keyboard_arrow_up_rounded
                      : Icons.keyboard_arrow_down_rounded,
                  highlighted: parent.expanded,
                  onTap: () => widget.onToggle(entry.path),
                ),
            ],
            child: _buildDirectoryBody(context, theme, tree, parent, children),
          ),
      ],
    );
  }

  Widget _buildDirectoryBody(
    BuildContext context,
    ThemeData theme,
    FileManagerTreeSnapshot? tree,
    FileManagerTreeRow? parent,
    List<FileManagerTreeRow> children,
  ) {
    final loading =
        tree == null ||
        (parent == null && tree.hasPending) ||
        (parent?.loading ?? false);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (loading)
          const Padding(
            padding: EdgeInsets.all(16),
            child: Center(child: M3ELoadingIndicator()),
          ),
        if (tree != null && parent == null && !tree.hasPending)
          Padding(
            padding: const EdgeInsets.all(12),
            child: Text(t.workspace.folderNotInSnapshot),
          ),
        if (parent?.error case final error?)
          Text(error, style: TextStyle(color: theme.colorScheme.error)),
        if (parent != null &&
            parent.expanded &&
            !parent.loading &&
            children.isEmpty &&
            parent.error == null)
          Padding(
            padding: const EdgeInsets.all(12),
            child: Text(t.workspace.folderNoChildren),
          ),
        if (children.isNotEmpty)
          SizedBox(
            height: (children.length * (_thumbnails ? 180.0 : 52.0)).clamp(
              80.0,
              380.0,
            ),
            child: _thumbnails
                ? GridView.builder(
                    primary: false,
                    gridDelegate:
                        const SliverGridDelegateWithMaxCrossAxisExtent(
                          maxCrossAxisExtent: 200,
                          mainAxisExtent: 240,
                          crossAxisSpacing: 8,
                          mainAxisSpacing: 8,
                        ),
                    itemCount: children.length,
                    itemBuilder: (context, i) {
                      final row = children[i];
                      final tile = LibraryEditorialTile(
                        entry: widget.rowBuilder(row.entry!),
                        onTap: () => widget.onOpen(row.entry!),
                        onInfo: row.mayHaveChildren
                            ? () => widget.onToggle(row.path)
                            : null,
                      );
                      return widget.childRowWrapper?.call(
                            context,
                            row.entry!,
                            tile,
                          ) ??
                          tile;
                    },
                  )
                : ListView.builder(
                    primary: false,
                    itemCount: children.length,
                    itemBuilder: (context, i) {
                      final row = children[i];
                      final item = Padding(
                        padding: EdgeInsets.only(
                          left: ((row.depth - parent!.depth - 1) * 16.0).clamp(
                            0.0,
                            96.0,
                          ),
                        ),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 48,
                              child: row.loading
                                  ? const Padding(
                                      padding: EdgeInsets.all(16),
                                      child: M3ELoadingIndicator(size: 24),
                                    )
                                  : row.mayHaveChildren
                                  ? IconButton(
                                      tooltip: row.expanded
                                          ? t.workspace.collapseSubfolders
                                          : t.workspace.expandSubfolders,
                                      onPressed: () =>
                                          widget.onToggle(row.path),
                                      // 展开 = 同一颗 chevronForward 转 90°
                                      // （朝右 → 朝上，所以是 -0.25）。
                                      icon: MorphingGlyph(
                                        on: row.expanded,
                                        glyph: AppGlyphs.chevronForward,
                                        turns: -0.25,
                                      ),
                                    )
                                  : GlyphIcon(
                                      row.entry!.isDir
                                          ? AppGlyphs.folder
                                          : AppGlyphs.article,
                                      size: 20,
                                    ),
                            ),
                            Expanded(
                              child: ListTile(
                                dense: true,
                                title: Text(
                                  row.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                subtitle: row.error == null
                                    ? null
                                    : Text(
                                        row.error!,
                                        style: TextStyle(
                                          color: theme.colorScheme.error,
                                        ),
                                      ),
                                onTap: () => widget.onOpen(row.entry!),
                              ),
                            ),
                          ],
                        ),
                      );
                      return widget.childRowWrapper?.call(
                            context,
                            row.entry!,
                            item,
                          ) ??
                          item;
                    },
                  ),
          ),
      ],
    );
  }
}
