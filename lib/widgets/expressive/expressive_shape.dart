import 'dart:math' as math;

import 'package:material_new_shapes/material_new_shapes.dart';
import 'package:material_ui/material_ui.dart'
    hide RoundedPolygon, CornerRounding, MaterialShapes, Morph;
import 'package:zephyr/widgets/motion/motion_level.dart';

/// Material 3 Expressive 形状圆角令牌（结构性容器专用，绝不使用扭曲 Blob）。
abstract final class ExpressiveShapeTokens {
  static const double extraSmall = 6;
  static const double small = 10;
  static const double medium = 16;
  static const double large = 20;
  static const double extraLarge = 24;
  static const double hero = 28;

  static const BorderRadius radiusXs = BorderRadius.all(
    Radius.circular(extraSmall),
  );
  static const BorderRadius radiusSm = BorderRadius.all(Radius.circular(small));
  static const BorderRadius radiusMd = BorderRadius.all(
    Radius.circular(medium),
  );
  static const BorderRadius radiusLg = BorderRadius.all(Radius.circular(large));
  static const BorderRadius radiusXl = BorderRadius.all(
    Radius.circular(extraLarge),
  );
  static const BorderRadius radiusHero = BorderRadius.all(
    Radius.circular(hero),
  );

  /// 分段设置列表项的圆角（参考 Ptilo / Tomato 的 SegmentedListItem）：
  /// 首尾外角 20dp，中间衔接内角 6dp，干净利落且层次明确。
  static BorderRadius segmentedRadius(int index, int count) {
    if (count <= 1) return radiusLg;
    const outer = Radius.circular(large);
    const inner = Radius.circular(extraSmall);
    if (index == 0) {
      return const BorderRadius.only(
        topLeft: outer,
        topRight: outer,
        bottomLeft: inner,
        bottomRight: inner,
      );
    }
    if (index == count - 1) {
      return const BorderRadius.only(
        topLeft: inner,
        topRight: inner,
        bottomLeft: outer,
        bottomRight: outer,
      );
    }
    return radiusXs;
  }
}

/// 完整 35 种 Material 3 Expressive 形状目录。
/// 几何与路径匹配来自 `material_new_shapes` 的 `MaterialShapes` / `Morph`。
enum ExpressiveButtonShape {
  roundedSquare,
  circle,
  slanted,
  arch,
  semiCircle,
  oval,
  pill,
  triangle,
  arrow,
  fan,
  diamond,
  clamShell,
  pentagon,
  gem,
  sunny,
  verySunny,
  cookie4Sided,
  cookie6Sided,
  cookie7Sided,
  cookie9Sided,
  cookie12Sided,
  clover4Leaf,
  clover8Leaf,
  burst,
  softBurst,
  boom,
  softBoom,
  flower,
  puffy,
  puffyDiamond,
  ghostish,
  pixelCircle,
  pixelTriangle,
  bun,
  heart;

  RoundedPolygon get polygon => switch (this) {
    roundedSquare => MaterialShapes.square,
    circle => MaterialShapes.circle,
    slanted => MaterialShapes.slanted,
    arch => MaterialShapes.arch,
    semiCircle => MaterialShapes.semiCircle,
    oval => MaterialShapes.oval,
    pill => MaterialShapes.pill,
    triangle => MaterialShapes.triangle,
    arrow => MaterialShapes.arrow,
    fan => MaterialShapes.fan,
    diamond => MaterialShapes.diamond,
    clamShell => MaterialShapes.clamShell,
    pentagon => MaterialShapes.pentagon,
    gem => MaterialShapes.gem,
    sunny => MaterialShapes.sunny,
    verySunny => MaterialShapes.verySunny,
    cookie4Sided => MaterialShapes.cookie4Sided,
    cookie6Sided => MaterialShapes.cookie6Sided,
    cookie7Sided => MaterialShapes.cookie7Sided,
    cookie9Sided => MaterialShapes.cookie9Sided,
    cookie12Sided => MaterialShapes.cookie12Sided,
    clover4Leaf => MaterialShapes.clover4Leaf,
    clover8Leaf => MaterialShapes.clover8Leaf,
    burst => MaterialShapes.burst,
    softBurst => MaterialShapes.softBurst,
    boom => MaterialShapes.boom,
    softBoom => MaterialShapes.softBoom,
    flower => MaterialShapes.flower,
    puffy => MaterialShapes.puffy,
    puffyDiamond => MaterialShapes.puffyDiamond,
    ghostish => MaterialShapes.ghostish,
    pixelCircle => MaterialShapes.pixelCircle,
    pixelTriangle => MaterialShapes.pixelTriangle,
    bun => MaterialShapes.bun,
    heart => MaterialShapes.heart,
  };

