import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:venire_media_ai/venire_media_ai.dart';
import 'package:zephyr/page/setting/real_sr/service/denoise_model_download.dart';
import 'package:zephyr/page/setting/real_sr/service/image_enhancement_file_cache.dart';
import 'package:zephyr/page/setting/real_sr/service/real_sr_settings.dart';
import 'package:zephyr/src/rust/api/mimage_onnx.dart' as native;
import 'package:zephyr/util/storage/get_path.dart';

@immutable
class MangaColorOptions {
  const MangaColorOptions({
    this.enabled = false,
    this.monochromeOnly = true,
    this.chroma = 100,
    this.light = 0,
  });
  final bool enabled;
  final bool monochromeOnly;
  final int chroma;
  final int light;
  MangaColorOptions copyWith({
    bool? enabled,
    bool? monochromeOnly,
    int? chroma,
    int? light,
  }) => MangaColorOptions(
    enabled: enabled ?? this.enabled,
    monochromeOnly: monochromeOnly ?? this.monochromeOnly,
    chroma: (chroma ?? this.chroma).clamp(0, 100),
    light: (light ?? this.light).clamp(0, 25),
  );
  String get cacheKey =>
      'mlc512_lab1_${MangaColorizerCatalog.generator.revision}_${monochromeOnly ? 1 : 0}_${chroma}_$light';

  static Future<MangaColorOptions> load() async {
    final prefs = await SharedPreferences.getInstance();
    return const MangaColorOptions().copyWith(
      enabled: prefs.getBool('mlc.enabled'),
      monochromeOnly: prefs.getBool('mlc.mono'),
      chroma: prefs.getInt('mlc.chroma'),
      light: prefs.getInt('mlc.light'),
    );
  }

  Future<void> save() async {
    final prefs = await SharedPreferences.getInstance();
    final safe = copyWith();
    await prefs.setBool('mlc.mono', monochromeOnly);
    await prefs.setInt('mlc.chroma', safe.chroma);
    await prefs.setInt('mlc.light', safe.light);
    await prefs.setBool('mlc.enabled', enabled);
    MangaColorizer.invalidate();
  }
}

enum MangaColorResult { applied, skipped, failed, stale }

/// Shared by the settings page, reader sheet and enhancement queue.
abstract final class MangaColorizer {
  static final model = MangaColorizerCatalog.generator;
  static final changes = ValueNotifier(0);
  static final failed = ValueNotifier(false);
  static final _cache = ImageEnhancementFileCache();
  static void invalidate() {
    failed.value = false;
    changes.value++;
  }

  static Future<MangaColorizerStore> _store() async =>
      MangaColorizerStore(modelsDir: await getSharedModelsPath());

  static Future<void> _registry(
    MangaColorizerStore store, {
    required bool remove,
  }) => native.mangaColorizerRegistry(
    modelsDir: store.modelsDir,
    modelId: model.id,
    fileName: model.fileName,
    sha256: model.sha256,
    remove: remove,
  );

  static (String, DateTime, DateTime)? _verified;
  static Future<String?>? _checking;
  static Future<String?> verifiedPath() =>
      _checking ??= _inspect().whenComplete(() => _checking = null);
  static Future<String?> _inspect() async {
    final store = await _store();
    final path = store.pathFor(model);
    final file = File(path);
    if (!await file.exists()) {
      _verified = null;
      await _registry(store, remove: true);
      return null;
    }
    final state = await store.state(model);
    if (state != MangaColorizerInstallState.installed) {
      _verified = null;
      await _registry(store, remove: true);
      return null;
    }
    final stat = await file.stat();
    final identity = (path, stat.modified, stat.changed);
    if (_verified != identity) {
      _verified = null;
      await _registry(store, remove: false);
      _verified = identity;
    }
    return path;
  }

  static final downloads = DenoiseModelDownload(
    inspect: () async => await verifiedPath() == null ? 0 : model.sizeBytes,
    transfer: (progress, verifying) async {
      final store = await _store();
      await store.install(
        model,
        onProgress: (bytes, total) => progress(bytes, total ?? model.sizeBytes),
      );
      verifying();
      _verified = null;
      await verifiedPath();
      invalidate();
    },
    remove: () async {
      final store = await _store();
      await _registry(store, remove: true);
      _verified = null;
      invalidate();
    },
  );

  static Future<MangaColorJob?> active() async {
    try {
      if (!supportsMImageOnnx) return null;
      final revision = changes.value;
      final options = await MangaColorOptions.load();
      if (!options.enabled) return null;
      final path = await verifiedPath();
      if (path == null || changes.value != revision) return null;
      return MangaColorJob(options, path, revision);
    } catch (error) {
      debugPrint('Manga colorizer unavailable: $error');
      failed.value = true;
      return null;
    }
  }

  static Future<String?> processFile(
    String input, {
    MangaColorJob? job,
    Directory? directory,
  }) async {
    final current = job ?? await active();
    if (current == null) return null;
    try {
      final output = await _cache.process(
        sourcePath: input,
        cacheDirectory:
            directory ??
            Directory(p.join(await getCachePath(), 'reader_image_processing')),
        pipelineKey: current.options.cacheKey,
        stages: [
          (src, dst) async =>
              await current.run(src, dst) == MangaColorResult.applied,
        ],
      );
      return current.isCurrent ? output : null;
    } catch (error) {
      debugPrint('Manga colorizer cache: $error');
      failed.value = true;
      return null;
    }
  }
}

class MangaColorJob {
  MangaColorJob(
    this.options,
    this.path,
    this.revision, {
    this.infer = native.mangaColorizeFile,
  });
  final MangaColorOptions options;
  final String path;
  final int revision;
  final Future<String?> Function({
    required String inputPath,
    required String outputPath,
    required String modelPath,
    required double chromaWeight,
    required double modelLuminanceWeight,
    required bool monochromeOnly,
  })
  infer;
  bool get isCurrent => revision == MangaColorizer.changes.value;

  // A long scrolling list must not decode many full-size pages concurrently.
  static Future<void> _tail = Future.value();
  Future<MangaColorResult> run(
    String input,
    String output, {
    bool Function()? accepts,
  }) async {
    final previous = _tail;
    final gate = Completer<void>();
    _tail = gate.future;
    bool current() => isCurrent && (accepts?.call() ?? true);
    try {
      await previous;
      if (!current()) return MangaColorResult.stale;
      final summary = await infer(
        inputPath: input,
        outputPath: output,
        modelPath: path,
        chromaWeight: options.chroma / 100,
        modelLuminanceWeight: options.light / 100,
        monochromeOnly: options.monochromeOnly,
      );
      if (!current()) return MangaColorResult.stale;
      if (summary == null) return MangaColorResult.skipped;
      MangaColorizer.failed.value = false;
      debugPrint(summary);
      return MangaColorResult.applied;
    } catch (error) {
      if (!current()) return MangaColorResult.stale;
      debugPrint('Manga colorization failed: $error');
      MangaColorizer.failed.value = true;
      return MangaColorResult.failed;
    } finally {
      gate.complete();
    }
  }
}
