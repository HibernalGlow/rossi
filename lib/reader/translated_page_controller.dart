import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:zephyr/reader/chapter_pre_translate_controller.dart';
import 'package:zephyr/reader/gpu_present_controller.dart';
import 'package:zephyr/reader/local_page_source.dart';
import 'package:zephyr/reader/page_display_source.dart';
import 'package:zephyr/reader/page_source.dart';
import 'package:zephyr/reader/translated_page_overlay.dart';
import 'package:zephyr/reader/translated_hd_page.dart';
import 'package:zephyr/service/ocr/ocr_log.dart';
import 'package:zephyr/service/ocr/ocr_models.dart';
import 'package:zephyr/service/ocr/ocr_recognizer_profile.dart';
import 'package:zephyr/service/ocr/ocr_service.dart';
import 'package:zephyr/service/ocr/ocr_settings.dart';
import 'package:zephyr/service/ocr/ocr_translator.dart';
import 'package:zephyr/service/ocr/translated_page_cache.dart';
import 'package:zephyr/service/ocr/translated_page_display_mode.dart';
import 'package:zephyr/service/ocr/translated_page_layer.dart';
import 'package:zephyr/service/ocr/translated_page_builder.dart';

enum TranslatedPagePhase {
  /// 这一页显示的是原图。
  off,

  /// 正在跑「检测 → 识别 → 擦字 → 翻译 → 回填」，整页要十几秒。
  building,

  /// 成品页已经注入呈现器，并且**核对过**画面真的来自它。
  showing,

  /// 失败。原因在 [TranslatedPageController.lastError]，界面直接显示，不静默回退。
  failed,
}

/// 呈现器那一侧需要的三件事。抽成接口只为了能在没有 GPU 的测试里跑状态机。
abstract interface class TranslatedPagePresenter {
  Future<bool> setEnhancedImage(int index, String imagePath);

  Future<bool> reshowAfterInjection(int index);

  /// `null` = 呈现器答不上来（不是「没换上」，是「不知道」）。
  Future<bool?> presenterUsesEnhanced(int index);

  /// 呈现器是否正处于「原图对比」旁路。
  ///
  /// 必须单独问这一件事：旁路按设计整条屏蔽增强图轨（`enhance.rs` 的
  /// `prefers_enhanced` = `!bypass && 有增强图`），所以它开着的时候
  /// [presenterUsesEnhanced] **一定**回 `false`。那一句描述的是旁路，
  /// 不是「注入没生效」——把它当成失败证据，就会在每一页都谎报译文失败。
  bool get bypassesEnhancedTrack;

  /// 被译文占用的页号；超分调度读它给译文让路（增强图轨一页只有一份）。
  /// 被译文占用的页 → 成品页路径。超分调度读它给译文让路，并在翻回来时用它
  /// 把同一张成品页重新注回去（增强图轨会被呈现器按保留集淘汰）。
  Map<int, String> get translationOwnedPages;

  static TranslatedPagePresenter of(GpuPresentController controller) =>
      _GpuPresenter(controller);
}

class _GpuPresenter implements TranslatedPagePresenter {
  _GpuPresenter(this._c);
  final GpuPresentController _c;

  @override
  Future<bool> setEnhancedImage(int index, String imagePath) =>
      _c.setEnhancedImage(index, imagePath);

  @override
  Future<bool> reshowAfterInjection(int index) =>
      _c.reshowAfterInjection(index);

  @override
  Future<bool?> presenterUsesEnhanced(int index) =>
      _c.presenterUsesEnhanced(index);

  @override
  bool get bypassesEnhancedTrack => _c.isOriginalPreview;

  @override
  Map<int, String> get translationOwnedPages => _c.translationOwnedPages;
}

/// 当前这一页要不要显示成「成品页」（译文回填后的那张）。
///
/// # 为什么走呈现器的增强图轨
/// 阅读器的页面在桌面端由 native 上屏，Flutter 侧再画一层 `Image.file`
/// 会绕开旋转、双页、页宽适配那一整套变换（画出来的是「另一张没转的图」）。
/// 增强图轨本来就是「第 N 页换成另一个文件显示」的入口，AI 超分走的就是它。
///
/// # 与超分共用一条轨的代价
/// 增强图轨一页只有一份，所以**译文与超分互斥**：这一页被译文占用时，
/// 超分调度会跳过它（见 `gpu_present_enhance_part.dart` 的闸）。
/// 关掉译文时把**原图**当增强图注回去 —— 呈现器没有「清除增强图」这个入口，
/// 而用户要的就是回到原图，注一张原图效果等价。
class TranslatedPageController extends ChangeNotifier {
  TranslatedPageController({TranslatedPageBuilder? builder})
    : _builder = builder ?? TranslatedPageBuilder();

