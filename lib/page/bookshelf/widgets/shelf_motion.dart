part of 'folder_shelf_page.dart';

/// 只登记懒加载列表中挂载的卡片，拖选和转场共用实际布局坐标。
class _ShelfCell extends StatefulWidget {
  const _ShelfCell({
    super.key,
    required this.index,
    required this.id,
    required this.builder,
  });
  final int index;
  final _ShelfId id;
  final Widget Function(Key coverKey) builder;

  @override
  State<_ShelfCell> createState() => _ShelfCellState();
}

class _ShelfCellState extends State<_ShelfCell> {
  final coverKey = GlobalKey();
  late final _FolderShelfPageContentState page;

  @override
  void initState() {
    super.initState();
    page = context.findAncestorStateOfType<_FolderShelfPageContentState>()!;
    page._cells.add(this);
  }

  @override
  void dispose() {
    page._cells.remove(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final motion = page._motion;
    return ListenableBuilder(
      listenable: motion,
      child: ShelfDragItem(
        index: widget.index,
        child: ValueListenableBuilder<String?>(
          valueListenable: page._menuComic,
          child: widget.builder(coverKey),
          builder: (_, key, child) => DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: BoxDecoration(
              color: !widget.id.folder && key == widget.id.key
                  ? Colors.black.withValues(alpha: .28)
                  : null,
              borderRadius: BorderRadius.circular(kComicCardBorderRadius),
            ),
            child: child,
          ),
        ),
      ),
      builder: (_, child) {
        final inserting =
            motion.ready && !motion.origins.containsKey(widget.id);
        return _Reflow(
          origin: motion.ready
              ? motion.origins[widget.id] ?? motion.expandFrom
              : null,
          animation: motion.reflow,
          child: FadeTransition(
            opacity: inserting ? motion.reflow : kAlwaysCompleteAnimation,
            child: ScaleTransition(
              scale: inserting ? motion.appear : kAlwaysCompleteAnimation,
              child: child,
            ),
          ),
        );
      },
    );
  }
}

/// 直接在绘制时计算新旧位置的差，避免刷新后的第一帧先跳到终点。
class _Reflow extends SingleChildRenderObjectWidget {
  const _Reflow({
    required this.origin,
    required this.animation,
    required super.child,
  });
  final Offset? origin;
  final Animation<double> animation;

  @override
  _RenderReflow createRenderObject(BuildContext context) =>
      _RenderReflow(animation)..origin = origin;

  @override
  void updateRenderObject(BuildContext context, _RenderReflow renderObject) {
    renderObject.origin = origin;
  }
}

class _RenderReflow extends RenderProxyBox {
  _RenderReflow(this.animation);
  final Animation<double> animation;
  Offset? _origin;
  Offset? _delta;

  set origin(Offset? value) {
    if (_origin == value) return;
    if (attached && _origin != null) animation.removeListener(markNeedsPaint);
    _origin = value;
    _delta = null;
    if (attached && value != null) animation.addListener(markNeedsPaint);
    markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    if (_origin != null) animation.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    if (_origin != null) animation.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  void performLayout() {
    super.performLayout();
    _delta = null;
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final start = _origin;
    if (start != null && animation.value < 1) {
      final delta = _delta ??= start - localToGlobal(Offset.zero);
      if (delta.distanceSquared > 1) {
        final t = Curves.easeOutCubic.transform(animation.value);
        offset += delta * (1 - t);
        // 沿位移方向轻压，首尾保持原尺寸。只变换绘制，不重新布局封面。
        final squeeze = .05 * 4 * t * (1 - t);
        final horizontal = delta.dx.abs() > delta.dy.abs();
        final sx = horizontal ? 1 - squeeze : 1.0;
        final sy = horizontal ? 1.0 : 1 - squeeze;
        context.pushTransform(
          needsCompositing,
          offset + Offset(size.width * (1 - sx), size.height * (1 - sy)) * .5,
          Matrix4.diagonal3Values(sx, sy, 1),
          super.paint,
        );
        return;
      }
    }
    super.paint(context, offset);
  }
}

typedef _FlightSource = ({Rect rect, Widget preview});

class _ShelfMotion extends ChangeNotifier {
  _ShelfMotion(this.page) : controller = AnimationController(vsync: page);
  final _FolderShelfPageContentState page;
  final AnimationController controller;
  // 补位和飞行共享时间轴。目标随补位移动，封面始终落入实际位置。
  final _interval = CurveTween(curve: Curves.linear);
  late final reflow = controller.drive(_interval);
  late final appear = reflow.drive(Tween<double>(begin: .82, end: 1));
  static const flightDuration = 245;
  int get flightMs => flightDuration + stagger;
  Rect? viewport;
  final images = <PictureInfo, ImageProvider>{};
  final origins = <_ShelfId, Offset>{};
  List<_FlightSource> sources = const [];
  bool keepCover = false;
  Offset? expandFrom;
  Rect? target;
  Rect? label;
  _ShelfId? destination;
  Offset travel = Offset.zero;
  bool busy = false;
  bool ready = false;
  int get stagger => min(90, max(0, sources.length - 1) * 10);

