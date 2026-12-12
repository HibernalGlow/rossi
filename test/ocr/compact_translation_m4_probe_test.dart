/// Opt-in device probe. See the Venire manga translation research notes for
/// required environment variables and the workload behind the timing data.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_rust_bridge/flutter_rust_bridge_for_generated.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:zephyr/service/ocr/ocr_models.dart';
import 'package:zephyr/service/ocr/ocr_settings.dart';
import 'package:zephyr/service/ocr/translated_page_renderer.dart';
import 'package:zephyr/src/rust/api/mimage_onnx.dart';
import 'package:zephyr/src/rust/api/ocr.dart';
import 'package:zephyr/src/rust/frb_generated.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final env = Platform.environment;
  final samples = env['ROSSI_COMPACT_PROBE_PAGES'];
  test(
    'real OCR and ONNX with paired native-size and compact outputs',
    () async {
      final output = await Directory(env['ROSSI_COMPACT_PROBE_OUT']!)
          .create(recursive: true);
      final models = env['ROSSI_COMPACT_PROBE_OCR_MODELS']!;
      final srModel = env['ROSSI_COMPACT_PROBE_SR_MODEL'];
      final srPages = (env['ROSSI_COMPACT_PROBE_SR_PAGES'] ?? '')
          .split(',')
          .toSet();
      final lib = env['ROSSI_COMPACT_PROBE_DYLIB'];
      await RustLib.init(
        externalLibrary: lib == null ? null : ExternalLibrary.open(lib),
      );
      await TranslatedPageRenderer.ensureFontLoaded();
      addTearDown(ocrReleaseSessions);
      final rows = File(p.join(output.path, 'measurements.jsonl')).openWrite();
      addTearDown(rows.close);
      void log(Map<String, Object> row) {
        final line = jsonEncode(row);
        rows.writeln(line);
        // ignore: avoid_print
        print(line);
      }

      for (final (sampleIndex, source)
          in samples!.split(Platform.isWindows ? ';' : ':').indexed) {
        final label = p.basename(source);
        final base = p.join(output.path, '$sampleIndex-erased.png');
        final result = await ocrAnalyzePage(
          imagePath: source,
          ep: 'cpu',
          models: OcrModelPaths(
            det: p.join(models, OcrModels.detFile),
            encoder: p.join(models, OcrModels.encoderFile),
            decoder: p.join(models, OcrModels.decoderFile),
            vocab: p.join(models, OcrModels.vocabFile),
          ),
          inpaintModel: p.join(models, OcrModels.inpaintFile),
          erasedOutput: base,
        );
        expect(result.blocks, isNotEmpty);
        final erased = await File(base).readAsBytes();
        // Fixed replacement text; the timing excludes language translation.
        final text = List.generate(
          result.blocks.length,
          (i) => ['好，我们走吧。', '我明白了。', '请再等一下。', '为什么？'][i % 4],
        );
        log({
          'stage': 'ocr_and_erase',
          'page': label,
          'width': result.pageWidth,
          'height': result.pageHeight,
          'blocks': result.blocks.length,
          'detect_ms': result.detectMs.toInt(),
          'recognize_ms': result.recognizeMs.toInt(),
          'inpaint_ms': result.inpaintMs.toInt(),
        });
        final products = <String, String>{};
        for (var round = 0; round <= 5; round++) {
          for (final mode
              in round.isEven ? ['full', 'compact'] : ['compact', 'full']) {
            final timer = Stopwatch()..start();
            final png = await TranslatedPageRenderer.render(
              erasedPng: erased,
              blocks: result.blocks,
              translations: text,
              maxSide: mode == 'compact'
                  ? OcrSettings.compactLocalTranslationMaxSide
                  : null,
            );
            timer.stop();
            final path = p.join(output.path, '$sampleIndex-$mode.png');
            if (round == 5) {
              await File(path).writeAsBytes(png);
              products[mode] = path;
            }
            log({
              'stage': 'render',
              'page': label,
              'mode': mode,
              'round': round,
              'ms': timer.elapsedMicroseconds / 1000,
              'width': _u32be(png, 16),
              'height': _u32be(png, 20),
              'bytes': png.length,
            });
          }
        }
        if (srModel == null || !srPages.contains(label)) continue;
        for (var round = 0; round < 2; round++) {
          for (final mode
              in round.isEven ? ['compact', 'full'] : ['full', 'compact']) {
            final path = p.join(output.path, '$sampleIndex-$mode-sr.png');
            final timer = Stopwatch()..start();
            final details = await mimageOnnxEnhanceFile(
              inputPath: products[mode]!,
              outputPath: path,
              denoiseTileSize: 0,
              denoiseJpegOnly: true,
              upscaleModelPath: srModel,
              upscaleModelId: 'realcugan_4x',
              upscaleTileSize: 256,
            );
            timer.stop();
            final file = File(path);
            final stream = file.openSync();
            final header = stream.readSync(24);
            stream.closeSync();
            final width = _u32be(header, 16);
            final height = _u32be(header, 20);
            final input = await ui.ImmutableBuffer.fromFilePath(
              products[mode]!,
            );
            final descriptor = await ui.ImageDescriptor.encoded(input);
            expect(
              (width, height),
              (descriptor.width * 4, descriptor.height * 4),
            );
            descriptor.dispose();
            input.dispose();
            log({
              'stage': 'onnx',
              'page': label,
              'mode': mode,
              'round': round,
              'ms': timer.elapsedMicroseconds / 1000,
              'width': width,
              'height': height,
              'bytes': await file.length(),
              'details': details,
            });
          }
        }
      }
    },
    skip: samples == null,
    timeout: const Timeout(Duration(minutes: 25)),
  );
}

int _u32be(List<int> bytes, int start) =>
    bytes.skip(start).take(4).fold(0, (value, byte) => (value << 8) | byte);
