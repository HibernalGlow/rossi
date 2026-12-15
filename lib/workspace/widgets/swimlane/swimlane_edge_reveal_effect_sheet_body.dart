import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:venire_design_system/venire_design_system.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/workspace/model/workspace_dwell.dart';
import 'package:zephyr/workspace/model/workspace_edge_reveal_effect.dart';
import 'package:zephyr/workspace/model/workspace_interaction_settings.dart';
import 'package:zephyr/workspace/model/workspace_reveal_zones.dart';
import 'package:zephyr/workspace/widgets/swimlane/swimlane_edge_reveal_indicator.dart';

/// 边缘悬停动效实时自定义面板主体（纯 UI、独立可测、可直接嵌入对比截图与 Sheet）。
class SwimlaneEdgeRevealEffectSheetBody extends StatelessWidget {
  const SwimlaneEdgeRevealEffectSheetBody({
    super.key,
    this.scrollController,
    required this.interaction,
    required this.leftLaneTitle,
    required this.rightLaneTitle,
    required this.onInteractionChanged,
    this.onClose,
  });

  final ScrollController? scrollController;
  final WorkspaceInteractionSettings interaction;
  final String leftLaneTitle;
  final String rightLaneTitle;
  final ValueChanged<WorkspaceInteractionSettings> onInteractionChanged;
  final VoidCallback? onClose;

  static const _delayPresets = <int>[180, 280, 450, 700];

  static const _defaultInteraction = WorkspaceInteractionSettings();

  bool get _isDefault =>
      interaction.edgeRevealEffect == const WorkspaceEdgeRevealEffect() &&
      interaction.edgeRevealDelayMs == _defaultInteraction.edgeRevealDelayMs;

  void _updateEffect(WorkspaceEdgeRevealEffect next) {
    onInteractionChanged(interaction.copyWith(edgeRevealEffect: next));
  }

  void _updateDelay(int ms) {
    onInteractionChanged(interaction.copyWith(edgeRevealDelayMs: ms));
  }

