part of 'gpu_present_controller_test.dart';

void _useTestStorage(Directory root) {
  setFreyaSnapshotForTest(
    FreyaStorageSnapshot.fromJson({
      'status': 'active',
      'project_root': root.path,
      'database_dir': root.path,
      'models_dir': root.path,
      'cache_dir': root.path,
      'library_dir': root.path,
      'shared_models_dir': root.path,
      'logs_dir': root.path,
    }),
  );
}

class _TranslationSrApi implements RustLibApi {
  final fileInputs = <String>[];
  final archiveInputs = <int>[];
  final bytesAtInference = <Uint8List>[];
  Completer<void>? inferenceGate;
  bool produceOutput = true;

  @override
  Future<LocalSourceOpenResult> crateApiLocalOpenLocalSource({
    required String path,
  }) async => LocalSourceOpenResult(
    source: LocalSourceInfo(
      id: BigInt.one,
      path: path,
      kind: LocalSourceKind.folder,
      pageCount: 10,
      totalBytes: BigInt.zero,
    ),
  );

  @override
  Future<List<LocalPageInfo>> crateApiLocalLocalSourcePages({
    required BigInt id,
  }) async => List.generate(
    10,
    (i) => LocalPageInfo(index: i, name: '$i.png', size: BigInt.zero),
  );

  @override
  bool crateApiLocalLocalClose({required BigInt id}) => true;

  @override
  Future<String> crateApiMimageOnnxMimageOnnxEnhanceFile({
    required String inputPath,
    required String outputPath,
    String? denoiseModelPath,
    required int denoiseTileSize,
    required bool denoiseJpegOnly,
    String? upscaleModelPath,
    String? upscaleModelId,
    required int upscaleTileSize,
    String? mangaOverlayMode,
    int? mangaMonoTolerance,
    String? mangaScaleMode,
    String? mangaModelsDir,
  }) async {
    final bytes = await File(inputPath).readAsBytes();
    bytesAtInference.add(bytes);
    fileInputs.add(inputPath);
    await inferenceGate?.future;
    if (produceOutput) {
      await File(outputPath)
          .writeAsBytes(image.encodePng(image.Image(width: 12, height: 20)));
    }
    return 'test file output';
  }

