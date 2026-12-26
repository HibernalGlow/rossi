import 'package:material_ui/material_ui.dart';
import 'package:venire_design_system/venire_design_system.dart'
    show M3ELoadingIndicator, M3EProgressIndicator;
import 'package:zephyr/gpu/gpu_present_bridge.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/main.dart';
import 'package:zephyr/page/setting/common/setting_group.dart';
import 'package:zephyr/page/setting/common/setting_ui.dart';
import 'package:zephyr/reader/page_display_source.dart';
import 'package:zephyr/service/ocr/ocr_log.dart';
import 'package:zephyr/service/ocr/ocr_model_downloader.dart';
import 'package:zephyr/service/ocr/ocr_recognizer_profile.dart';
import 'package:zephyr/service/ocr/ocr_service.dart';
import 'package:zephyr/service/ocr/ocr_settings.dart';
import 'package:zephyr/service/ocr/ocr_translate_engine.dart';
import 'package:zephyr/service/ocr/ocr_translator.dart';
import 'package:zephyr/service/ocr/translated_page_cache.dart';
import 'package:zephyr/service/ocr/translated_page_display_mode.dart';
import 'package:zephyr/src/rust/api/ocr.dart';
import 'package:zephyr/widgets/app_log_dialog.dart';
import 'package:zephyr/widgets/fluent_dropdown.dart';
import 'package:zephyr/widgets/popup_panel.dart';
import 'package:zephyr/widgets/toast.dart';
import 'package:zephyr/icons/icons.dart';

/// 漫画翻译（成品页）的**完整**设置正文：端点、推理后端、术语表、权重、缓存、日志。
///
/// 原先它整个长在 `OcrSettingPage` 的 State 里，于是「完整设置」只有一个宿主。
/// 工作台的翻译卡片要能在原地把这些调完（它弹不掉任何路由，跳不出去），
/// 所以把它提出来：设置页 = [SettingPageShell] 套这一份，卡片 = 同一个 widget
/// 换 `scrollable: false`。两边读写的是 `OcrSettings` 那一份 SharedPreferences，
/// 改哪边另一边都收得到（`OcrSettings.changes`）。
class OcrSettingsBody extends StatefulWidget {
  const OcrSettingsBody({super.key, this.scrollable = true});

  /// `true` = 自己带 [ListView]（设置页整页滚）；`false` = 交回外层滚动容器，
  /// 卡片那种「外面已经有一层 ListView」的宿主用这一档。
  final bool scrollable;

  @override
  State<OcrSettingsBody> createState() => _OcrSettingsBodyState();
}

class _OcrSettingsBodyState extends State<OcrSettingsBody> {
  bool _loading = true;
  OcrTranslationConfig _draft = const OcrTranslationConfig(
    baseUrl: '',
    model: '',
  );
  bool _configured = false;
  String _ep = OcrSettings.defaultEp;
  OcrStageEpPlan? _epPlan;
  OcrRecognizerProfile _recognizerProfile =
      OcrSettings.defaultRecognizerProfile;
  bool _cleanBaseTranslationSr = OcrSettings.defaultCleanBaseTranslationSr;
  bool _compactLocalTranslation = false;
  bool _vlmRefineEnabled = OcrSettings.defaultVlmRefineEnabled;
  List<String> _missing = const [];
  int _readyCount = 0;
  int _cacheCount = 0;

  /// 端侧引擎在本机的实际状态（`installed` / `supported` / `unsupported` / `unavailable`）。
  String _appleStatus = 'unavailable';

  /// 成品页显示方式（烘焙 / 叠层）。与控制器读的是同一份 `TranslatedPageDisplayMode`。
  TranslatedPageDisplayChoice _displayChoice =
      TranslatedPageDisplayMode.defaultChoice;

  @override
  void initState() {
    super.initState();
    OcrSettings.changes.addListener(_load);
    OcrModelDownloadController.instance.addListener(_onDownloadChanged);
    _load();
  }