  void _resetDefaults() {
    onInteractionChanged(
      interaction.copyWith(
        edgeRevealEffect: const WorkspaceEdgeRevealEffect(),
        edgeRevealDelayMs: _defaultInteraction.edgeRevealDelayMs,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final effect = interaction.edgeRevealEffect;
    final delayMs = interaction.edgeRevealDelayMs.clamp(100, 1200);

    return ListView(
      key: const ValueKey<String>('swimlane-edge-reveal-customizer-sheet'),
      controller: scrollController,
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
      shrinkWrap: scrollController == null,
      children: [
        // ── 头部：Cookie 徽标 + 标题 + 恢复默认 / 关闭 ──────────────────
        Row(
          children: [
            M3EShapeContainer(
              kind: M3EShapeKind.cookie9Sided,
              width: 36,
              height: 36,
              color: scheme.primaryContainer,
              child: Center(
                child: GlyphIcon(
                  AppGlyphs.sparkle,
                  size: 18,
                  color: scheme.onPrimaryContainer,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    t.settings.edgeRevealEffect,
                    style: textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: scheme.onSurface,
                    ),
                  ),
                  Text(
                    t.settings.edgeRevealEffectLocalSubtitle,
                    style: textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            if (!_isDefault) ...[
              M3EIconButton(
                variant: M3EIconButtonVariant.tonal,
                size: M3EIconButtonSize.sm,
                shape: M3EIconButtonShapeVariant.round,
                tooltip: t.settings.edgeRevealEffectResetDefault,
                onPressed: _resetDefaults,
                icon: const GlyphIcon(AppGlyphs.reset, size: 16),
              ),
              const SizedBox(width: 6),
            ],
            if (onClose != null)
              M3EIconButton(
                variant: M3EIconButtonVariant.tonal,
                size: M3EIconButtonSize.sm,
                shape: M3EIconButtonShapeVariant.round,
                tooltip: t.common.close,
                onPressed: onClose,
                icon: const GlyphIcon(AppGlyphs.close, size: 16),
              ),
          ],
        ),
        const SizedBox(height: 16),

        // ── 实时交互预览舞台 ────────────────────────────────────────────
        VenirePreviewStage(
          title: t.settings.edgeRevealEffectLivePreview,
          subtitle: t.settings.edgeRevealEffectPreviewHint,
          icon: Icons.auto_awesome_rounded,
          framed: true,
          stageMinHeight: 148,
          stagePadding: const EdgeInsets.all(10),
          stage: _LiveEdgeRevealPreviewStage(
            effect: effect,
            delayMs: interaction.edgeRevealDelayMs,
            leftLaneTitle: leftLaneTitle,
            rightLaneTitle: rightLaneTitle,
          ),
        ),
        const SizedBox(height: 18),

        // ── 动效样式 ────────────────────────────────────────────────────
        _SheetSectionLabel(label: t.settings.edgeRevealEffectStyle),
        const SizedBox(height: 8),
        ConnectedButtonGroup.singleSelect<EdgeRevealEffectStyle>(
          selected: effect.style,
          equalWidth: true,
          size: ConnectedButtonSize.s,
          style: ConnectedButtonStyle.tonal,
          onChanged: (style) => _updateEffect(effect.copyWith(style: style)),
          options: [
            ConnectedButtonOption<EdgeRevealEffectStyle>(
              value: EdgeRevealEffectStyle.pill,
              icon: const GlyphIcon(AppGlyphs.cardMedium, size: 16),
              label: Text(t.settings.edgeRevealEffectStylePill),
            ),
            ConnectedButtonOption<EdgeRevealEffectStyle>(
              value: EdgeRevealEffectStyle.edgeBar,
              icon: const GlyphIcon(AppGlyphs.columnsTwo, size: 16),
              label: Text(t.settings.edgeRevealEffectStyleEdgeBar),
            ),
            ConnectedButtonOption<EdgeRevealEffectStyle>(
              value: EdgeRevealEffectStyle.ring,
              icon: const GlyphIcon(AppGlyphs.target, size: 16),
              label: Text(t.settings.edgeRevealEffectStyleRing),
            ),
            ConnectedButtonOption<EdgeRevealEffectStyle>(
              value: EdgeRevealEffectStyle.none,
              icon: const GlyphIcon(AppGlyphs.eyeOff, size: 16),
              label: Text(t.settings.edgeRevealEffectStyleNone),
            ),
          ],
        ),

        if (effect.isVisible) ...[
          const SizedBox(height: 16),

          // ── 动效尺寸 ──────────────────────────────────────────────────
          _SheetSectionLabel(label: t.settings.edgeRevealEffectSize),
          const SizedBox(height: 8),
          ConnectedButtonGroup.singleSelect<EdgeRevealEffectSize>(
            selected: effect.size,
            equalWidth: true,
            size: ConnectedButtonSize.s,
            style: ConnectedButtonStyle.tonal,
            onChanged: (size) => _updateEffect(effect.copyWith(size: size)),
            options: [
              ConnectedButtonOption<EdgeRevealEffectSize>(
                value: EdgeRevealEffectSize.compact,
                label: Text(t.settings.edgeRevealEffectSizeCompact),
              ),
              ConnectedButtonOption<EdgeRevealEffectSize>(
                value: EdgeRevealEffectSize.standard,
                label: Text(t.settings.edgeRevealEffectSizeStandard),
              ),
              ConnectedButtonOption<EdgeRevealEffectSize>(
                value: EdgeRevealEffectSize.large,
                label: Text(t.settings.edgeRevealEffectSizeLarge),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // ── 交互行为开关 ──────────────────────────────────────────────
          _SheetSectionLabel(label: t.settings.edgeRevealEffectBehaviorSection),
          const SizedBox(height: 8),
          Container(
            decoration: BoxDecoration(
              color: scheme.surfaceContainerLow,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: scheme.outlineVariant.withValues(alpha: 0.45),
              ),
            ),
            child: Column(
              children: [
                _SheetSwitchRow(
                  icon: AppGlyphs.mouse,
                  title: t.settings.edgeRevealEffectClickToSwitch,
                  subtitle: t.settings.edgeRevealEffectClickToSwitchSubtitle,
                  value: effect.clickToSwitch,
                  onChanged: (v) =>
                      _updateEffect(effect.copyWith(clickToSwitch: v)),
                ),
                Divider(
                  height: 1,
                  indent: 48,
                  color: scheme.outlineVariant.withValues(alpha: 0.35),
                ),
                _SheetSwitchRow(
                  icon: AppGlyphs.alignVerticalCenter,
                  title: t.settings.edgeRevealEffectFollowPointer,
                  subtitle: t.settings.edgeRevealEffectFollowPointerSubtitle,
                  value: effect.followPointerY,
                  onChanged: (v) =>
                      _updateEffect(effect.copyWith(followPointerY: v)),
                ),
                if (effect.style == EdgeRevealEffectStyle.pill) ...[
                  Divider(
                    height: 1,
                    indent: 48,
                    color: scheme.outlineVariant.withValues(alpha: 0.35),
                  ),
                  _SheetSwitchRow(
                    icon: AppGlyphs.info,
                    title: t.settings.edgeRevealEffectShowLabel,
                    subtitle: t.settings.edgeRevealEffectShowLabelSubtitle,
                    value: effect.showLabel,
                    onChanged: (v) =>
                        _updateEffect(effect.copyWith(showLabel: v)),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),

          // ── 驻留延时调节 ──────────────────────────────────────────────
          Row(
            children: [
              _SheetSectionLabel(
                label: t.settings.edgeRevealEffectTimingSection,
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 3,
                ),
                decoration: BoxDecoration(
                  color: scheme.secondaryContainer,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '${interaction.edgeRevealDelayMs} ms',
                  style: textTheme.labelMedium?.copyWith(
                    color: scheme.onSecondaryContainer,
                    fontWeight: FontWeight.w600,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerLow,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: scheme.outlineVariant.withValues(alpha: 0.45),
              ),
            ),
            child: Column(
              children: [
                M3ESlider(
                  value: delayMs.toDouble(),
                  min: 100,
                  max: 1200,
                  divisions: 22,
                  onChanged: (v) => _updateDelay((v / 50).round() * 50),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    for (var i = 0; i < _delayPresets.length; i++) ...[
                      if (i > 0) const SizedBox(width: 6),
                      Expanded(
                        child: _DelayPresetPill(
                          ms: _delayPresets[i],
                          selected:
                              interaction.edgeRevealDelayMs == _delayPresets[i],
                          onTap: () => _updateDelay(_delayPresets[i]),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _SheetSectionLabel extends StatelessWidget {
  const _SheetSectionLabel({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Text(
      label,
      style: Theme.of(context).textTheme.labelLarge?.copyWith(
        color: scheme.onSurfaceVariant,
        fontWeight: FontWeight.w600,
      ),
    );
  }
}

class _SheetSwitchRow extends StatelessWidget {
  const _SheetSwitchRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final Glyph icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: () => onChanged(!value),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            GlyphIcon(icon, size: 18, color: scheme.onSurfaceVariant),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: scheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            M3ESwitch(value: value, onChanged: onChanged),
          ],
        ),
      ),
    );
  }
}

class _DelayPresetPill extends StatelessWidget {
  const _DelayPresetPill({
    required this.ms,
    required this.selected,
    required this.onTap,
  });

  final int ms;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: onTap,
      child: AnimatedContainer(
        duration: VenireMotion.fastEffects,
        curve: VenireMotion.fastSpatialCurve,
        padding: const EdgeInsets.symmetric(vertical: 6),
        decoration: BoxDecoration(
          color: selected
              ? scheme.primaryContainer
              : scheme.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected
                ? scheme.primary
                : scheme.outlineVariant.withValues(alpha: 0.45),
          ),
        ),
        alignment: Alignment.center,
        child: Text(
          '${ms}ms',
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
            color: selected
                ? scheme.onPrimaryContainer
                : scheme.onSurfaceVariant,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ),
    );
  }
}

/// 实时交互预览舞台：
/// - 默认在左边缘展示静态示例态（62% 驻留进度），改样式/尺寸/文字即刻可见；
/// - 鼠标悬停到左右两侧唤出区时切换为真实驻留进度追踪；
/// - 点击动效可现场验证「点击立即切换」。
class _LiveEdgeRevealPreviewStage extends StatefulWidget {
  const _LiveEdgeRevealPreviewStage({
    required this.effect,
    required this.delayMs,
    required this.leftLaneTitle,
    required this.rightLaneTitle,
  });

  final WorkspaceEdgeRevealEffect effect;
  final int delayMs;
  final String leftLaneTitle;
  final String rightLaneTitle;

  @override
  State<_LiveEdgeRevealPreviewStage> createState() =>
      _LiveEdgeRevealPreviewStageState();
}

class _LiveEdgeRevealPreviewStageState
    extends State<_LiveEdgeRevealPreviewStage> {
  final Stopwatch _clock = Stopwatch()..start();
  final WorkspaceDwell _dwell = WorkspaceDwell();
  Timer? _ticker;
  Timer? _feedbackTimer;

  RevealEdge? _activeEdge;
  double? _pointerY;
  bool _armed = false;
  double _progress = 0.0;
  bool _hoveringIndicator = false;
  String? _switchedBanner;

  @override
  void dispose() {
    _ticker?.cancel();
    _feedbackTimer?.cancel();
    super.dispose();
  }

  void _ensureTicker() {
    _ticker ??= Timer.periodic(const Duration(milliseconds: 16), (_) {
      if (!mounted) return;
      final now = _clock.elapsedMilliseconds;
      final fired = _dwell.takeDue(now);
      if (fired != null) {
        _triggerSwitch(fired);
        return;
      }
      if (!_dwell.isPending) {
        _ticker?.cancel();
        _ticker = null;
        return;
      }
      final nextArmed = _dwell.isArmed(now);
      final nextProgress = _dwell.progress(now);
      if (nextArmed != _armed || (nextProgress - _progress).abs() >= 0.015) {
        setState(() {
          _armed = nextArmed;
          _progress = nextProgress;
        });
      }
    });
  }

  void _triggerSwitch(String laneTitle) {
    _dwell.cancel();
    _ticker?.cancel();
    _ticker = null;
    _feedbackTimer?.cancel();
    setState(() {
      _activeEdge = null;
      _pointerY = null;
      _armed = false;
      _progress = 0.0;
      _hoveringIndicator = false;
      _switchedBanner = t.settings.edgeRevealEffectPreviewSwitched(
        lane: laneTitle,
      );
    });
    _feedbackTimer = Timer(const Duration(milliseconds: 1400), () {
      if (!mounted) return;
      setState(() => _switchedBanner = null);
    });
  }

  void _onHover(PointerEvent event, Size size) {
    final now = _clock.elapsedMilliseconds;
    _dwell.noteMotion(now);
    final x = event.localPosition.dx;
    final y = event.localPosition.dy;
    final zoneWidth = (size.width * 0.22).clamp(48.0, 92.0);
    final edge = x <= zoneWidth
        ? RevealEdge.left
        : (x >= size.width - zoneWidth ? RevealEdge.right : null);

    if (edge != null) {
      final title = edge == RevealEdge.left
          ? widget.leftLaneTitle
          : widget.rightLaneTitle;
      _dwell.enter(title, nowMs: now, delayMs: widget.delayMs);
      setState(() {
        _activeEdge = edge;
        _pointerY = _hoveringIndicator ? (_pointerY ?? y) : y;
        _armed = _dwell.isArmed(now);
        _progress = _dwell.progress(now);
      });
      _ensureTicker();
      return;
    }

    if (_hoveringIndicator && _activeEdge != null) {
      _ensureTicker();
      return;
    }

    if (_activeEdge != null || _dwell.isPending) {
      _dwell.cancel();
      _ticker?.cancel();
      _ticker = null;
      setState(() {
        _activeEdge = null;
        _pointerY = null;
        _armed = false;
        _progress = 0.0;
      });
    }
  }

  void _onExit() {
    _dwell.cancel();
    _ticker?.cancel();
    _ticker = null;
    setState(() {
      _activeEdge = null;
      _pointerY = null;
      _armed = false;
      _progress = 0.0;
      _hoveringIndicator = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return SizedBox(
      height: 132,
      width: double.infinity,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final size = Size(constraints.maxWidth, constraints.maxHeight);
          final zoneW = (size.width * 0.22).clamp(48.0, 92.0);
          final previewEdge = _activeEdge ?? RevealEdge.left;
          final isLiveHover = _activeEdge != null;
          final showIndicator =
              widget.effect.isVisible && _switchedBanner == null;

          final zoneRect = previewEdge == RevealEdge.left
              ? Rect.fromLTWH(0, 8, zoneW, size.height - 16)
              : Rect.fromLTWH(size.width - zoneW, 8, zoneW, size.height - 16);
          final targetTitle = previewEdge == RevealEdge.left
              ? widget.leftLaneTitle
              : widget.rightLaneTitle;

          return ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: scheme.surfaceContainerLowest,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: scheme.outlineVariant.withValues(alpha: 0.5),
                ),
              ),
              child: MouseRegion(
                onHover: (e) => _onHover(e, size),
                onExit: (_) => _onExit(),
                child: Stack(
                  children: [
                    // 左右感应带底纹
                    Positioned(
                      left: 0,
                      top: 0,
                      bottom: 0,
                      width: zoneW,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: scheme.primary.withValues(
                            alpha: previewEdge == RevealEdge.left && isLiveHover
                                ? 0.14
                                : 0.06,
                          ),
                          border: Border(
                            right: BorderSide(
                              color: scheme.primary.withValues(alpha: 0.22),
                            ),
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      right: 0,
                      top: 0,
                      bottom: 0,
                      width: zoneW,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: scheme.primary.withValues(
                            alpha:
                                previewEdge == RevealEdge.right && isLiveHover
                                ? 0.14
                                : 0.06,
                          ),
                          border: Border(
                            left: BorderSide(
                              color: scheme.primary.withValues(alpha: 0.22),
                            ),
                          ),
                        ),
                      ),
                    ),
                    // 中央阅读器示意标签
                    Center(
                      child: Padding(
                        padding: EdgeInsets.symmetric(horizontal: zoneW + 12),
                        child: _switchedBanner != null
                            ? Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: scheme.primaryContainer,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  _switchedBanner!,
                                  textAlign: TextAlign.center,
                                  style: textTheme.labelMedium?.copyWith(
                                    color: scheme.onPrimaryContainer,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              )
                            : Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  GlyphIcon(
                                    AppGlyphs.columnsThree,
                                    size: 18,
                                    color: scheme.onSurfaceVariant.withValues(
                                      alpha: 0.7,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    widget.effect.isVisible
                                        ? t.workspace.readerEn
                                        : t.settings.edgeRevealEffectStyleNone,
                                    style: textTheme.labelMedium?.copyWith(
                                      color: scheme.onSurfaceVariant,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                      ),
                    ),
                    if (showIndicator)
                      SwimlaneEdgeRevealOverlay(
                        edge: previewEdge,
                        laneTitle: targetTitle,
                        effect: widget.effect,
                        isArmed: isLiveHover ? _armed : true,
                        progress: isLiveHover ? _progress : 0.62,
                        viewportSize: size,
                        zoneRect: zoneRect,
                        pointerY: isLiveHover ? _pointerY : size.height * 0.5,
                        onTap: () => _triggerSwitch(targetTitle),
                        onHoverChanged: (hovering) =>
                            _hoveringIndicator = hovering,
                      ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
