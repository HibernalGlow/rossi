import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/icons/icons.dart';
import 'package:zephyr/page/comic_read/widgets/settings/reader_settings_primitives.dart';
import 'package:zephyr/page/setting/ocr/ocr_settings_body.dart';
import 'package:zephyr/service/ocr/ocr_log.dart';
import 'package:zephyr/service/ocr/ocr_model_downloader.dart';
import 'package:zephyr/service/ocr/ocr_models.dart';
import 'package:zephyr/service/ocr/ocr_recognizer_profile.dart';
import 'package:zephyr/service/ocr/ocr_settings.dart';
import 'package:zephyr/service/ocr/ocr_translate_engine.dart';
import 'package:zephyr/service/ocr/ocr_translator.dart';
import 'package:zephyr/service/ocr/translated_page_cache.dart';
import 'package:zephyr/util/context/context_extensions.dart';
import 'package:zephyr/widgets/app_log_dialog.dart';
import 'package:zephyr/widgets/expressive/expressive_blob.dart';
import 'package:zephyr/widgets/expressive/expressive_shape.dart';
import 'package:zephyr/widgets/popup_panel.dart';
import 'package:zephyr/widgets/toast.dart';
import 'package:zephyr/workspace/widgets/cards/expressive_widgets.dart';

import 'package:venire_design_system/venire_design_system.dart' show M3ELoadingIndicator, M3EProgressIndicator;

/// 阅读时真会去拨的那几颗翻译开关，加一颗按页自动译 —— 面板与卡片共用的一份实现。
///
/// # 端点地址与 API Key 走 [onOpenFullSettings] 这一条缝
///
/// 那几样是「装机时填一次」的配置，而且是长文本与密钥。阅读设置面板里**不摆**，
/// 只给一条跳到完整设置页的出口（这就是 [onOpenFullSettings] 的用途）；
/// 工作台卡片没有「跳出去」这个动作可依赖 —— 它弹不掉任何路由，
/// 所以传 null 时改成就地展开 [OcrSettingsBody]，在卡片里直接调完。
///
/// # 这一节在移动端不出现
///
/// 见 `ocrSupportedHere`：Android / iOS 是 ADR-0018 §决定 6 的**排除项**，
/// 不是待办 —— 那两端的 `ort` 没注册加速器 EP，识别模型还是 fp32 的 441 MB。
class TranslateSettingsSection extends StatefulWidget {
  const TranslateSettingsSection({
    super.key,
    this.onOpenFullSettings,
    this.showTitle = true,
  });

  /// `false` = 不画本节标题行（控制面板那张卡自己的标题已经是这句话）。
  final bool showTitle;

  /// 非 null = 画一条「去完整设置页」的出口并调它；null = 就地展开完整设置。
  final VoidCallback? onOpenFullSettings;

  @override
  State<TranslateSettingsSection> createState() =>
      TranslateSettingsSectionState();
}

class TranslateSettingsSectionState extends State<TranslateSettingsSection> {
  bool _loading = true;
  bool _fullExpanded = false;
  OcrTranslationConfig _draft = const OcrTranslationConfig(
    baseUrl: '',
    model: '',
  );
  String _ep = OcrSettings.defaultEp;
  bool _autoTranslate = false;
  bool _skipInpaint = OcrSettings.defaultSkipInpaint;
  OcrRecognizerProfile _profile = OcrSettings.defaultRecognizerProfile;
  List<String> _readyWeights = const <String>[];
  List<String> _missingWeights = const <String>[];
  int _cacheCount = 0;

  /// 目标语言常用档。存进来的值不在这里时也会被并进下拉 ——
  /// 否则用户填过的语言在列表里找不到，一改就等于悄悄换掉了。
  static const List<String> _commonTargetLanguages = <String>[
    'zh-Hans',
    'zh-Hant',
    'en',
    'ja',
    'ko',
  ];

  @override
  void initState() {
    super.initState();
    unawaited(_load());
    // 完整设置页那边改了同一份配置，这一节得跟着变，别两处各说各话。
    OcrSettings.changes.addListener(_onSettingsChanged);
    OcrModelDownloadController.instance.addListener(_onDownloadChanged);
  }

  @override
  void dispose() {
    OcrSettings.changes.removeListener(_onSettingsChanged);
    OcrModelDownloadController.instance.removeListener(_onDownloadChanged);
    super.dispose();
  }

  void _onSettingsChanged() {
    if (mounted) unawaited(_load());
  }