  static TranslatedPageController instance = TranslatedPageController();

  /// 换一台**带假构建器**的控制器给测试，并返回之前那台（调用方负责换回去）。
  ///
  /// 为什么需要它：`LocalReadSession` 那两行装配（`setSource` / `dispose` 里的
  /// `TranslatedPageController.instance.reset()`）走的就是这个单例，而单例默认的构建器
  /// 要原生库与 660 MB 权重 —— 不换掉它，「退出阅读真的取消了在飞推理」这句话在桌面测试里
  /// 根本没法被执行，只能写成「靠真机验」。
  @visibleForTesting
  static TranslatedPageController useForTest(
    TranslatedPageController controller,
  ) {
    final previous = instance;
    instance = controller;
    return previous;
  }

  final TranslatedPageBuilder _builder;

  TranslatedPagePhase _phase = TranslatedPagePhase.off;
  int _index = -1;
  String _lastError = '';
  String _notice = '';
  TranslatedPagePresenter? _presenter;

  /// 「第几本书」的计数。换书 / 换章时 +1，用来让**在飞的构建**认出自己已经过期：
  /// 一页要十几秒，这期间用户完全可能翻到另一本书 —— 不认出的话，
  /// 旧书第 5 页的成品页会被注到新书第 5 页上（同一序号，完全不同的内容）。
  int _generation = 0;

  /// 预翻译代际号：翻页、主动点击翻译或换书时递增，立即取消过期的后台预翻译任务。
  int _prefetchEpoch = 0;
  bool _prefetchRunning = false;
  final List<int> _prefetchPending = <int>[];
  final Map<int, String> _inputScratch = <int, String>{};

  /// 哪些页此刻显示的是**叠层**，以及它们的产物在缓存里的档名。
  ///
  /// 为什么不复用 `translationOwnedPages`：那张表的含义是「这一页的像素被成品页占了」，
  /// 超分读它来让路。叠层**不占轨** —— 它要的就是底图照常（超分产物最好），
  /// 把两件事记进同一张表，等于每次叠层都把超分白白关掉。
  /// 为什么记在这里而不是让 widget 自己去算档名：档名是**配置**的函数
  /// （`TranslatedPageCache.describe`），显示侧自己算就是第二个真源 ——
  /// 切了引擎或改了术语表时两边算出的名字不一致，画面会安静地退回原图。
  final Map<int, String> _overlayLabels = <int, String>{};
  final Set<int> _fallbackBackdropPages = <int>{};

  /// 这一页是否是「跳过 LaMa 擦字」的轻量覆盖层（需垫轻柔浅底盖住原文）。
  bool usesFallbackBackdrop(int index) =>
      _fallbackBackdropPages.contains(index);

  /// 这一页有没有可画的叠层（有 = 显示侧该画覆盖层）。
  bool isOverlayActive(int index) => _overlayLabels.containsKey(index);

  /// 这一页叠层产物所在的指纹档名；没登记过就是 null（不画）。
  String? overlayLabelFor(int index) => _overlayLabels[index];

  /// 读取这一页的图层 JSON（供 `BilingualDialoguePanel` 双语台词栏直接消费）。
  Future<TranslatedPageLayer?> loadLayerFor(int index) async {
    final label = _overlayLabels[index];
    if (label == null) return null;
    final file = await TranslatedPageCache.layerFile(
      label: label,
      pageIndex: index,
    );
    if (!await file.exists()) return null;
    return TranslatedPageLayer.tryDecode(await file.readAsString());
  }

  Directory? _scratch;

  TranslatedPagePhase get phase => _phase;
  int get index => _index;
  String get lastError => _lastError;
  String get notice => _notice;

  /// 这一页是否归译文管（只给界面用；超分那边直接读呈现器自己那份集合）。
  bool isOwned(int index) =>
      _presenter?.translationOwnedPages.containsKey(index) ?? false;

