import 'dart:io';

import 'package:auto_route/auto_route.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_reorderable_grid_view/widgets/widgets.dart';
import 'package:image_picker/image_picker.dart';
import 'package:image_picker_android/image_picker_android.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart'
    show ImagePickerPlatform;
import 'package:material_ui/material_ui.dart';
import 'package:pool/pool.dart';
import 'package:zephyr/config/global/global_setting.dart'
    show eInkInstantRoutes;
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/network/http/picture/picture.dart';
import 'package:zephyr/page/bookshelf/method/local_comic_picker.dart';
import 'package:zephyr/page/bookshelf/method/local_comic_scanner.dart';
import 'package:zephyr/page/comic_edit/cubit/comic_edit_cubit.dart';
import 'package:zephyr/page/comic_edit/method/comic_edit_debug.dart';
import 'package:zephyr/page/comic_edit/method/comic_edit_document.dart';
import 'package:zephyr/service/download/download_asset_store.dart';
import 'package:zephyr/type/enum.dart';
import 'package:zephyr/ui/ui.dart';
import 'package:zephyr/util/ohos/file_bridge.dart';
import 'package:zephyr/util/ohos/platform.dart';
import 'package:zephyr/util/platform/platform_compat.dart';
import 'package:zephyr/widgets/fluent_dropdown.dart';
import 'package:zephyr/widgets/toast.dart';

const double _kWideBreakpoint = 900;
const double _kCompactMaxWidth = 840;
const double _kWideMaxWidth = 1180;

@RoutePage()
class ComicEditPage extends StatelessWidget {
  const ComicEditPage({super.key, required this.from, required this.comicId});

  final String from;
  final String comicId;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => ComicEditCubit(from: from, comicId: comicId)..load(),
      child: const _ComicEditView(),
    );
  }
}

class _ComicEditView extends StatelessWidget {
  const _ComicEditView();

  @override
  Widget build(BuildContext context) {
    return BlocListener<ComicEditCubit, ComicEditState>(
      listenWhen: (previous, next) =>
          next.error.isNotEmpty && previous.error != next.error,
      listener: (context, state) => showErrorToast(state.error),
      child: BlocBuilder<ComicEditCubit, ComicEditState>(
        builder: (context, state) {
          final cubit = context.read<ComicEditCubit>();
          return CalmPageScaffold(
            title: t.comicEdit.title,
            maxContentWidth: null,
            actions: [
              CalmIconButton(
                icon: Icons.refresh_rounded,
                tooltip: t.common.reload,
                onPressed: state.busy || state.loading ? null : cubit.load,
              ),
            ],
            body: AbsorbPointer(
              absorbing: state.busy || state.loading,
              child: _buildBody(state),
            ),
          );
        },
      ),
    );
  }

  Widget _buildBody(ComicEditState state) {
    if (state.loading && state.document == null) {
      return const Center(child: CalmLoading(size: 22));
    }
    if (state.locked) {
      return const _LockedView();
    }
    if (state.document == null) {
      return Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: CalmEmptyState(
              icon: Icons.cloud_off_rounded,
              title: t.comicEdit.loadFailed,
            ),
          ),
        ),
      );
    }

    return Column(
      children: [
        if (state.busy || state.loading) const CalmProgressBar(height: 2),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth >= _kWideBreakpoint;
              final layout = wide
                  ? _WideEditLayout(state: state)
                  : _CompactEditLayout(state: state);
              return Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: wide ? _kWideMaxWidth : _kCompactMaxWidth,
                  ),
                  child: SizedBox(width: double.infinity, child: layout),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _LockedView extends StatelessWidget {
  const _LockedView();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: CalmEmptyState(
            icon: Icons.lock_outline_rounded,
            title: t.comicEdit.lockedTitle,
            subtitle: t.comicEdit.lockedMessage,
            action: CalmButton(
              label: t.common.back,
              variant: CalmButtonVariant.secondary,
              onPressed: () => Navigator.of(context).maybePop(),
            ),
          ),
        ),
      ),
    );
  }
}

/// 窄屏：胶囊分段切换「基本信息 / 章节 / 图片」。
class _CompactEditLayout extends StatelessWidget {
  const _CompactEditLayout({required this.state});

  final ComicEditState state;

