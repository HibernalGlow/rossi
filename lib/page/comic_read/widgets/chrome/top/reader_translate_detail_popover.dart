import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:venire_design_system/venire_design_system.dart'
    show
        ConnectedButtonGroup,
        ConnectedButtonItem,
        ConnectedButtonSize,
        ConnectedButtonStyle,
        M3ELoadingIndicator;
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/icons/icons.dart';
import 'package:zephyr/reader/chapter_pre_translate_controller.dart';
import 'package:zephyr/reader/page_source.dart';
import 'package:zephyr/reader/translated_page_controller.dart';
import 'package:zephyr/reader/translated_page_status.dart';
import 'package:zephyr/service/ocr/ocr_settings.dart';
import 'package:zephyr/service/ocr/ocr_translate_engine.dart';
import 'package:zephyr/service/ocr/translated_page_builder.dart';
import 'package:zephyr/service/ocr/translated_page_cache.dart';
import 'package:zephyr/widgets/common_popup.dart';
import 'package:zephyr/widgets/toast.dart';

/// 顶栏紧凑型 Material 3 Expressive 译文状态连接胶囊（本地漫画、Rossi 在线与 Ptilo 外部画廊共用）。
///
/// 对齐 `ReaderUpscaleStatusChip` 的双段连接按钮设计：
/// - 左侧状态段：显示当前页译文 / 整章预翻译状态与进度微徽标，点击展开 [ReaderTranslateDetailPopover]；
/// - 右侧电源段：一键启停当前页翻译。
class ExpressiveTranslateToolbarChip extends StatelessWidget {
  const ExpressiveTranslateToolbarChip({
    super.key,
    required this.availableWidth,
    required this.currentIndex,
    required this.totalPages,
    required this.state,
    required this.display,
    required this.source,
    required this.onToggleCurrentPage,
    required this.isOnline,
    this.cacheScope,
    this.inputReady = true,
    this.onEditTranslation,
  });

  final double availableWidth;
  final int currentIndex;
  final int totalPages;
  final TranslatedPageChipState state;
  final TranslatedPageDisplay display;
  final PageSource source;
  final Future<void> Function() onToggleCurrentPage;
  final bool isOnline;
  final String? cacheScope;
  final bool inputReady;
  final VoidCallback? onEditTranslation;