  @override
  Future<String> crateApiMimageOnnxMimageOnnxEnhanceLocalPage({
    required BigInt sessionId,
    required int pageIndex,
    required String outputPath,
    String? denoiseModelPath,
    required int denoiseTileSize,
    required bool denoiseJpegOnly,
    String? upscaleModelPath,
    String? upscaleModelId,
    required int upscaleTileSize,
    String? mangaOverlayMode,
    int? mangaMonoTolerance,
    String? mangaScaleMode,
    String? mangaModelsDir,
  }) async {
    archiveInputs.add(pageIndex);
    return 'test did not need a raw output';
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void _translatedSrCases() {
  group('translated page → SR file input', () {
    const viewport = Size(800, 600);
    late Directory root;
    late File baked;
    late File original;
    late LocalPageSource source;
    late _Bridge bridge;
    late _TranslationSrApi api;
    late GpuPresentController controller;

    Uint8List png(int r) {
      final pixels = image.Image(width: 3, height: 5)
        ..setPixelRgb(1, 1, r, 0, 0);
      return Uint8List.fromList(image.encodePng(pixels));
    }

    Future<bool> publish({bool enabled = true, bool adopt = true}) async {
      final applied = await controller.replaceTranslationImage(
        source: source,
        index: 0,
        path: enabled ? baked.path : original.path,
        translated: enabled,
        baked: true,
        isCurrent: () => true,
      );
      if (applied) {
        await controller.reshowAfterInjection(0);
        if (adopt) controller.adoptTranslationImage(0);
      }
      return applied;
    }

    setUp(() async {
      SharedPreferences.setMockInitialValues({
        'realsr_prefetch_forward': 0,
        'realsr_prefetch_back': 0,
      });
      root = await Directory.systemTemp.createTemp('rossi_translated_sr_');
      _useTestStorage(root);
      final model = File(
        '${root.path}/super_resolution/mimage_onnx/${MImageOnnxModel.realCugan4x.fileName}',
      );
      await model.create(recursive: true);
      await model.writeAsBytes(Uint8List(1024));
      api = _TranslationSrApi();
      RustLib.initMock(api: api);
      bridge = _Bridge();
      controller = GpuPresentController(bridge);
      final folder = await Directory('${root.path}/book').create();
      final open = await LocalPageSource.open(folder.path) as PageSourceOpened;
      source = open.source as LocalPageSource;
      original = await File('${folder.path}/0.png').writeAsBytes(png(1));
      baked = await File('${root.path}/translation.png').writeAsBytes(png(255));
      await controller.present(
        source: source,
        index: 0,
        physicalSize: viewport,
      );
    });

    tearDown(() async {
      for (final gate in [api.inferenceGate, bridge.injectionGate]) {
        if (gate != null && !gate.isCompleted) gate.complete();
      }
      controller.dispose();
      await controller.enhancementsIdle;
      await source.close();
      RustLib.dispose();
      // ignore: invalid_use_of_internal_member
      RustLib.instance.resetState();
      await SuperResolutionLog.flush();
      resetFreyaPathsForTest();
      await root.delete(recursive: true);
    });

    test('shows the baked file first, then sends its pixels (not the archive) to SR', () async {
      expect(await publish(adopt: false), isTrue);
      expect(bridge.shownPaths.last, baked.path);
      await controller.setUpscaleEnabled(true);
      await controller.enhancementsIdle;
      expect(api.fileInputs, isEmpty, reason: 'do not start before adoption');
      controller.adoptTranslationImage(0);
      await controller.enhancementsIdle;
      expect(api.fileInputs, [baked.path]);
      expect(api.bytesAtInference.single, await baked.readAsBytes());
      expect(api.archiveInputs, isEmpty);
      expect(bridge.shownPaths.last, contains('translated_sr_'));
      expect(
        controller.currentPageUpscaleStatus.enhancedSize,
        const Size(12, 20),
      );

      await controller.setOriginalPreview(true);
      expect(bridge.shownPaths.last, isNull);
      await controller.setOriginalPreview(false);
      expect(bridge.shownPaths.last, contains('translated_sr_'));
      await controller.setUpscaleEnabled(false);
      expect(bridge.shownPaths.last, baked.path);
      expect(await publish(enabled: false), isTrue);
      expect(bridge.shownPaths.last, isNull);
    });

    test('inference failure leaves the readable translation visible', () async {
      api.produceOutput = false;
      expect(await publish(), isTrue);
      await controller.setUpscaleEnabled(true);
      await controller.enhancementsIdle;
      expect(api.fileInputs, [baked.path]);
      expect(bridge.shownPaths.last, baked.path);
      expect(
        controller.currentPageUpscaleStatus.phase,
        SuperResolutionPagePhase.failed,
      );
    });

    test('force retries a skipped translation through the inference bridge', () async {
      await baked.writeAsBytes(
        image.encodePng(image.Image(width: 800, height: 600)),
      );
      expect(await publish(), isTrue);
      await controller.setUpscaleEnabled(true);
      await controller.enhancementsIdle;
      expect(controller.currentPageUpscaleStatus.phase, SuperResolutionPagePhase.skipped);
      expect(api.fileInputs, isEmpty);

      addTearDown(RealSrForceUpscale.instance.reset);
      RealSrForceUpscale.instance.setEnabled(true);
      await _until(() => api.fileInputs.isNotEmpty);
      await controller.enhancementsIdle;
      expect(api.fileInputs, [baked.path]);
      expect(api.archiveInputs, isEmpty);
      expect(bridge.shownPaths.last, contains('translated_sr_'));
    });

    test(
      'compact on: OCR sees the original and SR uses the new dimensions',
      () async {
        for (final entry in const {
          OcrModels.detFile: 5000000,
          OcrModels.encoderFile: 343454249,
          OcrModels.decoderFile: 117480262,
          OcrModels.vocabFile: 30216,
          OcrModels.inpaintFile: 206291843,
        }.entries) {
          final f = await File('${root.path}/manga_ocr/${entry.key}')
              .create(recursive: true);
          final fp = await f.open(mode: FileMode.write);
          await fp.truncate(entry.value);
          await fp.close();
        }
        // The compact image is 1040×1600. Give it >1.1× display gain so
        // this case isolates the 1080px threshold from the viewport gate.
        await controller.present(
          source: source,
          index: 0,
          physicalSize: const Size(1300, 2000),
        );
        const w = 1300, h = 2000;
        final pixels = image.Image(width: w, height: h)
          ..clear(image.ColorRgb8(255, 255, 255));
        await original.writeAsBytes(image.encodePng(pixels));
        await OcrSettings.saveConfig(
          const OcrTranslationConfig(
            baseUrl: 'https://example.test/v1',
            model: 'fixture',
          ),
        );
        await OcrSettings.saveCompactLocalTranslation(true);
        await OcrSettings.saveCleanBaseTranslationSr(
          false,
        ); // Exercise legacy A.
        // The original width exceeds the SR threshold; the compact width does not.
        await RealSrSettings.saveResolutionThreshold(
          RealSrResolutionThreshold.p1080,
        );
        var calls = 0;
        final translator = TranslatedPageController(
          builder: TranslatedPageBuilder(
            analyze: (path, erased, _) async {
              calls++;
              expect(path, original.path);
              if (erased != null) await original.copy(erased);
              return OcrPageResult(
                blocks: [
                  OcrBlock(
                    quad: Float32List.fromList([
                      40,
                      40,
                      220,
                      40,
                      220,
                      180,
                      40,
                      180,
                    ]),
                    text: '原文',
                    boxes: 1,
                    truncated: false,
                  ),
                ],
                pageWidth: w,
                pageHeight: h,
                erasedPath: erased,
                detectMs: BigInt.zero,
                recognizeMs: BigInt.zero,
                inpaintMs: BigInt.zero,
                stageEps: const OcrStageEps(
                  detect: 'cpu',
                  recognize: 'cpu',
                  inpaint: 'cpu',
                ),
              );
            },
            translate: (_, _) async => ['译文'],
          ),
        );
        addTearDown(translator.dispose);
        expect(
          await translator.toggle(
            source: source,
            index: 0,
            presenter: TranslatedPagePresenter.of(controller),
          ),
          isTrue,
        );
        final product = bridge.shownPaths.last!;
        final decoded = image.decodePng(await File(product).readAsBytes())!;
        expect((decoded.width, decoded.height), (1040, 1600));
        expect(
          api.fileInputs,
          isEmpty,
          reason: 'SR is off; display the translated image anyway',
        );
        expect(calls, 1);
        await controller.setUpscaleEnabled(true);
        await controller.enhancementsIdle;
        expect(api.fileInputs, [product]);
        expect(api.archiveInputs, isEmpty);
        expect(
          bridge.shownPaths.last,
          matches(r'/translated_sr_[a-f0-9]{64}_'),
        );
        await controller.setUpscaleEnabled(false);
        await controller.enhancementsIdle;
        expect(bridge.shownPaths.last, product);
      },
    );

    test(
      'off during inference never publishes the old translated image',
      () async {
        api.inferenceGate = Completer<void>();
        expect(await publish(), isTrue);
        await controller.setUpscaleEnabled(true);
        await _until(() => api.fileInputs.isNotEmpty);
        expect(await publish(enabled: false), isTrue);
        api.inferenceGate!.complete();
        await controller.enhancementsIdle;
        expect(
          bridge.injectedPaths,
          isNot(contains(matches(r'/translated_sr_[a-f0-9]{64}_'))),
        );
        expect(bridge.shownPaths.last, original.path);
      },
    );

    test(
      'same path with new pixels does not reuse the previous SR cache',
      () async {
        expect(await publish(), isTrue);
        await controller.setUpscaleEnabled(true);
        await controller.enhancementsIdle;
        final old = bridge.shownPaths.last;
        await baked.writeAsBytes(png(127));
        expect(await publish(), isTrue);
        await controller.enhancementsIdle;
        expect(api.fileInputs, [baked.path, baked.path]);
        expect(api.bytesAtInference.last, isNot(api.bytesAtInference.first));
        expect(bridge.shownPaths.last, contains('translated_sr_'));
        expect(bridge.shownPaths.last, isNot(old));
      },
    );

    test(
      'book open waits for an in-flight native write, then clears ownership',
      () async {
        api.inferenceGate = Completer<void>();
        expect(await publish(), isTrue);
        await controller.setUpscaleEnabled(true);
        await _until(() => api.fileInputs.isNotEmpty);
        bridge.injectionGate = Completer<void>();
        api.inferenceGate!.complete();
        await _until(() => bridge.injectedPaths.length == 2);
        final other = _Source()..pathOverride = '${root.path}/other.cbz';
        final changingBook = controller.present(
          source: other,
          index: 0,
          physicalSize: viewport,
        );
        await Future<void>.delayed(Duration.zero);
        expect(
          bridge.opens,
          1,
          reason: 'native slot write and open must not cross',
        );
        bridge.injectionGate!.complete();
        expect(await changingBook, isTrue);
        await controller.enhancementsIdle;
        expect(bridge.opens, 2);
        expect(controller.translationOwnedPages, isEmpty);
        expect(bridge.shownPaths.last, isNull);
      },
    );
  }, skip: !Platform.isMacOS);
}
