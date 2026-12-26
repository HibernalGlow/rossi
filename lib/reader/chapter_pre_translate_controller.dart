import 'dart:async';
import 'dart:collection';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:zephyr/reader/local_page_source.dart';
import 'package:zephyr/reader/page_display_source.dart';
import 'package:zephyr/reader/page_source.dart';
import 'package:zephyr/reader/translated_page_controller.dart';
import 'package:zephyr/service/ocr/ocr_log.dart';
import 'package:zephyr/service/ocr/ocr_models.dart';
import 'package:zephyr/service/ocr/ocr_recognizer_profile.dart';
import 'package:zephyr/service/ocr/ocr_settings.dart';
import 'package:zephyr/service/ocr/ocr_translator.dart';
import 'package:zephyr/service/ocr/translated_page_builder.dart';
import 'package:zephyr/service/ocr/translated_page_display_mode.dart';

/// 整章预翻译队列中单页的状态。
enum ChapterPagePreTranslateStatus { pending, running, done, noText, failed }

/// 整章预翻译队列的整体运行状态。
enum ChapterPreTranslateRunState { idle, running, paused, completed }

/// 整章预翻译队列控制器（本地漫画、Rossi 在线漫画与 Ptilo 外部画廊共用单一真源）。
///
/// 能力：
/// - 整章预翻译（从当前页向后优先，再回绕补齐前半章）；
/// - 分阶段预处理目标（仅 OCR / OCR + 擦字 / 完整翻译）；
/// - 随时暂停、续跑、仅重试失败页、停止重置；
/// - 严格单通道串行（concurrency = 1），避免低内存设备并发推理卡顿；
/// - 前台交互翻译（[TranslatedPageController.phase] == building）期间自动让路。
class ChapterPreTranslateController extends ChangeNotifier {
  ChapterPreTranslateController({
    TranslatedPageBuilder? builder,
    Future<OcrTranslationConfig?> Function()? loadConfig,
    Future<bool> Function()? loadSkipInpaint,
    Future<List<String>> Function({bool skipInpaint})? missingWeights,
    bool Function()? isSupported,
    bool Function()? isForegroundBusy,
  }) : _builder = builder ?? TranslatedPageBuilder(),
       _loadConfig = loadConfig ?? OcrSettings.loadConfig,
       _loadSkipInpaint = loadSkipInpaint ?? OcrSettings.loadSkipInpaint,
       _missingWeights = missingWeights ?? _defaultMissingWeights,
       _isSupported = isSupported ?? (() => ocrSupportedHere),
       _isForegroundBusy =
           isForegroundBusy ??
           (() =>
               TranslatedPageController.instance.phase ==
               TranslatedPagePhase.building);

  static final ChapterPreTranslateController instance =
      ChapterPreTranslateController();

  @visibleForTesting
  factory ChapterPreTranslateController.forTest({
    required TranslatedPageBuilder builder,
    required Future<OcrTranslationConfig?> Function() loadConfig,
    Future<bool> Function()? loadSkipInpaint,
    Future<List<String>> Function({bool skipInpaint})? missingWeights,
    bool Function()? isSupported,
    bool Function()? isForegroundBusy,
  }) => ChapterPreTranslateController(
    builder: builder,
    loadConfig: loadConfig,
    loadSkipInpaint: loadSkipInpaint ?? () async => false,
    missingWeights: missingWeights ?? ({bool skipInpaint = false}) async => [],
    isSupported: isSupported ?? () => true,
    isForegroundBusy: isForegroundBusy ?? () => false,
  );

  final TranslatedPageBuilder _builder;
  final Future<OcrTranslationConfig?> Function() _loadConfig;
  final Future<bool> Function() _loadSkipInpaint;
  final Future<List<String>> Function({bool skipInpaint}) _missingWeights;
  final bool Function() _isSupported;
  final bool Function() _isForegroundBusy;

  ChapterPreTranslateRunState _runState = ChapterPreTranslateRunState.idle;
  TranslationPreprocessStage _targetStage =
      TranslationPreprocessStage.translate;

