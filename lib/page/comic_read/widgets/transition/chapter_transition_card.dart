import 'package:material_ui/material_ui.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/page/comic_read/model/seamless_transition_state.dart';
import 'package:zephyr/ui/ui.dart';

/// 章节衔接卡片：上一话 → 状态分割线 → 下一话。
///
/// 所有表面色、描边、分割线与字色均直接基于阅读器当前底色 [backgroundColor]
/// 派生，确保在白色、灰色、黑色阅读背景下都能自然融入画布，不受应用浅/深
/// 主题错位的影响。
class ChapterTransitionCard extends StatelessWidget {
  const ChapterTransitionCard({
    super.key,
    required this.previousChapterOrder,
    required this.previousChapterTitle,
    required this.nextChapterOrder,
    required this.nextChapterTitle,
    required this.transitionStatus,
    required this.onTap,
    required this.backgroundColor,
    this.minHeight = 0,
    this.maxWidth = 480,
    this.padding = const EdgeInsets.symmetric(horizontal: 22, vertical: 22),
    this.titleMaxLines = 2,
    this.lineSpacing = 14,
  });

  final int? previousChapterOrder;
  final String? previousChapterTitle;
  final int nextChapterOrder;
  final String nextChapterTitle;
  final SeamlessTransitionStatus transitionStatus;
  final VoidCallback onTap;
  final Color backgroundColor;
  final double minHeight;
  final double maxWidth;
  final EdgeInsetsGeometry padding;
  final int titleMaxLines;
  final double lineSpacing;

  @override
  Widget build(BuildContext context) {
    final c = context.calm;
    final palette = _TransitionPalette.resolve(
      backgroundColor: backgroundColor,
      calm: c,
      appBrightness: Theme.of(context).brightness,
    );

    final previousTitle = (previousChapterTitle ?? '').trim().isEmpty
        ? t.reader.chapterOrder(order: previousChapterOrder ?? '--')
        : previousChapterTitle!;
    final currentTitle = nextChapterTitle.trim().isEmpty
        ? t.reader.chapterOrder(order: nextChapterOrder)
        : nextChapterTitle;
    final statusMeta = _resolveStatusMeta(transitionStatus, palette);

    final resolvedPadding = padding.resolve(Directionality.of(context));
    final cardPadding = resolvedPadding.copyWith(
      top: resolvedPadding.top < 18 ? 18 : resolvedPadding.top,
      bottom: resolvedPadding.bottom < 18 ? 18 : resolvedPadding.bottom,
    );

    final card = Container(
      width: double.infinity,
      padding: cardPadding,
      decoration: BoxDecoration(
        color: palette.cardColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: palette.borderColor),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(
            previousTitle,
            textAlign: TextAlign.center,
            maxLines: titleMaxLines,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w500,
              color: palette.mutedColor,
              height: 1.35,
            ),
          ),
          SizedBox(height: lineSpacing),
          _StatusConnector(palette: palette, statusMeta: statusMeta),
          SizedBox(height: lineSpacing),
          Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.arrow_downward_rounded,
                size: 13.5,
                color: palette.accent,
              ),
              const SizedBox(width: 4),
              Text(
                t.reader.nextChapter,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: palette.accent,
                  height: 1.2,
                  letterSpacing: 0.4,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            currentTitle,
            textAlign: TextAlign.center,
            maxLines: titleMaxLines,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w700,
              color: palette.titleColor,
              height: 1.3,
            ),
          ),
        ],
      ),
    );

    return GestureDetector(
      onTap: statusMeta.canTap ? onTap : null,
      child: MouseRegion(
        cursor: statusMeta.canTap
            ? SystemMouseCursors.click
            : SystemMouseCursors.basic,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: minHeight, maxWidth: maxWidth),
          child: Center(child: card),
        ),
      ),
    );
  }

  _TransitionStatusMeta _resolveStatusMeta(
    SeamlessTransitionStatus status,
    _TransitionPalette palette,
  ) {
    const iconSize = 15.0;
    switch (status) {
      case SeamlessTransitionStatus.hidden:
        return _TransitionStatusMeta(
          message: t.reader.transitionSwipeToLoad,
          canTap: true,
          isInteractiveBadge: true,
          isError: false,
          leading: Icon(
            Icons.arrow_forward_rounded,
            size: iconSize,
            color: palette.accent,
          ),
        );
      case SeamlessTransitionStatus.loading:
        return _TransitionStatusMeta(
          message: t.common.loading,
          canTap: false,
          isInteractiveBadge: false,
          isError: false,
          leading: SizedBox(
            width: 14,
            height: 14,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              valueColor: AlwaysStoppedAnimation<Color>(palette.accent),
            ),
          ),
        );
      case SeamlessTransitionStatus.ready:
        return _TransitionStatusMeta(
          message: t.reader.transitionLoaded,
          canTap: false,
          isInteractiveBadge: false,
          isError: false,
          leading: Icon(
            Icons.check_circle_outline_rounded,
            size: iconSize,
            color: palette.success,
          ),
        );
      case SeamlessTransitionStatus.error:
        return _TransitionStatusMeta(
          message: t.reader.transitionLoadFailedRetry,
          canTap: true,
          isInteractiveBadge: true,
          isError: true,
          leading: Icon(
            Icons.refresh_rounded,
            size: iconSize,
            color: palette.warning,
          ),
        );
    }
  }
}

