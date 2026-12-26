import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';
import 'package:zephyr/network/http/wind_http.dart';
import 'package:zephyr/service/ocr/ocr_log.dart';
import 'package:zephyr/service/ocr/ocr_models.dart';
import 'package:zephyr/service/ocr/ocr_recognizer_profile.dart';
import 'package:zephyr/service/ocr/ocr_settings.dart';

/// OCR 权重的首下与共享下载状态管理。
///
/// 沿用 RealSR 那套原子落盘写法（先下到 `.download_<uuid>` 再改名），
/// 并在网络层补齐大模型下载超时、瞬时重试与 HuggingFace 镜像回退（`hf-mirror.com`）。
class OcrModelDownloader {
  OcrModelDownloader._();

  /// 各权重文件的已知参考体积（字节），用于总进度汇总与缺失体积估算。
  static const knownSizes = <String, int>{
    OcrModels.detFile: 4745517,
    OcrModels.encoderFile: 343454249,
    OcrModels.decoderFile: 117480262,
    OcrModels.vocabFile: 30216,
    OcrCtcModels.ctcRecFile: 21334702,
    OcrCtcModels.ctcDictFile: 76327,
    OcrModels.inpaintFile: 206291843,
  };

  static int estimatedBytesOf(String file) => knownSizes[file] ?? 0;

  static int estimatedTotalBytes(Iterable<String> files) =>
      files.fold<int>(0, (sum, file) => sum + estimatedBytesOf(file));

  static String formatBytes(int bytes) {
    if (bytes <= 0) return '0 B';
    const kb = 1024;
    const mb = 1024 * 1024;
    if (bytes >= mb) {
      final value = bytes / mb;
      return '${value >= 100 ? value.toStringAsFixed(0) : value.toStringAsFixed(1)} MB';
    }
    if (bytes >= kb) {
      return '${(bytes / kb).toStringAsFixed(0)} KB';
    }
    return '$bytes B';
  }

  /// 为 HuggingFace 地址生成主源 + 镜像候选列表（主源失败时自动回退镜像）。
  static List<String> candidateUrlsFor(String url) {
    final uri = Uri.tryParse(url);
    if (uri == null || uri.host != 'huggingface.co') {
      return <String>[url];
    }
    final mirror = uri.replace(host: 'hf-mirror.com').toString();
    return <String>[url, mirror];
  }

  /// 下载缺失的权重（已就绪的跳过）。
  ///
  /// [withInpaint] 为 false 时只下识别链路（CTC 档约 26 MB，旧档约 460 MB）；成品页还要 LaMa（再 206 MB）。
  /// [onProgress] 报**总进度**：`(已传字节, 总字节, 当前文件名)`，保证单调不减。
  /// [download] 是网络那一跳的缝：默认走带长超时配置的 `WindHttp`。
  /// [enableMirrorFallback] 默认在生产下载（`download == null`）开启，测试可显式开启验证回退。
  static Future<void> ensure({
    OcrRecognizerProfile profile = OcrRecognizerProfile.mangaOcrLegacy,
    bool withInpaint = true,
    bool force = false,
    bool? enableMirrorFallback,
    int? maxAttemptsPerUrl,
    void Function(int received, int total, String file)? onProgress,
    Future<void> Function(String url, String path, OcrModelProgress)? download,
  }) async {
    final pull = download ?? _windDownload;
    final useMirror = enableMirrorFallback ?? (download == null);
    final attemptsPerUrl = maxAttemptsPerUrl ?? (download == null ? 2 : 1);
    final dir = await OcrModels.directory();
    await dir.create(recursive: true);

    final wanted = <String, String>{
      OcrModels.detFile: OcrModels.detUrl,
      if (profile == OcrRecognizerProfile.ctcLight) ...{
        OcrCtcModels.ctcRecFile: OcrCtcModels.ctcRecUrl,
        OcrCtcModels.ctcDictFile: OcrCtcModels.ctcDictUrl,
      } else ...{
        OcrModels.encoderFile: OcrModels.encoderUrl,
        OcrModels.decoderFile: OcrModels.decoderUrl,
        OcrModels.vocabFile: OcrModels.vocabUrl,
      },
      if (withInpaint) OcrModels.inpaintFile: OcrModels.inpaintUrl,
    };

    final grandTotal = wanted.keys
        .map((f) => knownSizes[f] ?? 0)
        .fold<int>(0, (a, b) => a + b);

    var doneBytes = 0;
    var highWaterBytes = 0;

    void report(int bytes, String file) {
      final clamped = grandTotal > 0 ? bytes.clamp(0, grandTotal) : bytes;
      if (clamped > highWaterBytes) {
        highWaterBytes = clamped;
      }
      onProgress?.call(highWaterBytes, grandTotal, file);
    }

    for (final entry in wanted.entries) {
      final file = entry.key;
      final url = entry.value;
      final destination = File(p.join(dir.path, file));
      if (!force && await _looksValid(destination, file)) {
        doneBytes += knownSizes[file] ?? 0;
        report(doneBytes, file);
        continue;
      }

      final candidates = useMirror ? candidateUrlsFor(url) : <String>[url];
      await _downloadWithFallback(
        file: file,
        candidates: candidates,
        destination: destination,
        attemptsPerUrl: attemptsPerUrl,
        pull: pull,
        onFileProgress: (received, _) => report(doneBytes + received, file),
      );

      doneBytes += await destination.length();
      report(doneBytes, file);
    }
  }