  PageSource? _source;
  String? _scopeKey;
  int _totalPages = 0;
  int? _activePage;
  TranslatedPageStage? _activeStage;
  String _lastError = '';
  FutureOr<void> Function(int pageIndex)? _onPageTranslated;

  final Queue<int> _queue = Queue<int>();
  final Map<int, ChapterPagePreTranslateStatus> _statuses =
      <int, ChapterPagePreTranslateStatus>{};
  final Map<int, String> _errors = <int, String>{};
  final Map<int, String> _inputScratch = <int, String>{};
  final List<int> _recentPageMs = <int>[];
  Directory? _scratchDir;

  int _generation = 0;
  int _runToken = 0;
  bool _loopRunning = false;

  ChapterPreTranslateRunState get runState => _runState;
  TranslationPreprocessStage get targetStage => _targetStage;
  int get totalPages => _totalPages;
  int? get activePage => _activePage;
  TranslatedPageStage? get activeStage => _activeStage;
  String get lastError => _lastError;
  String? get scopeKey => _scopeKey;

  bool get isIdle => _runState == ChapterPreTranslateRunState.idle;
  bool get isRunning => _runState == ChapterPreTranslateRunState.running;
  bool get isPaused => _runState == ChapterPreTranslateRunState.paused;
  bool get isCompleted => _runState == ChapterPreTranslateRunState.completed;

  Map<int, ChapterPagePreTranslateStatus> get statuses =>
      UnmodifiableMapView(_statuses);
  Map<int, String> get errors => UnmodifiableMapView(_errors);

  int get doneCount => _statuses.values
      .where(
        (s) =>
            s == ChapterPagePreTranslateStatus.done ||
            s == ChapterPagePreTranslateStatus.noText,
      )
      .length;

  int get failedCount => _statuses.values
      .where((s) => s == ChapterPagePreTranslateStatus.failed)
      .length;

  int get pendingCount => _queue.length;

  List<int> get failedPages => [
    for (final entry in _statuses.entries)
      if (entry.value == ChapterPagePreTranslateStatus.failed) entry.key,
  ]..sort();

  bool get hasFailed => failedCount > 0;

  double get progress => _totalPages <= 0
      ? 0
      : ((doneCount + failedCount) / _totalPages).clamp(0.0, 1.0);

  int get progressPercent => (progress * 100).round();

  /// 当前执行阶段的紧凑中文标签（用于顶栏芯片与屏上悬浮进度胶囊）。
  String get compactStageLabel {
    final stage = _activeStage;
    if (stage == null) return _targetStage.shortLabel();
    return switch (stage) {
      TranslatedPageStage.cacheHit => '命中缓存',
      TranslatedPageStage.analyzing => switch (_targetStage) {
        TranslationPreprocessStage.ocr => 'OCR',
        TranslationPreprocessStage.inpaint => 'OCR/擦字',
        TranslationPreprocessStage.translate => 'OCR/擦字',
      },
      TranslatedPageStage.translating => '翻译',
      TranslatedPageStage.typesetting => '排版',
    };
  }

  /// 基于近期单页耗时估算的剩余时间；至少完成 1 页非缓存页后才给出估算。
  Duration? get estimatedRemaining {
    if (!isRunning || _recentPageMs.isEmpty) return null;
    final remaining = _queue.length + (_activePage != null ? 1 : 0);
    if (remaining <= 0) return Duration.zero;
    var sum = 0;
    for (final ms in _recentPageMs) {
      sum += ms;
    }
    final avgMs = (sum / _recentPageMs.length).round();
    return Duration(milliseconds: avgMs * remaining);
  }

  String? formatEstimatedRemaining() {
    final eta = estimatedRemaining;
    if (eta == null) return null;
    final totalSec = eta.inSeconds;
    if (totalSec <= 0) return '< 1s';
    if (totalSec < 60) return '${totalSec}s';
    final min = totalSec ~/ 60;
    final sec = totalSec % 60;
    return sec == 0 ? '${min}m' : '${min}m${sec}s';
  }

  /// 切换分阶段预处理目标（仅 OCR / OCR+擦字 / 完整翻译）。
  void setTargetStage(TranslationPreprocessStage stage) {
    if (_targetStage == stage) return;
    _targetStage = stage;
    notifyListeners();
  }

