import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;
import 'package:zephyr/network/http/wind_http.dart';
import 'package:zephyr/service/ocr/ocr_log.dart';
import 'package:zephyr/service/ocr/ocr_service.dart';
import 'package:zephyr/service/ocr/ocr_translator.dart';
import 'package:zephyr/service/ocr/translated_page_layer.dart';
import 'package:zephyr/src/rust/api/ocr.dart';

/// 低置信度 / 可疑块 VLM 视觉精修（ADR-0025 Phase 2.2）。
///
/// 洁净室实现：复用用户已配置的 OpenAI-compatible 端点，仅对低置信度或疑似乱码块
/// 裁图批量重读，并通过几何容量校验、二元组 Dice 防串号校验与裁图 SHA-1 磁盘缓存
/// 防止幻觉、串号与重复计费。

/// 判断一块 OCR 文本是否值得送 VLM 重读。
bool isSuspiciousOcrText(
  String text, {
  bool truncated = false,
  double? minConfidence,
  double confidenceThreshold = 0.75,
}) {
  if (truncated) return true;
  if (minConfidence != null && minConfidence < confidenceThreshold) return true;
  final trimmed = text.trim();
  if (trimmed.isEmpty) return true;
  // 包含替换符 U+FFFD。
  if (trimmed.contains('\uFFFD')) return true;
  // 连续 4 个以上完全相同的字符（常见 CTC 重复吐字或边框误识）。
  if (RegExp(r'(.)\1{3,}').hasMatch(trimmed)) return true;
  // 多字块中孤立 ASCII 符号/数字占比过高（> 60%）。
  if (trimmed.length >= 3) {
    final noisy = RegExp(r'''[0-9A-Za-z_~`@#$%^&*+=|\\/<>[\]{}]''')
        .allMatches(trimmed)
        .length;
    if (noisy / trimmed.length > 0.6) return true;
  }
  return false;
}

/// 几何容量上限（防 VLM 幻觉输出整段无关文字）。
///
/// 按包围盒像素面积估算最多可能容纳的字数，并留足余量（至少 12 字）以免误杀短台词。
int maxPlausibleChars(ui.Rect box) {
  final w = box.width.abs();
  final h = box.height.abs();
  if (w <= 1 || h <= 1) return 12;
  final shortSide = math.min(w, h);
  final longSide = math.max(w, h);
  // 漫画最小可读字号约 12–16 px，按每字至少占 12×12 px 的宽松上限估算。
  final areaEstimate = (w * h / 144.0).ceil();
  final spanEstimate = ((longSide / 10.0) * math.max(1.0, shortSide / 18.0))
      .ceil();
  return math.max(12, math.min(areaEstimate, spanEstimate * 2));
}

/// 字符二元组 Dice 相似度（忽略空白），范围 `[0.0, 1.0]`。
///
/// 用于捕捉 VLM 批量重读时发生编号串位（把第 2 块的台词填到第 1 块）的情况。
double bigramDiceSimilarity(String a, String b) {
  final sa = a.replaceAll(RegExp(r'\s+'), '');
  final sb = b.replaceAll(RegExp(r'\s+'), '');
  if (sa.isEmpty && sb.isEmpty) return 1.0;
  if (sa.isEmpty || sb.isEmpty) return 0.0;
  if (sa == sb) return 1.0;
  if (sa.length < 2 || sb.length < 2) {
    final setA = sa.runes.toSet();
    final setB = sb.runes.toSet();
    final inter = setA.intersection(setB).length;
    return (2.0 * inter) / (setA.length + setB.length);
  }
  final bgA = _bigrams(sa);
  final bgB = _bigrams(sb);
  var overlap = 0;
  for (final entry in bgA.entries) {
    final other = bgB[entry.key];
    if (other != null) overlap += math.min(entry.value, other);
  }
  final total = (sa.length - 1) + (sb.length - 1);
  return total <= 0 ? 0.0 : (2.0 * overlap) / total;
}

Map<String, int> _bigrams(String s) {
  final out = <String, int>{};
  for (var i = 0; i < s.length - 1; i++) {
    final pair = s.substring(i, i + 2);
    out[pair] = (out[pair] ?? 0) + 1;
  }
  return out;
}

class VlmValidationResult {
  const VlmValidationResult({required this.accepted, this.reason});

  final bool accepted;
  final String? reason;
}

