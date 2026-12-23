import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/object_box/model.dart';
import 'package:venire_design_system/venire_design_system.dart';
import 'package:zephyr/ui/components/calm_scroll.dart';
import 'package:zephyr/widgets/comic_simplify_entry/comic_simplify_entry_info.dart';
import 'package:zephyr/widgets/comic_simplify_entry/cover.dart';

/// 文件夹排序弹窗的返回结果；返回 null 表示取消。
sealed class FolderOrderResult {
  const FolderOrderResult();
}

/// 应用用户手动调整后的文件夹顺序。
final class FolderOrderApply extends FolderOrderResult {
  const FolderOrderApply(this.orderedSyncIds);

  final List<String> orderedSyncIds;
}

/// 清除当前目录的手动排序，恢复默认按创建时间排序。
final class FolderOrderReset extends FolderOrderResult {
  const FolderOrderReset();
}

/// 打开书架当前目录的文件夹手动排序弹窗（CalmUI 版）。
Future<FolderOrderResult?> showFolderOrderDialog(
  BuildContext context, {
  required List<ComicFolder> folders,
  required String currentPath,
  required String subtitle,
  Map<String, int> folderComicCounts = const <String, int>{},
  Map<String, ComicSimplifyEntryInfo> folderCovers =
      const <String, ComicSimplifyEntryInfo>{},
}) {
  final initialSyncIds = <String>[for (final folder in folders) folder.syncId];
  final hasCustomOrder = folders.any((folder) => folder.sortOrder != null);
  final draft = ValueNotifier<List<ComicFolder>>(List<ComicFolder>.of(folders));

  return showCalmDialog<FolderOrderResult>(
    context,
    title: t.bookshelf.reorderFolders,
    subtitle: subtitle,
    icon: Icons.reorder_rounded,
    maxWidth: 460,
    bodyBuilder: (dialogContext) => _FolderOrderDialogBody(
      draft: draft,
      currentPath: currentPath,
      folderComicCounts: folderComicCounts,
      folderCovers: folderCovers,
    ),
    actionsBuilder: (dialogContext) => [
      ValueListenableBuilder<List<ComicFolder>>(
        valueListenable: draft,
        builder: (context, value, _) {
          final currentSyncIds = <String>[
            for (final folder in value) folder.syncId,
          ];
          final canReset =
              hasCustomOrder || !listEquals(initialSyncIds, currentSyncIds);
          return CalmButton(
            label: t.bookshelf.resetFolderOrder,
            variant: CalmButtonVariant.ghost,
            onPressed: canReset
                ? () {
                    HapticFeedback.selectionClick();
                    Navigator.of(dialogContext).pop(const FolderOrderReset());
                  }
                : null,
          );
        },
      ),
      CalmButton(
        label: t.common.cancel,
        variant: CalmButtonVariant.ghost,
        onPressed: () => Navigator.of(dialogContext).pop(),
      ),
      ValueListenableBuilder<List<ComicFolder>>(
        valueListenable: draft,
        builder: (context, value, _) => CalmButton(
          label: t.common.apply,
          variant: CalmButtonVariant.primary,
          onPressed: value.isEmpty
              ? null
              : () {
                  HapticFeedback.selectionClick();
                  Navigator.of(dialogContext).pop(
                    FolderOrderApply(<String>[
                      for (final folder in value) folder.syncId,
                    ]),
                  );
                },
        ),
      ),
    ],
  ).whenComplete(draft.dispose);
}

class _FolderOrderDialogBody extends StatelessWidget {
  const _FolderOrderDialogBody({
    required this.draft,
    required this.currentPath,
    required this.folderComicCounts,
    required this.folderCovers,
  });

  final ValueNotifier<List<ComicFolder>> draft;
  final String currentPath;
  final Map<String, int> folderComicCounts;
  final Map<String, ComicSimplifyEntryInfo> folderCovers;

  String _pathOf(ComicFolder folder) =>
      currentPath.isEmpty ? '/${folder.name}' : '$currentPath/${folder.name}';

  void _reorder(int oldIndex, int newIndex) {
    final next = List<ComicFolder>.of(draft.value);
    final folder = next.removeAt(oldIndex);
    next.insert(newIndex, folder);
    draft.value = next;
  }