  @override
  Widget build(BuildContext context) {
    final chapter = ChapterPreTranslateController.instance;
    return ListenableBuilder(
      listenable: chapter,
      builder: (context, _) {
        final theme = Theme.of(context);
        final scheme = theme.colorScheme;
        final controller = TranslatedPageController.instance;
        final showText = availableWidth >= 560;
        final isBusy =
            state == TranslatedPageChipState.building || chapter.isRunning;
        final isShowing = state == TranslatedPageChipState.showing;
        final isFailed =
            state == TranslatedPageChipState.failed ||
            (!chapter.isRunning && chapter.hasFailed && !isShowing);

        final progressBadge = _buildCompactBadge(chapter, display, isShowing);
        final showBadge = availableWidth >= 680 && progressBadge != null;

        final statusGlyph = switch (state) {
          TranslatedPageChipState.blockedByOriginalPreview => AppGlyphs.eyeOff,
          TranslatedPageChipState.failed => AppGlyphs.error,
          TranslatedPageChipState.showing
              when display == TranslatedPageDisplay.overlay =>
            AppGlyphs.layers,
          _ when chapter.isPaused => AppGlyphs.pauseCircle,
          _ when chapter.isCompleted && !chapter.hasFailed =>
            AppGlyphs.checkCircle,
          _ => AppGlyphs.translate,
        };

        final Widget statusIcon =
            isBusy && !MediaQuery.disableAnimationsOf(context)
            ? const SizedBox.square(
                dimension: 16,
                child: M3ELoadingIndicator(size: 18),
              )
            : GlyphIcon(
                statusGlyph,
                size: 17,
                color: isFailed ? scheme.error : null,
              );

        final activeHighlight = isShowing || chapter.isRunning;
        final badgeFg = activeHighlight
            ? scheme.onPrimaryContainer
            : scheme.onSurfaceVariant;
        final badgeBg = activeHighlight
            ? scheme.primaryContainer.withValues(alpha: 0.75)
            : scheme.surfaceContainerHighest;

        final compactLabel = _compactStatusLabel(
          state: state,
          display: display,
          chapter: chapter,
          notice: controller.notice,
        );

        Widget? statusLabel;
        if (showText) {
          statusLabel = Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                compactLabel,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              if (showBadge) ...[
                const SizedBox(width: 5),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 5,
                    vertical: 1,
                  ),
                  decoration: BoxDecoration(
                    color: badgeBg,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    progressBadge,
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: badgeFg,
                      height: 1.15,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ],
              const SizedBox(width: 3),
              const Opacity(
                opacity: 0.72,
                child: GlyphIcon(AppGlyphs.chevronDown, size: 12),
              ),
            ],
          );
        } else if (progressBadge != null) {
          statusLabel = Text(
            progressBadge,
            style: theme.textTheme.labelSmall?.copyWith(
              fontWeight: FontWeight.w700,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          );
        }

        final tooltip = switch (state) {
          TranslatedPageChipState.failed => controller.lastError,
          TranslatedPageChipState.building =>
            controller.notice.isNotEmpty ? controller.notice : t.ocr.building,
          TranslatedPageChipState.blockedByOriginalPreview =>
            t.reader.translationHiddenByCompare,
          _ when chapter.isRunning =>
            '整章预翻译中（${chapter.doneCount}/${chapter.totalPages}）· 点击展开控制面板',
          _ => '${t.reader.tabTranslate} · 点击展开分阶段与整章预翻译面板',
        };

        return GestureDetector(
          onLongPressStart: onEditTranslation == null
              ? null
              : (_) => onEditTranslation!(),
          child: CommonPopupBox<void>(
            targetBuilder: (open) => ConnectedButtonGroup(
              height: 44,
              size: ConnectedButtonSize.m,
              style: ConnectedButtonStyle.tonal,
              spacing: 2,
              items: [
                ConnectedButtonItem(
                  icon: statusIcon,
                  label: statusLabel,
                  tooltip: tooltip,
                  selected: activeHighlight,
                  onPressed: () => open(),
                ),
                ConnectedButtonItem(
                  icon: const GlyphIcon(AppGlyphs.power, size: 17),
                  tooltip: isShowing
                      ? '关闭本页译文'
                      : (inputReady
                            ? '翻译当前页'
                            : t.reader.pageNotLoadedYet),
                  selected: isShowing,
                  onPressed: () => unawaited(onToggleCurrentPage()),
                ),
              ],
            ),
            popupBuilder: (_) => ReaderTranslateDetailPopover(
              currentIndex: currentIndex,
              totalPages: totalPages,
              state: state,
              display: display,
              source: source,
              isOnline: isOnline,
              cacheScope: cacheScope,
              inputReady: inputReady,
              onToggleCurrentPage: onToggleCurrentPage,
              onEditTranslation: onEditTranslation,
            ),
          ),
        );
      },
    );
  }

  static String? _buildCompactBadge(
    ChapterPreTranslateController chapter,
    TranslatedPageDisplay display,
    bool isShowing,
  ) {
    if (!chapter.isIdle && chapter.totalPages > 0) {
      return chapter.isRunning
          ? '${chapter.progressPercent}%'
          : '${chapter.doneCount}/${chapter.totalPages}';
    }
    if (isShowing) {
      return display == TranslatedPageDisplay.overlay ? '叠层' : '已译';
    }
    return null;
  }

  static String _compactStatusLabel({
    required TranslatedPageChipState state,
    required TranslatedPageDisplay display,
    required ChapterPreTranslateController chapter,
    required String notice,
  }) {
    if (state == TranslatedPageChipState.building) {
      return notice.isNotEmpty ? '语言包' : t.ocr.building;
    }
    if (chapter.isRunning) {
      return '${chapter.compactStageLabel} ${chapter.doneCount}/${chapter.totalPages}';
    }
    if (chapter.isPaused) {
      return '已暂停 ${chapter.doneCount}/${chapter.totalPages}';
    }
    return switch (state) {
      TranslatedPageChipState.failed => t.ocr.failedShort,
      TranslatedPageChipState.blockedByOriginalPreview =>
        t.reader.comparingOriginal,
      TranslatedPageChipState.showing =>
        display == TranslatedPageDisplay.overlay
            ? t.ocr.chipOnOverlay
            : t.ocr.chipOn,
      _ => t.reader.tabTranslate,
    };
  }
}

