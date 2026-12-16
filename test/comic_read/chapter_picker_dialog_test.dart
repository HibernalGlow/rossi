import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/cubit/comic_read_preference_cubit.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/page/comic_read/cubit/reader_cubit.dart';
import 'package:zephyr/page/comic_read/method/jump_chapter.dart';
import 'package:zephyr/page/comic_read/widgets/chrome/bottom.dart';
import 'package:zephyr/service/reader/embedded_reader_navigator.dart';
import 'package:zephyr/service/reader/external_reader_chapters.dart';
import 'package:zephyr/service/reader/external_reader_media.dart';
import 'package:zephyr/type/enum.dart';

ExternalReaderMediaEntry _work(String id) => ExternalReaderMediaEntry(
  sourceId: 'chapter-picker-test',
  comicId: id,
  title: id,
  pageUrls: ['https://example.invalid/$id/1.png'],
  headers: const {},
  imageFileResolver: (url) async => url,
  initialPage: 0,
  onToggleBookmark: () async => true,
  onToggleKeep: () async => true,
  onToggleWatchLater: () async => true,
  onDownload: () async => true,
);

ExternalReaderChapter _chapter(ExternalReaderMediaEntry entry) =>
    ExternalReaderChapter(
      key: entry.comicId,
      title: entry.title,
      resolve: () async => entry,
    );

Future<ExternalReaderChapterSession> _openPicker(WidgetTester tester) async {
  final first = _work('第 1 话');
  final second = _work('第 2 话');
  final session = ExternalReaderChapterSession(
    ExternalReaderChapterCollection(
      title: '章节目录',
      first: first,
      chapters: [_chapter(first), _chapter(second)],
      loadFailedLabel: '加载失败',
    ),
  );
  addTearDown(session.dispose);
  final settings = GlobalSettingCubit();
  final reader = ReaderCubit()
    ..updateMenuVisible(visible: true)
    ..updateTotalSlots(1);
  addTearDown(settings.close);
  addTearDown(reader.close);

  await tester.pumpWidget(
    MultiBlocProvider(
      providers: [
        BlocProvider.value(value: settings),
        BlocProvider(create: (_) => ComicReadPreferenceCubit()),
        BlocProvider.value(value: reader),
      ],
      child: MaterialApp(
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
  await tester.tap(find.byTooltip(t.reader.selectChapter));
  await tester.pumpAndSettle();
  return session;
}

void main() {
  setUp(() async {
    WidgetController.hitTestWarningShouldBeFatal = true;
    addTearDown(() => WidgetController.hitTestWarningShouldBeFatal = false);
    await LocaleSettings.setLocale(AppLocale.zhCn);
    addTearDown(LocaleSettings.useDeviceLocale);
  });

  testWidgets('从阅读器底栏入口打开目录并选择章节', (tester) async {
    final session = await _openPicker(tester);

    expect(find.text(t.reader.selectChapter), findsOneWidget);
    expect(find.text('第 1 话'), findsOneWidget);
    expect(find.text('第 2 话'), findsOneWidget);

    await tester.tap(find.text('第 2 话'));
    await tester.pumpAndSettle();

    expect(session.current.id, '第 2 话');
    expect(session.entry.comicId, '第 2 话');
  });

  testWidgets('阅读器章节目录支持取消而不切换章节', (tester) async {
    final session = await _openPicker(tester);

    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();

    expect(session.current.id, '第 1 话');
    expect(find.text('第 2 话'), findsNothing);
  });
}