  /// 「对比原图」旁路现在开着吗。叠层那一层要跟着让位。
  ///
  /// 为什么单独问一句：旁路屏蔽的是**增强图轨**，烘焙档自然被挡住；而叠层是 Flutter 侧
  /// 的一层，不占轨、也就不受那道屏蔽 —— 不显式判它，用户按「对比原图」看到的会是
  /// 「原图 + 中文」，而不是他要的那张原图。
  bool get bypassesOriginalPreview =>
      _presenter?.bypassesEnhancedTrack ?? false;

  /// 换书 / 换章：清掉所有归属与临时输入，避免拿旧页的产物往新页上贴。
  void reset() {
    _generation++;
    cancelPrefetch();
    ChapterPreTranslateController.instance.reset();
    final presenter = _presenter;
    if (presenter is _GpuPresenter) {
      presenter._c.clearTranslationOwnership();
    } else {
      presenter?.translationOwnedPages.clear();
    }
    _overlayLabels.clear();
    _fallbackBackdropPages.clear();
    // 图层 JSON 那份 widget 层的缓存也跟着丢掉：键里带了档名（含书与章），
    // 所以不会画错页，但换书不清就是只涨不降 —— 一份图层是几百 KB 的解析。
    TranslatedPageOverlay.clearCache();
    try {
      _scratch?.deleteSync(recursive: true);
    } catch (_) {
      // 临时目录删不掉不影响阅读，别在这里抛。
    }
    _scratch = null;
    _inputScratch.clear();
    // 别攥着已经 dispose 掉的呈现器：归属表存在它身上，留着只是拖着一个死对象。
    _presenter = null;
    _phase = TranslatedPagePhase.off;
    _index = -1;
    _lastError = '';
    _notice = '';
    notifyListeners();
  }

  /// 翻转某一页。返回是否成功（失败时 [lastError] 有话说）。
  Future<bool> toggle({
    required PageSource source,
    required TranslatedPagePresenter presenter,
    required int index,
  }) async {
    // 当前页交互操作绝对优先：立刻取消后台预翻译，不让后台与前台争抢内存与 CPU。
    cancelPrefetch();
    _presenter = presenter;
    if (presenter.translationOwnedPages.containsKey(index) ||
        _overlayLabels.containsKey(index)) {
      return _turnOff(index, source, presenter, _generation);
    }
    return _turnOn(index, source, presenter);
  }

  /// 若该页尚未显示译文，则打开（优先命中已预翻译缓存）；已显示或构建中则不重复触发。
  Future<bool> ensureShown({
    required PageSource source,
    required TranslatedPagePresenter presenter,
    required int index,
  }) async {
    _presenter = presenter;
    if (presenter.translationOwnedPages.containsKey(index) ||
        _overlayLabels.containsKey(index)) {
      return true;
    }
    if (_phase == TranslatedPagePhase.building) return false;
    return _turnOn(index, source, presenter);
  }

  /// 取消当前所有排队或运行中的后台预翻译任务。
  void cancelPrefetch() {
    _prefetchEpoch++;
    _prefetchPending.clear();
  }

