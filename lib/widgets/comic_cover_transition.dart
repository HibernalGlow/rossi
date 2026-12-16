import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/animation.dart' show Cubic;
import 'package:flutter/rendering.dart'
    show
        ContainerLayer,
        PaintingContext,
        RenderAbstractViewport,
        RenderProxyBox;
import 'package:material_ui/material_ui.dart' hide Cubic;
import 'package:zephyr/config/global/global_setting.dart';
import 'package:venire_design_system/venire_design_system.dart' hide Cubic;

typedef CoverScrollAnchor =
    ({Rect bounds, Rect? viewport, double? listTop}) Function();

/// 转场绑定点中的卡片。即使多处展示同一本漫画，返回也有独立的目标位置。
class ComicCoverFlight {
  ComicCoverFlight({
    this.title = '',
    this.image,
    this.pendingImage,
    this.start,
    this.sourceRoute,
    this.sourceBounds,
    this.radius = 0,
    this.sourceAnchor,
    this.sourceShadows,
    this.foreground,
    this.onDepart,
    this.onReturnInvalidated,
  });

  final String title;
  final ImageProvider? image;
  final Future<ImageProvider?>? pendingImage;
  final Rect? start;

  /// 卡片所在的列表路由。标签页有独立的 Navigator，详情可能由外层打开。
  final ModalRoute<dynamic>? sourceRoute;
  ModalRoute<dynamic>? _tabHost;
  final Rect? Function()? sourceBounds;
  final CoverScrollAnchor? sourceAnchor;
  final List<BoxShadow>? sourceShadows;
  final Widget? foreground;
  final ValueChanged<ModalRoute<dynamic>>? onDepart;

  /// 返程被吊销时回调源卡片，让它立刻恢复显示，别在普通退场动画里留空洞。
  final VoidCallback? onReturnInvalidated;
  ModalRoute<dynamic>? _route;
  bool _returnInvalidated = false;

  bool get canFly => start != null;

  /// 已绑定的详情路由；尚未进入转场时为 null。
  ModalRoute<dynamic>? get detailRoute => _route;

  /// 返程飞行已被吊销。单向状态，一旦置位不再恢复。
  bool get returnInvalidated => _returnInvalidated;

  bool _isSource(Route<dynamic>? route) =>
      route != null &&
      (identical(route, sourceRoute) || identical(route, _tabHost));

  bool _canReturnTo(Route<dynamic>? previous) {
    final source = sourceRoute;
    if (previous == null || source == null || !source.isActive) {
      return false;
    }
    if (identical(previous, source)) {
      final navigator = _route?.navigator;
      return navigator == null || source.navigator == navigator;
    }
    // 只允许回到打开详情时的同一个宿主页和仍可见的原标签页。
    final tab = source.navigator;
    return identical(previous, _tabHost) &&
        previous.isActive &&
        source.isCurrent &&
        tab != null &&
        tab.mounted &&
        tab.context.findAncestorWidgetOfExactType<Offstage>()?.offstage != true;
  }

  /// 深层跳转、跨层退栈或来源列表消失时吊销返程飞行：此后封面的反向动画
  /// 只是普通页面退场，既不再飞回原地，也不再隐藏源卡片。
  void invalidateReturn() {
    if (_returnInvalidated) return;
    _returnInvalidated = true;
    if (_route case final route?) {
      ComicCoverFlightObserver.unregister(route, this);
    }
    onReturnInvalidated?.call();
  }

  Widget get preview =>
      ComicCoverPreview(image: image, pendingImage: pendingImage);

  CurvedAnimation? _movement;
  static const _curve = Cubic(0.24, 0.16, 0.28, 1.0);
  static final _reverseCurve = _curve.flipped;

  // iOS 侧滑直接写控制器的值，拖动和取消时状态都可能是 forward。
  // 整段手势沿同一条返程曲线往返，浮层、原卡片和详情图共用同一判断。
  bool get _dragging => _route?.navigator?.userGestureInProgress ?? false;
  bool get _returning =>
      _dragging || _route?.animation?.status == AnimationStatus.reverse;
  double get _progress => _dragging
      ? _reverseCurve.transform(_route!.animation!.value)
      : _movement!.value;

