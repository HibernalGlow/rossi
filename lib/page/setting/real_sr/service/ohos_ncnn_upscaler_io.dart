import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:ncnn_ohos/ncnn_ohos.dart';

/// OHOS 端的 waifu2x 2x 超分。
///
/// ncnn 推理放在临时 isolate 中执行，避免阻塞 UI；模型由设置页动态下载到
/// `super_resolution/`，不随 HAP 分发。
typedef Waifu2xTileRunner = Waifu2xResult Function({
  required Uint8List rgb,
  required int width,
  required int height,
});

class OhosNcnnUpscaler {
  OhosNcnnUpscaler._();

  static const int _padding = 7;
  static const int _overlap = 16;

  static bool get libraryAvailable {
    try {
      Ncnn.open();
      return true;
    } catch (_) {
      return false;
    }
  }

  /// 仅供单元测试注入 2x 推理函数，验证分块拼接。
  @visibleForTesting
  static Uint8List upscaleTilesForTest({
    required Uint8List rgb,
    required int width,
    required int height,
    required int tileSize,
    required Waifu2xTileRunner upscale,
  }) {
    return _upscaleTiles(
      upscale: upscale,
      rgb: rgb,
      width: width,
      height: height,
      tileSize: tileSize,
    );
  }

  /// 将 [inputPath] 的 PNG 图片 2x 超分并写入 [outputPath]（PNG）。
  static Future<void> upscale({
    required String inputPath,
    required String outputPath,
    required int tileSize,
    required String paramPath,
    required String modelPath,
    bool useVulkan = true,
  }) async {
    final input = await _decodeRgb(inputPath);
    final param = await File(paramPath).readAsBytes();
    final model = await File(modelPath).readAsBytes();
    final inputRgb = input.rgb;
    final inputWidth = input.width;
    final inputHeight = input.height;
    final rgb = await compute(_upscaleRgbInIsolate, <String, Object>{
      'rgb': inputRgb,
      'width': inputWidth,
      'height': inputHeight,
      'tileSize': tileSize,
      'param': param,
      'model': model,
      'useVulkan': useVulkan,
    });
    await _writePng(outputPath, rgb, input.width * 2, input.height * 2);
  }

  static Future<_RgbImage> _decodeRgb(String path) async {
    final bytes = await File(path).readAsBytes();
    final codec = await ui.instantiateImageCodec(bytes);
    final frame = await codec.getNextFrame();
    final image = frame.image;
    try {
      final raw = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      if (raw == null) {
        throw StateError('图片解码失败: $path');
      }
      final rgba = raw.buffer.asUint8List(raw.offsetInBytes, raw.lengthInBytes);
      final width = image.width;
      final height = image.height;
      final rgb = Uint8List(width * height * 3);
      for (var i = 0; i < width * height; i++) {
        final s = i * 4;
        final d = i * 3;
        rgb[d] = rgba[s];
        rgb[d + 1] = rgba[s + 1];
        rgb[d + 2] = rgba[s + 2];
      }
      return _RgbImage(rgb: rgb, width: width, height: height);
    } finally {
      image.dispose();
      codec.dispose();
    }
  }

  static Future<void> _writePng(
    String path,
    Uint8List rgb,
    int width,
    int height,
  ) async {
    final rgba = Uint8List(width * height * 4);
    for (var i = 0; i < width * height; i++) {
      final s = i * 3;
      final d = i * 4;
      rgba[d] = rgb[s];
      rgba[d + 1] = rgb[s + 1];
      rgba[d + 2] = rgb[s + 2];
      rgba[d + 3] = 255;
    }
    final completer = Completer<ui.Image>();
    ui.decodeImageFromPixels(
      rgba,
      width,
      height,
      ui.PixelFormat.rgba8888,
      completer.complete,
    );
    final image = await completer.future;
    try {
      final encoded = await image.toByteData(format: ui.ImageByteFormat.png);
      if (encoded == null) {
        throw StateError('PNG 编码失败: $path');
      }
      final bytes = encoded.buffer.asUint8List(
        encoded.offsetInBytes,
        encoded.lengthInBytes,
      );
      await File(path).writeAsBytes(bytes, flush: true);
    } finally {
      image.dispose();
    }
  }
}

class _RgbImage {
  const _RgbImage({
    required this.rgb,
    required this.width,
    required this.height,
  });

  final Uint8List rgb;
  final int width;
  final int height;
}

