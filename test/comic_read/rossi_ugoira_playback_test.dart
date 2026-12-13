import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/cubit/comic_read_preference_cubit.dart';
import 'package:zephyr/page/comic_read/cubit/image_size_cubit.dart';
import 'package:zephyr/page/comic_read/cubit/reader_cubit.dart';
import 'package:zephyr/page/comic_read/widgets/chrome/animated_frame_strip.dart';
import 'package:zephyr/page/comic_read/widgets/chrome/reader_page_overview_sheet.dart';
import 'package:zephyr/page/comic_read/widgets/image/image_display.dart';
import 'package:zephyr/page/comic_read/widgets/image/read_image_widget.dart';
import 'package:zephyr/reader/animated_frame_controller.dart';
import 'package:zephyr/service/app_identity/freya_paths.dart';
import 'package:zephyr/service/download/download_asset_store.dart';
import 'package:zephyr/service/reader/external_reader_media.dart';
import 'package:zephyr/type/enum.dart';
import 'package:zephyr/widgets/picture_bloc/models/picture_info.dart';

/// Builds a 3-frame animated GIF with clearly distinct frame colors (red, green,
/// blue) for hermetic CI runs when the real 85761382 GIF is not on disk.
Uint8List _buildSyntheticAnimatedGif() {
  final anim = img.Image(width: 64, height: 64, numChannels: 4);
  anim.frameDuration = 120;
  for (var y = 0; y < 64; y++) {
    for (var x = 0; x < 64; x++) {
      anim.setPixelRgba(x, y, 220, 40, 40, 255);
    }
  }
  final f2 = img.Image(width: 64, height: 64, numChannels: 4)
    ..frameDuration = 120;
  for (var y = 0; y < 64; y++) {
    for (var x = 0; x < 64; x++) {
      f2.setPixelRgba(x, y, 40, 200, 60, 255);
    }
  }
  final f3 = img.Image(width: 64, height: 64, numChannels: 4)
    ..frameDuration = 120;
  for (var y = 0; y < 64; y++) {
    for (var x = 0; x < 64; x++) {
      f3.setPixelRgba(x, y, 40, 80, 230, 255);
    }
  }
  anim.addFrame(f2);
  anim.addFrame(f3);
  return Uint8List.fromList(img.encodeGif(anim));
}

Uint8List _buildStaticPng() {
  final canvas = img.Image(width: 64, height: 64);
  for (var y = 0; y < 64; y++) {
    for (var x = 0; x < 64; x++) {
      canvas.setPixelRgba(x, y, 30, 30, 30, 255);
    }
  }
  return Uint8List.fromList(img.encodePng(canvas));
}

Future<(Uint8List pngBytes, Uint8List rgbaBytes)> _captureBoundary(
  GlobalKey key,
) async {
  final boundary =
      key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final image = await boundary.toImage(pixelRatio: 1.0);
  try {
    final pngData = await image.toByteData(format: ui.ImageByteFormat.png);
    final rgbaData = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    return (
      pngData!.buffer.asUint8List(),
      rgbaData!.buffer.asUint8List(),
    );
  } finally {
    image.dispose();
  }
}

int _countDifferingPixels(Uint8List a, Uint8List b) {
  final len = a.length < b.length ? a.length : b.length;
  var diff = 0;
  for (var i = 0; i + 3 < len; i += 4) {
    if (a[i] != b[i] ||
        a[i + 1] != b[i + 1] ||
        a[i + 2] != b[i + 2] ||
        a[i + 3] != b[i + 3]) {
      diff++;
    }
  }
  return diff;
}