  void _attach(PageRoute<dynamic> route, Animation<double> animation) {
    if (_route == route) return;
    if (_route case final previous?) {
      ComicCoverFlightObserver.unregister(previous, this);
    }
    _route = route;
    final tab = sourceRoute?.navigator;
    _tabHost = tab != null && tab.mounted && tab != route.navigator
        ? ModalRoute.of(tab.context)
        : null;
    final movement = CurvedAnimation(
      parent: animation,
      curve: _curve,
      reverseCurve: _reverseCurve,
    );
    _movement = movement;
    route.completed.then((_) {
      movement.dispose();
      ComicCoverFlightObserver.unregister(route, this);
    });
    ComicCoverFlightObserver.register(route, this);
    onDepart?.call(route);
  }

  // 飞行前段仍由原卡片绘制，遵循列表原本的绘制顺序、裁剪、渐变和模糊。
  // 两层共用同一帧的全局矩形。上层完全接手前保持底图实心，避免交叉淡化透底。
  static const _lift = Interval(.125, .36, curve: Curves.easeInOut);
  Rect? _sourceFrame;
  Rect? _sourceClip;
  bool _followingScroll = false;
  bool _sourcePainted = false;

  // 路由退场时列表可能已经有尺寸，但还没恢复绘制。先让底图在浮层下
  // 画一帧，确认它接得住再交接。跳帧或列表尚未绘制时保留完整的飞行封面。
  double _placeSource(Rect? frame, bool returning) {
    final ready = _sourcePainted;
    _sourcePainted = false;
    final opacity = frame == null ? 1.0 : _liftOpacity;
    _sourceFrame = opacity < 1 ? frame : null;
    return returning && !ready ? 1.0 : opacity;
  }

  // 返程位移前快后慢。只按位移交接会在详情页仍遮住列表时就淡出浮层。
  // 用路由时间限制交接进度，保持原来的运动轨迹，正反向共用同一可见性判断。
  double get _liftOpacity {
    final t = _route!.animation!.value;
    return _lift.transform(math.max(_progress, t * t));
  }

  static Widget source(ComicCoverFlight? flight, Widget child) {
    final active =
        flight != null &&
            !flight.returnInvalidated &&
            flight._route?.animation?.isDismissed == false
        ? flight
        : null;
    // Navigator 预布局详情时会临时把路由动画设为已完成，此帧详情仍不可见。
    final lifted =
        active != null && !active._route!.offstage && active._liftOpacity == 1;
    return _SourceMotion(
      flight: flight,
      child: Opacity(opacity: lifted ? 0 : 1, child: child),
    );
  }

  final double radius;
  final _pageKey = GlobalKey();
  final _targetKey = GlobalKey();
  WeakReference<RenderAbstractViewport>? _detailBody;

  static Rect? bounds(BuildContext? context, {RenderObject? ancestor}) {
    if (context == null || !context.mounted) return null;
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return null;
    final rect = MatrixUtils.transformRect(
      box.getTransformTo(ancestor),
      Offset.zero & box.size,
    );
    return rect.isFinite && !rect.isEmpty ? rect : null;
  }

