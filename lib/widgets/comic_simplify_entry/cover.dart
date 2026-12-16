import 'dart:async';

import 'package:zephyr/widgets/comic_cover_transition.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:zephyr/main.dart';
import 'package:zephyr/ui/ui.dart';
import 'package:zephyr/util/context/context_extensions.dart';

import 'package:zephyr/widgets/picture_bloc/bloc/picture_bloc.dart';
import 'package:zephyr/widgets/picture_bloc/models/picture_info.dart';
import 'package:zephyr/type/enum.dart';
import 'package:zephyr/widgets/comic_simplify_entry/comic_simplify_entry.dart';
import 'package:zephyr/util/io/local_image.dart';

/// 仅在书架重排期间把可见缩略图交给新卡片（如跨列移动、漫画成为文件夹封面）。
/// 严格按图源和路径匹配，不保留全局图片缓存。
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
  final String? title;
  final Widget? foreground;
  final String fileServer;
  final String path;
  final String id;
  final PictureType pictureType;
  final String from;
  final bool roundedCorner;
  final double? cornerRadius;
  final bool showCardFrame;
  final bool selected;
  final double? width;
  final double? height;

  const CoverWidget({
    super.key,
    this.title,
    this.foreground,
    required this.fileServer,
    required this.path,
    required this.id,
    required this.pictureType,
    required this.from,
    this.roundedCorner = true,
    this.cornerRadius,
    this.showCardFrame = false,
    this.selected = false,
    this.width,
    this.height,
  });

  /// 书架批量操作只复用已解码的图片，不注册详情页的路由和返程监听。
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
      element.visitChildren(visit);
    }

    card.visitChildElements(visit);
    return result;
  }

  /// 点击时只查当前卡片的封面，避免与其它列表中相同漫画的缩略图混淆。
  static ComicCoverFlight flightFrom(BuildContext card, {String title = ''}) {
    ComicCoverFlight? result;
    void visit(Element element) {
      if (result != null) return;
      if (element is StatefulElement && element.state is _CoverWidgetState) {
        final state = element.state as _CoverWidgetState;
        final image = state._imageProvider;
        final start = ComicCoverFlight.bounds(element);
        final anchor = start == null
            ? null
            : ComicCoverFlight.scrollAnchor(
                element,
                start,
                trackViewport: true,
              );
        final screen = Offset.zero & MediaQuery.sizeOf(element);
        final picture = state._pictureInfo;
        final ref = WeakReference(state);
        final label = title.isEmpty ? state.widget.title ?? '' : title;
        // 记录来源路由：返程飞行只在它仍然紧贴详情页下方时才成立。
        final sourceRoute = ModalRoute.of(card);
        late final ComicCoverFlight flight;
        flight = ComicCoverFlight(
          title: label,
          image: image,
          pendingImage: image == null ? state._awaitThumbnail() : null,
          start: start,
          sourceRoute: sourceRoute,
          radius: state._radius,
          sourceShadows: state._shadows,
          foreground: state.widget.foreground == null
              ? null
              : InheritedTheme.captureAll(element, state.widget.foreground!),
          sourceAnchor: anchor,
          onDepart: (route) =>
              ref.target?._hideThumbnail(route, picture, flight),
          onReturnInvalidated: () => ref.target?._revealThumbnail(flight),
          sourceBounds: () {
            // 来源页已经不在栈里、或返程被吊销时不再给出目标位置：详情页
            // 直接走普通退场动画，封面不再飞向早已失效的原地。
            if (flight.returnInvalidated || sourceRoute?.isActive != true) {
              return null;
            }
            final current = ref.target;
            if (current != null &&
                current.mounted &&
                identical(current._pictureInfo, picture)) {
              // 侧滑首帧底页过渡层可能还没布局。用列表锚点，避免把页面视差计入落点。
              if (anchor != null &&
                  flight.detailRoute?.navigator?.userGestureInProgress ==
                      true) {
                return anchor().bounds;
              }
              final measured = ComicCoverFlight.bounds(current.context);
              if (measured != null) return measured;
            }
            final estimated = anchor?.call();
            if (estimated == null) return null;
            final view = estimated.viewport ?? screen;
            return view.overlaps(estimated.bounds) ? null : estimated.bounds;
          },
        );
        if (flight.canFly) state._prepareFlight(flight);
        result = flight;
        return;
      }
      element.visitChildren(visit);
    }

    card.visitChildElements(visit);
    return result ?? ComicCoverFlight(title: title);
  }

  @override
  State<CoverWidget> createState() => _CoverWidgetState();
}

