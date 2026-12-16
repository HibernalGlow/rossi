import 'package:flutter/gestures.dart' show kPrimaryButton, kTouchSlop;
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/ui/theme/calm_theme.dart';

enum CalmButtonVariant { primary, tonal, secondary, ghost, danger }

enum CalmButtonSize { xs, sm, md }

/// 在手指落下时收缩；短点也走完按下阶段，长按则停留到释放。
/// 只观察指针，不与按钮、滚动或拖拽的手势识别器竞争。
class CalmPressFeedback extends StatefulWidget {
  const CalmPressFeedback({
    super.key,
    required this.child,
    this.enabled = true,
    this.pressedScale = standardScale,
  }) : assert(pressedScale > 0 && pressedScale <= 1);
  final Widget child;
  final bool enabled;
  final double pressedScale;

  static const double standardScale = 0.90;
  static const double subtleScale = 0.97;

  @override
  State<CalmPressFeedback> createState() => _CalmPressFeedbackState();
}

class _CalmPressFeedbackState extends State<CalmPressFeedback>
    with SingleTickerProviderStateMixin {
  late final _press = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 75),
    reverseDuration: const Duration(milliseconds: 140),
  );
  late final _easedPress = _press.drive(CurveTween(curve: Curves.easeOut));
  int? _pointer;
  Offset _origin = Offset.zero;

  void _cancel() {
    _pointer = null;
    _press.reverse();
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final enabled = widget.enabled && !reduceMotion;
    if (reduceMotion) {
      _pointer = null;
      if (_press.isAnimating || _press.value != 0) _press.reset();
    } else if (!enabled && _pointer != null) {
      _cancel();
    }
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (event) {
        if (!enabled || _pointer != null || event.buttons != kPrimaryButton) {
          return;
        }
        _pointer = event.pointer;
        _origin = event.position;
        _press.forward();
      },
      onPointerMove: (event) {
        if (event.pointer == _pointer &&
            (event.position - _origin).distance > kTouchSlop) {
          _cancel();
        }
      },
      onPointerCancel: (event) {
        if (event.pointer == _pointer) _cancel();
      },
      onPointerUp: (event) {
        if (event.pointer != _pointer) return;
        _pointer = null;
        _press.forward().then((_) {
          if (mounted && _pointer == null) _press.reverse();
        });
      },
      child: ScaleTransition(
        scale: _easedPress.drive(
          Tween<double>(begin: 1, end: widget.pressedScale),
        ),
        child: widget.child,
      ),
    );
  }

  @override
  void dispose() {
    _press.dispose();
    super.dispose();
  }
}

/// 轻盈胶囊按钮：5 种语义层级 × 3 种尺寸，带轻微按压回弹与加载态。
class CalmButton extends StatefulWidget {
  const CalmButton({
    super.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.trailingIcon,
    this.variant = CalmButtonVariant.secondary,
    this.size = CalmButtonSize.sm,
    this.loading = false,
    this.loadingTransition,
    this.expand = false,
    this.pressedScale = CalmPressFeedback.subtleScale,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final IconData? trailingIcon;
  final CalmButtonVariant variant;
  final CalmButtonSize size;
  final bool loading;

  /// 原位过渡加载时的中性底色和图标。
  final Animation<double>? loadingTransition;
  final bool expand;
  final double pressedScale;

  @override
  State<CalmButton> createState() => _CalmButtonState();
}

class _CalmButtonState extends State<CalmButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final transition = widget.loadingTransition;
    if (transition == null) return _buildButton(context);
    return AnimatedBuilder(
      animation: transition,
      builder: (context, _) => _buildButton(context, transition.value),
    );
  }

