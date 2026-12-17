import 'package:flutter/foundation.dart';

/// 非连续跳转来源（逐页翻页、自动滚动与重排保位不进入跳转历史）。
enum ReaderJumpSource {
  chapterCatalog,
  chapterButton,
  progressSlider,
  jumpPageDialog,
  pageGrid,
  backToStart,
  externalCommand,
}

/// 漫画阅读器会话级跳转落点。
///
/// 仅在当前阅读会话内存中存活，不写入持久化数据库。
@immutable
class ReaderJumpPoint {
  const ReaderJumpPoint({
    required this.chapterOrder,
    required this.pageIndex,
    required this.pageCount,
    this.chapterId,
    this.chapterTitle,
    this.scrollFraction = 0.0,
  });

  final int chapterOrder;
  final String? chapterId;
  final String? chapterTitle;

  /// 0-based 章内页下标。
  final int pageIndex;
  final int pageCount;

  /// 连续条漫模式下的页内偏移 `[0.0, 1.0]`；横翻分页模式恒为 `0.0`。
  final double scrollFraction;

  /// 判是否为同一位置（用于连续重复点击跳转入口时的栈顶去重）。
  bool isSameLocation(ReaderJumpPoint other) {
    if (chapterOrder != other.chapterOrder || pageIndex != other.pageIndex) {
      return false;
    }
    if (chapterId != null &&
        other.chapterId != null &&
        chapterId != other.chapterId) {
      return false;
    }
    return (scrollFraction - other.scrollFraction).abs() < 0.02;
  }

  @override
  bool operator ==(Object other) =>
      other is ReaderJumpPoint &&
      other.chapterOrder == chapterOrder &&
      other.chapterId == chapterId &&
      other.chapterTitle == chapterTitle &&
      other.pageIndex == pageIndex &&
      other.pageCount == pageCount &&
      other.scrollFraction == scrollFraction;

  @override
  int get hashCode => Object.hash(
    chapterOrder,
    chapterId,
    chapterTitle,
    pageIndex,
    pageCount,
    scrollFraction,
  );
}

/// 带来源标注的跳转历史条目。
@immutable
class ReaderJumpEntry {
  const ReaderJumpEntry({required this.point, required this.source});

  final ReaderJumpPoint point;
  final ReaderJumpSource source;
}

/// 会话级非连续跳转历史栈（支持单步/多步返回与前进）。
class ReaderJumpHistory {
  ReaderJumpHistory({this.maxEntries = 32}) : assert(maxEntries > 0);

  final int maxEntries;

  final List<ReaderJumpEntry> _backStack = <ReaderJumpEntry>[];
  final List<ReaderJumpEntry> _forwardStack = <ReaderJumpEntry>[];

  bool get isEmpty => _backStack.isEmpty && _forwardStack.isEmpty;
  bool get canGoBack => _backStack.isNotEmpty;
  bool get canGoForward => _forwardStack.isNotEmpty;

  /// 返回栈（末尾为最近一次出发点）。
  List<ReaderJumpEntry> get backEntries =>
      List<ReaderJumpEntry>.unmodifiable(_backStack);

  /// 前进栈（末尾为最近一次返回前的位置）。
  List<ReaderJumpEntry> get forwardEntries =>
      List<ReaderJumpEntry>.unmodifiable(_forwardStack);

  ReaderJumpPoint? get backTarget =>
      _backStack.isEmpty ? null : _backStack.last.point;

  ReaderJumpPoint? get forwardTarget =>
      _forwardStack.isEmpty ? null : _forwardStack.last.point;

  /// 在非连续跳转动手之前记录出发点；与栈顶同位置时去重，且新跳转清空前进栈。
  void recordDeparture(
    ReaderJumpPoint departure, {
    required ReaderJumpSource source,
  }) {
    _forwardStack.clear();
    if (_backStack.isNotEmpty && _backStack.last.point.isSameLocation(departure)) {
      return;
    }
    _backStack.add(ReaderJumpEntry(point: departure, source: source));
    _trim(_backStack);
  }

  /// 返回 1 步。
  ReaderJumpPoint? goBack(ReaderJumpPoint current) => goBackSteps(current, 1);

  /// 前进 1 步。
  ReaderJumpPoint? goForward(ReaderJumpPoint current) =>
      goForwardSteps(current, 1);

  /// 返回 [steps] 步（面板点击某一条历史时使用）。
  ReaderJumpPoint? goBackSteps(ReaderJumpPoint current, int steps) {
    if (steps <= 0 || _backStack.isEmpty) return null;
    final clamped = steps.clamp(1, _backStack.length);
    var cursor = current;
    ReaderJumpEntry? target;
    for (var i = 0; i < clamped; i++) {
      target = _backStack.removeLast();
      _forwardStack.add(
        ReaderJumpEntry(point: cursor, source: target.source),
      );
      cursor = target.point;
    }
    _trim(_forwardStack);
    return target?.point;
  }

  /// 前进 [steps] 步（面板点击某一条历史时使用）。
  ReaderJumpPoint? goForwardSteps(ReaderJumpPoint current, int steps) {
    if (steps <= 0 || _forwardStack.isEmpty) return null;
    final clamped = steps.clamp(1, _forwardStack.length);
    var cursor = current;
    ReaderJumpEntry? target;
    for (var i = 0; i < clamped; i++) {
      target = _forwardStack.removeLast();
      _backStack.add(
        ReaderJumpEntry(point: cursor, source: target.source),
      );
      cursor = target.point;
    }
    _trim(_backStack);
    return target?.point;
  }

  void clear() {
    _backStack.clear();
    _forwardStack.clear();
  }

  void _trim(List<ReaderJumpEntry> stack) {
    if (stack.length > maxEntries) {
      stack.removeRange(0, stack.length - maxEntries);
    }
  }
}

/// 同话内底栏页码滑块的返回/前进落点刻度（归一化到 `[0.0, 1.0]`）。
@immutable
class ReaderJumpSliderMarks {
  const ReaderJumpSliderMarks({required this.back, required this.forward});

  final List<double> back;
  final List<double> forward;

  bool get isEmpty => back.isEmpty && forward.isEmpty;
}

/// 计算单页在进度条上的归一化位置；[rtl] 为 true 时水平镜像。
double? readerJumpMarkFraction({
  required int pageIndex,
  required int pageCount,
  bool rtl = false,
}) {
  if (pageCount <= 1 || pageIndex < 0 || pageIndex >= pageCount) {
    return null;
  }
  final fraction = (pageIndex / (pageCount - 1)).clamp(0.0, 1.0);
  return rtl ? 1.0 - fraction : fraction;
}

/// 仅提取与当前章节相同的返回/前进落点刻度（跨话落点只在历史面板中显示）。
ReaderJumpSliderMarks computeJumpHistorySliderMarks({
  required ReaderJumpHistory history,
  required int currentChapterOrder,
  required int currentPageCount,
  bool rtl = false,
}) {
  List<double> collect(List<ReaderJumpEntry> entries) {
    final result = <double>[];
    for (final entry in entries) {
      if (entry.point.chapterOrder != currentChapterOrder) continue;
      final fraction = readerJumpMarkFraction(
        pageIndex: entry.point.pageIndex,
        pageCount: currentPageCount,
        rtl: rtl,
      );
      if (fraction != null && !result.any((v) => (v - fraction).abs() < 1e-6)) {
        result.add(fraction);
      }
    }
    return List<double>.unmodifiable(result);
  }

  return ReaderJumpSliderMarks(
    back: collect(history.backEntries),
    forward: collect(history.forwardEntries),
  );
}
