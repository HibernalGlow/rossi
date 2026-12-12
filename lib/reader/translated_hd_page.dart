import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as image;
import 'package:path/path.dart' as p;
import 'package:zephyr/service/ocr/translated_page_layer.dart';
import 'package:zephyr/service/ocr/translated_page_renderer.dart';

const translatedHdMaxPixels = 32 * 1024 * 1024;

/// Background identity is independent of the text revision. Only a fully
/// lettered raster may be sent to the reader's enhanced track.
class TranslatedHdPage {
  TranslatedHdPage({
    required this.cleanBasePath,
    required this.layer,
    this.maxSide,
  });

  final String cleanBasePath;
  final int? maxSide;
  TranslatedPageLayer layer;
  int editTicket = 0;
  File? editedOrdinary;
  File? letteredHd;
  String? enhancedBasePath;
  int? enhancedEpoch;

  Future<File?> prepareInput(Directory scratch) async {
    final limit = maxSide;
    if (limit == null || math.max(layer.pageWidth, layer.pageHeight) <= limit) {
      return null;
    }
    final target = File(p.join(scratch.path, 'clean-input.png'));
    final resized = await TranslatedPageRenderer.resizeCleanBase(
      await File(cleanBasePath).readAsBytes(),
      limit,
    );
    await writeFastPng(target, resized);
    return target;
  }

  static Future<void> bake({
    required String basePath,
    required TranslatedPageLayer layer,
    required File target,
    int? maxSide,
  }) async {
    final raster = await TranslatedPageRenderer.bakeLayerImage(
      cleanBase: await File(basePath).readAsBytes(),
      layer: layer,
      maxSide: maxSide,
    );
    await writeFastPng(target, raster);
  }

  /// The existing native track accepts file paths. Do not run Skia's default
  /// PNG compressor (or a lossy codec) on every edit; encode in a worker.
  static Future<void> writeFastPng(File target, ui.Image raster) async {
    try {
      final bytes = await raster.toByteData(
        format: ui.ImageByteFormat.rawStraightRgba,
      );
      if (bytes == null) throw StateError('Could not read the lettered raster');
      await compute(_writePng, (
        path: target.path,
        width: raster.width,
        height: raster.height,
        bytes: bytes,
      ));
    } finally {
      raster.dispose();
    }
  }
}

void _writePng(({String path, int width, int height, ByteData bytes}) args) {
  final rgba = image.Image.fromBytes(
    width: args.width,
    height: args.height,
    bytes: args.bytes.buffer,
    bytesOffset: args.bytes.offsetInBytes,
    numChannels: 4,
  );
  File(args.path).writeAsBytesSync(
    image.PngEncoder(level: 1, filter: image.PngFilter.none).encode(rgba),
  );
}
