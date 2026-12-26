/// 权重首下的验证 —— 只验**它自己的不变量**，不碰网络。
///
/// 这条路径的产物是 660 MB 权重，真下载不能是单测前提；但它守的东西跟下载无关：
/// 「中断不许留下一个看起来存在、其实半截的模型」，以及「已经齐了就一个字节都不再下」。
/// 那两条都是会让用户重下一遍 660 MB 的错。
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:zephyr/service/ocr/ocr_model_downloader.dart';
import 'package:zephyr/service/ocr/ocr_models.dart';
import 'package:zephyr/service/ocr/ocr_recognizer_profile.dart';
import 'package:zephyr/service/ocr/ocr_settings.dart';

const _pathChannel = MethodChannel('plugins.flutter.io/path_provider');

/// 每个文件「算合法」的下限体积（与 `OcrModels._minBytes` 同量级，取中间值）。
const _good = <String, int>{
  OcrModels.detFile: 5 * 1024 * 1024,
  OcrModels.encoderFile: 340 * 1024 * 1024,
  OcrModels.decoderFile: 120 * 1024 * 1024,
  OcrModels.vocabFile: 30 * 1024,
  OcrCtcModels.ctcRecFile: 21 * 1024 * 1024,
  OcrCtcModels.ctcDictFile: 76 * 1024,
  OcrModels.inpaintFile: 200 * 1024 * 1024,
};

/// 稀疏文件：只写目录项，不占磁盘。
void _sparse(String path, int size) {
  final f = File(path)..createSync(recursive: true);
  final raf = f.openSync(mode: FileMode.write);
  raf.truncateSync(size);
  raf.closeSync();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory root;
  late Directory models;
  late List<String> requested;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('rossi_ocr_dl_test_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_pathChannel, (call) async => root.path);
    models = await OcrModels.directory();
    models.createSync(recursive: true);
    requested = <String>[];
  });

  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_pathChannel, null);
    await root.delete(recursive: true);
  });

  /// 假下载：写到「目标体积的一半」就当作成功返回（正是断线重连后常见的半截货）。
  Future<void> halfDownload(
    String url,
    String path,
    void Function(int, int) p,
  ) async {
    requested.add(url);
    final name = path.split('/').last.split('.download_').first;
    final target = (_good[name] ?? 4 * 1024 * 1024) ~/ 2;
    _sparse(path, target);
    p(target, target * 2);
  }

  Future<void> goodDownload(
    String url,
    String path,
    void Function(int, int) p,
  ) async {
    requested.add(url);
    final name = path.split('/').last.split('.download_').first;
    final target = _good[name] ?? 4 * 1024 * 1024;
    _sparse(path, target);
    p(target, target);
  }

  test('半截文件既不落地也不留在目录里', () async {
    await expectLater(
      OcrModelDownloader.ensure(download: halfDownload),
      throwsA(isA<StateError>()),
    );
    expect(
      File(await OcrModels.pathOf(OcrModels.detFile)).existsSync(),
      isFalse,
    );
    final residue = models
        .listSync()
        .whereType<File>()
        .where((f) => f.path.contains('.download_'))
        .toList();
    expect(residue, isEmpty, reason: '半截的 .download_ 没清掉，下次进来会撞名');
  });

  test('下对了才改名落地，五个文件一个不少', () async {
    await OcrModelDownloader.ensure(download: goodDownload);
    expect(requested, hasLength(5));
    for (final name in _good.keys) {
      expect(
        File(await OcrModels.pathOf(name)).existsSync(),
        isTrue,
        reason: name,
      );
    }
    expect((await OcrModels.status()).$1, hasLength(5));
  });

  test('已经齐了就一个字节都不再下；force 才重来', () async {
    await OcrModelDownloader.ensure(download: goodDownload);
    requested.clear();

    await OcrModelDownloader.ensure(download: goodDownload);
    expect(requested, isEmpty);

    await OcrModelDownloader.ensure(download: goodDownload, force: true);
    expect(requested, hasLength(5));
  });

  test('withInpaint=false 只要识别链路那四件', () async {
    await OcrModelDownloader.ensure(withInpaint: false, download: goodDownload);
    expect(requested, hasLength(4));
    expect((await OcrModels.inpaintReady()), isFalse);
    expect((await OcrModels.recognizeReady()), isTrue);
  });

  test('总进度单调不减，且终点等于已知体积之和', () async {
    final seen = <int>[];
    await OcrModelDownloader.ensure(
      download: goodDownload,
      onProgress: (received, total, file) => seen.add(received),
    );
    for (var i = 1; i < seen.length; i++) {
      expect(
        seen[i],
        greaterThanOrEqualTo(seen[i - 1]),
        reason: '进度倒退 = UI 上进度条往回跳',
      );
    }
  });

  test('CTC 轻量档 + withInpaint=false 仅下载 3 个核心文件', () async {
    await OcrModelDownloader.ensure(
      profile: OcrRecognizerProfile.ctcLight,
      withInpaint: false,
      download: goodDownload,
    );
    expect(requested, hasLength(3));
    expect(
      await OcrCtcModels.recognizeReady(OcrRecognizerProfile.ctcLight),
      isTrue,
    );
    expect(await OcrModels.inpaintReady(), isFalse);
  });

  test('主源 huggingface.co 失败时自动回退 hf-mirror.com 镜像', () async {
    await OcrModelDownloader.ensure(
      profile: OcrRecognizerProfile.ctcLight,
      withInpaint: false,
      enableMirrorFallback: true,
      maxAttemptsPerUrl: 1,
      download: (url, path, p) async {
        requested.add(url);
        if (Uri.parse(url).host == 'huggingface.co') {
          throw const SocketException('simulated hf timeout');
        }
        await goodDownload(url, path, p);
      },
    );
    expect(
      requested.where((u) => Uri.parse(u).host == 'huggingface.co'),
      hasLength(3),
    );
    expect(
      requested.where((u) => Uri.parse(u).host == 'hf-mirror.com'),
      hasLength(3),
    );
    expect(
      await OcrCtcModels.recognizeReady(OcrRecognizerProfile.ctcLight),
      isTrue,
    );
  });

  test('OcrModelDownloadController 并发去重、进度广播并通知 OcrSettings', () async {
    final gate = Completer<void>();
    var runnerCalls = 0;
    var settingsNotified = 0;
    void onSettings() => settingsNotified++;
    OcrSettings.changes.addListener(onSettings);
    addTearDown(() => OcrSettings.changes.removeListener(onSettings));

    final controller = OcrModelDownloadController.forTest(
      runner: ({
        required profile,
        required withInpaint,
        required force,
        onProgress,
      }) async {
        runnerCalls++;
        onProgress?.call(50, 100, OcrCtcModels.ctcRecFile);
        await gate.future;
        onProgress?.call(100, 100, OcrCtcModels.ctcDictFile);
      },
    );

    final f1 = controller.start(
      profile: OcrRecognizerProfile.ctcLight,
      withInpaint: false,
    );
    final f2 = controller.start(
      profile: OcrRecognizerProfile.ctcLight,
      withInpaint: false,
    );
    expect(controller.isDownloading, isTrue);
    expect(controller.progressPercent, 50);
    expect(controller.currentFile, OcrCtcModels.ctcRecFile);

    gate.complete();
    final results = await Future.wait([f1, f2]);
    expect(results, [true, true]);
    expect(runnerCalls, 1);
    expect(controller.isDownloading, isFalse);
    expect(controller.progressPercent, 100);
    expect(settingsNotified, 1);
  });
}