  // Sliver 布局前读到的卡片位置可能落后一帧。记录每层滚动容器的初始位置，
  // 内层视口跟随外层滚动，但其自身滚动只移动内容。
  static CoverScrollAnchor scrollAnchor(
    BuildContext context,
    Rect rect, {
    bool trackViewport = false,
  }) {
    final positions = <(WeakReference<ScrollPosition>, double, Rect?)>[];
    Rect? view;
    context.visitAncestorElements((element) {
      if (trackViewport && element is RenderObjectElement) {
        final node = element.renderObject;
        if (node is RenderAbstractViewport) {
          view = MatrixUtils.transformRect(
            node.getTransformTo(null),
            node.paintBounds,
          );
        }
      }
      if (element is StatefulElement && element.state is ScrollableState) {
        final position = (element.state as ScrollableState).position;
        if (position.hasPixels) {
          positions.add((WeakReference(position), position.pixels, view));
        }
        view = null;
      }
      return true;
    });
    return () {
      var offset = Offset.zero;
      Rect? viewport;
      double? listTop;
      for (final (ref, initial, view) in positions.reversed) {
        if (view != null) {
          final current = view.shift(offset);
          viewport = viewport?.intersect(current) ?? current;
        }
        final position = ref.target;
        if (position == null || !position.hasPixels) continue;
        if (view != null &&
            axisDirectionToAxis(position.axisDirection) == Axis.vertical) {
          listTop ??= view.top + offset.dy;
        }
        final delta = initial - position.pixels;
        offset += switch (position.axisDirection) {
          AxisDirection.down => Offset(0, delta),
          AxisDirection.up => Offset(0, -delta),
          AxisDirection.right => Offset(delta, 0),
          AxisDirection.left => Offset(-delta, 0),
        };
      }
      return (bounds: rect.shift(offset), viewport: viewport, listTop: listTop);
    };
  }

  CoverScrollAnchor? _targetAnchor;

  void _rememberTarget() {
    final element = _targetKey.currentContext;
    final page = _pageKey.currentContext?.findRenderObject();
    if (element == null || page == null) return;
    final rect = bounds(element, ancestor: page);
    if (rect != null) _targetAnchor = scrollAnchor(element, rect);
    final viewport = RenderAbstractViewport.maybeOf(element.findRenderObject());
    if (viewport != null) _detailBody = WeakReference(viewport);
  }

  Widget destination(BuildContext context, Widget child) {
    final animation = ModalRoute.of(context)?.animation;
    if (animation == null || !canFly) return child;
    WidgetsBinding.instance.addPostFrameCallback((_) => _rememberTarget());
    return KeyedSubtree(
      key: _targetKey,
      child: AnimatedBuilder(
        animation: animation,
        child: child,
        builder: (_, child) => Opacity(
          opacity:
              animation.isCompleted ||
                  MediaQuery.disableAnimationsOf(context) ||
                  eInkInstantRoutes ||
                  (_returning &&
                      (returnInvalidated || sourceBounds?.call() == null))
              ? 1
              : 0,
          child: child,
        ),
      ),
    );
  }
}

/// 列表内容绘制结束后再画移动中的封面。工具栏、浮动按钮和底栏仍在它上面。
/// 空闲时只透传子树，不增加离屏缓冲，也不改变滚动、布局或点击范围。
class ComicCoverSurface extends SingleChildRenderObjectWidget {
  const ComicCoverSurface({super.key, required super.child});

  @override
  RenderProxyBox createRenderObject(BuildContext context) =>
      _RenderCoverSurface();
}

class _RenderCoverSurface extends RenderProxyBox {
  _RenderSourceMotion? deferred;

  @override
  void paint(PaintingContext context, Offset offset) {
    super.paint(context, offset);
    final source = deferred;
    deferred = null;
    if (source == null || !source.attached || source.surface != this) return;
    source.paintAboveList(context, offset, this);
  }
}

/// 保持卡片子树不变，避免落地时重建图片、边框和角标。
class _SourceMotion extends SingleChildRenderObjectWidget {
  const _SourceMotion({required this.flight, required super.child});

  final ComicCoverFlight? flight;

  @override
  _RenderSourceMotion createRenderObject(BuildContext context) =>
      _RenderSourceMotion(flight);

  @override
  void updateRenderObject(BuildContext context, _RenderSourceMotion object) {
    object.updateFlight(
      flight,
      flight == null
          ? null
          : context.findAncestorRenderObjectOfType<_RenderCoverSurface>(),
    );
  }
}

// material_ui 的淡入转场会缓存来源页首帧，此时封面可能正被隐藏。
// 仅在有飞行卡片时让 SnapshotMode.permissive 回退到实时绘制。
class _LiveCoverLayer extends ContainerLayer {
  @override
  bool supportsRasterization() => false;
}

class _RenderSourceMotion extends RenderProxyBox {
  _RenderSourceMotion(this._flight);

