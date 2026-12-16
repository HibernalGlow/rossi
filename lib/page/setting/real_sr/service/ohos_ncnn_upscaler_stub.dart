/// 非鸿蒙 / Web 上的 waifu2x 占位实现。
///
/// 与 `ohos_ncnn_upscaler_io.dart` 保持同样的公开 API，但没有任何 FFI 依赖：
/// 调用方（`RealSrSuperResolution`）先看 [OhosNcnnUpscaler.libraryAvailable]，
/// 为 false 时不会真正调用 [OhosNcnnUpscaler.upscale]。
library;

import 'dart:typed_data';

/// 当前平台是否可用 ncnn 推理（非鸿蒙恒为 false）。
class OhosNcnnUpscaler {
  OhosNcnnUpscaler._();

  /// 没有 `libncnn.so`，永不可用。
  static bool get libraryAvailable => false;

  /// 仅供单元测试：占位实现没有推理后端。
  static Uint8List upscaleTilesForTest({
    required Uint8List rgb,
    required int width,
    required int height,
    required int tileSize,
    Object? upscale,
  }) {
    throw UnsupportedError('ncnn upscale is only available on OHOS');
  }

  /// 占位实现：不会在非鸿蒙平台被调用。
  static Future<void> upscale({
    required String inputPath,
    required String outputPath,
    required int tileSize,
    required String paramPath,
    required String modelPath,
    bool useVulkan = true,
  }) {
    throw UnsupportedError('ncnn upscale is only available on OHOS');
  }
}
