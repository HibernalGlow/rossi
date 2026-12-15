import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:venire_design_system/venire_design_system.dart'
    show VenireMotion;
import 'package:zephyr/icons/icons.dart';
import 'package:zephyr/workspace/model/workspace_edge_reveal_effect.dart';
import 'package:zephyr/workspace/model/workspace_reveal_zones.dart';

/// 泳道边缘悬停唤出的悬浮定位层：把 [SwimlaneEdgeRevealIndicator] 贴在
/// 对应边缘（左 / 右），并按 [WorkspaceEdgeRevealEffect.followPointerY]
/// 决定跟随指针高度还是居中停靠在唤出区内。
class SwimlaneEdgeRevealOverlay extends StatelessWidget {
  const SwimlaneEdgeRevealOverlay({
    super.key,
    required this.edge,
    required this.laneTitle,
    required this.effect,
    required this.isArmed,
    required this.progress,
    required this.viewportSize,
    required this.zoneRect,
    this.pointerY,
    this.onTap,
    this.onCustomize,
    this.onHoverChanged,
    this.onPointerDown,
    this.onPointerUpOrCancel,
  });

  final RevealEdge edge;
  final String laneTitle;
  final WorkspaceEdgeRevealEffect effect;
  final bool isArmed;
  final double progress;
  final Size viewportSize;
  final Rect zoneRect;
  final double? pointerY;
  final VoidCallback? onTap;
  final VoidCallback? onCustomize;
  final ValueChanged<bool>? onHoverChanged;
  final VoidCallback? onPointerDown;
  final VoidCallback? onPointerUpOrCancel;

  @override
  Widget build(BuildContext context) {
    if (!effect.isVisible) return const SizedBox.shrink();
    final isLeft = edge == RevealEdge.left;
    final indicatorHeight = _estimatedHeight(effect, zoneRect.height);
    final rawCenterY = effect.followPointerY && pointerY != null
        ? pointerY!
        : zoneRect.center.dy;
    final minCenterY = math.min(
      viewportSize.height / 2,
      math.max(indicatorHeight / 2 + 8, zoneRect.top + indicatorHeight / 2),
    );
    final maxCenterY = math.max(
      minCenterY,
      math.min(
        viewportSize.height - indicatorHeight / 2 - 8,
        zoneRect.bottom - indicatorHeight / 2,
      ),
    );
    final centerY = rawCenterY.clamp(minCenterY, maxCenterY).toDouble();
    final top = (centerY - indicatorHeight / 2)
        .clamp(0.0, math.max(0.0, viewportSize.height - indicatorHeight))
        .toDouble();

    final edgeInset = switch (effect.style) {
      EdgeRevealEffectStyle.edgeBar => 4.0,
      EdgeRevealEffectStyle.pill || EdgeRevealEffectStyle.ring => 10.0,
      EdgeRevealEffectStyle.none => 0.0,
    };

    return Positioned(
      key: ValueKey<String>('edge-reveal-overlay-${edge.name}'),
      left: isLeft ? edgeInset : null,
      right: isLeft ? null : edgeInset,
      top: top,
      child: SwimlaneEdgeRevealIndicator(
        edge: edge,
        laneTitle: laneTitle,
        effect: effect,
        isArmed: isArmed,
        progress: progress,
        maxBarHeight: math.max(56.0, zoneRect.height - 16),
        onTap: effect.clickToSwitch ? onTap : null,
        onCustomize: onCustomize,
        onHoverChanged: onHoverChanged,
        onPointerDown: onPointerDown,
        onPointerUpOrCancel: onPointerUpOrCancel,
      ),
    );
  }