  /// 单通道同步预翻译：严格串行（concurrency=1）预热 `currentIndex + 1 .. currentIndex + lookahead`。
  ///
  /// 设计约束（16 GB Mac 低内存防卡死）：
  /// - 仅在当前页非 `building` 状态时逐页串行执行，不并发起第二条推理；
  /// - 产物直接写入 `TranslatedPageCache`，翻到该页时秒级命中缓存，不提前抢占当前页增强图轨；
  /// - 一旦用户翻页或换书，`_prefetchEpoch` / `_generation` 递增并立刻中止剩余预翻译。
  Future<void> schedulePrefetch({
    required PageSource source,
    required int currentIndex,
    int lookahead = 2,
  }) async {
    if (lookahead <= 0 || source.pageCount <= 1) return;
    final targets = <int>[];
    for (var offset = 1; offset <= lookahead; offset++) {
      final target = currentIndex + offset;
      if (target >= 0 && target < source.pageCount) {
        targets.add(target);
      }
    }
    if (targets.isEmpty) return;

    final epoch = ++_prefetchEpoch;
    final generation = _generation;
    _prefetchPending
      ..clear()
      ..addAll(targets);
    if (_prefetchRunning) return;
    _prefetchRunning = true;
    try {
      final config = await OcrSettings.loadConfig();
      if (config == null || !ocrSupportedHere) return;
      final skipInpaint = await OcrSettings.loadSkipInpaint();
      final missing = await _missingWeights(skipInpaint: skipInpaint);
      if (missing.isNotEmpty) return;
      final choice = source is LocalPageSource
          ? TranslatedPageDisplayChoice.baked
          : await TranslatedPageDisplayMode.load();
      final renderMaxSide = source is LocalPageSource
          ? await OcrSettings.loadLocalTranslationMaxSide()
          : null;
      final cacheScope = switch (source) {
        final TranslationScopeBearing bearing => bearing.translationCacheScope,
        _ => null,
      };
      final cleanBaseForBaked =
          source is LocalPageSource &&
          await OcrSettings.loadCleanBaseTranslationSr();
      final scopedConfig = config.copyWith(cacheScope: cacheScope);

      while (_prefetchPending.isNotEmpty) {
        if (_stale(generation) || epoch != _prefetchEpoch) break;
        if (_phase == TranslatedPagePhase.building) break;
        final target = _prefetchPending.removeAt(0);
        if (isOwned(target) || isOverlayActive(target)) continue;
        try {
          final input = await _inputPathFor(source, target);
          if (_stale(generation) || epoch != _prefetchEpoch) break;
          await _builder.build(
            imagePath: input,
            pageIndex: target,
            config: scopedConfig,
            shouldCancel: () =>
                _stale(generation) ||
                epoch != _prefetchEpoch ||
                _phase == TranslatedPagePhase.building,
            force: false,
            retainErasedBase: choice == TranslatedPageDisplayChoice.overlay,
            renderMaxSide: renderMaxSide,
            cleanBaseForBaked: cleanBaseForBaked,
            skipInpaint: skipInpaint,
          );
          OcrLog.add('${OcrLog.page(target)} 预翻译完成（已写入缓存）');
        } on TranslatedPageCancelled {
          break;
        } catch (e) {
          OcrLog.add('${OcrLog.page(target)} 预翻译跳过：$e');
        }
      }
    } finally {
      _prefetchRunning = false;
    }
  }

