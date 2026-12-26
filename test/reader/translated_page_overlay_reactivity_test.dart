import 'dart:io';
import 'dart:typed_data' show Float32List;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zephyr/reader/chapter_pre_translate_controller.dart';
import 'package:zephyr/reader/online_translated_page_surface.dart';
import 'package:zephyr/reader/online_translated_page_track.dart';
import 'package:zephyr/reader/translated_page_controller.dart';
import 'package:zephyr/reader/translated_page_overlay.dart';
import 'package:zephyr/service/app_identity/freya_paths.dart';
import 'package:zephyr/service/ocr/ocr_log.dart';
import 'package:zephyr/service/ocr/ocr_models.dart';
import 'package:zephyr/service/ocr/ocr_recognizer_profile.dart';
import 'package:zephyr/service/ocr/ocr_settings.dart';
import 'package:zephyr/service/ocr/translated_page_builder.dart';
import 'package:zephyr/src/rust/api/ocr.dart';

const _pathChannel = MethodChannel('plugins.flutter.io/path_provider');

void _fakeCtcWeights(Directory dir) {
  final modelDir = Directory('${dir.path}/manga_ocr')
    ..createSync(recursive: true);
  final sizes = <String, int>{
    OcrModels.detFile: 5 * 1024 * 1024,
    OcrCtcModels.ctcRecFile: 22 * 1024 * 1024,
    OcrCtcModels.ctcDictFile: 60 * 1000,
  };
  for (final e in sizes.entries) {
    final f = File('${modelDir.path}/${e.key}')..createSync(recursive: true);
    final raf = f.openSync(mode: FileMode.write);
    raf.truncateSync(e.value);
    raf.closeSync();
  }
}

