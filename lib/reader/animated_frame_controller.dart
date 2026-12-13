import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:path/path.dart' as p;

/// 单个解码后的动图帧（含渲染图像与帧间隔）。
final class AnimatedFrameItem {
  const AnimatedFrameItem({
    required this.index,
    required this.image,
    required this.duration,
  });

  final int index;
  final ui.Image image;
  final Duration duration;

  int get durationMs => duration.inMilliseconds;
}

/// 动图完整元信息（供底栏缩略图、完整内容总览弹窗与侧栏图像信息卡共用）。
final class AnimatedImageMetadata {
  const AnimatedImageMetadata({
    required this.sourcePath,
    required this.fileName,
    required this.format,
    required this.isUgoira,
    required this.frameCount,
    required this.width,
    required this.height,
    required this.fileSizeBytes,
    required this.totalDurationMs,
    required this.frameDurationsMs,
  });

  final String sourcePath;
  final String fileName;
  final String format;
  final bool isUgoira;
  final int frameCount;
  final int width;
  final int height;
  final int fileSizeBytes;
  final int totalDurationMs;
  final List<int> frameDurationsMs;

  double get averageFps =>
      totalDurationMs > 0 ? (frameCount * 1000.0) / totalDurationMs : 0.0;

  String get typeLabel => isUgoira ? 'Pixiv Ugoira · $format' : '$format 动图';

  String get resolutionLabel =>
      (width > 0 && height > 0) ? '$width × $height' : '—';

  String get formattedDuration {
    if (totalDurationMs <= 0) return '—';
    final seconds = totalDurationMs / 1000.0;
    return '${seconds.toStringAsFixed(2)}s';
  }

  String get formattedFps {
    final fps = averageFps;
    if (fps <= 0) return '—';
    return '${fps.toStringAsFixed(1)} FPS';
  }

  String get formattedFileSize {
    if (fileSizeBytes <= 0) return '—';
    if (fileSizeBytes < 1024) return '$fileSizeBytes B';
    if (fileSizeBytes < 1024 * 1024) {
      return '${(fileSizeBytes / 1024).toStringAsFixed(1)} KB';
    }
    return '${(fileSizeBytes / (1024 * 1024)).toStringAsFixed(2)} MB';
  }

  String get frameCountSummary => '$frameCount 帧（$frameCount 张图片）';
}

/// 单个动图文件的逐帧播放与帧浏览会话。
///
/// 使用 Flutter/Skia 原生 [ui.instantiateImageCodec] 逐帧解码，与主画面、底栏帧缩略图、
/// 完整内容总览弹窗共享同一份 [ui.Image] 纹理，避免重复解码，并支持点击任意帧精准跳转、
/// 播放/暂停与单帧步进。
class AnimatedFrameSession extends ChangeNotifier {
  AnimatedFrameSession._({
    required this.sourcePath,
    required this.isUgoira,
  });

  final String sourcePath;
  final bool isUgoira;

  AnimatedImageMetadata? _metadata;
  final List<AnimatedFrameItem> _frames = <AnimatedFrameItem>[];
  bool _isReady = false;
  bool _isDisposed = false;
  bool _isPlaying = true;
  int _currentFrameIndex = 0;
  Timer? _playbackTimer;

  AnimatedImageMetadata? get metadata => _metadata;
  List<AnimatedFrameItem> get frames => List.unmodifiable(_frames);
  int get frameCount => _metadata?.frameCount ?? _frames.length;
  bool get isReady => _isReady;
  bool get isPlaying => _isPlaying;
  int get currentFrameIndex => _currentFrameIndex;

  AnimatedFrameItem? get currentFrame =>
      (_currentFrameIndex >= 0 && _currentFrameIndex < _frames.length)
      ? _frames[_currentFrameIndex]
      : null;

  ui.Image? get currentFrameImage => currentFrame?.image;