  Offset get shift =>
      travel * Curves.easeOutCubic.transform(reflow.value) - viewport!.topLeft;

  void _setTarget(Rect card, Rect cover) {
    target = cover;
    // 名称位于封面下方（网格）或右边（详细行）。
    label = cover.width < card.width * .6
        ? Rect.fromLTRB(cover.right, card.top, card.right, card.bottom)
        : Rect.fromLTRB(card.left, cover.bottom, card.right, card.bottom);
  }

  void _measureDestination() {
    for (final cell in page._cells) {
      if (cell.widget.id != destination || !cell.mounted) continue;
      final card = ComicCoverFlight.bounds(cell.context);
      final cover = ComicCoverFlight.bounds(cell.coverKey.currentContext);
      if (card == null || cover == null) continue;
      final origin = origins[destination] ?? card.topLeft;
      travel = card.topLeft - origin;
      _setTarget(card.shift(-travel), cover.shift(-travel));
      break;
    }
  }

  /// 不传事件时只为已提交的列表变化补位，不再写库或刷新。
  Future<void> run([FolderShelfEvent? event]) async {
    if (busy || !page.mounted) return;
    final bloc = page.context.read<FolderShelfBloc>();
    final state = bloc.state;
    final move = event is FolderShelfMoveSelected ? event : null;
    final dissolve = event is FolderShelfDissolveFolders ? event : null;
    final create = event is FolderShelfCreateFolder;
    final name = event is FolderShelfCreateFolder
        ? event.name
        : move?.createFolderName;
    final folders =
        dissolve?.paths ?? move?.sourceFolderPaths ?? state.selectedFolderPaths;
    final comics = move?.sourceComicKeys ?? state.selectedComicKeys;
    final targets = event is FolderShelfCopySelected
        ? event.targetPaths
        : move?.targetPaths;
    final view = ComicCoverFlight.bounds(page._viewport.currentContext);
    final animate = !MediaQuery.disableAnimationsOf(page.context);
    if (event == null && (!animate || view == null)) return;
    busy = true;
    notifyListeners();
    try {
      final previous = <_ShelfId, Offset>{};
      final visible = <_ShelfId, _FlightSource>{};
      Offset? expand;
      if (animate && view != null) {
        viewport = view;
        final cells = page._cells.toList()
          ..sort((a, b) => a.widget.index.compareTo(b.widget.index));
        for (final cell in cells) {
          final id = cell.widget.id;
          final card = ComicCoverFlight.bounds(cell.context);
          if (card == null) continue;
          previous[id] = card.topLeft;
          if (!view.overlaps(card)) continue;
          final folderCover = id.folder
              ? ComicCoverFlight.bounds(cell.coverKey.currentContext)
              : null;
          if (targets?.contains(id.key) == true &&
              folderCover != null &&
              target == null) {
            destination = id;
            _setTarget(card, folderCover);
          }
          final snapshot = CoverWidget.snapshot(cell.context);
          if (snapshot != null && snapshot.image != null) {
            images[snapshot.picture] = snapshot.image!;
          }
          if (event == null ||
              !(id.folder ? folders : comics).contains(id.key)) {
            continue;
          }
          if (dissolve != null) {
            if (id.folder) expand ??= card.topLeft;
            continue;
          }
          final rect = folderCover ?? snapshot?.bounds;
          if (rect == null || !rect.overlaps(view)) continue;
          if (name != null) target ??= rect;
          visible[id] = (
            rect: rect.shift(-view.topLeft),
            preview: snapshot == null
                ? ColoredBox(
                    color: page.context.calm.surface2,
                    child: const Icon(Icons.folder_rounded),
                  )
                : ComicCoverPreview(image: snapshot.image),
          );
        }
      }
      // 按实际写入顺序从底向上排，屏外项目不占动画时长。
      final layers = <_FlightSource>[
        for (final path in folders) ?visible[(folder: true, key: path)],
        for (final key in comics) ?visible[(folder: false, key: key)],
      ];
      sources = layers;
      final hasFlight = sources.isNotEmpty;
      final startMs = hasFlight ? 52 : 0;
      final totalMs = hasFlight ? flightMs : 175;
      _interval.curve = Interval(startMs / totalMs, (startMs + 175) / totalMs);
      controller.duration = Duration(milliseconds: totalMs);
      controller.value = 0;
      if (animate) {
        origins.addAll(previous);
        expandFrom = expand;
        if (name != null) {
          final id = (folder: true, key: '${state.currentPath}/$name');
          destination = id;
          if (target != null) origins[id] = target!.topLeft;
        }
      }

      if (event != null) {
        // 先订阅再派发。让数据库提交和目标目录布局完成后再启动飞行。
        var loading = false;
        final completed = bloc.stream.firstWhere((next) {
          loading |= next.isLoading;
          if (next.error != null || next.currentPath != state.currentPath) {
            return true;
          }
          if (dissolve != null) return loading && !next.isLoading;
          if (create) return next.folders.any((folder) => folder.name == name);
          return !next.selectionMode;
        }, orElse: () => state);
        bloc.add(event);
        final next = await completed;
        if (!page.mounted ||
            !animate ||
            next.error != null ||
            next.currentPath != state.currentPath) {
          return;
        }
        // 以提交后的封面为准。固定封面或屏外封面留在原卡片上，
        // 其余情况在首帧前一次确定所有层级，飞行途中不再重排。
        final cover = next.folderCovers[destination?.key];
        if (cover != null && hasFlight) {
          final key = comicFavoriteKey(cover.from, cover.id);
          final top = visible[(folder: false, key: key)];
          keepCover = top == null;
          if (top != null && layers.last != top) {
            layers
              ..remove(top)
              ..add(top);
          }
        }
      }
      ready = true;
      notifyListeners();
      await WidgetsBinding.instance.endOfFrame;
      if (!page.mounted) return;
      _measureDestination();
      await controller.forward().orCancel;
    } on TickerCanceled {
      // 页面离开。
    } finally {
      busy = false;
      ready = false;
      sources = const [];
      keepCover = false;
      images.clear();
      origins.clear();
      expandFrom = null;
      destination = null;
      travel = Offset.zero;
      viewport = target = label = null;
      if (page.mounted) notifyListeners();
    }
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }
}

class _ShelfFlights extends StatelessWidget {
  const _ShelfFlights({required this.motion});
  final _ShelfMotion motion;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: motion,
    builder: (context, _) {
      if (!motion.ready || motion.sources.isEmpty) {
        return const SizedBox.shrink();
      }
      final size = motion.viewport!.size;
      final visible = Rect.fromLTWH(
        0,
        0,
        size.width,
        size.height - MobileNavScope.maybeInsetOf(context),
      );
      final flights = _FlightLayout(motion);
      return ClipPath(
        clipper: _KeepLabel(motion),
        // 只缓存封面本身，裁切与位移在同一轮绘制中完成。
        child: Flow.unwrapped(
          delegate: flights,
          children: [
            for (var i = 0; i < flights.sources.length; i++)
              ClipRRect(
                clipper: _FlightCrop(flights, i, visible),
                child: RepaintBoundary(child: flights.sources[i].preview),
              ),
          ],
        ),
      );
    },
  );
}

