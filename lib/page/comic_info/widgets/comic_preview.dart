import 'dart:io';

import 'package:zephyr/page/comic_info/widgets/comic_inline_details_surface.dart';

import 'package:auto_route/auto_route.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/config/router/router.gr.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/page/comic_info/bloc/comic_preview_bloc.dart';
import 'package:zephyr/page/comic_info/bloc/get_comic_info_bloc.dart';
import 'package:zephyr/page/comic_info/models/comic_magnet.dart';
import 'package:zephyr/page/comic_info/models/unified_plugin_preview.dart';
import 'package:zephyr/type/enum.dart';
import 'package:venire_design_system/venire_design_system.dart';
import 'package:zephyr/widgets/picture_bloc/bloc/picture_bloc.dart';
import 'package:zephyr/widgets/picture_bloc/models/picture_info.dart';
import 'package:zephyr/widgets/toast.dart';

import 'package:venire_design_system/icons.dart';
class ComicPreviewSliver extends StatelessWidget {
  const ComicPreviewSliver({super.key});

  @override
  Widget build(BuildContext context) {
    // 磁力是画廊级的，只挂在第一张封面（预览的「封面」）上。
    // 下载详情等场景没有 GetComicInfoBloc，取不到就整颗按钮不出现。
    final hasComicInfoBloc =
        context
            .findAncestorWidgetOfExactType<BlocProvider<GetComicInfoBloc>>() !=
        null;
    final magnet = hasComicInfoBloc
        ? comicMagnetOf(
            BlocProvider.of<GetComicInfoBloc>(context).state.allInfo,
          )
        : '';
    // 完整详情与侧栏原位详情共用同一多图组件（VenireDetailMediaView）。
    return BlocBuilder<ComicPreviewBloc, ComicPreviewState>(
      builder: (context, state) {
        final bloc = context.read<ComicPreviewBloc>();
        final busy =
            state.status == ComicPreviewStatus.initial ||
            state.status == ComicPreviewStatus.loadingMore;
        if (state.items.isEmpty &&
            state.status == ComicPreviewStatus.success &&
            state.hasReachedMax) {
          return const SliverToBoxAdapter(child: SizedBox.shrink());
        }
        final failure =
            state.status == ComicPreviewStatus.failure ||
            state.status == ComicPreviewStatus.getMoreFailure;
        return SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
            child: ComicInlinePreviewGallery(
              key: const ValueKey('rossi_full_preview_gallery'),
              mediaKey: '${bloc.from}:${bloc.comicId}',
              count: state.items.length,
              loading: busy,
              error: failure ? t.comicInfo.previewLoadFailed : null,
              onRetry: () => bloc.add(
                LoadComicPreview(loadMore: state.items.isNotEmpty),
              ),
              onMore: !busy && !state.hasReachedMax && !failure
                  ? () => bloc.add(const LoadComicPreview(loadMore: true))
                  : null,
              itemBuilder: (_, index) => _ComicPreviewTile(
                key: ValueKey(_itemKey(state.items[index], index)),
                item: state.items[index],
                comicId: bloc.comicId,
                from: bloc.from,
                magnet: index == 0 ? magnet : '',
              ),
            ),
          ),
        );
      },
    );
  }

  String _itemKey(UnifiedPluginPreviewItem item, int index) {
    if (item.id.trim().isNotEmpty) return item.id;
    return '${item.path}|${item.url}|$index';
  }
}

class _ComicPreviewTile extends StatelessWidget {
  const _ComicPreviewTile({
    super.key,
    required this.item,
    required this.comicId,
    required this.from,
    this.magnet = '',
  });

  final UnifiedPluginPreviewItem item;
  final String comicId;
  final String from;

  /// 非空时在这张封面上叠一颗「复制磁力」按钮。
  final String magnet;