  /// 按压态目标形状（选择拓扑相近、柔和收敛的轮廓，避免尖锐跳变）。
  ExpressiveButtonShape get pressedShape => switch (this) {
    arrow => diamond,
    arch => semiCircle,
    slanted => gem,
    puffy => puffyDiamond,
    fan => triangle,
    cookie4Sided => clover4Leaf,
    cookie6Sided => flower,
    gem => pentagon,
    sunny || verySunny => cookie12Sided,
    flower || clover4Leaf || clover8Leaf => cookie6Sided,
    heart => bun,
    boom || burst => softBurst,
    roundedSquare => roundedSquare,
    circle => roundedSquare,
    semiCircle => arch,
    oval || pill => bun,
    triangle => fan,
    diamond => puffyDiamond,
    clamShell => cookie4Sided,
    pentagon => gem,
    cookie7Sided || cookie9Sided || cookie12Sided => sunny,
    softBurst => cookie9Sided,
    softBoom => cookie12Sided,
    puffyDiamond => puffy,
    ghostish => arch,
    pixelCircle => cookie12Sided,
    pixelTriangle => triangle,
    bun => pill,
  };

  ExpressiveButtonShape get expandedShape => switch (this) {
    arrow || arch || slanted || gem => roundedSquare,
    puffy => cookie6Sided,
    fan => arch,
    cookie4Sided || cookie6Sided => circle,
    sunny || verySunny => flower,
    heart => puffy,
    roundedSquare => roundedSquare,
    circle => puffy,
    semiCircle || oval || pill || bun => roundedSquare,
    triangle || pixelTriangle => gem,
    diamond || puffyDiamond => puffy,
    clamShell || ghostish => arch,
    pentagon => circle,
    cookie7Sided || cookie9Sided || cookie12Sided => verySunny,
    flower || clover4Leaf || clover8Leaf => circle,
    burst || softBurst => softBoom,
    boom || softBoom => cookie12Sided,
    pixelCircle => circle,
  };
}

/// 语义化装饰角色分池（参考 Ptilo `ExpressiveShapeRole`）：
/// 只对视觉焦点（徽章、空状态、Hero 标识、媒体点缀）分配有机多边形；
/// 常规卡片、列表、下拉框、输入框、工具栏一律使用 [ExpressiveShapeTokens] 干净圆角。
enum ExpressiveShapeRole {
  heroDecor(
    defaultShape: ExpressiveButtonShape.cookie12Sided,
    pool: [
      ExpressiveButtonShape.cookie12Sided,
      ExpressiveButtonShape.softBurst,
      ExpressiveButtonShape.sunny,
      ExpressiveButtonShape.flower,
      ExpressiveButtonShape.clover8Leaf,
      ExpressiveButtonShape.puffy,
    ],
  ),
  iconBadge(
    defaultShape: ExpressiveButtonShape.cookie6Sided,
    pool: [
      ExpressiveButtonShape.cookie6Sided,
      ExpressiveButtonShape.cookie4Sided,
      ExpressiveButtonShape.clover4Leaf,
      ExpressiveButtonShape.flower,
      ExpressiveButtonShape.puffy,
      ExpressiveButtonShape.gem,
      ExpressiveButtonShape.softBurst,
      ExpressiveButtonShape.arch,
    ],
  ),
  emptyState(
    defaultShape: ExpressiveButtonShape.ghostish,
    pool: [
      ExpressiveButtonShape.ghostish,
      ExpressiveButtonShape.flower,
      ExpressiveButtonShape.bun,
      ExpressiveButtonShape.puffyDiamond,
      ExpressiveButtonShape.clover4Leaf,
      ExpressiveButtonShape.cookie7Sided,
    ],
  ),
  featureBadge(
    defaultShape: ExpressiveButtonShape.cookie9Sided,
    pool: [
      ExpressiveButtonShape.cookie9Sided,
      ExpressiveButtonShape.cookie6Sided,
      ExpressiveButtonShape.sunny,
      ExpressiveButtonShape.softBurst,
      ExpressiveButtonShape.flower,
      ExpressiveButtonShape.gem,
    ],
  ),
  mediaAccent(
    defaultShape: ExpressiveButtonShape.arch,
    pool: [
      ExpressiveButtonShape.arch,
      ExpressiveButtonShape.gem,
      ExpressiveButtonShape.clover4Leaf,
      ExpressiveButtonShape.cookie4Sided,
      ExpressiveButtonShape.fan,
      ExpressiveButtonShape.clamShell,
    ],
  );

  const ExpressiveShapeRole({required this.defaultShape, required this.pool});

  final ExpressiveButtonShape defaultShape;
  final List<ExpressiveButtonShape> pool;

  static const List<ExpressiveButtonShape> _balancedPool = [
    ExpressiveButtonShape.cookie4Sided,
    ExpressiveButtonShape.cookie6Sided,
    ExpressiveButtonShape.clover4Leaf,
    ExpressiveButtonShape.puffy,
    ExpressiveButtonShape.roundedSquare,
  ];

