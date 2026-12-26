import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'package:zephyr/service/ocr/ocr_log.dart';
import 'package:zephyr/service/ocr/ocr_translator.dart';

/// 译文从哪来。**这是用户能主动选的**：走端点要花钱/要网络，走本机与端侧不要。
///
/// 分档的标准是**「同一份输入，产出会不会不同」**，不是「用的是不是同一个协议」：
/// - [endpoint] 与 [hyMt2Local] 都是 OpenAI-compatible HTTP，但一个发「整页编号批量」、
///   一个发「一条一次 + 原生 Terminology 术语块」，产出不同 → 必须分两档，指纹也要能区分；
/// - Windows 的 Foundry Local **不单独列**，因为它就是 [endpoint] 换个 baseUrl，
///   请求形状与术语注入方式都没变 —— 那才叫「同一条码路」。
/// - Apple 有系统翻译框架、Android/iOS 一期整条功能都关着（ADR-0018 §决定 6）。
enum OcrTranslateEngine {
  /// OpenAI-compatible 端点：云端（DeepSeek / OpenAI…）或本机（Ollama / Foundry Local）。
  endpoint('endpoint'),

  /// 混元 Hy-MT2 跑在本机（llama-server 等）。见上面分档的理由。
  hyMt2Local('hunyuan'),

  /// B站 Index-Translate 跑在本机（llama-server 等）。也是「一条一次」，
  /// 但**提示词与术语策略都不同**：它按自己 instTrans 的一句一次格式训练，
  /// 而实测挂上术语块会把本来翻对的专名带崩：术语表只有 4 条、里面没有 ヤモリ，
  /// 模型就不自己判断了，抓表里最像的一条（`ノラボス→野良波`）硬套上去
  /// （33 条同 id 可比、24 条输出不同，坏的都在专名那几条；平均还慢 62 ms）。
  /// 所以准确的口径是**覆盖不全的术语表比没有术语表更危险**，见 [OcrTranslateEngine.glossaryApplies]。
  /// 所以它是一档独立的码路，不是 `hyMt2Local` 换个模型名。
  indexLocal('index-translate'),

  /// Apple 系统翻译框架（`Translation`）：端侧离线、免费、不要 key。
  /// **没有术语表接口**，所以选它等于放弃 `glossary`（术语类错要靠输出端替换兜）。
  appleOnDevice('apple'),

  /// Google ML Kit 端侧离线翻译（复用宿主 `venire/mlkit_translation` 原生桥）。
  /// 支持自动按需下载中 / 日 / 英离线语言包（单语约 30 MB），输出端复用术语表后处理。
  mlKitOnDevice('mlkit');

  const OcrTranslateEngine(this.id);

  /// 进缓存指纹的**稳定标识**：改名不能改它，否则所有人的旧成品页集体失效。
  final String id;

  static OcrTranslateEngine fromId(String? id) => OcrTranslateEngine.values
      .firstWhere((e) => e.id == id, orElse: () => OcrTranslateEngine.endpoint);

  /// 术语表在这一档**是否生效**。只有生效的档才该把 `glossarySha1` 编进指纹 ——
  /// 否则改一个术语就把一份「本来就没用术语表」的产物白白作废。
  ///
  /// 两档为 `false` 的理由**不一样**，别在注释里把它们并成一件事：
  /// Apple 是框架压根没有术语接口；[indexLocal] 是有接口但**实测是负收益**
  /// （2026-10-03 本机 `docs/mt-bench/`，同一批 33 条真页台词、同一份 4 条术语：
  /// 不挂时 ヤモリ→壁虎 本来就对，挂上后两次被别的条目串味带成「野良波」，
  /// 中位延迟还 380 → 433 ms）。
  /// 分开写，将来加「Apple + 输出端替换」那一档时才不会拿错条件把它一起判成不用。
  bool get glossaryApplies => this != OcrTranslateEngine.indexLocal;

  /// 这一档**要不要用户填 baseUrl / model**。与 [glossaryApplies] 是两回事，
  /// 只是眼下恰好同真同假 —— 分开写，加下一档时才不会拿错条件（比如「Apple + 输出端替换」
  /// 就是不要端点、但术语表照样生效）。
  bool get requiresEndpoint =>
      this != OcrTranslateEngine.appleOnDevice &&
      this != OcrTranslateEngine.mlKitOnDevice;

  /// 本平台**有没有**这条实现。与「装了语言包」是两件事，后者看 [AppleTranslateBackend.status]。
  bool get availableHere {
    if (kIsWeb) return false;
    // 移动端开放云端/自定义 OpenAI-compatible 端点翻译；
    // macOS 系统翻译桥当前仅在 macOS Runner 注册，本机 llama-server 仅限桌面端。
    if (this == OcrTranslateEngine.endpoint) {
      return Platform.isWindows ||
          Platform.isLinux ||
          Platform.isMacOS ||
          Platform.isAndroid ||
          Platform.isIOS;
    }
    if (this == OcrTranslateEngine.appleOnDevice) return Platform.isMacOS;
    if (this == OcrTranslateEngine.mlKitOnDevice) return Platform.isAndroid;
    return Platform.isWindows || Platform.isLinux || Platform.isMacOS;
  }
}

