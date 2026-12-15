import 'package:material_ui/material_ui.dart';
import 'package:venire_bento_detail/venire_bento_detail.dart';
import 'package:venire_design_system/venire_design_system.dart'
    show M3EProgressIndicator;
import 'package:venire_side_detail/venire_side_detail.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/icons/icons.dart';

/// 原位详情的内容布局。封面和书名属于上方被选中的卡片，不在这里重复。
/// 底层统一复用 `venire_bento_detail` 的 [VenireBentoDetailSurface]，与 Ptilo 详情页共享
/// Bento 模块卡、超椭圆轮廓、响应双栏与统一收起胶囊；业务宿主仅提供操作、元数据、预览与章节。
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

  bool get _hasOperationsContent =>
      !(operations is SizedBox &&
          (operations as SizedBox).width == 0 &&
          (operations as SizedBox).height == 0 &&
          (operations as SizedBox).child == null);

  @override
  Widget build(BuildContext context) {
    final hasDetails =
        metadata != null ||
        description != null ||
        preview != null ||
        chapters != null;
    final displayBottomCollapse = showBottomCollapse ?? hasDetails;
    final showHero = _hasOperationsContent || tools != null;

    return VenireBentoDetailSurface(
      mode: VenireBentoDetailMode.inline,
      title: t.comicInfo.workTools,
      showTopClose: showTopClose,
      onClose: onClose,
      closeTooltip: t.comicInfo.collapseDetails,
      collapseLabel: t.comicInfo.collapseDetails,
      showBottomCollapse: displayBottomCollapse,
      bottomActions: bottomActions,
      splitBreakpoint: rossiSideDetailTabsMinWidth,
      heroModule: showHero
          ? DetailBentoSurface(
              variant: DetailBentoVariant.hero,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_hasOperationsContent) operations,
                  if (_hasOperationsContent && tools != null)
                    const SizedBox(height: 8),
                  ?tools,
                ],
              ),
            )
          : null,
      primaryModules: [
        if (metadata != null)
          DetailBentoSurface(
            variant: DetailBentoVariant.tags,
            child: metadata!,
          ),
        if (description != null)
          DetailBentoSurface(
            variant: DetailBentoVariant.stats,
            child: description!,
          ),
      ],
      secondaryModules: [
        if (preview != null)
          DetailBentoSurface(
            variant: DetailBentoVariant.gallery,
            child: preview!,
          ),
      ],
      fullWidthModules: [
        if (chapters != null)
          DetailBentoSurface(
            variant: DetailBentoVariant.extension,
            child: chapters!,
          ),
      ],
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
        DetailBentoSectionHeader(
          title: t.comicInfo.imagePreview,
          countText: widget.count > 0 ? '${widget.count}' : null,
          trailing: [
            if (widget.onMore != null)
              DetailMiniPill(
                label: t.oldHome.loadMore,
                leadingIcon: Icons.add_rounded,
                highlighted: true,
                onTap: widget.onMore,
              ),
          ],
        ),
        const SizedBox(height: 10),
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
      DetailBentoSectionHeader(
        title: t.comicInfo.chapterCount(count: widget.count),
        trailing: [
          DetailMiniPill(
            label: widget.reversed
                ? t.comicInfo.restoreForwardOrder
                : t.comicInfo.reverseOrderLabel,
            leadingIcon: widget.reversed
                ? Icons.arrow_upward_rounded
                : Icons.arrow_downward_rounded,
            highlighted: widget.reversed,
            onTap: widget.onReverse,
          ),
        ],
      ),
      const SizedBox(height: 10),
      if (widget.count == 0)
        Padding(
          padding: const EdgeInsets.all(12),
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
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => setState(() => _visible += 24),
              icon: const GlyphIcon(AppGlyphs.chevronDown),
              label: Text(t.comicInfo.showMoreChapters),
            ),
          ),
        ),
    ],
  );
}