  ComicCoverFlight? _flight;
  Matrix4? _transform;
  _RenderCoverSurface? surface;

  @override
  bool get alwaysNeedsCompositing => _flight != null;

  void updateFlight(ComicCoverFlight? flight, _RenderCoverSurface? host) {
    if (flight == null && _flight == null) return;
    // 卡片通常在独立的 RepaintBoundary 内，列表也需要在同一帧重绘。
    if (surface != host) surface?.markNeedsPaint();
    surface = host;
    host?.markNeedsPaint();
    final wasLive = alwaysNeedsCompositing;
    _flight = flight;
    if (wasLive != alwaysNeedsCompositing) markNeedsCompositingBitsUpdate();
    // AnimatedBuilder 每帧更新，浮层在同一帧稍后才写入最新矩形。
    markNeedsPaint();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    _transform = null;
    if (_flight == null) {
      layer = null;
      super.paint(context, offset);
      return;
    }
    layer ??= _LiveCoverLayer();
    context.pushLayer(layer!, _paintFrame, offset);
  }

  void _paintFrame(PaintingContext context, Offset offset) {
    final frame = _flight?._sourceFrame;
    if (frame == null) {
      super.paint(context, offset);
      return;
    }
    final box = MatrixUtils.transformRect(
      getTransformTo(null),
      Offset.zero & size,
    );
    if (box.isEmpty || !box.isFinite) {
      super.paint(context, offset);
      return;
    }
    final transform = Matrix4.identity()
      ..translateByDouble(
        (frame.left - box.left) * size.width / box.width,
        (frame.top - box.top) * size.height / box.height,
        0,
        1,
      )
      ..scaleByDouble(frame.width / box.width, frame.height / box.height, 1, 1);
    _transform = transform;
    if (surface case final host?) {
      host.deferred = this;
      return;
    }
    context.pushTransform(needsCompositing, offset, transform, super.paint);
    _flight!._sourcePainted = true;
  }

  // 每帧只画一次原来的图片和角标。坐标包含嵌套滚动、页面平移及缩放。
  void paintAboveList(
    PaintingContext context,
    Offset offset,
    _RenderCoverSurface host,
  ) {
    final flight = _flight;
    final motion = _transform;
    if (flight == null || motion == null || flight._sourceFrame == null) return;
    final transform = getTransformTo(host)..multiply(motion);
    void draw(PaintingContext context, Offset offset) {
      context.pushTransform(true, offset, transform, super.paint);
    }

    final clip = flight._sourceClip;
    if (clip == null) {
      draw(context, offset);
    } else {
      final local = MatrixUtils.transformRect(
        Matrix4.inverted(host.getTransformTo(null)),
        clip,
      );
      context.pushClipRect(true, offset, local, draw);
    }
    flight._sourcePainted = true;
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    super.applyPaintTransform(child, transform);
    if (_transform case final motion?) transform.multiply(motion);
  }
}

/// 统一追踪仍在等待返程的封面转场。
///
/// 返程飞行只对「来源列表仍然存活且紧贴在详情页正下方」这一种情况成立：
/// 详情页之上压入其他业务页面、来源页被移除或替换、跨层退栈都会让原位置失效，
/// 此时必须吊销返程，否则封面会飞向早已不在栈里的坐标。
class ComicCoverFlightObserver extends NavigatorObserver {
  // 同步 popUntil 会在一次调用里连续弹出多层，不能让中间页补播返程。
  Route<dynamic>? _justExposed;

  /// 详情页之上允许压入的路由。「点开封面看一眼大图再关掉」不算离开列表。
  static const passthroughRoutes = {'FullRouteImageRoute'};

  /// 活跃转场登记表：详情路由 → 转场。
  ///
  /// 不依赖具体实例，宿主没注册观测器时只是没人来吊销，转场退回按坐标
  /// 推演的行为，不会抛错。
  static final _flights = <ModalRoute<dynamic>, ComicCoverFlight>{};