  @override
  Widget build(BuildContext context) {
    final instant =
        eInkInstantRoutes || MediaQuery.disableAnimationsOf(context);
    return DefaultTabController(
      length: 3,
      animationDuration: instant ? Duration.zero : kTabScrollDuration,
      child: Builder(
        builder: (context) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
                child: CalmSegmentedTabBar<int>(
                  options: [
                    (
                      value: 0,
                      label: t.comicEdit.basicInfo,
                      icon: Icons.info_outline_rounded,
                    ),
                    (
                      value: 1,
                      label: t.comicEdit.chapters,
                      icon: Icons.list_alt_rounded,
                    ),
                    (
                      value: 2,
                      label: t.comicEdit.images,
                      icon: Icons.photo_library_outlined,
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: TabBarView(
                // 图片网格的横向拖动由排序手柄独占。
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  _BasicInfoTab(state: state),
                  _ChaptersSection(
                    state: state,
                    onOpenImages: () =>
                        DefaultTabController.of(context).animateTo(2),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (state.selectedChapter case final chapter?)
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
                            child: _ChapterSelector(
                              chapters: state.chapters,
                              chapter: chapter,
                              onChanged: context
                                  .read<ComicEditCubit>()
                                  .selectChapter,
                            ),
                          ),
                        ),
                      Expanded(child: _ImageGridPane(state: state)),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 宽屏：左侧章节栏 + 右侧封面/信息与图片宫格分栏。
class _WideEditLayout extends StatelessWidget {
  const _WideEditLayout({required this.state});

  final ComicEditState state;

  @override
  Widget build(BuildContext context) {
    final c = context.calm;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(width: 340, child: _ChapterListPane(state: state)),
        VerticalDivider(width: 1, color: c.border),
        Expanded(
          child: Column(
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 300),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
                  child: _BasicInfoSection(state: state),
                ).withWindowsWheel(),
              ),
              const CalmDivider(),
              Expanded(
                child: _ImageGridPane(state: state, showChapterTitle: true),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _BasicInfoTab extends StatelessWidget {
  const _BasicInfoTab({required this.state});

  final ComicEditState state;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [_BasicInfoSection(state: state)],
    ).withWindowsWheel();
  }
}

/// 封面预览 + 标题展示/弹窗修改 + 更换封面动作（桌面与手机共用一套）。
class _BasicInfoSection extends StatelessWidget {
  const _BasicInfoSection({required this.state});

  final ComicEditState state;

  @override
  Widget build(BuildContext context) {
    final c = context.calm;
    final m = context.calmMetrics;
    final cubit = context.read<ComicEditCubit>();
    final coverPath = state.cover['path']?.toString().trim() ?? '';
    final title = state.title.trim();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CalmSectionHeader(title: t.comicEdit.comicTitle),
        const SizedBox(height: 8),
        CalmCard(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _CoverPreview(
                from: cubit.from,
                comicId: cubit.comicId,
                path: coverPath,
                imageRevision: state.imageRevision,
                width: 104,
                height: 143,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            title.isEmpty ? t.comicEdit.titleHint : title,
                            style: TextStyle(
                              fontSize: m.bodyLarge,
                              fontWeight: FontWeight.w600,
                              height: 1.5,
                              color: title.isEmpty ? c.text3 : c.text,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        CalmButton(
                          label: t.common.edit,
                          icon: Icons.edit_outlined,
                          variant: CalmButtonVariant.secondary,
                          size: CalmButtonSize.sm,
                          onPressed: state.busy
                              ? null
                              : () => _editTitle(context, cubit, title),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        CalmButton(
                          label: t.comicEdit.changeCover,
                          icon: Icons.image_outlined,
                          variant: CalmButtonVariant.secondary,
                          size: CalmButtonSize.sm,
                          onPressed: state.busy
                              ? null
                              : () => _pickCover(cubit),
                        ),
                        CalmButton(
                          label: t.comicEdit.chooseFromComic,
                          icon: Icons.collections_outlined,
                          variant: CalmButtonVariant.secondary,
                          size: CalmButtonSize.sm,
                          onPressed: state.busy
                              ? null
                              : () =>
                                    _pickCoverFromComic(context, cubit, state),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// FileImage 默认只用路径和缩放比例作为缓存键。同路径覆盖或重载后，更新版本以刷新预览。
class _EditorFileImage extends FileImage {
  _EditorFileImage(String path, this.revision) : super(File(path));
  final Object revision;

  @override
  bool operator ==(Object other) =>
      other is _EditorFileImage && super == other && revision == other.revision;

  @override
  int get hashCode => Object.hash(super.hashCode, revision);
}

class _CoverPreview extends StatefulWidget {
  const _CoverPreview({
    required this.from,
    required this.comicId,
    required this.path,
    required this.imageRevision,
    this.width = 160,
    this.height = 220,
  });

  final String from;
  final String comicId;
  final String path;
  final Object imageRevision;
  final double width;
  final double height;

  @override
  State<_CoverPreview> createState() => _CoverPreviewState();
}

class _CoverPreviewState extends State<_CoverPreview> {
  Future<String> _pathFuture = Future.value('');

  @override
  void initState() {
    super.initState();
    _resolve();
  }

  @override
  void didUpdateWidget(covariant _CoverPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.from != widget.from ||
        oldWidget.comicId != widget.comicId ||
        oldWidget.path != widget.path ||
        oldWidget.imageRevision != widget.imageRevision) {
      _resolve();
    }
  }

  void _resolve() {
    if (widget.path.isEmpty) {
      _pathFuture = Future.value('');
      return;
    }
    _pathFuture = findCachedPicturePath(
      from: widget.from,
      path: widget.path,
      cartoonId: widget.comicId,
      pictureType: PictureType.cover,
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.calm;
    final placeholder = Container(
      color: c.surface2,
      alignment: Alignment.center,
      child: Icon(Icons.image_outlined, size: 32, color: c.text3),
    );
    return Container(
      width: widget.width,
      height: widget.height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        boxShadow: c.shadowSm,
      ),
      clipBehavior: Clip.antiAlias,
      child: widget.path.isEmpty
          ? placeholder
          : FutureBuilder<String>(
              future: _pathFuture,
              builder: (context, snapshot) {
                final local = snapshot.data ?? '';
                if (local.isEmpty) {
                  return placeholder;
                }
                return Image(
                  image: _EditorFileImage(local, widget.imageRevision),
                  fit: BoxFit.cover,
                  gaplessPlayback: true,
                );
              },
            ),
    );
  }
}

class _ChaptersSection extends StatelessWidget {
  const _ChaptersSection({required this.state, this.onOpenImages});

  final ComicEditState state;
  final VoidCallback? onOpenImages;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: _ChaptersToolbar(state: state, onOpenImages: onOpenImages),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: _ChaptersList(state: state, onOpenImages: onOpenImages),
        ),
      ],
    );
  }
}

class _ChapterListPane extends StatelessWidget {
  const _ChapterListPane({required this.state});

  final ComicEditState state;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
          child: _ChaptersToolbar(state: state, onOpenImages: null),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: _ChaptersList(
            state: state,
            onOpenImages: null,
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 20),
          ),
        ),
      ],
    );
  }
}

/// 章节区标题 + 导入/新增动作。
class _ChaptersToolbar extends StatelessWidget {
  const _ChaptersToolbar({required this.state, this.onOpenImages});

  final ComicEditState state;
  final VoidCallback? onOpenImages;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<ComicEditCubit>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CalmSectionHeader(
          title: t.comicEdit.chapters,
          countText: '${state.chapters.length}',
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            CalmButton(
              label: t.comicEdit.importChapters,
              icon: Icons.playlist_add,
              variant: CalmButtonVariant.secondary,
              size: CalmButtonSize.sm,
              onPressed: state.busy
                  ? null
                  : () => _importChapters(context, cubit),
            ),
            CalmButton(
              label: t.comicEdit.importImages,
              icon: Icons.add_photo_alternate_outlined,
              variant: CalmButtonVariant.secondary,
              size: CalmButtonSize.sm,
              onPressed: state.busy
                  ? null
                  : () => _importImages(context, cubit, state),
            ),
            CalmButton(
              label: t.comicEdit.addChapter,
              icon: Icons.add_rounded,
              variant: CalmButtonVariant.tonal,
              size: CalmButtonSize.sm,
              onPressed: state.busy
                  ? null
                  : () => _addChapter(context, cubit, onAdded: onOpenImages),
            ),
          ],
        ),
      ],
    );
  }
}