  static Future<void> _downloadWithFallback({
    required String file,
    required List<String> candidates,
    required File destination,
    required int attemptsPerUrl,
    required Future<void> Function(String url, String path, OcrModelProgress)
    pull,
    required OcrModelProgress onFileProgress,
  }) async {
    Object? lastError;
    StackTrace? lastStack;

    for (final candidateUrl in candidates) {
      for (var attempt = 1; attempt <= attemptsPerUrl; attempt++) {
        final pending = File(
          '${destination.path}.download_${const Uuid().v4()}',
        );
        try {
          await pull(candidateUrl, pending.path, onFileProgress);
          if (!await _looksValid(pending, file)) {
            throw StateError('下载的 $file 体积不对（可能是 HTML 错误页或 LFS 指针）');
          }
          await pending.rename(destination.path);
          return;
        } catch (e, s) {
          lastError = e;
          lastStack = s;
          if (attempt < attemptsPerUrl) {
            await Future<void>.delayed(Duration(milliseconds: 400 * attempt));
          }
        } finally {
          if (await pending.exists()) await pending.delete();
        }
      }
    }

    if (lastError != null) {
      Error.throwWithStackTrace(lastError, lastStack ?? StackTrace.current);
    }
  }

  static Future<bool> _looksValid(File f, String name) async {
    if (!await f.exists()) return false;
    return await f.length() >= OcrCtcModels.minBytesOf(name);
  }
}

/// 单文件的下载进度回调。
typedef OcrModelProgress = void Function(int received, int total);

Future<void> _windDownload(
  String url,
  String path,
  OcrModelProgress onReceiveProgress,
) => WindHttp(
  connectTimeout: const Duration(seconds: 20),
  receiveTimeout: const Duration(minutes: 10),
).download(
  url,
  path,
  timeout: const Duration(minutes: 10),
  onReceiveProgress: onReceiveProgress,
);

typedef OcrModelEnsureRunner = Future<void> Function({
  required OcrRecognizerProfile profile,
  required bool withInpaint,
  required bool force,
  void Function(int received, int total, String file)? onProgress,
});

/// 全局共享 OCR 权重下载控制器。
///
/// 顶栏翻译弹窗（Rossi 本地 / Rossi 在线 / Ptilo 外部画廊共用）、阅读器设置面板与
/// 完整 OCR 设置页共同订阅此实例：关闭弹窗后下载在后台继续，进度与失败状态实时同步，
/// 并自动去重并发下载触发。
class OcrModelDownloadController extends ChangeNotifier {
  OcrModelDownloadController._({OcrModelEnsureRunner? runner})
    : _runner = runner ?? _defaultRunner;

