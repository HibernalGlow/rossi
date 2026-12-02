import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/icons/icons.dart';
import 'package:zephyr/page/setting/common/setting_group.dart';
import 'package:zephyr/util/theme/expressive_theme.dart';
import 'package:zephyr/util/theme/expressive_theme_controller.dart';
import 'package:zephyr/widgets/expressive/expressive_shape.dart';
import 'package:zephyr/widgets/motion/expressive_motion.dart';
import 'package:zephyr/widgets/motion/motion_level.dart';
import 'package:zephyr/workspace/widgets/cards/expressive_widgets.dart';

/// 对标 Ptilo 的 Material 3 Expressive 主题与形状工作室：
/// 1. 精选主题预设（一键联动种子色 + 色板风格 + 形状风格 + 基准 Hero 形状）
/// 2. 8 种动态色板风格（Palette Style）+ 3 档对比度 + 自定义 HEX 种子色
/// 3. 受约束随机形状实时预览舞台（5 大角色 + 摇一摇换一组 + 5 种触发时机 + 35 种原生形状画廊 + 角色开关）
class ExpressiveThemeStudioSection extends StatefulWidget {
  const ExpressiveThemeStudioSection({super.key});

  @override
  State<ExpressiveThemeStudioSection> createState() =>
      _ExpressiveThemeStudioSectionState();
}

