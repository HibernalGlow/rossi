import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zephyr/service/app_identity/freya_secrets.dart';
import 'package:zephyr/service/ocr/ocr_recognizer_profile.dart';
import 'package:zephyr/service/ocr/ocr_translate_engine.dart';
import 'package:zephyr/service/ocr/ocr_translator.dart';

/// 本平台是否做 OCR 翻译。
///
/// 桌面端（Windows / Linux / macOS）与移动端（Android / iOS）均开放入口：
/// - Android / Linux 当前未在 `ort` 中注册加速器 EP，推理走纯 CPU；
/// - 移动端默认使用轻量 CTC 识别器（`PP-OCRv6`，约 26 MB）以降低内存与首下体积。
bool get ocrSupportedHere =>
    !kIsWeb &&
    (Platform.isWindows ||
        Platform.isLinux ||
        Platform.isMacOS ||
        Platform.isAndroid ||
        Platform.isIOS);

/// OCR 翻译的设置存储。
///
/// 存在 SharedPreferences 而**不进** ObjectBox 的 `GlobalSettingState`：与 RealSR 同一口径
/// （`real_sr_settings.dart:107` 的理由一样）—— 这是「功能自己的配置」，
/// 不该把全局设置状态撑成一锅粥，也不该跟着主题/阅读设置一起同步。
///
/// ⚠️ `apiKey` 是明文存的（与仓库里其他 token 同等待遇）。它**不进** [OcrTranslationConfig.toJson]，
/// 所以不会被写进任何导出文件或日志；但 SharedPreferences 本身不是安全存储，
/// 用户把配置目录同步到网盘时 key 会跟着走。
class OcrSettings {
  OcrSettings._();

  static const _keyBaseUrl = 'ocr_base_url';
  static const _keyModel = 'ocr_model';
  static const _keyApiKey = 'ocr_api_key';
  static const _keyTargetLang = 'ocr_target_lang';
  static const _keyGlossary = 'ocr_glossary';
  static const _keyEp = 'ocr_ep';
  static const _keyEngine = 'ocr_translate_engine';
  static const _keyAutoTranslatePage = 'ocr_auto_translate_page';
  static const _keyCleanBaseTranslationSr = 'ocr_clean_base_translation_sr';
  static const defaultCleanBaseTranslationSr = true;
  static const _keyCompactLocalTranslation = 'ocr_compact_local_translation';

  static const defaultTargetLanguage = 'zh-Hans';

  /// 译文引擎默认档：
  /// - **macOS 默认优先 Apple 系统翻译**：端侧离线、0 额外进程常驻内存（适配 16 GB Mac
  ///   高内存占用下与超分共存），且已补齐输出端术语表后处理替换；
  /// - 其他平台默认 API 端点。
  static OcrTranslateEngine get defaultEngine {
    if (kIsWeb) return OcrTranslateEngine.endpoint;
    if (Platform.isMacOS) return OcrTranslateEngine.appleOnDevice;
    if (Platform.isAndroid) return OcrTranslateEngine.mlKitOnDevice;
    return OcrTranslateEngine.endpoint;
  }
  static const engineChoices = <(OcrTranslateEngine, String)>[
    (
      OcrTranslateEngine.appleOnDevice,
      'Apple 系统翻译（Mac 默认；端侧离线、0 额外内存、支持术语表后处理）',
    ),
    (
      OcrTranslateEngine.mlKitOnDevice,
      'Google ML Kit 离线翻译（Android 默认；自动按需下载中/日/英语言包、支持术语表后处理）',
    ),
    (OcrTranslateEngine.endpoint, 'API 端点（云端，或本机 Ollama / Foundry Local）'),
    (
      OcrTranslateEngine.hyMt2Local,
      '混元 Hy-MT2（本机 llama-server；一条一次，术语表走原生 Terminology）',
    ),
    // 标签里要写明「术语表不接」：这一档是有术语接口的，但实测挂上会把本来翻对的
    // 专名串味带崩（判据与数字见 `OcrTranslateEngine.glossaryApplies`）。
    // 不写出来，那颗选择器就是在撒谎 —— 用户填了术语表会以为它生效了。
    (
      OcrTranslateEngine.indexLocal,
      'Index-Translate（本机 llama-server；一条一次，术语表实测负收益故不接）',
    ),
  ];

  /// 推理后端。默认 **auto = 按「平台 + 哪一段模型」选**，不是一个固定值。
  ///
  /// 为什么不是「Apple 就 CoreML、Windows 就 DirectML」：实测三段的胜负各不相同 ——
  /// Windows 上 DirectML 让识别快 4 倍（10.7 s → 2.6 s）、擦字快 8.7 倍（12.5 s → 1.4 s），
  /// 但检测反而慢（151 ms → 209 ms）；macOS 上 CoreML 对 det / encoder / LaMa 全都更慢。
  /// 数字与策略见 `REFERENCE_RESEARCH.md` §8.6.3 与 `rust/ocr_core` 的 `Ep::resolve`。
  /// 显式选的值一定照办（哪怕更慢），且不支持的 EP **报错**，不静默退回 CPU。
  static const defaultEp = 'auto';
  static const epChoices = <(String, String)>[
    ('auto', '自动（按平台与模型选，实测最快）'),
    ('cpu', 'CPU（强制）'),
    ('coreml', 'CoreML（Apple；这几个模型上实测更慢）'),
    ('directml', 'DirectML（Windows；识别与擦字明显更快）'),
  ];

