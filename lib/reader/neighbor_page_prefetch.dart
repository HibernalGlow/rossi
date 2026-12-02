import 'dart:async';

import 'package:flutter/material.dart';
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

  int? _requestedIndex;
  String? _requestedSize;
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
    if (oldWidget.index != widget.index ||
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
    _requestedIndex = null;
    _requestedSize = null;
    _target = null;
    _attempts = 0;
    _accepted = false;
    _waitingForPresentEnd = false;
    _retry?.cancel();
    _retry = null;
  }

  Future<void> _attempt(Size physicalSize) async {
    if (!mounted || _accepted || _inFlight) {
      return;
    }
    // 当前页正在上屏时先挂起，等呈现器的事件通知立即补发；同时留一条定时重试
    // 作为兜底（呈现器没有发出状态变化时，这一轮也不会就此断掉）。
    if (widget.presenter.isPresenting) {
      _waitingForPresentEnd = true;
      _scheduleRetry();
      return;
    }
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
    if (!mounted || _target != physicalSize) {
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
        final Size physicalSize = Size(
          constraints.maxWidth * devicePixelRatio,
          constraints.maxHeight * devicePixelRatio,
        );
        final String sizeKey =
            '${physicalSize.width.round()}x${physicalSize.height.round()}';
        final bool alreadyRequested =
            _requestedIndex == widget.index && _requestedSize == sizeKey;
        if (!alreadyRequested &&
            physicalSize.width >= 1 &&
            physicalSize.height >= 1) {
          _requestedIndex = widget.index;
          _requestedSize = sizeKey;
          _target = physicalSize;
          _attempts = 0;
          _accepted = false;
          _waitingForPresentEnd = false;
          _retry?.cancel();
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
