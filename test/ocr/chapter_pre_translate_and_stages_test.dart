import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:zephyr/reader/chapter_pre_translate_controller.dart';
import 'package:zephyr/reader/online_translated_page_surface.dart';
import 'package:zephyr/reader/online_translated_page_track.dart';
import 'package:zephyr/service/app_identity/freya_paths.dart';
import 'package:zephyr/service/ocr/ocr_log.dart';
import 'package:zephyr/service/ocr/ocr_translator.dart';
import 'package:zephyr/service/ocr/translated_page_builder.dart';
import 'package:zephyr/service/ocr/translated_page_cache.dart';
import 'package:zephyr/src/rust/api/ocr.dart';

const _pathChannel = MethodChannel('plugins.flutter.io/path_provider');
// 纯白 PNG 压缩率很高，尺寸需保证擦字底图通过缓存的最小文件大小检查。
const _pageW = 800;
const _pageH = 600;

Future<Uint8List> _whitePng(int w, int h) async {
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder).drawRect(
    ui.Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
    ui.Paint()..color = const ui.Color(0xFFFFFFFF),
  );
  final image = await recorder.endRecording().toImage(w, h);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return data!.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
}

OcrBlock _sampleBlock([String text = 'こんにちは']) => OcrBlock(
  quad: Float32List.fromList([20, 20, 140, 20, 140, 80, 20, 80]),
  text: text,
  boxes: 1,
  truncated: false,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory root;
  late OcrTranslationConfig config;
  late Uint8List whitePngBytes;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    root = await Directory.systemTemp.createTemp('rossi_chapter_pretrans_');
    whitePngBytes = await _whitePng(_pageW, _pageH);
    setFreyaSnapshotForTest(
      FreyaStorageSnapshot.fromJson({
        'status': 'active',
        'project_root': root.path,
        'database_dir': root.path,
        'library_dir': root.path,
        'shared_models_dir': root.path,
        'config_dir': root.path,
        'cache_dir': root.path,
        'logs_dir': root.path,
      }),
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_pathChannel, (call) async => root.path);
    config = const OcrTranslationConfig(
      baseUrl: 'http://127.0.0.1:11434/v1',
      model: 'test-model',
      targetLanguage: 'zh-Hans',
      cacheScope: 'ptilo|work-1|ch-1',
    );
  });

  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_pathChannel, null);
    await OcrLog.flush();
    resetFreyaPathsForTest();
    if (await root.exists()) {
      await root.delete(recursive: true);
    }
  });

  Future<String> writePageImage(int index) async {
    final file = File('${root.path}/page_$index.png');
    await file.writeAsBytes(whitePngBytes, flush: true);
    return file.path;
  }

  test('分阶段预处理：OCR -> 擦字 -> 翻译逐段独立落盘并在翻译阶段复用', () async {
    final imagePath = await writePageImage(0);
    var analyzeCalls = 0;
    var inpaintCalls = 0;
    var translateCalls = 0;

    final builder = TranslatedPageBuilder(
      analyze: (path, erasedPath, ep) async {
        analyzeCalls++;
        if (erasedPath != null) {
          inpaintCalls++;
          await File(erasedPath).writeAsBytes(whitePngBytes, flush: true);
        }
        return OcrPageResult(
          blocks: [_sampleBlock()],
          pageWidth: _pageW,
          pageHeight: _pageH,
          detectMs: BigInt.from(10),
          recognizeMs: BigInt.from(20),
          inpaintMs: BigInt.from(erasedPath != null ? 30 : 0),
          erasedPath: erasedPath,
          stageEps: OcrStageEps(
            detect: 'cpu',
            recognize: 'cpu',
            inpaint: erasedPath != null ? 'cpu' : null,
          ),
        );
      },
      translate: (texts, cfg) async {
        translateCalls++;
        return texts.map((t) => '${cfg.targetLanguage}:$t').toList();
      },
    );

    // 阶段 1：仅 OCR（不跑擦字、不发翻译）
    final ocrOut = await builder.preprocessStage(
      imagePath: imagePath,
      pageIndex: 0,
      config: config,
      targetStage: TranslationPreprocessStage.ocr,
    );
    expect(ocrOut.fromCache, isFalse);
    expect(ocrOut.hasText, isTrue);
    expect(analyzeCalls, 1);
    expect(inpaintCalls, 0);
    expect(translateCalls, 0);

    // 再次仅 OCR 命中分阶段缓存
    final ocrHit = await builder.preprocessStage(
      imagePath: imagePath,
      pageIndex: 0,
      config: config,
      targetStage: TranslationPreprocessStage.ocr,
    );
    expect(ocrHit.fromCache, isTrue);
    expect(analyzeCalls, 1);

    // 阶段 2：OCR + 擦字（补跑擦字并落盘 p0.erased.png，仍不发翻译）
    final inpaintOut = await builder.preprocessStage(
      imagePath: imagePath,
      pageIndex: 0,
      config: config,
      targetStage: TranslationPreprocessStage.inpaint,
    );
    expect(inpaintOut.fromCache, isFalse);
    expect(analyzeCalls, 2);
    expect(inpaintCalls, 1);
    expect(translateCalls, 0);

    // 阶段 3：完整翻译（直接复用 p0.ocr.json 与 p0.erased.png，不重跑 analyze/inpaint）
    final translated = await builder.preprocessStage(
      imagePath: imagePath,
      pageIndex: 0,
      config: config,
      targetStage: TranslationPreprocessStage.translate,
    );
    expect(translated.fromCache, isFalse);
    expect(analyzeCalls, 2, reason: '完整翻译应直接复用已缓存的 OCR 与擦字底图');
    expect(inpaintCalls, 1);
    expect(translateCalls, 1);

    // 切换目标语言重译：仍复用 OCR 与擦字底图，仅重新发翻译请求
    await builder.build(
      imagePath: imagePath,
      pageIndex: 0,
      config: config.copyWith(targetLanguage: 'en'),
    );
    expect(analyzeCalls, 2);
    expect(inpaintCalls, 1);
    expect(translateCalls, 2);

    // 中间分阶段目录不应计入成品页计数
    final stageKey = await TranslatedPageCache.describeOcrStage(
      cacheScope: config.cacheScope,
    );
    final status = await TranslatedPageCache.stageStatus(
      stageLabel: stageKey.label,
      translateLabel: (await TranslatedPageCache.describe(config: config)).label,
      pageIndex: 0,
    );
    expect(status.hasOcr, isTrue);
    expect(status.hasInpaint, isTrue);
    expect(status.hasTranslation, isTrue);
  });

  test('在线译文轨（Rossi / Ptilo）注册章节后支持总页数与未翻到页的按需解析', () async {
    final track = OnlineTranslatedPageTrack.forTest();
    final input = OnlineTranslatedPageInput(track);
    final paths = <int, String>{
      for (var i = 0; i < 4; i++) i: await writePageImage(i),
    };
    final resolvedLog = <int>[];

    track.registerChapter(
      scope: 'pixiv|123456|123456::pages',
      totalPages: 4,
      pagePathResolver: (index) async {
        resolvedLog.add(index);
        return paths[index];
      },
    );

    expect(track.hasScope, isTrue);
    expect(input.pageCount, 4);
    expect(input.translationCacheScope, 'pixiv|123456|123456::pages');

    final p2 = await input.getPageFilePath(2);
    expect(p2, paths[2]);
    expect(resolvedLog, [2]);

    // 再次读取同一页应命中内存路径缓存，不再重复调用 resolver
    final p2Again = await input.getPageFilePath(2);
    expect(p2Again, paths[2]);
    expect(resolvedLog, [2]);
  });

  test('整章预翻译队列：从当前页向后优先、支持暂停续跑与仅重试失败页', () async {
    final track = OnlineTranslatedPageTrack.forTest();
    final input = OnlineTranslatedPageInput(track);
    final paths = <int, String>{
      for (var i = 0; i < 4; i++) i: await writePageImage(i),
    };
    track.registerChapter(
      scope: 'rossi-plugin|comic-9|ep-2',
      totalPages: 4,
      pagePathResolver: (index) async => paths[index],
    );

    final order = <int>[];
    var failPage3Once = true;
    final page0Gate = Completer<void>();
    var enteredPage0 = false;

    final builder = TranslatedPageBuilder(
      analyze: (imagePath, erasedPath, ep) async {
        final match = RegExp(r'page_(\d+)\.png$').firstMatch(imagePath);
        final idx = int.parse(match!.group(1)!);
        order.add(idx);
        if (idx == 0 && !enteredPage0) {
          enteredPage0 = true;
          await page0Gate.future;
        }
        if (erasedPath != null) {
          await File(erasedPath).writeAsBytes(whitePngBytes, flush: true);
        }
        return OcrPageResult(
          blocks: [_sampleBlock('p$idx')],
          pageWidth: _pageW,
          pageHeight: _pageH,
          detectMs: BigInt.from(5),
          recognizeMs: BigInt.from(5),
          inpaintMs: BigInt.from(5),
          erasedPath: erasedPath,
          stageEps: const OcrStageEps(detect: 'cpu', recognize: 'cpu', inpaint: 'cpu'),
        );
      },
      translate: (texts, cfg) async {
        if (texts.first == 'p3' && failPage3Once) {
          failPage3Once = false;
          throw OcrTranslationException('模拟网络超时');
        }
        return texts.map((t) => '译:$t').toList();
      },
    );

    final controller = ChapterPreTranslateController.forTest(
      builder: builder,
      loadConfig: () async => config.copyWith(cacheScope: track.scope),
    );

    // 从第 3 页（index=2）开始，预期顺序为 2 -> 3(失败) -> 0(阻塞后暂停) -> 1
    final startFuture = controller.start(
      source: input,
      totalPages: 4,
      startIndex: 2,
      targetStage: TranslationPreprocessStage.translate,
    );

    // 等待队列进入 page 0 并暂停
    while (!enteredPage0) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    controller.pause();
    page0Gate.complete();
    await startFuture;

    expect(controller.isPaused, isTrue);
    expect(controller.doneCount, 1, reason: 'index=2 已完成');
    expect(controller.failedPages, [3], reason: 'index=3 首次模拟失败');
    expect(order.take(3).toList(), [2, 3, 0]);

    // 续跑完成剩余待处理页（0 和 1）
    await controller.resume();
    expect(controller.isCompleted, isTrue);
    expect(controller.doneCount, 3);
    expect(controller.failedPages, [3]);

    // 仅重试失败页（index=3）
    await controller.retryFailed();
    expect(controller.isCompleted, isTrue);
    expect(controller.doneCount, 4);
    expect(controller.failedCount, 0);
  });

  test('skipInpaint 模式二次构建命中缓存，且 stageStatus 正确报出 hasTranslation', () async {
    final imagePath = await writePageImage(0);
    var translateCalls = 0;

    final builder = TranslatedPageBuilder(
      analyze: (path, erasedPath, ep) async {
        expect(erasedPath, isNull);
        return OcrPageResult(
          blocks: [_sampleBlock()],
          pageWidth: _pageW,
          pageHeight: _pageH,
          detectMs: BigInt.from(8),
          recognizeMs: BigInt.from(9),
          inpaintMs: BigInt.from(0),
          erasedPath: null,
          stageEps: const OcrStageEps(
            detect: 'cpu',
            recognize: 'cpu',
            inpaint: null,
          ),
        );
      },
      translate: (texts, cfg) async {
        translateCalls++;
        return texts.map((t) => '你好:$t').toList();
      },
    );

    final first = await builder.build(
      imagePath: imagePath,
      pageIndex: 0,
      config: config,
      skipInpaint: true,
    );
    expect(first.fromCache, isFalse);
    expect(first.hasText, isTrue);
    expect(translateCalls, 1);

    final stageKey = await TranslatedPageCache.describeOcrStage(
      cacheScope: config.cacheScope,
    );
    final described = await TranslatedPageCache.describe(config: config);
    final statusWithSkip = await TranslatedPageCache.stageStatus(
      stageLabel: stageKey.label,
      translateLabel: described.label,
      pageIndex: 0,
      skipInpaint: true,
    );
    expect(statusWithSkip.hasTranslation, isTrue);

    final second = await builder.build(
      imagePath: imagePath,
      pageIndex: 0,
      config: config,
      skipInpaint: true,
    );
    expect(second.fromCache, isTrue);
    expect(second.hasText, isTrue);
    expect(second.overlayNeedsBase, isFalse);
    expect(translateCalls, 1);
  });

  test('整章预翻译在 translate 阶段完成页后触发 onPageTranslated 回调', () async {
    final imagePath = await writePageImage(0);
    final track = OnlineTranslatedPageTrack.forTest()
      ..registerChapter(
        scope: 'ptilo|work-cb|ch-1',
        totalPages: 1,
        pagePathResolver: (_) async => imagePath,
      );
    final input = OnlineTranslatedPageInput(track);

    final builder = TranslatedPageBuilder(
      analyze: (path, erasedPath, ep) async => OcrPageResult(
        blocks: [_sampleBlock()],
        pageWidth: _pageW,
        pageHeight: _pageH,
        detectMs: BigInt.from(4),
        recognizeMs: BigInt.from(5),
        inpaintMs: BigInt.from(0),
        erasedPath: null,
        stageEps: const OcrStageEps(
          detect: 'cpu',
          recognize: 'cpu',
          inpaint: null,
        ),
      ),
      translate: (texts, cfg) async => texts.map((t) => '译:$t').toList(),
    );

    final shownPages = <int>[];
    final controller = ChapterPreTranslateController.forTest(
      builder: builder,
      loadConfig: () async => config.copyWith(cacheScope: track.scope),
      loadSkipInpaint: () async => true,
    );

    await controller.start(
      source: input,
      totalPages: 1,
      startIndex: 0,
      targetStage: TranslationPreprocessStage.translate,
      onPageTranslated: (pageIndex) => shownPages.add(pageIndex),
    );
    expect(controller.isCompleted, isTrue);
    expect(shownPages, [0]);
  });
}