  /// 启动整章预翻译队列。
  ///
  /// 优先从 [startIndex] 向后顺序处理（`startIndex .. totalPages - 1`），
  /// 再回绕处理 `0 .. startIndex - 1`，确保读者紧接着要翻到的页面最先就绪。
  Future<void> start({
    required PageSource source,
    required int totalPages,
    int startIndex = 0,
    TranslationPreprocessStage? targetStage,
    String? scopeKey,
    FutureOr<void> Function(int pageIndex)? onPageTranslated,
  }) async {
    if (totalPages <= 0) {
      _lastError = '当前章节没有可预处理的页面';
      notifyListeners();
      return;
    }
    if (targetStage != null) {
      _targetStage = targetStage;
    }
    _generation++;
    _runToken++;
    _source = source;
    _scopeKey = scopeKey ?? _resolveScopeKey(source);
    _totalPages = totalPages;
    _activePage = null;
    _activeStage = null;
    _lastError = '';
    _onPageTranslated = onPageTranslated;
    _queue.clear();
    _statuses.clear();
    _errors.clear();
    _recentPageMs.clear();

    final safeStart = startIndex.clamp(0, totalPages - 1);
    for (var i = safeStart; i < totalPages; i++) {
      _queue.add(i);
      _statuses[i] = ChapterPagePreTranslateStatus.pending;
    }
    for (var i = 0; i < safeStart; i++) {
      _queue.add(i);
      _statuses[i] = ChapterPagePreTranslateStatus.pending;
    }

    _runState = ChapterPreTranslateRunState.running;
    notifyListeners();
    OcrLog.add(
      '整章预翻译启动：共 $totalPages 页，起始 P${safeStart + 1}，阶段=${_targetStage.shortLabel()}',
    );
    await _kickLoop();
  }

  /// 暂停当前队列：中止正在执行的页并放回队列头部，保留全部待处理与失败页以便续跑。
  void pause() {
    if (_runState != ChapterPreTranslateRunState.running) return;
    _runToken++;
    final current = _activePage;
    if (current != null &&
        _statuses[current] == ChapterPagePreTranslateStatus.running) {
      _statuses[current] = ChapterPagePreTranslateStatus.pending;
      if (!_queue.contains(current)) {
        _queue.addFirst(current);
      }
    }
    _activePage = null;
    _activeStage = null;
    _runState = ChapterPreTranslateRunState.paused;
    OcrLog.add('整章预翻译已暂停（已完成 $doneCount/$_totalPages，失败 $failedCount）');
    notifyListeners();
  }

  /// 从暂停点继续执行剩余队列。
  Future<void> resume() async {
    if (_runState != ChapterPreTranslateRunState.paused) return;
    if (_source == null) return;
    if (_queue.isEmpty) {
      _runState = ChapterPreTranslateRunState.completed;
      notifyListeners();
      return;
    }
    _runToken++;
    _lastError = '';
    _runState = ChapterPreTranslateRunState.running;
    OcrLog.add('整章预翻译续跑（剩余 ${_queue.length} 页）');
    notifyListeners();
    await _kickLoop();
  }

  /// 仅将失败页重新入队并立即续跑。
  Future<void> retryFailed() async {
    if (_source == null) return;
    final failed = failedPages;
    if (failed.isEmpty) return;
    _runToken++;
    _lastError = '';
    for (final pageIndex in failed) {
      _errors.remove(pageIndex);
      _statuses[pageIndex] = ChapterPagePreTranslateStatus.pending;
      if (!_queue.contains(pageIndex)) {
        _queue.add(pageIndex);
      }
    }
    _runState = ChapterPreTranslateRunState.running;
    OcrLog.add('整章预翻译重试失败页：${failed.length} 页');
    notifyListeners();
    await _kickLoop();
  }

  /// 停止并清空整个队列。
  void cancel() {
    if (_runState == ChapterPreTranslateRunState.idle && _statuses.isEmpty) {
      return;
    }
    reset();
  }

