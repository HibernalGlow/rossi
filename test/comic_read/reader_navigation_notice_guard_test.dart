import 'package:flutter_test/flutter_test.dart';
import 'package:zephyr/page/comic_read/controller/reader_navigation_notice_guard.dart';

void main() {
  group('ReaderNavigationNoticeOnce & guardReaderChapterNavigation', () {
    test('同作用域相同异常只提示一次，日志每次均记录，成功后重置', () async {
      final notice = ReaderNavigationNoticeOnce();
      final logs = <String>[];
      final toasts = <String>[];
      var failureCleaned = 0;

      Future<void> triggerFail() => guardReaderChapterNavigation(
        'switchChapter',
        () async => throw const FormatException('chapter missing'),
        isMounted: () => true,
        onLog: (op, err, _) => logs.add('$op:$err'),
        formatMessage: (err) => err.toString(),
        onNotify: toasts.add,
        onFailure: () => failureCleaned++,
        notice: notice,
        noticeScope: 'ch-12',
      );

      await triggerFail();
      await triggerFail();

      expect(logs.length, 2);
      expect(failureCleaned, 2);
      expect(toasts.length, 1, reason: '同章同错不应刷屏');

      // 导航成功后清除去重状态
      await guardReaderChapterNavigation(
        'switchChapter',
        () async {},
        isMounted: () => true,
        onLog: (op, err, _) => logs.add('$op:$err'),
        formatMessage: (err) => err.toString(),
        onNotify: toasts.add,
        notice: notice,
        noticeScope: 'ch-12',
        succeeded: () => true,
      );

      await triggerFail();
      expect(toasts.length, 2, reason: '成功恢复后再次失败应重新提示');
    });

    test('页面已卸载时只记日志不弹提示', () async {
      final logs = <String>[];
      final toasts = <String>[];

      await guardReaderChapterNavigation(
        'autoLoad',
        () async => throw Exception('timeout'),
        isMounted: () => false,
        onLog: (op, err, _) => logs.add(op),
        formatMessage: (err) => err.toString(),
        onNotify: toasts.add,
      );

      expect(logs, ['autoLoad']);
      expect(toasts, isEmpty);
    });

    test('编程 Error 照常上抛不被吞掉', () async {
      expect(
        () => guardReaderChapterNavigation(
          'jump',
          () async => throw StateError('programming bug'),
          isMounted: () => true,
          onLog: (_, _, _) {},
          formatMessage: (err) => err.toString(),
          onNotify: (_) {},
        ),
        throwsA(isA<StateError>()),
      );
    });
  });
}