  factory OcrModelDownloadController.forTest({
    required OcrModelEnsureRunner runner,
  }) => OcrModelDownloadController._(runner: runner);

  static final OcrModelDownloadController instance =
      OcrModelDownloadController._();

  static Future<void> _defaultRunner({
    required OcrRecognizerProfile profile,
    required bool withInpaint,
    required bool force,
    void Function(int received, int total, String file)? onProgress,
  }) => OcrModelDownloader.ensure(
    profile: profile,
    withInpaint: withInpaint,
    force: force,
    onProgress: onProgress,
  );

  final OcrModelEnsureRunner _runner;

  Future<bool>? _activeTask;
  bool _isDownloading = false;
  double _progress = 0;
  int _receivedBytes = 0;
  int _totalBytes = 0;
  String _currentFile = '';
  String? _lastError;
  OcrRecognizerProfile? _activeProfile;
  bool _activeWithInpaint = false;
  DateTime _lastProgressNotify = DateTime.fromMillisecondsSinceEpoch(0);

  bool get isDownloading => _isDownloading;
  double get progress => _progress;
  int get progressPercent => (_progress * 100).round().clamp(0, 100);
  int get receivedBytes => _receivedBytes;
  int get totalBytes => _totalBytes;
  String get currentFile => _currentFile;
  String? get lastError => _lastError;
  OcrRecognizerProfile? get activeProfile => _activeProfile;
  bool get activeWithInpaint => _activeWithInpaint;

  void clearError() {
    if (_lastError == null) return;
    _lastError = null;
    notifyListeners();
  }

  /// 启动或复用正在进行的权重下载任务；返回是否下载成功。
  Future<bool> start({
    required OcrRecognizerProfile profile,
    required bool withInpaint,
    bool force = false,
    String? sourceLabel,
  }) {
    final existing = _activeTask;
    if (existing != null) return existing;

    final task = _run(
      profile: profile,
      withInpaint: withInpaint,
      force: force,
      sourceLabel: sourceLabel,
    );
    _activeTask = task;
    return task;
  }

  Future<bool> _run({
    required OcrRecognizerProfile profile,
    required bool withInpaint,
    required bool force,
    String? sourceLabel,
  }) async {
    _isDownloading = true;
    _progress = 0;
    _receivedBytes = 0;
    _totalBytes = 0;
    _currentFile = '';
    _lastError = null;
    _activeProfile = profile;
    _activeWithInpaint = withInpaint;
    _lastProgressNotify = DateTime.fromMillisecondsSinceEpoch(0);
    notifyListeners();

    final tag = sourceLabel == null ? '' : '[$sourceLabel] ';
    OcrLog.add(
      '${tag}开始下载 OCR 权重（profile=${profile.id}, withInpaint=$withInpaint）',
    );

    try {
      await _runner(
        profile: profile,
        withInpaint: withInpaint,
        force: force,
        onProgress: (received, total, file) {
          final nextProgress = total > 0
              ? (received / total).clamp(0.0, 1.0)
              : 0.0;
          final fileChanged = file != _currentFile;
          final percentChanged =
              (nextProgress * 100).round() != (_progress * 100).round();
          _receivedBytes = received;
          _totalBytes = total;
          _currentFile = file;
          _progress = nextProgress;

          final now = DateTime.now();
          if (fileChanged ||
              percentChanged ||
              now.difference(_lastProgressNotify).inMilliseconds >= 120) {
            _lastProgressNotify = now;
            notifyListeners();
          }
        },
      );
      _isDownloading = false;
      _progress = 1.0;
      _lastError = null;
      OcrLog.add('${tag}OCR 权重下载完成');
      notifyListeners();
      OcrSettings.notifyChanges();
      return true;
    } catch (e, s) {
      _isDownloading = false;
      _lastError = '$e';
      OcrLog.add('${tag}OCR 权重下载失败', error: e, stackTrace: s);
      notifyListeners();
      return false;
    } finally {
      _activeTask = null;
    }
  }
}
