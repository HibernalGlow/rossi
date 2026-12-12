import 'package:venire_side_detail/venire_side_detail.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/icons/icons.dart';
import 'package:zephyr/i18n/strings.g.dart';

import 'package:venire_design_system/venire_design_system.dart' show M3EProgressIndicator;

/// 原位详情的内容布局。封面和书名属于上方被选中的卡片，不在这里重复。
/// 业务宿主提供真实操作、元数据和章节；这里仅负责空间与层级。
class ComicInlineDetailsSurface extends StatelessWidget {
  const ComicInlineDetailsSurface({
    super.key,
    required this.onClose,
    required this.operations,
    this.metadata,
    this.description,
    this.chapters,
    this.preview,
    this.tools,
    this.showBottomCollapse,
    this.bottomActions,
    this.showTopClose = true,
  });

  final VoidCallback onClose;
  final Widget operations;
  final Widget? metadata;
  final Widget? description;
  final Widget? chapters;
  final Widget? preview;
  final Widget? tools;
  final bool? showBottomCollapse;
  final List<Widget>? bottomActions;
  final bool showTopClose;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final hasDetails =
        metadata != null ||
        description != null ||
        preview != null ||
        chapters != null;
    final displayBottomCollapse = showBottomCollapse ?? hasDetails;
    return Material(
      color: colors.surfaceContainerHigh,
      borderRadius: BorderRadius.circular(28),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    t.comicInfo.workTools,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                if (showTopClose)
                  IconButton(
                    tooltip: t.comicInfo.collapseDetails,
                    constraints: const BoxConstraints(
                      minWidth: 48,
                      minHeight: 48,
                    ),
                    onPressed: onClose,
                    icon: const GlyphIcon(AppGlyphs.close),
                  ),
              ],
            ),
            operations,
            if (tools != null) ...[const SizedBox(height: 8), tools!],
            if (metadata != null || description != null || preview != null) ...[
              const SizedBox(height: 20),
              LayoutBuilder(
                builder: (context, constraints) {
                  final text = Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ?metadata,
                      if (description != null) ...[
                        if (metadata != null) const SizedBox(height: 16),
                        description!,
                      ],
                    ],
                  );
                  if (constraints.maxWidth >= 760 &&
                      preview != null &&
                      (metadata != null || description != null)) {
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(flex: 3, child: text),
                        const SizedBox(width: 24),
                        Expanded(flex: 2, child: preview!),
                      ],
                    );
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      text,
                      if (preview != null) ...[
                        if (metadata != null || description != null)
                          const SizedBox(height: 20),
                        preview!,
                      ],
                    ],
                  );
                },
              ),
            ],
            if (chapters != null) ...[const SizedBox(height: 20), chapters!],
            if (displayBottomCollapse || bottomActions != null) ...[
              const SizedBox(height: 20),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children:
                    bottomActions ??
                    [
                      FilledButton.tonalIcon(
                        onPressed: onClose,
                        style: FilledButton.styleFrom(
                          shape: const StadiumBorder(),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 24,
                            vertical: 12,
                          ),
                        ),
                        icon: const GlyphIcon(AppGlyphs.chevronUp),
                        label: Text(t.comicInfo.collapseDetails),
                      ),
                    ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// 固定高度的预览轨道与外层纵向滚动互不争抢；图片由加载器保留原比例。
/// Rossi 侧栏详情多图：宽于此值用内嵌标签页，否则缩略条（复用内联详情双栏断点 760）。
const double rossiSideDetailTabsMinWidth = 760;

/// Rossi 共享多图切换外观（与 Ptilo 共用同一套 `VenireSideDetailConfig` / `VenireThumbnailBarSettings` 能力）。
final ValueNotifier<VenireSideDetailAppearance> rossiSideDetailAppearance =
    ValueNotifier<VenireSideDetailAppearance>(
      const VenireSideDetailAppearance(
        config: VenireSideDetailConfig(
          tabsMinWidth: rossiSideDetailTabsMinWidth,
        ),
        thumbnailSettings: VenireThumbnailBarSettings(),
      ),
    );

class ComicInlinePreviewGallery extends StatefulWidget {
  const ComicInlinePreviewGallery({
    super.key,
    required this.count,
    required this.itemBuilder,
    this.mediaKey,
    this.thumbnailBuilder,
    this.onOpenPage,
    this.onMore,
    this.loading = false,
    this.error,
    this.onRetry,
  });
  final int count;
  final IndexedWidgetBuilder itemBuilder;
  final Object? mediaKey;
  final IndexedWidgetBuilder? thumbnailBuilder;
  final ValueChanged<int>? onOpenPage;
  final VoidCallback? onMore;
  final bool loading;
  final String? error;
  final VoidCallback? onRetry;

  @override
  State<ComicInlinePreviewGallery> createState() =>
      _ComicInlinePreviewGalleryState();
}

class _ComicInlinePreviewGalleryState extends State<ComicInlinePreviewGallery> {
  int _requestedAt = -1;

  @override
  void didUpdateWidget(covariant ComicInlinePreviewGallery oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.mediaKey != widget.mediaKey) {
      _requestedAt = -1;
    }
  }

  /// 翻到最后一张已加载的预览时自动请求下一页（替代原横向轨道的滚动到底加载）。
  void _onPageChanged(int index) {
    if (widget.onMore == null || widget.loading) return;
    if (index >= widget.count - 1 && _requestedAt != widget.count) {
      _requestedAt = widget.count;
      widget.onMore!();
    }
  }

  void _openCustomizeSheet(BuildContext context) {
    final current = rossiSideDetailAppearance.value;
    showVenireSideDetailCustomizeSheet(
      context,
      initialConfig: current.config,
      initialThumbnailSettings: current.thumbnailSettings,
      onChanged: (next) => rossiSideDetailAppearance.value = next,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                t.comicInfo.imagePreview,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            if (widget.onMore != null)
              TextButton(
                onPressed: widget.onMore,
                child: Text(t.oldHome.loadMore),
              ),
          ],
        ),
        const SizedBox(height: 8),
        if (widget.count > 0)
          ValueListenableBuilder<VenireSideDetailAppearance>(
            valueListenable: rossiSideDetailAppearance,
            builder: (context, appearance, _) => SizedBox(
              key: const ValueKey('rossi_inline_preview_media'),
              height: 320,
              child: VenireDetailMediaView(
                mediaKey: widget.mediaKey,
                config: appearance.config,
                thumbnailSettings: appearance.thumbnailSettings,
                pageCount: widget.count,
                pageLabel: (i) => t.comicInfo.previewPageN(n: i + 1),
                indicatorSemanticsLabel: (active, total) => '$active/$total',
                onPageChanged: _onPageChanged,
                onOpenPage: widget.onOpenPage,
                onOpenCustomization: () => _openCustomizeSheet(context),
                thumbnailBuilder: widget.thumbnailBuilder,
                pageBuilder: (context, index, _) => ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: widget.itemBuilder(context, index),
                ),
              ),
            ),
          ),
        if (widget.loading)
          const Padding(
            padding: EdgeInsets.all(16),
            child: M3EProgressIndicator.linear(),
          ),
        if (widget.error != null)
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(widget.error!, maxLines: 3, overflow: TextOverflow.ellipsis),
              if (widget.onRetry != null)
                TextButton(
                  onPressed: widget.onRetry,
                  child: Text(t.searchResult.retry),
                ),
            ],
          ),
      ],
    );
  }
}

