import 'package:flutter/widgets.dart';
import 'package:zephyr/workspace/widgets/swimlane/two_finger_lane_swipe.dart';

/// Touch presentation of the existing lanes. The selected lane is controlled
/// by the workspace, not by scroll callbacks or a second layout state.
class PagedSwimlaneViewport extends StatefulWidget {
  const PagedSwimlaneViewport({
    super.key,
    required this.laneIds,
    required this.activeIndex,
    required this.onSwipe,
    required this.laneBuilder,
    this.preloadLaneId,
  });

  final List<String> laneIds;
  final int activeIndex;
  final String? preloadLaneId;
  final bool Function(int step) onSwipe;
  final Widget Function(String laneId) laneBuilder;

  @override
  State<PagedSwimlaneViewport> createState() => _PagedSwimlaneViewportState();
}

class _PagedSwimlaneViewportState extends State<PagedSwimlaneViewport> {
  late final _controller = PageController(
    initialPage: widget.activeIndex,
    keepPage: false,
  );

  @override
  void didUpdateWidget(covariant PagedSwimlaneViewport oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.activeIndex == oldWidget.activeIndex) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_controller.hasClients) return;
      final next = widget.activeIndex;
      final current = _controller.page ?? next.toDouble();
      if (MediaQuery.disableAnimationsOf(context) ||
          (current - next).abs() > 1) {
        _controller.jumpToPage(next);
      } else {
        _controller.animateToPage(
          next,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
        );
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final preloadIndex = widget.laneIds.indexOf(widget.preloadLaneId ?? '');
    final cachePages = preloadIndex < 0
        ? 0.0
        : (preloadIndex - widget.activeIndex).abs().toDouble();
    return TwoFingerLaneSwipe(
      onSwipe: widget.onSwipe,
      child: PageView.builder(
        controller: _controller,
        // Lay out the reader before visiting it. ExcludeFocus still prevents
        // the offscreen lane from taking focus or handling keyboard input.
        allowImplicitScrolling: cachePages > 0,
        scrollCacheExtent: ScrollCacheExtent.viewport(cachePages),
        // One finger always belongs to the current lane.
        physics: const NeverScrollableScrollPhysics(),
        itemCount: widget.laneIds.length,
        findChildIndexCallback: (key) {
          final index = widget.laneIds.indexOf((key as ValueKey<String>).value);
          return index < 0 ? null : index;
        },
        itemBuilder: (context, index) {
          final id = widget.laneIds[index];
          final active = widget.activeIndex == index;
          return _RetainedLane(
            key: ValueKey(id),
            child: ExcludeFocus(
              excluding: !active,
              child: TickerMode(enabled: active, child: widget.laneBuilder(id)),
            ),
          );
        },
      ),
    );
  }
}

/// Preserve reader sessions, panel navigators and scroll positions between
/// page visits, even when PageView removes their render boxes from layout.
class _RetainedLane extends StatefulWidget {
  const _RetainedLane({super.key, required this.child});

  final Widget child;

  @override
  State<_RetainedLane> createState() => _RetainedLaneState();
}

class _RetainedLaneState extends State<_RetainedLane>
    with AutomaticKeepAliveClientMixin<_RetainedLane> {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}