  static double _estimatedHeight(
    WorkspaceEdgeRevealEffect effect,
    double zoneHeight,
  ) {
    return switch (effect.style) {
      EdgeRevealEffectStyle.pill => switch (effect.size) {
        EdgeRevealEffectSize.compact => 44,
        EdgeRevealEffectSize.standard => 48,
        EdgeRevealEffectSize.large => 56,
      },
      EdgeRevealEffectStyle.ring => switch (effect.size) {
        EdgeRevealEffectSize.compact => 44,
        EdgeRevealEffectSize.standard => 52,
        EdgeRevealEffectSize.large => 60,
      },
      EdgeRevealEffectStyle.edgeBar => math.min(
        math.max(56.0, zoneHeight - 16),
        switch (effect.size) {
          EdgeRevealEffectSize.compact => 96.0,
          EdgeRevealEffectSize.standard => 128.0,
          EdgeRevealEffectSize.large => 164.0,
        },
      ),
      EdgeRevealEffectStyle.none => 0,
    };
  }
}

/// 泳道边缘悬停动效指示器本体（可复用于真实工作区与设置页实时预览）。
///
/// 视觉遵循 Material 3 Expressive：
/// - 语义色来自 `Theme.of(context).colorScheme`，不写死色值；
/// - 临界阻尼滑入（[VenireMotion.fastEffects] / [VenireMotion.fastSpatialCurve]），
///   悬停时**不做**缩放弹跳，避免点击目标漂移；
/// - 尊重 `MediaQuery.disableAnimationsOf(context)`；
/// - 可点击时保持 `>= 44×44` 逻辑像素命中区。
class SwimlaneEdgeRevealIndicator extends StatefulWidget {
  const SwimlaneEdgeRevealIndicator({
    super.key,
    required this.edge,
    required this.laneTitle,
    required this.effect,
    required this.isArmed,
    required this.progress,
    this.maxBarHeight = 164,
    this.onTap,
    this.onCustomize,
    this.onHoverChanged,
    this.onPointerDown,
    this.onPointerUpOrCancel,
  });

  final RevealEdge edge;
  final String laneTitle;
  final WorkspaceEdgeRevealEffect effect;
  final bool isArmed;
  final double progress;
  final double maxBarHeight;
  final VoidCallback? onTap;
  final VoidCallback? onCustomize;
  final ValueChanged<bool>? onHoverChanged;
  final VoidCallback? onPointerDown;
  final VoidCallback? onPointerUpOrCancel;

  @override
  State<SwimlaneEdgeRevealIndicator> createState() =>
      _SwimlaneEdgeRevealIndicatorState();
}