  @override
  void dispose() {
    OcrSettings.changes.removeListener(_load);
    OcrModelDownloadController.instance.removeListener(_onDownloadChanged);
    super.dispose();
  }

  void _onDownloadChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _load() async {
    final recognizerProfile = await OcrSettings.loadRecognizerProfile();
    // Reading a legacy endpoint key can migrate it into shared storage. Run
    // the draft read first so these two reads cannot race that migration.
    final draft = await OcrSettings.loadDraft();
    final results = await Future.wait([
      OcrSettings.loadConfig(),
      OcrSettings.loadEp(),
      OcrCtcModels.status(recognizerProfile),
      TranslatedPageCache.pageCount(),
      TranslatedPageDisplayMode.load(),
      OcrSettings.loadVlmRefineEnabled(),
      OcrSettings.loadCompactLocalTranslation(),
      OcrSettings.loadCleanBaseTranslationSr(),
    ]);
    // 语言包状态要**现问系统**：它在系统设置里会被装/卸，缓存到成员里就会撒谎。
    final appleStatus = await AppleTranslateBackend.status(
      target: draft.targetLanguage,
    );
    if (!mounted) return;
    final status = results[2] as (List<String>, List<String>);
    final ep = results[1] as String;
    setState(() {
      _draft = draft;
      _configured = results[0] != null;
      _ep = ep;
      _epPlan = _resolveEpPlan(ep);
      _recognizerProfile = recognizerProfile;
      _vlmRefineEnabled = results[5] as bool;
      _compactLocalTranslation = results[6] as bool;
      _cleanBaseTranslationSr = results[7] as bool;
      _readyCount = status.$1.length;
      _missing = status.$2;
      _cacheCount = results[3] as int;
      _appleStatus = appleStatus;
      _displayChoice = results[4] as TranslatedPageDisplayChoice;
      _loading = false;
    });
  }

  /// 选端侧时那句提示。**没装**与**这台机器没这条路**要分开说：
  /// 前者是「去系统设置装语言包」（app 连替你点一下的 API 都没有），
  /// 后者是该平台压根没这个引擎 —— 混成一句会让人在 Windows 上找那个不存在的开关。
  String? get _appleNoteText {
    if (_draft.engine != OcrTranslateEngine.appleOnDevice) return null;
    return switch (_appleStatus) {
      'installed' => t.ocr.engineAppleInstalled,
      'supported' => t.ocr.engineAppleMissing,
      'unsupported' => t.ocr.engineAppleUnsupportedPair,
      _ => t.ocr.engineAppleUnavailable,
    };
  }

  /// 本机三段落点（Rust 侧 `ocr_core::stage_ep_plan`，与冒烟页回报实际值同一把尺子）。
  ///
  /// 拿不到时返回 null —— 这一行只是说明，宁可不说，也不该把整页拖垮，
  /// 更不该在不知道的情况下替构建许一个「能用」。
  static OcrStageEpPlan? _resolveEpPlan(String ep) {
    try {
      return ocrStageEpPlan(ep: ep);
    } catch (_) {
      return null;
    }
  }

  Future<void> _save(OcrTranslationConfig next) async {
    await OcrSettings.saveConfig(next);
    if (!mounted) return;
    showSuccessToast(t.ocr.saved);
  }

  /// 一行一个字段：点开弹窗改，改完立刻落盘。交互与代理地址同形
  /// （`setting/global/widgets.dart:91`），不再造第二种。
  Future<void> _edit({
    required String label,
    required String hint,
    required String value,
    String? subtitle,
    bool multiline = false,
    bool obscure = false,
    required void Function(String result) apply,
  }) async {
    final result = await showPopupPanel<String>(
      presentation: PopupPresentation.relative,
      context: context,
      builder: (context) {
        var input = value;
        return PopupPanel(
          title: Text(label),
          content: SizedBox(
            width: 420,
            child: TextFormField(
              initialValue: value,
              autofocus: true,
              maxLines: multiline ? 6 : 1,
              obscureText: obscure,
              decoration: InputDecoration(hintText: hint, helperText: subtitle),
              onChanged: (v) => input = multiline ? v : v.trim(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(t.common.cancel),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, input),
              child: Text(t.common.ok),
            ),
          ],
        );
      },
    );
    if (result == null || result == value) return;
    apply(result);
  }

