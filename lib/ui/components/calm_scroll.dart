import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart'
    show GestureBinding, PointerDeviceKind, PointerEvent, PointerScrollEvent;
import 'package:flutter/physics.dart' show nearEqual;
import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:flutter/scheduler.dart' show Ticker;
import 'package:material_ui/material_ui.dart';

const Set<TargetPlatform> _kSmoothWheelPlatforms = <TargetPlatform>{
  TargetPlatform.windows,
  TargetPlatform.linux,
  TargetPlatform.macOS,
};

bool get _isSmoothWheelPlatform =>
    !kIsWeb && _kSmoothWheelPlatforms.contains(defaultTargetPlatform);

/// Tracks recent [PointerScrollEvent] metadata before [PointerSignalResolver]
/// dispatches `ScrollPosition.pointerScroll(delta)` so trackpads, macOS
/// inertia / Magic Mouse, and high-resolution free-spin streams pass through
/// without added smoothing lag.
class _WheelSignalTracker {
  _WheelSignalTracker._();

  static final _WheelSignalTracker instance = _WheelSignalTracker._();

  static const Duration _continuousGap = Duration(milliseconds: 45);
  static const double _smallDeltaThreshold = 18.0;

  int _activeCount = 0;
  PointerScrollEvent? _lastEvent;
  int? _lastDevice;
  Duration? _lastEventStamp;
  DateTime? _lastClockTime;
  bool _sawSmallDelta = false;
  bool _inContinuousStream = false;
  bool _lastDecision = true;
  bool? _pendingDecision;

  void retain() {
    if (_activeCount == 0) {
      GestureBinding.instance.pointerRouter.addGlobalRoute(
        _handleGlobalPointer,
      );
    }
    _activeCount++;
  }

  void release() {
    if (_activeCount <= 0) return;
    _activeCount--;
    if (_activeCount == 0) {
      GestureBinding.instance.pointerRouter.removeGlobalRoute(
        _handleGlobalPointer,
      );
      reset();
    }
  }

  void reset() {
    _lastEvent = null;
    _lastDevice = null;
    _lastEventStamp = null;
    _lastClockTime = null;
    _sawSmallDelta = false;
    _inContinuousStream = false;
    _lastDecision = true;
    _pendingDecision = null;
  }

  void _handleGlobalPointer(PointerEvent event) {
    if (event is PointerScrollEvent) {
      record(event);
    }
  }

  bool record(PointerScrollEvent event) {
    if (identical(event, _lastEvent)) {
      return _lastDecision;
    }

    final now = GestureBinding.instance.samplingClock.now();
    final Duration? gap;
    if (_lastDevice == event.device) {
      if (event.timeStamp > Duration.zero &&
          _lastEventStamp != null &&
          _lastEventStamp! > Duration.zero &&
          event.timeStamp >= _lastEventStamp!) {
        gap = event.timeStamp - _lastEventStamp!;
      } else if (_lastClockTime != null) {
        gap = now.difference(_lastClockTime!);
      } else {
        gap = null;
      }
    } else {
      gap = null;
    }

    _lastEvent = event;
    _lastDevice = event.device;
    _lastEventStamp = event.timeStamp;
    _lastClockTime = now;

    if (event.kind != PointerDeviceKind.mouse) {
      _sawSmallDelta = true;
      _inContinuousStream = true;
      _lastDecision = false;
      _pendingDecision = false;
      return false;
    }

    final delta = math.max(
      event.scrollDelta.dx.abs(),
      event.scrollDelta.dy.abs(),
    );
    final isRapid = gap != null && gap <= _continuousGap;
    final isSmall = delta < _smallDeltaThreshold;

    if (!isRapid) {
      _inContinuousStream = false;
      _sawSmallDelta = isSmall;
    } else if (_inContinuousStream || (_sawSmallDelta && isSmall)) {
      _inContinuousStream = true;
      _sawSmallDelta = _sawSmallDelta || isSmall;
    } else if (isSmall) {
      _sawSmallDelta = true;
    }

    final shouldSmooth = !_inContinuousStream && !isSmall;
    _lastDecision = shouldSmooth;
    _pendingDecision = shouldSmooth;
    return shouldSmooth;
  }

  bool consumePendingOrFallback(double delta) {
    final pending = _pendingDecision;
    _pendingDecision = null;
    if (pending != null) return pending;
    return delta.abs() >= _smallDeltaThreshold;
  }
}

/// Preserve Flutter's gesture arbitration, axis modifiers and nested scrollables.
/// Winning desktop scroll positions (Windows, Linux, macOS; excluding Web)
/// smoothly animate discrete mouse-wheel deltas while passing trackpad and
/// continuous high-resolution wheel streams straight through.
class CalmScrollController extends ScrollController {
  CalmScrollController({
    super.initialScrollOffset,
    super.keepScrollOffset,
    super.debugLabel,
    super.onAttach,
    super.onDetach,
  });

  /// Records a [PointerScrollEvent] before manually calling
  /// `position.pointerScroll(delta)` from custom [Listener] handlers.
  static void recordWheelEvent(PointerScrollEvent event) {
    if (_isSmoothWheelPlatform) {
      _WheelSignalTracker.instance.record(event);
    }
  }

  @override
  ScrollPosition createScrollPosition(
    ScrollPhysics physics,
    ScrollContext context,
    ScrollPosition? oldPosition,
  ) {
    if (!_isSmoothWheelPlatform) {
      return super.createScrollPosition(physics, context, oldPosition);
    }
    return _DesktopScrollPosition(
      physics: physics,
      context: context,
      initialPixels: initialScrollOffset,
      keepScrollOffset: keepScrollOffset,
      debugLabel: debugLabel,
      oldPosition: oldPosition,
    );
  }
}

