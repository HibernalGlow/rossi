// 全局动效等级与形状风格定义（纯 Dart，无 Widget 依赖，便于设置模型与绘制层共享）。

/// 应用全局动效等级：控制物理弹簧、按压形变、悬停特效与转场开销。
enum MotionLevel {
  /// 完整动效：开启全部 M3E 弹簧物理、弹性按压、悬停气泡/果冻、形状形变与 Dock 视差。
  full,

  /// 标准平衡（默认推荐）：保留顺滑的 M3E 转场、轻量按压与形状形变，
  /// 关闭高开销的悬停气泡、果冻悬停、离屏高斯模糊与视差，显著降低内存与帧耗时。
  standard,

  /// 精简动效：仅保留短促的淡入/换色过渡，关闭弹簧物理、弹性按压与形状形变，零常驻 Ticker。
  reduced,

  /// 关闭动效：全部转场与状态切换瞬时落位，零动画、零 Ticker，最省内存与电量。
  off;

  String get label => switch (this) {
    MotionLevel.full => '完整动效',
    MotionLevel.standard => '标准平衡',
    MotionLevel.reduced => '精简动效',
    MotionLevel.off => '关闭动效',
  };

  String get description => switch (this) {
    MotionLevel.full => '完整物理弹簧、弹性按压、悬停果冻气泡与形状形变',
    MotionLevel.standard => '保留核心 M3E 过渡与轻量形变，关闭高开销悬停与离屏模糊（推荐）',
    MotionLevel.reduced => '仅保留轻量快速的淡入换色，禁用弹簧与按压形变，更省内存',
    MotionLevel.off => '所有切换瞬时完成，零动画与零常驻 Ticker（适合墨水屏或省电）',
  };

  bool get isOff => this == MotionLevel.off;
  bool get allowsSpring =>
      this == MotionLevel.full || this == MotionLevel.standard;
  bool get allowsElasticPress =>
      this == MotionLevel.full || this == MotionLevel.standard;
  bool get allowsShapeMorph =>
      this == MotionLevel.full || this == MotionLevel.standard;
  bool get allowsHoverEffects => this == MotionLevel.full;
  bool get allowsBlurTransitions => this == MotionLevel.full;
}

/// Material 3 Expressive 形状系统风格档位（参考 Ptilo 的角色约束设计）。
enum ExpressiveShapeStyle {
  /// Expressive（默认）：仅对焦点徽章、空状态、Hero 标识使用受约束的 35 种有机多边形，
  /// 卡片/列表/下拉框/输入框始终保持干净的 MD3 圆角与容器色层级。
  expressive,

  /// 柔和克制：焦点徽章统一采用柔和曲奇与超椭圆家族，避免尖锐轮廓。
  balanced,

  /// 极简统一：全部使用干净的圆角矩形与正圆，关闭有机多边形徽章。
  minimal;

  String get label => switch (this) {
    ExpressiveShapeStyle.expressive => 'Expressive 有机形态',
    ExpressiveShapeStyle.balanced => '柔和克制',
    ExpressiveShapeStyle.minimal => '极简圆角',
  };

  String get description => switch (this) {
    ExpressiveShapeStyle.expressive => '焦点徽章与空态按语义角色使用 35 种有机多边形，容器保持干净圆角',
    ExpressiveShapeStyle.balanced => '焦点徽章收敛为柔和曲奇与超椭圆家族，视觉更平稳',
    ExpressiveShapeStyle.minimal => '统一采用标准圆角矩形与正圆，无多边形徽章',
  };
}

/// 供非 BuildContext 路径（如路由转场、底层弹簧）零成本读取的运行时镜像，
/// 由 `GlobalSettingCubit._syncRuntimeFlags` 同步。
MotionLevel activeMotionLevel = MotionLevel.standard;
ExpressiveShapeStyle activeExpressiveShapeStyle =
    ExpressiveShapeStyle.expressive;
