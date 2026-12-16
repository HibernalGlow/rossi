import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zephyr/main.dart';
import 'package:zephyr/object_box/model.dart';
import 'package:zephyr/provider/comic_follow_provider.dart';
import 'package:zephyr/service/comic_follow/comic_follow_service.dart';

import '../support/comic_fixtures.dart';
import '../test_helper.dart';

const _source = 'provider-test';
const _comicId = 'comic-1';
const _uniqueKey = 'provider-test:comic-1';

ComicFollow _follow({
  int lastCount = 1,
  int detectedCount = 1,
  bool hasUpdate = false,
}) {
  final now = DateTime.utc(2026, 12, 1);
  return ComicFollow(
    uniqueKey: _uniqueKey,
    source: _source,
    comicId: _comicId,
    title: 'Provider comic',
    description: '',
    cover: emptyComicImage,
    creator: emptyComicCreator,
    titleMeta: emptyComicTitleMeta,
    metadata: emptyComicMetadata,
    lastChapterCount: lastCount,
    detectedChapterCount: detectedCount,
    hasUpdate: hasUpdate,
    updateTime: now,
    deleted: false,
    createdAt: now,
    updatedAt: now,
    schemaVersion: 1,
  );
}

ComicChapterReadMark _mark(String chapterId, int order, bool markedRead) {
  return ComicChapterReadMark(
    uniqueKey: '$_uniqueKey:$chapterId',
    source: _source,
    comicId: _comicId,
    chapterId: chapterId,
    chapterOrder: order,
    markedRead: markedRead,
    updatedAt: DateTime.utc(2026, 12, 1),
    deleted: false,
  );
}

void main() {
  setUpAll(TestDatabaseHelper.setUpTestDatabase);
  tearDownAll(TestDatabaseHelper.tearDownTestDatabase);

  late ProviderContainer container;
  late ComicFollowNotifier notifier;
  late List<(int, bool)> notifications;
  ComicFollowDetection? detection;

  setUp(() async {
    await database.follows.removeAll();
    await database.histories.removeAll();
    await database.chapterReadMarks.removeAll();
    notifications = <(int, bool)>[];
    detection = null;
    container = ProviderContainer.test(
      overrides: [
        comicFollowLoadOnCreateProvider.overrideWith((ref) => false),
        comicFollowDetectionCallbackProvider.overrideWith(
          (ref) =>
              (follow) async => detection,
        ),
        comicFollowUpdateCallbackProvider.overrideWith(
          (ref) => (count, {required userInitiated}) async {
            notifications.add((count, userInitiated));
          },
        ),
      ],
    );
    notifier = container.read(comicFollowNotifierProvider.notifier);
  });

  tearDown(() => container.dispose());

  Future<void> loadFollow(ComicFollow follow) async {
    await database.follows.put(follow);
    await notifier.loadFromDatabase();
  }

  test(
    'load and refresh include chapter marks used by unread counts',
    () async {
      final follow = _follow(lastCount: 1, detectedCount: 3, hasUpdate: true);
      await database.follows.put(follow);
      await database.chapterReadMarks.putMany([
        _mark('chapter-2', 2, false),
        _mark('chapter-3', 3, true),
      ]);

      await notifier.loadFromDatabase();
      final loadedMarks = notifier.state.marksFor(follow);
      expect(loadedMarks.keys, {'chapter-2', 'chapter-3'});
      expect(loadedMarks['chapter-2']?.markedRead, isFalse);
      expect(loadedMarks['chapter-2']?.order, 2);
      expect(loadedMarks['chapter-3']?.markedRead, isTrue);
      expect(loadedMarks['chapter-3']?.order, 3);
      expect(notifier.state.unreadChapterCount(follow), 1);

      await database.chapterReadMarks.removeAll();
      await notifier.refreshHistories();
      expect(notifier.state.marksFor(follow), isEmpty);
    },
  );

  test(
    'mark all as read tombstones manual-unread marks and keeps manual-read',
    () async {
      final follow = _follow(lastCount: 1, detectedCount: 3, hasUpdate: true);
      await database.chapterReadMarks.putMany([
        _mark('chapter-2', 2, false),
        _mark('chapter-3', 3, true),
      ]);
      await loadFollow(follow);

      await notifier.markAllAsRead();

      final stateFollow = notifier.state.items.single;
      expect(stateFollow.lastChapterCount, 3);
      expect(notifier.state.unreadChapterCount(stateFollow), 0);
      final marks = await database.chapterReadMarks.getAll();
      expect(
        marks.singleWhere((mark) => mark.chapterId == 'chapter-2').deleted,
        isTrue,
      );
      expect(
        marks.singleWhere((mark) => mark.chapterId == 'chapter-3').deleted,
        isFalse,
      );
      expect(notifier.state.marksFor(stateFollow).keys, {'chapter-3'});
    },
  );

  test(
    'manual update check forwards the user-initiated notification flag',
    () async {
      await loadFollow(_follow());
      detection = const ComicFollowDetection(
        chapterCount: 2,
        latestChapterTitle: 'Chapter 2',
      );

      expect(await notifier.checkUpdates(userInitiated: true), 1);
      expect(notifications, [(1, true)]);
    },
  );

  test(
    'per-item retry also marks its notification as user initiated',
    () async {
      final follow = _follow();
      await loadFollow(follow);
      detection = const ComicFollowDetection(
        chapterCount: 2,
        latestChapterTitle: 'Chapter 2',
      );

      expect(await notifier.checkUpdateForItem(follow), isTrue);
      expect(notifications, [(1, true)]);
    },
  );
}