  /// 根据角色、稳定种子与当前风格档位解析最终形状。
  ExpressiveButtonShape resolve(
    int seed, {
    ExpressiveShapeStyle style = ExpressiveShapeStyle.expressive,
  }) {
    return switch (style) {
      ExpressiveShapeStyle.minimal => ExpressiveButtonShape.roundedSquare,
      ExpressiveShapeStyle.balanced =>
        _balancedPool[seed.abs() % _balancedPool.length],
      ExpressiveShapeStyle.expressive => pool[seed.abs() % pool.length],
    };
  }
}

/// 两条闭合轮廓以曲线特征匹配后连续插值；归一化路径按控件矩形缩放。
///
/// 性能优化：
/// 1. 静态形状（progress == 0 / 1 或 from == to）直接读取预缓存的单位 [Path]，
///    零 `Morph` 构造、零贝塞尔重算；
/// 2. `Morph` 缓存带 64 条 LRU 上限，防止长会话内存持续增长。
class ExpressiveMorphBorder extends OutlinedBorder {
  const ExpressiveMorphBorder({
    required this.from,
    required this.to,
    this.progress = 0,
    this.rotation = 0,
    super.side,
  });

  /// 静态单形状快捷构造（直接走单位路径缓存，无形变开销）。
  const ExpressiveMorphBorder.staticShape(
    ExpressiveButtonShape shape, {
    this.rotation = 0,
    super.side,
  }) : from = shape,
       to = shape,
       progress = 0;

  final ExpressiveButtonShape from;
  final ExpressiveButtonShape to;
  final double progress;
  final double rotation;

  static final Map<ExpressiveButtonShape, Path> _unitPaths = {};
  static final Map<(ExpressiveButtonShape, ExpressiveButtonShape), Morph>
  _morphs = {};
  static const int _maxMorphCacheEntries = 64;

  static Path _unitPathOf(ExpressiveButtonShape shape) =>
      _unitPaths.putIfAbsent(shape, () => shape.polygon.toPath());

  static Morph _morphOf(ExpressiveButtonShape from, ExpressiveButtonShape to) {
    final key = (from, to);
    final existing = _morphs[key];
    if (existing != null) return existing;
    if (_morphs.length >= _maxMorphCacheEntries) {
      _morphs.remove(_morphs.keys.first);
    }
    final created = Morph(from.polygon, to.polygon);
    _morphs[key] = created;
    return created;
  }

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.all(side.width);

  @override
  ExpressiveMorphBorder copyWith({BorderSide? side}) => ExpressiveMorphBorder(
    from: from,
    to: to,
    progress: progress,
    rotation: rotation,
    side: side ?? this.side,
  );

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) {
    final t = progress.clamp(0.0, 1.0);
    Path basePath;
    if (from == to || t <= 0.001) {
      basePath = _unitPathOf(from);
    } else if (t >= 0.999) {
      basePath = _unitPathOf(to);
    } else {
      basePath = _morphOf(from, to).toPath(progress: t);
    }

    final matrix = Matrix4.identity()
      ..translateByDouble(rect.left, rect.top, 0, 1)
      ..scaleByDouble(rect.width, rect.height, 1, 1);
    if (rotation != 0) {
      matrix
        ..translateByDouble(.5, .5, 0, 1)
        ..rotateZ(rotation)
        ..translateByDouble(-.5, -.5, 0, 1);
    }
    return basePath.transform(matrix.storage);
  }

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) =>
      getOuterPath(rect.deflate(side.width), textDirection: textDirection);

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    if (side.style == BorderStyle.solid && side.width > 0) {
      canvas.drawPath(
        getOuterPath(rect.deflate(side.width / 2)),
        side.toPaint(),
      );
    }
  }

  @override
  ShapeBorder scale(double t) => copyWith(side: side.scale(t));

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ExpressiveMorphBorder &&
          other.from == from &&
          other.to == to &&
          other.progress == progress &&
          other.rotation == rotation &&
          other.side == side;

  @override
  int get hashCode => Object.hash(from, to, progress, rotation, side);
}

/// 0 = 静止，1 = 按压，2 = 展开；同一条状态轨迹支持中途反向。
OutlinedBorder expressiveButtonBorder(
  ExpressiveButtonShape shape,
  double phase,
  double size,
) {
  final state = phase.clamp(0.0, 2.0);
  if (shape == ExpressiveButtonShape.roundedSquare) {
    return RoundedSuperellipseBorder(
      borderRadius: BorderRadius.circular(size * (.28 - .08 * state / 2)),
    );
  }
  final firstLeg = state <= 1 || shape.pressedShape == shape.expandedShape;
  return ExpressiveMorphBorder(
    from: firstLeg ? shape : shape.pressedShape,
    to: firstLeg ? shape.pressedShape : shape.expandedShape,
    progress: firstLeg ? state.clamp(0.0, 1.0) : state - 1,
    rotation: shape == ExpressiveButtonShape.arrow ? math.pi : 0,
  );
}
