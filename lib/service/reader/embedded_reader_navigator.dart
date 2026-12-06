import 'package:material_ui/material_ui.dart';

/// 为嵌入式 Rossi 阅读器（如 Ptilo 独立全屏 `VenireImageReaderHost`）提供独立的局部路由栈。
///
/// 为什么不能直接复用外层 `VenireApp` 的根 `Navigator`：
/// 1. `VenireApp` 根部是 `flutter/material.dart` 的 `MaterialApp`，根 `Navigator` 之上没有
///    Rossi 的 `material_ui.Theme`、`MaterialUiCompatibilityBridge`、`MotionLevelScope` 与
///    `ThemeShapeScope`，直接推入 `CommonPopupRoute` 会脱离暗色主题与桥接作用域；
/// 2. 局部 `Navigator` 位于 `buildEmbeddedRossiReaderWidget` 内部，阅读设置、右键菜单与
///    对话框都在同一 `Overlay` 与主题作用域内推入/弹出，关闭时不会污染或锁死宿主根路由；
/// 3. 通过 `NavigatorObserver` + 内外双层 `PopScope` 协调返回：
///    - 局部栈内有弹层时，系统返回优先弹出局部弹层；
///    - 局部栈仅剩阅读器根页时，阅读器内部调用 `Navigator.maybePop(innerContext)`（如顶栏返回、
///      打开画师/标签）会自动转发给外层宿主 `Navigator`，顺利退出阅读器回到宿主页面。
class EmbeddedRossiReaderNavigator extends StatefulWidget {
  const EmbeddedRossiReaderNavigator({super.key, required this.child});

  final Widget child;

  @override
  State<EmbeddedRossiReaderNavigator> createState() =>
      _EmbeddedRossiReaderNavigatorState();
}

class _EmbeddedRossiReaderNavigatorState
    extends State<EmbeddedRossiReaderNavigator> {
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>(
    debugLabel: 'embedded-rossi-reader-navigator',
  );
  late final _EmbeddedReaderRouteObserver _observer =
      _EmbeddedReaderRouteObserver(onCanPopChanged: _handleInnerCanPopChanged);

  bool _canPopInner = false;

  void _handleInnerCanPopChanged(bool canPop) {
    if (_canPopInner == canPop || !mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _canPopInner == canPop) return;
      setState(() => _canPopInner = canPop);
    });
  }

  void _popOuterHost(BuildContext hostContext, Object? result) {
    final outerNav = Navigator.maybeOf(hostContext);
    if (outerNav != null && outerNav.canPop()) {
      outerNav.pop(result);
    }
  }

  @override
  Widget build(BuildContext hostContext) {
    return PopScope(
      canPop: !_canPopInner,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        final innerNav = _navigatorKey.currentState;
        if (innerNav != null && innerNav.canPop()) {
          innerNav.maybePop(result);
          return;
        }
        _popOuterHost(hostContext, result);
      },
      child: Navigator(
        key: _navigatorKey,
        observers: [_observer],
        onGenerateRoute: (settings) => MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => PopScope(
            canPop: false,
            onPopInvokedWithResult: (didPop, result) {
              if (didPop) return;
              _popOuterHost(hostContext, result);
            },
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

class _EmbeddedReaderRouteObserver extends NavigatorObserver {
  _EmbeddedReaderRouteObserver({required this.onCanPopChanged});

  final ValueChanged<bool> onCanPopChanged;
  int _routeDepth = 0;

  void _notify() => onCanPopChanged(_routeDepth > 1);

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _routeDepth += 1;
    _notify();
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (_routeDepth > 0) _routeDepth -= 1;
    _notify();
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (_routeDepth > 0) _routeDepth -= 1;
    _notify();
  }
}