/// 校验 VLM 重读结果：同时做空值检查、几何容量防幻觉与 Dice 防串号。
VlmValidationResult validateVlmRefinement({
  required String original,
  required String refined,
  required ui.Rect box,
  bool truncated = false,
  double minDiceForLongOriginal = 0.15,
}) {
  final clean = refined.trim();
  if (clean.isEmpty) {
    return const VlmValidationResult(accepted: false, reason: 'empty');
  }
  final cap = maxPlausibleChars(box);
  if (clean.length > cap) {
    return VlmValidationResult(
      accepted: false,
      reason: 'capacity(${clean.length}>$cap)',
    );
  }
  final cleanOrig = original.trim();
  if (!truncated && cleanOrig.length >= 4) {
    final dice = bigramDiceSimilarity(cleanOrig, clean);
    if (dice < minDiceForLongOriginal) {
      return VlmValidationResult(
        accepted: false,
        reason: 'dice(${dice.toStringAsFixed(2)}<$minDiceForLongOriginal)',
      );
    }
  }
  return const VlmValidationResult(accepted: true);
}

/// 裁图与请求函数签名，便于单测注入离线替身。
typedef VlmCropFn = Future<Uint8List?> Function(String imagePath, ui.Rect box);
typedef VlmBatchAskFn =
    Future<List<String>> Function(
      List<Uint8List> cropPngs,
      OcrTranslationConfig config,
    );

/// 裁图 SHA-1 磁盘缓存 + 批量 VLM 视觉精修器。
class OcrVlmRefiner {
  OcrVlmRefiner({
    VlmCropFn? crop,
    VlmBatchAskFn? askBatch,
    Future<Directory> Function()? cacheRoot,
    this.maxBatchSize = 8,
  }) : _crop = crop ?? _defaultCropPng,
       _askBatch = askBatch ?? _defaultAskBatch,
       _cacheRoot = cacheRoot ?? _defaultCacheRoot;

  static final OcrVlmRefiner instance = OcrVlmRefiner();

  final VlmCropFn _crop;
  final VlmBatchAskFn _askBatch;
  final Future<Directory> Function() _cacheRoot;
  final int maxBatchSize;

  /// 对整页块列表中的可疑块执行 VLM 精修，返回精修后的块列表。
  ///
  /// 仅当端点已配置（`baseUrl` 与 `model` 非空）时才会发出网络请求；
  /// 任何单批失败都安全回退为原 OCR 文本，不阻断整页翻译。
  Future<List<OcrBlock>> refineBlocks({
    required String imagePath,
    required List<OcrBlock> blocks,
    required OcrTranslationConfig config,
    List<double?>? minConfidences,
  }) async {
    if (blocks.isEmpty ||
        config.baseUrl.trim().isEmpty ||
        config.model.trim().isEmpty) {
      return blocks;
    }

    final candidates = <int>[];
    for (var i = 0; i < blocks.length; i++) {
      final conf = (minConfidences != null && i < minConfidences.length)
          ? minConfidences[i]
          : null;
      if (isSuspiciousOcrText(
        blocks[i].text,
        truncated: blocks[i].truncated,
        minConfidence: conf,
      )) {
        candidates.add(i);
      }
    }
    if (candidates.isEmpty) return blocks;

    final out = List<OcrBlock>.from(blocks);
    final cacheDir = await _cacheRoot();
    final pending = <({int index, ui.Rect box, Uint8List png, String sha})>[];

    for (final idx in candidates) {
      final block = blocks[idx];
      final box = TranslatedPageLayer.rectForQuad(
        block.quad.map((v) => v.toDouble()).toList(growable: false),
      );
      final png = await _crop(imagePath, box);
      if (png == null || png.isEmpty) continue;
      final hash = sha1
          .convert([...utf8.encode('${config.model}|'), ...png])
          .toString();
      final cached = await _readCache(cacheDir, hash);
      if (cached != null) {
        final verdict = validateVlmRefinement(
          original: block.text,
          refined: cached,
          box: box,
          truncated: block.truncated,
        );
        if (verdict.accepted) {
          out[idx] = OcrBlock(
            quad: block.quad,
            text: cached.trim(),
            boxes: block.boxes,
            truncated: false,
          );
        }
        continue;
      }
      pending.add((index: idx, box: box, png: png, sha: hash));
    }

    if (pending.isEmpty) return out;

    for (var start = 0; start < pending.length; start += maxBatchSize) {
      final batch = pending.sublist(
        start,
        math.min(start + maxBatchSize, pending.length),
      );
      try {
        final replies = await _askBatch(
          [for (final item in batch) item.png],
          config,
        );
        if (replies.length != batch.length) continue;
        for (var j = 0; j < batch.length; j++) {
          final item = batch[j];
          final originalBlock = blocks[item.index];
          final candidateText = replies[j].trim();
          final verdict = validateVlmRefinement(
            original: originalBlock.text,
            refined: candidateText,
            box: item.box,
            truncated: originalBlock.truncated,
          );
          if (!verdict.accepted) {
            OcrLog.add(
              'VLM 精修拒绝块 #${item.index + 1}（${verdict.reason}）：保留原 OCR',
            );
            continue;
          }
          await _writeCache(cacheDir, item.sha, candidateText);
          out[item.index] = OcrBlock(
            quad: originalBlock.quad,
            text: candidateText,
            boxes: originalBlock.boxes,
            truncated: false,
          );
        }
      } catch (e) {
        OcrLog.add('VLM 精修批次跳过（回退原 OCR）：$e');
      }
    }
    return out;
  }