  Future<bool> _turnOn(
    int index,
    PageSource source,
    TranslatedPagePresenter presenter,
  ) async {
    final generation = _generation;
    final config = await OcrSettings.loadConfig();
    if (_stale(generation)) return false;
    if (config == null) return _fail(index, '还没配好翻译端点，去设置里填');
    if (!ocrSupportedHere) return _fail(index, '这个平台不做译文页');
    final skipInpaint = await OcrSettings.loadSkipInpaint();
    final missing = await _missingWeights(skipInpaint: skipInpaint);
    if (_stale(generation)) return false;
    if (missing.isNotEmpty) {
      return _fail(index, '权重没下全：缺 ${missing.join('、')}');
    }

    // 来源报得出源身份就带上（在线那一路），报不出就是没有 —— 与加这个概念之前
    // 逐字一致。用模式匹配而不是 `is` 提升：后者在这一处没把类型收窄。
    // 不带它的话，「同一份配置 + 同一个页号」在几本书之间是同一个键 ——
    // 那正是这条链一路在防的静默错页，只是这次错的是**另一本书的画面**。
    final cacheScope = switch (source) {
      final TranslationScopeBearing bearing => bearing.translationCacheScope,
      _ => null,
    };

    _phase = TranslatedPagePhase.building;
    _index = index;
    _lastError = '';
    _notice = '';
    notifyListeners();

    try {
      final input = await _inputPathFor(source, index);
      // 本地 GPU 阅读始终提交完整成品；高清烤字时先增强擦字底图，再绘字成图。
      final choice = presenter is _GpuPresenter
          ? TranslatedPageDisplayChoice.baked
          : await TranslatedPageDisplayMode.load();
      final renderMaxSide = presenter is _GpuPresenter
          ? await OcrSettings.loadLocalTranslationMaxSide()
          : null;
      final cleanBaseForBaked =
          presenter is _GpuPresenter &&
          await OcrSettings.loadCleanBaseTranslationSr();
      final out = await _builder.build(
        imagePath: input,
        pageIndex: index,
        config: config.copyWith(cacheScope: cacheScope),
        onNotice: (message) {
          if (_stale(generation)) return;
          _notice = message;
          notifyListeners();
        },
        // 换书 / 退出之后，剩下的阶段就不要再跑了：一页要十几秒，
        // 光靠「结果回来再丢弃」是把 CPU 烧完才算完。
        // 粒度只能是阶段 —— Rust 侧一次调用没有协作式取消点。
        shouldCancel: () => _stale(generation),
        force: false,
        retainErasedBase: choice == TranslatedPageDisplayChoice.overlay,
        renderMaxSide: renderMaxSide,
        cleanBaseForBaked: cleanBaseForBaked,
        skipInpaint: skipInpaint,
      );
      if (_stale(generation)) return false; // 书都换了，这份产物没有归属可言
      if (!out.hasText) return _fail(index, '这一页没识别到文字');
      if (skipInpaint) {
        _overlayLabels[index] = out.label;
        _fallbackBackdropPages.add(index);
        _phase = TranslatedPagePhase.showing;
        _index = index;
        _lastError = '';
        _notice = '';
        notifyListeners();
        OcrLog.add('${OcrLog.page(index)} 轻量覆盖层已就绪（档=${out.label}，已跳过 LaMa 擦字，零占轨）');
        return true;
      }
      if (choice == TranslatedPageDisplayChoice.overlay &&
          await TranslatedPageCache.overlayReady(
            label: out.label,
            pageIndex: index,
          )) {
        // **不注入、不占轨**：底图该是超分产物就是超分产物，字由 `TranslatedPageOverlay`
        // 画在上面。占轨那条路留给烘焙档 —— 这是「翻译迁移到超分后的图上」的落点。
        // 命中缓存那一次构建器什么都没算，报不出这一维，于是现读图层是唯一办法 ——
        // 占不占轨必须是这一页的属性，否则「第一次擦干净了、翻回来又露出日文」。
        final needsBase =
            out.overlayNeedsBase ||
            (out.fromCache &&
                await TranslatedPageCache.overlayNeedsErasedBase(
                  label: out.label,
                  pageIndex: index,
                ));
        if (_stale(generation)) return false;
        _overlayLabels[index] = out.label;
        _fallbackBackdropPages.remove(index);
        if (needsBase) {
          // 这一页的底只能是擦字底图：不占轨就没人把它换上屏，于是中文压在日文下面 ——
          // 那正是 §决定 4 那条 0.085 / 0.000 判据要避免的画面。
          // 代价只落在这一页（超分为它让路）；每框都能填色的那些页仍然不占轨。
          OcrLog.add('${OcrLog.page(index)} 这一页要擦字底图当底，占轨（超分为它让路）');
          return await _inject(
            index,
            out.path,
            presenter,
            showingOnSuccess: true,
            source: source,
          );
        }
        _phase = TranslatedPagePhase.showing;
        _index = index;
        _lastError = '';
        _notice = '';
        notifyListeners();
        OcrLog.add(
          '${OcrLog.page(index)} 叠层已就绪（档=${out.label}，底图=擦字底图，'
          '这一页占轨 ⇒ 超分为它让路）',
        );
        return true;
      }
      TranslatedHdPage? hdPage;
      if (cleanBaseForBaked) {
        final base = await TranslatedPageCache.baseFile(
          label: out.label,
          pageIndex: index,
        );
        final layerFile = await TranslatedPageCache.layerFile(
          label: out.label,
          pageIndex: index,
        );
        try {
          final layer = TranslatedPageLayer.tryDecode(
            await layerFile.readAsString(),
          );
          if (await base.exists() && layer != null && layer.boxes.isNotEmpty) {
            hdPage = TranslatedHdPage(
              cleanBasePath: base.path,
              layer: layer,
              maxSide: renderMaxSide,
            );
          }
        } on FileSystemException catch (error) {
          OcrLog.add('Cannot read clean translation sidecars', error: error);
        }
        if (_stale(generation)) return false;
      }
      return await _inject(
        index,
        out.path,
        presenter,
        showingOnSuccess: true,
        source: source,
        baked: !cleanBaseForBaked || hdPage != null,
        hdPage: hdPage,
      );
    } on TranslatedPageCancelled {
      // 自己取消的那次构建不是一条错误，也不该有归属：干净收手。
      return false;
    } on OcrModelsMissing catch (e) {
      return _stale(generation) ? false : _fail(index, '$e');
    } on OcrTranslationException catch (e) {
      return _stale(generation) ? false : _fail(index, '翻译失败：${e.message}');
    } catch (e) {
      return _stale(generation) ? false : _fail(index, '成品页构建失败：$e');
    }
  }

