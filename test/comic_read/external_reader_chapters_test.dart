import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/cubit/comic_read_preference_cubit.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/page/comic_read/cubit/reader_cubit.dart';
import 'package:zephyr/page/comic_read/method/get_plugin_read_snapshot.dart';
import 'package:zephyr/page/comic_read/method/jump_chapter.dart';
import 'package:zephyr/page/comic_read/widgets/chrome/bottom.dart';
import 'package:zephyr/service/reader/embedded_reader_navigator.dart';
import 'package:zephyr/service/reader/external_reader_chapters.dart';
import 'package:zephyr/service/reader/external_reader_media.dart';
import 'package:zephyr/type/enum.dart';

void main() {
  test('reader media session lease releases its source once', () async {
    var closed = 0;
    final lease = ExternalReaderMediaSessionLease(() async => closed++);

    await lease.close();
    await lease.close();

    expect(closed, 1);
  });

  test(
    'snapshot, resolver and source actions are scoped to each work',
    () async {
      final actions = <String>[];
      final first = _work('A', 3, initialPage: 2, actions: actions);
      final second = _work('B', 2, actions: actions);
      final session = ExternalReaderChapterSession(
        ExternalReaderChapterCollection(
          title: 'Artist results',
          first: first,
          loadFailedLabel: 'Load failed',
          chapters: [_chapter(first), _chapter(second)],
        ),
      );
      addTearDown(session.dispose);

      Future<List<String>> readCurrentChapterPages() async {
        final ref = session.current;
        final entry = session.entry;
        final info = await getPluginReadSnapshot(
          entry.comicId,
          ref.order,
          entry.sourceId,
          session.launch,
          ref.id,
          ref.requestId,
          ref.logicalKey,
          ref.storageChapterId,
          const {},
        );
        return info.docs.map((page) => page.fileServer).toList();
      }

      expect(session.entry.initialPage, 2);
      expect(session.launch.snapshot.chapters.map((ref) => ref.name), [
        'A',
        'B',
      ]);
      expect(await readCurrentChapterPages(), first.pageUrls);
      expect(session.entry.persistInHostHistory, isFalse);
      await session.openAdjacent(previous: false);
      expect(session.current.order, 2);
      expect(await readCurrentChapterPages(), second.pageUrls);
      expect(session.entry.initialPage, 0);
      final entry = ExternalReaderMediaRegistry.instance.lookup(
        'external-test',
        'B',
      )!;
      expect(entry.headers['Referer'], 'https://example.invalid/B');
      expect(
        await entry.imageFileResolver!(second.pageUrls.last),
        'B:${second.pageUrls.last}',
      );
      await entry.onToggleBookmark!();
      await entry.onToggleKeep!();
      await entry.onToggleWatchLater!();
      await entry.onDownload!();
      expect(actions, ['B:bookmark', 'B:keep', 'B:later', 'B:download']);
      expect(session.haveNext, isFalse);
      await session.openAdjacent(previous: true);
      expect(session.current.order, 1);
      expect(await readCurrentChapterPages(), first.pageUrls);
    },
  );

  test('concurrent pagination is coalesced and IDs stay stable', () async {
    final first = _work('A', 3);
    final nextPage = Completer<ExternalReaderChapterBatch>();
    var requests = 0;
    final session = ExternalReaderChapterSession(
      ExternalReaderChapterCollection(
        title: 'Results',
        first: first,
        loadFailedLabel: 'Load failed',
        chapters: [_chapter(first)],
        loadMore: () {
          requests++;
          return nextPage.future;
        },
      ),
    );
    addTearDown(session.dispose);
    final initialRef = session.current;
    final load = session.loadMore();
    final open = session.openAdjacent(previous: false);
    nextPage.complete((
      chapters: [_chapter(first), _chapter(_work('B', 2))],
      hasMore: false,
    ));
    await Future.wait([load, open]);
    expect(requests, 1);
    expect(session.chapterRefs.map((ref) => ref.order), [1, 2]);
    expect(session.chapterRefs.first, same(initialRef));
    expect(session.entry.comicId, 'B');
    expect(session.haveNext, isFalse);
  });

  testWidgets(
    'native chapter picker loads more and native previous navigates in place',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final first = _work('First work', 3);
      final second = _work('Second work', 2);
      var requests = 0;
      final session = ExternalReaderChapterSession(
        ExternalReaderChapterCollection(
          title: 'Results',
          first: first,
          loadFailedLabel: 'Load failed',
          chapters: [_chapter(first)],
          loadMore: () async {
            requests++;
            return (chapters: [_chapter(second)], hasMore: false);
          },
        ),
      );
      addTearDown(session.dispose);
      final router = GlobalKey<NavigatorState>();
      final reader = ReaderCubit()
        ..updateMenuVisible(visible: true)
        ..updateTotalSlots(3);
      addTearDown(reader.close);
      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider.value(value: GlobalSettingCubit()),
            BlocProvider(create: (_) => ComicReadPreferenceCubit()),
            BlocProvider.value(value: reader),
          ],
          child: MaterialApp(
            theme: ThemeData(splashFactory: NoSplash.splashFactory),
            navigatorKey: router,
            home: EmbeddedRossiReaderNavigator(
              child: Scaffold(
                body: Stack(
                  children: [
                    ListenableBuilder(
                      listenable: session,
                      builder: (context, _) {
                        final ref = session.current;
                        final launch = session.launch;
                        return BottomWidget(
                          key: ValueKey(ref.id),
                          type: ComicEntryType.normal,
                          comicInfo: launch,
                          sliderBuilder: (_) =>
                              const Expanded(child: SizedBox(height: 46)),
                          order: ref.order,
                          epsNumber: session.chapterRefs.length,
                          comicId: session.entry.comicId,
                          from: session.entry.sourceId,
                          jumpChapter: JumpChapter.create(
                            ComicEntryType.normal,
                            true,
                            launch,
                            ref.order,
                            ref.id,
                            ref.requestId,
                            ref.storageChapterId,
                            ref.logicalKey,
                            const {},
                            session.chapterRefs.length,
                            session.entry.comicId,
                            session.entry.sourceId,
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(requests, 0);
      await tester.tap(find.byTooltip(t.reader.selectChapter));
      await tester.pumpAndSettle();
      expect(router.currentState!.canPop(), isFalse);
      expect(find.text('First work'), findsOneWidget);
      expect(find.text('Second work'), findsNothing);
      await tester.tap(find.text(t.oldHome.loadMore));
      await tester.pumpAndSettle();
      expect(requests, 1);
      await tester.tap(find.text('Second work'));
      await tester.pumpAndSettle();
      expect(session.entry, same(second));
      expect(router.currentState!.canPop(), isFalse);

      // 默认关闭跳转确认：点上一章直接切换，不再弹二次确认。
      await tester.tap(find.byTooltip(t.reader.previousChapter));
      await tester.pumpAndSettle();
      expect(find.text(t.reader.jumpToChapterTitle), findsNothing);
      expect(session.entry, same(first));
      expect(router.currentState!.canPop(), isFalse);

      await tester.tap(find.byTooltip(t.reader.nextChapter));
      await tester.pumpAndSettle();
      expect(find.text(t.reader.jumpToChapterTitle), findsNothing);
      expect(session.entry, same(second));
      expect(requests, 1);
      expect(router.currentState!.canPop(), isFalse);
    },
  );
}

ExternalReaderChapter _chapter(ExternalReaderMediaEntry entry) =>
    ExternalReaderChapter(
      key: entry.comicId,
      title: entry.title,
      resolve: () async => entry,
    );

ExternalReaderMediaEntry _work(
  String id,
  int pages, {
  int initialPage = 0,
  List<String>? actions,
}) {
  Future<bool> action(String key) async {
    actions?.add('$id:$key');
    return true;
  }

  return ExternalReaderMediaEntry(
    sourceId: 'external-test',
    comicId: id,
    title: id,
    pageUrls: List.generate(pages, (i) => 'https://example.invalid/$id/$i.png'),
    headers: {'Referer': 'https://example.invalid/$id'},
    imageFileResolver: (url) async => '$id:$url',
    initialPage: initialPage,
    onToggleBookmark: () => action('bookmark'),
    onToggleKeep: () => action('keep'),
    onToggleWatchLater: () => action('later'),
    onDownload: () => action('download'),
  );
}