/// 封面按起点尺寸布局一次，逐帧只做绘制变换。Flow 按固定的子节点顺序绘制。
class _FlightLayout extends FlowDelegate {
  _FlightLayout(this.motion)
    : sources = motion.sources,
      bounds = Offset.zero & motion.viewport!.size,
      super(repaint: motion.controller);

  final _ShelfMotion motion;
  final List<_FlightSource> sources;
  final Rect bounds;
  late final frames = [
    for (final source in sources) (rect: source.rect, scale: 1.0),
  ];
  static const _curve = Cubic(.16, .85, .2, 1);

  @override
  BoxConstraints getConstraintsForChild(int i, BoxConstraints constraints) =>
      BoxConstraints.tight(sources[i].rect.size);

  @override
  void paintChildren(FlowPaintingContext context) {
    final elapsed = motion.controller.value * motion.flightMs;
    final target = motion.target?.shift(motion.shift);
    final destination =
        target ??
        Rect.fromCenter(center: bounds.topCenter, width: 32, height: 42);
    final step = motion.stagger / max(1, sources.length - 1);
    for (var i = 0; i < sources.length; i++) {
      final t = ((elapsed - step * i) / _ShelfMotion.flightDuration)
          .clamp(0.0, 1.0)
          .toDouble();
      // 底层全部隐去后，顶层才与真实文件夹封面交接。
      final fade = i == sources.length - 1
          ? const Interval(.84, 1)
          : const Interval(.56, .84);
      final opacity = target == null ? 1 - t : 1 - fade.transform(t);
      if (opacity == 0) continue;
      final start = sources[i].rect;
      final rect = Rect.lerp(start, destination, _curve.transform(t))!;
      final scale = max(rect.width / start.width, rect.height / start.height);
      final offset = rect.center - start.size.center(Offset.zero) * scale;
      frames[i] = (rect: rect, scale: scale);
      context.paintChild(
        i,
        transform: Matrix4.identity()
          ..translateByDouble(offset.dx, offset.dy, 0, 1)
          ..scaleByDouble(scale, scale, 1, 1),
        opacity: opacity,
      );
    }
  }

