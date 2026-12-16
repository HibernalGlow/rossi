import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:ncnn_ohos/ncnn_ohos.dart';
import 'package:zephyr/page/setting/real_sr/service/ohos_ncnn_upscaler.dart';

void main() {
  test('分块 2x 拼接不丢边、不偏移', () {
    const width = 37;
    const height = 23;
    const padding = 7;
    final input = Uint8List(width * height * 3);
    for (var i = 0; i < width * height; i++) {
      input[i * 3] = i & 0xff;
      input[i * 3 + 1] = (i * 3) & 0xff;
      input[i * 3 + 2] = (i * 7) & 0xff;
    }

    Waifu2xResult fakeUpscale({
      required Uint8List rgb,
      required int width,
      required int height,
    }) {
      final sourceWidth = width - padding * 2;
      final sourceHeight = height - padding * 2;
      final output = Uint8List(sourceWidth * 2 * sourceHeight * 2 * 3);
      for (var y = 0; y < sourceHeight; y++) {
        for (var x = 0; x < sourceWidth; x++) {
          final sourceOffset = ((y + padding) * width + x + padding) * 3;
          for (var dy = 0; dy < 2; dy++) {
            for (var dx = 0; dx < 2; dx++) {
              final target = ((y * 2 + dy) * sourceWidth * 2 + x * 2 + dx) * 3;
              output[target] = rgb[sourceOffset];
              output[target + 1] = rgb[sourceOffset + 1];
              output[target + 2] = rgb[sourceOffset + 2];
            }
          }
        }
      }
      return Waifu2xResult(
        rgb: output,
        width: sourceWidth * 2,
        height: sourceHeight * 2,
        inputWidth: width,
        inputHeight: height,
        elapsed: Duration.zero,
        vulkanActive: false,
      );
    }

    final output = OhosNcnnUpscaler.upscaleTilesForTest(
      rgb: input,
      width: width,
      height: height,
      tileSize: 16,
      upscale: fakeUpscale,
    );

    expect(output.length, width * 2 * height * 2 * 3);
    for (var y = 0; y < height * 2; y++) {
      for (var x = 0; x < width * 2; x++) {
        final source = ((y ~/ 2) * width + (x ~/ 2)) * 3;
        final target = (y * width * 2 + x) * 3;
        expect(output[target], input[source], reason: 'pixel $x,$y r');
        expect(output[target + 1], input[source + 1], reason: 'pixel $x,$y g');
        expect(output[target + 2], input[source + 2], reason: 'pixel $x,$y b');
      }
    }
  });
}
