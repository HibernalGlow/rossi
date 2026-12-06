import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:zephyr/service/ocr/ocr_models.dart';

/// OCR 识别器档位（ADR-0025 Phase 1）。
enum OcrRecognizerProfile {
  ctcLight('ctc_light'),
  mangaOcrLegacy('manga_ocr');

  const OcrRecognizerProfile(this.id);
  final String id;

  static OcrRecognizerProfile fromId(String? id) =>
      OcrRecognizerProfile.values.firstWhere(
        (e) => e.id == id,
        orElse: () => OcrRecognizerProfile.mangaOcrLegacy,
      );
}

/// 轻量 CTC 漫画识别模型配置（ADR-0025 Phase 1）。
///
/// 与旧版 `manga-ocr` 权重同目录并存、互不覆盖；下载基址复用 [OcrModels.detUrl] 所在主机。
class OcrCtcModels {
  OcrCtcModels._();

  static const ctcRecFile = 'manga_ctc_rec_v0.3.onnx';
  static const ctcDictFile = 'manga_ctc_rec_v0.3_dict.txt';

  static String get _origin => Uri.parse(OcrModels.detUrl).origin;
  static const _ctcRepo = 'Kellenok/PP-OCRv6_manga';
  static const _ctcRev = 'd65838996a00ef6b1c73ca3a700d7a8c5fbbef8a';

  static String get ctcRecUrl =>
      '$_origin/$_ctcRepo/resolve/$_ctcRev/rec/manga_rec.onnx';

  static String get ctcDictUrl =>
      '$_origin/$_ctcRepo/resolve/$_ctcRev/ppocrv6_dict.txt';

  static const minBytes = <String, int>{
    OcrModels.detFile: 4 * 1000 * 1000,
    OcrModels.encoderFile: 300 * 1000 * 1000,
    OcrModels.decoderFile: 100 * 1000 * 1000,
    OcrModels.vocabFile: 20 * 1000,
    OcrModels.inpaintFile: 180 * 1000 * 1000,
    ctcRecFile: 20 * 1000 * 1000,
    ctcDictFile: 50 * 1000,
  };

  static int minBytesOf(String file) => minBytes[file] ?? 1024;

  static Future<bool> recognizeReady(OcrRecognizerProfile profile) async {
    if (profile == OcrRecognizerProfile.mangaOcrLegacy) {
      return OcrModels.recognizeReady();
    }
    for (final f in [OcrModels.detFile, ctcRecFile, ctcDictFile]) {
      if (!await _valid(f)) return false;
    }
    return true;
  }

  static Future<(List<String> ready, List<String> missing)> status(
    OcrRecognizerProfile profile,
  ) async {
    if (profile == OcrRecognizerProfile.mangaOcrLegacy) {
      return OcrModels.status();
    }
    final ready = <String>[];
    final missing = <String>[];
    for (final f in [
      OcrModels.detFile,
      ctcRecFile,
      ctcDictFile,
      OcrModels.inpaintFile,
    ]) {
      (await _valid(f) ? ready : missing).add(f);
    }
    return (ready, missing);
  }

  static Future<String> versionTag(OcrRecognizerProfile profile) async {
    if (profile == OcrRecognizerProfile.mangaOcrLegacy) {
      return OcrModels.versionTag();
    }
    const short = {
      OcrModels.detFile: 'det',
      ctcRecFile: 'ctc',
      ctcDictFile: 'dict',
      OcrModels.inpaintFile: 'lama',
    };
    final parts = <String>[];
    for (final f in short.keys) {
      final file = File(await OcrModels.pathOf(f));
      final len = await file.exists() ? await file.length() : 0;
      parts.add('${short[f]}$len');
    }
    return parts.join('-');
  }

  static Future<bool> _valid(String file) async {
    final dir = await OcrModels.directory();
    final f = File(p.join(dir.path, file));
    if (!await f.exists()) return false;
    return await f.length() >= minBytesOf(file);
  }
}
