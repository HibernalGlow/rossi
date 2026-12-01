import 'dart:io';

import 'package:path/path.dart' as p;

/// MangaJaNai V1 黑白漫画超分覆盖层模式（不替换常规主模型，按需叠加）。
enum MangaOverlayMode {
  off('off'),
  monochromeOnly('monochromeOnly'),
  allPages('allPages');

  const MangaOverlayMode(this.id);
  final String id;

  static MangaOverlayMode fromId(String? raw) {
    for (final value in values) {
      if (value.id == raw) return value;
    }
    return MangaOverlayMode.off;
  }
}

/// MangaJaNai V1 目标倍率策略。
enum MangaScaleMode {
  auto('auto'),
  x2('2x'),
  x4('4x');

  const MangaScaleMode(this.id);
  final String id;

  static MangaScaleMode fromId(String? raw) {
    for (final value in values) {
      if (value.id == raw) return value;
    }
    return MangaScaleMode.auto;
  }
}

/// MangaJaNai V1 按需下载与模型选择配置（模型归属 the-database，CC BY-NC 4.0 / CC BY-NC-SA 4.0，不随安装包分发）。
abstract final class MangaJaNaiModelConfig {
  static const String baseUrl =
      'https://github.com/MikageSawatari/mimageviewer/releases/download/mangajanai-model-v1';
  static const String indexFileName = 'mangajanai-model-index.json';
  static const String installMarkerFile = 'INSTALL_OK';
  static const int defaultMonoTolerance = 12;
  static const int minMonoTolerance = 1;
  static const int maxMonoTolerance = 64;

  static int clampTolerance(int value) =>
      value.clamp(minMonoTolerance, maxMonoTolerance);

  static const List<int> heightBands = [
    1200,
    1300,
    1400,
    1500,
    1600,
    1920,
    2048,
  ];

  static const Map<String, String> modelFiles = {
    'mangajanai_2x_1200p': '2x_MangaJaNai_1200p_V1_ESRGAN_70k_fp16.onnx',
    'mangajanai_2x_1300p': '2x_MangaJaNai_1300p_V1_ESRGAN_75k_fp16.onnx',
    'mangajanai_2x_1400p': '2x_MangaJaNai_1400p_V1_ESRGAN_70k_fp16.onnx',
    'mangajanai_2x_1500p': '2x_MangaJaNai_1500p_V1_ESRGAN_90k_fp16.onnx',
    'mangajanai_2x_1600p': '2x_MangaJaNai_1600p_V1_ESRGAN_90k_fp16.onnx',
    'mangajanai_2x_1920p': '2x_MangaJaNai_1920p_V1_ESRGAN_70k_fp16.onnx',
    'mangajanai_2x_2048p': '2x_MangaJaNai_2048p_V1_ESRGAN_95k_fp16.onnx',
    'mangajanai_4x_1200p': '4x_MangaJaNai_1200p_V1_ESRGAN_70k_fp16.onnx',
    'mangajanai_4x_1300p': '4x_MangaJaNai_1300p_V1_ESRGAN_75k_fp16.onnx',
    'mangajanai_4x_1400p': '4x_MangaJaNai_1400p_V1_ESRGAN_105k_fp16.onnx',
    'mangajanai_4x_1500p': '4x_MangaJaNai_1500p_V1_ESRGAN_105k_fp16.onnx',
    'mangajanai_4x_1600p': '4x_MangaJaNai_1600p_V1_ESRGAN_70k_fp16.onnx',
    'mangajanai_4x_1920p': '4x_MangaJaNai_1920p_V1_ESRGAN_105k_fp16.onnx',
    'mangajanai_4x_2048p': '4x_MangaJaNai_2048p_V1_ESRGAN_70k_fp16.onnx',
  };

  static const List<String> licenseFiles = [
    'LICENSE',
    'LICENSE-1.0.0',
    'NOTICE',
  ];

  static Directory packDir(Directory onnxRoot) =>
      Directory(p.join(onnxRoot.path, 'mangajanai'));

  /// 按图片高度与倍率策略匹配 MangaJaNai V1 模型 ID（与 Rust 侧一致）。
  static String selectModelId(int imageHeight, MangaScaleMode scaleMode) {
    var bestBand = heightBands.first;
    var bestDiff = (bestBand - imageHeight).abs();
    for (final band in heightBands.skip(1)) {
      final diff = (band - imageHeight).abs();
      if (diff < bestDiff) {
        bestDiff = diff;
        bestBand = band;
      }
    }
    final use2x = switch (scaleMode) {
      MangaScaleMode.x2 => true,
      MangaScaleMode.x4 => false,
      MangaScaleMode.auto => imageHeight >= 1080,
    };
    return 'mangajanai_${use2x ? '2x' : '4x'}_${bestBand}p';
  }

  static int expectedScaleForModelId(String modelId) =>
      modelId.startsWith('mangajanai_2x_') ? 2 : 4;

  static Future<bool> isPackInstalled(Directory packDirectory) async {
    if (!packDirectory.existsSync()) return false;
    final marker = File(p.join(packDirectory.path, installMarkerFile));
    if (!marker.existsSync()) return false;
    for (final fileName in modelFiles.values) {
      final file = File(p.join(packDirectory.path, fileName));
      if (!file.existsSync() || await file.length() < 1024) {
        return false;
      }
    }
    for (final doc in licenseFiles) {
      final file = File(p.join(packDirectory.path, doc));
      if (!file.existsSync()) {
        return false;
      }
    }
    return true;
  }
}