  static final _changes = _OcrSettingsNotifier();
  static ChangeNotifier get changes => _changes;

  /// 通知所有订阅翻译配置/权重状态的界面刷新（例如权重下载完成后）。
  static void notifyChanges() => _changes.notify();

  /// 读配置。**没配齐就返回 null**，而不是返回一个发出去必然失败的配置 ——
  /// 阅读器据此弹「先去设置里填端点」，比抛一个 HTTP 错误友好。
  ///
  /// 「配齐」的定义**随引擎变**：端侧那一档不要端点也不要 key，
  /// 拿端点的要求去问它，用户会被一句「请先填端点」挡在门外 —— 而那台机器上功能其实是通的。
  static Future<OcrTranslationConfig?> loadConfig() async {
    final prefs = await SharedPreferences.getInstance();
    final engine = _engineOf(prefs);
    final targetLanguage =
        (prefs.getString(_keyTargetLang) ?? defaultTargetLanguage).trim();
    final glossary = prefs.getString(_keyGlossary) ?? '';
    if (!engine.requiresEndpoint) {
      return OcrTranslationConfig(
        baseUrl: '',
        model: '',
        targetLanguage: targetLanguage,
        glossary: glossary,
        engine: engine,
      );
    }
    final baseUrl = (prefs.getString(_keyBaseUrl) ?? '').trim();
    final model = (prefs.getString(_keyModel) ?? '').trim();
    if (baseUrl.isEmpty || model.isEmpty) return null;
    return OcrTranslationConfig(
      baseUrl: baseUrl.replaceAll(RegExp(r'/+$'), ''),
      model: model,
      apiKey: await _loadApiKey(prefs),
      targetLanguage: targetLanguage,
      glossary: glossary,
      engine: engine,
    );
  }

  /// 设置页用的**原样**快照：字段可能为空，但每一项都要能回填到输入框里，
  /// 否则用户改一个字段就得重填全部。校验过的版本看 [loadConfig]。
  static Future<OcrTranslationConfig> loadDraft() async {
    final prefs = await SharedPreferences.getInstance();
    return OcrTranslationConfig(
      baseUrl: (prefs.getString(_keyBaseUrl) ?? '').trim(),
      model: (prefs.getString(_keyModel) ?? '').trim(),
      apiKey: await _loadApiKey(prefs),
      targetLanguage: (prefs.getString(_keyTargetLang) ?? defaultTargetLanguage)
          .trim(),
      glossary: prefs.getString(_keyGlossary) ?? '',
      engine: _engineOf(prefs),
    );
  }

