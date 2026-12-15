// Rossi 底部 Dock 适配层：委托至 `venire_design_system` 的统一
// `VenireFloatingNavigation`（支持随机系统形状、层叠图标、EnergyUI 光效与
// 着色器动效、多风格底栏），同时保持 `NavigationDock` / `DockedPageScope` /
// `NavigationDockDestination` / `FloatingNavigationBar` 与既有测试 100% 兼容。

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:venire_design_system/venire_design_system.dart';
import 'package:zephyr/icons/icons.dart';

const double _barHeight = 62;
const double _edgeMargin = 14;
const double _labelSize = 11;

class NavigationDockDestination {
  const NavigationDockDestination({
    required this.glyph,
    required this.label,
    this.id,
    this.energyFamily,
    this.layers,
    this.layeredIcon = false,
  });

  final Glyph glyph;
  final String label;
  final String? id;
  final VenireEnergyAccentFamily? energyFamily;
  final VenireNavigationLayers? layers;
  final bool layeredIcon;
}

/// Marks a phone's home page, whose foot the navigation dock holds.
class DockedPageScope extends InheritedWidget {
  const DockedPageScope({
    super.key,
    required this.docked,
    required super.child,
  });

  final bool docked;

  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<DockedPageScope>()?.docked ??
      false;

  @override
  bool updateShouldNotify(DockedPageScope oldWidget) =>
      docked != oldWidget.docked;
}

class NavigationDock extends StatelessWidget {
  const NavigationDock({
    super.key,
    required this.destinations,
    required this.selectedIndex,
    required this.onSelected,
    this.onLongPress,
    this.longPressDuration,
    this.trailing,
    this.style = VenireDockStyle.expressiveFloating,
    this.labelMode = VenireDockLabelMode.selectedOnly,
    this.hubAnchor = VenireDockAnchor.bottomEnd,
    this.reduceMotion = false,
  });

  final List<NavigationDockDestination> destinations;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  /// 按住任一目的地超过长按阈值时触发（用于移动端打开导航自定义）。
  final VoidCallback? onLongPress;

  /// 长按阈值；为 null 时使用系统 [kLongPressTimeout]。
  final Duration? longPressDuration;
  final Widget? trailing;
  final VenireDockStyle style;
  final VenireDockLabelMode labelMode;
  final VenireDockAnchor hubAnchor;
  final bool reduceMotion;

  static bool isDocked(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_DockedMarker>() != null;

  static double heightOf(BuildContext context) {
    return _barHeight +
        MediaQuery.textScalerOf(context).scale(_labelSize) -
        _labelSize;
  }

  static double _bottomMarginOf(BuildContext context) =>
      math.max(_edgeMargin, MediaQuery.paddingOf(context).bottom);

  static double insetOf(BuildContext context) =>
      heightOf(context) + _bottomMarginOf(context);

  @override
  Widget build(BuildContext context) {
    if (destinations.isEmpty) {
      return const SizedBox.shrink();
    }
    final bar = FloatingNavigationBar(
      destinations: destinations,
      selectedIndex: selectedIndex,
      onSelected: onSelected,
      onLongPress: onLongPress,
      longPressDuration: longPressDuration,
      trailing: trailing == null ? null : _DockedMarker(child: trailing!),
      style: style,
      labelMode: labelMode,
      hubAnchor: hubAnchor,
      reduceMotion: reduceMotion,
    );
    return RepaintBoundary(child: bar);
  }
}

class _DockedMarker extends InheritedWidget {
  const _DockedMarker({required super.child});

  @override
  bool updateShouldNotify(_DockedMarker oldWidget) => false;
}

/// 委托至 [VenireFloatingNavigation] 的悬浮底栏，保留零竞技场延迟的长按定制回调。
class FloatingNavigationBar extends StatefulWidget {
  const FloatingNavigationBar({
    super.key,
    required this.destinations,
    required this.selectedIndex,
    required this.onSelected,
    this.onLongPress,
    this.longPressDuration,
    this.trailing,
    this.style = VenireDockStyle.expressiveFloating,
    this.labelMode = VenireDockLabelMode.selectedOnly,
    this.hubAnchor = VenireDockAnchor.bottomEnd,
    this.reduceMotion = false,
  });

  final List<NavigationDockDestination> destinations;
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final VoidCallback? onLongPress;
  final Duration? longPressDuration;
  final Widget? trailing;
  final VenireDockStyle style;
  final VenireDockLabelMode labelMode;
  final VenireDockAnchor hubAnchor;
  final bool reduceMotion;

  @override
  State<FloatingNavigationBar> createState() => _FloatingNavigationBarState();
}

class _FloatingNavigationBarState extends State<FloatingNavigationBar> {
  Timer? _longPressTimer;
  int? _pointer;
  Offset? _downPosition;
  bool _longPressed = false;

  @override
  void dispose() {
    _longPressTimer?.cancel();
    super.dispose();
  }

  void _cancelTimer() {
    _longPressTimer?.cancel();
    _longPressTimer = null;
  }

  void _handlePointerDown(PointerDownEvent event) {
    final onLongPress = widget.onLongPress;
    if (onLongPress == null || _pointer != null) return;
    _pointer = event.pointer;
    _downPosition = event.position;
    _longPressed = false;
    _cancelTimer();
    _longPressTimer = Timer(
      widget.longPressDuration ?? kLongPressTimeout,
      () {
        if (!mounted) return;
        _longPressed = true;
        HapticFeedback.mediumImpact();
        onLongPress();
      },
    );
  }

  void _handlePointerMove(PointerMoveEvent event) {
    if (event.pointer != _pointer || _downPosition == null) return;
    if ((event.position - _downPosition!).distance >= kTouchSlop) {
      _cancelTimer();
    }
  }

  void _handlePointerEnd(PointerEvent event) {
    if (event.pointer != _pointer) return;
    _pointer = null;
    _downPosition = null;
    _cancelTimer();
  }

  @override
  Widget build(BuildContext context) {
    final safeIndex = widget.destinations.isEmpty
        ? null
        : widget.selectedIndex.clamp(0, widget.destinations.length - 1);

    final nav = VenireFloatingNavigation(
      destinations: [
        for (final destination in widget.destinations)
          VenireFloatingDestination(
            label: destination.label,
            icon: GlyphIcon(destination.glyph, size: 22),
            selectedIcon: GlyphIcon(destination.glyph, size: 22, fill: 1.0),
            energyFamily: destination.energyFamily,
            layers: destination.layers,
            layeredIcon: destination.layeredIcon,
          ),
      ],
      selectedIndex: safeIndex,
      onDestinationSelected: (index) {
        if (_longPressed) {
          _longPressed = false;
          return;
        }
        widget.onSelected(index);
      },
      style: widget.style,
      labelMode: widget.labelMode,
      hub: widget.trailing,
      hubAnchor: widget.hubAnchor,
      reduceMotion: widget.reduceMotion,
    );

    if (widget.onLongPress == null) return nav;
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: _handlePointerDown,
      onPointerMove: _handlePointerMove,
      onPointerUp: _handlePointerEnd,
      onPointerCancel: _handlePointerEnd,
      child: nav,
    );
  }
}
