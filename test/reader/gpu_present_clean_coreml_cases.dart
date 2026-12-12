part of 'gpu_present_controller_test.dart';

void _cleanCoremlCases() {
  const channel = MethodChannel('coreml_upscale');
  group('clean-base lettering on Breeze CoreML', () {
    late Directory root;
    late LocalPageSource source;
    late GpuPresentController gpu;
    late _Bridge bridge;
    late String ordinary;
    late String clean;
    late _TranslationSrApi api;
    late List<({String path, Uint8List bytes, String model})> nativeInputs;
    Completer<void>? boostGate;
    bool failUpscale = false;
    const layer = TranslatedPageLayer(
      pageWidth: 60,
      pageHeight: 100,
      boxes: [
        TranslatedBox(
          quad: [8, 18, 45, 18, 45, 82, 8, 82],
          source: '原文',
          text: '原译',
        ),
      ],
    );

    Uint8List pixels(int w, int h, int value) => image.encodePng(
      image.Image(width: w, height: h)
        ..clear(image.ColorRgb8(value, value, value)),
    );

    setUp(() async {
      root = await Directory.systemTemp.createTemp('rossi_breeze_clean_');
      _useTestStorage(root);
      SharedPreferences.setMockInitialValues({
        'realsr_prefetch_forward': 0,
        'realsr_prefetch_back': 0,
      });
      await RealSrSettings.saveEngine(SuperResolutionEngine.breezeCoreML);
      final cache = await CoreMLModelConfig.modelsDirectory;
      await cache.create(recursive: true);
      await File(
        '${cache.path}/${CoreMLModelConfig.defaultFamily.variants.first.fileName}',
      ).writeAsBytes([1]);
      nativeInputs = [];
      boostGate = null;
      failUpscale = false;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            if (call.method != 'upscale') return null;
            final path = call.arguments['inputPath'] as String;
            final model = call.arguments['modelPath'] as String;
            final bytes = await File(path).readAsBytes();
            nativeInputs.add((path: path, bytes: bytes, model: model));
            await boostGate?.future;
            if (failUpscale) throw PlatformException(code: 'fixture');
            final size = image.decodePng(bytes)!;
            await File(call.arguments['outputPath'] as String)
                .writeAsBytes(pixels(size.width * 2, size.height * 2, 226));
            return null;
          });
      final folder = await Directory('${root.path}/book').create();
      await File('${folder.path}/0.png').writeAsBytes(pixels(60, 100, 32));
      clean = (await File(
        '${root.path}/clean.png',
      ).writeAsBytes(pixels(60, 100, 228))).path;
      ordinary = (await File(
        '${root.path}/ordinary.png',
      ).writeAsBytes(pixels(30, 50, 2))).path;
      api = _TranslationSrApi();
      RustLib.initMock(api: api);
      source =
          ((await LocalPageSource.open(folder.path) as PageSourceOpened).source
              as LocalPageSource);
      bridge = _Bridge();
      gpu = GpuPresentController(bridge);
      await gpu.present(
        source: source,
        index: 0,
        physicalSize: const Size(800, 600),
      );
    });

    tearDown(() async {
      if (boostGate case final gate? when !gate.isCompleted) gate.complete();
      gpu.dispose();
      await gpu.enhancementsIdle;
      await source.close();
      RustLib.dispose();
      // ignore: invalid_use_of_internal_member
      RustLib.instance.resetState();
      await SuperResolutionLog.flush();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
      resetFreyaPathsForTest();
      await root.delete(recursive: true);
    });

    Future<void> showTranslation({bool adopt = true}) async {
      expect(
        await gpu.replaceTranslationImage(
          source: source,
          index: 0,
          path: ordinary,
          translated: true,
          baked: true,
          isCurrent: () => true,
          hdPage: TranslatedHdPage(
            cleanBasePath: clean,
            layer: layer,
            maxSide: 50,
          ),
        ),
        isTrue,
      );
      await gpu.reshowAfterInjection(0);
      if (adopt) gpu.adoptTranslationImage(0);
    }

    test('ordinary first; same-size unlettered input; text edit reuses the model result', () async {
      await showTranslation(adopt: false);
      await gpu.setUpscaleEnabled(true);
      await gpu.enhancementsIdle;
      expect(nativeInputs, isEmpty);
      expect(bridge.shownPaths.last, ordinary);
      gpu.adoptTranslationImage(0);
      await gpu.enhancementsIdle;
      final input = image.decodePng(nativeInputs.single.bytes)!;
      expect((input.width, input.height), (30, 50));
      expect(input.getPixel(15, 25).r, 228);
      expect(nativeInputs.single.model, endsWith('.mlmodel'));
      expect(api.fileInputs, isEmpty);
      final first = bridge.shownPaths.last!;
      expect(first, contains('rossi_lettered_'));
      final hd = image.decodePng(await File(first).readAsBytes())!;
      expect((hd.width, hd.height), (60, 100));
      expect(hd.getPixel(0, 0).r, 226);
      expect(
        bridge.injectedPaths,
        everyElement(isNot(contains('translated_clean_'))),
      );
      expect(
        await gpu.editTranslationText(
          index: 0,
          expected: layer,
          box: 0,
          text: '后改译文',
        ),
        isTrue,
      );
      await gpu.enhancementsIdle;
      expect(nativeInputs, hasLength(1));
      expect(gpu.editableTranslationLayer(0)!.boxes.single.text, '后改译文');
      final edited = bridge.shownPaths.last!;
      expect(edited, isNot(first));
      expect(image.decodePng(await File(edited).readAsBytes())!.height, 100);
      await gpu.setUpscaleEnabled(false);
      expect(
        image
            .decodePng(await File(bridge.shownPaths.last!).readAsBytes())!
            .height,
        50,
      );
    }, skip: !Platform.isMacOS);

    test('editing during CoreML keeps latest text and never publishes the clean base', () async {
      boostGate = Completer<void>();
      await showTranslation();
      await gpu.setUpscaleEnabled(true);
      await _until(() => nativeInputs.isNotEmpty);
      expect(
        await gpu.editTranslationText(
          index: 0,
          expected: layer,
          box: 0,
          text: '',
        ),
        isTrue,
      );
      boostGate!.complete();
      await gpu.enhancementsIdle;
      expect(nativeInputs, hasLength(1));
      final raster = image.decodePng(
        await File(bridge.shownPaths.last!).readAsBytes(),
      )!;
      expect(raster.height, 100);
      for (final pixel in raster) {
        expect(
          pixel.r,
          226,
          reason: 'the edited empty line must not use the stale text',
        );
      }
    }, skip: !Platform.isMacOS);

    test('CoreML failure keeps the ordinary baked translation', () async {
      failUpscale = true;
      await showTranslation();
      await gpu.setUpscaleEnabled(true);
      await gpu.enhancementsIdle;
      expect(nativeInputs, hasLength(1));
      expect(bridge.shownPaths.last, ordinary);
      expect(
        gpu.currentPageUpscaleStatus.phase,
        SuperResolutionPagePhase.failed,
      );
    }, skip: !Platform.isMacOS);
  });
}