  @override
  Widget build(BuildContext context) {
    final m = context.calmMetrics;
    final pictureInfo = PictureInfo(
      from: from,
      url: item.url,
      path: item.path,
      cartoonId: comicId,
      chapterId: 'preview',
      pictureType: PictureType.comic,
      extern: item.extern,
    );
    return BlocProvider(
      create: (_) => PictureBloc()..add(GetPicture(pictureInfo)),
      child: BlocBuilder<PictureBloc, PictureLoadState>(
        builder: (context, state) {
          switch (state.status) {
            case PictureLoadStatus.initial:
              // 静态占位：预览图数量多，持续动画在墨水屏上会拖出残影。
              return _tileBackground(
                context,
                GlyphIcon(AppGlyphs.photos, size: m.isMobile ? 22 : 18, color: context.calm.text3.withValues(alpha: 0.7)),
              );
            case PictureLoadStatus.success:
              final imageTile = MouseRegion(
                cursor: SystemMouseCursors.click,
                child: GestureDetector(
                  onTap: () => context.pushRoute(
                    FullRouteImageRoute(imagePath: state.imagePath!),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: _tileBackground(
                      context,
                      Image.file(
                        File(state.imagePath!),
                        fit: BoxFit.contain,
                        cacheWidth: 360,
                      ),
                    ),
                  ),
                ),
              );
              if (magnet.isEmpty) return imageTile;
              final scheme = Theme.of(context).colorScheme;
              return Stack(
                fit: StackFit.expand,
                children: [
                  imageTile,
                  Positioned(
                    right: 8,
                    bottom: 8,
                    child: Tooltip(
                      message: t.comicInfo.copyMagnetLink,
                      child: Material(
                        key: const ValueKey('rossi_preview_copy_magnet_btn'),
                        color: scheme.secondaryContainer.withValues(
                          alpha: 0.92,
                        ),
                        shape: const StadiumBorder(),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: _copyMagnet,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                GlyphIcon(
                                  AppGlyphs.copy,
                                  size: 14,
                                  color: scheme.onSecondaryContainer,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  t.comicInfo.copyMagnetLink,
                                  style: Theme.of(context).textTheme.labelSmall
                                      ?.copyWith(
                                        color: scheme.onSecondaryContainer,
                                        fontWeight: FontWeight.w700,
                                      ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            case PictureLoadStatus.failure:
              return MouseRegion(
                cursor: SystemMouseCursors.click,
                child: GestureDetector(
                  onTap: () =>
                      context.read<PictureBloc>().add(GetPicture(pictureInfo)),
                  child: _tileBackground(
                    context,
                    GlyphIcon(AppGlyphs.refresh, size: m.isMobile ? 22 : 18, color: context.calm.text2),
                  ),
                ),
              );
          }
        },
      ),
    );
  }

  Widget _tileBackground(BuildContext context, Widget child) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.calm.surface2,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Center(child: child),
    );
  }

  Future<void> _copyMagnet() async {
    await Clipboard.setData(ClipboardData(text: magnet));
    showSuccessToast(t.comicInfo.copiedToClipboard(name: magnet));
  }
}

/// 原位详情使用横向轨道，复用相同的插件分页、图片缓存和打开原图动作。
class ComicInlinePreview extends StatelessWidget {
  const ComicInlinePreview({super.key});
  @override
  Widget build(BuildContext context) =>
      BlocBuilder<ComicPreviewBloc, ComicPreviewState>(
        builder: (context, state) {
          final bloc = context.read<ComicPreviewBloc>();
          final busy =
              state.status == ComicPreviewStatus.initial ||
              state.status == ComicPreviewStatus.loadingMore;
          if (state.items.isEmpty &&
              state.status == ComicPreviewStatus.success &&
              state.hasReachedMax) {
            return const SizedBox.shrink();
          }
          final failure =
              state.status == ComicPreviewStatus.failure ||
              state.status == ComicPreviewStatus.getMoreFailure;
          return ComicInlinePreviewGallery(
            mediaKey: 'inline:${bloc.from}:${bloc.comicId}',
            count: state.items.length,
            loading: busy,
            error: failure ? t.comicInfo.previewLoadFailed : null,
            onRetry: () =>
                bloc.add(LoadComicPreview(loadMore: state.items.isNotEmpty)),
            onMore: !busy && !state.hasReachedMax && !failure
                ? () => bloc.add(const LoadComicPreview(loadMore: true))
                : null,
            itemBuilder: (_, index) => _ComicPreviewTile(
              key: ValueKey('inline:${state.items[index].id}:$index'),
              item: state.items[index],
              comicId: bloc.comicId,
              from: bloc.from,
            ),
          );
        },
      );
}