  @override
  bool shouldRelayout(_FlightLayout oldDelegate) =>
      sources != oldDelegate.sources;

  @override
  bool shouldRepaint(_FlightLayout oldDelegate) => true;
}

/// 封面和目标比例不同时等比裁切，保留来自详情页的遮挡边界。
class _FlightCrop extends CustomClipper<RRect> {
  _FlightCrop(this.layout, this.index, this.visible)
    : super(reclip: layout.motion.controller);

  final _FlightLayout layout;
  final int index;
  final Rect visible;

  @override
  RRect getClip(Size size) {
    final start = layout.sources[index].rect;
    final frame = layout.frames[index];
    final rect = frame.rect;
    final clip = CoverFlightClip.at(visible, start, rect, layout.bounds);
    final area = clip == null ? rect : rect.intersect(clip.bounds);
    final crop = Rect.fromCenter(
      center:
          size.center(Offset.zero) + (area.center - rect.center) / frame.scale,
      width: max(0, area.width) / frame.scale,
      height: max(0, area.height) / frame.scale,
    );
    return RRect.fromRectAndRadius(crop, Radius.circular(7 / frame.scale));
  }

  @override
  bool shouldReclip(_FlightCrop oldClipper) => true;
}

class _KeepLabel extends CustomClipper<Path> {
  _KeepLabel(this.motion) : super(reclip: motion.controller);
  final _ShelfMotion motion;

  @override
  Path getClip(Size size) {
    final bounds = Offset.zero & size;
    final path = Path()..addRect(bounds);
    final label = motion.label;
    if (label == null) return path;
    final protected = motion.keepCover
        ? label.expandToInclude(motion.target!)
        : label;
    final cutout = protected.shift(motion.shift).intersect(bounds);
    if (!cutout.isEmpty) {
      path
        ..fillType = PathFillType.evenOdd
        ..addRect(cutout);
    }
    return path;
  }

  @override
  bool shouldReclip(_KeepLabel oldClipper) => true;
}
