import 'dart:io';

import 'package:zephyr/widgets/comic_cover_transition.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:zephyr/main.dart';
import 'package:venire_design_system/venire_design_system.dart';

import 'package:zephyr/widgets/picture_bloc/bloc/picture_bloc.dart';
import 'package:zephyr/widgets/picture_bloc/models/picture_info.dart';
import 'package:zephyr/type/enum.dart';
import 'package:zephyr/widgets/comic_simplify_entry/comic_simplify_entry.dart';
import 'package:venire_assets/venire_assets.dart';

/// 暂时把当前书架已解码的封面交给同图源的新卡片，避免列表重排时闪回占位。
/// 缓存仅由书架动效持有，不创建全局图片缓存。
class CoverThumbnailScope extends InheritedWidget {
  const CoverThumbnailScope({
    super.key,
    required this.images,
    required super.child,
  });

  final Map<PictureInfo, ImageProvider> images;

  @override
  bool updateShouldNotify(CoverThumbnailScope oldWidget) => false;
}

class CoverWidget extends StatefulWidget {
  final String fileServer;
  final String path;
  final String id;
  final PictureType pictureType;
  final String from;
  final bool roundedCorner;
  final double? width;
  final double? height;

  const CoverWidget({
    super.key,
    required this.fileServer,
    required this.path,
    required this.id,
    required this.pictureType,
    required this.from,
    this.roundedCorner = true,
    this.width,
    this.height,
  });

  /// 读取一张已挂载封面的实际边界与解码 provider，供书架重排动画复用。
  static ({Rect bounds, PictureInfo picture, ImageProvider? image})? snapshot(
    BuildContext card,
  ) {
    ({Rect bounds, PictureInfo picture, ImageProvider? image})? result;
    void visit(Element element) {
      if (result != null) return;
      if (element is StatefulElement && element.state is _CoverWidgetState) {
        final bounds = ComicCoverFlight.bounds(element);
        if (bounds != null) {
          final state = element.state as _CoverWidgetState;
          result = (
            bounds: bounds,
            picture: state._pictureInfo,
            image: state._imageProvider,
          );
        }
        return;
      }
      element.visitChildElements(visit);
    }

    card.visitChildElements(visit);
    return result;
  }

  @override
  State<CoverWidget> createState() => _CoverWidgetState();
}

class _CoverWidgetState extends State<CoverWidget> {
  /// 封面 provider 缓存（防闪，见 success 分支注释）。
  late PictureInfo _pictureInfo;
  late PictureBloc _bloc;

  /// 封面 provider 缓存（防闪，见 success 分支注释）。
  ImageProvider? _imageProvider;
  ImageProvider? _placeholder;
  String? _imageProviderPath;

  @override
  void initState() {
    super.initState();
    _pictureInfo = _buildPictureInfo();
    _placeholder = context
        .getInheritedWidgetOfExactType<CoverThumbnailScope>()
        ?.images[_pictureInfo];
    // Bloc 由 State 持有：build 里只引用，不创建。
    // 以前写在 BlocProvider.create 闭包里，每次 build 都会 new 一个 Bloc
    // 并 add 一次 GetPicture（实例被丢弃但 IO 已发出），纯浪费。
    _bloc = PictureBloc()..add(GetPicture(_pictureInfo));
  }

  @override
  void didUpdateWidget(covariant CoverWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    final sourceChanged =
        oldWidget.fileServer != widget.fileServer ||
        oldWidget.path != widget.path ||
        oldWidget.id != widget.id ||
        oldWidget.pictureType != widget.pictureType ||
        oldWidget.from != widget.from;
    final sizeChanged =
        oldWidget.width != widget.width || oldWidget.height != widget.height;
    if (sourceChanged) {
      _pictureInfo = _buildPictureInfo();
      _imageProvider = null;
      _placeholder = context
          .getInheritedWidgetOfExactType<CoverThumbnailScope>()
          ?.images[_pictureInfo];
      _bloc.add(GetPicture(_pictureInfo));
    } else if (sizeChanged) {
      // 仅尺寸变化时只重建 ResizeImage，不重新触发磁盘/网络 PictureBloc 请求。
      _imageProvider = null;
    }
  }

  @override
  void dispose() {
    _bloc.close();
    super.dispose();
  }

  PictureInfo _buildPictureInfo() {
    return PictureInfo(
      from: widget.from,
      url: widget.fileServer,
      path: widget.path,
      cartoonId: widget.id,
      pictureType: widget.pictureType,
    );
  }

  double get _radius => widget.roundedCorner ? kComicCardBorderRadius : 0.0;