class _StatusConnector extends StatelessWidget {
  const _StatusConnector({required this.palette, required this.statusMeta});

  final _TransitionPalette palette;
  final _TransitionStatusMeta statusMeta;

  @override
  Widget build(BuildContext context) {
    final textColor = statusMeta.isError
        ? palette.warning
        : statusMeta.canTap
        ? palette.accent
        : palette.statusColor;

    Widget statusContent = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (statusMeta.leading != null) ...[
          statusMeta.leading!,
          const SizedBox(width: 6),
        ],
        Flexible(
          child: Text(
            statusMeta.message,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: textColor,
              height: 1.2,
            ),
          ),
        ),
      ],
    );

    if (statusMeta.isInteractiveBadge) {
      final badgeColor = statusMeta.isError
          ? palette.warning.withValues(
              alpha: palette.isDarkCanvas ? 0.16 : 0.12,
            )
          : palette.accentSoft;
      statusContent = Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        decoration: BoxDecoration(
          color: badgeColor,
          borderRadius: BorderRadius.circular(999),
        ),
        child: statusContent,
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final maxStatusWidth = (constraints.maxWidth * 0.72).clamp(
          80.0,
          constraints.maxWidth,
        );
        return Row(
          children: [
            Expanded(
              child: Divider(
                height: 1,
                thickness: 1,
                color: palette.dividerColor,
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: maxStatusWidth),
                child: statusContent,
              ),
            ),
            Expanded(
              child: Divider(
                height: 1,
                thickness: 1,
                color: palette.dividerColor,
              ),
            ),
          ],
        );
      },
    );
  }
}

class _TransitionPalette {
  const _TransitionPalette({
    required this.isDarkCanvas,
    required this.cardColor,
    required this.borderColor,
    required this.dividerColor,
    required this.titleColor,
    required this.statusColor,
    required this.mutedColor,
    required this.accent,
    required this.accentSoft,
    required this.success,
    required this.warning,
  });

  final bool isDarkCanvas;
  final Color cardColor;
  final Color borderColor;
  final Color dividerColor;
  final Color titleColor;
  final Color statusColor;
  final Color mutedColor;
  final Color accent;
  final Color accentSoft;
  final Color success;
  final Color warning;

  factory _TransitionPalette.resolve({
    required Color backgroundColor,
    required CalmColors calm,
    required Brightness appBrightness,
  }) {
    final isDarkCanvas = backgroundColor.computeLuminance() < 0.5;
    final Color accent;
    if (isDarkCanvas) {
      if (appBrightness == Brightness.dark) {
        accent = calm.accent;
      } else {
        final hsl = HSLColor.fromColor(calm.accent);
        accent = hsl
            .withSaturation(hsl.saturation.clamp(0.0, 0.72).toDouble())
            .withLightness(hsl.lightness.clamp(0.66, 0.76).toDouble())
            .toColor();
      }
      return _TransitionPalette(
        isDarkCanvas: true,
        cardColor: Color.alphaBlend(
          Colors.white.withValues(alpha: 0.055),
          backgroundColor,
        ),
        borderColor: Colors.white.withValues(alpha: 0.09),
        dividerColor: Colors.white.withValues(alpha: 0.11),
        titleColor: Colors.white.withValues(alpha: 0.92),
        statusColor: Colors.white.withValues(alpha: 0.72),
        mutedColor: Colors.white.withValues(alpha: 0.52),
        accent: accent,
        accentSoft: accent.withValues(alpha: 0.16),
        success: const Color(0xFF4ADE80),
        warning: const Color(0xFFFBBF24),
      );
    }

    if (appBrightness == Brightness.light) {
      accent = calm.accent;
    } else {
      final hsl = HSLColor.fromColor(calm.accent);
      accent = hsl
          .withSaturation(hsl.saturation.clamp(0.0, 0.72).toDouble())
          .withLightness(hsl.lightness.clamp(0.40, 0.50).toDouble())
          .toColor();
    }

    const ink = Color(0xFF0F172A);
    return _TransitionPalette(
      isDarkCanvas: false,
      cardColor: Color.alphaBlend(
        ink.withValues(alpha: 0.035),
        backgroundColor,
      ),
      borderColor: ink.withValues(alpha: 0.08),
      dividerColor: ink.withValues(alpha: 0.10),
      titleColor: const Color(0xFF1E293B),
      statusColor: const Color(0xFF475569),
      mutedColor: const Color(0xFF64748B),
      accent: accent,
      accentSoft: accent.withValues(alpha: 0.10),
      success: const Color(0xFF10B981),
      warning: const Color(0xFFD97706),
    );
  }
}

class _TransitionStatusMeta {
  const _TransitionStatusMeta({
    required this.message,
    required this.canTap,
    required this.isInteractiveBadge,
    required this.isError,
    required this.leading,
  });

  final String message;
  final bool canTap;
  final bool isInteractiveBadge;
  final bool isError;
  final Widget? leading;
}
