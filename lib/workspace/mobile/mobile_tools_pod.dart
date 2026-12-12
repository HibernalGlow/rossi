import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/icons/icons.dart';
import 'package:zephyr/page/setting/real_sr/service/real_sr_book_scope.dart';
import 'package:zephyr/page/setting/real_sr/service/real_sr_settings.dart';
import 'package:zephyr/service/ocr/ocr_settings.dart';
import 'package:zephyr/type/enum.dart';
import 'package:zephyr/widgets/expressive/expressive_shape.dart';
import 'package:zephyr/widgets/motion/action_bubble.dart';
import 'package:zephyr/widgets/motion/expressive_motion.dart';
import 'package:zephyr/widgets/spring_lens/elastic_press.dart';
import 'package:zephyr/workspace/mobile/mobile_workspace_motion.dart';
import 'package:zephyr/workspace/registry/workspace_card_registry.dart';
import 'package:zephyr/workspace/widgets/cards/expressive_widgets.dart';

import 'package:venire_design_system/icons.dart';
import 'package:venire_design_system/venire_design_system.dart' show VenireDivider;

/// 模块 D：轻量级「阅读工具舱」（Quick Pod + 居中悬浮配置卡）。
///
/// 替代旧版把 3 张完整设置卡套娃塞进首页底部的大卡片：
/// - 首页只露 2 列紧凑快捷磁贴（AI 超分辨率 / 画面调节），内置 `M3ESwitch` 一键开关；
/// - 点击卡片本体弹出居中悬浮 MD3 Expressive 窗口，原地复用注册表原卡片（零业务复制）；
/// - 移动端不支持的本地 OCR 翻译不再画灰显大卡占坑，折叠为底部 1 行轻量提示胶囊。
class MobileToolsPod extends StatefulWidget {
  const MobileToolsPod({super.key});

  @override
  State<MobileToolsPod> createState() => _MobileToolsPodState();
}

class _MobileToolsPodState extends State<MobileToolsPod> {
  bool _srGlobalEnabled = false;
  RealSrResolutionThreshold _srThreshold = RealSrResolutionThreshold.p720;

  @override
  void initState() {
    super.initState();
    unawaited(_loadSr());
    RealSrBookScope.changes.addListener(_onSrChanged);
  }

  @override
  void dispose() {
    RealSrBookScope.changes.removeListener(_onSrChanged);
    super.dispose();
  }

  void _onSrChanged() {
    if (mounted) unawaited(_loadSr());
  }

  Future<void> _loadSr() async {
    try {
      final enabled = await RealSrSettings.loadAutoUpscale();
      final threshold = await RealSrSettings.loadResolutionThreshold();
      if (!mounted) return;
      setState(() {
        _srGlobalEnabled = enabled;
        _srThreshold = threshold;
      });
    } catch (_) {}
  }

  Future<void> _toggleSr(bool next) async {
    setState(() => _srGlobalEnabled = next);
    try {
      await RealSrSettings.saveAutoUpscale(next);
    } catch (_) {}
  }