class _SmoothWheelActivity extends ScrollActivity {
  _SmoothWheelActivity(
    super.delegate, {
    required double from,
    required double to,
    required TickerProvider vsync,
  }) : _current = from,
       _target = to {
    _ticker = vsync.createTicker(_onTick);
    unawaited(_ticker.start());
  }

  static const double _followRate = 26.0;
  static const double _settleThreshold = 0.1;

  late final Ticker _ticker;
  double _current;
  double _target;
  Duration _lastElapsed = Duration.zero;
  bool _disposed = false;

  /// Updates the scroll target without restarting the running [Ticker], so
  /// rapid free-spin events arriving faster than VSync never freeze the frame.
  void retarget(double to) {
    if (_disposed) return;
    _target = to;
  }

  void _onTick(Duration elapsed) {
    if (_disposed) return;
    final rawDt = (elapsed - _lastElapsed).inMicroseconds / 1e6;
    _lastElapsed = elapsed;
    if (rawDt <= 0) return;

    final dt = math.min(rawDt, 0.1);
    final remaining = _target - _current;
    if (remaining.abs() <= _settleThreshold) {
      _current = _target;
      delegate.setPixels(_current);
      if (!_disposed) {
        delegate.goBallistic(0.0);
      }
      return;
    }

    final alpha = 1.0 - math.exp(-_followRate * dt);
    final next = _current + remaining * alpha;
    if ((_target - next).abs() <= _settleThreshold) {
      _current = _target;
      delegate.setPixels(_current);
      if (!_disposed) {
        delegate.goBallistic(0.0);
      }
      return;
    }

    _current = next;
    if (delegate.setPixels(_current).abs() >= precisionErrorTolerance) {
      if (!_disposed) {
        delegate.goIdle();
      }
    }
  }

  @override
  void dispatchOverscrollNotification(
    ScrollMetrics metrics,
    BuildContext context,
    double overscroll,
  ) {
    OverscrollNotification(
      metrics: metrics,
      context: context,
      overscroll: overscroll,
      velocity: velocity,
    ).dispatch(context);
  }

  @override
  bool get shouldIgnorePointer => false;

  @override
  bool get isScrolling => true;

  @override
  double get velocity => (_target - _current) * _followRate;

  @override
  void dispose() {
    _disposed = true;
    _ticker.dispose();
    super.dispose();
  }
}

class _DesktopScrollPosition extends ScrollPositionWithSingleContext {
  _DesktopScrollPosition({
    required super.physics,
    required super.context,
    required super.initialPixels,
    super.keepScrollOffset,
    super.debugLabel,
    super.oldPosition,
  }) {
    _WheelSignalTracker.instance.retain();
  }

  double _target = 0;
  _SmoothWheelActivity? _wheelActivity;

  @override
  void pointerScroll(double delta) {
    if (delta == 0 ||
        WidgetsBinding
            .instance
            .platformDispatcher
            .accessibilityFeatures
            .disableAnimations) {
      _wheelActivity = null;
      super.pointerScroll(delta);
      return;
    }

    final shouldSmooth = _WheelSignalTracker.instance.consumePendingOrFallback(
      delta,
    );
    if (!shouldSmooth) {
      _wheelActivity = null;
      super.pointerScroll(delta);
      return;
    }

    final continuing =
        _wheelActivity != null &&
        identical(_wheelActivity, activity) &&
        (_target - pixels).sign == delta.sign;
    final next = (continuing ? _target : pixels) + delta;
    final target = math.min(math.max(next, minScrollExtent), maxScrollExtent);
    if (target == pixels) {
      goIdle();
      return;
    }
    if (continuing && target == _target) return;
    _target = target;
    updateUserScrollDirection(
      delta > 0 ? ScrollDirection.reverse : ScrollDirection.forward,
    );

    if (continuing) {
      _wheelActivity!.retarget(_target);
      return;
    }

    if (nearEqual(_target, pixels, physics.toleranceFor(this).distance)) {
      jumpTo(_target);
      return;
    }

    final wheelActivity = _SmoothWheelActivity(
      this,
      from: pixels,
      to: _target,
      vsync: context.vsync,
    );
    beginActivity(wheelActivity);
    _wheelActivity = identical(activity, wheelActivity) ? wheelActivity : null;
  }

  @override
  void beginActivity(ScrollActivity? newActivity) {
    _wheelActivity = null;
    super.beginActivity(newActivity);
  }

  @override
  void dispose() {
    _wheelActivity = null;
    _WheelSignalTracker.instance.release();
    super.dispose();
  }
}

/// Give an implicit scrollable its own primary controller on desktop platforms
/// (Windows, Linux, macOS; excluding Web) so sibling or tabbed scrollables never
/// share a single [PrimaryScrollController]. Other platforms retain their
/// inherited controller as usual.
extension DesktopWheelList on Widget {
  Widget withDesktopWheel() =>
      _isSmoothWheelPlatform ? _DesktopWheelList(child: this) : this;
}

/// Backwards-compatible alias for [DesktopWheelList.withDesktopWheel].
extension WindowsWheelList on Widget {
  Widget withWindowsWheel() => withDesktopWheel();
}

class _DesktopWheelList extends StatefulWidget {
  const _DesktopWheelList({required this.child});
  final Widget child;

  @override
  State<_DesktopWheelList> createState() => _DesktopWheelListState();
}

class _DesktopWheelListState extends State<_DesktopWheelList> {
  final _controller = CalmScrollController();

  @override
  Widget build(BuildContext context) => PrimaryScrollController(
    controller: _controller,
    automaticallyInheritForPlatforms: _kSmoothWheelPlatforms,
    child: widget.child,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }
}