  /// 换书 / 换章时重置全部状态并清理临时输入文件。
  void reset() {
    _generation++;
    _runToken++;
    _source = null;
    _scopeKey = null;
    _totalPages = 0;
    _activePage = null;
    _activeStage = null;
    _lastError = '';
    _onPageTranslated = null;
    _queue.clear();
    _statuses.clear();
    _errors.clear();
    _recentPageMs.clear();
    _inputScratch.clear();
    try {
      _scratchDir?.deleteSync(recursive: true);
    } catch (_) {}
    _scratchDir = null;
    _runState = ChapterPreTranslateRunState.idle;
    notifyListeners();
  }

  Future<void> _kickLoop() async {
    if (_loopRunning) return;
    _loopRunning = true;
    try {
      await _drainLoop();
    } finally {
      _loopRunning = false;
    }
  }

  Future<void> _drainLoop() async {
    final generation = _generation;
    final token = _runToken;
    final source = _source;
    if (source == null) return;

    if (!_isSupported()) {
      _failQueue('当前平台不支持漫画 OCR 预翻译');
      return;
    }

    final config = await _loadConfig();
    if (_shouldStop(generation, token)) return;
    if (config == null && _targetStage == TranslationPreprocessStage.translate) {
      _failQueue('尚未配置翻译引擎，请先前往翻译设置');
      return;
    }

    final skipInpaint = await _loadSkipInpaint();
    if (_shouldStop(generation, token)) return;
    final needInpaintWeights =
        !skipInpaint && _targetStage != TranslationPreprocessStage.ocr;
    final missing = await _missingWeights(skipInpaint: !needInpaintWeights);
    if (_shouldStop(generation, token)) return;
    if (missing.isNotEmpty) {
      _failQueue('OCR 权重未下载完整：缺 ${missing.join('、')}');
      return;
    }

    final effectiveConfig =
        (config ??
                const OcrTranslationConfig(
                  baseUrl: '',
                  apiKey: '',
                  model: '',
                  targetLanguage: OcrSettings.defaultTargetLanguage,
                ))
            .copyWith(cacheScope: _resolveScopeKey(source));
    final choice = source is LocalPageSource
        ? TranslatedPageDisplayChoice.baked
        : await TranslatedPageDisplayMode.load();
    final renderMaxSide = source is LocalPageSource
        ? await OcrSettings.loadLocalTranslationMaxSide()
        : null;
    final cleanBaseForBaked =
        source is LocalPageSource &&
        await OcrSettings.loadCleanBaseTranslationSr();

    while (_queue.isNotEmpty) {
      if (_shouldStop(generation, token)) return;
      // 前台用户正在手动翻页翻译时先让路，避免并发推理争抢 CPU/内存。
      while (_isForegroundBusy()) {
        if (_shouldStop(generation, token)) return;
        await Future<void>.delayed(const Duration(milliseconds: 250));
      }
      if (_shouldStop(generation, token)) return;

      final pageIndex = _queue.removeFirst();
      _activePage = pageIndex;
      _activeStage = TranslatedPageStage.analyzing;
      _statuses[pageIndex] = ChapterPagePreTranslateStatus.running;
      _errors.remove(pageIndex);
      notifyListeners();

      try {
        final inputPath = await _inputPathFor(source, pageIndex);
        if (_shouldStop(generation, token)) {
          _requeueInterrupted(pageIndex);
          return;
        }
        final outcome = await _builder.preprocessStage(
          imagePath: inputPath,
          pageIndex: pageIndex,
          config: effectiveConfig,
          targetStage: _targetStage,
          onStage: (stage) {
            if (_shouldStop(generation, token)) return;
            _activeStage = stage;
            notifyListeners();
          },
          shouldCancel: () => _shouldStop(generation, token),
          force: false,
          retainErasedBase: choice == TranslatedPageDisplayChoice.overlay,
          renderMaxSide: renderMaxSide,
          cleanBaseForBaked: cleanBaseForBaked,
          skipInpaint: skipInpaint,
        );
        if (_shouldStop(generation, token)) {
          _requeueInterrupted(pageIndex);
          return;
        }
        if (!outcome.fromCache && outcome.elapsed.inMilliseconds > 0) {
          _recentPageMs.add(outcome.elapsed.inMilliseconds);
          if (_recentPageMs.length > 8) {
            _recentPageMs.removeAt(0);
          }
        }
        _statuses[pageIndex] = outcome.hasText
            ? ChapterPagePreTranslateStatus.done
            : ChapterPagePreTranslateStatus.noText;
        _activePage = null;
        _activeStage = null;
        notifyListeners();
        final onTranslated = _onPageTranslated;
        if (_targetStage == TranslationPreprocessStage.translate &&
            outcome.hasText &&
            onTranslated != null) {
          unawaited(
            Future<void>.sync(() => onTranslated(pageIndex)).catchError(
              (Object e) => OcrLog.add(
                '${OcrLog.page(pageIndex)} 预翻译完成后激活显示失败：$e',
              ),
            ),
          );
        }
      } on TranslatedPageCancelled {
        _requeueInterrupted(pageIndex);
        return;
      } catch (e) {
        if (_shouldStop(generation, token)) {
          _requeueInterrupted(pageIndex);
          return;
        }
        final message = e is OcrTranslationException ? e.message : '$e';
        _statuses[pageIndex] = ChapterPagePreTranslateStatus.failed;
        _errors[pageIndex] = message;
        _lastError = message;
        _activePage = null;
        _activeStage = null;
        OcrLog.add('${OcrLog.page(pageIndex)} 整章预翻译失败：$message');
        notifyListeners();
      }
    }

    if (!_shouldStop(generation, token)) {
      _activePage = null;
      _activeStage = null;
      _runState = ChapterPreTranslateRunState.completed;
      OcrLog.add(
        '整章预翻译完成：成功 $doneCount/$_totalPages，失败 $failedCount（阶段=${_targetStage.shortLabel()}）',
      );
      notifyListeners();
    }
  }

