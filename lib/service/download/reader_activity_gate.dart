import 'dart:async';

import 'package:flutter/foundation.dart';

/// 阅读器活跃与滑动状态协调器。
///
/// 当用户在阅读漫画并滑动页面时，协调后台下载让出主线程事件循环、
/// QJS 运行时、CPU/GPU 与磁盘 I/O，减少大量章节后台下载导致的掉帧卡顿：
/// - 阅读页打开期间：下载图片动态并发降至 1，并跳过后台下载侧自动超分；
/// - 用户拖拽/惯性滚动期间：下载 worker 在领取下一张图片前短暂让步，
///   滚动停止后立即恢复（带上限超时防止持续慢滑饿死下载）。
class ReaderActivityGate {
  ReaderActivityGate._();

  static final ReaderActivityGate instance = ReaderActivityGate._();

  int _activeReaderCount = 0;
  bool _isScrolling = false;
  Completer<void>? _scrollIdleCompleter;
  final List<Completer<void>> _readerStateWaiters = <Completer<void>>[];

  /// 当前是否有阅读页处于活跃状态。
  bool get isReaderActive => _activeReaderCount > 0;

  /// 用户当前是否正在阅读页拖拽或惯性滚动。
  bool get isScrolling => _isScrolling;

  /// 阅读页进入时调用（与 [exitReader] 成对）。
  void enterReader() {
    _activeReaderCount += 1;
  }

  /// 阅读页退出时调用。
  void exitReader() {
    if (_activeReaderCount > 0) {
      _activeReaderCount -= 1;
    }
    if (_activeReaderCount == 0) {
      setScrolling(false);
      _notifyReaderStateWaiters();
    }
  }

  /// 更新当前阅读页滚动活跃状态。
  void setScrolling(bool active) {
    final effective = active && isReaderActive;
    if (_isScrolling == effective) return;
    _isScrolling = effective;
    if (!effective) {
      final completer = _scrollIdleCompleter;
      _scrollIdleCompleter = null;
      if (completer != null && !completer.isCompleted) {
        completer.complete();
      }
    }
  }

  /// 阅读期动态并发上限：阅读器活跃时限制为 1，退出后恢复原并发。
  int effectiveDownloadConcurrency(int requestedConcurrency) {
    final clamped = requestedConcurrency < 1 ? 1 : requestedConcurrency;
    return isReaderActive ? 1 : clamped;
  }

  /// 若用户正在滚动阅读页，短暂让步至滚动结束或到达 [maxWait]。
  Future<void> yieldIfScrolling({
    Duration maxWait = const Duration(milliseconds: 280),
  }) async {
    if (!_isScrolling) return;
    final completer = _scrollIdleCompleter ??= Completer<void>();
    try {
      await completer.future.timeout(maxWait);
    } on TimeoutException {
      // 持续慢滑时超时放行，避免后台下载被完全饿死。
    }
  }

  /// 等待阅读器退出或到达 [timeout]（用于高并发 worker 在阅读期休眠让位）。
  Future<void> waitForReaderStateChange({
    Duration timeout = const Duration(milliseconds: 250),
  }) async {
    if (!isReaderActive) return;
    final completer = Completer<void>();
    _readerStateWaiters.add(completer);
    try {
      await completer.future.timeout(timeout);
    } on TimeoutException {
      // 定时醒来复查任务取消或并发状态。
    } finally {
      _readerStateWaiters.remove(completer);
    }
  }

  void _notifyReaderStateWaiters() {
    if (_readerStateWaiters.isEmpty) return;
    final waiters = List<Completer<void>>.from(_readerStateWaiters);
    _readerStateWaiters.clear();
    for (final waiter in waiters) {
      if (!waiter.isCompleted) waiter.complete();
    }
  }

  @visibleForTesting
  void reset() {
    _activeReaderCount = 0;
    _isScrolling = false;
    final completer = _scrollIdleCompleter;
    _scrollIdleCompleter = null;
    if (completer != null && !completer.isCompleted) {
      completer.complete();
    }
    _notifyReaderStateWaiters();
  }
}