Future<Uint8List> _whitePng() async {
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder).drawRect(
    const ui.Rect.fromLTWH(0, 0, 200, 200),
    ui.Paint()..color = const ui.Color(0xFFFFFFFF),
  );
  final image = await recorder.endRecording().toImage(200, 200);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return data!.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory root;
  late OnlineTranslatedPageInput source;
  late OnlineTranslatedPageSurface presenter;
  late TranslatedPageBuilder builder;
  late int translationCalls;
  late TranslatedPageController previousController;
  late TranslatedPageController controller;

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      'ocr_skip_inpaint': true,
      'ocr_recognizer_profile': OcrRecognizerProfile.ctcLight.id,
      'ocr_base_url': 'http://127.0.0.1:11434/v1',
      'ocr_model': 'test-model',
      'ocr_translate_engine': 'endpoint',
      'ocr_target_lang': 'zh-Hans',
    });
    root = await Directory.systemTemp.createTemp('rossi_overlay_reactivity_');
    _fakeCtcWeights(root);
    final file = await File('${root.path}/page.png')
        .writeAsBytes(await _whitePng());
    final track = OnlineTranslatedPageTrack.forTest()
      ..registerChapter(
        scope: 'ptilo|overlay|chapter',
        totalPages: 1,
        pagePathResolver: (_) async => file.path,
      );
    source = OnlineTranslatedPageInput(track);
    presenter = OnlineTranslatedPageSurface(track);
    translationCalls = 0;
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
    TranslatedPageOverlay.clearCache();
    builder = TranslatedPageBuilder(
      analyze: (path, erasedPath, ep) async {
        expect(erasedPath, isNull);
        return OcrPageResult(
          blocks: [
            OcrBlock(
              quad: Float32List.fromList([10, 10, 190, 10, 190, 80, 10, 80]),
              text: 'こんにちは',
              boxes: 1,
              truncated: false,
            ),
          ],
          pageWidth: 200,
          pageHeight: 200,
          detectMs: BigInt.one,
          recognizeMs: BigInt.one,
          inpaintMs: BigInt.zero,
          erasedPath: null,
          stageEps: const OcrStageEps(
            detect: 'cpu',
            recognize: 'cpu',
            inpaint: null,
          ),
        );
      },
      translate: (texts, config) async {
        translationCalls++;
        expect(texts, ['こんにちは']);
        return ['你好'];
      },
    );
    controller = TranslatedPageController(builder: builder);
    previousController = TranslatedPageController.useForTest(controller);
  });

  tearDown(() async {
    controller.reset();
    TranslatedPageController.useForTest(previousController);
    TranslatedPageOverlay.clearCache();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_pathChannel, null);
    await OcrLog.flush();
    resetFreyaPathsForTest();
    if (await root.exists()) {
      await root.delete(recursive: true);
    }
  });

  testWidgets('TranslatedPageOverlay 响应控制器开关且无需重建父级', (tester) async {
    const pageKey = ValueKey('translated-page');

    Future<int?> countInk() => tester.runAsync(() async {
      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(pageKey),
      );
      final image = await boundary.toImage();
      try {
        final data = (await image.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        ))!;
        var ink = 0;
        for (var i = 0; i < data.lengthInBytes; i += 4) {
          if (data.getUint8(i + 3) > 128 && data.getUint8(i) < 64) ink++;
        }
        return ink;
      } finally {
        image.dispose();
      }
    });

    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: RepaintBoundary(
            key: pageKey,
            child: ColoredBox(
              color: Color(0xFFFFFFFF),
              child: SizedBox.square(
                dimension: 200,
                child: TranslatedPageOverlay(
                  pageIndex: 0,
                  boxSize: Size(200, 200),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(CustomPaint), findsNothing);
    expect(await countInk(), 0);

    final turnedOn = await tester.runAsync(
      () => controller.toggle(source: source, presenter: presenter, index: 0),
    );
    expect(turnedOn, isTrue);
    expect(controller.isOverlayActive(0), isTrue);

    // 真实磁盘和字体注册不受 pumpAndSettle 的虚拟时钟驱动。
    final paint = find.descendant(
      of: find.byType(TranslatedPageOverlay),
      matching: find.byType(CustomPaint),
    );
    for (var i = 0; i < 100 && paint.evaluate().isEmpty; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
    expect(paint, findsOneWidget, reason: OcrLog.log.text);
    expect(await countInk(), greaterThan(0), reason: '图层已加载，白色页面仍未画出译文');
    expect(OcrLog.log.text, contains('1/1 条非空且与原文不同'));
    expect(OcrLog.log.text, isNot(contains('こんにちは')));

    final turnedOff = await tester.runAsync(
      () => controller.toggle(source: source, presenter: presenter, index: 0),
    );
    expect(turnedOff, isTrue);
    expect(controller.isOverlayActive(0), isFalse);

    await tester.pumpAndSettle();
    expect(find.byType(CustomPaint), findsNothing);
    expect(await countInk(), 0, reason: '切回原图后不应残留译文');
  });

  test('单页在线章节从识别切到完整翻译，完成时直接复用图层，重开不重复翻译', () async {
    final chapter = ChapterPreTranslateController(
      builder: builder,
      loadConfig: OcrSettings.loadConfig,
    );
    addTearDown(chapter.dispose);
    Future<bool>? activation;
    Future<void> start(TranslationPreprocessStage stage) => chapter.start(
      source: source,
      totalPages: source.pageCount,
      targetStage: stage,
      onPageTranslated: (index) {
        activation = controller.ensureShown(
          source: source,
          presenter: presenter,
          index: index,
        );
      },
    );
    await start(TranslationPreprocessStage.ocr);
    expect(activation, isNull);
    expect(translationCalls, 0);
    await start(TranslationPreprocessStage.translate);
    expect(chapter.isCompleted, isTrue, reason: chapter.lastError);
    expect(await activation, isTrue, reason: OcrLog.log.text);
    expect(controller.isOverlayActive(0), isTrue);
    expect(presenter.translationOwnedPages, isEmpty);
    expect((await controller.loadLayerFor(0))!.boxes.single.text, '你好');
    expect(translationCalls, 1);
    await controller.toggle(source: source, presenter: presenter, index: 0);
    expect(controller.isOverlayActive(0), isFalse);
    activation = null;
    await start(TranslationPreprocessStage.translate);
    expect(await activation, isTrue);
    expect(controller.isOverlayActive(0), isTrue);
    expect(translationCalls, 1);
  });

  test('ensureShown 打开未译页且重复调用不会关闭译文', () async {
    final first = await controller.ensureShown(
      source: source,
      presenter: presenter,
      index: 0,
    );
    expect(first, isTrue);
    expect(controller.isOverlayActive(0), isTrue);

    final second = await controller.ensureShown(
      source: source,
      presenter: presenter,
      index: 0,
    );
    expect(second, isTrue);
    expect(controller.isOverlayActive(0), isTrue);
  });
}
