import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/page/mobile_nav_metrics.dart';
import 'package:zephyr/page/mobile_nav_strip.dart';
import 'package:venire_design_system/venire_design_system.dart';

class MobileTabScaffold extends StatefulWidget {
  const MobileTabScaffold({
    super.key,
    required this.pages,
    required this.items,
    required this.index,
    required this.onChanged,
    required this.exitOnBack,
    this.useLegacyNavBar = false,
  }) : assert(items.length == pages.length);

  final List<Widget> pages;
  final List<CalmNavItem> items;
  final int index;
  final ValueChanged<int> onChanged;
  final bool exitOnBack;
  final bool useLegacyNavBar;

  @override
  State<MobileTabScaffold> createState() => _MobileTabScaffoldState();
}

class _MobileTabScaffoldState extends State<MobileTabScaffold>
    with SingleTickerProviderStateMixin {
  late final _navigators = List.generate(
    widget.pages.length,
    (_) => GlobalKey<NavigatorState>(),
  );
  late final Set<int> _visited = {widget.index};
  late final AnimationController _transition = AnimationController(
    vsync: this,
    duration: kTabScrollDuration,
    value: 1.0,
  );
  late final CurvedAnimation _curved = CurvedAnimation(
    parent: _transition,
    curve: Curves.easeOutCubic,
  );
  int? _outgoingIndex;
  int _slideDirection = 1;

  bool get _instant =>
      eInkInstantRoutes || MediaQuery.disableAnimationsOf(context);

  @override
  void initState() {
    super.initState();
    _transition.addStatusListener((status) {
      if (status == AnimationStatus.completed &&
          _outgoingIndex != null &&
          mounted) {
        setState(() => _outgoingIndex = null);
      }
    });
  }

  @override
  void didUpdateWidget(MobileTabScaffold oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.pages.length != oldWidget.pages.length) {
      _visited.removeWhere((i) => i >= widget.pages.length);
    }
    if (widget.index == oldWidget.index) return;
    _visited.add(widget.index);
    // 墨水屏 / 减弱动画模式直接切换；其余情况无论是相邻还是跨 Tab 切换，
    // 都直接在新旧两个页面间做滑动过渡，不挂载也不经过中间未访问的 Tab。
    if (_instant) {
      _outgoingIndex = null;
      _transition.value = 1.0;
      return;
    }
    _outgoingIndex = oldWidget.index;
    _slideDirection = widget.index > oldWidget.index ? 1 : -1;
    _transition.forward(from: 0);
  }

  void _select(int index) {
    if (index == widget.index) {
      _navigators[index].currentState?.popUntil(
        ModalRoute.withName(Navigator.defaultRouteName),
      );
    } else {
      widget.onChanged(index);
    }
  }

  Future<void> _back() async {
    final index = widget.index;
    final navigator = _navigators[index].currentState;
    if (navigator != null && await navigator.maybePop()) return;
    if (!mounted || index != widget.index) return;
    if (index != 0) {
      widget.onChanged(0);
    } else if (widget.exitOnBack) {
      await SystemNavigator.pop();
    }
  }

  @override
  void dispose() {
    _curved.dispose();
    _transition.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.calm;
    final navInset = widget.useLegacyNavBar
        ? 0.0
        : mobileNavContentInset(context);
    final instant = _instant;
    final rtlSign = Directionality.maybeOf(context) == TextDirection.rtl
        ? -1.0
        : 1.0;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: Scaffold(
        extendBody: !widget.useLegacyNavBar,
        resizeToAvoidBottomInset: false,
        backgroundColor: c.bg,
        body: MobileNavScope(
          contentInset: navInset,
          child: ClipRect(
            child: Stack(
              fit: StackFit.expand,
              children: [
                for (var i = 0; i < widget.pages.length; i++)
                  if (_visited.contains(i))
                    _buildTabPage(index: i, rtlSign: rtlSign),
              ],
            ),
          ),
        ),
        // 仅移动端使用悬浮胶囊 + 高斯模糊底栏；平板/桌面侧栏仍由
        // NavigationBar 的 _buildTabletLayout 负责，保持原样。
        bottomNavigationBar: MediaQuery.withNoTextScaling(
          child: widget.useLegacyNavBar
              ? MobileNavStrip(
                  legacy: true,
                  items: widget.items,
                  currentIndex: widget.index,
                  instant: instant,
                  onTap: _select,
                )
              : _FloatingBottomNavArea(
                  items: widget.items,
                  currentIndex: widget.index,
                  instant: instant,
                  onTap: _select,
                ),
        ),
      ),
    );
  }

  Widget _buildTabPage({required int index, required double rtlSign}) {
    final isCurrent = index == widget.index;
    final isOutgoing = index == _outgoingIndex && _transition.isAnimating;
    final visible = isCurrent || isOutgoing;

    return KeyedSubtree(
      key: ValueKey(index),
      child: Offstage(
        offstage: !visible,
        child: IgnorePointer(
          ignoring: !isCurrent,
          child: ExcludeFocus(
            excluding: !isCurrent,
            child: TickerMode(
              enabled: isCurrent,
              child: AnimatedBuilder(
                animation: _curved,
                child: _TabNavigator(
                  navigatorKey: _navigators[index],
                  child: widget.pages[index],
                ),
                builder: (context, child) {
                  double dx = 0.0;
                  if (_transition.isAnimating && _outgoingIndex != null) {
                    if (isCurrent) {
                      dx = _slideDirection * rtlSign * (1.0 - _curved.value);
                    } else if (isOutgoing) {
                      dx = -_slideDirection * rtlSign * _curved.value;
                    }
                  }
                  return FractionalTranslation(
                    translation: Offset(dx, 0),
                    child: child,
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 移动端底部悬浮胶囊导航栏 + 自上而下的渐隐背景遮罩。
class _FloatingBottomNavArea extends StatelessWidget {
  const _FloatingBottomNavArea({
    required this.items,
    required this.currentIndex,
    required this.instant,
    required this.onTap,
  });

  final List<CalmNavItem> items;
  final int currentIndex;
  final bool instant;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.calm;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final outerRadius = BorderRadius.circular(kMobileNavBarHeight / 2);
    return Stack(
      alignment: Alignment.bottomCenter,
      children: [
        // 底层从上到下的渐隐遮罩：让滚动列表进入底栏区域后自然变淡、变虚，
        // 同时 IgnorePointer 保证不拦截遮罩区域内的页面点击与滑动。
        Positioned.fill(
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: const [0.0, 0.34, 0.70, 1.0],
                  colors: [
                    c.bg.withValues(alpha: 0.0),
                    c.bg.withValues(alpha: 0.38),
                    c.bg.withValues(alpha: 0.80),
                    c.bg.withValues(alpha: 0.96),
                  ],
                ),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(top: kMobileNavScrimTopExtend),
          child: SafeArea(
            top: false,
            minimum: const EdgeInsets.only(bottom: kMobileNavBottomGap),
            child: MediaQuery.removeViewPadding(
              context: context,
              removeBottom: true,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final pillWidth = items.isEmpty
                        ? constraints.maxWidth
                        : math.min(
                            constraints.maxWidth,
                            items.length * kMobileNavSlotMaxWidth + 8,
                          );
                    return Align(
                      alignment: Alignment.center,
                      heightFactor: 1,
                      child: SizedBox(
                        width: pillWidth,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            borderRadius: outerRadius,
                            boxShadow: [
                              BoxShadow(
                                color: c.shadowColor.withValues(
                                  alpha: isDark ? 0.28 : 0.08,
                                ),
                                blurRadius: 22,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: ClipRRect(
                            borderRadius: outerRadius,
                            child: BackdropFilter(
                              filter: ui.ImageFilter.blur(
                                sigmaX: 24,
                                sigmaY: 24,
                              ),
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: c.surface.withValues(
                                    alpha: isDark ? 0.72 : 0.80,
                                  ),
                                  borderRadius: outerRadius,
                                  // 浅色下不使用深色描边，靠柔和投影与磨砂底色区分边缘；
                                  // 暗色下仅保留极微弱的玻璃高光边。
                                  border: isDark
                                      ? Border.all(
                                          color: Colors.white.withValues(
                                            alpha: 0.10,
                                          ),
                                          width: 0.8,
                                        )
                                      : null,
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.all(4),
                                  child: SizedBox(
                                    height: kMobileNavBarHeight - 8,
                                    child: MobileNavStrip(
                                      items: items,
                                      currentIndex: currentIndex,
                                      instant: instant,
                                      onTap: onTap,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// Keep each visited tab's routes, scroll position and local history on return.
class _TabNavigator extends StatefulWidget {
  const _TabNavigator({required this.navigatorKey, required this.child});

  final GlobalKey<NavigatorState> navigatorKey;
  final Widget child;

  @override
  State<_TabNavigator> createState() => _TabNavigatorState();
}

class _TabNavigatorState extends State<_TabNavigator>
    with AutomaticKeepAliveClientMixin {
  late final _heroController = MaterialApp.createMaterialHeroController();

  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    // 页面要延伸到悬浮模糊底栏下面，底栏才有内容可透出；各 tab 的滚动
    // 列表再通过 MobileNavScope 自己留出底部安全距离。
    return MediaQuery.removePadding(
      context: context,
      removeBottom: true,
      child: HeroControllerScope(
        controller: _heroController,
        child: Navigator(
          key: widget.navigatorKey,
          onGenerateRoute: (settings) => MaterialPageRoute<void>(
            settings: settings,
            builder: (_) => widget.child,
          ),
        ),
      ),
    );
  }
}
