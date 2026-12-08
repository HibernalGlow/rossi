import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zephyr/widgets/expressive/expressive_shape.dart';
import 'package:zephyr/widgets/motion/motion_level.dart';

/// 应用级界面设计语言主题：默认使用 Rossi MD3 Expressive，可随时切换至多色 Venire EnergyUI 或上游原版 CalmUI。
enum AppUiThemeStyle {
  expressive(
    label: 'MD3 Expressive',
    badge: '默认',
    description: 'Rossi 专属 Material 3 Expressive：动态色板、有机几何形状与高表现力层级',
  ),
  energy(
    label: 'Venire EnergyUI',
    badge: '多色',
    description: 'Venire 固定官方配色（不接受动态取色）：纯中性灰度基底、高对比墨色常规控件、官方四色多色导航与 1+1=3 图标',
  ),
  calm(
    label: 'CalmUI 原版',
    badge: '上游',
    description: '上游 Breeze 轻盈清透 UI：微影卡片、紧凑高密度排版与克制无水波纹动效',
  );

  const AppUiThemeStyle({
    required this.label,
    required this.badge,
    required this.description,
  });

  final String label;
  final String badge;
  final String description;
}

/// Material 3 动态色板风格（1:1 对齐 Ptilo `ThemePaletteStyle` 与 Flutter `DynamicSchemeVariant`）。
enum ExpressivePaletteStyle {
  tonalSpot(
    label: '标准色点 TonalSpot',
    shortLabel: '标准色点',
    description: 'Material 3 经典色板（默认，忠实保留所选主题色主色相）',
    variant: DynamicSchemeVariant.tonalSpot,
  ),
  fidelity(
    label: '高保真 Fidelity',
    shortLabel: '高保真',
    description: '最大程度忠实还原原始种子色的色相与明度',
    variant: DynamicSchemeVariant.fidelity,
  ),
  vibrant(
    label: '鲜明活力 Vibrant',
    shortLabel: '鲜明活力',
    description: '提高主色与强调色饱和度，视觉张力更强',
    variant: DynamicSchemeVariant.vibrant,
  ),
  expressive(
    label: '撞色表现力 Expressive',
    shortLabel: '撞色表现力',
    description: 'Material 官方撞色算法：主色会色相偏移 +240°（如棕红会偏移为冷蓝）',
    variant: DynamicSchemeVariant.expressive,
  ),
  fruitSalad(
    label: '水果沙拉 FruitSalad',
    shortLabel: '水果沙拉',
    description: '活泼清新的多色相搭配，轻快灵动',
    variant: DynamicSchemeVariant.fruitSalad,
  ),
  rainbow(
    label: '彩虹撞色 Rainbow',
    shortLabel: '彩虹撞色',
    description: '色相跨度更大，适合个性鲜明的创意阅读空间',
    variant: DynamicSchemeVariant.rainbow,
  ),
  neutral(
    label: '克制中性 Neutral',
    shortLabel: '克制中性',
    description: '低饱和度中性灰底，专注漫画画面本身',
    variant: DynamicSchemeVariant.neutral,
  ),
  monochrome(
    label: '极简黑白 Monochrome',
    shortLabel: '极简黑白',
    description: '纯黑白灰阶，适合水墨风与极简专注阅读',
    variant: DynamicSchemeVariant.monochrome,
  );

  const ExpressivePaletteStyle({
    required this.label,
    required this.shortLabel,
    required this.description,
    required this.variant,
  });

  final String label;
  final String shortLabel;
  final String description;
  final DynamicSchemeVariant variant;
}

/// 形状系统随机触发时机（对齐 Ptilo `ShapeRandomTrigger`）。
enum ExpressiveShapeTrigger {
  fixed('固定预设', '始终使用选定的基准几何形状，不随会话轮换'),
  onLaunch('启动随机', '每次启动应用时基于会话种子生成一组稳定形状'),
  onTabSwitch('切页随机', '切换一级页面或泳道面板时平滑形变到新组合'),
  onRefresh('刷新随机', '下拉刷新书架或发现内容时触发形状轮换'),
  timed('定时轮换', '按设定的秒数周期自动平滑形变装饰形状');

