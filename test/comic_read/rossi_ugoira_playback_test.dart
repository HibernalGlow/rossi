import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/cubit/comic_read_preference_cubit.dart';
import 'package:zephyr/page/comic_read/cubit/image_size_cubit.dart';
import 'package:zephyr/page/comic_read/cubit/reader_cubit.dart';
import 'package:zephyr/page/comic_read/widgets/image/image_display.dart';
import 'package:zephyr/page/comic_read/widgets/image/read_image_widget.dart';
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
      addTearDown(() => currentFreyaRossiSnapshot = prevSnapshot);

      final sharedDownloads = Directory('${tempRoot.path}/shared/downloads')
        ..createSync(recursive: true);
      final sharedMeta = Directory('${tempRoot.path}/shared/metadata')
        ..createSync(recursive: true);
      currentFreyaRossiSnapshot = FreyaRossiRootSnapshot(
        rootDir: '${tempRoot.path}/projects/rossi',
        sharedDownloadsDir: sharedDownloads.path,
        sharedMetadataDir: sharedMeta.path,
        isActive: true,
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
    'Rossi ReadImageWidget 播放 Pixiv Ugoira 85761382 多帧动画且无静态缩略图残留',
    (tester) async {
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(640, 480);
      addTearDown(tester.view.reset);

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
      final gifPath = realGif.existsSync()
          ? realGif.path
          : (File('${tempDir.path}/ugoira_85761382.gif')
              ..writeAsBytesSync(_buildSyntheticAnimatedGif()))
            .path;
      final coverPath = realPreview.existsSync()
          ? realPreview.path
          : (File('${tempDir.path}/cover.png')
              ..writeAsBytesSync(_buildStaticPng()))
            .path;

      const coverUrl = 'mock://cover/85761382_cover.jpg';
      const ugoiraUrl = 'ptilo-ugoira://85761382';

      ExternalReaderMediaRegistry.instance.register(
        source: 'pixiv',
        comicId: '85761382',
        coverUrl: coverUrl,
        resolver: (url) async {
          if (url == ugoiraUrl) return gifPath;
          if (url == coverUrl) return coverPath;
          return null;
        },
      );
      addTearDown(
        () => ExternalReaderMediaRegistry.instance.unregister(
          'pixiv',
          '85761382',
        ),
      );

      final globalCubit = GlobalSettingCubit();
      final readerCubit = ReaderCubit();
      final sizeCubit = ImageSizeCubit.create(
        defaultWidth: 640,
        count: 1,
        sourceTag: 'pixiv',
        pageKeys: const ['85761382_p0.gif'],
        chapterOrder: 0,
        persistedCache: const {},
      );
      final boundaryKey = GlobalKey();

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider.value(value: globalCubit),
            BlocProvider.value(value: ComicReadPreferenceCubit()),
            BlocProvider.value(value: readerCubit),
            BlocProvider.value(value: sizeCubit),
          ],
          child: MaterialApp(
            home: Scaffold(
              backgroundColor: Colors.black,
              body: RepaintBoundary(
                key: boundaryKey,
                child: SizedBox(
                  width: 640,
                  height: 480,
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
                    paintSize: const Size(640, 480),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      final capturedFrames = <(Uint8List, Uint8List)>[];

      await tester.runAsync(() async {
        // Wait for PictureBloc + ExternalReaderMediaResolver + GIF codec decode.
        for (var i = 0; i < 20; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 50));
          await tester.pump(const Duration(milliseconds: 50));
          if (find.byType(ImageDisplay).evaluate().isNotEmpty) break;
        }

        expect(find.byType(ImageDisplay), findsOneWidget);
        final display = tester.widget<ImageDisplay>(find.byType(ImageDisplay));
        expect(display.isAnimated, isTrue);
        expect(display.imagePath, gifPath);
        expect(
          find.byKey(const ValueKey('rossi_reader_thumbnail_underlay')),
          findsNothing,
          reason: '动图加载完成后不得保留静态封面底层',
        );

        // Verify ImageDisplay bypasses ResizeImage so Skia plays all GIF frames.
        final imageWidget = tester.widget<Image>(find.byType(Image));
        expect(imageWidget.image, isNot(isA<ResizeImage>()));

        // Sample frames across real playback timeline to verify animation advances.
        for (var step = 0; step < 16; step++) {
          await Future<void>.delayed(const Duration(milliseconds: 120));
          await tester.pump(const Duration(milliseconds: 120));
          capturedFrames.add(await _captureBoundary(boundaryKey));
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

      // Export captured frames when running with real 85761382 artifact.
      if (realGif.existsSync()) {
        final outDir = Directory('/tmp/ugoira_85761382/reader_frames')
          ..createSync(recursive: true);
        for (var i = 0; i < capturedFrames.length; i++) {
          File('${outDir.path}/frame_${i.toString().padLeft(2, '0')}.png')
              .writeAsBytesSync(capturedFrames[i].$1);
        }
      }
    },
  );
}