  void _requeueInterrupted(int pageIndex) {
    if (_runState == ChapterPreTranslateRunState.paused &&
        _statuses[pageIndex] == ChapterPagePreTranslateStatus.running) {
      _statuses[pageIndex] = ChapterPagePreTranslateStatus.pending;
      if (!_queue.contains(pageIndex)) {
        _queue.addFirst(pageIndex);
      }
      _activePage = null;
      _activeStage = null;
      notifyListeners();
    }
  }

  void _failQueue(String message) {
    _lastError = message;
    _activePage = null;
    _activeStage = null;
    _runState = ChapterPreTranslateRunState.paused;
    OcrLog.add('整章预翻译中止：$message');
    notifyListeners();
  }

  bool _shouldStop(int generation, int token) =>
      generation != _generation ||
      token != _runToken ||
      _runState != ChapterPreTranslateRunState.running;

  String? _resolveScopeKey(PageSource source) => switch (source) {
    final TranslationScopeBearing bearing => bearing.translationCacheScope,
    _ => source.path.isNotEmpty ? source.path : null,
  };

  Future<String> _inputPathFor(PageSource source, int index) async {
    final direct = await source.getPageFilePath(index);
    if (direct != null && direct.isNotEmpty) return direct;
    final cached = _inputScratch[index];
    if (cached != null && await File(cached).exists()) return cached;
    final bytes = await source.getPageBytes(index);
    if (bytes == null) {
      throw StateError('无法获取第 ${index + 1} 页原图');
    }
    final dir = _scratchDir ??= await Directory.systemTemp.createTemp(
      'rossi_chapter_pretrans_',
    );
    final file = File('${dir.path}/page_$index.img');
    await file.writeAsBytes(bytes, flush: true);
    _inputScratch[index] = file.path;
    return file.path;
  }

  static Future<List<String>> _defaultMissingWeights({
    bool skipInpaint = false,
  }) async {
    final profile = await OcrSettings.loadRecognizerProfile();
    final (_, missing) = await OcrCtcModels.status(profile);
    return skipInpaint
        ? missing
              .where((f) => f != OcrModels.inpaintFile)
              .toList(growable: false)
        : missing;
  }
}