  Future<bool> _turnOff(
    int index,
    PageSource source,
    TranslatedPagePresenter presenter,
    int generation,
  ) async {
    // 叠层档的这一页**从没被注入过**增强图轨，所以关掉它只是把这一层的登记摘掉。
    // 走下面 `_inject(原图)` 那条路会把一张原图硬塞进轨里 —— 那反而盖掉了用户
    // 本来在看的超分产物：叠层的整个理由就是「底图不动」。
    if (_overlayLabels.containsKey(index)) {
      _overlayLabels.remove(index);
      _fallbackBackdropPages.remove(index);
      _phase = TranslatedPagePhase.off;
      _index = index;
      _lastError = '';
      _notice = '';
      notifyListeners();
      OcrLog.add('${OcrLog.page(index)} 叠层已关掉（不注原图，底图照常）');
      return true;
    }
    final original = await _inputPathFor(source, index);
    // 关的那一路也要认过期：`_inputPathFor` 会问呈现源要路径、必要时落一次临时文件，
    // 这中间换书的话，把旧书的原图注到新书那一页上同样是错的。
    if (_stale(generation)) return false;
    final ok = await _inject(
      index,
      original,
      presenter,
      showingOnSuccess: false,
      source: source,
    );
    if (ok) {
      presenter.translationOwnedPages.remove(index);
      _phase = TranslatedPagePhase.off;
      _index = index;
      notifyListeners();
    }
    return ok;
  }

  /// 注入 → 重画 → **向呈现器核对**这一帧确实来自注入的那张图。
  ///
  /// 核对不是形式主义：注入成功但画面没换（原图轨被预取线程写回）是真实发生过的，
  /// 那种情况下声称「已显示译文」就是虚报。
  ///
  /// 但核对只在**这条轨参显时**才有意义。「原图对比」旁路期间呈现器按设计不碰
  /// 增强图轨，核对必然回 false —— 那既不是成功也不是失败，是「已注入、被挡住」，
  /// 所以要先问旁路再判失败（[TranslatedPagePresenter.bypassesEnhancedTrack]）。
  Future<bool> _inject(
    int index,
    String path,
    TranslatedPagePresenter presenter, {
    required bool showingOnSuccess,
    required PageSource source,
    bool baked = false,
    TranslatedHdPage? hdPage,
  }) async {
    final generation = _generation;
    final exists = await File(path).exists();
    if (_stale(generation)) return false;
    if (!exists) {
      // 产物在这一步之前被人删了 / 目录被清了：ADR-0018 §决定 3 要的是
      // 「静默回落到原图」，不是弹一条「找不到文件」。原图本来就是真相。
      // 「静默」是对用户而言，日志里必须留一行，否则翻记录时这一页什么都没有。
      OcrLog.add('${OcrLog.page(index)} 产物不在了（$path），按原图显示');
      _presenter?.translationOwnedPages.remove(index);
      _phase = TranslatedPagePhase.off;
      _index = index;
      _lastError = '';
      _notice = '';
      notifyListeners();
      return false;
    }
    if (_stale(generation)) return false;
    final injected = presenter is _GpuPresenter
        ? await presenter._c.replaceTranslationImage(
            source: source,
            index: index,
            path: path,
            translated: showingOnSuccess,
            baked: baked,
            hdPage: hdPage,
            isCurrent: () => !_stale(generation),
          )
        : await presenter.setEnhancedImage(index, path);
    if (_stale(generation)) return false;
    if (!injected) return _fail(index, '呈现器拒绝注入这张图');
    final reshown = await presenter.reshowAfterInjection(index);
    if (_stale(generation)) return false;
    if (!reshown) {
      // 已经注入了：下一次该页上屏自然生效，这里不当失败。
      return _adopted(
        presenter,
        index,
        path,
        showingOnSuccess: showingOnSuccess,
        note: '这一页当前没在屏上，下次上屏生效',
      );
    }
    final confirmed = await presenter.presenterUsesEnhanced(index);
    if (_stale(generation)) return false;
    if (confirmed == false &&
        (presenter.bypassesEnhancedTrack ||
            (!showingOnSuccess &&
                presenter is _GpuPresenter &&
                !presenter._c.isEffectiveUpscaleEnabled &&
                !presenter._c.isDenoiseEnabled))) {
      // 这一句 false 是旁路给的，不是注入给的：画面上现在是原图，因为用户要求
      // 对比原图。成品页已经注进轨里，把旁路切回去的那一帧就是它。
      // 按失败处理的话有两重错 —— 芯片谎报「译文失败」，而且不登记归属，
      // 于是超分会抢走这一页的增强图轨，切回超分后显示的反倒是超分图。
      return _adopted(
        presenter,
        index,
        path,
        showingOnSuccess: showingOnSuccess,
        note: '原图对比开着，画面上先显示原图，切回即生效',
      );
    }
    if (confirmed == false) {
      return _fail(index, '注入成功但画面没换，这一页再翻回来会重试');
    }
    OcrLog.add(
      '${OcrLog.page(index)} ${showingOnSuccess ? "已显示成品页" : "已关回原图"}'
      '（呈现器核对${confirmed == true ? "通过" : "答不上来，按注入成功算"}）：$path',
    );
    _claim(presenter, index, path, showingOnSuccess);
    _phase = showingOnSuccess
        ? TranslatedPagePhase.showing
        : TranslatedPagePhase.off;
    _index = index;
    _lastError = '';
    _notice = '';
    notifyListeners();
    return true;
  }

