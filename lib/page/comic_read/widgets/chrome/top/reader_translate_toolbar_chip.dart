part of 'reader_translate_detail_popover.dart';

/// 顶栏紧凑型 Yoin 改良 Material 3 Expressive 译文状态单胶囊（本地漫画、Rossi 在线与 Ptilo 外部画廊共用）。
///
/// 对齐 `ReaderUpscaleStatusChip` 的单胶囊复合开关设计：
/// - 单击展开 [ReaderTranslateDetailPopover]（顶部亦提供即时主开关）；
/// - 右键或方向滑动（宽屏左右滑、窄屏上下滑）直接启停当前页翻译；
/// - 长按在可编辑译文时触发译文编辑。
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
    this.onShowTranslatedPage,
    required this.isOnline,
    this.cacheScope,
    this.inputReady = true,
    this.onEditTranslation,
    this.stateListenable,
    this.stateBuilder,
    this.displayBuilder,
  });

  final double availableWidth;
  final int currentIndex;
  final int totalPages;
  final TranslatedPageChipState state;
  final TranslatedPageDisplay display;
  final PageSource source;
  final Future<void> Function() onToggleCurrentPage;
  final Future<void> Function(int pageIndex)? onShowTranslatedPage;
  final bool isOnline;
  final String? cacheScope;
  final bool inputReady;
  final VoidCallback? onEditTranslation;
  final Listenable? stateListenable;
  final TranslatedPageChipState Function()? stateBuilder;
  final TranslatedPageDisplay Function()? displayBuilder;

  @override
  Widget build(BuildContext context) {
    final chapter = ChapterPreTranslateController.instance;
    final downloader = OcrModelDownloadController.instance;
    return ListenableBuilder(
      listenable: Listenable.merge([chapter, downloader]),
      builder: (context, _) {
        final theme = Theme.of(context);
        final scheme = theme.colorScheme;
        final controller = TranslatedPageController.instance;
        final showText = availableWidth >= 560;
        final isDownloadingWeights = downloader.isDownloading;
        final isBusy =
            isDownloadingWeights ||
            state == TranslatedPageChipState.building ||
            chapter.isRunning;
        final isShowing = state == TranslatedPageChipState.showing;
        final isBlockedByPreview =
            state == TranslatedPageChipState.blockedByOriginalPreview;
        final pageTranslationOn = isShowing || isBlockedByPreview;
        final isFailed =
            !isDownloadingWeights &&
            (state == TranslatedPageChipState.failed ||
                (!chapter.isRunning &&
                    chapter.hasFailed &&
                    !pageTranslationOn));

        final progressBadge = _buildCompactBadge(
          chapter,
          downloader,
          display,
          isShowing,
        );
        final showBadge = availableWidth >= 680 && progressBadge != null;

        final motionOff = VenireMotionScope.isOff(context);
        final (statusGlyph, staticIcon) = isDownloadingWeights
            ? (AppGlyphs.download, Icons.download)
            : switch (state) {
                TranslatedPageChipState.blockedByOriginalPreview => (
                  AppGlyphs.eyeOff,
                  Icons.visibility_off,
                ),
                TranslatedPageChipState.failed => (
                  AppGlyphs.error,
                  Icons.error_outline,
                ),
                TranslatedPageChipState.showing
                    when display == TranslatedPageDisplay.overlay =>
                  (AppGlyphs.layers, Icons.layers_outlined),
                _ when chapter.isPaused => (
                  AppGlyphs.pauseCircle,
                  Icons.pause_circle_outline,
                ),
                _ when chapter.isCompleted && !chapter.hasFailed => (
                  AppGlyphs.checkCircle,
                  Icons.check_circle_outline,
                ),
                _ => (AppGlyphs.translate, Icons.translate),
              };

        final iconColor = isFailed ? scheme.error : null;
        final Widget statusIcon = motionOff
            ? Icon(staticIcon, size: 17, color: iconColor)
            : isBusy
            ? const M3ELoadingIndicator(size: 24)
            : GlyphIcon(statusGlyph, size: 17, color: iconColor);

        final activeHighlight =
            pageTranslationOn || chapter.isRunning || isDownloadingWeights;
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
          downloader: downloader,
          notice: controller.notice,
        );

        Widget? statusLabel;
        if (showText) {
          statusLabel = Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                compactLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              if (showBadge) ...[
                const SizedBox(width: 5),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 5,
                    vertical: 1,
                  ),
                  decoration: ShapeDecoration(
                    color: badgeBg,
                    shape: AppShape.full,
                  ),
                  child: Text(
                    progressBadge,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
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
              Opacity(
                opacity: 0.72,
                child: motionOff
                    ? const Icon(Icons.expand_more, size: 12)
                    : const GlyphIcon(AppGlyphs.chevronDown, size: 12),
              ),
            ],
          );
        } else if (progressBadge != null) {
          statusLabel = Text(
            progressBadge,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall?.copyWith(
              fontWeight: FontWeight.w700,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          );
        }

        final verticalSwipe = availableWidth < 520;
        final gestureHint = verticalSwipe
            ? t.ocr.toggleSwipeVertical
            : t.ocr.toggleSwipeHorizontal;
        final editHint = onEditTranslation != null && isShowing
            ? ' · ${t.ocr.editCurrentTranslationHint}'
            : '';
        final tooltip = isDownloadingWeights
            ? t.ocr.weightsProgressHint(percent: downloader.progressPercent)
            : switch (state) {
                TranslatedPageChipState.failed =>
                  '${controller.lastError} · ${t.ocr.downloadWeightsHint} · $gestureHint',
                TranslatedPageChipState.building =>
                  controller.notice.isNotEmpty
                      ? controller.notice
                      : t.ocr.building,
                TranslatedPageChipState.blockedByOriginalPreview =>
                  '${t.reader.translationHiddenByCompare} · $gestureHint',
                _ when chapter.isRunning =>
                  '${t.ocr.chapterProgressHint(done: chapter.doneCount, total: chapter.totalPages)} · $gestureHint',
                _ =>
                  '${t.reader.tapToExpandPanel(label: t.reader.tabTranslate)} · $gestureHint$editHint',
              };

        final trackColor = isFailed
            ? scheme.errorContainer.withValues(alpha: 0.45)
            : (isBusy && !pageTranslationOn
                  ? scheme.tertiaryContainer.withValues(alpha: 0.45)
                  : scheme.surfaceContainerHigh);
        final inactiveForegroundColor = isFailed
            ? scheme.onErrorContainer
            : (isBusy && !pageTranslationOn
                  ? scheme.onTertiaryContainer
                  : scheme.onSurfaceVariant);
        final fillColor = isFailed
            ? scheme.errorContainer
            : (isBlockedByPreview
                  ? scheme.tertiaryContainer
                  : scheme.secondaryContainer);
        final activeForegroundColor = isFailed
            ? scheme.onErrorContainer
            : (isBlockedByPreview
                  ? scheme.onTertiaryContainer
                  : scheme.onSecondaryContainer);

        final capsuleContent = Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            statusIcon,
            if (statusLabel != null) ...[const SizedBox(width: 6), statusLabel],
          ],
        );

        return CommonPopupBox<void>(
          targetBuilder: (open) => VenireSwipeToggleCapsule(
            key: const ValueKey('reader-translate-status-capsule'),
            active: pageTranslationOn,
            swipeAxis: verticalSwipe ? Axis.vertical : Axis.horizontal,
            height: 44,
            minWidth: 44,
            padding: EdgeInsets.symmetric(horizontal: showText ? 12 : 10),
            trackColor: trackColor,
            fillColor: fillColor,
            inactiveForegroundColor: inactiveForegroundColor,
            activeForegroundColor: activeForegroundColor,
            tooltip: tooltip,
            semanticLabel:
                '$compactLabel，${pageTranslationOn ? t.ocr.hideCurrentPageTranslation : t.ocr.translateCurrentPage}',
            onTap: () => open(),
            onToggle: (_) => unawaited(onToggleCurrentPage()),
            onLongPressStart: onEditTranslation,
            child: capsuleContent,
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
            onShowTranslatedPage: onShowTranslatedPage,
            onEditTranslation: onEditTranslation,
            stateListenable: stateListenable,
            stateBuilder: stateBuilder,
            displayBuilder: displayBuilder,
          ),
        );
      },
    );
  }

  static String? _buildCompactBadge(
    ChapterPreTranslateController chapter,
    OcrModelDownloadController downloader,
    TranslatedPageDisplay display,
    bool isShowing,
  ) {
    if (downloader.isDownloading) {
      return '${downloader.progressPercent}%';
    }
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
    required OcrModelDownloadController downloader,
    required String notice,
  }) {
    if (downloader.isDownloading) {
      return '下载权重 ${downloader.progressPercent}%';
    }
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