void main() {
  test(
    'DownloadAssetStore ugoira 槽位不会误命中静态 p0.jpg，只匹配 ugoira_<id>.gif',
    () async {
      final tempRoot = Directory.systemTemp.createTempSync(
        'rossi_ugoira_store_',
      );
      addTearDown(() => tempRoot.deleteSync(recursive: true));
      final prevSnapshot = currentFreyaRossiSnapshot;
      addTearDown(() => setFreyaSnapshotForTest(prevSnapshot));

      final sharedDownloads = Directory('${tempRoot.path}/shared/downloads')
        ..createSync(recursive: true);
      final sharedMeta = Directory('${tempRoot.path}/shared/metadata')
        ..createSync(recursive: true);
      setFreyaSnapshotForTest(
        FreyaStorageSnapshot.fromJson({
          'status': 'active',
          'freya_root': tempRoot.path,
          'project_root': '${tempRoot.path}/projects/rossi',
          'database_dir': '${tempRoot.path}/projects/rossi/database',
          'shared_downloads_dir': sharedDownloads.path,
          'shared_metadata_dir': sharedMeta.path,
        }),
      );

      final workDir = Directory('${sharedDownloads.path}/pixiv/85761382')
        ..createSync(recursive: true);
      final staticJpg = File('${workDir.path}/85761382_p0.jpg')
        ..writeAsBytesSync(_buildStaticPng());
      final ugoiraGif = File('${workDir.path}/ugoira_85761382.gif')
        ..writeAsBytesSync(_buildSyntheticAnimatedGif());

      final store = DownloadAssetStore(
        from: 'pixiv',
        path: '85761382_p0.gif',
        cartoonId: '85761382',
        chapterId: '85761382',
        storageChapterId: '85761382',
        pictureType: PictureType.page,
      );

      expect(store.sharedPixivPagePath('jpg'), isNull);
      expect(store.sharedExternalAssetPath('gif'), ugoiraGif.path);

      final found = await store.findExistingDownload();
      expect(found, isNotNull);
      expect(found!.path, ugoiraGif.path);
      expect(found.path, isNot(staticJpg.path));
    },
  );

  testWidgets(
    'Rossi ReadImageWidget 逐帧播放 Ugoira 85761382，底栏缩略图显示每一帧，完整内容展示动图信息',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(900, 680);
      addTearDown(tester.view.reset);
      addTearDown(() => ReaderAnimatedFrameController.instance.resetForTest());

      final tempDir = Directory.systemTemp.createTempSync(
        'rossi_ugoira_reader_',
      );
      addTearDown(() {
        try {
          tempDir.deleteSync(recursive: true);
        } catch (_) {}
      });

      final realGif = File('/tmp/ugoira_85761382/ugoira_85761382.gif');
      final realPreview = File('/tmp/ugoira_85761382/preview.jpg');
      final hasRealGif = realGif.existsSync();
      final gifPath = hasRealGif
          ? realGif.path
          : (File('${tempDir.path}/ugoira_85761382.gif')
              ..writeAsBytesSync(_buildSyntheticAnimatedGif()))
            .path;
      final coverPath = realPreview.existsSync()
          ? realPreview.path
          : (File('${tempDir.path}/cover.png')
              ..writeAsBytesSync(_buildStaticPng()))
            .path;

      final prevSnapshot = currentFreyaRossiSnapshot;
      addTearDown(() => setFreyaSnapshotForTest(prevSnapshot));
      final sharedDownloads = Directory('${tempDir.path}/shared/downloads')
        ..createSync(recursive: true);
      final sharedMeta = Directory('${tempDir.path}/shared/metadata')
        ..createSync(recursive: true);
      final workDir = Directory('${sharedDownloads.path}/pixiv/85761382')
        ..createSync(recursive: true);
      final stagedGif = File('${workDir.path}/ugoira_85761382.gif');
      File(gifPath).copySync(stagedGif.path);
      setFreyaSnapshotForTest(
        FreyaStorageSnapshot.fromJson({
          'status': 'active',
          'freya_root': tempDir.path,
          'project_root': '${tempDir.path}/projects/rossi',
          'database_dir': '${tempDir.path}/projects/rossi/database',
          'shared_downloads_dir': sharedDownloads.path,
          'shared_metadata_dir': sharedMeta.path,
        }),
      );

      const coverUrl = 'mock://cover/85761382_cover.jpg';
      const ugoiraUrl = 'ptilo-ugoira://85761382';

      ExternalReaderMediaRegistry.instance.register(
        ExternalReaderMediaEntry(
          sourceId: 'pixiv',
          comicId: '85761382',
          title: 'Killer Queen’s atomic sneeze',
          pageUrls: const [ugoiraUrl],
          coverUrl: coverUrl,
          imageFileResolver: (url) async {
            if (url == ugoiraUrl) return stagedGif.path;
            if (url == coverUrl) return coverPath;
            return null;
          },
        ),
      );

      final globalCubit = GlobalSettingCubit();
      final readerCubit = ReaderCubit();
      final sizeCubit = ImageSizeCubit.create(
        defaultWidth: 900,
        count: 1,
        sourceTag: 'pixiv',
        pageKeys: const ['85761382_p0.gif'],
        chapterOrder: 0,
        persistedCache: const {},
      );
      final rootBoundaryKey = GlobalKey();
      final canvasBoundaryKey = GlobalKey();

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider.value(value: globalCubit),
            BlocProvider.value(value: ComicReadPreferenceCubit()),
            BlocProvider.value(value: readerCubit),
            BlocProvider.value(value: sizeCubit),
          ],
          child: RepaintBoundary(
            key: rootBoundaryKey,
            child: MaterialApp(
              theme: ThemeData(
                useMaterial3: true,
                colorSchemeSeed: const Color(0xFF6750A4),
                brightness: Brightness.dark,
              ),
              home: Builder(
                builder: (scaffoldContext) => Scaffold(
                  backgroundColor: Colors.black,
                  body: Stack(
                    children: [
                      Center(
                        child: RepaintBoundary(
                          key: canvasBoundaryKey,
                          child: SizedBox(
                            width: 640,
                            height: 460,
                            child: ReadImageWidget(
                              pictureInfo: PictureInfo(
                                from: 'pixiv',
                                url: ugoiraUrl,
                                path: '85761382_p0.gif',
                                cartoonId: '85761382',
                                chapterId: '85761382',
                                storageChapterId: '85761382',
                                pictureType: PictureType.page,
                                extern: const {'isAnimated': true},
                              ),
                              index: 0,
                              isColumn: false,
                              paintSize: const Size(640, 460),
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        left: 16,
                        right: 16,
                        bottom: 12,
                        child: ListenableBuilder(
                          listenable: ReaderAnimatedFrameController.instance,
                          builder: (context, _) {
                            final session = ReaderAnimatedFrameController
                                .instance
                                .activeSession;
                            if (session == null || !session.isReady) {
                              return const SizedBox.shrink();
                            }
                            return Material(
                              color: Theme.of(
                                context,
                              ).colorScheme.surfaceContainerLow,
                              elevation: 3,
                              borderRadius: BorderRadius.circular(28),
                              clipBehavior: Clip.antiAlias,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  AnimatedFrameThumbnailStrip(
                                    session: session,
                                    embedded: true,
                                    height: 92,
                                  ),
                                  Row(
                                    children: [
                                      AnimatedFrameProgressBar(
                                        session: session,
                                        embedded: true,
                                        onOpenOverview: () =>
                                            showReaderPageOverviewSheet(
                                              scaffoldContext,
                                            ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      final capturedFrames = <(Uint8List, Uint8List)>[];

      await tester.runAsync(() async {
        // Wait for PictureBloc + AnimatedFrameSession to decode all frames.
        for (var i = 0; i < 60; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 50));
          await tester.pump(const Duration(milliseconds: 50));
          if (ReaderAnimatedFrameController.instance.hasActiveAnimatedImage &&
              find
                  .byKey(const ValueKey('rossi_animated_frame_canvas'))
                  .evaluate()
                  .isNotEmpty) {
            break;
          }
        }

        expect(find.byType(ImageDisplay), findsOneWidget);
        final display = tester.widget<ImageDisplay>(find.byType(ImageDisplay));
        expect(display.isAnimated, isTrue);
        expect(display.imagePath, stagedGif.path);
        expect(
          find.byKey(const ValueKey('rossi_reader_thumbnail_underlay')),
          findsNothing,
          reason: '动图加载完成后不得保留静态封面底层',
        );

        final session = ReaderAnimatedFrameController.instance.activeSession;
        expect(session, isNotNull);
        expect(session!.isReady, isTrue);
        if (hasRealGif) {
          expect(session.frameCount, 106);
          expect(session.metadata!.width, 480);
          expect(session.metadata!.height, 335);
          expect(session.metadata!.isUgoira, isTrue);
        } else {
          expect(session.frameCount, 3);
        }

        // Bottom frame thumbnail strip & frame tiles must be rendered.
        expect(
          find.byKey(const ValueKey('reader-animated-frame-strip')),
          findsOneWidget,
        );
        expect(find.byKey(const ValueKey('reader-frame-tile-0')), findsOneWidget);
        expect(find.byKey(const ValueKey('reader-frame-tile-1')), findsOneWidget);

        // Verify live frame-by-frame playback advances pixels across time.
        for (var step = 0; step < 8; step++) {
          await Future<void>.delayed(const Duration(milliseconds: 120));
          await tester.pump(const Duration(milliseconds: 120));
          capturedFrames.add(await _captureBoundary(canvasBoundaryKey));
        }

        // Sync widget tree with latest scroll offset after async capture.
        await tester.pump();
        final targetFrame =
            session.currentFrameIndex + 1 < session.frameCount
                ? session.currentFrameIndex + 1
                : session.currentFrameIndex - 1;
        final targetTile = find.byKey(
          ValueKey('reader-frame-tile-$targetFrame'),
        );
        expect(targetTile, findsOneWidget);
        await tester.tap(targetTile);
        await tester.pump(const Duration(milliseconds: 80));
        expect(session.currentFrameIndex, targetFrame);
        expect(session.isPlaying, isFalse);

        // Capture screenshot of Reader + bottom bar frame-by-frame thumbnail strip.
        if (hasRealGif) {
          final stripShot = await _captureBoundary(rootBoundaryKey);
          File('/tmp/ugoira_85761382/rossi_bottom_frame_strip_85761382.png')
              .writeAsBytesSync(stripShot.$1);
        }

        // Tap the frame count pill to open "动图完整内容" overview sheet.
        await tester.tap(
          find.byKey(const ValueKey('reader-animated-progress-count')),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 450));
        await tester.pump(const Duration(milliseconds: 150));

        expect(
          find.byKey(const ValueKey('reader-page-overview-sheet')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('reader-animated-info-card')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('reader-overview-animated-grid')),
          findsOneWidget,
        );
        expect(find.text('动图完整内容'), findsOneWidget);
        if (hasRealGif) {
          expect(find.text('106 帧（106 张图片）'), findsOneWidget);
          expect(find.text('480 × 335'), findsOneWidget);
          final fullShot = await _captureBoundary(rootBoundaryKey);
          File('/tmp/ugoira_85761382/rossi_full_content_info_85761382.png')
              .writeAsBytesSync(fullShot.$1);
        }
      });

      var maxPixelDiff = 0;
      for (var i = 1; i < capturedFrames.length; i++) {
        final diff = _countDifferingPixels(
          capturedFrames.first.$2,
          capturedFrames[i].$2,
        );
        if (diff > maxPixelDiff) maxPixelDiff = diff;
      }
      expect(
        maxPixelDiff,
        greaterThan(100),
        reason: 'Rossi Reader 播放 Ugoira 85761382 时帧像素必须随时间变化（不能停在静帧）',
      );
    },
  );
}