  void _moveToTop(int index) {
    if (index <= 0) return;
    HapticFeedback.selectionClick();
    _reorder(index, 0);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.calm;
    final m = context.calmMetrics;
    final maxHeight = (MediaQuery.sizeOf(context).height - 320)
        .clamp(180.0, 460.0)
        .toDouble();

    return ValueListenableBuilder<List<ComicFolder>>(
      valueListenable: draft,
      builder: (context, folders, _) {
        final listHeight = math
            .min(maxHeight, folders.length * 68.0 + 4.0)
            .clamp(120.0, maxHeight)
            .toDouble();
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(
                t.bookshelf.reorderFoldersHint,
                style: TextStyle(
                  fontSize: m.caption,
                  color: c.text3,
                  height: 1.35,
                ),
              ),
            ),
            SizedBox(
              height: listHeight,
              child: ReorderableListView.builder(
                buildDefaultDragHandles: false,
                proxyDecorator: (child, _, _) =>
                    Material(type: MaterialType.transparency, child: child),
                padding: EdgeInsets.zero,
                itemCount: folders.length,
                onReorderItem: _reorder,
                itemBuilder: (context, index) {
                  final folder = folders[index];
                  final path = _pathOf(folder);
                  return _FolderOrderRow(
                    key: ValueKey(folder.syncId),
                    folder: folder,
                    index: index,
                    comicCount: folderComicCounts[path],
                    coverInfo: folderCovers[path],
                    onMoveToTop: index > 0 ? () => _moveToTop(index) : null,
                  );
                },
              ).withWindowsWheel(),
            ),
          ],
        );
      },
    );
  }
}

class _FolderOrderRow extends StatelessWidget {
  const _FolderOrderRow({
    super.key,
    required this.folder,
    required this.index,
    required this.comicCount,
    required this.coverInfo,
    this.onMoveToTop,
  });

  final ComicFolder folder;
  final int index;
  final int? comicCount;
  final ComicSimplifyEntryInfo? coverInfo;
  final VoidCallback? onMoveToTop;

  @override
  Widget build(BuildContext context) {
    final c = context.calm;
    final m = context.calmMetrics;
    final count = comicCount;
    final cover = coverInfo;

    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: Color.alphaBlend(c.surface2.withValues(alpha: 0.6), c.surface),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Expanded(
            child: ReorderableDelayedDragStartListener(
              index: index,
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: SizedBox(
                      width: 30,
                      height: 40,
                      child: cover == null
                          ? ColoredBox(
                              color: c.surface2,
                              child: Icon(
                                Icons.folder_rounded,
                                size: 18,
                                color: c.accent,
                              ),
                            )
                          : CoverWidget(
                              key: ValueKey(
                                'order-folder-cover-${folder.syncId}-'
                                '${cover.from}:${cover.id}:${cover.path}',
                              ),
                              fileServer: cover.fileServer,
                              path: cover.path,
                              id: cover.id,
                              pictureType: cover.pictureType,
                              from: cover.from,
                              roundedCorner: false,
                              width: 30,
                              height: 40,
                            ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          folder.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textHeightBehavior: kCalmTextHeightBehavior,
                          strutStyle: calmStrut(m.bodyLarge),
                          style: TextStyle(
                            fontSize: m.bodyLarge,
                            fontWeight: FontWeight.w500,
                            color: c.text,
                            height: 1.2,
                            leadingDistribution: TextLeadingDistribution.even,
                          ),
                        ),
                        if (count != null) ...[
                          const SizedBox(height: 3),
                          Text(
                            t.bookshelf.folderComicCount(count: count),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textHeightBehavior: kCalmTextHeightBehavior,
                            strutStyle: calmStrut(m.caption),
                            style: TextStyle(
                              fontSize: m.caption,
                              color: c.text3,
                              height: 1.2,
                              leadingDistribution: TextLeadingDistribution.even,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (onMoveToTop != null)
            CalmIconButton(
              icon: Icons.vertical_align_top_rounded,
              ghost: true,
              size: 32,
              iconSize: 16,
              tooltip: t.bookshelf.pinFolderToTop,
              onPressed: onMoveToTop,
            ),
          ReorderableDragStartListener(
            index: index,
            child: MouseRegion(
              cursor: SystemMouseCursors.grab,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                child: Icon(
                  Icons.drag_indicator_rounded,
                  size: m.iconButtonIconSize,
                  color: c.text3,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
