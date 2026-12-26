part of 'reader_translate_detail_popover.dart';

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
      decoration: ShapeDecoration(
        color: scheme.surfaceContainerHigh,
        shape: AppShape.all(14),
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
      decoration: ShapeDecoration(color: bg, shape: AppShape.sm),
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
      decoration: ShapeDecoration(color: background, shape: AppShape.full),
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
        ? BorderSide(color: scheme.primary, width: 1.5)
        : (border != null ? BorderSide(color: border) : BorderSide.none);

    return Tooltip(
      message: isCurrent ? '$tip（当前页）' : tip,
      child: Container(
        constraints: const BoxConstraints(minWidth: 24, minHeight: 22),
        padding: const EdgeInsets.symmetric(horizontal: 5),
        alignment: Alignment.center,
        decoration: ShapeDecoration(
          color: bg,
          shape: AppShape.all(6).copyWith(side: effectiveBorder),
        ),
        child: Text(
          '${index + 1}',
          style: theme.textTheme.labelSmall?.copyWith(
            fontSize: 10.5,
            fontWeight:
                isCurrent || status == ChapterPagePreTranslateStatus.running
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
