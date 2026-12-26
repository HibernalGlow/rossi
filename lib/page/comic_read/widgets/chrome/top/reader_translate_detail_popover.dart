import 'dart:async';

import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';
import 'package:venire_design_system/venire_design_system.dart'
    show
        ConnectedButtonGroup,
        ConnectedButtonItem,
        ConnectedButtonSize,
        ConnectedButtonStyle,
        M3ELoadingIndicator,
        VenireMotionScope,
        VenireSwipeToggleCapsule;
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/icons/icons.dart';
import 'package:zephyr/reader/chapter_pre_translate_controller.dart';
import 'package:zephyr/reader/page_source.dart';
import 'package:zephyr/reader/translated_page_controller.dart';
import 'package:zephyr/reader/translated_page_status.dart';
import 'package:zephyr/service/ocr/ocr_model_downloader.dart';
import 'package:zephyr/service/ocr/ocr_models.dart';
import 'package:zephyr/service/ocr/ocr_recognizer_profile.dart';
import 'package:zephyr/service/ocr/ocr_settings.dart';
import 'package:zephyr/service/ocr/ocr_translate_engine.dart';
import 'package:zephyr/service/ocr/translated_page_builder.dart';
import 'package:zephyr/service/ocr/translated_page_cache.dart';
import 'package:zephyr/widgets/navigation/navigation_shape.dart' show AppShape;
import 'package:zephyr/widgets/common_popup.dart';
import 'package:zephyr/widgets/toast.dart';

part 'reader_translate_toolbar_chip.dart';
part 'reader_translate_detail_cards.dart';

/// 顶栏译文芯片点击后展开的 Material 3 Expressive 详情浮层（对齐超分详情面板）。
///
/// 采用限高可滚动的紧凑 Bento 卡片结构，集中呈现：
/// 1. 状态头卡（当前页译文状态 / 引擎 / 模式）
/// 2. OCR 权重下载卡片（缺权重 / 下载中 / 失败时展示，支持一键下载或下载并翻译，与 Rossi 设置共用状态）
/// 3. 分阶段预处理卡片（当前页 OCR / 擦字 / 翻译缓存命中状态 + 目标阶段切换）
/// 4. 整章预翻译队列卡片（进度条、完成/失败计数、开始/暂停/续跑/重试失败/停止）
/// 5. 快捷操作条（翻页自动译、跳过擦字轻量覆盖、本页译文开关/编辑）
class ReaderTranslateDetailPopover extends StatefulWidget {
  const ReaderTranslateDetailPopover({
    super.key,
    required this.currentIndex,
    required this.totalPages,
    required this.state,
    required this.display,
    required this.source,
    required this.isOnline,
    required this.onToggleCurrentPage,
    this.onShowTranslatedPage,
    this.cacheScope,
    this.inputReady = true,
    this.onEditTranslation,
    this.downloadController,
    this.stateListenable,
    this.stateBuilder,
    this.displayBuilder,
  });

  final int currentIndex;
  final int totalPages;
  final TranslatedPageChipState state;
  final TranslatedPageDisplay display;
  final PageSource source;
  final bool isOnline;
  final String? cacheScope;
  final bool inputReady;
  final Future<void> Function() onToggleCurrentPage;
  final Future<void> Function(int pageIndex)? onShowTranslatedPage;
  final VoidCallback? onEditTranslation;
  final OcrModelDownloadController? downloadController;
  final Listenable? stateListenable;
  final TranslatedPageChipState Function()? stateBuilder;
  final TranslatedPageDisplay Function()? displayBuilder;

  @override
  State<ReaderTranslateDetailPopover> createState() =>
      _ReaderTranslateDetailPopoverState();
}