class _CoverWidgetState extends State<CoverWidget> {
  late PictureInfo _pictureInfo;
  late PictureBloc _bloc;
  ImageProvider? _imageProvider;
  ImageProvider? _placeholder;
  String? _imageProviderPath;
  Completer<ImageProvider?>? _pendingImage;

  Future<ImageProvider?> _awaitThumbnail() =>
      (_pendingImage ??= Completer<ImageProvider?>()).future;

  void _resolveThumbnail(ImageProvider? image) {
    _pendingImage?.complete(image);
    _pendingImage = null;
  }

  ComicCoverFlight? _flight;
  ModalRoute<dynamic>? get _coverRoute => _flight?.detailRoute;

  // 必须赶在来源页第一次取快照前标记，等详情页首帧结束就晚了。
  void _prepareFlight(ComicCoverFlight flight) {
    setState(() => _flight = flight);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _flight == flight && flight.detailRoute == null) {
        setState(() => _flight = null);
      }
    });
  }

  void _hideThumbnail(
    ModalRoute<dynamic> route,
    PictureInfo picture,
    ComicCoverFlight flight,
  ) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          flight.returnInvalidated ||
          !route.isActive ||
          !identical(_pictureInfo, picture)) {
        return;
      }
      setState(() => _flight = flight);
      route.completed.then((_) {
        if (mounted && _coverRoute == route) setState(() => _flight = null);
      });
    });
  }

  /// 返程吊销后立刻恢复原卡片：详情页只剩普通退场动画，原位置不该留空洞。
  ///
  /// 观测器在导航更新路由的同一帧里回调，setState 推迟到帧末更安全。
  void _revealThumbnail(ComicCoverFlight flight) {
    if (!mounted || !identical(_coverRoute, flight.detailRoute)) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !flight.returnInvalidated) return;
      if (!identical(_coverRoute, flight.detailRoute)) return;
      setState(() => _flight = null);
    });
  }

  @override
  void initState() {
    super.initState();
    _loadPicture();
  }

  void _loadPicture() {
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
    if (oldWidget.fileServer != widget.fileServer ||
        oldWidget.path != widget.path ||
        oldWidget.id != widget.id ||
        oldWidget.pictureType != widget.pictureType ||
        oldWidget.from != widget.from) {
      _resolveThumbnail(null);
      // 切换图源时不要把旧 Bloc 最后一帧的成功状态当成新图。
      _bloc.close();
      _imageProvider = null;
      _imageProviderPath = null;
      _flight = null;
      _loadPicture();
    } else if (oldWidget.width != widget.width ||
        oldWidget.height != widget.height) {
      // 尺寸变化只调整解码分辨率，保留加载成功态，避免闪回占位图。
      _imageProvider = null;
    }
  }

  @override
  void dispose() {
    _resolveThumbnail(null);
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

  List<BoxShadow>? get _shadows => widget.showCardFrame
      ? buildComicCardShadow(context, selected: widget.selected)
      : null;

  double get _radius =>
      widget.cornerRadius ??
      (widget.roundedCorner ? kComicCardBorderRadius : 0.0);

  @override
  Widget build(BuildContext context) {
    final width = widget.width ?? context.screenWidth * 0.3;
    final height = widget.height ?? (context.screenWidth * 0.3) / 0.75;
    final devicePixelRatio = MediaQuery.devicePixelRatioOf(context);
    final decodeWidth = ((width * devicePixelRatio) * 1.2).round();
    final decodeHeight = ((height * devicePixelRatio) * 1.2).round();
    final c = context.calm;
    final m = context.calmMetrics;
    final radius = _radius;
    // 可见缩略图和最终图片共用同一个绘制节点，新尺寸解码好再换帧。
    Widget buildImage(ImageProvider provider) => RepaintBoundary(
      key: ValueKey(_pictureInfo),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: ColoredBox(
          color: c.surface2,
          child: Image(
            image: provider,
            gaplessPlayback: true,
            excludeFromSemantics: true,
            fit: BoxFit.cover,
            width: width,
            height: height,
            errorBuilder: (_, error, stackTrace) {
              logger.d(
                '图片解码失败: ${_imageProviderPath ?? widget.path}',
                error: error,
                stackTrace: stackTrace,
              );
              return const ComicCoverPreview();
            },
          ),
        ),
      ),
    );

    final image = BlocProvider.value(
      value: _bloc,
      child: BlocBuilder<PictureBloc, PictureLoadState>(
        // 只在图片路径/状态变化时重建，避免无关 rebuild 重新 resolve。
        buildWhen: (prev, curr) =>
            prev.status != curr.status ||
            prev.imagePath != curr.imagePath ||
            prev.result != curr.result,
        builder: (context, state) {
          switch (state.status) {
            case PictureLoadStatus.initial:
              if (_placeholder != null) return buildImage(_placeholder!);
              // 占位保持静态（不用骨架动画/转圈）：墨水屏模式下反复重绘
              // 会留下残影，静态微图标在所有平台都不会持续驱动刷新。
              return ClipRRect(
                borderRadius: BorderRadius.circular(radius),
                child: const ComicCoverPreview(),
              );
            case PictureLoadStatus.success:
              // image 对象缓存：选中切换等无关 rebuild 不 new provider，
              // 同一图源调整尺寸时由 gaplessPlayback 保留上一帧。
              // 只按目标框等比缩放，保持原图宽高比；再由 BoxFit.cover
              // 裁切。exact 会把封面强行拉成目标框比例（挤压变形）。
              if (_imageProvider == null ||
                  _imageProviderPath != state.imagePath) {
                _imageProviderPath = state.imagePath;
                _imageProvider = ResizeImage(
                  localImageProvider(state.imagePath) ??
                      const AssetImage(kLocalImageFallbackAsset),
                  width: decodeWidth < 1 ? 1 : decodeWidth,
                  height: decodeHeight < 1 ? 1 : decodeHeight,
                  policy: ResizeImagePolicy.fit,
                );
              }
              _placeholder = null;
              _resolveThumbnail(_imageProvider);
              return buildImage(_imageProvider!);
            case PictureLoadStatus.failure:
              if (state.result.toString().contains('404')) {
                return ClipRRect(
                  borderRadius: BorderRadius.circular(radius),
                  child: Image.asset(
                    'asset/image/error_image/404.png',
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
                      child: Icon(
                        Icons.refresh_rounded,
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
    );

    Widget card = image;
    if (widget.foreground != null) {
      card = ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: Stack(
          fit: StackFit.expand,
          children: [image, widget.foreground!],
        ),
      );
    }
    // 投影和边框跟随原卡片一起隐藏，避免飞出后原位置留下一层空框。
    if (widget.showCardFrame) {
      final corners = BorderRadius.circular(radius);
      card = AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOutCubic,
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: corners,
          boxShadow: _shadows,
        ),
        foregroundDecoration: BoxDecoration(
          borderRadius: corners,
          border: Border.all(
            color: widget.selected
                ? c.accent
                : (widget.roundedCorner
                      ? c.border
                      : c.accent.withValues(alpha: 0)),
            width: widget.selected ? 3 : 1,
          ),
        ),
        child: card,
      );
    }

    final animation = _coverRoute?.animation ?? kAlwaysDismissedAnimation;
    return SizedBox(
      width: width,
      height: height,
      child: AnimatedBuilder(
        animation: animation,
        builder: (_, child) => ComicCoverFlight.source(_flight, child!),
        child: card,
      ),
    );
  }
}