Uint8List _upscaleRgbInIsolate(Map<String, Object> args) {
  final rgb = args['rgb']! as Uint8List;
  final width = args['width']! as int;
  final height = args['height']! as int;
  final tileSize = args['tileSize']! as int;
  final param = args['param']! as Uint8List;
  final model = args['model']! as Uint8List;
  final useVulkan = args['useVulkan'] as bool? ?? true;

  final ncnn = Ncnn.open();
  // 默认优先使用 Vulkan；若当前库未编入 Vulkan、设备无可用 Vulkan GPU（如模拟器），
  // 或用户在设置页开启了「使用 CPU 超分」，则回退到 CPU 推理。
  final canUseVulkan = useVulkan && ncnn.supportsVulkan && ncnn.gpuCount != 0;
  final session = ncnn.openWaifu2x(
    param: param,
    model: model,
    useVulkan: canUseVulkan,
  );
  try {
    return _upscaleTiles(
      upscale: session.infer,
      rgb: rgb,
      width: width,
      height: height,
      tileSize: tileSize,
    );
  } finally {
    session.dispose();
  }
}

Uint8List _upscaleTiles({
  required Waifu2xTileRunner upscale,
  required Uint8List rgb,
  required int width,
  required int height,
  required int tileSize,
}) {
  final tile = tileSize <= 0 ? math.max(width, height) : math.max(32, tileSize);
  final outputWidth = width * 2;
  final outputHeight = height * 2;
  final output = Uint8List(outputWidth * outputHeight * 3);

  for (var oy = 0; oy < height; oy += tile) {
    final ey = math.min(height, oy + tile);
    final sy = math.max(0, oy - OhosNcnnUpscaler._overlap);
    final ye = math.min(height, ey + OhosNcnnUpscaler._overlap);
    for (var ox = 0; ox < width; ox += tile) {
      final ex = math.min(width, ox + tile);
      final sx = math.max(0, ox - OhosNcnnUpscaler._overlap);
      final xe = math.min(width, ex + OhosNcnnUpscaler._overlap);

      final sourceWidth = xe - sx;
      final sourceHeight = ye - sy;
      final source = _cropRgb(
        rgb,
        width,
        height,
        sx,
        sy,
        sourceWidth,
        sourceHeight,
      );
      final padded = _padReplicate(
        source,
        sourceWidth,
        sourceHeight,
        OhosNcnnUpscaler._padding,
      );
      final result = upscale(
        rgb: padded,
        width: sourceWidth + OhosNcnnUpscaler._padding * 2,
        height: sourceHeight + OhosNcnnUpscaler._padding * 2,
      );
      if (result.width != sourceWidth * 2 ||
          result.height != sourceHeight * 2) {
        throw StateError(
          'waifu2x 输出尺寸异常: ${result.width}x${result.height}, '
          '期望 ${sourceWidth * 2}x${sourceHeight * 2}',
        );
      }

      // 把本块覆盖的输出区域复制到总输出；块之间保留 overlap 的上下文，
      // 只使用每块中心的 [ox, ex) × [oy, ey) 区域。
      for (var y = oy; y < ey; y++) {
        final srcRow = (y - sy) * 2;
        final dstRow = y * 2;
        final srcOffset = (srcRow * result.width + (ox - sx) * 2) * 3;
        final sourceLength = (ex - ox) * 2 * 3;
        for (var dy = 0; dy < 2; dy++) {
          final dstOffset = ((dstRow + dy) * outputWidth + ox * 2) * 3;
          output.setRange(
            dstOffset,
            dstOffset + sourceLength,
            result.rgb,
            srcOffset + dy * result.width * 3,
          );
        }
      }
    }
  }
  return output;
}

Uint8List _cropRgb(
  Uint8List rgb,
  int srcWidth,
  int srcHeight,
  int x,
  int y,
  int width,
  int height,
) {
  final out = Uint8List(width * height * 3);
  for (var row = 0; row < height; row++) {
    final sourceOffset = ((y + row) * srcWidth + x) * 3;
    final targetOffset = row * width * 3;
    out.setRange(targetOffset, targetOffset + width * 3, rgb, sourceOffset);
  }
  return out;
}

Uint8List _padReplicate(Uint8List rgb, int width, int height, int padding) {
  final outWidth = width + padding * 2;
  final outHeight = height + padding * 2;
  final out = Uint8List(outWidth * outHeight * 3);
  for (var y = 0; y < outHeight; y++) {
    final sy = (y - padding).clamp(0, height - 1);
    for (var x = 0; x < outWidth; x++) {
      final sx = (x - padding).clamp(0, width - 1);
      final sourceOffset = (sy * width + sx) * 3;
      final targetOffset = (y * outWidth + x) * 3;
      out[targetOffset] = rgb[sourceOffset];
      out[targetOffset + 1] = rgb[sourceOffset + 1];
      out[targetOffset + 2] = rgb[sourceOffset + 2];
    }
  }
  return out;
}
