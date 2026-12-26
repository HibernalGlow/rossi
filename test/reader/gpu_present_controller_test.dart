import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as image;
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zephyr/gpu/gpu_present_bridge.dart';
import 'package:zephyr/reader/gpu_present_controller.dart';
import 'package:zephyr/reader/local_page_source.dart';
import 'package:zephyr/reader/translated_page_controller.dart';
import 'package:zephyr/service/app_identity/freya_paths.dart';
import 'package:zephyr/service/ocr/ocr_models.dart';
import 'package:zephyr/service/ocr/ocr_settings.dart';
import 'package:zephyr/service/ocr/ocr_translator.dart';
import 'package:zephyr/service/ocr/translated_page_builder.dart';
import 'package:zephyr/src/rust/api/local.dart';
import 'package:zephyr/src/rust/api/ocr.dart';
import 'package:zephyr/type/enum.dart';
import 'package:zephyr/src/rust/frb_generated.dart';
import 'package:zephyr/reader/page_source.dart';
import 'package:zephyr/reader/super_resolution_status.dart';
import 'package:zephyr/page/setting/real_sr/service/real_sr_book_scope.dart';
import 'package:zephyr/page/setting/real_sr/service/real_sr_force_upscale.dart';
import 'package:zephyr/page/setting/real_sr/service/real_sr_settings.dart';
import 'package:zephyr/page/setting/real_sr/service/mimage_onnx_model_config.dart';
import 'package:zephyr/page/setting/real_sr/service/super_resolution_log.dart';

import 'package:zephyr/reader/translated_hd_page.dart';
import 'package:zephyr/service/ocr/translated_page_layer.dart';
import 'package:zephyr/util/coreml/coreml_model_config.dart';

part 'gpu_present_translated_sr_cases.dart';
part 'gpu_present_clean_coreml_cases.dart';

class _Source extends PageSource {
  String? pagePath;

  @override
  Future<String?> getPageFilePath(int index) async => pagePath;

  /// 换书用：路径变了才算是另一份来源（呈现器按路径判断要不要重新 open）。
  String pathOverride = '/test/book.cbz';

  @override
  String get path => pathOverride;

  @override
  int get pageCount => 10;

  @override
  List<PageRef> get pages => [];

  @override
  RasterTargetRef? rasterTargetFor(int index) =>
      RasterTargetRef(path: path, index: index);

  @override
  Future<PageLoadOutcome> load(
    int index, {
    int? targetWidth,
    PageLoadIntent intent = PageLoadIntent.interactive,
  }) => throw StateError('Cached SR must not reload the source');

  @override
  Future<void> close() async {}
}

class _Bridge extends GpuPresentBridge {
  int? currentIndex;
  bool enhanced = false;
  bool originalPreview = false;
  int injections = 0;
  int checks = 0;
  bool reportsEnhancedTrack = true;
  Completer<void>? injectionGate;
  bool Function(String path)? rejectInjection;
  int showCalls = 0;
  int initCalls = 0;
  Completer<void>? showGate;
  bool failShow = false;
  int opens = 0;
  Completer<void>? statsGate;
  bool windowsPageIndex = false;
  final List<String> injectedPaths = [];
  final List<String?> shownPaths = [];
  String? _lastInjectedPath;

  @override
  Future<GpuPresentStatus> tryInit({
    required int width,
    required int height,
  }) async {
    initCalls++;
    return const GpuPresentStatus(state: GpuPresentState.ready, textureId: 1);
  }

  @override
  Future<int> open(String path) async {
    opens++;
    currentIndex = null;
    enhanced = false;
    return 10;
  }

  @override
  Future<void> show(int index) async {
    showCalls++;
    final path = currentIndex == index && enhanced && !originalPreview
        ? _lastInjectedPath
        : null;
    await showGate?.future;
    if (failShow) throw StateError('show failed');
    if (currentIndex != index) {
      // 模拟离开保留集后原生侧淘汰增强图。
      enhanced = false;
    }
    currentIndex = index;
    shownPaths.add(path);
  }

  @override
  Future<bool> setOriginalPreview({required bool active}) async {
    originalPreview = active;
    return true;
  }