/// 顶栏译文芯片点击后展开的 Material 3 Expressive 详情浮层（对齐超分详情面板）。
///
/// 采用零滚动紧凑 Bento 卡片结构，集中呈现：
/// 1. 状态头卡（当前页译文状态 / 引擎 / 模式）
/// 2. 分阶段预处理卡片（当前页 OCR / 擦字 / 翻译缓存命中状态 + 目标阶段切换）
/// 3. 整章预翻译队列卡片（进度条、完成/失败计数、开始/暂停/续跑/重试失败/停止）
/// 4. 快捷操作条（翻页自动译、跳过擦字轻量覆盖、本页译文开关/编辑）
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
    this.cacheScope,
    this.inputReady = true,
    this.onEditTranslation,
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
  final VoidCallback? onEditTranslation;

  @override
  State<ReaderTranslateDetailPopover> createState() =>
      _ReaderTranslateDetailPopoverState();
}

class _ReaderTranslateDetailPopoverState
    extends State<ReaderTranslateDetailPopover> {
  bool _autoTranslate = OcrSettings.defaultAutoTranslatePage;
  bool _skipInpaint = OcrSettings.defaultSkipInpaint;
  String _engineLabel = '未配置';
  String _targetLang = OcrSettings.defaultTargetLanguage;
  bool _hasOcr = false;
  bool _hasInpaint = false;
  bool _hasTranslation = false;

  @override
  void initState() {
    super.initState();
    OcrSettings.changes.addListener(_onExternalChange);
    TranslatedPageController.instance.addListener(_onExternalChange);
    ChapterPreTranslateController.instance.addListener(_onExternalChange);
    unawaited(_refreshTelemetry());
  }

  @override
  void dispose() {
    OcrSettings.changes.removeListener(_onExternalChange);
    TranslatedPageController.instance.removeListener(_onExternalChange);
    ChapterPreTranslateController.instance.removeListener(_onExternalChange);
    super.dispose();
  }

  void _onExternalChange() {
    if (mounted) unawaited(_refreshTelemetry());
  }

  Future<void> _refreshTelemetry() async {
    try {
      final auto = await OcrSettings.loadAutoTranslatePage();
      final skip = await OcrSettings.loadSkipInpaint();
      final cfg = await OcrSettings.loadConfig();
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
      );
      if (!mounted) return;
      setState(() {
        _autoTranslate = auto;
        _skipInpaint = skip;
        _engineLabel = cfg == null ? '未配置' : _formatEngine(cfg.engine);
        _targetLang = cfg?.targetLanguage ?? OcrSettings.defaultTargetLanguage;
        _hasOcr = stage.hasOcr;
        _hasInpaint = stage.hasInpaint;
        _hasTranslation = stage.hasTranslation;
      });
    } catch (_) {}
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
    return ListenableBuilder(
      listenable: Listenable.merge([controller, chapter]),
      builder: (context, _) {
        final theme = Theme.of(context);
        final scheme = theme.colorScheme;
        final isShowing =
            widget.state == TranslatedPageChipState.showing ||
            controller.isOwned(widget.currentIndex) ||
            controller.isOverlayActive(widget.currentIndex);
        final isBuilding = controller.phase == TranslatedPagePhase.building;
        final isBusy = isBuilding || chapter.isRunning;
        final isFailed =
            widget.state == TranslatedPageChipState.failed ||
            (!chapter.isRunning && chapter.hasFailed && !isShowing);
        final statusColors = _resolveStatusColors(
          scheme,
          isFailed: isFailed,
          isBusy: isBusy,
          isActive: isShowing || chapter.isCompleted,
        );

        final headerTitle = isBuilding
            ? '正在翻译第 ${widget.currentIndex + 1} 页'
            : chapter.isRunning
            ? '整章预翻译中'
            : isShowing
            ? '本页译文已生效'
            : isFailed
            ? '翻译存在失败项'
            : '漫画翻译';

        final headerSubtitle = _resolveSubtitle(
          controller: controller,
          chapter: chapter,
          isBuilding: isBuilding,
        );

        final modeBadge = _skipInpaint
            ? '轻量覆盖'
            : widget.display == TranslatedPageDisplay.overlay
            ? '叠层'
            : '烘焙';

        final effectiveTotal = chapter.totalPages > 0
            ? chapter.totalPages
            : widget.totalPages;

        return CommonPopupSurface(
          padding: const EdgeInsets.all(14),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 288, maxWidth: 332),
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
                      decoration: BoxDecoration(
                        color: statusColors.container,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      alignment: Alignment.center,
                      child: isBusy && !MediaQuery.disableAnimationsOf(context)
                          ? SizedBox.square(
                              dimension: 18,
                              child: M3ELoadingIndicator(
                                size: 18,
                                color: statusColors.onContainer,
                              ),
                            )
                          : GlyphIcon(
                              isFailed
                                  ? AppGlyphs.error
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
                          Text(
                            headerTitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: scheme.onSurface,
                            ),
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
                    _TranslatePillBadge(
                      text: modeBadge,
                      background: statusColors.container,
                      foreground: statusColors.onContainer,
                    ),
                  ],
                ),
                const SizedBox(height: 10),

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
                              ready: _hasTranslation || isShowing,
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
                          for (final stage in TranslationPreprocessStage.values)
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
                        ClipRRect(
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

                // 4. 快捷操作 ConnectedButtonGroup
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
                      label: Text(isShowing ? '关译文' : '译本页'),
                      selected: isShowing,
                      onPressed: () {
                        Navigator.of(context).pop();
                        unawaited(widget.onToggleCurrentPage());
                      },
                    ),
                  ],
                ),
              ],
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
              ? () => unawaited(
                  chapter.start(
                    source: widget.source,
                    totalPages: effectiveTotal,
                    startIndex: widget.currentIndex,
                    scopeKey: widget.cacheScope,
                  ),
                )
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

  String _resolveSubtitle({
    required TranslatedPageController controller,
    required ChapterPreTranslateController chapter,
    required bool isBuilding,
  }) {
    if (isBuilding && controller.notice.isNotEmpty) {
      return controller.notice;
    }
    if (widget.state == TranslatedPageChipState.failed &&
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

class _TranslateBentoCard extends StatelessWidget {
  const _TranslateBentoCard({
    required this.icon,
    required this.title,
    required this.statusText,
    required this.active,
    required this.child,
  });

  final Glyph icon;
  final String title;
  final String statusText;
  final bool active;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              GlyphIcon(
                icon,
                size: 15,
                color: active ? scheme.primary : scheme.onSurfaceVariant,
              ),
              const SizedBox(width: 6),
              Text(
                title,
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: scheme.onSurface,
                ),
              ),
              const Spacer(),
              _TranslatePillBadge(
                text: statusText,
                background: active
                    ? scheme.secondaryContainer
                    : scheme.surfaceContainerHighest,
                foreground: active
                    ? scheme.onSecondaryContainer
                    : scheme.onSurfaceVariant,
              ),
            ],
          ),
          const SizedBox(height: 8),
          child,
        ],
      ),
    );
  }
}

