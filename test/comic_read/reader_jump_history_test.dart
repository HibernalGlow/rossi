import 'package:flutter_test/flutter_test.dart';
import 'package:zephyr/page/comic_read/model/reader_jump_history.dart';

void main() {
  ReaderJumpPoint point(
    int page, {
    int chapterOrder = 1,
    int pageCount = 21,
    double scrollFraction = 0.0,
  }) => ReaderJumpPoint(
    chapterOrder: chapterOrder,
    chapterId: 'ch-$chapterOrder',
    chapterTitle: '第 $chapterOrder 话',
    pageIndex: page,
    pageCount: pageCount,
    scrollFraction: scrollFraction,
  );

  group('ReaderJumpHistory 基础栈行为', () {
    test('入栈、单步返回/前进与清空前进栈', () {
      final history = ReaderJumpHistory();
      expect(history.isEmpty, isTrue);

      history.recordDeparture(
        point(2),
        source: ReaderJumpSource.progressSlider,
      );
      history.recordDeparture(point(10), source: ReaderJumpSource.pageGrid);

      expect(history.canGoBack, isTrue);
      expect(history.canGoForward, isFalse);
      expect(history.backTarget, point(10));

      final back1 = history.goBack(point(18));
      expect(back1, point(10));
      expect(history.forwardTarget, point(18));

      final fwd1 = history.goForward(point(10));
      expect(fwd1, point(18));
      expect(history.canGoForward, isFalse);

      // 返回一步后触发新跳转应清空前进栈
      history.goBack(point(18));
      expect(history.canGoForward, isTrue);
      history.recordDeparture(
        point(10),
        source: ReaderJumpSource.jumpPageDialog,
      );
      expect(history.canGoForward, isFalse);
    });

    test('同位置连续出发点自动去重', () {
      final history = ReaderJumpHistory();
      history.recordDeparture(
        point(5, scrollFraction: 0.20),
        source: ReaderJumpSource.progressSlider,
      );
      history.recordDeparture(
        point(5, scrollFraction: 0.21),
        source: ReaderJumpSource.jumpPageDialog,
      );
      expect(history.backEntries.length, 1);
    });

    test('支持多步返回与多步前进并保留中间轨迹', () {
      final history = ReaderJumpHistory();
      history.recordDeparture(point(1), source: ReaderJumpSource.progressSlider);
      history.recordDeparture(point(5), source: ReaderJumpSource.progressSlider);
      history.recordDeparture(point(9), source: ReaderJumpSource.progressSlider);

      final target = history.goBackSteps(point(15), 2);
      expect(target, point(5));
      expect(history.backTarget, point(1));
      expect(history.forwardEntries.map((e) => e.point.pageIndex).toList(), [
        15,
        9,
      ]);

      final restored = history.goForwardSteps(point(5), 2);
      expect(restored, point(15));
      expect(history.canGoForward, isFalse);
      expect(history.backEntries.map((e) => e.point.pageIndex).toList(), [
        1,
        5,
        9,
      ]);
    });

    test('超过容量上限时淘汰最早条目', () {
      final history = ReaderJumpHistory(maxEntries: 3);
      for (var i = 0; i < 5; i++) {
        history.recordDeparture(
          point(i),
          source: ReaderJumpSource.progressSlider,
        );
      }
      expect(history.backEntries.map((e) => e.point.pageIndex).toList(), [
        2,
        3,
        4,
      ]);
    });
  });

  group('同话滑块落点刻度计算', () {
    test('仅包含同话落点、忽略跨话并正确镜像 RTL', () {
      final history = ReaderJumpHistory();
      history.recordDeparture(
        point(0, chapterOrder: 1, pageCount: 21),
        source: ReaderJumpSource.progressSlider,
      );
      history.recordDeparture(
        point(10, chapterOrder: 1, pageCount: 21),
        source: ReaderJumpSource.progressSlider,
      );
      history.recordDeparture(
        point(4, chapterOrder: 2, pageCount: 21),
        source: ReaderJumpSource.chapterCatalog,
      );
      history.goBack(point(20, chapterOrder: 1, pageCount: 21));

      final ltr = computeJumpHistorySliderMarks(
        history: history,
        currentChapterOrder: 1,
        currentPageCount: 21,
        rtl: false,
      );
      expect(ltr.back, [0.0, 0.5]);
      expect(ltr.forward, [1.0]);

      final rtl = computeJumpHistorySliderMarks(
        history: history,
        currentChapterOrder: 1,
        currentPageCount: 21,
        rtl: true,
      );
      expect(rtl.back, [1.0, 0.5]);
      expect(rtl.forward, [0.0]);
    });
  });
}