  const ExpressiveShapeTrigger(this.label, this.description);
  final String label;
  final String description;
}

/// 精选 MD3 Expressive 主题预设（一键联动种子色 + 色板风格 + 形状风格 + 基准 Hero 形状）。
@immutable
class ExpressiveThemePreset {
  const ExpressiveThemePreset({
    required this.id,
    required this.name,
    required this.subtitle,
    required this.seedColor,
    required this.paletteStyle,
    required this.shapeStyle,
    required this.heroShape,
    this.contrastLevel = 0.0,
  });

  final String id;
  final String name;
  final String subtitle;
  final Color seedColor;
  final ExpressivePaletteStyle paletteStyle;
  final ExpressiveShapeStyle shapeStyle;
  final ExpressiveButtonShape heroShape;
  final double contrastLevel;
}

const List<ExpressiveThemePreset> kExpressiveThemePresets = [
  ExpressiveThemePreset(
    id: 'rossi_crimson',
    name: '墨红本色',
    subtitle: 'Rossi 标志墨红 · Fidelity',
    seedColor: Color(0xFF9C4B5E),
    paletteStyle: ExpressivePaletteStyle.fidelity,
    shapeStyle: ExpressiveShapeStyle.expressive,
    heroShape: ExpressiveButtonShape.cookie12Sided,
  ),
  ExpressiveThemePreset(
    id: 'ptilo_nebula',
    name: '雾紫星云',
    subtitle: 'Ptilo 灵感紫 · Vibrant',
    seedColor: Color(0xFF6750A4),
    paletteStyle: ExpressivePaletteStyle.vibrant,
    shapeStyle: ExpressiveShapeStyle.expressive,
    heroShape: ExpressiveButtonShape.flower,
  ),
  ExpressiveThemePreset(
    id: 'matcha_editorial',
    name: '森绿画室',
    subtitle: '护眼青苔绿 · Fidelity',
    seedColor: Color(0xFF3B6B4C),
    paletteStyle: ExpressivePaletteStyle.fidelity,
    shapeStyle: ExpressiveShapeStyle.balanced,
    heroShape: ExpressiveButtonShape.clover4Leaf,
  ),
  ExpressiveThemePreset(
    id: 'sunset_fruit',
    name: '日落琥珀',
    subtitle: '暖橘水果沙拉 · FruitSalad',
    seedColor: Color(0xFFC86428),
    paletteStyle: ExpressivePaletteStyle.fruitSalad,
    shapeStyle: ExpressiveShapeStyle.expressive,
    heroShape: ExpressiveButtonShape.sunny,
  ),
  ExpressiveThemePreset(
    id: 'aurora_ocean',
    name: '深海极光',
    subtitle: '靛青彩虹撞色 · Rainbow',
    seedColor: Color(0xFF1E6B8A),
    paletteStyle: ExpressivePaletteStyle.rainbow,
    shapeStyle: ExpressiveShapeStyle.expressive,
    heroShape: ExpressiveButtonShape.softBurst,
  ),
  ExpressiveThemePreset(
    id: 'ink_monochrome',
    name: '水墨极简',
    subtitle: '纯灰阶专注 · Monochrome',
    seedColor: Color(0xFF5E5E62),
    paletteStyle: ExpressivePaletteStyle.monochrome,
    shapeStyle: ExpressiveShapeStyle.minimal,
    heroShape: ExpressiveButtonShape.roundedSquare,
    contrastLevel: 0.5,
  ),
];

/// 全局 MD3 Expressive 主题与形状系统控制器（对标 Ptilo `ExpressiveShapeProvider`）。
///
/// 采用 `SharedPreferences` 轻量持久化，免 `build_runner` 代码生成即可与 `main.dart`
/// 无缝联动并实时驱动全仓色板、对比度、预设、35 种形状与受约束随机轮换。
class ExpressiveThemeController extends ChangeNotifier {
  ExpressiveThemeController._();
  static final ExpressiveThemeController instance =
      ExpressiveThemeController._();