  void _onDownloadChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _load() async {
    try {
      final draft = await OcrSettings.loadDraft();
      final ep = await OcrSettings.loadEp();
      final auto = await OcrSettings.loadAutoTranslatePage();
      final skipInpaint = await OcrSettings.loadSkipInpaint();
      final profile = await OcrSettings.loadRecognizerProfile();
      final (ready, rawMissing) = await OcrCtcModels.status(profile);
      final missing = skipInpaint
          ? rawMissing.where((f) => f != OcrModels.inpaintFile).toList(growable: false)
          : rawMissing;
      final count = await TranslatedPageCache.pageCount();
      if (!mounted) return;
      setState(() {
        _draft = draft;
        _ep = ep;
        _autoTranslate = auto;
        _skipInpaint = skipInpaint;
        _profile = profile;
        _readyWeights = ready;
        _missingWeights = missing;
        _cacheCount = count;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// 改**一个**字段也要整份写回：[OcrSettings.saveConfig] 存的是整个配置对象，
  /// 只带改动那一项会把接口地址、模型名、Key、术语表一起清空。
  Future<void> _patch({
    String? targetLanguage,
    OcrTranslateEngine? engine,
  }) async {
    final next = _draft.copyWith(
      targetLanguage: targetLanguage ?? _draft.targetLanguage,
      engine: engine ?? _draft.engine,
    );
    setState(() => _draft = next);
    await OcrSettings.saveConfig(next);
  }

  Future<void> _setAutoTranslate(bool value) async {
    setState(() => _autoTranslate = value);
    await OcrSettings.saveAutoTranslatePage(value);
  }

  Future<void> _setSkipInpaint(bool value) async {
    setState(() => _skipInpaint = value);
    await OcrSettings.saveSkipInpaint(value);
  }

  Future<void> _setEp(String value) async {
    setState(() => _ep = value);
    await OcrSettings.saveEp(value);
  }

  Future<void> _download() async {
    final downloader = OcrModelDownloadController.instance;
    final ok = await downloader.start(
      profile: _profile,
      withInpaint: !_skipInpaint,
      sourceLabel: '阅读器设置',
    );
    if (!mounted) return;
    if (ok) {
      showSuccessToast(t.ocr.downloadDone);
    } else if (downloader.lastError != null) {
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

  String _engineLabel(OcrTranslateEngine engine) => OcrSettings.engineChoices
      .firstWhere(
        (c) => c.$1 == engine,
        orElse: () => (OcrSettings.defaultEngine, engine.id),
      )
      .$2;

  String _epLabel(String ep) => OcrSettings.epChoices
      .firstWhere((c) => c.$1 == ep, orElse: () => OcrSettings.epChoices.first)
      .$2;

  /// 出口那一行：面板里是「跳去完整设置页」，卡片里是「就地展开」。
  Widget _fullSettingsRow({required bool endpointMissing}) {
    final colorScheme = context.theme.colorScheme;
    final inline = widget.onOpenFullSettings == null;
    final expanded = inline && _fullExpanded;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ExpressivePatchBackdrop(
          seed: expressiveBlobSeed('ocr_endpoint_full_settings'),
          tone: endpointMissing
              ? ExpressiveTone.warning
              : ExpressiveTone.sunken,
          active: expanded,
          intensity: 0.9,
          borderRadius: expressiveCornerMd,
          child: ListTile(
            dense: true,
            visualDensity: VisualDensity.compact,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 4,
            ),
            leading: ExpressiveShapeBadge(
              icon: endpointMissing ? AppGlyphs.error : AppGlyphs.sliders,
              shape: endpointMissing
                  ? ExpressiveButtonShape.softBurst
                  : ExpressiveButtonShape.cookie7Sided,
              size: 36,
              glyphSize: 18,
              tone: endpointMissing
                  ? ExpressiveTone.warning
                  : ExpressiveTone.primary,
              active: expanded,
            ),
            title: Text(
              t.ocr.endpointSection,
              style: context.theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            subtitle: Text(
              endpointMissing
                  ? '${t.ocr.notConfigured} · ${t.ocr.baseUrlHint}'
                  : '${_draft.baseUrl.isEmpty ? t.ocr.baseUrlNone : _draft.baseUrl}\n'
                        '${_draft.model}',
              style: context.theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            trailing: GlyphIcon(
              inline
                  ? (expanded ? AppGlyphs.chevronUp : AppGlyphs.chevronDown)
                  : AppGlyphs.chevronForward,
            ),
            onTap: inline
                ? () => setState(() => _fullExpanded = !expanded)
                : widget.onOpenFullSettings,
          ),
        ),
        if (inline)
          SettingsAnimatedCollapse(
            showDivider: false,
            isExpanded: expanded,
            child: const Padding(
              padding: EdgeInsets.fromLTRB(4, 6, 4, 8),
              child: OcrSettingsBody(scrollable: false),
            ),
          ),
      ],
    );
  }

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
    // 端侧那档不要端点，所以「缺配置」只在需要端点的档上才成立。
    final endpointMissing =
        _draft.engine.requiresEndpoint &&
        (_draft.baseUrl.trim().isEmpty || _draft.model.trim().isEmpty);
    final weightReady = _missingWeights.isEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ExpressiveHeroBanner(
          seed: expressiveBlobSeed('translate_overview_banner'),
          icon: AppGlyphs.translate,
          shape: ExpressiveButtonShape.puffyDiamond,
          tone: _autoTranslate
              ? ExpressiveTone.primary
              : ExpressiveTone.secondary,
          active: _autoTranslate,
          title: _autoTranslate
              ? t.reader.autoTranslateEnabled
              : t.reader.onDemandTranslateOcr,
          subtitle: _draft.engine.requiresEndpoint
              ? t.reader.translateCloudEndpointNow
              : t.reader.translateOnDeviceNow,
          pills: [
            ExpressiveStatusPill(
              text: _engineLabel(_draft.engine),
              icon: _draft.engine.requiresEndpoint
                  ? AppGlyphs.cloud
                  : AppGlyphs.bolt,
              dot: false,
              compact: true,
              tone: ExpressiveTone.primary,
            ),
            ExpressiveStatusPill(
              text: t.reader.targetLanguageLabel(lang: _draft.targetLanguage),
              icon: AppGlyphs.language,
              dot: false,
              compact: true,
              tone: ExpressiveTone.tertiary,
            ),
            ExpressiveStatusPill(
              text: weightReady
                  ? t.reader.ocrWeightsReady
                  : '缺 ${_missingWeights.length} 项权重',
              icon: weightReady ? AppGlyphs.checkCircle : AppGlyphs.warning,
              dot: false,
              compact: true,
              tone: weightReady
                  ? ExpressiveTone.secondary
                  : ExpressiveTone.warning,
            ),
            if (_cacheCount > 0)
              ExpressiveStatusPill(
                text: t.reader.cachedPages(count: _cacheCount),
                icon: AppGlyphs.box,
                dot: false,
                compact: true,
                tone: ExpressiveTone.neutral,
              ),
          ],
        ),
        const SizedBox(height: 12),
        SettingsSection(
          title: t.ocr.title,
          icon: AppGlyphs.translate,
          showTitle: widget.showTitle,
          children: [
            SettingsCardGroup(
              seed: expressiveBlobSeed('translate_core_group'),
              children: [
                // 翻到新的一页就自动出译文页。默认关：一页要十几秒，
                // 打开等于把「往后每一页都得等」变成默认状态。
                SettingsSwitchTile(
                  title: t.ocr.autoTranslatePage,
                  subtitle: t.ocr.autoTranslatePageSubtitle,
                  icon: AppGlyphs.bolt,
                  badgeShape: ExpressiveButtonShape.sunny,
                  badgeTone: ExpressiveTone.primary,
                  value: _autoTranslate,
                  onChanged: _setAutoTranslate,
                ),
                SettingsSwitchTile(
                  title: '轻量覆盖（跳过 LaMa 擦字）',
                  subtitle: '仅检测识别并叠层覆盖译文，省去 ~206 MB 模型与 CPU 擦字耗时（移动端默认开启）',
                  icon: AppGlyphs.layers,
                  badgeShape: ExpressiveButtonShape.clover4Leaf,
                  badgeTone: ExpressiveTone.secondary,
                  value: _skipInpaint,
                  onChanged: _setSkipInpaint,
                ),
                SettingsDropdownTile<OcrTranslateEngine>(
                  title: t.ocr.engine,
                  subtitle: t.ocr.engineSubtitle,
                  icon: AppGlyphs.rocket,
                  badgeShape: ExpressiveButtonShape.clover4Leaf,
                  badgeTone: ExpressiveTone.secondary,
                  value: _draft.engine,
                  values: [
                    for (final choice in OcrSettings.engineChoices)
                      if (choice.$1.availableHere) choice.$1,
                  ],
                  labelOf: _engineLabel,
                  onChanged: (engine) => _patch(engine: engine),
                ),
                SettingsDropdownTile<String>(
                  title: t.ocr.targetLanguage,
                  icon: AppGlyphs.language,
                  badgeShape: ExpressiveButtonShape.puffyDiamond,
                  badgeTone: ExpressiveTone.tertiary,
                  value: _draft.targetLanguage,
                  values: <String>{
                    _draft.targetLanguage,
                    for (final code in _commonTargetLanguages) code,
                  }.toList(),
                  onChanged: (value) => _patch(targetLanguage: value),
                ),
                SettingsDropdownTile<String>(
                  title: t.ocr.ep,
                  subtitle: t.ocr.epSubtitle,
                  icon: AppGlyphs.cpu,
                  badgeShape: ExpressiveButtonShape.cookie7Sided,
                  badgeTone: ExpressiveTone.primary,
                  value: _ep,
                  values: [
                    for (final choice in OcrSettings.epChoices) choice.$1,
                  ],
                  labelOf: _epLabel,
                  onChanged: _setEp,
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 16),
        SettingsSection(
          title: t.ocr.modelSection,
          icon: AppGlyphs.download,
          children: [
            SettingsCardGroup(
              seed: expressiveBlobSeed('translate_model_group'),
              children: [
                Builder(
                  builder: (context) {
                    final downloader = OcrModelDownloadController.instance;
                    final isDownloading = downloader.isDownloading;
                    final progress = downloader.progress;
                    return SettingsActionTile(
                      title: weightReady
                          ? t.ocr.weightsReady(count: _readyWeights.length)
                          : t.ocr.weightsMissing(
                              missing: _missingWeights.join('、'),
                            ),
                      subtitle: isDownloading
                          ? '${downloader.currentFile.isNotEmpty ? downloader.currentFile : '正在下载'}（${downloader.progressPercent}%）'
                          : t.ocr.clearCacheSubtitle,
                      icon: weightReady
                          ? AppGlyphs.checkCircle
                          : AppGlyphs.download,
                      badgeTone: weightReady
                          ? ExpressiveTone.primary
                          : ExpressiveTone.warning,
                      enabled: !isDownloading,
                      trailing: isDownloading
                          ? SizedBox(
                              width: 96,
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(999),
                                child: M3EProgressIndicator.linear(
                                  value: progress <= 0 ? null : progress,
                                  strokeWidth: 4,
                                ),
                              ),
                            )
                          : FilledButton.tonal(
                              onPressed: _download,
                              style: FilledButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                                shape: const StadiumBorder(),
                              ),
                              child: Text(t.ocr.download),
                            ),
                    );
                  },
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, constraints) {
            final cacheSection = SettingsSection(
              title: t.ocr.cacheSection,
              icon: AppGlyphs.box,
              children: [
                SettingsCardGroup(
                  seed: expressiveBlobSeed('translate_cache_group'),
                  children: [
                    SettingsActionTile(
                      title: _cacheCount > 0
                          ? t.ocr.cacheCount(count: _cacheCount)
                          : t.ocr.cacheEmpty,
                      subtitle: t.ocr.clearCacheSubtitle,
                      icon: AppGlyphs.box,
                      badgeTone: ExpressiveTone.secondary,
                      enabled: _cacheCount > 0,
                      trailing: TextButton(
                        onPressed: _cacheCount > 0 ? _clearCache : null,
                        child: Text(t.ocr.clearCache),
                      ),
                    ),
                  ],
                ),
              ],
            );
            final logSection = SettingsSection(
              title: t.ocr.logSection,
              icon: AppGlyphs.article,
              children: [
                SettingsCardGroup(
                  seed: expressiveBlobSeed('translate_log_group'),
                  children: [
                    SettingsActionTile(
                      title: t.ocr.viewLog,
                      subtitle: t.ocr.logHint,
                      icon: AppGlyphs.article,
                      badgeTone: ExpressiveTone.tertiary,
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
              ],
            );
            if (constraints.maxWidth >= 520) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: cacheSection),
                  const SizedBox(width: 12),
                  Expanded(child: logSection),
                ],
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [cacheSection, const SizedBox(height: 16), logSection],
            );
          },
        ),
        const SizedBox(height: 16),
        _fullSettingsRow(endpointMissing: endpointMissing),
      ],
    );
  }
}