  Future<void> _download() async {
    final downloader = OcrModelDownloadController.instance;
    final skipInpaint = await OcrSettings.loadSkipInpaint();
    final ok = await downloader.start(
      profile: _recognizerProfile,
      withInpaint: !skipInpaint,
      sourceLabel: 'OCR 设置页',
    );
    if (!mounted) return;
    if (ok) {
      showSuccessToast(t.ocr.downloadDone);
    } else if (downloader.lastError != null) {
      logger.e('OCR 权重下载失败: ${downloader.lastError}');
      showErrorToast('${t.ocr.downloadFailed}: ${downloader.lastError}');
    }
    await _load();
  }

  Future<void> _clearCache() async {
    final confirmed = await showPopupPanel<bool>(
      context: context,
      presentation: PopupPresentation.modal,
      builder: (context) => PopupPanel(
        title: Text(t.ocr.clearCache),
        content: Text(t.ocr.clearCacheSubtitle),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(t.common.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(t.common.delete),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await TranslatedPageCache.clearAll();
    if (!mounted) return;
    showSuccessToast(t.ocr.cacheCleared);
    await _load();
  }

  /// 需要端点配置的档（云端 / 混元）才画 URL / 模型 / key。
  /// 选端侧时整块收起来 —— 留着会让用户以为「填了也生效」。
  bool get _endpointOnly => _draft.engine.requiresEndpoint;

  /// 术语表只在生效的档里可编辑；Apple 档换成一句「这一档不生效」的说明。
  bool get _glossaryApplies => _draft.engine.glossaryApplies;

  /// 混元那一档要把本机服务怎么起来写明白：它不是「填个 URL」就完事。
  /// 少了这行，用户只会看到一个连不上的错。
  String? get _engineHintText => switch (_draft.engine) {
    OcrTranslateEngine.hyMt2Local => t.ocr.engineHunyuanHint,
    _ => null,
  };

  String _engineLabel(OcrTranslateEngine e) => OcrSettings.engineChoices
      .firstWhere(
        (c) => c.$1 == e,
        orElse: () => (OcrSettings.defaultEngine, OcrSettings.defaultEngine.id),
      )
      .$2;

  String _epLabel(String ep) => OcrSettings.epChoices
      .firstWhere((c) => c.$1 == ep, orElse: () => OcrSettings.epChoices.first)
      .$2;

  String _recognizerProfileLabel(OcrRecognizerProfile profile) => OcrSettings
      .recognizerProfileChoices
      .firstWhere(
        (c) => c.$1 == profile,
        orElse: () => OcrSettings.recognizerProfileChoices.last,
      )
      .$2;

  /// 两档的中文说法。**只有这一处**把它们翻成人话 ——
  /// 裁决那边读的是枚举，这里读的是同一份枚举，不会各说各的。
  String _displayLabel(TranslatedPageDisplayChoice choice) => switch (choice) {
    TranslatedPageDisplayChoice.baked => t.ocr.displayBaked,
    TranslatedPageDisplayChoice.overlay => t.ocr.displayOverlay,
  };

  /// 「本机各段会用哪条」。同一个 EP 同时作用于三段，所以三段要么都有落点、
  /// 要么都没有 —— 只要有一段空着，就是本平台构建没注册这条 EP，
  /// 如实说「选了会在开始分析时报错」，而不是显示成一条跑得起来的 EP。
  String _epPlanText(OcrStageEpPlan plan) => switch (plan) {
    OcrStageEpPlan(
      detect: final String detect,
      recognize: final String recognize,
      inpaint: final String inpaint,
    ) =>
      t.ocr.epPlan(detect: detect, recognize: recognize, inpaint: inpaint),
    _ => t.ocr.epPlanUnsupported(ep: _ep),
  };

  /// 术语表不整段铺开：只显示第一条，多了省略 —— 这行的高度是固定的。
  String get _glossarySummary {
    final first = _draft.glossary
        .split('\n')
        .map((l) => l.trim())
        .firstWhere((l) => l.isNotEmpty, orElse: () => '');
    return first.isEmpty ? '-' : first;
  }

  Widget _tile({
    required Glyph icon,
    required String label,
    required String value,
    String? subtitle,
    VoidCallback? onTap,
  }) => ListTile(
    leading: GlyphIcon(icon),
    title: Text(label),
    subtitle: Text(
      subtitle == null ? value : '$value\n$subtitle',
      maxLines: subtitle == null ? 1 : 2,
      overflow: TextOverflow.ellipsis,
    ),
    trailing: const GlyphIcon(AppGlyphs.chevronForward),
    onTap: onTap,
  );

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const SizedBox(
        height: 48,
        child: Center(
          child: SizedBox(
            width: 24,
            height: 24,
            child: M3ELoadingIndicator(size: 24),
          ),
        ),
      );
    }

    final children = <Widget>[
      SettingSectionCard(
        title: t.ocr.endpointSection,
        icon: AppGlyphs.split,
        children: [
          ListTile(
            leading: const GlyphIcon(AppGlyphs.split),
            title: Text(t.ocr.engine),
            subtitle: Text(t.ocr.engineSubtitle),
            trailing: FluentDropdown<String>(
              value: _draft.engine.id,
              displayValue: _engineLabel(_draft.engine),
              items: {
                for (final c in OcrSettings.engineChoices)
                  if (c.$1.availableHere) c.$1.id: c.$2,
              },
              onChanged: (id) async {
                final e = OcrTranslateEngine.fromId(id);
                await _save(_draft.copyWith(engine: e));
              },
            ),
          ),
          if (_engineHintText case final hint?)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: SelectableText(
                hint,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          if (_appleNoteText case final note?)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(note, style: Theme.of(context).textTheme.bodySmall),
            ),
          if (!_configured)
            ListTile(
              leading: const GlyphIcon(AppGlyphs.info),
              title: Text(t.ocr.notConfigured),
            ),
          if (_endpointOnly) ...[
            _tile(
              icon: AppGlyphs.link,
              label: t.ocr.baseUrl,
              value: _draft.baseUrl.isEmpty
                  ? t.ocr.baseUrlNone
                  : _draft.baseUrl,
              onTap: () => _edit(
                label: t.ocr.baseUrl,
                hint: t.ocr.baseUrlHint,
                value: _draft.baseUrl,
                apply: (v) => _save(_draft.copyWith(baseUrl: v)),
              ),
            ),
            _tile(
              icon: AppGlyphs.sparkle,
              label: t.ocr.model,
              value: _draft.model.isEmpty ? '-' : _draft.model,
              onTap: () => _edit(
                label: t.ocr.model,
                hint: t.ocr.modelHint,
                value: _draft.model,
                apply: (v) => _save(_draft.copyWith(model: v)),
              ),
            ),
            _tile(
              icon: AppGlyphs.key,
              label: t.ocr.apiKey,
              value: _draft.apiKey.isEmpty ? '-' : '••••••',
              subtitle: t.ocr.apiKeySubtitle,
              onTap: () => _edit(
                label: t.ocr.apiKey,
                hint: 'sk-...',
                value: _draft.apiKey,
                subtitle: t.ocr.apiKeySubtitle,
                obscure: true,
                apply: (v) => _save(_draft.copyWith(apiKey: v)),
              ),
            ),
          ],
          _tile(
            icon: AppGlyphs.translate,
            label: t.ocr.targetLanguage,
            value: _draft.targetLanguage,
            onTap: () => _edit(
              label: t.ocr.targetLanguage,
              hint: 'zh-Hans / en / ja',
              value: _draft.targetLanguage,
              apply: (v) => _save(_draft.copyWith(targetLanguage: v)),
            ),
          ),
          if (_glossaryApplies)
            _tile(
              icon: AppGlyphs.book,
              label: t.ocr.glossary,
              value: _glossarySummary,
              subtitle: t.ocr.glossarySubtitle,
              onTap: () => _edit(
                label: t.ocr.glossary,
                hint: t.ocr.glossaryHint,
                value: _draft.glossary,
                subtitle: t.ocr.glossarySubtitle,
                multiline: true,
                apply: (v) => _save(_draft.copyWith(glossary: v)),
              ),
            )
          else
            ListTile(
              leading: const GlyphIcon(AppGlyphs.book),
              title: Text(t.ocr.glossary),
              subtitle: Text(t.ocr.glossaryIgnoredOnApple),
            ),
        ],
      ),
      SettingSectionCard(
        title: t.ocr.epSection,
        icon: AppGlyphs.storage,
        children: [
          ListTile(
            leading: const GlyphIcon(AppGlyphs.storage),
            title: Text(t.ocr.ep),
            subtitle: Text(t.ocr.epSubtitle),
            trailing: FluentDropdown<String>(
              value: _ep,
              displayValue: _epLabel(_ep),
              items: {for (final c in OcrSettings.epChoices) c.$1: c.$2},
              onChanged: (ep) async {
                await OcrSettings.saveEp(ep);
                if (mounted) await _load();
              },
            ),
          ),
          if (_epPlan case final plan?)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(
                _epPlanText(plan),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
        ],
      ),
      SettingSectionCard(
        title: t.ocr.displaySection,
        icon: AppGlyphs.layers,
        children: [
          if (GpuPresentBridge.isPlatformSupported)
            SettingGroup.switchTile(
              leading: const GlyphIcon(AppGlyphs.layers),
              title: Text(t.ocr.compactLocalTranslation),
              subtitle: Text(
                t.ocr.compactLocalTranslationSubtitle(
                  pixels: OcrSettings.compactLocalTranslationMaxSide,
                ),
              ),
              value: _compactLocalTranslation,
              onChanged: OcrSettings.saveCompactLocalTranslation,
            ),
          if (GpuPresentBridge.isPlatformSupported)
            SettingGroup.switchTile(
              leading: const GlyphIcon(AppGlyphs.layers),
              title: Text(t.ocr.cleanBaseTranslationSr),
              subtitle: Text(t.ocr.cleanBaseTranslationSrSubtitle),
              value: _cleanBaseTranslationSr,
              onChanged: OcrSettings.saveCleanBaseTranslationSr,
            ),
          ListTile(
            leading: const GlyphIcon(AppGlyphs.layers),
            title: Text(t.ocr.displayChoice),
            subtitle: Text(t.ocr.displayChoiceSubtitle),
            trailing: FluentDropdown<String>(
              value: _displayChoice.name,
              displayValue: _displayLabel(_displayChoice),
              items: {
                for (final c in TranslatedPageDisplayChoice.values)
                  c.name: _displayLabel(c),
              },
              onChanged: (name) async {
                final next = TranslatedPageDisplayChoice.values.firstWhere(
                  (c) => c.name == name,
                );
                await TranslatedPageDisplayMode.save(next);
                if (!mounted) return;
                setState(() => _displayChoice = next);
                showSuccessToast(t.ocr.saved);
              },
            ),
          ),
          if (_displayChoice == TranslatedPageDisplayChoice.overlay)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: SelectableText(
                t.ocr.displayOverlayHint,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
        ],
      ),
      SettingSectionCard(
        title: t.ocr.modelSection,
        icon: AppGlyphs.download,
        children: [
          ListTile(
            leading: const GlyphIcon(AppGlyphs.sparkle),
            title: const Text('识别器档位'),
            subtitle: const Text('轻量 CTC 体积小、内存低，适合 16 GB 机器；切档后缓存自动隔离'),
            trailing: FluentDropdown<String>(
              value: _recognizerProfile.id,
              displayValue: _recognizerProfileLabel(_recognizerProfile),
              items: {
                for (final c in OcrSettings.recognizerProfileChoices)
                  c.$1.id: c.$2,
              },
              onChanged: (id) async {
                final next = OcrRecognizerProfile.fromId(id);
                if (next == _recognizerProfile) return;
                OcrService.instance.releaseSessions();
                await OcrSettings.saveRecognizerProfile(next);
                if (!mounted) return;
                await _load();
                if (mounted) showSuccessToast(t.ocr.saved);
              },
            ),
          ),
          Builder(
            builder: (context) {
              final downloader = OcrModelDownloadController.instance;
              final isDownloading = downloader.isDownloading;
              final progress = downloader.progress;
              return ListTile(
                leading: const GlyphIcon(AppGlyphs.download),
                title: Text(
                  _missing.isEmpty
                      ? t.ocr.weightsReady(count: _readyCount)
                      : t.ocr.weightsMissing(missing: _missing.join('、')),
                ),
                subtitle: isDownloading
                    ? M3EProgressIndicator.linear(
                        value: progress <= 0 ? null : progress,
                      )
                    : null,
                trailing: TextButton(
                  onPressed: isDownloading ? null : _download,
                  child: Text(
                    isDownloading
                        ? '${t.ocr.downloading} ${downloader.progressPercent}%'
                        : t.ocr.download,
                  ),
                ),
              );
            },
          ),
          SettingGroup.switchTile(
            leading: const GlyphIcon(AppGlyphs.eye),
            title: const Text('低置信度 VLM 视觉精修'),
            subtitle: const Text('仅对截断或可疑乱码块裁图送多模态端点重读，带防幻觉与磁盘缓存'),
            value: _vlmRefineEnabled,
            onChanged: (value) async {
              await OcrSettings.saveVlmRefineEnabled(value);
              if (!mounted) return;
              setState(() => _vlmRefineEnabled = value);
              showSuccessToast(t.ocr.saved);
            },
          ),
        ],
      ),
      SettingSectionCard(
        title: t.ocr.cacheSection,
        icon: AppGlyphs.broom,
        children: [
          ListTile(
            leading: const GlyphIcon(AppGlyphs.broom),
            title: Text(t.ocr.clearCache),
            subtitle: Text(
              _cacheCount == 0
                  ? t.ocr.cacheEmpty
                  : '${t.ocr.cacheCount(count: _cacheCount)}；${t.ocr.clearCacheSubtitle}',
            ),
            trailing: TextButton(
              onPressed: _cacheCount == 0 ? null : _clearCache,
              child: Text(t.common.delete),
            ),
          ),
          ListTile(
            leading: const GlyphIcon(AppGlyphs.touch),
            title: Text(t.ocr.readerHint),
          ),
        ],
      ),
      SettingSectionCard(
        title: t.ocr.logSection,
        icon: AppGlyphs.article,
        children: [
          ListTile(
            leading: const GlyphIcon(AppGlyphs.article),
            title: Text(t.ocr.viewLog),
            subtitle: Text(t.ocr.logHint),
            trailing: TextButton(
              onPressed: () => showAppLogDialog(
                context,
                log: OcrLog.log,
                title: t.ocr.logDialogTitle,
                emptyText: t.ocr.logEmpty,
                copyLabel: t.ocr.copyLog,
                copiedToast: t.ocr.logCopied,
                openLabel: t.ocr.openLogLocation,
                closeLabel: t.common.close,
              ),
              child: Text(t.ocr.viewLog),
            ),
          ),
        ],
      ),
      const SizedBox(height: 32),
    ];

    if (!widget.scrollable) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      );
    }
    return ListView(padding: kSettingPagePadding, children: children);
  }
}