  /// 「注入这件事已经算数」的收尾：登记归属、定相位、播报。
  ///
  /// 三处（没在屏上 / 被原图对比挡住 / 核对通过）走的都是同一套记账，差别只在
  /// 日志里那句括号。合成一处是因为这几行的顺序本身是判据 —— 少了 `_claim`
  /// 超分就会来抢轨，少了 `_lastError = ''` 上一次的真失败会继续顶在新页脸上。
  bool _adopted(
    TranslatedPagePresenter presenter,
    int index,
    String path, {
    required bool showingOnSuccess,
    required String note,
  }) {
    OcrLog.add('${OcrLog.page(index)} 已注入 $path（$note）');
    _claim(presenter, index, path, showingOnSuccess);
    _phase = showingOnSuccess
        ? TranslatedPagePhase.showing
        : TranslatedPagePhase.off;
    _index = index;
    _lastError = '';
    _notice = '';
    notifyListeners();
    return true;
  }

  /// 归档里的页没有磁盘直路径，OCR 与呈现器都要一个文件 —— 落到一个临时目录，
  /// 按页缓存，关译文时同一份原图还要用它注回去。
  /// 构建期间用户换了书 / 章：旧结果一律作废，既不注入也不报错到新页脸上。
  bool _stale(int generation) => generation != _generation;

  Future<String> _inputPathFor(PageSource source, int index) async {
    final direct = await source.getPageFilePath(index);
    if (direct != null) return direct;
    final cached = _inputScratch[index];
    if (cached != null && File(cached).existsSync()) return cached;
    final bytes = await source.getPageBytes(index);
    if (bytes == null) throw StateError('取不到第 $index 页的图像字节');
    final dir = await _scratchDir();
    final file = File('${dir.path}/page_$index.img');
    await file.writeAsBytes(bytes, flush: true);
    _inputScratch[index] = file.path;
    return file.path;
  }

  Future<Directory> _scratchDir() async {
    return _scratch ??= await Directory.systemTemp.createTemp(
      'rossi_ocr_input_',
    );
  }

  Future<List<String>> _missingWeights({bool skipInpaint = false}) async {
    final profile = await OcrSettings.loadRecognizerProfile();
    final (_, missing) = await OcrCtcModels.status(profile);
    return skipInpaint
        ? missing.where((f) => f != OcrModels.inpaintFile).toList(growable: false)
        : missing;
  }

  /// 开译文时登记「这一页归译文 + 归的是哪张图」；关译文时把归属摘掉。
  void _claim(
    TranslatedPagePresenter presenter,
    int index,
    String path,
    bool showingOnSuccess,
  ) {
    if (presenter is _GpuPresenter) {
      presenter._c.adoptTranslationImage(index);
    } else if (showingOnSuccess) {
      presenter.translationOwnedPages[index] = path;
    } else {
      presenter.translationOwnedPages.remove(index);
    }
  }

  bool _fail(int index, String message) {
    // 失败一律进日志：芯片上那一句几秒后就被下一次点击顶掉，
    // 而「刚才到底为什么没出译文」正是最需要回头看的时刻。
    OcrLog.add('${OcrLog.page(index)} 失败：$message');
    _phase = TranslatedPagePhase.failed;
    _index = index;
    _lastError = message;
    _notice = '';
    notifyListeners();
    return false;
  }
}