  /// 由 [ComicCoverFlight] 在绑定详情路由时登记。
  static void register(ModalRoute<dynamic> route, ComicCoverFlight flight) {
    if (flight.returnInvalidated) return;
    _flights[route] = flight;
  }

  /// 转场结束或被吊销后清理登记。
  static void unregister(ModalRoute<dynamic> route, ComicCoverFlight flight) {
    if (identical(_flights[route], flight)) _flights.remove(route);
  }

  /// 遍历时取快照：吊销会立即从登记表里移除条目。
  static Iterable<MapEntry<ModalRoute<dynamic>, ComicCoverFlight>>
  get _snapshot => _flights.entries.toList(growable: false);

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    // Dialog / BottomSheet / 菜单都是 PopupRoute，不属于离开详情页。
    if (route is! PageRoute<dynamic>) return;
    if (passthroughRoutes.contains(route.settings.name)) return;
    final parent = _flights[previousRoute];
    if (parent == null) return;
    // 从详情页点推荐进入下一本时，每一层仍有自己的来源卡片。
    final name = route.settings.name;
    if (name != null && name == previousRoute?.settings.name) return;
    parent.invalidateReturn();
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (identical(route, _justExposed)) _flights[route]?.invalidateReturn();
    _justExposed = null;
    if (_flights.containsKey(previousRoute)) {
      _justExposed = previousRoute;
      scheduleMicrotask(() => _justExposed = null);
    }
    for (final MapEntry(key: detail, value: flight) in _snapshot) {
      if (flight._isSource(route)) {
        // 来源列表自己也在退栈（popUntil 会一次摘掉多层），返程无处可落。
        flight.invalidateReturn();
        continue;
      }
      if (identical(route, detail) && !flight._canReturnTo(previousRoute)) {
        flight.invalidateReturn();
      }
    }
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    for (final MapEntry(key: detail, value: flight) in _snapshot) {
      if (identical(route, detail) || flight._isSource(route)) {
        flight.invalidateReturn();
      }
    }
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    if (oldRoute == null) return;
    for (final MapEntry(key: detail, value: flight) in _snapshot) {
      if (identical(oldRoute, detail) || flight._isSource(oldRoute)) {
        flight.invalidateReturn();
      }
    }
  }
}

/// 从列表卡片的实际投影过渡到详情封面的投影。
BoxDecoration comicCoverFrame(
  BuildContext context, {
  double radius = 16,
  double progress = 1,
  List<BoxShadow>? sourceShadows,
}) => BoxDecoration(
  borderRadius: BorderRadius.circular(radius),
  boxShadow: BoxShadow.lerpList(sourceShadows, context.calm.shadowMd, progress),
);

/// 卡片、飞行途中和详情预览共用同一占位。下载和解码均不阻塞导航。
class ComicCoverPreview extends StatelessWidget {
  const ComicCoverPreview({super.key, this.image, this.pendingImage});

  final ImageProvider? image;
  final Future<ImageProvider?>? pendingImage;

  @override
  Widget build(BuildContext context) {
    final c = context.calm;
    final placeholder = ColoredBox(
      color: c.surface2,
      child: Center(
        child: Icon(
          Icons.auto_stories_outlined,
          color: c.text3.withValues(alpha: 0.55),
          size: context.calmMetrics.isMobile ? 28 : 24,
        ),
      ),
    );
    Widget show(ImageProvider? provider) => provider == null
        ? placeholder
        : Image(
            image: provider,
            fit: BoxFit.cover,
            frameBuilder: (_, child, frame, synchronous) =>
                synchronous || frame != null ? child : placeholder,
            errorBuilder: (_, _, _) => placeholder,
          );
    if (image != null || pendingImage == null) return show(image);
    return FutureBuilder<ImageProvider?>(
      future: pendingImage,
      builder: (_, snapshot) => show(snapshot.data),
    );
  }
}

/// 仅在详情路由自身进出时绘制封面，阅读器等后续页面仍走平台转场。
class ComicCoverTransition extends StatefulWidget {
  const ComicCoverTransition({
    super.key,
    required this.flight,
    required this.child,
  });

  final ComicCoverFlight? flight;
  final Widget child;