  Widget _buildButton(BuildContext context, [double? progress]) {
    final c = context.calm;
    final m = context.calmMetrics;
    final enabled = widget.onPressed != null && !widget.loading;

    final (height, hPad, fontSize, iconSize) = switch (widget.size) {
      CalmButtonSize.xs => (
        m.buttonXsHeight,
        m.buttonXsHPad,
        m.buttonXsFont,
        m.buttonXsIcon,
      ),
      CalmButtonSize.sm => (
        m.buttonSmHeight,
        m.buttonSmHPad,
        m.bodyCompact,
        m.buttonSmIcon,
      ),
      CalmButtonSize.md => (
        m.buttonMdHeight,
        m.buttonMdHPad,
        m.buttonMdFont,
        m.buttonMdIcon,
      ),
    };

    final (bg, fg, shadow) = switch (widget.variant) {
      CalmButtonVariant.primary => (
        _hovered
            ? Color.alphaBlend(Colors.white.withValues(alpha: 0.08), c.accent)
            : c.accent,
        c.accentFg,
        [
          BoxShadow(
            color: c.accentBorder,
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      CalmButtonVariant.tonal => (
        _hovered
            ? Color.alphaBlend(c.accent.withValues(alpha: 0.06), c.accentSoft)
            : c.accentSoft,
        c.accent,
        const <BoxShadow>[],
      ),
      CalmButtonVariant.secondary => (
        _hovered ? c.surfaceHover : c.surface2,
        c.text,
        const <BoxShadow>[],
      ),
      CalmButtonVariant.ghost => (
        _hovered ? c.surface2 : c.surface2.withValues(alpha: 0),
        _hovered ? c.text : c.text2,
        const <BoxShadow>[],
      ),
      CalmButtonVariant.danger => (
        _hovered ? c.danger.withValues(alpha: 0.18) : c.dangerSoft,
        c.danger,
        const <BoxShadow>[],
      ),
    };

    final foreground = progress == null
        ? fg
        : Color.lerp(c.text2, fg, progress)!;
    final background = progress == null
        ? bg
        : Color.lerp(
            Color.alphaBlend(c.text.withValues(alpha: .12), c.surface),
            bg,
            progress,
          )!;
    Widget spinner() => SizedBox.square(
      dimension: iconSize,
      child: CircularProgressIndicator(strokeWidth: 1.8, color: foreground),
    );
    final icon = widget.icon == null
        ? null
        : Icon(widget.icon, size: iconSize, color: foreground);
    final child = CalmPressFeedback(
      pressedScale: widget.pressedScale,
      enabled: enabled,
      child: AnimatedOpacity(
        opacity: enabled || progress != null ? 1.0 : 0.42,
        duration: const Duration(milliseconds: 140),
        child: AnimatedContainer(
          duration: progress == null
              ? const Duration(milliseconds: 140)
              : Duration.zero,
          constraints: BoxConstraints(minHeight: height),
          padding: EdgeInsets.symmetric(horizontal: hPad, vertical: 4),
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(999),
            boxShadow: progress == null
                ? (enabled ? shadow : const [])
                : BoxShadow.lerpList(null, shadow, progress),
          ),
          child: Row(
            mainAxisSize: widget.expand ? MainAxisSize.max : MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              if (progress != null && icon != null) ...[
                Stack(
                  alignment: Alignment.center,
                  children: [
                    if (progress < 1)
                      Opacity(opacity: 1 - progress, child: spinner()),
                    if (progress > 0) Opacity(opacity: progress, child: icon),
                  ],
                ),
                const SizedBox(width: 5),
              ] else if (widget.loading) ...[
                spinner(),
                const SizedBox(width: 6),
              ] else if (icon != null) ...[
                icon,
                const SizedBox(width: 5),
              ],
              Text(
                widget.label,
                textHeightBehavior: kCalmTextHeightBehavior,
                strutStyle: calmStrut(fontSize),
                style: TextStyle(
                  fontSize: fontSize,
                  fontWeight: FontWeight.w500,
                  color: foreground,
                  height: 1.2,
                  leadingDistribution: TextLeadingDistribution.even,
                ),
              ),
              if (widget.trailingIcon != null) ...[
                const SizedBox(width: 4),
                Icon(widget.trailingIcon, size: iconSize, color: fg),
              ],
            ],
          ),
        ),
      ),
    );

    return MouseRegion(
      cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: enabled ? widget.onPressed : null,
        child: child,
      ),
    );
  }
}

