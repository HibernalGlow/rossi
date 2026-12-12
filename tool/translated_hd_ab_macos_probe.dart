/// Paired real-device experiment. Supply paths through environment variables.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zephyr/gpu/gpu_present_bridge.dart';
import 'package:zephyr/page/setting/real_sr/service/real_sr_settings.dart';
import 'package:zephyr/page/setting/real_sr/service/real_sr_super_resolution.dart';
import 'package:zephyr/page/setting/real_sr/service/super_resolution_log.dart';
import 'package:zephyr/reader/gpu_present_controller.dart';
import 'package:zephyr/reader/local_page_source.dart';
import 'package:zephyr/reader/page_source.dart';
import 'package:zephyr/reader/translated_hd_page.dart';
import 'package:zephyr/service/app_identity/freya_paths.dart';
import 'package:zephyr/service/ocr/ocr_models.dart';
import 'package:zephyr/service/ocr/translated_page_layer.dart';
import 'package:zephyr/service/ocr/translated_page_renderer.dart';
import 'package:zephyr/src/rust/api/ocr.dart';
import 'package:zephyr/type/enum.dart';
import 'package:zephyr/util/rust/rust_loader.dart';
import 'package:zephyr/util/coreml/coreml_model_config.dart';

void log(Map<String, Object?> values) =>
    stdout.writeln('AB ${jsonEncode(values)}');

void require(bool condition, String message) {
  if (!condition) throw StateError(message);
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await _run();
    stdout.writeln('PASS paired Metal probe');
    exit(0);
  } catch (error, stack) {
    stderr.writeln('$error\n$stack');
    exit(1);
  }
}

Future<void> _run() async {
  require(Platform.isMacOS, 'Requires a real macOS window');
  final env = Platform.environment;
  final out = await Directory(env['ROSSI_HD_AB_OUT']!).create(recursive: true);
  final weights = env['ROSSI_HD_AB_OCR']!;
  final pages = env['ROSSI_HD_AB_PAGES']!.split(':');
  final repeats = int.parse(env['ROSSI_HD_AB_REPEATS'] ?? '1');
  require(repeats > 0, 'ROSSI_HD_AB_REPEATS must be positive');
  final scratch = await Directory.systemTemp.createTemp('rossi_hd_paired_');
  final caseFilter = env['ROSSI_HD_AB_CASES']?.split(',');
  await initRustLib();
  SharedPreferences.setMockInitialValues({
    'realsr_prefetch_forward': 0,
    'realsr_prefetch_back': 0,
    'realsr_tile_size': 256,
  });
  await RealSrSettings.saveResolutionThreshold(RealSrResolutionThreshold.p1440);
  // ignore: invalid_use_of_visible_for_testing_member
  setFreyaSnapshotForTest(
    FreyaStorageSnapshot.fromJson({
      'status': 'active',
      'project_root': scratch.path,
      'database_dir': scratch.path,
      'models_dir': scratch.path,
      'cache_dir': scratch.path,
      'logs_dir': scratch.path,
    }),
  );
  final configuredPath = env['ROSSI_HD_AB_MODEL']!;
  final fileName = p.basename(configuredPath);
  final family = CoreMLModelConfig.families.singleWhere(
    (family) => family.variants.any((variant) => variant.fileName == fileName),
  );
  await RealSrSettings.saveEngine(SuperResolutionEngine.breezeCoreML);
  await RealSrSettings.saveCoreMLFamily(family);
  await RealSrSettings.saveCoreMLVariant(
    family.variants.singleWhere((v) => v.fileName == fileName),
  );
  final profile = await RealSrSettings.loadProfile();
  require(
    profile.engine == SuperResolutionEngine.breezeCoreML,
    'Wrong SR engine',
  );
  final modelDir = await CoreMLModelConfig.modelsDirectory;
  await modelDir.create(recursive: true);
  final staged = p.join(modelDir.path, fileName);
  if (await FileSystemEntity.isDirectory(configuredPath)) {
    final result = await Process.run('ditto', [configuredPath, staged]);
    require(result.exitCode == 0, '${result.stderr}');
  } else {
    await File(configuredPath).copy(staged);
  }
  log({
    'stage': 'profile',
    'engine': profile.engine.id,
    'model': fileName,
    'scale': profile.scale,
    'model_tile': profile.coremlVariant.config['blockSize'],
    'repeats': repeats,
  });
  try {
    for (final (index, page) in pages.indexed) {
      if (caseFilter != null && !caseFilter.contains('$index')) continue;
      final fixture = await Directory(p.join(out.path, 'fixture-$index'))
          .create();
      final book = await Directory(p.join(scratch.path, 'book-$index'))
          .create();
      final sourcePath = (await File(
        page,
      ).copy(p.join(book.path, p.basename(page)))).path;
      final erasedPath = p.join(fixture.path, 'erased.png');
      final result = await ocrAnalyzePage(
        imagePath: sourcePath,
        ep: 'cpu',
        models: OcrModelPaths(
          det: p.join(weights, OcrModels.detFile),
          encoder: p.join(weights, OcrModels.encoderFile),
          decoder: p.join(weights, OcrModels.decoderFile),
          vocab: p.join(weights, OcrModels.vocabFile),
        ),
        inpaintModel: p.join(weights, OcrModels.inpaintFile),
        erasedOutput: erasedPath,
      );
      final layer = TranslatedPageLayer(
        pageWidth: result.pageWidth,
        pageHeight: result.pageHeight,
        boxes: [
          for (final (i, box) in result.blocks.indexed)
            TranslatedBox(
              quad: box.quad.toList(),
              source: '',
              text: const ['纤细笔画。', '稍等一下。', '我明白了。', '我们走吧。'][i % 4],
            ),
        ],
      );
      require(layer.boxes.isNotEmpty, 'Fixture must have real text geometry');
      final layerFile = await File(p.join(fixture.path, 'layer.json'))
          .writeAsString(layer.encode());
      log({
        'page': index,
        'stage': 'shared_ocr',
        'blocks': layer.boxes.length,
        'detect_ms': result.detectMs.toInt(),
        'recognize_ms': result.recognizeMs.toInt(),
        'inpaint_ms': result.inpaintMs.toInt(),
      });
      final editBox = layer.boxes.indexed.reduce((a, b) {
        double size(TranslatedBox x) {
          final r = TranslatedPageLayer.rectForQuad(x.quad);
          return math.min(r.width, r.height);
        }

        return size(b.$2) > size(a.$2) ? b : a;
      }).$1;
      for (var round = 0; round < repeats; round++) {
        final pair = await Directory(
          p.join(out.path, 'round-$round', 'page-$index'),
        ).create(recursive: true);
        await layerFile.copy(p.join(pair.path, 'layer.json'));
        final order = (index + round).isEven ? ['A', 'B'] : ['B', 'A'];
        for (final arm in order) {
          final cache = await SuperResolutionLog.cacheDirectory();
          await for (final file in cache.list()) {
            if (file.path.endsWith('.png')) await file.delete();
          }
          await _arm(
            book,
            pair,
            index,
            round,
            arm,
            erasedPath,
            layer,
            editBox,
            cache,
            profile.scale,
          );
        }
      }
    }
  } finally {
    await SuperResolutionLog.flush();
    // ignore: invalid_use_of_visible_for_testing_member
    resetFreyaPathsForTest();
    await scratch.delete(recursive: true);
  }
}

