import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/cubit/comic_read_preference_cubit.dart';
import 'package:zephyr/cubit/string_select.dart';
import 'package:zephyr/page/comic_read/view/comic_read.dart';
import 'package:zephyr/service/reader/external_reader_media.dart';

ExternalReaderMediaEntry _entry({
  required String sourceId,
  required String comicId,
  required FutureOr<void> Function() onReaderClosed,
}) => ExternalReaderMediaEntry(
  sourceId: sourceId,
  comicId: comicId,
  title: 'External $comicId',
  pageUrls: ['https://example.invalid/$comicId/0.jpg'],
  onReaderClosed: onReaderClosed,
);

Widget _readerHost({
  required GlobalSettingCubit settings,
  required Widget child,
}) => ProviderScope(
  child: MultiBlocProvider(
    providers: [
      BlocProvider.value(value: settings),
      BlocProvider(create: (_) => ComicReadPreferenceCubit()),
    ],
    child: MaterialApp(
      theme: ThemeData(useMaterial3: true),
      home: child,
    ),
  ),
);

void main() {
  setUpAll(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('ExternalReaderMediaSessionLeaseOwner', () {
    test('releases previous lease on replace and current lease on close', () async {
      final events = <String>[];
      final owner = ExternalReaderMediaSessionLeaseOwner();

      await owner.replace(
        ExternalReaderMediaSessionLease(() async => events.add('first')),
      );
      expect(events, isEmpty);

      await owner.replace(
        ExternalReaderMediaSessionLease(() async => events.add('second')),
      );
      expect(events, ['first']);

      await owner.close();
      await owner.close();
      expect(events, ['first', 'second']);
    });
  });

  group('ComicReadPage external media session lifecycle', () {
    testWidgets('unmounting ComicReadPage releases its captured session lease', (
      tester,
    ) async {
      final settings = GlobalSettingCubit();
      addTearDown(settings.close);

      var closed = 0;
      final target = ExternalReaderMediaRegistry.instance.buildReaderTarget(
        _entry(
          sourceId: 'telegram',
          comicId: 'lifecycle-close-1',
          onReaderClosed: () async => closed++,
        ),
        stringSelectCubit: StringSelectCubit(),
      );

      await tester.pumpWidget(
        _readerHost(
          settings: settings,
          child: ComicReadPage(
            key: const ValueKey('session-1'),
            comicId: target.comicId,
            order: target.order,
            epsNumber: target.epsNumber,
            chapterId: target.chapterId,
            requestId: target.requestId,
            storageChapterId: target.storageChapterId,
            logicalKey: target.logicalKey,
            chapterExtern: target.chapterExtern,
            from: target.from,
            type: target.type,
            comicInfo: target.comicInfo,
            stringSelectCubit: target.stringSelectCubit,
          ),
        ),
      );
      await tester.pump();
      expect(closed, 0);

      await tester.pumpWidget(
        _readerHost(settings: settings, child: const SizedBox.shrink()),
      );
      await tester.pump();
      expect(closed, 1);
    });

    testWidgets(
      'replacing ComicReadPage for the same comicId releases only the previous session',
      (tester) async {
        final settings = GlobalSettingCubit();
        addTearDown(settings.close);

        final closed = <String>[];
        final firstTarget = ExternalReaderMediaRegistry.instance
            .buildReaderTarget(
              _entry(
                sourceId: 'telegram',
                comicId: 'lifecycle-replace-same',
                onReaderClosed: () async => closed.add('first'),
              ),
              stringSelectCubit: StringSelectCubit(),
            );

        await tester.pumpWidget(
          _readerHost(
            settings: settings,
            child: ComicReadPage(
              key: const ValueKey('replace-1'),
              comicId: firstTarget.comicId,
              order: firstTarget.order,
              epsNumber: firstTarget.epsNumber,
              chapterId: firstTarget.chapterId,
              requestId: firstTarget.requestId,
              storageChapterId: firstTarget.storageChapterId,
              logicalKey: firstTarget.logicalKey,
              chapterExtern: firstTarget.chapterExtern,
              from: firstTarget.from,
              type: firstTarget.type,
              comicInfo: firstTarget.comicInfo,
              stringSelectCubit: firstTarget.stringSelectCubit,
            ),
          ),
        );
        await tester.pump();
        expect(closed, isEmpty);

        // Register a fresh session for the same (sourceId, comicId) and replace
        // the mounted ComicReadPage with a new session key.
        final secondTarget = ExternalReaderMediaRegistry.instance
            .buildReaderTarget(
              _entry(
                sourceId: 'telegram',
                comicId: 'lifecycle-replace-same',
                onReaderClosed: () async => closed.add('second'),
              ),
              stringSelectCubit: StringSelectCubit(),
            );

        await tester.pumpWidget(
          _readerHost(
            settings: settings,
            child: ComicReadPage(
              key: const ValueKey('replace-2'),
              comicId: secondTarget.comicId,
              order: secondTarget.order,
              epsNumber: secondTarget.epsNumber,
              chapterId: secondTarget.chapterId,
              requestId: secondTarget.requestId,
              storageChapterId: secondTarget.storageChapterId,
              logicalKey: secondTarget.logicalKey,
              chapterExtern: secondTarget.chapterExtern,
              from: secondTarget.from,
              type: secondTarget.type,
              comicInfo: secondTarget.comicInfo,
              stringSelectCubit: secondTarget.stringSelectCubit,
            ),
          ),
        );
        await tester.pump();
        expect(closed, ['first']);

        await tester.pumpWidget(
          _readerHost(settings: settings, child: const SizedBox.shrink()),
        );
        await tester.pump();
        expect(closed, ['first', 'second']);
      },
    );
  });
}