  static const _kUiThemeStyle = 'md3e.uiThemeStyle';
  static const _kPaletteStyle = 'md3e.paletteStyle';
  static const _kContrastLevel = 'md3e.contrastLevel';
  static const _kActivePresetId = 'md3e.activePresetId';
  static const _kShapeTrigger = 'md3e.shapeTrigger';
  static const _kTimedSeconds = 'md3e.timedSeconds';
  static const _kFixedHeroShape = 'md3e.fixedHeroShape';
  static const _kApplyHero = 'md3e.applyHero';
  static const _kApplyIconBadges = 'md3e.applyIconBadges';
  static const _kApplyEmptyStates = 'md3e.applyEmptyStates';
  static const _kApplyFeatureBadges = 'md3e.applyFeatureBadges';
  static const _kApplyMediaAccents = 'md3e.applyMediaAccents';

  AppUiThemeStyle _uiThemeStyle = AppUiThemeStyle.expressive;
  ExpressivePaletteStyle _paletteStyle = ExpressivePaletteStyle.tonalSpot;
  double _contrastLevel = 0.0;
  String _activePresetId = 'rossi_crimson';
  ExpressiveShapeTrigger _shapeTrigger = ExpressiveShapeTrigger.onLaunch;
  int _timedIntervalSeconds = 45;
  ExpressiveButtonShape _fixedHeroShape = ExpressiveButtonShape.cookie12Sided;

  bool _applyHero = true;
  bool _applyIconBadges = true;
  bool _applyEmptyStates = true;
  bool _applyFeatureBadges = true;
  bool _applyMediaAccents = true;

  int _sessionSeed = DateTime.now().millisecondsSinceEpoch;
  int _generation = 0;
  String _lastTriggerReason = '启动初始化';
  Timer? _timer;
  bool _initialized = false;

  AppUiThemeStyle get uiThemeStyle => _uiThemeStyle;
  bool get isExpressiveTheme => _uiThemeStyle == AppUiThemeStyle.expressive;
  bool get isEnergyTheme => _uiThemeStyle == AppUiThemeStyle.energy;
  bool get isCalmTheme => _uiThemeStyle == AppUiThemeStyle.calm;
  ExpressivePaletteStyle get paletteStyle => _paletteStyle;
  double get contrastLevel => _contrastLevel;
  String get activePresetId => _activePresetId;
  ExpressiveShapeTrigger get shapeTrigger => _shapeTrigger;
  int get timedIntervalSeconds => _timedIntervalSeconds;
  ExpressiveButtonShape get fixedHeroShape => _fixedHeroShape;

  bool get applyHero => _applyHero;
  bool get applyIconBadges => _applyIconBadges;
  bool get applyEmptyStates => _applyEmptyStates;
  bool get applyFeatureBadges => _applyFeatureBadges;
  bool get applyMediaAccents => _applyMediaAccents;