/// 轻盈图标按钮（默认圆形浅底；`ghost: true` 时静息透明、悬停显底，适合卡片工具条）。
class CalmIconButton extends StatefulWidget {
  const CalmIconButton({
    super.key,
    this.icon,
    this.glyph,
    this.onPressed,
    this.selected = false,
    this.ghost = false,
    this.tooltip,
    this.size,
    this.iconSize,
    this.turns,
    this.loading = false,
  }) : assert((icon == null) != (glyph == null));

  final IconData? icon;
  final Widget? glyph;
  final VoidCallback? onPressed;
  final bool selected;
  final bool ghost;
  final bool loading;
  final String? tooltip;
  final double? size;
  final double? iconSize;

  /// Absolute orientation for state-driven icons, measured in turns.
  final double? turns;

  @override
  State<CalmIconButton> createState() => _CalmIconButtonState();
}

class _CalmIconButtonState extends State<CalmIconButton>
    with SingleTickerProviderStateMixin {
  bool _hovered = false;
  late final _motion = AnimationController.unbounded(
    vsync: this,
    value: widget.turns ?? 0,
  );

  bool get _spins => widget.icon == Icons.refresh_rounded;

  @override
  void didUpdateWidget(CalmIconButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.turns != widget.turns) {
      if (oldWidget.turns == null || widget.turns == null) {
        _motion.value = widget.turns ?? 0;
      } else if (!_motion.isAnimating) {
        _rotateToCurrentState();
      }
    } else if (widget.turns == null &&
        (oldWidget.icon == Icons.refresh_rounded) != _spins) {
      _motion.value = 0;
    }
  }

  void _rotateToCurrentState() {
    final target = widget.turns;
    if (target == null || target == _motion.value) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _motion.value = target;
      return;
    }
    _motion
        .animateTo(
          target,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeInOutCubic,
        )
        .then((_) {
          if (mounted) _rotateToCurrentState();
        });
  }

  void _tap() {
    if (_spins &&
        widget.turns == null &&
        !_motion.isAnimating &&
        !MediaQuery.disableAnimationsOf(context)) {
      _motion.value = 0;
      _motion.animateTo(
        1,
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeInOutCubic,
      );
    }
    widget.onPressed?.call();
  }

  @override
  void dispose() {
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.calm;
    final m = context.calmMetrics;
    final effectiveSize = widget.size ?? m.iconButtonSize;
    final effectiveIconSize = widget.iconSize ?? m.iconButtonIconSize;
    final enabled = widget.onPressed != null && !widget.loading;

    final bg = widget.selected
        ? c.accentSoft
        : _hovered && enabled
        ? (widget.ghost ? c.surface2 : c.surfaceHover)
        : (widget.ghost ? c.surface2.withValues(alpha: 0) : c.surface2);
    final fg = widget.selected
        ? c.accent
        : (_hovered && enabled ? c.text : (widget.ghost ? c.text3 : c.text2));

    final icon = widget.glyph == null
        ? Icon(widget.icon, size: effectiveIconSize, color: fg)
        : IconTheme(
            data: IconThemeData(size: effectiveIconSize, color: fg),
            child: widget.glyph!,
          );
    final rotates = widget.turns != null || _spins;
    final face = AnimatedContainer(
      duration: const Duration(milliseconds: 140),
      width: effectiveSize,
      height: effectiveSize,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(
          widget.ghost ? 8 : effectiveSize / 2,
        ),
      ),
      alignment: Alignment.center,
      child: widget.loading
          ? SizedBox.square(
              dimension: effectiveIconSize,
              child: CircularProgressIndicator(strokeWidth: 2, color: c.accent),
            )
          : rotates
          ? RotationTransition(turns: _motion, child: icon)
          : icon,
    );
    final btn = MouseRegion(
      cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: enabled ? _tap : null,
        child: CalmPressFeedback(enabled: enabled, child: face),
      ),
    );

    if (widget.tooltip != null) {
      return Tooltip(message: widget.tooltip!, child: btn);
    }
    return btn;
  }
}