class _StageStatusPill extends StatelessWidget {
  const _StageStatusPill({required this.label, required this.ready});

  final String label;
  final bool ready;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final bg = ready
        ? scheme.secondaryContainer.withValues(alpha: 0.72)
        : scheme.surfaceContainerHighest;
    final fg = ready ? scheme.onSecondaryContainer : scheme.onSurfaceVariant;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          GlyphIcon(
            ready ? AppGlyphs.checkCircle : AppGlyphs.clock,
            size: 12,
            color: fg,
          ),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                color: fg,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TranslatePillBadge extends StatelessWidget {
  const _TranslatePillBadge({
    required this.text,
    required this.background,
    required this.foreground,
  });

  final String text;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: theme.textTheme.labelSmall?.copyWith(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          color: foreground,
          height: 1.2,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}

/// 整章逐页预处理状态条：横向可滚动编号胶囊，按状态着色并标注当前阅读页与失败原因提示。
class _ChapterPageStatusStrip extends StatelessWidget {
  const _ChapterPageStatusStrip({
    required this.totalPages,
    required this.statuses,
    required this.errors,
    required this.currentPage,
  });

  final int totalPages;
  final Map<int, ChapterPagePreTranslateStatus> statuses;
  final Map<int, String> errors;
  final int currentPage;

  @override
  Widget build(BuildContext context) {
    if (totalPages <= 0) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return SizedBox(
      height: 24,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (var i = 0; i < totalPages; i++) ...[
              if (i > 0) const SizedBox(width: 4),
              _buildCell(
                theme: theme,
                scheme: scheme,
                index: i,
                status: statuses[i] ?? ChapterPagePreTranslateStatus.pending,
                error: errors[i],
                isCurrent: i == currentPage,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildCell({
    required ThemeData theme,
    required ColorScheme scheme,
    required int index,
    required ChapterPagePreTranslateStatus status,
    required String? error,
    required bool isCurrent,
  }) {
    final (Color bg, Color fg, Color? border, String tip) = switch (status) {
      ChapterPagePreTranslateStatus.done => (
        scheme.primaryContainer,
        scheme.onPrimaryContainer,
        null,
        'P${index + 1} 已完成',
      ),
      ChapterPagePreTranslateStatus.running => (
        scheme.tertiaryContainer,
        scheme.onTertiaryContainer,
        scheme.primary,
        'P${index + 1} 处理中',
      ),
      ChapterPagePreTranslateStatus.failed => (
        scheme.errorContainer,
        scheme.onErrorContainer,
        scheme.error,
        'P${index + 1} 失败${error != null && error.isNotEmpty ? '：$error' : ''}',
      ),
      ChapterPagePreTranslateStatus.noText => (
        scheme.surfaceContainerHighest,
        scheme.onSurfaceVariant.withValues(alpha: 0.72),
        null,
        'P${index + 1} 无文字',
      ),
      ChapterPagePreTranslateStatus.pending => (
        scheme.surfaceContainer,
        scheme.onSurfaceVariant,
        scheme.outlineVariant.withValues(alpha: 0.6),
        'P${index + 1} 待处理',
      ),
    };

    final effectiveBorder = isCurrent
        ? Border.all(color: scheme.primary, width: 1.5)
        : (border != null ? Border.all(color: border, width: 1) : null);

    return Tooltip(
      message: isCurrent ? '$tip（当前页）' : tip,
      child: Container(
        constraints: const BoxConstraints(minWidth: 24, minHeight: 22),
        padding: const EdgeInsets.symmetric(horizontal: 5),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(6),
          border: effectiveBorder,
        ),
        child: Text(
          '${index + 1}',
          style: theme.textTheme.labelSmall?.copyWith(
            fontSize: 10.5,
            fontWeight: isCurrent || status == ChapterPagePreTranslateStatus.running
                ? FontWeight.w700
                : FontWeight.w600,
            color: fg,
            height: 1.1,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ),
    );
  }
}
