import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zephyr/page/setting/real_sr/service/image_enhancement_file_cache.dart';
import 'package:zephyr/page/setting/real_sr/service/manga_colorizer.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'color settings persist and clamp the independent fusion weights',
    () async {
      SharedPreferences.setMockInitialValues({});
      final options = const MangaColorOptions(
        enabled: true,
        monochromeOnly: false,
        chroma: 120,
        light: 99,
      ).copyWith();
      await options.save();
      final loaded = await MangaColorOptions.load();
      expect(loaded.enabled, isTrue);
      expect(loaded.monochromeOnly, isFalse);
      expect(loaded.chroma, 100);
      expect(loaded.light, 25);
      expect(loaded.cacheKey, contains('a7f6e8c3'));
    },
  );

  test(
    'stale and failed inference do not become successful reader output',
    () async {
      SharedPreferences.setMockInitialValues({});
      final model = MangaColorizer.model;
      final options = const MangaColorOptions();
      var revision = MangaColorizer.changes.value;
      final job = MangaColorJob(
        options,
        '/model.onnx',
        revision,
        infer:
            ({
              required inputPath,
              required outputPath,
              required modelPath,
              required chromaWeight,
              required modelLuminanceWeight,
              required monochromeOnly,
            }) async {
              MangaColorizer.invalidate();
              return 'stale output';
            },
      );
      expect(await job.run('/source.png', '/out.png'), MangaColorResult.stale);
      revision = MangaColorizer.changes.value;
      final failed = MangaColorJob(
        options,
        model.fileName,
        revision,
        infer: ({
          required inputPath,
          required outputPath,
          required modelPath,
          required chromaWeight,
          required modelLuminanceWeight,
          required monochromeOnly,
        }) async => throw StateError('fixture failure'),
      );
      expect(
        await failed.run('/source.png', '/out.png'),
        MangaColorResult.failed,
      );
      expect(MangaColorizer.failed.value, isTrue);
    },
  );
  test(
    'reader cache reuses the completed colorization for the same recipe',
    () async {
      SharedPreferences.setMockInitialValues({});
      final root = await Directory.systemTemp.createTemp('manga-color-cache-');
      addTearDown(() => root.delete(recursive: true));
      final source = File('${root.path}/source.png')
        ..writeAsBytesSync([1, 2, 3, 4]);
      var runs = 0;
      final job = MangaColorJob(
        const MangaColorOptions(),
        '/weights.onnx',
        MangaColorizer.changes.value,
        infer:
            ({
              required inputPath,
              required outputPath,
              required modelPath,
              required chromaWeight,
              required modelLuminanceWeight,
              required monochromeOnly,
            }) async {
              runs++;
              await File(outputPath)
                  .writeAsBytes(await File(inputPath).readAsBytes());
              return 'cached';
            },
      );
      final cache = ImageEnhancementFileCache();
      Future<String?> process() => cache.process(
        sourcePath: source.path,
        cacheDirectory: root,
        pipelineKey: job.options.cacheKey,
        stages: [
          (input, output) async =>
              await job.run(input, output) == MangaColorResult.applied,
        ],
      );
      final first = await process();
      final second = await process();
      expect(first, second);
      expect(runs, 1);
    },
  );
}
