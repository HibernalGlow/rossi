// 本文件**刻意不 import Flutter**：它随 `WorkspaceInteractionSettings` 一起
// 走 JSON 快照往返与纯 Dart 判据（`dart run test/workspace/layout_snapshot_check.dart`）。

/// 泳道边缘悬停唤出的视觉动效样式。
enum EdgeRevealEffectStyle {
  /// 贴边悬浮胶囊：方向箭头 + 可选目标泳道名称 + 驻留进度填充。
  pill,

  /// 贴边进度条：沿唤出边展开的细长光条与方向把手，随驻留进度充盈。
  edgeBar,

  /// 紧凑进度圆环：圆形按钮外圈绘制驻留进度弧与方向箭头。
  ring,

  /// 关闭动效：保持无视觉提示的静默驻留。
  none;

  static EdgeRevealEffectStyle tryParse(
    Object? value, {
    EdgeRevealEffectStyle fallback = EdgeRevealEffectStyle.pill,
  }) {
    for (final style in EdgeRevealEffectStyle.values) {
      if (style.name == value) return style;
    }
    return fallback;
  }
}

/// 边缘悬停动效的视觉尺寸档位。
enum EdgeRevealEffectSize {
  compact,
  standard,
  large;

  static EdgeRevealEffectSize tryParse(
    Object? value, {
    EdgeRevealEffectSize fallback = EdgeRevealEffectSize.standard,
  }) {
    for (final size in EdgeRevealEffectSize.values) {
      if (size.name == value) return size;
    }
    return fallback;
  }
}

/// 泳道边缘悬停揭示的动效与点击配置（纯数据、可持久化）。
///
/// 解决两个痛点：
/// 1. 指针进入边缘唤出区时立即给出「已命中感应区」与「驻留进度」的明确反馈，
///    并支持用户自定义样式、尺寸、是否跟随指针高度、是否显示目标泳道名称；
/// 2. 开启 [clickToSwitch] 时，直接点击该动效指示器即可立刻切换/揭示目标泳道，
///    不必等完剩余的驻留延时。
class WorkspaceEdgeRevealEffect {
  final EdgeRevealEffectStyle style;
  final EdgeRevealEffectSize size;

  /// 指示器是否跟随指针在感应区内的垂直位置；关掉时固定在感应区垂直居中。
  final bool followPointerY;

  /// 是否在胶囊样式中显示目标泳道名称。
  final bool showLabel;

  /// 直接点击动效指示器是否立刻切换/揭示目标泳道。默认开。
  final bool clickToSwitch;

  const WorkspaceEdgeRevealEffect({
    this.style = EdgeRevealEffectStyle.pill,
    this.size = EdgeRevealEffectSize.standard,
    this.followPointerY = true,
    this.showLabel = true,
    this.clickToSwitch = true,
  });

  bool get isVisible => style != EdgeRevealEffectStyle.none;

  WorkspaceEdgeRevealEffect copyWith({
    EdgeRevealEffectStyle? style,
    EdgeRevealEffectSize? size,
    bool? followPointerY,
    bool? showLabel,
    bool? clickToSwitch,
  }) {
    return WorkspaceEdgeRevealEffect(
      style: style ?? this.style,
      size: size ?? this.size,
      followPointerY: followPointerY ?? this.followPointerY,
      showLabel: showLabel ?? this.showLabel,
      clickToSwitch: clickToSwitch ?? this.clickToSwitch,
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'style': style.name,
    'size': size.name,
    'followPointerY': followPointerY,
    'showLabel': showLabel,
    'clickToSwitch': clickToSwitch,
  };

  /// 逐项兜底解析：任何字段缺失或非法只退回该项默认值。
  factory WorkspaceEdgeRevealEffect.fromJson(Object? json) {
    const fallback = WorkspaceEdgeRevealEffect();
    if (json is! Map) return fallback;
    final raw = json.cast<String, Object?>();
    return WorkspaceEdgeRevealEffect(
      style: EdgeRevealEffectStyle.tryParse(
        raw['style'],
        fallback: fallback.style,
      ),
      size: EdgeRevealEffectSize.tryParse(
        raw['size'],
        fallback: fallback.size,
      ),
      followPointerY: raw['followPointerY'] is bool
          ? raw['followPointerY']! as bool
          : fallback.followPointerY,
      showLabel: raw['showLabel'] is bool
          ? raw['showLabel']! as bool
          : fallback.showLabel,
      clickToSwitch: raw['clickToSwitch'] is bool
          ? raw['clickToSwitch']! as bool
          : fallback.clickToSwitch,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is WorkspaceEdgeRevealEffect &&
      other.style == style &&
      other.size == size &&
      other.followPointerY == followPointerY &&
      other.showLabel == showLabel &&
      other.clickToSwitch == clickToSwitch;

  @override
  int get hashCode =>
      Object.hash(style, size, followPointerY, showLabel, clickToSwitch);
}