  @override
  State<ComicCoverTransition> createState() => _ComicCoverTransitionState();
}

class _ComicCoverTransitionState extends State<ComicCoverTransition> {
  final _overlay = OverlayPortalController()..show();

  @override
  Widget build(BuildContext context) {
    final flight = widget.flight;
    final route = ModalRoute.of(context);
    if (flight == null ||
        !flight.canFly ||
        route is! PageRoute ||
        eInkInstantRoutes ||
        MediaQuery.disableAnimationsOf(context)) {
      return widget.child;
    }
    final animation = route.animation!;
    flight._attach(route, animation);
    return OverlayPortal(
      controller: _overlay,
      overlayChildBuilder: (context) => IgnorePointer(
        child: ExcludeSemantics(
          child: AnimatedBuilder(
            animation: animation,
            child: flight.preview,
            builder: (context, thumbnail) {
              if (route.offstage ||
                  animation.isCompleted ||
                  animation.isDismissed) {
                flight._placeSource(null, false);
                return const SizedBox.shrink();
              }
              final returning = flight._returning;
              // 返程已吊销：完全交给普通页面退场动画，不再绘制飞行卡片。
              if (returning && flight.returnInvalidated) {
                return const SizedBox.shrink();
              }
              final source = returning
                  ? flight.sourceBounds?.call()
                  : flight.start;
              if (source == null) return const SizedBox.shrink();
              final page = flight._pageKey.currentContext?.findRenderObject();
              final measured = page == null
                  ? null
                  : ComicCoverFlight.bounds(
                      flight._targetKey.currentContext,
                      ancestor: page,
                    );
              final target = measured ?? flight._targetAnchor?.call().bounds;
              final overlay =
                  Navigator.of(context).overlay?.context.findRenderObject()
                      as RenderBox?;
              final origin = overlay?.localToGlobal(Offset.zero) ?? Offset.zero;
              final anchor = flight.sourceAnchor?.call();
              // 滚回初始偏移的那一帧也要使用当前位置，不能切回旧布局。
              flight._followingScroll =
                  returning &&
                  anchor != null &&
                  (flight._followingScroll || anchor.bounds != flight.start);
              final scrolled = flight._followingScroll;
              final start = (scrolled ? anchor!.bounds : source).shift(-origin);
              final viewport = Offset.zero & MediaQuery.sizeOf(context);
              if (returning && target == null) return const SizedBox.shrink();
              final sourceViewport = anchor?.viewport?.shift(-origin);
              final end = target ?? start;
              // 返程中滑出视口时让封面随列表离开，不能再把它拉回屏幕边缘。
              final first = scrolled
                  ? start
                  : _edgeContact(start, end, sourceViewport ?? viewport);
              final last = _edgeContact(end, start, viewport);
              final progress = flight._progress;
              final rect = Rect.lerp(first, last, progress)!;
              final clip = sourceViewport == null
                  ? null
                  : CoverFlightClip.at(sourceViewport, start, rect, viewport);
              final radius = flight.radius + (16 - flight.radius) * progress;
              // 没有真实来源卡片（手动坐标或列表已回收）时由浮层独立绘制。
              final inPlace =
                  flight.onDepart != null &&
                  !flight.returnInvalidated &&
                  (sourceViewport ?? viewport).overlaps(start);
              final opacity = flight._placeSource(
                inPlace ? rect.shift(origin) : null,
                returning,
              );
              // 横向书单的标题可以跨越，列表内容区上方的固定顶栏不能跨越。
              final top = returning ? anchor?.listTop : null;
              final area = clip?.bounds ?? viewport;
              final listArea = top != null && top - origin.dy > area.top
                  ? Rect.fromLTRB(
                      area.left,
                      top - origin.dy,
                      area.right,
                      area.bottom,
                    )
                  : area;
              flight._sourceClip = listArea == viewport
                  ? null
                  : listArea.shift(origin);
              final flyingCard = Opacity(
                opacity: opacity,
                child: DecoratedBox(
                  decoration: comicCoverFrame(
                    context,
                    radius: radius,
                    progress: progress,
                    sourceShadows: flight.sourceShadows,
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(radius),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        thumbnail!,
                        if (flight.foreground case final foreground?)
                          Opacity(
                            opacity: 1 - progress,
                            child: FittedBox(
                              fit: BoxFit.fill,
                              child: SizedBox.fromSize(
                                size: source.size,
                                child: foreground,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              );
              final layer = Stack(
                children: [Positioned.fromRect(rect: rect, child: flyingCard)],
              );
              if (returning) {
                return ClipPath(
                  clipBehavior: Clip.hardEdge,
                  clipper: _ReturnClip(
                    area,
                    listArea,
                    flight._detailBody?.target,
                    origin,
                  ),
                  child: layer,
                );
              }
              return ClipRect(
                clipBehavior: clip == null ? Clip.none : Clip.hardEdge,
                clipper: clip,
                child: layer,
              );
            },
          ),
        ),
      ),
      child: KeyedSubtree(key: flight._pageKey, child: widget.child),
    );
  }
}

// 截去路径完全不可见的部分。从矩形边缘首次接触视口处起算，
// 横纵方向共用同一进度，斜向进入时不会改变轨迹或宽高变化。
Rect _edgeContact(Rect from, Rect to, Rect view) {
  if (view.overlaps(from)) return from;
  var t = 0.0;
  void enter(double distance, double travel) {
    if (distance > 0 && travel > 0) t = math.max(t, distance / travel);
  }

  enter(view.left - from.right, to.right - from.right);
  enter(from.left - view.right, from.left - to.left);
  enter(view.top - from.bottom, to.bottom - from.bottom);
  enter(from.top - view.bottom, from.top - to.top);
  return Rect.lerp(from, to, t.clamp(0.0, 1.0))!;
}

class CoverFlightClip extends CustomClipper<Rect> {
  const CoverFlightClip(this.bounds);

  final Rect bounds;

  /// 只有首帧被挡的那条边参与交接。移出后解除裁切，返回时按相同边界恢复。
  static CoverFlightClip? at(Rect view, Rect start, Rect card, Rect overlay) {
    final bounds = Rect.fromLTRB(
      start.left < view.left && card.left < view.left
          ? view.left
          : overlay.left,
      start.top < view.top && card.top < view.top ? view.top : overlay.top,
      start.right > view.right && card.right > view.right
          ? view.right
          : overlay.right,
      start.bottom > view.bottom && card.bottom > view.bottom
          ? view.bottom
          : overlay.bottom,
    );
    return bounds == overlay ? null : CoverFlightClip(bounds);
  }

  @override
  Rect getClip(Size size) => bounds;

  @override
  bool shouldReclip(CoverFlightClip oldClipper) => oldClipper.bounds != bounds;
}

// iOS 横滑时两页同时可见。绘制时再取详情滚动区的位置，只在它实际覆盖的
// 那段宽度内使用详情页的顶栏边界，露出的列表仍沿用自己的顶栏高度。
class _ReturnClip extends CustomClipper<Path> {
  const _ReturnClip(this.area, this.listArea, this.detail, this.origin);

  final Rect area;
  final Rect listArea;
  final RenderAbstractViewport? detail;
  final Offset origin;

  @override
  Path getClip(Size size) {
    final path = Path();
    final view = detail;
    if (view == null || !view.attached) return path..addRect(listArea);
    final body = MatrixUtils.transformRect(
      view.getTransformTo(null),
      view.paintBounds,
    ).shift(-origin);
    final left = math.max(area.left, body.left);
    final right = math.min(area.right, body.right);
    if (right <= left || body.top == listArea.top) {
      return path..addRect(listArea);
    }
    void add(double x, double y, double end) {
      if (end > x && area.bottom > y) {
        path.addRect(Rect.fromLTRB(x, y, end, area.bottom));
      }
    }

    add(area.left, listArea.top, left);
    add(left, math.max(area.top, body.top), right);
    add(right, listArea.top, area.right);
    return path;
  }

  @override
  bool shouldReclip(_ReturnClip oldClipper) => true;
}