  static Future<Directory> _defaultCacheRoot() async => Directory(
    p.join((await OcrService.outputRoot()).path, '_vlm_refine_cache'),
  );

  static Future<String?> _readCache(Directory dir, String sha) async {
    final file = File(p.join(dir.path, '$sha.json'));
    if (!await file.exists()) return null;
    try {
      final map = jsonDecode(await file.readAsString());
      if (map is Map && map['text'] is String) return map['text'] as String;
    } catch (_) {
      return null;
    }
    return null;
  }

  static Future<void> _writeCache(
    Directory dir,
    String sha,
    String text,
  ) async {
    await dir.create(recursive: true);
    final file = File(p.join(dir.path, '$sha.json'));
    await file.writeAsString(jsonEncode({'text': text}));
  }

  /// 从原图按外扩 6 px 裁出单块 PNG 字节（不改动原图文件）。
  static Future<Uint8List?> _defaultCropPng(
    String imagePath,
    ui.Rect box,
  ) async {
    final file = File(imagePath);
    if (!await file.exists()) return null;
    final codec = await ui.instantiateImageCodec(await file.readAsBytes());
    final frame = await codec.getNextFrame();
    final image = frame.image;
    try {
      const pad = 6.0;
      final left = math.max(0.0, box.left - pad);
      final top = math.max(0.0, box.top - pad);
      final right = math.min(image.width.toDouble(), box.right + pad);
      final bottom = math.min(image.height.toDouble(), box.bottom + pad);
      final cw = (right - left).round();
      final ch = (bottom - top).round();
      if (cw <= 1 || ch <= 1) return null;

      final recorder = ui.PictureRecorder();
      final canvas = ui.Canvas(recorder);
      canvas.drawImageRect(
        image,
        ui.Rect.fromLTRB(left, top, right, bottom),
        ui.Rect.fromLTWH(0, 0, cw.toDouble(), ch.toDouble()),
        ui.Paint(),
      );
      final cropped = await recorder.endRecording().toImage(cw, ch);
      try {
        final bytes = await cropped.toByteData(format: ui.ImageByteFormat.png);
        return bytes?.buffer.asUint8List(
          bytes.offsetInBytes,
          bytes.lengthInBytes,
        );
      } finally {
        cropped.dispose();
      }
    } finally {
      image.dispose();
    }
  }

  static Future<List<String>> _defaultAskBatch(
    List<Uint8List> cropPngs,
    OcrTranslationConfig config,
  ) async {
    final url =
        '${config.baseUrl.replaceAll(RegExp(r'/+$'), '')}/chat/completions';
    final content = <Map<String, dynamic>>[
      {
        'type': 'text',
        'text':
            '逐张抄录下面 ${cropPngs.length} 张漫画台词裁图中的原文，不要翻译、不要加注音、不要解释。'
            '每行一条，格式严格为「编号<TAB>原文」（编号从 1 开始）。',
      },
      for (final png in cropPngs)
        {
          'type': 'image_url',
          'image_url': {
            'url': 'data:image/png;base64,${base64Encode(png)}',
          },
        },
    ];
    final payload = {
      'model': config.model,
      'temperature': 0.0,
      'messages': [
        {
          'role': 'system',
          'content': '你是漫画 OCR 校对助手，只逐字转写图中的原文，保持编号与图片一一对应。',
        },
        {'role': 'user', 'content': content},
      ],
    };
    final response = await WindHttp().fetch(
      url,
      method: 'POST',
      headers: {
        'content-type': 'application/json',
        if (config.apiKey.isNotEmpty) 'authorization': 'Bearer ${config.apiKey}',
      },
      body: jsonEncode(payload),
      timeout: const Duration(seconds: 60),
    );
    final body = response.json;
    if (body is! Map) {
      throw OcrTranslationException('VLM 响应不是 JSON 对象');
    }
    final choices = body['choices'];
    if (choices is! List || choices.isEmpty || choices.first is! Map) {
      throw OcrTranslationException('VLM 响应缺少 choices');
    }
    final message = (choices.first as Map)['message'];
    final text = message is Map ? message['content'] : null;
    if (text is! String) {
      throw OcrTranslationException('VLM 响应缺少 message.content');
    }
    return parseTranslatedLines(text, expected: cropPngs.length);
  }
}