/// 按需增加章节，避免展开一部千章作品就构建整个目录。
class ComicInlineChapterBoard extends StatefulWidget {
  const ComicInlineChapterBoard({
    super.key,
    required this.count,
    required this.itemBuilder,
    required this.onReverse,
    this.reversed = false,
  });
  final int count;
  final IndexedWidgetBuilder itemBuilder;
  final VoidCallback onReverse;
  final bool reversed;
  @override
  State<ComicInlineChapterBoard> createState() =>
      _ComicInlineChapterBoardState();
}

class _ComicInlineChapterBoardState extends State<ComicInlineChapterBoard> {
  int _visible = 12;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            t.comicInfo.chapterCount(count: widget.count),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          TextButton.icon(
            onPressed: widget.onReverse,
            icon: MorphingGlyph(
              on: widget.reversed,
              glyph: AppGlyphs.arrowDown,
              turns: 0.5,
            ),
            label: Text(
              widget.reversed
                  ? t.comicInfo.restoreForwardOrder
                  : t.comicInfo.reverseOrderLabel,
            ),
          ),
        ],
      ),
      if (widget.count == 0)
        Padding(
          padding: EdgeInsets.all(12),
          child: Text(t.comicInfo.noChaptersYet),
        ),
      LayoutBuilder(
        builder: (context, constraints) {
          final columns = constraints.maxWidth >= 680 ? 2 : 1;
          final width = (constraints.maxWidth - (columns - 1) * 8) / columns;
          return Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (var i = 0; i < widget.count && i < _visible; i++)
                SizedBox(width: width, child: widget.itemBuilder(context, i)),
            ],
          );
        },
      ),
      if (_visible < widget.count)
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => setState(() => _visible += 24),
            icon: const GlyphIcon(AppGlyphs.chevronDown),
            label: Text(t.comicInfo.showMoreChapters),
          ),
        ),
    ],
  );
}