Future<void> _arm(
  Directory book,
  Directory pair,
  int page,
  int round,
  String arm,
  String erasedPath,
  TranslatedPageLayer layer,
  int editBox,
  Directory cache,
  int scale,
) async {
  final source =
      (await LocalPageSource.open(book.path) as PageSourceOpened).source;
  const bridge = GpuPresentBridge();
  final gpu = GpuPresentController(bridge);
  const viewport = Size(760, 680);
  final maxSide = math.max(layer.pageWidth, layer.pageHeight) > 1600
      ? 1600
      : null;
  try {
    while (!await gpu.present(
      source: source,
      index: 0,
      physicalSize: viewport,
    )) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    runApp(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: SizedBox.fromSize(
            size: viewport,
            child: Texture(textureId: gpu.textureId!),
          ),
        ),
      ),
    );
    var previousSerial = 0;
    Future<void> frame(
      String stage,
      Size size,
      Stopwatch timer, {
      bool enhanced = true,
    }) async {
      while (timer.elapsed < const Duration(minutes: 5)) {
        final stats = await bridge.stats();
        final serial = stats.probe['frameSerial'];
        if (serial is int &&
            serial > previousSerial &&
            stats.probe['lastAcquiredFrameSerial'] == serial &&
            stats.probe['framePageIndex'] == 0 &&
            stats.probe['usedEnhanced'] == (enhanced ? 1 : 0) &&
            stats.probe['decodedWidth'] == size.width.toInt() &&
            stats.probe['decodedHeight'] == size.height.toInt()) {
          previousSerial = serial;
          log({
            'page': page,
            'round': round,
            'arm': arm,
            'stage': stage,
            'width': size.width.toInt(),
            'height': size.height.toInt(),
            'ms': timer.elapsedMicroseconds / 1000,
            'backend': stats.probe['backend'],
            'serial': serial,
            'acquired': stats.handleOpened,
            'rss_mib': ProcessInfo.currentRss ~/ (1024 * 1024),
            'peak_rss_mib': ProcessInfo.maxRss ~/ (1024 * 1024),
          });
          return;
        }
        await Future<void>.delayed(const Duration(milliseconds: 12));
      }
      throw StateError(
        '$arm did not display $stage: ${(await bridge.stats()).probeRaw}',
      );
    }

    await frame(
      'raw',
      Size(layer.pageWidth.toDouble(), layer.pageHeight.toDouble()),
      Stopwatch()..start(),
      enhanced: false,
    );
    final ordinary = File(p.join(pair.path, '$arm-ordinary.png'));
    final first = Stopwatch()..start();
    final cleanBytes = await File(erasedPath).readAsBytes();
    await ordinary.writeAsBytes(
      await TranslatedPageRenderer.renderLayerPng(
        cleanBase: cleanBytes,
        layer: layer,
        maxSide: maxSide,
      ),
    );
    final size = (await RealSrSuperResolution.imageSizeOf(ordinary.path))!;
    final hdPage = arm == 'B'
        ? TranslatedHdPage(
            cleanBasePath: erasedPath,
            layer: layer,
            maxSide: maxSide,
          )
        : null;
    Future<void> install(String path) async {
      require(
        await gpu.replaceTranslationImage(
          source: source,
          index: 0,
          path: path,
          translated: true,
          baked: true,
          hdPage: hdPage,
          isCurrent: () => true,
        ),
        'install failed',
      );
      require(await gpu.reshowAfterInjection(0), 'redraw failed');
    }

    await install(ordinary.path);
    gpu.adoptTranslationImage(0);
    await frame('ordinary', size, first);
    final timer = Stopwatch()..start();
    await gpu.setUpscaleEnabled(true);
    await frame('hd', size * scale.toDouble(), timer);
    // ignore: invalid_use_of_visible_for_testing_member
    final hd = gpu.translationRasterForProbe(0)!;
    await File(hd).copy(p.join(pair.path, '$arm-hd.png'));
    final firstHdBytes = await File(hd).length();
    final srOutput = await cache
        .list()
        .where((f) => f.path.endsWith('.png'))
        .single;
    final cacheBefore = await srOutput.stat();
    if (arm == 'B')
      await File(srOutput.path).copy(p.join(pair.path, 'B-clean-hd.png'));
    const replacement = '改字后仍然清楚。';
    final edit = Stopwatch()..start();
    if (arm == 'B') {
      require(
        await gpu.editTranslationText(
          index: 0,
          expected: layer,
          box: editBox,
          text: replacement,
        ),
        'edit failed',
      );
    } else {
      final edited = File(p.join(pair.path, 'A-edited-ordinary.png'));
      await edited.writeAsBytes(
        await TranslatedPageRenderer.renderLayerPng(
          cleanBase: cleanBytes,
          layer: layer.withEditedText(editBox, replacement),
          maxSide: maxSide,
        ),
      );
      await install(edited.path);
      await frame('edit_ordinary', size, edit);
      gpu.adoptTranslationImage(0);
    }
    await frame('edit_hd', size * scale.toDouble(), edit);
    // ignore: invalid_use_of_visible_for_testing_member
    final editedHd = gpu.translationRasterForProbe(0)!;
    require(editedHd != hd, 'edit must produce a new raster');
    await File(editedHd).copy(p.join(pair.path, '$arm-edit-hd.png'));
    final cacheAfter = await srOutput.stat();
    final cacheCount = await cache
        .list()
        .where((f) => f.path.endsWith('.png'))
        .length;
    if (arm == 'B')
      require(
        cacheBefore.modified == cacheAfter.modified && cacheCount == 1,
        'edit modified SR cache',
      );
    log({
      'page': page,
      'round': round,
      'arm': arm,
      'stage': 'cache',
      'outputs_after_edit': cacheCount,
      'ordinary_bytes': await ordinary.length(),
      'first_hd_bytes': firstHdBytes,
      'hd_bytes': await File(editedHd).length(),
      'sr_bytes': cacheBefore.size,
      'edited_box': editBox,
    });
    final off = Stopwatch()..start();
    await gpu.setUpscaleEnabled(false);
    await frame('off', size, off);
  } finally {
    gpu.dispose();
    await gpu.enhancementsIdle;
    await source.close();
  }
}
