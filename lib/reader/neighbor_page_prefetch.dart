import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zephyr/reader/gpu_present_controller.dart';
import 'package:zephyr/reader/page_source.dart';

/// 邻页的「只预取、不上屏」节点。
///
/// 监听 [GpuPresentController] 状态变化实现**事件驱动**预取：
/// 当当前页 `isPresenting` 从 true 变为 false 或呈现器就绪时，
/// 在微任务中立即触发预取，替代旧版每 100 ms 的盲目 Timer 轮询。
class NeighborPagePrefetch extends StatefulWidget {
  const NeighborPagePrefetch({
    super.key,
    required this.source,
    required this.index,
    required this.presenter,
  });

  final PageSource source;
  final int index;
  final GpuPresentController presenter;

  @override
  State<NeighborPagePrefetch> createState() => _NeighborPagePrefetchState();
}

class _NeighborPagePrefetchState extends State<NeighborPagePrefetch> {
  static const int _maxAttempts = 30;
  static const Duration _retryDelay = Duration(milliseconds: 100);

  int _round = 0;
  Size? _target;

  Timer? _retry;
  int _attempts = 0;
  bool _accepted = false;
  bool _inFlight = false;
  bool _waitingForPresentEnd = false;

  @override
  void initState() {
    super.initState();
    widget.presenter.addListener(_onPresenterChanged);
  }

  @override
  void didUpdateWidget(NeighborPagePrefetch oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.presenter, widget.presenter)) {
      oldWidget.presenter.removeListener(_onPresenterChanged);
      widget.presenter.addListener(_onPresenterChanged);
    }
    if (!identical(oldWidget.presenter, widget.presenter) ||
        oldWidget.index != widget.index ||
        !identical(oldWidget.source, widget.source)) {
      _resetRound();
    }
  }

  @override
  void dispose() {
    widget.presenter.removeListener(_onPresenterChanged);
    _retry?.cancel();
    _retry = null;
    super.dispose();
  }

  void _onPresenterChanged() {
    if (!mounted || _accepted || _inFlight) return;
    final Size? size = _target;
    if (size == null) return;
    // 当前页刚完成上屏或呈现器就绪 → 立即在微任务中补发预取，零 100ms 轮询等待。
    if (!widget.presenter.isPresenting &&
        widget.presenter.canPresent &&
        (_waitingForPresentEnd || _retry != null)) {
      _waitingForPresentEnd = false;
      _retry?.cancel();
      _retry = null;
      scheduleMicrotask(() {
        if (mounted && !_accepted && !_inFlight && _target == size) {
          unawaited(_attempt(size));
        }
      });
    }
  }

  void _resetRound() {
    _round++;
    _target = null;
    _attempts = 0;
    _accepted = false;
    _waitingForPresentEnd = false;
    _retry?.cancel();
    _retry = null;
  }

  Future<void> _attempt(Size physicalSize) async {
    if (!mounted || _target != physicalSize || _accepted || _inFlight) {
      return;
    }
    // 当前页正在上屏时先挂起，等呈现器的事件通知立即补发；同时留一条定时重试
    // 作为兜底（呈现器没有发出状态变化时，这一轮也不会就此断掉）。
    if (widget.presenter.isPresenting) {
      _waitingForPresentEnd = true;
      _scheduleRetry();
      return;
    }
    final round = _round;
    _inFlight = true;
    final bool accepted;
    try {
      accepted = await widget.presenter.prepareNeighbor(
        source: widget.source,
        index: widget.index,
        physicalSize: physicalSize,
      );
    } finally {
      _inFlight = false;
    }
    if (!mounted) return;
    if (round != _round) {
      // 新布局的帧回调可能已被旧请求挡住，旧结果也不能替新目标确认成功。
      final latest = _target;
      if (latest != null) unawaited(_attempt(latest));
      return;
    }
    if (accepted) {
      _accepted = true;
      _retry?.cancel();
      _retry = null;
      return;
    }
    _scheduleRetry();
  }

  void _scheduleRetry() {
    if (_attempts >= _maxAttempts) {
      return;
    }
    _attempts++;
    _retry?.cancel();
    _retry = Timer(_retryDelay, () {
      final Size? size = _target;
      if (!mounted || _accepted || size == null) {
        return;
      }
      unawaited(_attempt(size));
    });
  }

  @override
  Widget build(BuildContext context) {
    final double devicePixelRatio = MediaQuery.devicePixelRatioOf(context);
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final size = constraints.biggest * devicePixelRatio;
        if (!size.isFinite || size.isEmpty) {
          if (_target != null) _resetRound();
          return const SizedBox.shrink();
        }
        final physicalSize = Size(
          size.width.roundToDouble(),
          size.height.roundToDouble(),
        );
        if (_target != physicalSize && !physicalSize.isEmpty) {
          _resetRound();
          _target = physicalSize;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) {
              return;
            }
            unawaited(_attempt(physicalSize));
          });
        }
        return const SizedBox.shrink();
      },
    );
  }
}
