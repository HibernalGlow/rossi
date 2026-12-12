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
      await File('${folder.path}/1.png').writeAsBytes(pixels(60, 100, 40));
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
      if (bridge.injectionGate case final gate? when !gate.isCompleted) {
        gate.complete();
      }
      if (bridge.showGate case final gate? when !gate.isCompleted) {
        gate.complete();
      }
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

    test(
      'a rejected HD upload leaves the ordinary translation visible',
      () async {
        await showTranslation();
        bridge.rejectInjection = (path) => path != ordinary;
        await gpu.setUpscaleEnabled(true);
        await gpu.enhancementsIdle;
        expect(nativeInputs, hasLength(1));
        expect(bridge.injectedPaths.last, contains('rossi_lettered_'));
        expect(bridge.shownPaths.last, ordinary);
        expect(
          gpu.currentPageUpscaleStatus.phase,
          SuperResolutionPagePhase.failed,
        );
      },
      skip: !Platform.isMacOS,
    );

    test('turning SR off drains an in-flight HD upload and restores ordinary pixels', () async {
      await showTranslation();
      final upload = Completer<void>();
      bridge.injectionGate = upload;
      await gpu.setUpscaleEnabled(true);
      await _until(() => bridge.injectedPaths.last != ordinary);
      final turningOff = gpu.setUpscaleEnabled(false);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      upload.complete();
      await turningOff;
      await gpu.enhancementsIdle;
      expect(nativeInputs, hasLength(1));
      expect(bridge._lastInjectedPath, ordinary);
      expect(bridge.shownPaths.last, ordinary);
      expect(gpu.translationRasterForProbe(0), ordinary);
    }, skip: !Platform.isMacOS);

    Future<Completer<void>> pauseHdShow() async {
      boostGate = Completer<void>();
      await showTranslation();
      await gpu.setUpscaleEnabled(true);
      await _until(() => nativeInputs.isNotEmpty);
      final before = bridge.showCalls;
      final gate = Completer<void>();
      bridge.showGate = gate;
      boostGate!.complete();
      await _until(() => bridge.showCalls > before);
      return gate;
    }

    test(
      'turning SR off during an HD show restores the ordinary frame',
      () async {
        final gate = await pauseHdShow();
        final shown = bridge.shownPaths.length;
        var restored = false;
        final turningOff = gpu.setUpscaleEnabled(false).then((_) {
          restored = true;
        });
        await Future<void>.delayed(Duration.zero);
        expect(
          restored,
          isFalse,
          reason: 'the old show still owns the texture',
        );
        gate.complete();
        await turningOff;
        await gpu.enhancementsIdle;
        expect(bridge.shownPaths.skip(shown), [isNot(ordinary), ordinary]);
        expect(gpu.translationRasterForProbe(0), ordinary);
      },
      skip: !Platform.isMacOS,
    );

    test('editing during an older HD show submits a new frame', () async {
      final gate = await pauseHdShow();
      final oldPath = bridge.injectedPaths.last;
      final before = bridge.shownPaths.length;
      final editing = gpu.editTranslationText(
        index: 0,
        expected: layer,
        box: 0,
        text: '',
      );
      // Let the edit commit the new raster while the preceding show is still
      // pending. Installing it into the slot is not enough to update a frame.
      await _until(
        () => gpu.editableTranslationLayer(0)?.boxes.single.text == '',
      );
      final changed = gpu.translationRasterForProbe(0);
      expect(changed, isNot(oldPath));
      gate.complete();
      expect(await editing, isTrue);
      await gpu.enhancementsIdle;
      expect(bridge.shownPaths.skip(before), [oldPath, changed]);
      expect(nativeInputs, hasLength(1));
    }, skip: !Platform.isMacOS);

    test(
      'switching books while uploading cannot use the old book lettering',
      () async {
        await showTranslation();
        final upload = Completer<void>();
        bridge.injectionGate = upload;
        await gpu.setUpscaleEnabled(true);
        await _until(() => bridge.injectedPaths.last != ordinary);
        final folder = await Directory('${root.path}/next-book').create();
        await File('${folder.path}/0.png').writeAsBytes(pixels(60, 100, 64));
        final next = (await LocalPageSource.open(
          folder.path,
        ) as PageSourceOpened).source;
        final oldPath = bridge.injectedPaths.last;
        final before = bridge.shownPaths.length;
        try {
          final turning = gpu.present(
            source: next,
            index: 0,
            physicalSize: const Size(800, 600),
          );
          upload.complete();
          expect(await turning, isTrue);
          await gpu.enhancementsIdle;
          expect(gpu.presentedFrame!.source, same(next));
          expect(gpu.editableTranslationLayer(0), isNull);
          expect(gpu.translationRasterForProbe(0), isNull);
          final nextFrames = bridge.shownPaths.skip(before);
          expect(nextFrames.first, isNull);
          expect(nextFrames, isNot(contains(oldPath)));
        } finally {
          await next.close();
        }
      },
      skip: !Platform.isMacOS,
    );

    test(
      'preview and a round trip keep the edit and reuse the clean SR cache',
      () async {
        await showTranslation();
        await gpu.setUpscaleEnabled(true);
        await gpu.enhancementsIdle;
        expect(
          await gpu.editTranslationText(
            index: 0,
            expected: layer,
            box: 0,
            text: '',
          ),
          isTrue,
        );
        final edited = bridge.shownPaths.last!;
        expect(await gpu.setOriginalPreview(true), isTrue);
        expect(bridge.shownPaths.last, isNull);
        expect(gpu.editableTranslationLayer(0), isNull);
        expect(await gpu.setOriginalPreview(false), isTrue);
        expect(bridge.shownPaths.last, edited);

        Future<void> showPage(int index) async {
          expect(
            await gpu.present(
              source: source,
              index: index,
              physicalSize: const Size(800, 600),
            ),
            isTrue,
          );
          await gpu.enhancementsIdle;
        }

        await showPage(1);
        await showPage(0);
        expect(gpu.editableTranslationLayer(0)!.boxes.single.text, isEmpty);
        final raster = image.decodePng(
          await File(bridge.shownPaths.last!).readAsBytes(),
        )!;
        expect(raster.height, 100);
        expect(raster.every((pixel) => pixel.r == 226), isTrue);
        expect(
          nativeInputs.where((entry) => entry.path.contains('clean-input.png')),
          hasLength(1),
        );
      },
      skip: !Platform.isMacOS,
    );

    test(
      'a corrupt cached background does not prevent an ordinary edit',
      () async {
        await showTranslation();
        await gpu.setUpscaleEnabled(true);
        await gpu.enhancementsIdle;
        final cache = await SuperResolutionLog.cacheDirectory();
        final base = await cache
            .list()
            .where(
              (entry) =>
                  p.basename(entry.path).startsWith('translated_clean_v1_'),
            )
            .single;
        await File(base.path).writeAsBytes([0, 1, 2]);
        expect(
          await gpu.editTranslationText(
            index: 0,
            expected: layer,
            box: 0,
            text: '',
          ),
          isTrue,
        );
        await gpu.enhancementsIdle;
        final raster = image.decodePng(
          await File(bridge.shownPaths.last!).readAsBytes(),
        )!;
        expect((raster.width, raster.height), (30, 50));
        expect(raster.every((pixel) => pixel.r == 228), isTrue);
        expect(gpu.editableTranslationLayer(0)!.boxes.single.text, isEmpty);
      },
      skip: !Platform.isMacOS,
    );
  });
}