  static Future<AnimatedFrameSession?> decodeFromFile({
    required String filePath,
    bool isUgoira = false,
  }) async {
    final file = File(filePath);
    if (!await file.exists()) return null;
    final bytes = await file.readAsBytes();
    if (bytes.isEmpty) return null;

    final session = AnimatedFrameSession._(
      sourcePath: filePath,
      isUgoira: isUgoira || _inferUgoira(filePath),
    );
    final ok = await session._decodeBytes(bytes, file.lengthSync());
    if (!ok) {
      session.dispose();
      return null;
    }
    return session;
  }

  static bool _inferUgoira(String filePath) {
    final lower = p.basename(filePath).toLowerCase();
    return lower.startsWith('ugoira_') || lower.contains('ugoira');
  }

  static String _detectFormat(Uint8List bytes, String filePath) {
    if (bytes.length >= 6 &&
        bytes[0] == 0x47 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46) {
      return 'GIF';
    }
    if (bytes.length >= 12 &&
        bytes[0] == 0x52 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x46 &&
        bytes[8] == 0x57 &&
        bytes[9] == 0x45 &&
        bytes[10] == 0x42 &&
        bytes[11] == 0x50) {
      return 'WEBP';
    }
    if (bytes.length >= 8 &&
        bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47) {
      return 'APNG';
    }
    final ext = p.extension(filePath).replaceFirst('.', '').toUpperCase();
    return ext.isEmpty ? 'GIF' : ext;
  }

  Future<bool> _decodeBytes(Uint8List bytes, int fileSizeBytes) async {
    ui.Codec? codec;
    try {
      codec = await ui.instantiateImageCodec(bytes);
      final totalFrames = codec.frameCount;
      if (totalFrames <= 1) return false;

      final durationsMs = <int>[];
      var totalMs = 0;
      var width = 0;
      var height = 0;

      for (var i = 0; i < totalFrames; i++) {
        if (_isDisposed) return false;
        final frameInfo = await codec.getNextFrame();
        if (_isDisposed) {
          frameInfo.image.dispose();
          return false;
        }
        if (i == 0) {
          width = frameInfo.image.width;
          height = frameInfo.image.height;
        }
        final rawMs = frameInfo.duration.inMilliseconds;
        final safeMs = rawMs < 20 ? 50 : rawMs;
        durationsMs.add(safeMs);
        totalMs += safeMs;
        _frames.add(
          AnimatedFrameItem(
            index: i,
            image: frameInfo.image,
            duration: Duration(milliseconds: safeMs),
          ),
        );
      }

      if (_isDisposed || _frames.length <= 1) return false;

      _metadata = AnimatedImageMetadata(
        sourcePath: sourcePath,
        fileName: p.basename(sourcePath),
        format: _detectFormat(bytes, sourcePath),
        isUgoira: isUgoira,
        frameCount: _frames.length,
        width: width,
        height: height,
        fileSizeBytes: fileSizeBytes,
        totalDurationMs: totalMs,
        frameDurationsMs: List<int>.unmodifiable(durationsMs),
      );
      _isReady = true;
      _currentFrameIndex = 0;
      if (_isPlaying) {
        _scheduleNextTick();
      }
      return true;
    } catch (_) {
      return false;
    } finally {
      codec?.dispose();
    }
  }

  void _scheduleNextTick() {
    _playbackTimer?.cancel();
    if (_isDisposed || !_isPlaying || _frames.length <= 1) return;
    final delay = _frames[_currentFrameIndex].duration;
    _playbackTimer = Timer(delay, () {
      if (_isDisposed || !_isPlaying || _frames.isEmpty) return;
      _currentFrameIndex = (_currentFrameIndex + 1) % _frames.length;
      notifyListeners();
      _scheduleNextTick();
    });
  }