class _ExpressiveThemeStudioSectionState
    extends State<ExpressiveThemeStudioSection> {
  final TextEditingController _hexController = TextEditingController();
  Color? _lastSyncedSeed;

  @override
  void dispose() {
    _hexController.dispose();
    super.dispose();
  }

  void _syncHexField(Color seed) {
    if (_lastSyncedSeed == seed) return;
    _lastSyncedSeed = seed;
    final rgb = seed.toARGB32() & 0x00FFFFFF;
    _hexController.text =
        '#${rgb.toRadixString(16).padLeft(6, '0').toUpperCase()}';
  }

  Color? _parseHex(String raw) {
    final cleaned = raw.trim().replaceFirst('#', '');
    if (cleaned.length != 6) return null;
    final val = int.tryParse(cleaned, radix: 16);
    if (val == null) return null;
    return Color(0xFF000000 | val);
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.watch<GlobalSettingCubit>();
    final state = cubit.state;
    _syncHexField(state.seedColor);

    return AnimatedBuilder(
      animation: ExpressiveThemeController.instance,
      builder: (context, _) {
        final ctrl = ExpressiveThemeController.instance;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SettingGroup(
              title: '界面主题风格',
              icon: AppGlyphs.apps,
              children: [_buildUiThemeStyleSelector(context, ctrl)],
            ),
            if (ctrl.isExpressiveTheme) ...[
              SettingGroup(
                title: '主题预设与色板风格',
                icon: AppGlyphs.palette,
                children: [
                  _buildPresetCarousel(context, state, cubit, ctrl),
                  _buildPaletteStyleSelector(context, state, ctrl),
                  _buildContrastSelector(context, ctrl),
                  _buildHexSeedTile(context, state, cubit),
                ],
              ),
              SettingGroup(
                title: 'M3E 形状系统与随机变形',
                icon: AppGlyphs.sparkle,
                children: [
                  _buildLiveShapeStage(context, state, ctrl),
                  _buildTriggerSelector(context, ctrl),
                  if (ctrl.shapeTrigger == ExpressiveShapeTrigger.timed)
                    _buildTimedSlider(context, ctrl),
                  _buildShapeGallery(context, ctrl),
                  _buildRoleSwitch(
                    title: 'Hero 徽标与品牌容器',
                    subtitle: '更多页与工作台顶栏品牌徽章参与有机多边形变形',
                    icon: AppGlyphs.sparkle,
                    role: ExpressiveShapeRole.heroDecor,
                    ctrl: ctrl,
                  ),
                  _buildRoleSwitch(
                    title: '图标徽章与泳道标识',
                    subtitle: '设置项、更多页入口与泳道栏头图标采用角色形状池',
                    icon: AppGlyphs.apps,
                    role: ExpressiveShapeRole.iconBadge,
                    ctrl: ctrl,
                  ),
                  _buildRoleSwitch(
                    title: '空状态与占位装饰',
                    subtitle: '书架、发现与面板空状态使用小幽灵/团子/花朵徽章',
                    icon: AppGlyphs.info,
                    role: ExpressiveShapeRole.emptyState,
                    ctrl: ctrl,
                  ),
                  _buildRoleSwitch(
                    title: '特色徽章与焦点按钮',
                    subtitle: '核心操作按钮与状态焦点使用曲奇/暖阳/折扇轮廓',
                    icon: AppGlyphs.motion,
                    role: ExpressiveShapeRole.featureBadge,
                    ctrl: ctrl,
                  ),
                ],
              ),
            ] else
              SettingGroup(
                title: 'CalmUI 自定义主题色',
                icon: AppGlyphs.palette,
                children: [_buildHexSeedTile(context, state, cubit)],
              ),
          ],
        );
      },
    );
  }

  Widget _buildUiThemeStyleSelector(
    BuildContext context,
    ExpressiveThemeController ctrl,
  ) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final options = AppUiThemeStyle.values;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            ctrl.uiThemeStyle.description,
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              for (final (i, style) in options.indexed) ...[
                if (i > 0) const SizedBox(width: 4),
                Expanded(
                  child: Builder(
                    builder: (context) {
                      final selected = ctrl.uiThemeStyle == style;
                      final radius = selected
                          ? BorderRadius.circular(999)
                          : i == 0
                          ? const BorderRadius.horizontal(
                              left: Radius.circular(20),
                              right: Radius.circular(6),
                            )
                          : const BorderRadius.horizontal(
                              left: Radius.circular(6),
                              right: Radius.circular(20),
                            );
                      return AnimatedContainer(
                        duration: ExpressiveMotion.duration(
                          context,
                          ExpressiveMotion.spatialDuration,
                        ),
                        curve: ExpressiveMotion.spatialCurveOf(context),
                        decoration: BoxDecoration(
                          color: selected
                              ? scheme.primaryContainer
                              : scheme.surfaceContainerHighest,
                          borderRadius: radius,
                        ),
                        child: Material(
                          type: MaterialType.transparency,
                          child: InkWell(
                            borderRadius: radius,
                            onTap: () {
                              HapticFeedback.selectionClick();
                              ctrl.setUiThemeStyle(style);
                            },
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 11,
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  if (selected) ...[
                                    GlyphIcon(
                                      AppGlyphs.check,
                                      size: 15,
                                      color: scheme.onPrimaryContainer,
                                    ),
                                    const SizedBox(width: 5),
                                  ],
                                  Flexible(
                                    child: Text(
                                      style.label,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.labelLarge
                                          ?.copyWith(
                                            color: selected
                                                ? scheme.onPrimaryContainer
                                                : scheme.onSurfaceVariant,
                                            fontWeight: selected
                                                ? FontWeight.w700
                                                : FontWeight.w500,
                                          ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPresetCarousel(
    BuildContext context,
    GlobalSettingState state,
    GlobalSettingCubit cubit,
    ExpressiveThemeController ctrl,
  ) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final brightness = theme.brightness;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const ExpressiveShapeBadge(
                icon: AppGlyphs.palette,
                seed: 7,
                role: ExpressiveShapeRole.heroDecor,
                size: 36,
                tone: ExpressiveTone.primary,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '精选 Expressive 主题预设',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '一键联动种子色、动态色板算法与基准几何形状',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final preset in kExpressiveThemePresets)
                _buildPresetCard(
                  context,
                  preset: preset,
                  brightness: brightness,
                  selected: ctrl.activePresetId == preset.id,
                  onTap: () {
                    HapticFeedback.lightImpact();
                    ctrl.applyPreset(preset);
                    cubit.updateState(
                      (cur) => cur.copyWith(
                        seedColor: preset.seedColor,
                        expressiveShapeStyle: preset.shapeStyle,
                        dynamicColor: false,
                      ),
                    );
                  },
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPresetCard(
    BuildContext context, {
    required ExpressiveThemePreset preset,
    required Brightness brightness,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final preview = expressiveColorSchemeFromSeed(
      seedColor: preset.seedColor,
      brightness: brightness,
      paletteStyle: preset.paletteStyle,
      contrastLevel: preset.contrastLevel,
    );

    return SizedBox(
      width: 212,
      child: Material(
        color: selected
            ? preview.primaryContainer
            : scheme.surfaceContainerHighest.withValues(alpha: 0.65),
        shape: RoundedRectangleBorder(
          borderRadius: ExpressiveShapeTokens.radiusLg,
          side: BorderSide(
            color: selected
                ? preview.primary
                : scheme.outlineVariant.withValues(alpha: 0.35),
            width: selected ? 1.8 : 0.8,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    SizedBox(
                      width: 30,
                      height: 30,
                      child: DecoratedBox(
                        decoration: ShapeDecoration(
                          color: preview.primary,
                          shape: ExpressiveMorphBorder.staticShape(
                            preset.heroShape,
                          ),
                        ),
                        child: selected
                            ? Center(
                                child: GlyphIcon(
                                  AppGlyphs.check,
                                  size: 15,
                                  color: preview.onPrimary,
                                ),
                              )
                            : null,
                      ),
                    ),
                    const SizedBox(width: 8),
                    // 3 色调预览豆
                    for (final c in [
                      preview.primaryContainer,
                      preview.secondaryContainer,
                      preview.tertiaryContainer,
                    ])
                      Container(
                        width: 14,
                        height: 14,
                        margin: const EdgeInsets.only(right: 4),
                        decoration: BoxDecoration(
                          color: c,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: preview.outlineVariant.withValues(
                              alpha: 0.5,
                            ),
                            width: 0.5,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  preset.name,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: selected
                        ? preview.onPrimaryContainer
                        : scheme.onSurface,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  preset.subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: selected
                        ? preview.onPrimaryContainer.withValues(alpha: 0.82)
                        : scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPaletteStyleSelector(
    BuildContext context,
    GlobalSettingState state,
    ExpressiveThemeController ctrl,
  ) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '动态配色风格 (Palette Style)',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            ctrl.paletteStyle.description,
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final style in ExpressivePaletteStyle.values)
                _buildPaletteChip(
                  context,
                  style: style,
                  seedColor: state.seedColor,
                  selected: ctrl.paletteStyle == style,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    ctrl.setPaletteStyle(style);
                  },
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPaletteChip(
    BuildContext context, {
    required ExpressivePaletteStyle style,
    required Color seedColor,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final sample = expressiveColorSchemeFromSeed(
      seedColor: seedColor,
      brightness: theme.brightness,
      paletteStyle: style,
      contrastLevel: ExpressiveThemeController.instance.contrastLevel,
    );

    return Material(
      color: selected
          ? scheme.primaryContainer
          : scheme.surfaceContainerHighest,
      shape: StadiumBorder(
        side: selected
            ? BorderSide(color: scheme.primary, width: 1.2)
            : BorderSide.none,
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final c in [
                sample.primary,
                sample.secondary,
                sample.tertiary,
              ])
                Container(
                  width: 9,
                  height: 9,
                  margin: const EdgeInsets.only(right: 3),
                  decoration: BoxDecoration(color: c, shape: BoxShape.circle),
                ),
              const SizedBox(width: 4),
              Text(
                style.shortLabel,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: selected
                      ? scheme.onPrimaryContainer
                      : scheme.onSurfaceVariant,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildContrastSelector(
    BuildContext context,
    ExpressiveThemeController ctrl,
  ) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    const options = <(double, String)>[
      (0.0, '标准'),
      (0.5, '中高对比'),
      (1.0, '高对比度'),
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '视觉对比度 (Contrast Level)',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              for (final (i, opt) in options.indexed) ...[
                if (i > 0) const SizedBox(width: 3),
                Expanded(
                  child: Builder(
                    builder: (context) {
                      final selected =
                          (ctrl.contrastLevel - opt.$1).abs() < 0.2;
                      final radius = selected
                          ? BorderRadius.circular(999)
                          : i == 0
                          ? const BorderRadius.horizontal(
                              left: Radius.circular(20),
                              right: Radius.circular(6),
                            )
                          : i == options.length - 1
                          ? const BorderRadius.horizontal(
                              left: Radius.circular(6),
                              right: Radius.circular(20),
                            )
                          : ExpressiveShapeTokens.radiusXs;
                      return AnimatedContainer(
                        duration: ExpressiveMotion.duration(
                          context,
                          ExpressiveMotion.spatialDuration,
                        ),
                        curve: ExpressiveMotion.spatialCurveOf(context),
                        decoration: BoxDecoration(
                          color: selected
                              ? scheme.primaryContainer
                              : scheme.surfaceContainerHighest,
                          borderRadius: radius,
                        ),
                        child: Material(
                          type: MaterialType.transparency,
                          child: InkWell(
                            borderRadius: radius,
                            onTap: () {
                              HapticFeedback.selectionClick();
                              ctrl.setContrastLevel(opt.$1);
                            },
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  if (selected) ...[
                                    GlyphIcon(
                                      AppGlyphs.check,
                                      size: 15,
                                      color: scheme.onPrimaryContainer,
                                    ),
                                    const SizedBox(width: 4),
                                  ],
                                  Text(
                                    opt.$2,
                                    style: theme.textTheme.labelLarge?.copyWith(
                                      color: selected
                                          ? scheme.onPrimaryContainer
                                          : scheme.onSurfaceVariant,
                                      fontWeight: selected
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildHexSeedTile(
    BuildContext context,
    GlobalSettingState state,
    GlobalSettingCubit cubit,
  ) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final parsed = _parseHex(_hexController.text);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      child: Row(
        children: [
          SizedBox(
            width: 38,
            height: 38,
            child: DecoratedBox(
              decoration: ShapeDecoration(
                color: parsed ?? state.seedColor,
                shape: const ExpressiveMorphBorder.staticShape(
                  ExpressiveButtonShape.cookie6Sided,
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: TextField(
              controller: _hexController,
              maxLength: 7,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                labelText: '自定义种子色 (HEX)',
                hintText: '#9C4B5E',
                counterText: '',
                isDense: true,
              ),
            ),
          ),
          const SizedBox(width: 10),
          FilledButton.tonal(
            onPressed: parsed == null
                ? null
                : () {
                    HapticFeedback.lightImpact();
                    cubit.updateState(
                      (cur) =>
                          cur.copyWith(seedColor: parsed, dynamicColor: false),
                    );
                  },
            child: const Text('应用'),
          ),
        ],
      ),
    );
  }

  Widget _buildLiveShapeStage(
    BuildContext context,
    GlobalSettingState state,
    ExpressiveThemeController ctrl,
  ) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final roles = <(ExpressiveShapeRole, String, ExpressiveTone)>[
      (ExpressiveShapeRole.heroDecor, 'Hero 徽标', ExpressiveTone.primary),
      (ExpressiveShapeRole.iconBadge, '图标徽章', ExpressiveTone.secondary),
      (ExpressiveShapeRole.emptyState, '空状态', ExpressiveTone.tertiary),
      (ExpressiveShapeRole.featureBadge, '焦点按钮', ExpressiveTone.primary),
      (ExpressiveShapeRole.mediaAccent, '媒体点缀', ExpressiveTone.secondary),
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHigh,
          borderRadius: ExpressiveShapeTokens.radiusXl,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '受约束随机形状实时预览舞台',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '当前：${ctrl.shapeTrigger.label} · 第 ${ctrl.generation} 组 (${ctrl.lastTriggerReason})',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                FilledButton.tonalIcon(
                  onPressed: () {
                    HapticFeedback.mediumImpact();
                    ctrl.reroll('手动摇一摇');
                  },
                  icon: const GlyphIcon(AppGlyphs.refresh, size: 16),
                  label: const Text('换一组'),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                for (final (idx, item) in roles.indexed)
                  Builder(
                    builder: (context) {
                      final shape = ctrl.shapeFor(
                        role: item.$1,
                        style: state.expressiveShapeStyle,
                        seed: idx * 19 + 7,
                        index: idx,
                      );
                      final tones = expressiveToneColors(scheme, item.$3);
                      return Column(
                        children: [
                          SizedBox(
                            width: 48,
                            height: 48,
                            child: DecoratedBox(
                              decoration: ShapeDecoration(
                                color: tones.container,
                                shape: ExpressiveMorphBorder.staticShape(shape),
                              ),
                              child: Center(
                                child: Text(
                                  '${idx + 1}',
                                  style: theme.textTheme.titleSmall?.copyWith(
                                    color: tones.onContainer,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            item.$2,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: scheme.onSurface,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      );
                    },
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTriggerSelector(
    BuildContext context,
    ExpressiveThemeController ctrl,
  ) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '随机触发时机',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            ctrl.shapeTrigger.description,
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final trigger in ExpressiveShapeTrigger.values)
                ChoiceChip(
                  label: Text(trigger.label),
                  selected: ctrl.shapeTrigger == trigger,
                  showCheckmark: false,
                  onSelected: (_) {
                    HapticFeedback.selectionClick();
                    ctrl.setShapeTrigger(trigger);
                  },
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTimedSlider(
    BuildContext context,
    ExpressiveThemeController ctrl,
  ) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      child: Row(
        children: [
          Text('定时轮换间隔', style: theme.textTheme.titleSmall),
          Expanded(
            child: Slider(
              value: ctrl.timedIntervalSeconds.toDouble(),
              min: 10,
              max: 300,
              divisions: 29,
              label: '${ctrl.timedIntervalSeconds}s',
              onChanged: (v) => ctrl.setTimedIntervalSeconds(v.round()),
            ),
          ),
          Text(
            '${ctrl.timedIntervalSeconds} 秒',
            style: theme.textTheme.labelMedium,
          ),
        ],
      ),
    );
  }

  Widget _buildShapeGallery(
    BuildContext context,
    ExpressiveThemeController ctrl,
  ) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '35 种原生 Expressive 形状库（基准 Hero 形状）',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 62,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: ExpressiveButtonShape.values.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final shape = ExpressiveButtonShape.values[index];
                final selected = ctrl.fixedHeroShape == shape;
                return InkWell(
                  borderRadius: ExpressiveShapeTokens.radiusMd,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    ctrl.setFixedHeroShape(shape);
                  },
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: 40,
                        height: 40,
                        child: DecoratedBox(
                          decoration: ShapeDecoration(
                            color: selected
                                ? scheme.primary
                                : scheme.surfaceContainerHighest,
                            shape: ExpressiveMorphBorder.staticShape(shape),
                          ),
                          child: selected
                              ? Center(
                                  child: GlyphIcon(
                                    AppGlyphs.check,
                                    size: 18,
                                    color: scheme.onPrimary,
                                  ),
                                )
                              : null,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        shape.name,
                        style: theme.textTheme.labelSmall?.copyWith(
                          fontSize: 10,
                          color: selected
                              ? scheme.primary
                              : scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRoleSwitch({
    required String title,
    required String subtitle,
    required Glyph icon,
    required ExpressiveShapeRole role,
    required ExpressiveThemeController ctrl,
  }) {
    return SettingGroup.switchTile(
      leading: ExpressiveShapeBadge(
        icon: icon,
        seed: role.index * 13 + 5,
        role: role,
        size: 36,
        tone: expressiveAccentToneForSeed(role.index * 13 + 5),
      ),
      title: title,
      subtitle: subtitle,
      value: ctrl.isRoleEnabled(role),
      onChanged: (v) => ctrl.setRoleEnabled(role, v),
    );
  }
}