  @override
  Widget build(BuildContext context) {
    final fallbackWidth = widget.width == null || widget.height == null
        ? MediaQuery.sizeOf(context).width * 0.3
        : 0.0;
    final width = widget.width ?? fallbackWidth;
    final height = widget.height ?? fallbackWidth / 0.75;
    final devicePixelRatio = MediaQuery.devicePixelRatioOf(context);
    final decodeWidth = ((width * devicePixelRatio) * 1.2).round();
    final decodeHeight = ((height * devicePixelRatio) * 1.2).round();
    final c = context.calm;
    final m = context.calmMetrics;
    final radius = _radius;
    return BlocProvider.value(
      value: _bloc,
      child: SizedBox(
        width: width,
        height: height,
        child: BlocBuilder<PictureBloc, PictureLoadState>(
          // 只在图片路径/状态变化时重建，避免无关 rebuild 重新 resolve。
          buildWhen: (prev, curr) =>
              prev.status != curr.status ||
              prev.imagePath != curr.imagePath ||
              prev.result != curr.result,
          builder: (context, state) {
            switch (state.status) {
              case PictureLoadStatus.initial:
                if (_placeholder != null) {
                  return ClipRRect(
                    borderRadius: BorderRadius.circular(radius),
                    child: ComicCoverPreview(image: _placeholder),
                  );
                }
                // 占位保持静态（不用骨架动画/转圈）：墨水屏模式下反复重绘
                // 会留下残影，静态微图标在所有平台都不会持续驱动刷新。
                return Container(
                  width: width,
                  height: height,
                  decoration: BoxDecoration(
                    color: c.surface2,
                    borderRadius: BorderRadius.circular(radius),
                  ),
                  child: Center(
                    child: GlyphIcon(
                      AppGlyphs.openBook,
                      color: c.text3.withValues(alpha: 0.55),
                      size: m.isMobile ? 28 : 24,
                    ),
                  ),
                );
              case PictureLoadStatus.success:
                // image 对象缓存：选中切换等无关 rebuild 不 new provider，
                // DecorationImage 相等就不重新 resolve，封面不闪。
                // 只按目标框等比缩放，保持原图宽高比；再由 BoxFit.cover
                // 裁切。exact 会把封面强行拉成目标框比例（挤压变形）。
                if (_imageProvider == null ||
                    _imageProviderPath != state.imagePath) {
                  _imageProviderPath = state.imagePath;
                  _imageProvider = ResizeImage(
                    FileImage(File(state.imagePath!)),
                    width: decodeWidth < 1 ? 1 : decodeWidth,
                    height: decodeHeight < 1 ? 1 : decodeHeight,
                    policy: ResizeImagePolicy.fit,
                  );
                }
                _placeholder = null;
                return RepaintBoundary(
                  // 用解析后的绝对文件路径做 key：路径一变，图片元素强制
                  // 重建，不依赖 Flutter 复用旧 State。
                  key: ValueKey(state.imagePath),
                  child: Container(
                    width: width,
                    height: height,
                    decoration: BoxDecoration(
                      color: c.surface2,
                      borderRadius: BorderRadius.circular(radius),
                      image: DecorationImage(
                        fit: BoxFit.cover,
                        image: _imageProvider!,
                        onError: (error, stackTrace) {
                          logger.d(
                            '图片解码失败: ${state.imagePath}',
                            error: error,
                            stackTrace: stackTrace,
                          );
                        },
                      ),
                    ),
                  ),
                );
              case PictureLoadStatus.failure:
                if (state.result.toString().contains('404')) {
                  return ClipRRect(
                    borderRadius: BorderRadius.circular(radius),
                    child: Image.asset(
                      VenireAssets.error404,
                      fit: BoxFit.cover,
                    ),
                  );
                }
                return MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: GestureDetector(
                    onTap: () {
                      context.read<PictureBloc>().add(GetPicture(_pictureInfo));
                    },
                    child: Container(
                      width: width,
                      height: height,
                      decoration: BoxDecoration(
                        color: c.surface2,
                        borderRadius: BorderRadius.circular(radius),
                      ),
                      alignment: Alignment.center,
                      child: Container(
                        width: m.isMobile ? 34 : 30,
                        height: m.isMobile ? 34 : 30,
                        decoration: BoxDecoration(
                          color: c.surface,
                          shape: BoxShape.circle,
                          boxShadow: c.shadowSm,
                        ),
                        alignment: Alignment.center,
                        child: GlyphIcon(
                          AppGlyphs.refresh,
                          size: m.isMobile ? 18 : 16,
                          color: c.text2,
                        ),
                      ),
                    ),
                  ),
                );
            }
          },
        ),
      ),
    );
  }
}
