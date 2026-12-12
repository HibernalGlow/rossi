/// Opt-in macOS probe for the real presenter/texture and ONNX file path.
library;

import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zephyr/gpu/gpu_present_bridge.dart';
import 'package:zephyr/page/setting/real_sr/service/real_sr_settings.dart';
import 'package:zephyr/page/setting/real_sr/service/real_sr_super_resolution.dart';
import 'package:zephyr/reader/gpu_present_controller.dart';
import 'package:zephyr/reader/local_page_source.dart';
import 'package:zephyr/reader/page_source.dart';
import 'package:zephyr/service/app_identity/freya_paths.dart';
import 'package:zephyr/type/enum.dart';
import 'package:zephyr/util/rust/rust_loader.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await _runProbe();
    stdout.writeln('PASS translated GPU probe');
    exit(0);
  } catch (error, stack) {
    stderr.writeln('$error\n$stack');
    exit(1);
  }
}

void _require(bool ok, String reason) {
  if (!ok) throw StateError(reason);
}

Future<void> _runProbe() async {
  if (!Platform.isMacOS) throw UnsupportedError('macOS only');
  const original = String.fromEnvironment('ROSSI_GPU_PROBE_ORIGINAL');
  const translated = String.fromEnvironment('ROSSI_GPU_PROBE_TRANSLATED');
  const model = String.fromEnvironment('ROSSI_GPU_PROBE_MODEL');
  _require(
    original.isNotEmpty && translated.isNotEmpty && model.isNotEmpty,
    'Set ROSSI_GPU_PROBE_ORIGINAL, ROSSI_GPU_PROBE_TRANSLATED, and ROSSI_GPU_PROBE_MODEL via --dart-define.',
  );
  final scratch = await Directory.systemTemp.createTemp(
    'rossi_gpu_translation_probe_',
  );
  try {
    await _verify(scratch, original, translated, model);
  } finally {
    // ignore: invalid_use_of_visible_for_testing_member
    resetFreyaPathsForTest();
    await scratch.delete(recursive: true);
  }
}

Future<void> _verify(
  Directory scratch,
  String original,
  String translated,
  String model,
) async {
  await initRustLib();
  // The probe must never modify the installed app’s preferences.
  // ignore: invalid_use_of_visible_for_testing_member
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
  final book = await Directory(p.join(scratch.path, 'source')).create();
  await File(original).copy(p.join(book.path, p.basename(original)));
  final modelDir = await Directory(
    p.join(scratch.path, 'super_resolution', 'mimage_onnx'),
  ).create(recursive: true);
  await File(model)
      .copy(p.join(modelDir.path, 'realcugan_4x_conservative.onnx'));
  final source =
      (await LocalPageSource.open(book.path) as PageSourceOpened).source;
  const bridge = GpuPresentBridge();
  final controller = GpuPresentController(bridge);
  try {
    const viewport = Size(750, 650);
    bool ready = false;
    for (var i = 0; i < 100 && !ready; i++) {
      ready = await controller.present(
        source: source,
        index: 0,
        physicalSize: viewport,
      );
      if (!ready) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
    }
    _require(ready, (await bridge.stats()).error);
    runApp(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: SizedBox.fromSize(
            size: viewport,
            child: Texture(textureId: controller.textureId!),
          ),
        ),
      ),
    );
    final rawSize = (await RealSrSuperResolution.imageSizeOf(original))!;
    final bakedSize = (await RealSrSuperResolution.imageSizeOf(translated))!;
    _require(
      bakedSize.width < rawSize.width,
      'Fixture requires a compact translation.',
    );
    var lastAcquired = 0;
    Future<void> seeFrame(String stage, Size size, bool enhanced) async {
      final timer = Stopwatch()..start();
      while (timer.elapsed < const Duration(seconds: 140)) {
        final stats = await bridge.stats();
        if (stats.handleOpened > lastAcquired &&
            stats.probe['usedEnhanced'] == (enhanced ? 1 : 0) &&
            stats.probe['decodedWidth'] == size.width.toInt() &&
            stats.probe['decodedHeight'] == size.height.toInt()) {
          lastAcquired = stats.handleOpened;
          stdout.writeln(
            '$stage: ${size.width.toInt()}x${size.height.toInt()} '
            'backend=${stats.probe['backend']} acquired=${stats.handleOpened}',
          );
          return;
        }
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
      throw StateError(
        '$stage not acquired: ${(await bridge.stats()).probeRaw}',
      );
    }

    await seeFrame('raw', rawSize, false);
    _require(
      await controller.replaceTranslationImage(
        source: source,
        index: 0,
        path: translated,
        translated: true,
        baked: true,
        isCurrent: () => true,
      ),
      'Translation injection failed.',
    );
    _require(
      await controller.reshowAfterInjection(0),
      'Translation redraw failed.',
    );
    controller.adoptTranslationImage(0);
    await seeFrame('translated', bakedSize, true);
    await controller.setUpscaleEnabled(true);
    await seeFrame('translated_sr', bakedSize * 4, true);
    await controller.setUpscaleEnabled(false);
    await seeFrame('translated_after_sr_off', bakedSize, true);
  } finally {
    controller.dispose();
    await controller.enhancementsIdle;
    await source.close();
  }
}