  static Future<void> saveConfig(OcrTranslationConfig config) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyBaseUrl, config.baseUrl);
    await prefs.setString(_keyModel, config.model);
    await _saveApiKey(prefs, config.apiKey);
    await prefs.setString(_keyTargetLang, config.targetLanguage);
    await prefs.setString(_keyGlossary, config.glossary);
    await prefs.setString(_keyEngine, config.engine.id);
    _changes.notify();
  }

  /// Freya 激活时 key 只存在共享的 `secrets.json`（0600）；本机旧值首次读取时迁入后删除。
  /// `ocr_api_key` 仍在本机专属白名单里，所以任何退回路径都不会把它写进 `prefs.json`。
  static Future<String> _loadApiKey(SharedPreferences prefs) async {
    final local = (prefs.getString(_keyApiKey) ?? '').trim();
    final secrets = FreyaSecrets.instance;
    if (secrets == null) return local;
    final shared = (await secrets.get(_keyApiKey))?.trim() ?? '';
    if (shared.isNotEmpty) return shared;
    if (local.isNotEmpty) {
      await secrets.set(_keyApiKey, local);
      await prefs.remove(_keyApiKey);
    }
    return local;
  }

  static Future<void> _saveApiKey(SharedPreferences prefs, String key) async {
    final secrets = FreyaSecrets.instance;
    if (secrets == null) {
      await prefs.setString(_keyApiKey, key);
      return;
    }
    await secrets.set(_keyApiKey, key.trim());
    await prefs.remove(_keyApiKey);
  }

  static OcrTranslateEngine _engineOf(SharedPreferences prefs) {
    final saved = prefs.getString(_keyEngine);
    if (saved == null || saved.trim().isEmpty) {
      return defaultEngine;
    }
    final e = OcrTranslateEngine.fromId(saved);
    // 存了个这台机器上没有的引擎（比如在 Windows 上从 Mac 同步过来的配置）→ 回落到默认引擎，
    // 而不是让整条链路去调一个不存在的桥。
    return e.availableHere ? e : defaultEngine;
  }

  /// 单独读引擎：设置页要在还没拼出完整 config 时就能决定「端点那一栏画不画」。
  static Future<OcrTranslateEngine> loadEngine() async {
    final prefs = await SharedPreferences.getInstance();
    return _engineOf(prefs);
  }

  static Future<String> loadEp() async {
    final prefs = await SharedPreferences.getInstance();
    final ep = (prefs.getString(_keyEp) ?? defaultEp).trim();
    return epChoices.any((c) => c.$1 == ep) ? ep : defaultEp;
  }

  static Future<void> saveEp(String ep) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyEp, ep);
    _changes.notify();
  }

  /// 翻到新的一页就自动出译文页。**默认关**。
  ///
  /// 为什么不做成默认开：一张成品页要十几秒（检测 + 识别 + 擦字 + 一次翻译请求 +
  /// 排版），开着等于把「往后每一页都得等」变成默认状态 —— 而按页手动那颗芯片
  /// 存在的理由正是要避开它。这一档是给愿意等的人的连续阅读模式。
  ///
  /// 为什么和端点/EP 存同一处：它改的是「翻译这条链怎么跑」，跟着
  /// [OcrTranslationConfig] 那份走才对得上；塞进 `GlobalSettingState` 会让它
  /// 跟着主题一起同步过去，而移动端根本没有这条链（ADR-0018 §决定 6）。
  static const defaultAutoTranslatePage = false;

  static Future<bool> loadAutoTranslatePage() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_keyAutoTranslatePage) ?? defaultAutoTranslatePage;
  }

  static Future<void> saveAutoTranslatePage(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyAutoTranslatePage, value);
    _changes.notify();
  }

  /// Cap the baked raster only. Detection, recognition and cleanup still
  /// read the original input; online pages and text-only mode are unaffected.
  static const compactLocalTranslationMaxSide = 1600;

  static Future<bool> loadCompactLocalTranslation() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_keyCompactLocalTranslation) ?? false;
  }

  static Future<void> saveCompactLocalTranslation(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyCompactLocalTranslation, enabled);
    _changes.notify();
  }

  static Future<int?> loadLocalTranslationMaxSide() async =>
      await loadCompactLocalTranslation()
      ? compactLocalTranslationMaxSide
      : null;

  static Future<bool> loadCleanBaseTranslationSr() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_keyCleanBaseTranslationSr) ??
        defaultCleanBaseTranslationSr;
  }

  static Future<void> saveCleanBaseTranslationSr(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyCleanBaseTranslationSr, enabled);
    _changes.notify();
  }

  /// OCR 识别器档位持久化（ADR-0025 Phase 1）。
  ///
  /// 移动端默认轻量 CTC（~26 MB），避免首下 ~460 MB 的旧版 ViT+BERT。
  static const _keyRecognizerProfile = 'ocr_recognizer_profile';
  static OcrRecognizerProfile get defaultRecognizerProfile =>
      (!kIsWeb && (Platform.isAndroid || Platform.isIOS))
      ? OcrRecognizerProfile.ctcLight
      : OcrRecognizerProfile.mangaOcrLegacy;
  static const recognizerProfileChoices = <(OcrRecognizerProfile, String)>[
    (OcrRecognizerProfile.ctcLight, '轻量 CTC（PP-OCRv6 漫画版，~26 MB，低内存推荐）'),
    (
      OcrRecognizerProfile.mangaOcrLegacy,
      '标准 manga-ocr（ViT+BERT，~460 MB，旧版兼容）',
    ),
  ];

  static Future<OcrRecognizerProfile> loadRecognizerProfile() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_keyRecognizerProfile);
    if (saved == null || saved.trim().isEmpty) {
      return defaultRecognizerProfile;
    }
    return OcrRecognizerProfile.fromId(saved);
  }

  static Future<void> saveRecognizerProfile(
    OcrRecognizerProfile profile,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyRecognizerProfile, profile.id);
    _changes.notify();
  }

  /// 轻量覆盖（跳过 LaMa 擦字）：移动端默认开启，避免纯 CPU 下 ~5–18 s/页的擦字瓶颈
  /// 以及 ~206 MB 的 LaMa 模型下载；桌面端默认关闭。
  static const _keySkipInpaint = 'ocr_skip_inpaint';
  static bool get defaultSkipInpaint =>
      !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  static Future<bool> loadSkipInpaint() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_keySkipInpaint) ?? defaultSkipInpaint;
  }

  static Future<void> saveSkipInpaint(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keySkipInpaint, value);
    _changes.notify();
  }

  /// 低置信度 / 可疑块 VLM 视觉精修开关（ADR-0025 Phase 2.2）。
  ///
  /// 默认关闭：需要用户配置支持图像输入的多模态端点（OpenAI-compatible `image_url`）。
  static const _keyVlmRefine = 'ocr_vlm_refine_enabled';
  static const defaultVlmRefineEnabled = false;

  static Future<bool> loadVlmRefineEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_keyVlmRefine) ?? defaultVlmRefineEnabled;
  }

  static Future<void> saveVlmRefineEnabled(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyVlmRefine, value);
    _changes.notify();
  }
}

class _OcrSettingsNotifier extends ChangeNotifier {
  void notify() => notifyListeners();
}