class _ChaptersList extends StatelessWidget {
  const _ChaptersList({
    required this.state,
    this.onOpenImages,
    this.padding = const EdgeInsets.fromLTRB(16, 4, 16, 24),
  });

  final ComicEditState state;
  final VoidCallback? onOpenImages;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<ComicEditCubit>();
    final chapters = state.chapters;
    if (chapters.isEmpty) {
      return Padding(
        padding: padding,
        child: Align(
          alignment: Alignment.topCenter,
          child: CalmEmptyState(
            icon: Icons.list_alt_rounded,
            title: t.comicEdit.noChapters,
          ),
        ),
      );
    }

    return ReorderableListView.builder(
      padding: padding,
      itemCount: chapters.length,
      buildDefaultDragHandles: false,
      proxyDecorator: (child, _, _) =>
          Material(type: MaterialType.transparency, child: child),
      onReorderItem: (oldIndex, newIndex) =>
          cubit.reorderChapters(oldIndex, newIndex),
      itemBuilder: (context, index) {
        final chapter = chapters[index];
        final id = comicEditChapterId(chapter);
        return _ChapterTile(
          key: ValueKey(id),
          chapter: chapter,
          index: index,
          selected: id == state.selectedChapterId,
          onTap: () {
            cubit.selectChapter(id);
            onOpenImages?.call();
          },
          onRename: () => _renameChapter(context, cubit, chapter),
          onEditVolume: () => _editChapterVolume(context, cubit, chapter),
          onDelete: () async {
            final name = _chapterDisplayName(chapter);
            if (await _confirmDelete(
              context,
              title: t.comicEdit.deleteChapter,
              message: t.comicEdit.deleteChapterConfirm(name: name),
            )) {
              await cubit.deleteChapter(id);
            }
          },
        );
      },
    ).withWindowsWheel();
  }
}

class _ChapterTile extends StatelessWidget {
  const _ChapterTile({
    super.key,
    required this.chapter,
    required this.index,
    required this.selected,
    required this.onTap,
    required this.onRename,
    required this.onEditVolume,
    required this.onDelete,
  });

  final Map<String, dynamic> chapter;
  final int index;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback onRename;
  final VoidCallback onEditVolume;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final c = context.calm;
    final m = context.calmMetrics;
    final name = chapter['name']?.toString() ?? '';
    final volume = chapter['groupTitle']?.toString().trim() ?? '';
    final count = ((chapter['images'] as List?) ?? const []).length;
    final subtitle = volume.isEmpty
        ? t.comicEdit.pagesCount(count: count)
        : '${t.comicEdit.volumeLabel(name: volume)} · '
              '${t.comicEdit.pagesCount(count: count)}';

    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            padding: const EdgeInsets.fromLTRB(10, 8, 6, 8),
            decoration: BoxDecoration(
              color: selected ? c.accentSoft : c.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: selected ? c.accentBorder : c.border),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  width: m.isMobile ? 28 : 24,
                  height: m.isMobile ? 28 : 24,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: selected ? c.surface : c.surface2,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '${index + 1}',
                    textHeightBehavior: kCalmTextHeightBehavior,
                    strutStyle: calmStrut(m.caption),
                    style: TextStyle(
                      fontSize: m.caption,
                      fontWeight: FontWeight.w600,
                      color: selected ? c.accent : c.text2,
                      height: 1.2,
                      leadingDistribution: TextLeadingDistribution.even,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        name.isEmpty ? t.comicEdit.chapterName : name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: m.bodyLarge,
                          fontWeight: FontWeight.w500,
                          color: c.text,
                          height: 1.3,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: m.micro,
                          color: c.text3,
                          height: 1.3,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                CalmIconButton(
                  icon: Icons.edit_outlined,
                  tooltip: t.comicEdit.renameChapter,
                  size: m.isMobile ? 36 : 26,
                  iconSize: m.isMobile ? 20 : 14,
                  onPressed: onRename,
                ),
                const SizedBox(width: 4),
                CalmIconButton(
                  icon: Icons.book_outlined,
                  tooltip: t.comicEdit.editVolume,
                  size: m.isMobile ? 36 : 26,
                  iconSize: m.isMobile ? 20 : 14,
                  onPressed: onEditVolume,
                ),
                const SizedBox(width: 4),
                CalmIconButton(
                  icon: Icons.delete_outline,
                  tooltip: t.comicEdit.deleteChapter,
                  size: m.isMobile ? 36 : 26,
                  iconSize: m.isMobile ? 20 : 14,
                  onPressed: onDelete,
                ),
                ReorderableDragStartListener(
                  index: index,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 6,
                    ),
                    child: Icon(
                      Icons.drag_handle_rounded,
                      size: m.isMobile ? 22 : 18,
                      color: c.text3,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ChapterSelector extends StatelessWidget {
  const _ChapterSelector({
    required this.chapters,
    required this.chapter,
    required this.onChanged,
  });

  final List<Map<String, dynamic>> chapters;
  final Map<String, dynamic> chapter;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.calm;
    final m = context.calmMetrics;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          t.comicEdit.chapters,
          style: TextStyle(color: c.text2, fontSize: m.bodyCompact),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: FluentDropdown<String>(
            value: comicEditChapterId(chapter),
            displayValue: _chapterDisplayName(chapter),
            items: {
              for (final item in chapters)
                comicEditChapterId(item): _chapterDisplayName(item),
            },
            onChanged: onChanged,
          ),
        ),
      ],
    );
  }
}