class _SwimlaneEdgeRevealIndicatorState
    extends State<SwimlaneEdgeRevealIndicator> {
  bool _entered = false;
  bool _hovered = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _entered) return;
      setState(() => _entered = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.effect.isVisible) return const SizedBox.shrink();
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    final isLeft = widget.edge == RevealEdge.left;
    final clampedProgress = widget.progress.clamp(0.0, 1.0).toDouble();
    final clickable = widget.onTap != null;

    final body = switch (widget.effect.style) {
      EdgeRevealEffectStyle.pill => _buildPill(
        context,
        isLeft: isLeft,
        progress: clampedProgress,
      ),
      EdgeRevealEffectStyle.edgeBar => _buildEdgeBar(
        context,
        isLeft: isLeft,
        progress: clampedProgress,
      ),
      EdgeRevealEffectStyle.ring => _buildRing(
        context,
        isLeft: isLeft,
        progress: clampedProgress,
      ),
      EdgeRevealEffectStyle.none => const SizedBox.shrink(),
    };

    final slideOffset = reducedMotion || _entered
        ? Offset.zero
        : Offset(isLeft ? -0.35 : 0.35, 0);
    final duration = reducedMotion ? Duration.zero : VenireMotion.fastEffects;

    final animated = AnimatedSlide(
      offset: slideOffset,
      duration: duration,
      curve: VenireMotion.fastSpatialCurve,
      child: AnimatedOpacity(
        opacity: reducedMotion || _entered ? 1.0 : 0.0,
        duration: duration,
        curve: VenireMotion.fastSpatialCurve,
        child: body,
      ),
    );

    return Semantics(
      button: clickable,
      label: widget.laneTitle,
      child: MouseRegion(
        cursor: clickable ? SystemMouseCursors.click : MouseCursor.defer,
        onEnter: (_) {
          if (!_hovered) setState(() => _hovered = true);
          widget.onHoverChanged?.call(true);
        },
        onExit: (_) {
          if (_hovered) setState(() => _hovered = false);
          widget.onHoverChanged?.call(false);
        },
        child: Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: clickable ? (_) => widget.onPointerDown?.call() : null,
          onPointerUp: clickable
              ? (_) => widget.onPointerUpOrCancel?.call()
              : null,
          onPointerCancel: clickable
              ? (_) => widget.onPointerUpOrCancel?.call()
              : null,
          child: GestureDetector(
            key: ValueKey<String>('edge-reveal-trigger-${widget.edge.name}'),
            behavior: HitTestBehavior.opaque,
            onTap: widget.onTap,
            onSecondaryTap: widget.onCustomize,
            child: animated,
          ),
        ),
      ),
    );
  }

  Widget _buildPill(
    BuildContext context, {
    required bool isLeft,
    required double progress,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final (height, iconSize, hPad, fontSize, radius) = switch (widget
        .effect
        .size) {
      EdgeRevealEffectSize.compact => (44.0, 16.0, 12.0, 12.0, 16.0),
      EdgeRevealEffectSize.standard => (48.0, 18.0, 14.0, 13.0, 18.0),
      EdgeRevealEffectSize.large => (56.0, 20.0, 18.0, 14.0, 20.0),
    };

    final showText =
        widget.effect.showLabel && widget.laneTitle.trim().isNotEmpty;
    final borderColor = (widget.isArmed || _hovered)
        ? scheme.primary
        : scheme.outlineVariant;
    final shape = RoundedSuperellipseBorder(
      borderRadius: BorderRadius.circular(radius),
      side: BorderSide(color: borderColor, width: widget.isArmed ? 1.5 : 1.0),
    );
    final chevron = GlyphIcon(
      isLeft ? AppGlyphs.chevronBack : AppGlyphs.chevronForward,
      size: iconSize,
      color: widget.isArmed ? scheme.primary : scheme.onSurface,
    );

    final rowChildren = <Widget>[
      if (isLeft) chevron,
      if (showText) ...[
        if (isLeft) const SizedBox(width: 6),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 120),
          child: Text(
            widget.laneTitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: fontSize,
              fontWeight: FontWeight.w600,
              color: widget.isArmed
                  ? scheme.onPrimaryContainer
                  : scheme.onSurface,
            ),
          ),
        ),
        if (!isLeft) const SizedBox(width: 6),
      ],
      if (!isLeft) chevron,
    ];

    return Material(
      color: scheme.surfaceContainerHigh,
      elevation: 3,
      shadowColor: scheme.shadow.withValues(alpha: 0.24),
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: BoxConstraints(minWidth: height, minHeight: height),
        child: SizedBox(
          height: height,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Positioned.fill(
                child: FractionallySizedBox(
                  alignment: isLeft
                      ? Alignment.centerLeft
                      : Alignment.centerRight,
                  widthFactor: progress,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: scheme.primaryContainer.withValues(alpha: 0.72),
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: 3,
                child: FractionallySizedBox(
                  alignment: isLeft
                      ? Alignment.centerLeft
                      : Alignment.centerRight,
                  widthFactor: progress,
                  child: ColoredBox(color: scheme.primary),
                ),
              ),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: showText ? hPad : 0),
                child: Row(mainAxisSize: MainAxisSize.min, children: rowChildren),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEdgeBar(
    BuildContext context, {
    required bool isLeft,
    required double progress,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final (barWidth, desiredHeight, iconSize) = switch (widget.effect.size) {
      EdgeRevealEffectSize.compact => (8.0, 96.0, 15.0),
      EdgeRevealEffectSize.standard => (10.0, 128.0, 17.0),
      EdgeRevealEffectSize.large => (12.0, 164.0, 19.0),
    };
    final barHeight = math.min(widget.maxBarHeight, desiredHeight);
    final shape = RoundedSuperellipseBorder(
      borderRadius: BorderRadius.circular(barWidth),
      side: BorderSide(
        color: (widget.isArmed || _hovered)
            ? scheme.primary
            : scheme.outlineVariant,
        width: 1.0,
      ),
    );

    final bar = Material(
      color: scheme.surfaceContainerHigh,
      elevation: 2,
      shadowColor: scheme.shadow.withValues(alpha: 0.2),
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        width: barWidth,
        height: barHeight,
        child: Align(
          alignment: Alignment.center,
          child: FractionallySizedBox(
            heightFactor: widget.isArmed ? math.max(0.18, progress) : 0.14,
            widthFactor: 1.0,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: widget.isArmed
                    ? scheme.primary
                    : scheme.primary.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(barWidth),
              ),
            ),
          ),
        ),
      ),
    );

    final badge = DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        shape: BoxShape.circle,
        border: Border.all(
          color: (widget.isArmed || _hovered)
              ? scheme.primary
              : scheme.outlineVariant,
        ),
      ),
      child: SizedBox.square(
        dimension: 28,
        child: Center(
          child: GlyphIcon(
            isLeft ? AppGlyphs.chevronBack : AppGlyphs.chevronForward,
            size: iconSize,
            color: widget.isArmed ? scheme.primary : scheme.onSurface,
          ),
        ),
      ),
    );

    // 命中宽度保证 >= 44px，避免贴边细条难以点击。
    return ConstrainedBox(
      constraints: BoxConstraints(minWidth: 44, minHeight: math.max(44, barHeight)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment:
            isLeft ? MainAxisAlignment.start : MainAxisAlignment.end,
        children: isLeft
            ? [bar, const SizedBox(width: 4), badge]
            : [badge, const SizedBox(width: 4), bar],
      ),
    );
  }

  Widget _buildRing(
    BuildContext context, {
    required bool isLeft,
    required double progress,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final (diameter, iconSize, strokeWidth) = switch (widget.effect.size) {
      EdgeRevealEffectSize.compact => (44.0, 17.0, 3.0),
      EdgeRevealEffectSize.standard => (52.0, 20.0, 3.5),
      EdgeRevealEffectSize.large => (60.0, 23.0, 4.0),
    };

    return Tooltip(
      message: widget.laneTitle,
      waitDuration: const Duration(milliseconds: 500),
      child: Material(
        color: scheme.surfaceContainerHigh,
        elevation: 3,
        shadowColor: scheme.shadow.withValues(alpha: 0.24),
        shape: const CircleBorder(),
        child: SizedBox.square(
          dimension: diameter,
          child: CustomPaint(
            painter: _EdgeRevealRingPainter(
              progress: progress,
              isArmed: widget.isArmed,
              hovered: _hovered,
              trackColor: scheme.outlineVariant.withValues(alpha: 0.55),
              progressColor: scheme.primary,
              strokeWidth: strokeWidth,
            ),
            child: Center(
              child: GlyphIcon(
                isLeft ? AppGlyphs.chevronBack : AppGlyphs.chevronForward,
                size: iconSize,
                color: widget.isArmed ? scheme.primary : scheme.onSurface,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _EdgeRevealRingPainter extends CustomPainter {
  const _EdgeRevealRingPainter({
    required this.progress,
    required this.isArmed,
    required this.hovered,
    required this.trackColor,
    required this.progressColor,
    required this.strokeWidth,
  });

  final double progress;
  final bool isArmed;
  final bool hovered;
  final Color trackColor;
  final Color progressColor;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = math.min(size.width, size.height) / 2 - strokeWidth / 2 - 1;
    final rect = Rect.fromCircle(center: center, radius: radius);

    final trackPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..color = hovered ? progressColor.withValues(alpha: 0.45) : trackColor;
    canvas.drawOval(rect, trackPaint);

    if (progress > 0 || isArmed) {
      final sweep = math.max(0.08, progress) * math.pi * 2;
      final progressPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round
        ..color = progressColor;
      canvas.drawArc(rect, -math.pi / 2, sweep, false, progressPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _EdgeRevealRingPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.isArmed != isArmed ||
      oldDelegate.hovered != hovered ||
      oldDelegate.trackColor != trackColor ||
      oldDelegate.progressColor != progressColor ||
      oldDelegate.strokeWidth != strokeWidth;
}