class _ReaderTranslateDetailPopoverState
    extends State<ReaderTranslateDetailPopover> {
  bool _autoTranslate = OcrSettings.defaultAutoTranslatePage;
  bool _skipInpaint = OcrSettings.defaultSkipInpaint;
  OcrRecognizerProfile _profile = OcrSettings.defaultRecognizerProfile;
  List<String> _missingWeights = const <String>[];
  bool _weightsChecked = false;
  String _engineLabel = '未配置';
  String _targetLang = OcrSettings.defaultTargetLanguage;
  bool _hasOcr = false;
  bool _hasInpaint = false;
  bool _hasTranslation = false;

  OcrModelDownloadController get _downloader =>
      widget.downloadController ?? OcrModelDownloadController.instance;

  @override
  void initState() {
    super.initState();
    OcrSettings.changes.addListener(_onExternalChange);
    TranslatedPageController.instance.addListener(_onExternalChange);
    ChapterPreTranslateController.instance.addListener(_onExternalChange);
    _downloader.addListener(_onExternalChange);
    unawaited(_refreshTelemetry());
  }

  @override
  void dispose() {
    OcrSettings.changes.removeListener(_onExternalChange);
    TranslatedPageController.instance.removeListener(_onExternalChange);
    ChapterPreTranslateController.instance.removeListener(_onExternalChange);
    _downloader.removeListener(_onExternalChange);
    super.dispose();
  }

  void _onExternalChange() {
    if (mounted) unawaited(_refreshTelemetry());
  }

  Future<void> _refreshTelemetry() async {
    try {
      final auto = await OcrSettings.loadAutoTranslatePage();
      final skip = await OcrSettings.loadSkipInpaint();
      final profile = await OcrSettings.loadRecognizerProfile();
      final cfg = await OcrSettings.loadConfig();
      final (_, rawMissing) = await OcrCtcModels.status(profile);
      final missing = skip
          ? rawMissing
                .where((f) => f != OcrModels.inpaintFile)
                .toList(growable: false)
          : rawMissing;
      final stageKey = await TranslatedPageCache.describeOcrStage(
        cacheScope: widget.cacheScope,
      );
      String? translateLabel;
      if (cfg != null) {
        final described = await TranslatedPageCache.describe(
          config: cfg.copyWith(cacheScope: widget.cacheScope),
        );
        translateLabel = described.label;
      }
      final stage = await TranslatedPageCache.stageStatus(
        stageLabel: stageKey.label,
        translateLabel: translateLabel,
        pageIndex: widget.currentIndex,
        skipInpaint: skip,
      );
      if (!mounted) return;
      setState(() {
        _autoTranslate = auto;
        _skipInpaint = skip;
        _profile = profile;
        _missingWeights = missing;
        _weightsChecked = true;
        _engineLabel = cfg == null ? '未配置' : _formatEngine(cfg.engine);
        _targetLang = cfg?.targetLanguage ?? OcrSettings.defaultTargetLanguage;
        _hasOcr = stage.hasOcr;
        _hasInpaint = stage.hasInpaint;
        _hasTranslation = stage.hasTranslation;
      });
    } catch (_) {}
  }

  Future<void> _startWeightDownload({bool autoTranslateAfter = false}) async {
    final ok = await _downloader.start(
      profile: _profile,
      withInpaint: !_skipInpaint,
      sourceLabel: '顶栏翻译面板',
    );
    if (ok) {
      showSuccessToast(t.ocr.downloadDone);
      if (mounted) await _refreshTelemetry();
      if (autoTranslateAfter && widget.inputReady) {
        if (mounted && Navigator.of(context).canPop()) {
          Navigator.of(context).pop();
        }
        unawaited(widget.onToggleCurrentPage());
      }
    } else if (_downloader.lastError != null) {
      showErrorToast('${t.ocr.downloadFailed}: ${_downloader.lastError}');
    }
  }

  static String _formatEngine(OcrTranslateEngine engine) => switch (engine) {
    OcrTranslateEngine.appleOnDevice => 'Apple 端侧',
    OcrTranslateEngine.mlKitOnDevice => 'ML Kit 端侧',
    OcrTranslateEngine.hyMt2Local => 'HY-MT2 本地',
    OcrTranslateEngine.indexLocal => 'Index 本地',
    OcrTranslateEngine.endpoint => '自定义端点',
  };

  Future<void> _toggleAutoTranslate() async {
    final next = !_autoTranslate;
    await OcrSettings.saveAutoTranslatePage(next);
    if (!mounted) return;
    setState(() => _autoTranslate = next);
    showInfoToast(next ? '已开启翻页自动翻译' : '已关闭翻页自动翻译');
  }

  Future<void> _toggleSkipInpaint() async {
    final next = !_skipInpaint;
    await OcrSettings.saveSkipInpaint(next);
    if (!mounted) return;
    setState(() => _skipInpaint = next);
    showInfoToast(next ? '已开启跳过擦字（轻量覆盖）' : '已开启 LaMa 擦字重绘');
  }

  @override
  Widget build(BuildContext context) {
    final controller = TranslatedPageController.instance;
    final chapter = ChapterPreTranslateController.instance;
    final downloader = _downloader;
    return ListenableBuilder(
      listenable: Listenable.merge([
        controller,
        chapter,
        downloader,
        if (widget.stateListenable != null) widget.stateListenable!,
      ]),
      builder: (context, _) {
        final theme = Theme.of(context);
        final scheme = theme.colorScheme;
        final liveOwned =
            controller.isOwned(widget.currentIndex) ||
            controller.isOverlayActive(widget.currentIndex);
        final effectiveState =
            widget.stateBuilder?.call() ??
            (liveOwned ||
                    (controller.index == widget.currentIndex &&
                        controller.phase != TranslatedPagePhase.off)
                ? translatedPageChipState(
                    phase: controller.phase,
                    phaseIndex: controller.index,
                    index: widget.currentIndex,
                    owned: liveOwned,
                  )
                : widget.state);
        final effectiveDisplay =
            widget.displayBuilder?.call() ??
            (liveOwned
                ? translatedPageDisplayOf(
                    overlayLabel: controller.overlayLabelFor(
                      widget.currentIndex,
                    ),
                  )
                : widget.display);
        final isShowing = effectiveState == TranslatedPageChipState.showing;
        final isBlockedByPreview =
            effectiveState == TranslatedPageChipState.blockedByOriginalPreview;
        final isPageToggleOn = isShowing || isBlockedByPreview;
        final isDownloadingWeights = downloader.isDownloading;
        final isBuilding =
            effectiveState == TranslatedPageChipState.building ||
            (controller.phase == TranslatedPagePhase.building &&
                controller.index == widget.currentIndex);
        final canToggle = !isBuilding && !isDownloadingWeights;
        final isBusy = !canToggle || chapter.isRunning;
        final isFailed =
            !isDownloadingWeights &&
            (effectiveState == TranslatedPageChipState.failed ||
                (!chapter.isRunning && chapter.hasFailed && !isPageToggleOn));
        final statusColors = _resolveStatusColors(
          scheme,
          isFailed: isFailed,
          isBusy: isBusy,
          isActive: isPageToggleOn || chapter.isCompleted,
        );

        final headerTitle = isDownloadingWeights
            ? '正在下载 OCR 权重'
            : isBuilding
            ? '正在翻译第 ${widget.currentIndex + 1} 页'
            : chapter.isRunning
            ? '整章预翻译中'
            : isBlockedByPreview
            ? t.reader.comparingOriginal
            : isShowing
            ? t.ocr.translationActive
            : isFailed
            ? '翻译存在失败项'
            : '漫画翻译';

        final headerSubtitle = _resolveSubtitle(
          state: effectiveState,
          controller: controller,
          chapter: chapter,
          downloader: downloader,
          isBuilding: isBuilding,
        );

        final modeBadge = _skipInpaint
            ? '轻量覆盖'
            : effectiveDisplay == TranslatedPageDisplay.overlay
            ? '叠层'
            : '烘焙';

        final effectiveTotal = chapter.totalPages > 0
            ? chapter.totalPages
            : widget.totalPages;
        final showWeightsCard =
            isDownloadingWeights ||
            (_weightsChecked && _missingWeights.isNotEmpty) ||
            downloader.lastError != null;
        final maxHeight = (MediaQuery.sizeOf(context).height * 0.80).clamp(
          320.0,
          680.0,
        );

        return CommonPopupSurface(
          padding: const EdgeInsets.all(14),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minWidth: 288,
              maxWidth: 332,
              maxHeight: maxHeight,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 1. Expressive 状态头卡
                  Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: ShapeDecoration(
                          color: statusColors.container,
                          shape: AppShape.all(12),
                        ),
                        alignment: Alignment.center,
                        child:
                            isBusy && !MediaQuery.disableAnimationsOf(context)
                            ? SizedBox.square(
                                dimension: 24,
                                child: M3ELoadingIndicator(
                                  size: 24,
                                  color: statusColors.onContainer,
                                ),
                              )
                            : GlyphIcon(
                                isFailed
                                    ? AppGlyphs.error
                                    : isBlockedByPreview
                                    ? AppGlyphs.eyeOff
                                    : isShowing
                                    ? AppGlyphs.checkCircle
                                    : AppGlyphs.translate,
                                size: 19,
                                color: statusColors.onContainer,
                              ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    headerTitle,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.titleSmall?.copyWith(
                                      fontWeight: FontWeight.w700,
                                      color: scheme.onSurface,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                _TranslatePillBadge(
                                  text: modeBadge,
                                  background: statusColors.container,
                                  foreground: statusColors.onContainer,
                                ),
                              ],
                            ),
                            const SizedBox(height: 1),
                            Text(
                              headerSubtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Tooltip(
                        message: isPageToggleOn
                            ? t.ocr.hideCurrentPageTranslation
                            : (widget.inputReady
                                  ? t.ocr.translateCurrentPage
                                  : t.reader.pageNotLoadedYet),
                        child: M3ESwitch(
                          semanticLabel: isPageToggleOn
                              ? t.ocr.hideCurrentPageTranslation
                              : t.ocr.translateCurrentPage,
                          key: const ValueKey(
                            'reader-translate-popover-master-switch',
                          ),
                          selectedIcon: const GlyphIcon(
                            AppGlyphs.check,
                            size: 16,
                          ),
                          value: isPageToggleOn,
                          onChanged: canToggle
                              ? (_) => unawaited(widget.onToggleCurrentPage())
                              : null,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (showWeightsCard) ...[
                    _buildWeightsCard(
                      theme: theme,
                      scheme: scheme,
                      downloader: downloader,
                      isShowing: isPageToggleOn,
                    ),
                    const SizedBox(height: 8),
                  ],

                  // 2. 分阶段预处理 Bento 卡片（OCR / 擦字 / 翻译）
                  _TranslateBentoCard(
                    icon: AppGlyphs.layers,
                    title: '分阶段预处理',
                    statusText: 'P${widget.currentIndex + 1}',
                    active: _hasOcr || _hasInpaint || _hasTranslation,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: _StageStatusPill(
                                label: 'OCR',
                                ready: _hasOcr,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: _StageStatusPill(
                                label: _skipInpaint ? '擦字(跳过)' : '擦字',
                                ready: _skipInpaint || _hasInpaint,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: _StageStatusPill(
                                label: '翻译',
                                ready: _hasTranslation || isPageToggleOn,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        ConnectedButtonGroup(
                          height: 34,
                          size: ConnectedButtonSize.s,
                          style: ConnectedButtonStyle.tonal,
                          spacing: 2,
                          items: [
                            for (final stage
                                in TranslationPreprocessStage.values)
                              ConnectedButtonItem(
                                label: Text(
                                  stage.shortLabel(),
                                  style: const TextStyle(fontSize: 11.5),
                                ),
                                selected: chapter.targetStage == stage,
                                onPressed: chapter.isRunning
                                    ? null
                                    : () => chapter.setTargetStage(stage),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),

                  // 3. 整章预翻译队列 Bento 卡片（开始 / 暂停 / 续跑 / 重试失败）
                  _TranslateBentoCard(
                    icon: AppGlyphs.sparkle,
                    title: '整章预翻译',
                    statusText: _chapterStatusBadge(chapter, effectiveTotal),
                    active: chapter.isRunning || chapter.isCompleted,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (!chapter.isIdle && effectiveTotal > 0) ...[
                          ClipRSuperellipse(
                            borderRadius: BorderRadius.circular(999),
                            child: LinearProgressIndicator(
                              value: chapter.progress,
                              minHeight: 6,
                              backgroundColor: scheme.surfaceContainerHighest,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  chapter.activePage != null
                                      ? 'P${chapter.activePage! + 1} · ${chapter.compactStageLabel}'
                                            '${chapter.formatEstimatedRemaining() != null ? ' · 剩 ${chapter.formatEstimatedRemaining()}' : ''}'
                                      : '已完成 ${chapter.doneCount} / $effectiveTotal 页',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ),
                              Text(
                                '${chapter.progressPercent}%',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: scheme.primary,
                                  fontWeight: FontWeight.w700,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                              if (chapter.failedCount > 0) ...[
                                const SizedBox(width: 6),
                                Text(
                                  '失败 ${chapter.failedCount}',
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: scheme.error,
                                    fontWeight: FontWeight.w700,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 6),
                          _ChapterPageStatusStrip(
                            totalPages: effectiveTotal,
                            statuses: chapter.statuses,
                            errors: chapter.errors,
                            currentPage: widget.currentIndex,
                          ),
                          const SizedBox(height: 8),
                        ],
                        _buildQueueControls(chapter, effectiveTotal),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),

                  // 4. 快捷操作 ConnectedButtonGroup（实时更新不强行关闭浮层）
                  ConnectedButtonGroup(
                    height: 38,
                    size: ConnectedButtonSize.s,
                    style: ConnectedButtonStyle.tonal,
                    spacing: 2,
                    items: [
                      ConnectedButtonItem(
                        icon: const GlyphIcon(AppGlyphs.sparkle, size: 15),
                        label: Text(_autoTranslate ? '自动译开' : '自动译'),
                        selected: _autoTranslate,
                        onPressed: () => unawaited(_toggleAutoTranslate()),
                      ),
                      ConnectedButtonItem(
                        icon: const GlyphIcon(AppGlyphs.wand, size: 15),
                        label: Text(_skipInpaint ? '免擦字' : '擦字开'),
                        selected: _skipInpaint,
                        onPressed: () => unawaited(_toggleSkipInpaint()),
                      ),
                      ConnectedButtonItem(
                        icon: const GlyphIcon(AppGlyphs.translate, size: 15),
                        label: Text(
                          isPageToggleOn
                              ? t.ocr.hideTranslationShort
                              : t.ocr.translateShort,
                        ),
                        selected: isPageToggleOn,
                        enabled: canToggle,
                        onPressed: () =>
                            unawaited(widget.onToggleCurrentPage()),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildQueueControls(
    ChapterPreTranslateController chapter,
    int effectiveTotal,
  ) {
    final canStart = effectiveTotal > 0;
    if (chapter.isRunning) {
      return ConnectedButtonGroup(
        height: 36,
        size: ConnectedButtonSize.s,
        style: ConnectedButtonStyle.tonal,
        spacing: 2,
        items: [
          ConnectedButtonItem(
            icon: const GlyphIcon(AppGlyphs.pause, size: 15),
            label: const Text('暂停'),
            selected: true,
            onPressed: chapter.pause,
          ),
          ConnectedButtonItem(
            icon: const GlyphIcon(AppGlyphs.close, size: 15),
            label: const Text('停止'),
            onPressed: chapter.cancel,
          ),
        ],
      );
    }
    if (chapter.isPaused) {
      return ConnectedButtonGroup(
        height: 36,
        size: ConnectedButtonSize.s,
        style: ConnectedButtonStyle.tonal,
        spacing: 2,
        items: [
          ConnectedButtonItem(
            icon: const GlyphIcon(AppGlyphs.play, size: 15),
            label: const Text('续跑'),
            selected: true,
            onPressed: () => unawaited(chapter.resume()),
          ),
          if (chapter.hasFailed)
            ConnectedButtonItem(
              icon: const GlyphIcon(AppGlyphs.refresh, size: 15),
              label: Text('重试(${chapter.failedCount})'),
              onPressed: () => unawaited(chapter.retryFailed()),
            ),
          ConnectedButtonItem(
            icon: const GlyphIcon(AppGlyphs.close, size: 15),
            label: const Text('停止'),
            onPressed: chapter.cancel,
          ),
        ],
      );
    }
    return ConnectedButtonGroup(
      height: 36,
      size: ConnectedButtonSize.s,
      style: ConnectedButtonStyle.tonal,
      spacing: 2,
      items: [
        ConnectedButtonItem(
          icon: const GlyphIcon(AppGlyphs.play, size: 15),
          label: Text(
            chapter.isCompleted
                ? '重跑整章'
                : '开始整章${effectiveTotal > 0 ? '($effectiveTotal页)' : ''}',
          ),
          enabled: canStart,
          onPressed: canStart
              ? () {
                  final startPage = widget.currentIndex;
                  final showPage = widget.onShowTranslatedPage;
                  unawaited(
                    chapter.start(
                      source: widget.source,
                      totalPages: effectiveTotal,
                      startIndex: startPage,
                      scopeKey: widget.cacheScope,
                      onPageTranslated: showPage == null
                          ? null
                          : (pageIndex) async {
                              if (pageIndex == startPage) {
                                await showPage(pageIndex);
                              }
                            },
                    ),
                  );
                }
              : null,
        ),
        if (chapter.hasFailed)
          ConnectedButtonItem(
            icon: const GlyphIcon(AppGlyphs.refresh, size: 15),
            label: Text('重试失败(${chapter.failedCount})'),
            onPressed: () => unawaited(chapter.retryFailed()),
          ),
      ],
    );
  }

  Widget _buildWeightsCard({
    required ThemeData theme,
    required ColorScheme scheme,
    required OcrModelDownloadController downloader,
    required bool isShowing,
  }) {
    final isDownloading = downloader.isDownloading;
    final hasError = !isDownloading && downloader.lastError != null;
    final missingBytes = OcrModelDownloader.estimatedTotalBytes(
      _missingWeights,
    );
    final badgeText = isDownloading
        ? '${downloader.progressPercent}%'
        : hasError
        ? '下载失败'
        : missingBytes > 0
        ? '缺 ${_missingWeights.length} 项 · ${OcrModelDownloader.formatBytes(missingBytes)}'
        : '缺 ${_missingWeights.length} 项';

    return _TranslateBentoCard(
      icon: hasError ? AppGlyphs.error : AppGlyphs.download,
      title: 'OCR 权重',
      statusText: badgeText,
      active: isDownloading,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (isDownloading) ...[
            ClipRSuperellipse(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: downloader.progress > 0 ? downloader.progress : null,
                minHeight: 6,
                backgroundColor: scheme.surfaceContainerHighest,
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: Text(
                    downloader.currentFile.isNotEmpty
                        ? downloader.currentFile
                        : '正在连接权重源…',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
                if (downloader.totalBytes > 0) ...[
                  const SizedBox(width: 8),
                  Text(
                    '${OcrModelDownloader.formatBytes(downloader.receivedBytes)} / ${OcrModelDownloader.formatBytes(downloader.totalBytes)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.primary,
                      fontWeight: FontWeight.w700,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ],
            ),
          ] else ...[
            Text(
              hasError
                  ? '下载失败：${downloader.lastError}'
                  : '缺少：${_missingWeights.join('、')}',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(
                color: hasError ? scheme.error : scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            ConnectedButtonGroup(
              height: 36,
              size: ConnectedButtonSize.s,
              style: ConnectedButtonStyle.tonal,
              spacing: 2,
              items: [
                ConnectedButtonItem(
                  icon: GlyphIcon(
                    hasError ? AppGlyphs.refresh : AppGlyphs.download,
                    size: 15,
                  ),
                  label: Text(
                    hasError
                        ? '重试下载'
                        : (widget.inputReady && !isShowing ? '下载并翻译' : '下载权重'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  selected: true,
                  onPressed: () => unawaited(
                    _startWeightDownload(
                      autoTranslateAfter: widget.inputReady && !isShowing,
                    ),
                  ),
                ),
                if (widget.inputReady && !isShowing && !hasError)
                  ConnectedButtonItem(
                    icon: const GlyphIcon(AppGlyphs.download, size: 15),
                    label: const Text(
                      '仅下载',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    onPressed: () => unawaited(
                      _startWeightDownload(autoTranslateAfter: false),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  String _resolveSubtitle({
    required TranslatedPageChipState state,
    required TranslatedPageController controller,
    required ChapterPreTranslateController chapter,
    required OcrModelDownloadController downloader,
    required bool isBuilding,
  }) {
    if (downloader.isDownloading) {
      return downloader.currentFile.isNotEmpty
          ? '下载 ${downloader.currentFile}（${downloader.progressPercent}%）'
          : '正在下载 OCR 权重（${downloader.progressPercent}%）';
    }
    if (isBuilding && controller.notice.isNotEmpty) {
      return controller.notice;
    }
    if (state == TranslatedPageChipState.failed &&
        controller.lastError.isNotEmpty) {
      return controller.lastError;
    }
    if (chapter.lastError.isNotEmpty && !chapter.isRunning) {
      return chapter.lastError;
    }
    final sourceTag = widget.isOnline ? '在线' : '本地';
    return '$_engineLabel · $_targetLang · $sourceTag';
  }

  static String _chapterStatusBadge(
    ChapterPreTranslateController chapter,
    int totalPages,
  ) {
    if (chapter.isRunning) {
      return '${chapter.doneCount}/${chapter.totalPages}';
    }
    if (chapter.isPaused) return '已暂停';
    if (chapter.isCompleted) {
      return chapter.hasFailed ? '部分失败' : '已完成';
    }
    return totalPages > 0 ? '共 $totalPages 页' : '未就绪';
  }

  static ({Color container, Color onContainer}) _resolveStatusColors(
    ColorScheme scheme, {
    required bool isFailed,
    required bool isBusy,
    required bool isActive,
  }) {
    if (isFailed) {
      return (
        container: scheme.errorContainer,
        onContainer: scheme.onErrorContainer,
      );
    }
    if (isBusy) {
      return (
        container: scheme.tertiaryContainer,
        onContainer: scheme.onTertiaryContainer,
      );
    }
    if (isActive) {
      return (
        container: scheme.primaryContainer,
        onContainer: scheme.onPrimaryContainer,
      );
    }
    return (
      container: scheme.surfaceContainerHighest,
      onContainer: scheme.onSurfaceVariant,
    );
  }
}