/// Apple `Translation` 框架的 Dart 侧。桥在 `macos/Runner/TranslationBridgeMac.swift`。
///
/// 为什么走 MethodChannel 而不是 FRB：这个框架只有 Swift / ObjC 绑定，
/// 从 Rust 调它要么自己包一层 ObjC 桥、要么引 `objc2` 依赖 —— 而本仓在 Apple 侧
/// 已经有同形态的先例（`com.breeze.macos/activity`、`GpuPresentBridgeMac`）。
class AppleTranslateBackend {
  AppleTranslateBackend._();

  static const channel = MethodChannel('rossi/apple_translation');

  /// 语言对状态：`installed` / `supported` / `unsupported` / `unavailable`。
  ///
  /// `unavailable` 是**故意**留的一档：非 Apple 平台、或桥没编进去（比如 Windows 构建）时，
  /// 调用方要能看到「这条码路在这台机器上根本不存在」，而不是拿到一个空字符串以为「没装」。
  static Future<String> status({
    String source = defaultSource,
    String target = 'zh-Hans',
  }) async {
    if (!OcrTranslateEngine.appleOnDevice.availableHere) return 'unavailable';
    try {
      final r = await channel.invokeMethod<Map<Object?, Object?>>('status', {
        'source': source,
        'target': target,
      });
      return (r?['status'] as String?) ?? 'unavailable';
    } on PlatformException {
      return 'unavailable';
    } on MissingPluginException {
      return 'unavailable';
    }
  }

  /// 检测件认的是日文；目标语言由设置里的 `targetLanguage` 决定。
  static const defaultSource = 'ja';

  /// 与 `OcrTranslator.translateBlocks` **同形状**的入口：编排层要按引擎分流，
  /// 两边签名不一致就会逼出一堆 `if` 散在链路里。
  ///
  /// 关键差别在这里收口：这条路上任何失败（没装语言包、桥没编进来、条数不符）
  /// 一律转成 [OcrTranslationException] —— 编排层只认这一种异常来决定「问下一档还是
  /// 整页失败」，漏出去就是一个红屏而不是「这页没翻成」。
  static Future<List<String>> translateBlocks({
    required List<String> texts,
    required OcrTranslationConfig config,
  }) async {
    try {
      final translated = await translate(
        texts: texts,
        target: config.targetLanguage,
        source: defaultSource,
      );
      return applyGlossary(translated, glossary: config.glossary);
    } on OcrTranslationException {
      rethrow;
    } catch (e) {
      throw OcrTranslationException('Apple 系统翻译不可用：$e');
    }
  }

  /// 解析术语表并对 Apple 系统翻译的译文做输出端后处理替换。
  ///
  /// 支持 `原词=目标词`、`原词＝目标词`、`原词=>目标词`、`原词→目标词` 四种写法，
  /// 按键长降序匹配，避免短词抢先替换掉长专名的一部分。
  /// 既可用于修正 Apple 固定直译（如 `危机合同=危机契约`），也可兜底未被翻出的日文专名。
  static List<String> applyGlossary(
    List<String> translated, {
    required String glossary,
  }) {
    if (translated.isEmpty || glossary.trim().isEmpty) return translated;
    final rules = parseGlossaryRules(glossary);
    if (rules.isEmpty) return translated;
    return [for (final line in translated) _applyRules(line, rules)];
  }

  /// 解析输出端替换规则并按键长降序排序。
  static List<(String, String)> parseGlossaryRules(String raw) {
    final sep = RegExp(r'=>|→|[=＝]');
    final out = <(String, String)>[];
    for (final line in raw.split('\n')) {
      final t = line.trim();
      if (t.isEmpty || t.startsWith('#')) continue;
      final match = sep.firstMatch(t);
      if (match == null || match.start <= 0 || match.end >= t.length) continue;
      final from = t.substring(0, match.start).trim();
      final to = t.substring(match.end).trim();
      if (from.isEmpty || to.isEmpty || from == to) continue;
      out.add((from, to));
    }
    out.sort((a, b) => b.$1.length.compareTo(a.$1.length));
    return out;
  }

  static String _applyRules(String text, List<(String, String)> rules) {
    var current = text;
    for (final (from, to) in rules) {
      if (current.contains(from)) {
        current = current.replaceAll(from, to);
      }
    }
    return current;
  }