  /// 跳转到指定帧；默认暂停以便逐帧查看，传入 `pause: false` 可继续播放。
  void seekToFrame(int index, {bool pause = true}) {
    if (_isDisposed || _frames.isEmpty) return;
    final clamped = index.clamp(0, _frames.length - 1);
    final changed = clamped != _currentFrameIndex || (pause && _isPlaying);
    _currentFrameIndex = clamped;
    if (pause) {
      _isPlaying = false;
      _playbackTimer?.cancel();
    } else if (_isPlaying) {
      _scheduleNextTick();
    }
    if (changed) notifyListeners();
  }

  void stepFrame(int delta) {
    if (_isDisposed || _frames.isEmpty) return;
    final next = (_currentFrameIndex + delta) % _frames.length;
    seekToFrame(next < 0 ? next + _frames.length : next, pause: true);
  }

  void play() {
    if (_isDisposed || _isPlaying || _frames.length <= 1) return;
    _isPlaying = true;
    notifyListeners();
    _scheduleNextTick();
  }

  void pause() {
    if (_isDisposed || !_isPlaying) return;
    _isPlaying = false;
    _playbackTimer?.cancel();
    notifyListeners();
  }

  void togglePlayPause() {
    if (_isPlaying) {
      pause();
    } else {
      play();
    }
  }

  @override
  void dispose() {
    if (_isDisposed) return;
    _isDisposed = true;
    _playbackTimer?.cancel();
    _playbackTimer = null;
    final imagesToDispose = [for (final f in _frames) f.image];
    _frames.clear();
    // 延后一帧释放 ui.Image，避免正在退场的 RawImage 在当前帧绘制已 dispose 纹理。
    if (imagesToDispose.isNotEmpty) {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        for (final image in imagesToDispose) {
          image.dispose();
        }
      });
    }
    super.dispose();
  }
}

/// 全局阅读器动图帧中枢：将当前正在阅读的动图会话同步给底栏缩略图、完整内容总览与信息卡。
class ReaderAnimatedFrameController extends ChangeNotifier {
  ReaderAnimatedFrameController._();

  static final ReaderAnimatedFrameController instance =
      ReaderAnimatedFrameController._();

  Object? _owner;
  String? _requestedPath;
  int _generation = 0;
  AnimatedFrameSession? _activeSession;

  AnimatedFrameSession? get activeSession => _activeSession;

  bool get hasActiveAnimatedImage =>
      _activeSession != null && _activeSession!.frameCount > 1;

  bool _notifyScheduled = false;

  void _notifySafely() {
    if (SchedulerBinding.instance.schedulerPhase !=
        SchedulerPhase.persistentCallbacks) {
      notifyListeners();
      return;
    }
    if (_notifyScheduled) return;
    _notifyScheduled = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _notifyScheduled = false;
      notifyListeners();
    });
  }

  Future<void> attachFile({
    required Object owner,
    required String filePath,
    bool isUgoira = false,
  }) async {
    if (_owner == owner &&
        _requestedPath == filePath &&
        _activeSession?.sourcePath == filePath) {
      return;
    }
    _owner = owner;
    _requestedPath = filePath;
    final gen = ++_generation;

    final session = await AnimatedFrameSession.decodeFromFile(
      filePath: filePath,
      isUgoira: isUgoira,
    );
    if (gen != _generation || _owner != owner || _requestedPath != filePath) {
      session?.dispose();
      return;
    }

    final previous = _activeSession;
    _activeSession = session;
    _notifySafely();
    previous?.dispose();
  }

  void detach(Object owner) {
    if (_owner != owner) return;
    _owner = null;
    _requestedPath = null;
    _generation++;
    final previous = _activeSession;
    _activeSession = null;
    if (previous != null) {
      _notifySafely();
      previous.dispose();
    }
  }

  @visibleForTesting
  void resetForTest() {
    _owner = null;
    _requestedPath = null;
    _generation++;
    final previous = _activeSession;
    _activeSession = null;
    previous?.dispose();
    notifyListeners();
  }
}
