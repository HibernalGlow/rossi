import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' show Rect;

import 'package:flutter_test/flutter_test.dart';
import 'package:zephyr/service/ocr/ocr_translator.dart';
import 'package:zephyr/service/ocr/ocr_vlm_refine.dart';
import 'package:zephyr/src/rust/api/ocr.dart';

void main() {
  test('isSuspiciousOcrText 识别截断、低置信度与重复乱码', () {
    expect(isSuspiciousOcrText('普通の台詞', truncated: false), isFalse);
    expect(isSuspiciousOcrText('普通の台詞', truncated: true), isTrue);
    expect(isSuspiciousOcrText('普通の台詞', minConfidence: 0.62), isTrue);
    expect(isSuspiciousOcrText('普通の台詞', minConfidence: 0.91), isFalse);
    expect(isSuspiciousOcrText('あああああ'), isTrue);
    expect(isSuspiciousOcrText('12345abc'), isTrue);
  });

  test('validateVlmRefinement 拦截幻觉超长文本与串号错位', () {
    const smallBox = Rect.fromLTWH(0, 0, 48, 96);
    final hallucination = validateVlmRefinement(
      original: 'はい',
      refined: 'あ' * 80,
      box: smallBox,
    );
    expect(hallucination.accepted, isFalse);
    expect(hallucination.reason, startsWith('capacity'));

    final shifted = validateVlmRefinement(
      original: '今日はいい天気ですね',
      refined: '全く別の台詞です',
      box: const Rect.fromLTWH(0, 0, 200, 300),
    );
    expect(shifted.accepted, isFalse);
    expect(shifted.reason, startsWith('dice'));

    final valid = validateVlmRefinement(
      original: '今日はいい天気ですね',
      refined: '今日はいい天気ですね！',
      box: const Rect.fromLTWH(0, 0, 200, 300),
    );
    expect(valid.accepted, isTrue);
  });

  test('OcrVlmRefiner 命中 SHA-1 磁盘缓存后不再重复请求端点', () async {
    final cacheDir = await Directory.systemTemp.createTemp('rossi_vlm_cache_');
    addTearDown(() => cacheDir.delete(recursive: true));

    var askCalls = 0;
    final refiner = OcrVlmRefiner(
      crop: (_, _) async => Uint8List.fromList([1, 2, 3, 4, 5]),
      askBatch: (crops, _) async {
        askCalls++;
        return List.filled(crops.length, '今日はいい天気だ！');
      },
      cacheRoot: () async => cacheDir,
    );

    final blocks = [
      OcrBlock(
        quad: Float32List.fromList([0, 0, 180, 0, 180, 260, 0, 260]),
        text: '今日はいい天気',
        boxes: 1,
        truncated: true,
      ),
    ];
    const config = OcrTranslationConfig(
      baseUrl: 'http://127.0.0.1:11434/v1',
      model: 'qwen2.5-vl',
    );

    final first = await refiner.refineBlocks(
      imagePath: 'dummy.png',
      blocks: blocks,
      config: config,
    );
    expect(askCalls, 1);
    expect(first.first.text, '今日はいい天気だ！');
    expect(first.first.truncated, isFalse);

    final second = await refiner.refineBlocks(
      imagePath: 'dummy.png',
      blocks: blocks,
      config: config,
    );
    expect(askCalls, 1, reason: '相同裁图与模型应直接命中 SHA-1 磁盘缓存');
    expect(second.first.text, '今日はいい天気だ！');
  });
}