Future<String> _resolvePageLocalPath({
  required String from,
  required String comicId,
  required String storageId,
  required String path,
}) async {
  if (path.isEmpty) return '';
  try {
    final resolver = debugComicEditImagePathResolver;
    if (resolver != null) {
      return await resolver(
        from: from,
        comicId: comicId,
        storageChapterId: storageId,
        path: path,
      );
    }
    final store = DownloadAssetStore(
      from: from,
      path: path,
      cartoonId: comicId,
      chapterId: '',
      storageChapterId: storageId,
      pictureType: PictureType.page,
    );
    final existing = await store.findExistingDownload();
    return existing?.path ?? '';
  } catch (_) {
    return '';
  }
}

class _ResolvedImage {
  const _ResolvedImage({required this.path, required this.localPath});

  final String path;
  final String localPath;
}

class _ImageGridPane extends StatefulWidget {
  const _ImageGridPane({required this.state, this.showChapterTitle = false});

  final ComicEditState state;
  final bool showChapterTitle;

  @override
  State<_ImageGridPane> createState() => _ImageGridPaneState();
}

class _ImageGridPaneState extends State<_ImageGridPane> {
  final ScrollController _scrollController = CalmScrollController();
  String _loadedChapterId = '';
  String _loadedSignature = '';
  Future<List<_ResolvedImage>> _imagesFuture = Future.value(const []);

  @override
  void initState() {
    super.initState();
    _startLoad();
  }