  @override
  Future<bool> setEnhancedImage(
    int index,
    String imagePath, {
    int? width,
    int? height,
  }) async {
    injections++;
    injectedPaths.add(imagePath);
    final sourceEpoch = opens;
    await injectionGate?.future;
    if (sourceEpoch != opens || (rejectInjection?.call(imagePath) ?? false)) {
      return false;
    }
    enhanced = true;
    _lastInjectedPath = imagePath;
    return true;
  }

  @override
  Future<GpuPresentStats> stats() async {
    checks++;
    await statsGate?.future;
    return GpuPresentStats.fromMap({
      'ok': true,
      'state': 'ready',
      'probe': jsonEncode({
        if (windowsPageIndex)
          'pageIndex': currentIndex
        else
          'currentIndex': currentIndex,
        'sourceWidth': 1200,
        'sourceHeight': 600,
        if (reportsEnhancedTrack)
          'usedEnhanced': enhanced && !originalPreview ? 1 : 0,
      }),
    });
  }
}

Future<void> _until(bool Function() condition) async {
  final deadline = DateTime.now().add(const Duration(seconds: 5));
  while (!condition()) {
    if (DateTime.now().isAfter(deadline)) {
      fail('Timed out waiting for the enhancement pipeline');
    }
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  _translatedSrCases();
  _cleanCoremlCases();

  group('GPU enhancement replacement', () {
    late Directory cache;
    late Directory srDir;
    late _Source source;
    late _Bridge bridge;
    late GpuPresentController controller;
    const viewport = Size(800, 600);
    const pathChannel = MethodChannel('plugins.flutter.io/path_provider');

    setUp(() async {
      SharedPreferences.setMockInitialValues({
        'realsr_prefetch_forward': 0,
        'realsr_prefetch_back': 0,
      });
      cache = await Directory.systemTemp.createTemp('rossi_sr_test_');
      _useTestStorage(cache);
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(pathChannel, (call) async => cache.path);
      source = _Source();
      // 产物落点由被测代码自己决定，这里问它要，别再手拼一遍。
      srDir = await SuperResolutionLog.cacheDirectory();
      // 解码由假 bridge 接管，这里只模拟已落盘的超分产物。
      await File(
        '${srDir.path}/sr_${source.path.hashCode}_0_${await RealSrSettings.loadCacheKey()}.png',
      ).writeAsBytes([1]);
      bridge = _Bridge();
      controller = GpuPresentController(bridge);
      await Future<void>.delayed(Duration.zero);
      controller.setUpscaleEnabled(true);
      await Future<void>.delayed(Duration.zero);
    });

    tearDown(() async {
      RealSrForceUpscale.instance.reset();
      controller.dispose();
      await controller.enhancementsIdle;
      await SuperResolutionLog.flush();
      resetFreyaPathsForTest();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(pathChannel, null);
      await cache.delete(recursive: true);
    });

    test('译文页占用增强图轨：超分让路，且被淘汰后重新注回成品页', () async {
      // 这是「翻回来芯片还在说译文页、画面却已经是原图」那一类谎的闸：
      // 假桥在 show() 里模拟离开保留集就淘汰增强图，所以第二次呈现必须重新注入。
      const translated = '/tmp/rossi_done_p0.png';
      controller.translationOwnedPages[0] = translated;

      await controller.present(
        source: source,
        index: 0,
        physicalSize: viewport,
      );
      await _until(() => bridge.injectedPaths.contains(translated));
      expect(bridge.injectedPaths, contains(translated));

      // 翻到别页再翻回来：呈现器报「这一帧是原图」，归属里的路径必须被重新注回去。
      await controller.present(
        source: source,
        index: 1,
        physicalSize: viewport,
      );
      final before = bridge.injectedPaths.length;
      await controller.present(
        source: source,
        index: 0,
        physicalSize: viewport,
      );
      await _until(() => bridge.injectedPaths.length > before);
      expect(bridge.injectedPaths.last, translated);
      // 译文占用的那一页，超分一次都不许注自己的产物（注了就等于把译文冲掉）。
      expect(bridge.injectedPaths.where((p) => p.contains('sr_')), isEmpty);
    });

    test('超分没开：译文页翻回来也必须重新注回（重注入不许依赖超分开关）', () async {
      // 「好不容易生成好的翻译，翻个页就没了」的那一半根因在这里：
      // `present` 只有 `_isUpscaleEnabled` 才走 `_scheduleEnhancements`，
      // 而 `_reassertTranslatedPage` 过去只挂在那条路上 —— 于是「超分没开、旁路也没开」
      // 这一格子里没有任何人负责把成品页注回来，芯片却继续说「译文页」。
      // 用一台没开过超分的控制器：setUp 那台已经开了，复用就测不到这一格。
      final srOffBridge = _Bridge();
      final srOff = GpuPresentController(srOffBridge);
      addTearDown(srOff.dispose);
      await Future<void>.delayed(Duration.zero);
      expect(srOff.isUpscaleEnabled, isFalse);
      expect(srOff.isOriginalPreview, isFalse, reason: '旁路开着的话这条轨本就不参显');

      const translated = '/tmp/rossi_done_p0_sr_off.png';
      srOff.translationOwnedPages[0] = translated;

      await srOff.present(source: source, index: 0, physicalSize: viewport);
      await _until(() => srOffBridge.injectedPaths.contains(translated));

      // 翻到别页（假桥在 show() 里模拟离开保留集就淘汰），再翻回来。
      await srOff.present(source: source, index: 1, physicalSize: viewport);
      final before = srOffBridge.injectedPaths.length;
      await srOff.present(source: source, index: 0, physicalSize: viewport);
      await _until(() => srOffBridge.injectedPaths.length > before);
      expect(
        srOffBridge.injectedPaths.where((p) => p == translated).length,
        greaterThan(1),
        reason: '超分关着也要把译文页重新注回增强图轨',
      );
    });

    for (final windows in [false, true]) {
      test('原始尺寸不依赖超分，拒绝过期页和其他来源（Windows=$windows）', () async {
        controller.setUpscaleEnabled(false);
        bridge.windowsPageIndex = windows;
        await controller.present(
          source: source,
          index: 0,
          physicalSize: viewport,
        );
        expect(await controller.sourceSizeFor(source, 1), isNull);
        expect(await controller.sourceSizeFor(_Source(), 0), isNull);
        expect(
          await controller.sourceSizeFor(source, 0),
          const Size(1200, 600),
        );
        final checks = bridge.checks;
        expect(
          await controller.sourceSizeFor(source, 0),
          const Size(1200, 600),
        );
        expect(bridge.checks, checks, reason: '布局重建不应重复读取原生统计');
      });
    }

    test('完成帧同时提交页码、画布、计数；渲染期间不复用旧帧', () async {
      controller.setUpscaleEnabled(false);
      await controller.present(
        source: source,
        index: 0,
        physicalSize: viewport,
      );
      expect(controller.presentedFrame!.matches(source, 0, viewport), isTrue);
      expect(
        controller.presentedFrame!.matches(_Source(), 0, viewport),
        isFalse,
      );
      final gate = Completer<void>();
      bridge.showGate = gate;
      final pending = controller.present(
        source: source,
        index: 1,
        physicalSize: const Size(300, 600),
      );
      expect(controller.isPresenting, isTrue);
      expect(controller.presentedFrame, isNull);
      expect(controller.presentCount, 1);
      final observed = <(int, int)>[];
      controller.addListener(() {
        final frame = controller.presentedFrame;
        if (frame != null) observed.add((controller.presentCount, frame.index));
      });
      gate.complete();
      expect(await pending, isTrue);
      expect(observed, isNotEmpty);
      expect(observed.every((frame) => frame == (2, 1)), isTrue);
      expect(controller.isPresenting, isFalse);
      expect(controller.presentedFrame!.physicalSize, const Size(300, 600));
    });

    test('同一物理画布翻页不重复初始化呈现目标', () async {
      controller.setUpscaleEnabled(false);
      await controller.present(
        source: source,
        index: 0,
        physicalSize: viewport,
      );
      await controller.present(
        source: source,
        index: 1,
        physicalSize: viewport,
      );
      expect(bridge.initCalls, 1);
      expect(bridge.showCalls, 2);
    });

    test('1 px 尺寸变化会重绘，失败后的同页重试也必须重新 show', () async {
      controller.setUpscaleEnabled(false);
      await controller.present(
        source: source,
        index: 0,
        physicalSize: viewport,
      );
      const resized = Size(801, 600);
      await controller.present(source: source, index: 0, physicalSize: resized);
      expect(bridge.showCalls, 2);
      expect(controller.presentedFrame!.physicalSize, resized);
      bridge.failShow = true;
      expect(
        await controller.present(
          source: source,
          index: 1,
          physicalSize: resized,
        ),
        isFalse,
      );
      expect(controller.presentedFrame, isNull);
      bridge.failShow = false;
      expect(
        await controller.present(
          source: source,
          index: 0,
          physicalSize: resized,
        ),
        isTrue,
      );
      expect(bridge.showCalls, 4);
      expect(controller.presentedFrame!.index, 0);
    });

    test('切页期间迟到的超分只能注入缓存，不能把旧页重新上屏', () async {
      final injection = Completer<void>();
      bridge.injectionGate = injection;
      await controller.present(
        source: source,
        index: 0,
        physicalSize: viewport,
      );
      await _until(() => bridge.injections == 1);

      final nextFrame = Completer<void>();
      bridge.showGate = nextFrame;
      final turning = controller.present(
        source: source,
        index: 1,
        physicalSize: const Size(300, 600),
      );
      await _until(() => bridge.showCalls == 2);
      injection.complete();
      await controller.enhancementsIdle;
      expect(bridge.showCalls, 2, reason: '旧页超分不能插入新页的 show 后面');
      expect(controller.presentedFrame, isNull);
      nextFrame.complete();
      await turning;
      expect(controller.presentedFrame!.index, 1);
      expect(bridge.currentIndex, 1);
    });

    test('超分重绘在飞时翻页等待完成，不与同一纹理并发写入', () async {
      final injection = Completer<void>();
      bridge.injectionGate = injection;
      await controller.present(
        source: source,
        index: 0,
        physicalSize: viewport,
      );
      await _until(() => bridge.injections == 1);
      final redraw = Completer<void>();
      bridge.showGate = redraw;
      injection.complete();
      await _until(() => bridge.showCalls == 2);
      expect(controller.isPresenting, isTrue);
      expect(
        await controller.present(
          source: source,
          index: 1,
          physicalSize: viewport,
        ),
        isFalse,
      );
      expect(bridge.showCalls, 2);
      redraw.complete();
      await controller.enhancementsIdle;
      expect(controller.isPresenting, isFalse);
      expect(
        await controller.present(
          source: source,
          index: 1,
          physicalSize: viewport,
        ),
        isTrue,
      );
      expect(controller.presentedFrame!.index, 1);
    });

    test(
      'cached prefetch never changes the current frame and remains reusable',
      () async {
        final key = await RealSrSettings.loadCacheKey();
        for (final index in [1, 2]) {
          await File(
            '${srDir.path}/sr_${source.path.hashCode}_${index}_$key.png',
          ).writeAsBytes([2]);
        }
        await RealSrSettings.savePrefetch(forward: 1, back: 1);
        for (var pass = 0; pass < 4; pass++) {
          await controller.present(
            source: source,
            index: 0,
            physicalSize: viewport,
          );
          await controller.enhancementsIdle;
          expect(bridge.currentIndex, 0);
          expect(bridge.enhanced, isTrue);
          expect(bridge.injectedPaths.last, contains('_0_$key'));
          await controller.present(
            source: source,
            index: 1,
            physicalSize: viewport,
          );
          await controller.enhancementsIdle;
          expect(bridge.currentIndex, 1);
          expect(bridge.enhanced, isTrue);
          expect(bridge.injectedPaths.last, contains('_1_$key'));
        }
        expect(bridge.injections, 8);
        expect(bridge.opens, 1, reason: '预超分设置不得重新打开来源');
      },
    );

    test(
      'enhanced frame notifies listeners after injection and redraw',
      () async {
        bridge.injectionGate = Completer<void>();
        await controller.present(
          source: source,
          index: 0,
          physicalSize: viewport,
        );
        await _until(() => bridge.injections == 1);
        final before = controller.presentCount;
        final frames = <int>[];
        controller.addListener(() => frames.add(controller.presentCount));

        bridge.injectionGate!.complete();
        await _until(() => bridge.checks >= 2);

        expect(bridge.enhanced, isTrue);
        expect(controller.presentCount, before + 1);
        expect(frames, contains(before + 1));
      },
    );

    test('returning after eviction reinjects the cached SR file', () async {
      await controller.present(
        source: source,
        index: 0,
        physicalSize: viewport,
      );
      await _until(() => bridge.checks >= 2);
      expect(bridge.injections, 1);

      // 中间页不增强，确保最后一次确认仍指向第 0 页。
      controller.setUpscaleEnabled(false);
      await Future<void>.delayed(Duration.zero);
      await controller.present(
        source: source,
        index: 9,
        physicalSize: viewport,
      );
      expect(bridge.enhanced, isFalse);
      await controller.present(
        source: source,
        index: 0,
        physicalSize: viewport,
      );
      controller.setUpscaleEnabled(true);
      await _until(() => bridge.injections == 2 && bridge.enhanced);

      expect(bridge.currentIndex, 0);
      expect(bridge.originalPreview, isFalse);
    });

    test('restoring automatic SR also restores enhanced preview', () async {
      controller.dispose();
      SharedPreferences.setMockInitialValues({'realsr_auto_upscale': true});
      bridge = _Bridge()..originalPreview = true;
      controller = GpuPresentController(bridge);

      await controller.present(
        source: source,
        index: 0,
        physicalSize: viewport,
      );
      await _until(() => bridge.injections == 1 && bridge.enhanced);

      expect(controller.isUpscaleEnabled, isTrue);
      expect(bridge.originalPreview, isFalse);
    });

    test(
      'leaving original preview redraws the current page immediately',
      () async {
        await controller.present(
          source: source,
          index: 0,
          physicalSize: viewport,
        );
        await _until(() => bridge.injections == 1 && bridge.enhanced);

        await controller.setOriginalPreview(true);
        expect(bridge.originalPreview, isTrue);
        final callsBeforeRestore = bridge.showCalls;

        await controller.setOriginalPreview(false);

        expect(bridge.originalPreview, isFalse);
        expect(bridge.showCalls, callsBeforeRestore + 1);
        expect(controller.isOriginalPreview, isFalse);
      },
    );

    test('original preview does not start enhancement work', () async {
      await controller.setOriginalPreview(true);
      await controller.present(
        source: source,
        index: 0,
        physicalSize: viewport,
      );
      await Future<void>.delayed(const Duration(milliseconds: 30));

      expect(bridge.injections, 0);
      expect(bridge.originalPreview, isTrue);
    });

    test(
      'missing native diagnostics do not cause repeated injection',
      () async {
        bridge.reportsEnhancedTrack = false;
        await controller.present(
          source: source,
          index: 0,
          physicalSize: viewport,
        );
        await _until(() => bridge.checks == 1);
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(bridge.injections, 0);
      },
    );

    test(
      'switching model clears native track and uses that model cache',
      () async {
        await controller.present(
          source: source,
          index: 0,
          physicalSize: viewport,
        );
        await _until(() => bridge.checks >= 2);
        final oldPath = bridge.injectedPaths.single;
        const newKey = 'mimage_onnx_realesr_general_v3_0';
        await File('${srDir.path}/sr_${source.path.hashCode}_0_$newKey.png')
            .writeAsBytes([2]);
        await RealSrSettings.saveMImageModel(MImageOnnxModel.general);
        await _until(() => bridge.opens == 2);
        await _until(
          () => bridge.injectedPaths.any((path) => path.contains(newKey)),
        );
        expect(bridge.injectedPaths.last, isNot(oldPath));
        expect(bridge.enhanced, isTrue);
        final opens = bridge.opens;
        await controller.present(
          source: source,
          index: 0,
          physicalSize: viewport,
        );
        expect(bridge.opens, opens, reason: '普通重建不得重新打开来源');
      },
      skip: !Platform.isMacOS,
    );

    test('switching engines replaces the track in both directions without mixing caches', () async {
      await controller.present(
        source: source,
        index: 0,
        physicalSize: viewport,
      );
      await _until(() => bridge.checks >= 2);
      final onnxPath = bridge.injectedPaths.last;
      const nativeKey = 'breeze_coreml_waifu2x_photo_noise0_scale2x.mlmodel_2x';
      await File('${srDir.path}/sr_${source.path.hashCode}_0_$nativeKey.png')
          .writeAsBytes([3]);
      await RealSrSettings.saveEngine(SuperResolutionEngine.breezeCoreML);
      await _until(() => bridge.injectedPaths.last.contains(nativeKey));
      expect(bridge.opens, 2);
      expect(bridge.enhanced, isTrue);
      await RealSrSettings.saveEngine(SuperResolutionEngine.mimageOnnx);
      await _until(() => bridge.injectedPaths.last == onnxPath);
      expect(bridge.opens, 3);
      expect(bridge.enhanced, isTrue);
    }, skip: !Platform.isMacOS);

    test('switching models discards work waiting on old diagnostics', () async {
      bridge.statsGate = Completer<void>();
      await controller.present(
        source: source,
        index: 0,
        physicalSize: viewport,
      );
      await _until(() => bridge.checks == 1);
      await controller.setUpscaleEnabled(false);
      await RealSrSettings.saveMImageModel(MImageOnnxModel.general);
      await _until(() => bridge.opens == 2);
      bridge.statsGate!.complete();
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(bridge.injections, 0);
      expect(bridge.enhanced, isFalse);
    }, skip: !Platform.isMacOS);

    test('unchanged page does not repeatedly query or inject', () async {
      await controller.present(
        source: source,
        index: 0,
        physicalSize: viewport,
      );
      await _until(() => bridge.checks >= 2);
      final checks = bridge.checks;
      for (var i = 0; i < 5; i++) {
        await controller.present(
          source: source,
          index: 0,
          physicalSize: viewport,
        );
      }
      expect(bridge.checks, checks);
      expect(bridge.injections, 1);
    });

    // ── 顶栏那枚芯片读的三样东西 ──
    //
    // 这几条守的不是「值算得对不对」（那是纯函数的判据），而是**打点打在了真的
    // 那一步上**：状态必须由呈现器的证据推出来，不能由「我调过那个方法」推出来。
    // 从前那条老路（日志说成功、画面还是原图）就是这么来的。

    test('呈现器确认替换后，当前页状态是「已超分」', () async {
      await controller.present(
        source: source,
        index: 0,
        physicalSize: viewport,
      );
      await _until(() => bridge.enhanced);

      final status = controller.currentPageUpscaleStatus;
      expect(status.phase, SuperResolutionPagePhase.applied);
      expect(status.index, 0);
      expect(status.pageNumber, 1);
    });

    test('翻到预超分过的邻页时，状态也落在「已超分」上', () async {
      final key = await RealSrSettings.loadCacheKey();
      await File('${srDir.path}/sr_${source.path.hashCode}_1_$key.png')
          .writeAsBytes(image.encodePng(image.Image(width: 3, height: 5)));
      await RealSrSettings.savePrefetch(forward: 1, back: 0);

      await controller.present(
        source: source,
        index: 0,
        physicalSize: viewport,
      );
      // 第 1 页在后台被预超分（注入进呈现器，但没上屏）。
      await _until(
        () =>
            controller.upscaleStatusForPage(1).phase ==
            SuperResolutionPagePhase.ready,
      );

      await controller.present(
        source: source,
        index: 1,
        physicalSize: viewport,
      );
      await _until(
        () =>
            controller.currentPageUpscaleStatus.phase ==
            SuperResolutionPagePhase.applied,
      );

      final status = controller.currentPageUpscaleStatus;
      expect(status.phase, SuperResolutionPagePhase.applied);
      expect(status.enhancedSize, const Size(3, 5));
    });

    test('关掉开关后不再声称「已超分」', () async {
      await controller.present(
        source: source,
        index: 0,
        physicalSize: viewport,
      );
      await _until(
        () =>
            controller.currentPageUpscaleStatus.phase ==
            SuperResolutionPagePhase.applied,
      );

      controller.setUpscaleEnabled(false);
      await Future<void>.delayed(Duration.zero);

      // 盘上的产物还在，但画面已经旁路回原图 —— 这时说「已超分」就是撒谎。
      expect(
        controller.currentPageUpscaleStatus.phase,
        SuperResolutionPagePhase.disabled,
      );
    });

    test('对比原图时状态是「原图对比」，且保留超分分辨率', () async {
      await controller.present(
        source: source,
        index: 0,
        physicalSize: viewport,
      );
      await _until(
        () =>
            controller.currentPageUpscaleStatus.phase ==
            SuperResolutionPagePhase.applied,
      );

      await controller.setOriginalPreview(true);
      expect(
        controller.currentPageUpscaleStatus.phase,
        SuperResolutionPagePhase.originalPreview,
      );

      await controller.setOriginalPreview(false);
      await _until(
        () =>
            controller.currentPageUpscaleStatus.phase ==
            SuperResolutionPagePhase.applied,
      );
      expect(
        controller.currentPageUpscaleStatus.phase,
        SuperResolutionPagePhase.applied,
      );
    });

    test('超分产物的分辨率按产物的字节量出来（不是猜的 2×）', () async {
      // 换一份**真的** PNG 当产物：分辨率是量出来的，所以这里必须给真文件。
      final key = await RealSrSettings.loadCacheKey();
      final outFile = File(
        '${srDir.path}/sr_${source.path.hashCode}_0_$key.png',
      );
      await outFile.writeAsBytes(
        image.encodePng(image.Image(width: 6, height: 9)),
      );

      await controller.present(
        source: source,
        index: 0,
        physicalSize: viewport,
      );
      await _until(
        () =>
            controller.currentPageUpscaleStatus.phase ==
            SuperResolutionPagePhase.applied,
      );

      final status = controller.currentPageUpscaleStatus;
      expect(status.enhancedSize, const Size(6, 9));
      // 归档来源拿不到页文件路径，量不到原图尺寸 —— 那就**没有**原图尺寸，
      // 不许编一个出来（界面上「不知道」与「0×0」是两件事）。
      expect(status.sourceSize, isNull);
    });

    test('拿不到超分输入时，当前页状态落到「超分失败」', () async {
      // 删掉 setUp 预置的产物，逼流水线去走推理那一段；而这份来源既没有页文件
      // 路径、也不给原始字节，于是必然失败。
      final key = await RealSrSettings.loadCacheKey();
      final outFile = File(
        '${srDir.path}/sr_${source.path.hashCode}_0_$key.png',
      );
      if (await outFile.exists()) await outFile.delete();

      await controller.present(
        source: source,
        index: 0,
        physicalSize: viewport,
      );
      await _until(
        () =>
            controller.currentPageUpscaleStatus.phase ==
            SuperResolutionPagePhase.failed,
      );

      expect(
        controller.currentPageUpscaleStatus.phase,
        SuperResolutionPagePhase.failed,
      );
      // 失败时画面仍是原图：不能因为「试过了」就说已超分。
      expect(
        superResolutionPhaseHasEnhancedResult(
          controller.currentPageUpscaleStatus.phase,
        ),
        isFalse,
      );
    });

    test('换书后记账整体作废，不把上一本的结论搬到新书上', () async {
      // 让第 1 页也进流水线，并且**必然失败**（这份来源拿不到超分输入）。
      await RealSrSettings.savePrefetch(forward: 1, back: 0);
      await controller.present(
        source: source,
        index: 0,
        physicalSize: viewport,
      );
      await _until(
        () =>
            controller.upscaleStatusForPage(1).phase ==
            SuperResolutionPagePhase.failed,
      );

      // 换书之前把预取窗口收回到「只做当前页」：这样新书的第 1 页根本不会进队列，
      // 于是它的状态只可能来自「记账有没有作废」这一件事 ——
      // 旧记录还在，它就是上一本书留下的「超分失败」。
      await RealSrSettings.savePrefetch(forward: 0, back: 0);
      final other = _Source()..pathOverride = '/test/other.cbz';
      await controller.present(source: other, index: 0, physicalSize: viewport);
      await controller.enhancementsIdle;

      expect(
        controller.upscaleStatusForPage(1).phase,
        SuperResolutionPagePhase.idle,
        reason: '第 1 页在新书里没有任务，它的状态必须是「无记录」而不是上一本的残留',
      );
    });

    test('临时强制超分跨页生效且不修改书级或全局开关', () async {
      final key = await RealSrSettings.loadCacheKey();
      await File('${srDir.path}/sr_${source.path.hashCode}_1_$key.png')
          .writeAsBytes([2]);
      await controller.setUpscaleEnabled(false);
      await RealSrSettings.saveAutoUpscale(false);

      await controller.present(
        source: source,
        index: 0,
        physicalSize: viewport,
      );
      expect(
        controller.currentPageUpscaleStatus.phase,
        SuperResolutionPagePhase.disabled,
      );

      RealSrForceUpscale.instance.setEnabled(true);
      await _until(
        () =>
            controller.currentPageUpscaleStatus.phase ==
            SuperResolutionPagePhase.applied,
      );
      expect(controller.isUpscaleEnabled, isFalse);
      expect(controller.isEffectiveUpscaleEnabled, isTrue);

      await controller.present(
        source: source,
        index: 1,
        physicalSize: viewport,
      );
      await _until(
        () =>
            controller.currentPageUpscaleStatus.index == 1 &&
            controller.currentPageUpscaleStatus.phase ==
                SuperResolutionPagePhase.applied,
      );
      expect(await RealSrSettings.loadAutoUpscale(), isFalse);
      expect(await RealSrBookScope.overrideFor(source.path), isNull);

      RealSrForceUpscale.instance.setEnabled(false);
      await Future<void>.delayed(Duration.zero);
      expect(controller.isEffectiveUpscaleEnabled, isFalse);
      expect(
        controller.currentPageUpscaleStatus.phase,
        SuperResolutionPagePhase.disabled,
      );
    });

    test('已跳过的当前页随阈值重评，开启强制后立即应用增强轨', () async {
      final key = await RealSrSettings.loadCacheKey();
      final output = File(
        '${srDir.path}/sr_${source.path.hashCode}_0_$key.png',
      );
      await output.delete();
      final page = File(p.join(cache.path, 'page.png'));
      await page.writeAsBytes(
        image.encodePng(image.Image(width: 1000, height: 600)),
      );
      await RealSrSettings.saveResolutionThreshold(
        RealSrResolutionThreshold.p540,
      );
      await controller.present(
        source: source..pagePath = page.path,
        index: 0,
        physicalSize: viewport,
      );
      await _until(
        () =>
            controller.currentPageUpscaleStatus.phase ==
            SuperResolutionPagePhase.skipped,
      );
      expect(controller.currentPageUpscaleStatus.skipReason, contains('540'));
      expect(bridge.enhanced, isFalse);

      await RealSrSettings.saveResolutionThreshold(
        RealSrResolutionThreshold.p720,
      );
      await _until(
        () =>
            controller.currentPageUpscaleStatus.skipReason?.contains('720') ==
            true,
      );
      // 模拟后台产物刚落盘。只有重调度才能在不翻页的情况下应用它。
      await output.writeAsBytes([2]);
      RealSrForceUpscale.instance.setEnabled(true);
      await _until(
        () =>
            controller.currentPageUpscaleStatus.phase ==
            SuperResolutionPagePhase.applied,
      );
      expect(controller.currentPageUpscaleStatus.skipReason, isNull);
      expect(bridge.enhanced, isTrue);
    });
  }, skip: !GpuPresentBridge.isPlatformSupported);
}
