import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show RawImage;
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/cubit/comic_read_preference_cubit.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/page/comic_read/view/comic_read.dart';
import 'package:zephyr/service/app_identity/freya_paths.dart';
import 'package:zephyr/service/download/download_asset_store.dart';
import 'package:zephyr/service/reader/external_reader_chapters.dart';
import 'package:zephyr/service/reader/external_reader_media.dart';
import 'package:zephyr/src/rust/frb_generated.dart';
import 'package:zephyr/type/enum.dart';
import 'package:zephyr/workspace/cubit/workspace_cubit.dart';
import 'package:zephyr/workspace/model/workspace_layout_config.dart';
import 'package:zephyr/workspace/widgets/swimlane/swimlane_workspace.dart';

import '../test_helper.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late HttpServer server;
  final requests = <String, List<String?>>{};
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await RustLib.init();
    await TestDatabaseHelper.setUpTestDatabase();
    final root = TestDatabaseHelper.tempPath;
    setFreyaSnapshotForTest(
      FreyaStorageSnapshot.fromJson({
        'status': 'active',
        'project_root': root,
        'database_dir': root,
        'downloads_dir': '$root/downloads',
        'cache_dir': '$root/cache',
      }),
    );
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder).drawColor(const ui.Color(0xFF7A2D60), ui.BlendMode.src);
    final picture = recorder.endRecording();
    final image = await picture.toImage(64, 128);
    picture.dispose();
    final png = (await image.toByteData(format: ui.ImageByteFormat.png))!;
    image.dispose();
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      (requests[request.uri.path] ??= []).add(request.headers.value('x-work'));
      request.response.headers.contentType = ContentType('image', 'png');
      request.response.add(png.buffer.asUint8List());
      await request.response.close();
    });
  });
  tearDownAll(() async {
    await server.close(force: true);
    resetFreyaPathsForTest();
    await TestDatabaseHelper.tearDownTestDatabase();
  });

  for (final paged in [true, false]) {
    testWidgets(
      '${paged ? 'Paged' : 'Desktop'} handoff decodes and prefetches before focus',
      (tester) async {
        final messenger = tester.binding.defaultBinaryMessenger;
        messenger.setMockMethodCallHandler(
          SystemChannels.platform,
          (_) async => null,
        );
        addTearDown(
          () =>
              messenger.setMockMethodCallHandler(SystemChannels.platform, null),
        );
        tester.view.physicalSize = paged
            ? const Size(440, 820)
            : const Size(1600, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final layoutId = paged ? 'paged' : 'desktop';
        ExternalReaderMediaEntry work(String id, int count) =>
            ExternalReaderMediaEntry(
              sourceId: 'external-$layoutId-$id',
              comicId: id,
              title: 'Work $id',
              pageUrls: List.generate(
                count,
                (i) => 'http://127.0.0.1:${server.port}/$layoutId/$id/$i.png',
              ),
              headers: {'X-Work': id},
            );
        final first = work('A', 4);
        final second = work('B', 2);
        final expected = [first, second];
        final cachePaths = (await tester.runAsync(
          () => Future.wait([
            for (final entry in expected)
              for (final page in entry.pageUrls.indexed)
                DownloadAssetStore(
                  from: entry.sourceId,
                  path: '${entry.comicId}_p${page.$1}.jpg',
                  cartoonId: entry.comicId,
                  chapterId: entry.comicId,
                  pictureType: PictureType.page,
                ).canonicalCachePath(),
          ]),
        ))!;
        bool isCached(String path) {
          final file = File(path);
          return file.existsSync() && file.lengthSync() > 0;
        }

        final collection = ExternalReaderChapterCollection(
          title: 'Artist',
          first: first,
          loadFailedLabel: 'Failed',
          chapters: [
            for (final entry in [first, second])
              ExternalReaderChapter(
                key: entry.comicId,
                title: entry.title,
                resolve: () async => entry,
              ),
          ],
        );
        final target = ExternalReaderMediaRegistry.instance.buildReaderTarget(
          first,
          collection: collection,
        );
        final workspace = WorkspaceCubit()..activateLane(LaneId.right);
        if (!paged) workspace.toggleLaneCollapsed(LaneId.left);
        workspace.setInteraction(
          workspace.state.interaction.copyWith(autoFocusReaderOnOpen: false),
        );
        addTearDown(workspace.close);
        addTearDown(target.stringSelectCubit.close);
        await tester.pumpWidget(
          MultiBlocProvider(
            providers: [
              BlocProvider.value(value: workspace),
              BlocProvider(create: (_) => GlobalSettingCubit()),
              BlocProvider(create: (_) => ComicReadPreferenceCubit()),
            ],
            child: TranslationProvider(
              child: MaterialApp(
                home: Scaffold(body: SwimlaneWorkspace(pagedOnTouch: paged)),
              ),
            ),
          ),
        );
        workspace.openReader(target);
        final decodedImage = find.byWidgetPredicate(
          (widget) => widget is RawImage && widget.image != null,
          skipOffstage: false,
        );
        // The real picture bloc uses asynchronous filesystem and native-backed keys.
        for (var i = 0; i < 120; i++) {
          await tester.pump(const Duration(milliseconds: 30));
          if (decodedImage.evaluate().isNotEmpty && cachePaths.every(isCached))
            break;
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)),
          );
        }
        expect(workspace.state.activeLaneId, LaneId.right);
        expect(find.byType(ComicReadPage, skipOffstage: false), findsWidgets);
        for (final path in cachePaths) {
          expect(isCached(path), isTrue, reason: 'Missing reader cache: $path');
        }
        for (final entry in expected) {
          for (final url in entry.pageUrls) {
            expect(requests[Uri.parse(url).path], isNotEmpty);
            expect(requests[Uri.parse(url).path], everyElement(entry.comicId));
          }
        }
        expect(decodedImage, findsWidgets);
        final viewport = Offset.zero & tester.view.physicalSize;
        bool imageInViewport() =>
            decodedImage.evaluate().isNotEmpty &&
            decodedImage.evaluate().map((e) => e.renderObject).any((render) {
              if (render is! RenderBox || !render.hasSize) return false;
              return viewport.overlaps(
                render.localToGlobal(Offset.zero) & render.size,
              );
            });
        expect(imageInViewport(), !paged);
        final page = find.byWidgetPredicate(
          (widget) =>
              widget is ComicReadPage &&
              widget.comicInfo is ExternalReaderChapterLaunch,
          skipOffstage: false,
        );
        final beforeFocus = tester.element(page);
        workspace.activateLane(LaneId.reader);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));
        expect(tester.element(page), same(beforeFocus));
        expect(imageInViewport(), isTrue);
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 1));
      },
    );
  }
}