  int get sessionSeed => _sessionSeed;
  int get generation => _generation;
  String get lastTriggerReason => _lastTriggerReason;

  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final uiName = prefs.getString(_kUiThemeStyle);
      if (uiName != null) {
        _uiThemeStyle = AppUiThemeStyle.values.firstWhere(
          (e) => e.name == uiName,
          orElse: () => AppUiThemeStyle.expressive,
        );
      }
      final pName = prefs.getString(_kPaletteStyle);
      if (pName != null) {
        _paletteStyle = ExpressivePaletteStyle.values.firstWhere(
          (e) => e.name == pName,
          orElse: () => ExpressivePaletteStyle.tonalSpot,
        );
      }
      _contrastLevel = (prefs.getDouble(_kContrastLevel) ?? 0.0).clamp(
        -1.0,
        1.0,
      );
      _activePresetId = prefs.getString(_kActivePresetId) ?? 'rossi_crimson';
      final tName = prefs.getString(_kShapeTrigger);
      if (tName != null) {
        _shapeTrigger = ExpressiveShapeTrigger.values.firstWhere(
          (e) => e.name == tName,
          orElse: () => ExpressiveShapeTrigger.onLaunch,
        );
      }
      _timedIntervalSeconds = (prefs.getInt(_kTimedSeconds) ?? 45).clamp(
        10,
        300,
      );
      final hName = prefs.getString(_kFixedHeroShape);
      if (hName != null) {
        _fixedHeroShape = ExpressiveButtonShape.values.firstWhere(
          (e) => e.name == hName,
          orElse: () => ExpressiveButtonShape.cookie12Sided,
        );
      }
      _applyHero = prefs.getBool(_kApplyHero) ?? true;
      _applyIconBadges = prefs.getBool(_kApplyIconBadges) ?? true;
      _applyEmptyStates = prefs.getBool(_kApplyEmptyStates) ?? true;
      _applyFeatureBadges = prefs.getBool(_kApplyFeatureBadges) ?? true;
      _applyMediaAccents = prefs.getBool(_kApplyMediaAccents) ?? true;
      _syncTimer();
      notifyListeners();
    } catch (_) {
      // 测试环境或无 SharedPreferences 实现时安全退回默认值。
    }
  }

  void setUiThemeStyle(AppUiThemeStyle value) {
    if (_uiThemeStyle == value) return;
    _uiThemeStyle = value;
    _save((p) => p.setString(_kUiThemeStyle, value.name));
    notifyListeners();
  }

  void setPaletteStyle(ExpressivePaletteStyle value) {
    if (_paletteStyle == value) return;
    _paletteStyle = value;
    _activePresetId = '';
    _save((p) => p.setString(_kPaletteStyle, value.name));
    _save((p) => p.setString(_kActivePresetId, ''));
    notifyListeners();
  }

  void setContrastLevel(double value) {
    final clamped = value.clamp(-1.0, 1.0);
    if ((_contrastLevel - clamped).abs() < 0.001) return;
    _contrastLevel = clamped;
    _save((p) => p.setDouble(_kContrastLevel, clamped));
    notifyListeners();
  }

  void applyPreset(ExpressiveThemePreset preset) {
    _activePresetId = preset.id;
    _paletteStyle = preset.paletteStyle;
    _contrastLevel = preset.contrastLevel;
    _fixedHeroShape = preset.heroShape;
    _save((p) async {
      await p.setString(_kActivePresetId, preset.id);
      await p.setString(_kPaletteStyle, preset.paletteStyle.name);
      await p.setDouble(_kContrastLevel, preset.contrastLevel);
      await p.setString(_kFixedHeroShape, preset.heroShape.name);
    });
    notifyListeners();
  }

  void setShapeTrigger(ExpressiveShapeTrigger trigger) {
    if (_shapeTrigger == trigger) return;
    _shapeTrigger = trigger;
    _save((p) => p.setString(_kShapeTrigger, trigger.name));
    _syncTimer();
    notifyListeners();
  }

  void setTimedIntervalSeconds(int seconds) {
    final clamped = seconds.clamp(10, 300);
    if (_timedIntervalSeconds == clamped) return;
    _timedIntervalSeconds = clamped;
    _save((p) => p.setInt(_kTimedSeconds, clamped));
    _syncTimer();
    notifyListeners();
  }

  void setFixedHeroShape(ExpressiveButtonShape shape) {
    if (_fixedHeroShape == shape) return;
    _fixedHeroShape = shape;
    _save((p) => p.setString(_kFixedHeroShape, shape.name));
    notifyListeners();
  }

  void setRoleEnabled(ExpressiveShapeRole role, bool enabled) {
    switch (role) {
      case ExpressiveShapeRole.heroDecor:
        if (_applyHero == enabled) return;
        _applyHero = enabled;
        _save((p) => p.setBool(_kApplyHero, enabled));
      case ExpressiveShapeRole.iconBadge:
        if (_applyIconBadges == enabled) return;
        _applyIconBadges = enabled;
        _save((p) => p.setBool(_kApplyIconBadges, enabled));
      case ExpressiveShapeRole.emptyState:
        if (_applyEmptyStates == enabled) return;
        _applyEmptyStates = enabled;
        _save((p) => p.setBool(_kApplyEmptyStates, enabled));
      case ExpressiveShapeRole.featureBadge:
        if (_applyFeatureBadges == enabled) return;
        _applyFeatureBadges = enabled;
        _save((p) => p.setBool(_kApplyFeatureBadges, enabled));
      case ExpressiveShapeRole.mediaAccent:
        if (_applyMediaAccents == enabled) return;
        _applyMediaAccents = enabled;
        _save((p) => p.setBool(_kApplyMediaAccents, enabled));
    }
    notifyListeners();
  }

  bool isRoleEnabled(ExpressiveShapeRole role) => switch (role) {
    ExpressiveShapeRole.heroDecor => _applyHero,
    ExpressiveShapeRole.iconBadge => _applyIconBadges,
    ExpressiveShapeRole.emptyState => _applyEmptyStates,
    ExpressiveShapeRole.featureBadge => _applyFeatureBadges,
    ExpressiveShapeRole.mediaAccent => _applyMediaAccents,
  };

  /// 手动摇一摇 / 换一组（确定性混合种子，避免组件重建闪烁）。
  void reroll([String reason = '手动换一组']) {
    _generation += 1;
    _lastTriggerReason = reason;
    _sessionSeed = _mix(
      _sessionSeed ^
          (DateTime.now().millisecondsSinceEpoch + _generation * 0x9E3779B9),
    );
    notifyListeners();
  }

  void onTabSwitched() {
    if (_shapeTrigger == ExpressiveShapeTrigger.onTabSwitch) {
      reroll('切换页面');
    }
  }

  void onFeedRefreshed() {
    if (_shapeTrigger == ExpressiveShapeTrigger.onRefresh) {
      reroll('刷新内容');
    }
  }

  /// 基于 `(sessionSeed, role, groupKey, index)` 解析防相邻重复的形状。
  ExpressiveButtonShape shapeFor({
    required ExpressiveShapeRole role,
    required ExpressiveShapeStyle style,
    int seed = 0,
    int index = 0,
  }) {
    if (style == ExpressiveShapeStyle.minimal) {
      return ExpressiveButtonShape.roundedSquare;
    }
    final fixedFallback = role == ExpressiveShapeRole.heroDecor
        ? _fixedHeroShape
        : role.defaultShape;
    if (_shapeTrigger == ExpressiveShapeTrigger.fixed || !isRoleEnabled(role)) {
      return fixedFallback;
    }
    final pool = style == ExpressiveShapeStyle.balanced
        ? ExpressiveShapeRole.balancedPool
        : role.pool;
    if (pool.length <= 1) return pool.firstOrNull ?? fixedFallback;

    final safeIndex = index.clamp(0, 64);
    var state = _mix(
      _sessionSeed ^ (role.index * 0x517CC1B7) ^ (seed * 0x2545F491),
    );
    var prev = -1;
    var curr = 0;
    for (var step = 0; step <= safeIndex; step++) {
      state = _mix(state + step + 0x9E3779B9);
      final pos = state.abs();
      if (prev < 0) {
        curr = pos % pool.length;
      } else {
        final cand = pos % (pool.length - 1);
        curr = cand >= prev ? cand + 1 : cand;
      }
      prev = curr;
    }
    return pool[curr];
  }

  int _mix(int input) {
    var z = input & 0x7FFFFFFF;
    z = ((z ^ (z >> 16)) * 0x45d9f3b) & 0x7FFFFFFF;
    z = ((z ^ (z >> 16)) * 0x45d9f3b) & 0x7FFFFFFF;
    return (z ^ (z >> 16)) & 0x7FFFFFFF;
  }

  void _syncTimer() {
    _timer?.cancel();
    _timer = null;
    if (_shapeTrigger == ExpressiveShapeTrigger.timed) {
      _timer = Timer.periodic(
        Duration(seconds: _timedIntervalSeconds),
        (_) => reroll('定时轮换 (${_timedIntervalSeconds}s)'),
      );
    }
  }

  void _save(Future<void> Function(SharedPreferences prefs) action) {
    unawaited(SharedPreferences.getInstance().then(action).catchError((_) {}));
  }
}