  /// 整批翻。返回顺序与 [texts] 一一对应 —— 上层按块下标回填，错位就是**串行**，
  /// 比翻得差更糟，所以这里对长度做硬校验。
  static Future<List<String>> translate({
    required List<String> texts,
    required String target,
    String source = defaultSource,
  }) async {
    if (texts.isEmpty) return const [];
    final r = await channel.invokeMapMethod<Object?, Object?>('translate', {
      'source': source,
      'target': target,
      'texts': texts,
    });
    final out = (r?['texts'] as List<Object?>?)?.cast<String>();
    if (out == null) {
      throw PlatformException(
        code: 'shape',
        message: 'Apple 翻译返回里没有 texts 字段：${r?.keys.toList()}',
      );
    }
    if (out.length != texts.length) {
      throw PlatformException(
        code: 'count',
        message:
            'Apple 翻译返回 ${out.length} 条，送出去 ${texts.length} 条 —— '
            '按块回填会整体错位，这里直接当失败处理',
      );
    }
    return out;
  }
}


/// Google ML Kit 离线翻译的 Dart 侧薄壳，直接复用宿主 `MlKitTranslationHost.kt`
/// 注册的 `venire/mlkit_translation` MethodChannel，无需重复引入社区插件。
class MlKitTranslateBackend {
  MlKitTranslateBackend._();

  static const channel = MethodChannel('venire/mlkit_translation');
  static const defaultSource = 'ja';

  static Future<Map<Object?, Object?>?> statusDetails({
    String source = defaultSource,
    String target = 'zh-Hans',
  }) async {
    if (!OcrTranslateEngine.mlKitOnDevice.availableHere) return null;
    try {
      return await channel.invokeMapMethod<Object?, Object?>('status', {
        'source': source,
        'target': target,
      });
    } on PlatformException catch (e) {
      OcrLog.add(
        'ML Kit status 原生异常（code=${e.code}）：${e.message ?? '无详情'}',
        error: e.details,
      );
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  static Future<String> status({
    String source = defaultSource,
    String target = 'zh-Hans',
  }) async {
    final r = await statusDetails(source: source, target: target);
    return (r?['status'] as String?) ?? 'unavailable';
  }

  /// 确保指定语言对离线包已就绪（默认支持中/日/英，单语约 30 MB）。
  static Future<void> ensureModel({
    required String source,
    required String target,
  }) async {
    await channel.invokeMethod<bool>('download', {
      'source': source,
      'target': target,
    });
  }

  static Future<List<String>> translateBlocks({
    required List<String> texts,
    required OcrTranslationConfig config,
  }) async {
    if (texts.isEmpty) return const [];
    try {
      final details = await statusDetails(
        source: defaultSource,
        target: config.targetLanguage,
      );
      final state = (details?['status'] as String?) ?? 'unavailable';
      final installed = details?['installedLanguages'];
      final statusErr = details?['error'];
      OcrLog.add(
        'ML Kit 状态（$defaultSource→${config.targetLanguage}）：$state'
        '${installed != null ? '，已装语言包=$installed' : ''}'
        '${statusErr != null ? '，异常=$statusErr' : ''}',
      );
      if (state == 'unavailable' || state == 'unsupported') {
        throw OcrTranslationException('ML Kit 离线翻译不可用（状态：$state）');
      }
      if (state == 'supported') {
        await ensureModel(
          source: defaultSource,
          target: config.targetLanguage,
        );
      }
      final r = await channel.invokeMapMethod<Object?, Object?>('translate', {
        'source': defaultSource,
        'target': config.targetLanguage,
        'texts': texts,
      });
      final out = (r?['texts'] as List<Object?>?)?.cast<String>();
      if (out == null || out.length != texts.length) {
        throw OcrTranslationException(
          'ML Kit 返回条数不符：期望 ${texts.length}，实际 ${out?.length}',
        );
      }
      var changed = 0;
      for (var i = 0; i < texts.length; i++) {
        if (out[i].trim() != texts[i].trim()) changed++;
      }
      OcrLog.add(
        'ML Kit 译文校验：$changed/${texts.length} 条与原文不同'
        '（首条字符数 ${texts.first.trim().length}→${out.first.trim().length}）',
      );
      return AppleTranslateBackend.applyGlossary(out, glossary: config.glossary);
    } on OcrTranslationException {
      rethrow;
    } on MissingPluginException {
      throw OcrTranslationException('当前宿主未注册 venire/mlkit_translation 原生桥');
    } on PlatformException catch (e) {
      OcrLog.add(
        'ML Kit 原生异常（code=${e.code}）：${e.message ?? '无详情'}',
        error: e.details,
      );
      throw OcrTranslationException(
        'ML Kit 离线翻译失败（${e.code}）：${e.message ?? '无详情'}',
      );
    } catch (e) {
      throw OcrTranslationException('ML Kit 离线翻译异常：$e');
    }
  }
}