  void _openCardModal(BuildContext context, String cardId) {
    final def = WorkspaceCardRegistry.I.find(cardId);
    if (def == null) return;
    final globalCubit = context.read<GlobalSettingCubit>();
    unawaited(
      showMobileFloatingWorkbenchDialog<void>(
        context: context,
        builder: (dialogContext) => BlocProvider<GlobalSettingCubit>.value(
          value: globalCubit,
          child: _FloatingToolCardHost(def: def),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<GlobalSettingCubit>();
    final readSetting = context.watch<GlobalSettingCubit>().state.readSetting;
    final tuningActive =
        readSetting.readFilterEnabled ||
        readSetting.noAnimation ||
        readSetting.einkOptimization;
    final tuningSummary = _tuningSummary(readSetting);
    final srSummary = _srGlobalEnabled
        ? RealSrSettings.effectiveThreshold(_srThreshold).label
        : t.workspace.notTurnedOn;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        MobileSectionHeader(
          title: t.workspace.readingTools,
          subtitle: t.workspace.toolsStandaloneHint,
        ),
        Row(
          children: [
            Expanded(
              child: _QuickToolTile(
                key: const ValueKey('mobile_tool_pod_sr'),
                title: 'AI 超分辨率',
                subtitle: srSummary,
                icon: AppGlyphs.sparkle,
                shape: ExpressiveButtonShape.sunny,
                tone: ExpressiveTone.primary,
                value: _srGlobalEnabled,
                onChanged: _toggleSr,
                onTapCard: () => _openCardModal(
                  context,
                  WorkspaceCardRegistry.superResolution,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _QuickToolTile(
                key: const ValueKey('mobile_tool_pod_tuning'),
                title: t.workspace.imageTuning,
                subtitle: tuningSummary,
                icon: AppGlyphs.wand,
                shape: ExpressiveButtonShape.clover4Leaf,
                tone: ExpressiveTone.tertiary,
                value: tuningActive,
                onChanged: (next) {
                  cubit.updateReadSetting(
                    (current) => current.copyWith(readFilterEnabled: next),
                  );
                },
                onTapCard: () =>
                    _openCardModal(context, WorkspaceCardRegistry.imageTuning),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (ocrSupportedHere)
          MobileExpressiveBentoTile(
            title: '翻译',
            subtitle: t.workspace.toolsStandaloneHint,
            icon: AppGlyphs.translate,
            shape: ExpressiveButtonShape.gem,
            tone: ExpressiveTone.secondary,
            borderRadius: expressiveCornerMd,
            onTap: () =>
                _openCardModal(context, WorkspaceCardRegistry.translate),
          )
        else
          _DesktopOnlyHintBar(
            label: '翻译',
            hint: t.workspace.desktopOnly,
          ),
      ],
    );
  }

  static String _tuningSummary(ReadSettingState readSetting) {
    final active = <String>[
      if (readSetting.readFilterEnabled) '${readSetting.readFilterOpacityPercent}%',
      if (readSetting.noAnimation) t.workspace.noAnimation,
      if (readSetting.einkOptimization) 'E-Ink',
    ];
    return active.isEmpty ? t.workspace.normalState : active.join(' · ');
  }
}

class _QuickToolTile extends StatelessWidget {
  const _QuickToolTile({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.shape,
    required this.tone,
    required this.value,
    required this.onChanged,
    required this.onTapCard,
  });

  final String title;
  final String subtitle;
  final Glyph icon;
  final ExpressiveButtonShape shape;
  final ExpressiveTone tone;
  final bool value;
  final ValueChanged<bool> onChanged;
  final VoidCallback onTapCard;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final effectiveTone = value ? tone : ExpressiveTone.sunken;
    final tones = expressiveToneColors(scheme, effectiveTone);
    final animate = ExpressiveMotion.isAnimated(context);
    final radius = BorderRadius.circular(value ? 24 : 20);

    final body = AnimatedContainer(
      duration: animate
          ? ExpressiveMotion.duration(context, ExpressiveMotion.effectDuration)
          : Duration.zero,
      curve: Curves.easeOutCubic,
      decoration: BoxDecoration(
        color: tones.container,
        borderRadius: radius,
        border: Border.all(
          color: scheme.outlineVariant.withValues(alpha: value ? 0.35 : 0.22),
          width: 0.6,
        ),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: () {
            HapticFeedback.selectionClick();
            onTapCard();
          },
          borderRadius: radius,
          splashFactory: NoSplash.splashFactory,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    ExpressiveShapeBadge(
                      icon: icon,
                      shape: shape,
                      seed: title.hashCode,
                      size: 36,
                      glyphSize: 18,
                      tone: tone,
                      active: value,
                    ),
                    const Spacer(),
                    M3ESwitch(
                      semanticLabel: title,
                      value: value,
                      selectedIcon: const GlyphIcon(AppGlyphs.check, size: 15),
                      onChanged: (next) {
                        HapticFeedback.selectionClick();
                        onChanged(next);
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: tones.onContainer,
                    fontWeight: FontWeight.w800,
                    fontSize: 13.5,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: tones.onContainer.withValues(alpha: 0.76),
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    return ActionBubbleTarget(
      enabled: !eInkInstantRoutes,
      corner: 22,
      child: ElasticPress(
        enabled: ExpressiveMotion.isElasticPressEnabled(context),
        child: body,
      ),
    );
  }
}

class _DesktopOnlyHintBar extends StatelessWidget {
  const _DesktopOnlyHintBar({required this.label, required this.hint});

  final String label;
  final String hint;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
      decoration: BoxDecoration(
        color: scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          GlyphIcon(
            AppGlyphs.translate,
            size: 16,
            color: scheme.onSurfaceVariant,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              style: theme.textTheme.labelMedium?.copyWith(
                color: scheme.onSurfaceVariant,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          ExpressiveStatusPill(
            text: hint,
            dot: false,
            compact: true,
            tone: ExpressiveTone.neutral,
          ),
        ],
      ),
    );
  }
}

class _FloatingToolCardHost extends StatelessWidget {
  const _FloatingToolCardHost({required this.def});

  final WorkspaceCardDefinition def;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 10, 10),
          child: Row(
            children: [
              ExpressiveShapeBadge(
                icon: def.icon,
                size: 34,
                glyphSize: 17,
                tone: ExpressiveTone.primary,
                active: true,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  def.title,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              IconButton(
                icon: const GlyphIcon(AppGlyphs.close, size: 18),
                tooltip: t.common.close,
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
        ),
        VenireDivider(
          height: 1,
          color: scheme.outlineVariant.withValues(alpha: 0.45),
        ),
        Flexible(
          child: def.builder(
            context,
            WorkspaceCardChrome(
              expanded: true,
              onToggle: () {},
              standalone: true,
              supported: def.supportedHere?.call() ?? true,
              unsupportedHint: def.unsupportedHint,
              widthSpan: def.defaultWidthSpan,
              heightSpan: def.defaultHeightSpan,
            ),
          ),
        ),
      ],
    );
  }
}