  @override
  void didUpdateWidget(covariant _ImageGridPane oldWidget) {
    super.didUpdateWidget(oldWidget);
    final chapter = widget.state.selectedChapter;
    if (chapter == null) {
      if (_loadedChapterId.isNotEmpty) {
        _loadedChapterId = '';
        _loadedSignature = '';
        _imagesFuture = Future.value(const []);
      }
      return;
    }
    final chapterId = comicEditChapterId(chapter);
    final signature = _signatureFor(chapter);
    if (oldWidget.state.imageRevision != widget.state.imageRevision ||
        chapterId != _loadedChapterId ||
        signature != _loadedSignature) {
      _startLoad();
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _startLoad() {
    final chapter = widget.state.selectedChapter;
    if (chapter == null) {
      _loadedChapterId = '';
      _loadedSignature = '';
      _imagesFuture = Future.value(const []);
      return;
    }
    _loadedChapterId = comicEditChapterId(chapter);
    _loadedSignature = _signatureFor(chapter);
    final cubit = context.read<ComicEditCubit>();
    _imagesFuture = _resolveImages(
      from: cubit.from,
      comicId: cubit.comicId,
      chapter: chapter,
      images: widget.state.selectedImages,
    );
  }

  String _signatureFor(Map<String, dynamic> chapter) {
    final paths =
        ((chapter['images'] as List?) ?? const <dynamic>[])
            .whereType<Map>()
            .map((image) => image['path']?.toString() ?? '')
            .where((path) => path.isNotEmpty)
            .toList()
          ..sort();
    return paths.join('|');
  }

  Future<List<_ResolvedImage>> _resolveImages({
    required String from,
    required String comicId,
    required Map<String, dynamic> chapter,
    required List<Map<String, dynamic>> images,
  }) async {
    final storageId = comicEditChapterStorageId(chapter);
    final pool = Pool(8);
    try {
      return await Future.wait(
        images.map(
          (image) => pool.withResource(() async {
            final path = image['path']?.toString() ?? '';
            final localPath = await _resolvePageLocalPath(
              from: from,
              comicId: comicId,
              storageId: storageId,
              path: path,
            );
            return _ResolvedImage(path: path, localPath: localPath);
          }),
        ),
      );
    } finally {
      await pool.close();
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.calm;
    final m = context.calmMetrics;
    final state = widget.state;
    final cubit = context.read<ComicEditCubit>();
    final chapter = state.selectedChapter;
    if (state.chapters.isEmpty || chapter == null) {
      return Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: CalmEmptyState(
              icon: Icons.list_alt_rounded,
              title: t.comicEdit.noChapters,
            ),
          ),
        ),
      );
    }

    final chapterName = _chapterDisplayName(chapter);
    final images = state.selectedImages;
    final paths = images
        .map((image) => image['path']?.toString() ?? '')
        .where((path) => path.isNotEmpty)
        .toList();

    final hasSelection = state.selectedImagePaths.isNotEmpty;
    return Stack(
      fit: StackFit.expand,
      children: [
        Column(
          children: [
            if (widget.showChapterTitle)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 2),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    '${t.comicEdit.chapters} · $chapterName',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: m.bodyLarge,
                      fontWeight: FontWeight.w600,
                      color: c.text,
                    ),
                  ),
                ),
              ),
            Expanded(
              child: paths.isEmpty
                  ? Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 420),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: CalmEmptyState(
                            icon: Icons.photo_library_outlined,
                            title: t.comicEdit.emptyChapter,
                          ),
                        ),
                      ),
                    )
                  : FutureBuilder<List<_ResolvedImage>>(
                      future: _imagesFuture,
                      builder: (context, snapshot) {
                        if (snapshot.connectionState != ConnectionState.done) {
                          return const Center(child: CalmLoading(size: 22));
                        }
                        if (snapshot.hasError) {
                          return Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 420),
                              child: Padding(
                                padding: const EdgeInsets.all(16),
                                child: CalmEmptyState(
                                  icon: Icons.broken_image_outlined,
                                  title: t.comicEdit.loadFailed,
                                ),
                              ),
                            ),
                          );
                        }
                        final resolvedByPath = {
                          for (final item
                              in snapshot.data ?? const <_ResolvedImage>[])
                            item.path: item,
                        };
                        return ReorderableBuilder<String>.builder(
                          enableDraggable: !state.busy && paths.length > 1,
                          longPressDelay: Duration.zero,
                          itemCount: paths.length,
                          scrollController: _scrollController,
                          onReorder: (reorderedListFunction) {
                            final ordered = reorderedListFunction(paths);
                            cubit.reorderImages(ordered);
                          },
                          childBuilder: (itemBuilder) {
                            return GridView.builder(
                              controller: _scrollController,
                              padding: EdgeInsets.fromLTRB(
                                16,
                                8,
                                16,
                                hasSelection ? 76 : 12,
                              ),
                              itemCount: paths.length,
                              gridDelegate:
                                  const SliverGridDelegateWithMaxCrossAxisExtent(
                                    maxCrossAxisExtent: 150,
                                    mainAxisSpacing: 8,
                                    crossAxisSpacing: 8,
                                    childAspectRatio: 0.68,
                                  ),
                              itemBuilder: (context, index) {
                                final path = paths[index];
                                return GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onTap: () => cubit.toggleImage(path),
                                  child: itemBuilder(
                                    _ImageTile(
                                      key: ValueKey(path),
                                      localPath:
                                          resolvedByPath[path]?.localPath ?? '',
                                      index: index,
                                      selected: state.selectedImagePaths
                                          .contains(path),
                                      selectionMode: hasSelection,
                                      showHandle: paths.length > 1,
                                      imageRevision: state.imageRevision,
                                    ),
                                    index,
                                  ),
                                );
                              },
                            );
                          },
                        );
                      },
                    ),
            ),
          ],
        ),
        CalmBatchActionOverlay(
          visible: hasSelection,
          child: CalmBatchActionBar(
            selectedCount: state.selectedImagePaths.length,
            selectedLabel: t.comicEdit.selectedCount(
              count: state.selectedImagePaths.length,
            ),
            onClose: cubit.clearSelection,
            closeTooltip: t.comicEdit.clearSelection,
            selectAllLabel: t.common.selectAll,
            onSelectAll: cubit.selectAllImages,
            actions: [
              if (state.chapters.length > 1)
                CalmIconButton(
                  icon: Icons.drive_file_move_outline,
                  tooltip: t.comicEdit.moveToChapter,
                  size: m.isMobile ? 34 : 28,
                  iconSize: m.isMobile ? 18 : 15,
                  onPressed: () => _moveSelected(context, cubit, state),
                ),
              CalmIconButton(
                icon: Icons.delete_outline,
                tooltip: t.common.delete,
                size: m.isMobile ? 34 : 28,
                iconSize: m.isMobile ? 18 : 15,
                onPressed: () => _deleteSelected(context, cubit, state),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _deleteSelected(
    BuildContext context,
    ComicEditCubit cubit,
    ComicEditState state,
  ) async {
    final count = state.selectedImagePaths.length;
    if (count == 0) return;
    final confirmed = await _confirmDelete(
      context,
      title: t.comicEdit.deleteImagesTitle,
      message: t.comicEdit.deleteImagesMessage(count: count),
    );
    if (!confirmed) return;
    await cubit.deleteSelectedImages();
  }

  Future<void> _moveSelected(
    BuildContext context,
    ComicEditCubit cubit,
    ComicEditState state,
  ) async {
    final targets = state.chapters
        .where(
          (chapter) => comicEditChapterId(chapter) != state.selectedChapterId,
        )
        .toList();
    if (targets.isEmpty) return;

    final target = await showCalmDialog<String>(
      context,
      title: t.comicEdit.moveToChapter,
      icon: Icons.drive_file_move_outline,
      maxWidth: 440,
      bodyBuilder: (ctx) => _ChapterPickerList(
        chapters: targets,
        currentId: '',
        onPick: (id) => Navigator.of(ctx).pop(id),
      ),
      actionsBuilder: (ctx) => [
        CalmButton(
          label: t.common.cancel,
          variant: CalmButtonVariant.ghost,
          onPressed: () => Navigator.of(ctx).pop(),
        ),
      ],
    );
    if (target == null) return;
    await cubit.moveSelectedToChapter(target);
  }
}

Future<bool> _confirmDelete(
  BuildContext context, {
  required String title,
  required String message,
}) async {
  return await showCalmDialog<bool>(
        context,
        title: title,
        subtitle: message,
        icon: Icons.delete_outline_rounded,
        tone: CalmTone.danger,
        bodyBuilder: (ctx) => const SizedBox.shrink(),
        actionsBuilder: (ctx) => [
          CalmButton(
            label: t.common.cancel,
            variant: CalmButtonVariant.ghost,
            onPressed: () => Navigator.of(ctx).pop(false),
          ),
          CalmButton(
            label: t.common.delete,
            variant: CalmButtonVariant.danger,
            onPressed: () => Navigator.of(ctx).pop(true),
          ),
        ],
      ) ==
      true;
}

class _ImageTile extends StatelessWidget {
  const _ImageTile({
    super.key,
    required this.localPath,
    required this.index,
    required this.selected,
    required this.selectionMode,
    required this.showHandle,
    required this.imageRevision,
  });

  final String localPath;
  final int index;
  final bool selected;
  final bool selectionMode;
  final bool showHandle;
  final Object imageRevision;

  @override
  Widget build(BuildContext context) {
    final c = context.calm;
    final m = context.calmMetrics;
    return RepaintBoundary(
      child: Stack(
        fit: StackFit.expand,
        children: [
          // 图片只负责显示，只有手柄参与内层 Draggable 的命中测试。
          IgnorePointer(
            child: Stack(
              fit: StackFit.expand,
              children: [
                Container(
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: c.surface2,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: localPath.isEmpty
                      ? Icon(Icons.broken_image_outlined, color: c.text3)
                      : Image(
                          image: ResizeImage(
                            _EditorFileImage(localPath, imageRevision),
                            width: 360,
                          ),
                          fit: BoxFit.cover,
                        ),
                ),
                Positioned(
                  left: 5,
                  bottom: 5,
                  child: Container(
                    constraints: BoxConstraints(
                      minHeight: m.isMobile ? 22 : 18,
                    ),
                    padding: EdgeInsets.symmetric(
                      horizontal: m.isMobile ? 7 : 6,
                    ),
                    decoration: BoxDecoration(
                      color: c.surface.withValues(alpha: 0.88),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      '${index + 1}',
                      textHeightBehavior: kCalmTextHeightBehavior,
                      strutStyle: calmStrut(m.micro),
                      style: TextStyle(
                        fontSize: m.micro,
                        fontWeight: FontWeight.w600,
                        color: c.text2,
                        height: 1.2,
                        leadingDistribution: TextLeadingDistribution.even,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ),
                Positioned.fill(
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    curve: Curves.easeOutCubic,
                    decoration: BoxDecoration(
                      color: selected
                          ? c.accent.withValues(alpha: 0.22)
                          : c.accent.withValues(alpha: 0),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: selected
                            ? c.accent
                            : c.accent.withValues(alpha: 0),
                        width: 2,
                      ),
                    ),
                  ),
                ),
                Positioned(
                  top: 5,
                  right: 5,
                  child: CalmSelectionBadge(
                    visible: selectionMode,
                    selected: selected,
                    size: m.isMobile ? 24 : 20,
                  ),
                ),
              ],
            ),
          ),
          if (showHandle)
            Positioned(
              top: 4,
              left: 4,
              child: MouseRegion(
                cursor: SystemMouseCursors.grab,
                child: Semantics(
                  label: t.bookshelf.sort,
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: c.surface.withValues(alpha: 0.9),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.drag_handle_rounded,
                      size: 20,
                      color: c.text2,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 选择章节 / 封面图片
// ---------------------------------------------------------------------------

class _ChapterPickerList extends StatelessWidget {
  const _ChapterPickerList({
    required this.chapters,
    required this.currentId,
    required this.onPick,
  });

  final List<Map<String, dynamic>> chapters;
  final String currentId;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 320,
      child: ListView(
        children: [
          for (final entry in chapters.asMap().entries)
            _ChapterPickerTile(
              chapter: entry.value,
              index: entry.key,
              selected: comicEditChapterId(entry.value) == currentId,
              onTap: () => onPick(comicEditChapterId(entry.value)),
            ),
        ],
      ).withWindowsWheel(),
    );
  }
}

class _ChapterPickerTile extends StatelessWidget {
  const _ChapterPickerTile({
    required this.chapter,
    required this.index,
    required this.selected,
    required this.onTap,
  });

  final Map<String, dynamic> chapter;
  final int index;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.calm;
    final m = context.calmMetrics;
    final count = ((chapter['images'] as List?) ?? const []).length;
    return CalmListTile(
      title: _chapterDisplayName(chapter),
      subtitle: t.comicEdit.pagesCount(count: count),
      leading: Container(
        width: m.isMobile ? 28 : 24,
        height: m.isMobile ? 28 : 24,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? c.accentSoft : c.surface2,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          '${index + 1}',
          textHeightBehavior: kCalmTextHeightBehavior,
          strutStyle: calmStrut(m.caption),
          style: TextStyle(
            fontSize: m.caption,
            fontWeight: FontWeight.w600,
            color: selected ? c.accent : c.text2,
            height: 1.2,
            leadingDistribution: TextLeadingDistribution.even,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ),
      trailing: selected
          ? Icon(Icons.check, size: m.isMobile ? 20 : 16, color: c.accent)
          : null,
      onTap: onTap,
    );
  }
}

class _CoverImageSelection {
  const _CoverImageSelection({
    required this.chapterId,
    required this.imagePath,
  });

  final String chapterId;
  final String imagePath;
}

Future<void> _pickCoverFromComic(
  BuildContext context,
  ComicEditCubit cubit,
  ComicEditState state,
) async {
  final selection = await showCalmDialog<_CoverImageSelection>(
    context,
    title: t.comicEdit.chooseCoverImage,
    icon: Icons.collections_outlined,
    maxWidth: 560,
    bodyBuilder: (ctx) => _CoverImagePickerBody(
      from: cubit.from,
      comicId: cubit.comicId,
      chapters: state.chapters,
      imageRevision: state.imageRevision,
      onPick: (value) => Navigator.of(ctx).pop(value),
    ),
    actionsBuilder: (ctx) => [
      CalmButton(
        label: t.common.cancel,
        variant: CalmButtonVariant.ghost,
        onPressed: () => Navigator.of(ctx).pop(),
      ),
    ],
  );
  if (selection == null) return;
  await cubit.saveCoverFromImage(selection.chapterId, selection.imagePath);
}

class _CoverImagePickerBody extends StatefulWidget {
  const _CoverImagePickerBody({
    required this.from,
    required this.comicId,
    required this.chapters,
    required this.imageRevision,
    required this.onPick,
  });

  final Object imageRevision;
  final String from;
  final String comicId;
  final List<Map<String, dynamic>> chapters;
  final ValueChanged<_CoverImageSelection> onPick;

  @override
  State<_CoverImagePickerBody> createState() => _CoverImagePickerBodyState();
}

class _CoverImagePickerBodyState extends State<_CoverImagePickerBody> {
  String _chapterId = '';
  Future<Map<String, String>> _pathsFuture = Future.value(const {});

  @override
  void initState() {
    super.initState();
    _chapterId = widget.chapters.isEmpty
        ? ''
        : comicEditChapterId(widget.chapters.first);
    _startLoad();
  }

  Map<String, dynamic>? get _chapter {
    for (final chapter in widget.chapters) {
      if (comicEditChapterId(chapter) == _chapterId) return chapter;
    }
    return widget.chapters.isEmpty ? null : widget.chapters.first;
  }

  List<Map<String, dynamic>> get _images {
    final chapter = _chapter;
    if (chapter == null) return const [];
    return ((chapter['images'] as List?) ?? const <dynamic>[])
        .whereType<Map>()
        .map((image) => Map<String, dynamic>.from(image))
        .toList();
  }

  void _startLoad() {
    final chapter = _chapter;
    if (chapter == null) {
      _pathsFuture = Future.value(const {});
      return;
    }
    _pathsFuture = _resolvePaths(chapter);
  }

  Future<Map<String, String>> _resolvePaths(
    Map<String, dynamic> chapter,
  ) async {
    final storageId = comicEditChapterStorageId(chapter);
    final images = ((chapter['images'] as List?) ?? const <dynamic>[])
        .whereType<Map>()
        .map((image) => Map<String, dynamic>.from(image))
        .toList();
    final pool = Pool(8);
    try {
      final entries = await Future.wait(
        images.map(
          (image) => pool.withResource(() async {
            final path = image['path']?.toString() ?? '';
            final local = await _resolvePageLocalPath(
              from: widget.from,
              comicId: widget.comicId,
              storageId: storageId,
              path: path,
            );
            return MapEntry(path, local);
          }),
        ),
      );
      return Map.fromEntries(entries);
    } finally {
      await pool.close();
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.calm;
    final images = _images;
    final chapter = _chapter;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (chapter != null) ...[
          _ChapterSelector(
            chapters: widget.chapters,
            chapter: chapter,
            onChanged: (value) {
              setState(() {
                _chapterId = value;
                _startLoad();
              });
            },
          ),
          const SizedBox(height: 12),
        ],
        SizedBox(
          height: 380,
          child: images.isEmpty
              ? Align(
                  alignment: Alignment.topCenter,
                  child: CalmEmptyState(
                    icon: Icons.photo_library_outlined,
                    title: t.comicEdit.emptyChapter,
                  ),
                )
              : FutureBuilder<Map<String, String>>(
                  future: _pathsFuture,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState != ConnectionState.done) {
                      return const Center(child: CalmLoading(size: 20));
                    }
                    final paths = snapshot.data ?? const <String, String>{};
                    return GridView.builder(
                      gridDelegate:
                          const SliverGridDelegateWithMaxCrossAxisExtent(
                            maxCrossAxisExtent: 130,
                            mainAxisSpacing: 8,
                            crossAxisSpacing: 8,
                            childAspectRatio: 0.68,
                          ),
                      itemCount: images.length,
                      itemBuilder: (context, index) {
                        final image = images[index];
                        final path = image['path']?.toString() ?? '';
                        final local = paths[path] ?? '';
                        return MouseRegion(
                          cursor: SystemMouseCursors.click,
                          child: GestureDetector(
                            onTap: () => widget.onPick(
                              _CoverImageSelection(
                                chapterId: _chapterId,
                                imagePath: path,
                              ),
                            ),
                            child: Container(
                              clipBehavior: Clip.antiAlias,
                              decoration: BoxDecoration(
                                color: c.surface2,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: local.isEmpty
                                  ? Icon(
                                      Icons.broken_image_outlined,
                                      color: c.text3,
                                    )
                                  : Image(
                                      image: ResizeImage(
                                        _EditorFileImage(
                                          local,
                                          widget.imageRevision,
                                        ),
                                        width: 280,
                                      ),
                                      fit: BoxFit.cover,
                                    ),
                            ),
                          ),
                        );
                      },
                    ).withWindowsWheel();
                  },
                ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// 文件选择与章节弹窗
// ---------------------------------------------------------------------------

Future<({List<File> files, bool cleanupAfterUse})> _pickComicPhotos({
  required bool multiple,
}) async {
  if (isOhos) {
    final paths = await pickOhosPhotos(multiple: multiple);
    return (files: paths.map(File.new).toList(), cleanupAfterUse: true);
  }
  if (BreezePlatform.isAndroid || BreezePlatform.isIOS) {
    final platform = ImagePickerPlatform.instance;
    if (platform is ImagePickerAndroid) platform.useAndroidPhotoPicker = true;
    final picker = ImagePicker();
    if (multiple) {
      final images = await picker.pickMultiImage(requestFullMetadata: false);
      return (
        files: [for (final image in images) File(image.path)],
        cleanupAfterUse: false,
      );
    }
    final image = await picker.pickImage(
      source: ImageSource.gallery,
      requestFullMetadata: false,
    );
    return (
      files: [if (image != null) File(image.path)],
      cleanupAfterUse: false,
    );
  }
  final typeGroup = XTypeGroup(
    label: 'images',
    extensions: LocalComicScanner.imageExtensions.toList(growable: false),
  );
  if (multiple) {
    final files = await openFiles(acceptedTypeGroups: [typeGroup]);
    return (
      files: [for (final file in files) File(file.path)],
      cleanupAfterUse: false,
    );
  }
  final file = await openFile(acceptedTypeGroups: [typeGroup]);
  return (files: [if (file != null) File(file.path)], cleanupAfterUse: false);
}

Future<void> _cleanupPickedTempFiles(List<File> files) async {
  for (final file in files) {
    try {
      if (await file.exists()) {
        await file.delete();
      }
    } catch (_) {}
  }
}

Future<void> _pickCover(ComicEditCubit cubit) async {
  try {
    final picked = await _pickComicPhotos(multiple: false);
    if (picked.files.isEmpty) return;
    try {
      if (!cubit.isClosed) {
        await cubit.saveCover(picked.files.single);
      }
    } finally {
      if (picked.cleanupAfterUse) {
        await _cleanupPickedTempFiles(picked.files);
      }
    }
  } catch (e) {
    showErrorToast(t.error.importFailed(error: e.toString()));
  }
}

Future<void> _importChapters(BuildContext context, ComicEditCubit cubit) async {
  final choice = await showCalmSheet<String>(
    context,
    title: t.comicEdit.importChapters,
    builder: (ctx) {
      final c = ctx.calm;
      final m = ctx.calmMetrics;
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!BreezePlatform.isIOS && !isOhos)
            CalmListTile(
              leading: Icon(
                Icons.folder_open_outlined,
                size: m.isMobile ? 22 : 18,
                color: c.text2,
              ),
              title: t.bookshelf.importExternalFolder,
              subtitle: t.bookshelf.importExternalFolderHint,
              onTap: () => Navigator.of(ctx).pop('folder'),
            ),
          CalmListTile(
            leading: Icon(
              Icons.archive_outlined,
              size: m.isMobile ? 22 : 18,
              color: c.text2,
            ),
            title: t.bookshelf.importExternalArchive,
            subtitle: t.bookshelf.importExternalArchiveHint,
            onTap: () => Navigator.of(ctx).pop('archive'),
          ),
        ],
      );
    },
  );
  if (choice == null) return;

  try {
    final picked = choice == 'folder'
        ? await pickLocalComicDirectory()
        : await pickLocalComicArchive();
    if (picked == null || cubit.isClosed) return;
    await cubit.importChaptersFromPath(
      sourcePath: picked.path,
      isDirectory: picked.isDirectory,
      cleanupRoot: picked.cleanupRoot,
      uncategorizedName: t.bookshelf.importUncategorized,
    );
  } catch (e) {
    showErrorToast(t.error.importFailed(error: e.toString()));
  }
}

Future<void> _importImages(
  BuildContext context,
  ComicEditCubit cubit,
  ComicEditState state,
) async {
  if (state.chapters.isEmpty) {
    showErrorToast(t.comicEdit.noChapters);
    return;
  }
  final chapterId = state.chapters.length == 1
      ? comicEditChapterId(state.chapters.single)
      : await _pickChapterForImport(context, state);
  if (chapterId == null) return;

  try {
    final picked = await _pickComicPhotos(multiple: true);
    if (picked.files.isEmpty) return;
    try {
      if (!cubit.isClosed) {
        await cubit.importImagesToChapter(chapterId, picked.files);
      }
    } finally {
      if (picked.cleanupAfterUse) {
        await _cleanupPickedTempFiles(picked.files);
      }
    }
  } catch (e) {
    showErrorToast(t.error.importFailed(error: e.toString()));
  }
}

/// 导入图片前先选目标章节，默认当前章节。
Future<String?> _pickChapterForImport(
  BuildContext context,
  ComicEditState state,
) async {
  final chapters = state.chapters;
  if (chapters.isEmpty) return null;
  final currentId = state.selectedChapterId.isNotEmpty
      ? state.selectedChapterId
      : comicEditChapterId(chapters.first);
  return showCalmDialog<String>(
    context,
    title: t.comicEdit.selectChapter,
    icon: Icons.list_alt_rounded,
    maxWidth: 440,
    bodyBuilder: (ctx) => _ChapterPickerList(
      chapters: chapters,
      currentId: currentId,
      onPick: (id) => Navigator.of(ctx).pop(id),
    ),
    actionsBuilder: (ctx) => [
      CalmButton(
        label: t.common.cancel,
        variant: CalmButtonVariant.ghost,
        onPressed: () => Navigator.of(ctx).pop(),
      ),
    ],
  );
}

String _chapterDisplayName(Map<String, dynamic> chapter) {
  final name = chapter['name']?.toString() ?? '';
  return name.isEmpty ? t.comicEdit.chapterName : name;
}

Future<void> _editChapterVolume(
  BuildContext context,
  ComicEditCubit cubit,
  Map<String, dynamic> chapter,
) async {
  final value = await _showNameDialog(
    context,
    title: t.comicEdit.editVolume,
    hint: t.comicEdit.volumeHint,
    initial: chapter['groupTitle']?.toString() ?? '',
  );
  if (value == null) return;
  await cubit.setChapterVolume(comicEditChapterId(chapter), value);
}

Future<void> _renameChapter(
  BuildContext context,
  ComicEditCubit cubit,
  Map<String, dynamic> chapter,
) async {
  final value = await _showNameDialog(
    context,
    title: t.comicEdit.renameChapter,
    hint: t.comicEdit.chapterNameHint,
    initial: chapter['name']?.toString() ?? '',
  );
  if (value == null) return;
  await cubit.renameChapter(comicEditChapterId(chapter), value);
}

Future<void> _addChapter(
  BuildContext context,
  ComicEditCubit cubit, {
  VoidCallback? onAdded,
}) async {
  final value = await _showNameDialog(
    context,
    title: t.comicEdit.addChapter,
    hint: t.comicEdit.addChapterHint,
  );
  if (value == null) return;
  await cubit.addChapter(value);
  if (!cubit.isClosed && cubit.state.error.isEmpty) {
    onAdded?.call();
  }
}

Future<void> _editTitle(
  BuildContext context,
  ComicEditCubit cubit,
  String title,
) async {
  final value = await _showTitleDialog(context, initial: title);
  if (value == null || cubit.isClosed) return;
  await cubit.saveTitle(value);
}

Future<String?> _showTitleDialog(
  BuildContext context, {
  required String initial,
}) async {
  final controller = TextEditingController(text: initial);
  var value = initial;
  final result = await showCalmDialog<String>(
    context,
    title: t.comicEdit.comicTitle,
    icon: Icons.edit_outlined,
    maxWidth: 440,
    bodyBuilder: (ctx) => CalmTextArea(
      controller: controller,
      hintText: t.comicEdit.titleHint,
      minLines: 1,
      maxLines: 6,
      onChanged: (next) => value = next,
    ),
    actionsBuilder: (ctx) => [
      CalmButton(
        label: t.common.cancel,
        variant: CalmButtonVariant.ghost,
        onPressed: () => Navigator.of(ctx).pop(),
      ),
      CalmButton(
        label: t.common.ok,
        variant: CalmButtonVariant.primary,
        onPressed: () => Navigator.of(ctx).pop(value),
      ),
    ],
  );
  controller.dispose();
  return result;
}

Future<String?> _showNameDialog(
  BuildContext context, {
  required String title,
  required String hint,
  String initial = '',
}) async {
  final controller = TextEditingController(text: initial);
  var value = initial;
  final result = await showCalmDialog<String>(
    context,
    title: title,
    icon: Icons.edit_outlined,
    maxWidth: 440,
    bodyBuilder: (ctx) => CalmTextField(
      controller: controller,
      hintText: hint,
      clearable: true,
      onChanged: (next) => value = next,
      onSubmitted: (next) => Navigator.of(ctx).pop(next),
    ),
    actionsBuilder: (ctx) => [
      CalmButton(
        label: t.common.cancel,
        variant: CalmButtonVariant.ghost,
        onPressed: () => Navigator.of(ctx).pop(),
      ),
      CalmButton(
        label: t.common.ok,
        variant: CalmButtonVariant.primary,
        onPressed: () => Navigator.of(ctx).pop(value),
      ),
    ],
  );
  controller.dispose();
  return result;
}
