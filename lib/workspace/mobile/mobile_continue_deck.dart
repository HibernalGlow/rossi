import 'dart:async';

import 'package:auto_route/auto_route.dart';
import 'package:flutter/services.dart';
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/config/router/router.gr.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/icons/icons.dart';
import 'package:zephyr/object_box/model.dart';
import 'package:zephyr/type/enum.dart';
import 'package:zephyr/util/comic/comic_quick_read.dart';
import 'package:zephyr/widgets/comic_entry/models/models.dart';
import 'package:zephyr/widgets/comic_simplify_entry/cover.dart';
import 'package:zephyr/widgets/motion/expressive_motion.dart';
import 'package:venire_design_system/venire_design_system.dart';
import 'package:zephyr/workspace/method/open_comic_item.dart';
import 'package:zephyr/workspace/mobile/mobile_workspace_motion.dart';
import 'package:zephyr/workspace/registry/workspace_card_registry.dart';
import 'package:zephyr/workspace/widgets/cards/expressive_widgets.dart';

/// 模块 A：沉浸式「继续阅读」横向卡带（Hero 主卡 + 最近在读横向滑卡）。
///
/// 相比旧版把「Hero（1 本渐变占位）」与「阅读历史（2 行卡片）」垂直拆开，
/// 这里直接把最近 4 本去重历史合并进一条横向卡带：
/// - 真实封面经 [CoverWidget] 加载（无封面字段时回退到主色渐变书脊）；
/// - 主按钮走 [startComicQuickRead] 一键直达上次阅读页码，封面与次按钮走 [openComicItem]；
/// - 右上角保留「全部历史 ›」直达 `WorkspaceMobileCardRoute(history)`。
class MobileContinueDeck extends StatelessWidget {
  const MobileContinueDeck({
    super.key,
    required this.records,
    required this.wide,
  });

  /// 按最后阅读倒序、已按 comicId 去重的近期阅读记录（最多取前 4 条展示）。
  final List<UnifiedComicHistory> records;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final visible = records.take(4).toList(growable: false);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        MobileSectionHeader(
          title: t.workspace.readingHistory,
          subtitle: visible.isEmpty
              ? t.workspace.continueReading
              : t.workspace.continueNextHint,
          actionLabel: t.workspace.openAll,
          onAction: () => context.pushRoute(
            WorkspaceMobileCardRoute(cardId: WorkspaceCardRegistry.history),
          ),
        ),
        if (visible.isEmpty)
          const _EmptyContinueHero()
        else if (visible.length == 1)
          _ContinueHeroCard(record: visible.first, primary: true)
        else
          SizedBox(
            height: 158,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final maxW = constraints.maxWidth;
                final primaryWidth = (maxW * (wide ? 0.72 : 0.86)).clamp(
                  260.0,
                  420.0,
                );
                final secondaryWidth = (maxW * (wide ? 0.56 : 0.72)).clamp(
                  220.0,
                  320.0,
                );
                return ListView.separated(
                  scrollDirection: Axis.horizontal,
                  clipBehavior: Clip.none,
                  itemCount: visible.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 10),
                  itemBuilder: (context, index) {
                    final isPrimary = index == 0;
                    return SizedBox(
                      width: isPrimary ? primaryWidth : secondaryWidth,
                      child: _ContinueHeroCard(
                        record: visible[index],
                        primary: isPrimary,
                      ),
                    );
                  },
                );
              },
            ),
          ),
      ],
    );
  }
}

class _EmptyContinueHero extends StatelessWidget {
  const _EmptyContinueHero();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: scheme.primaryContainer,
        borderRadius: BorderRadius.circular(28),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned(
            right: -24,
            top: -24,
            child: IgnorePointer(
              child: SizedBox(
                width: 112,
                height: 112,
                child: M3EShapeContainer(
                  kind: M3EShapeKind.cookie6Sided,
                  color: scheme.primary.withValues(alpha: 0.14),
                  child: const SizedBox.shrink(),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(18),
            child: Row(
              children: [
                const ExpressiveShapeBadge(
                  icon: AppGlyphs.openBook,
                  size: 48,
                  glyphSize: 24,
                  tone: ExpressiveTone.primary,
                  active: true,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        t.workspace.continueReading,
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: scheme.onPrimaryContainer.withValues(
                            alpha: 0.75,
                          ),
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        t.workspace.noReadingYet,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: scheme.onPrimaryContainer,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ContinueHeroCard extends StatelessWidget {
  const _ContinueHeroCard({required this.record, required this.primary});

  final UnifiedComicHistory record;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final bg = primary ? scheme.primaryContainer : scheme.surfaceContainerHigh;
    final fg = primary ? scheme.onPrimaryContainer : scheme.onSurface;
    final sub = primary
        ? scheme.onPrimaryContainer.withValues(alpha: 0.72)
        : scheme.onSurfaceVariant;
    final radius = BorderRadius.circular(primary ? 28 : 24);

    return Container(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: radius,
        border: primary
            ? null
            : Border.all(
                color: scheme.outlineVariant.withValues(alpha: 0.28),
                width: 0.6,
              ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          if (primary)
            Positioned(
              right: -28,
              top: -28,
              child: IgnorePointer(
                child: SizedBox(
                  width: 116,
                  height: 116,
                  child: M3EShapeContainer(
                    kind: M3EShapeKind.cookie6Sided,
                    color: scheme.primary.withValues(alpha: 0.14),
                    child: const SizedBox.shrink(),
                  ),
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                GestureDetector(
                  onTap: () => openComicItem(
                    context,
                    comicId: record.comicId,
                    from: record.source,
                  ),
                  child: _ComicCoverThumb(record: record),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            primary
                                ? '${t.workspace.continueReading} · ${_relativeDay(record.lastReadAt)}'
                                : _relativeDay(record.lastReadAt),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: sub,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            record.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style:
                                (primary
                                        ? theme.textTheme.titleMedium
                                        : theme.textTheme.titleSmall)
                                    ?.copyWith(
                                      color: fg,
                                      fontWeight: FontWeight.w800,
                                    ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _progressLabel(record),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: sub,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ),
                      Row(
                        children: [
                          VenireElasticButton(
                            enabled: ExpressiveMotion.isElasticPressEnabled(
                              context,
                            ),
                            child: FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: primary
                                    ? scheme.primary
                                    : scheme.secondaryContainer,
                                foregroundColor: primary
                                    ? scheme.onPrimary
                                    : scheme.onSecondaryContainer,
                                visualDensity: VisualDensity.compact,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 8,
                                ),
                                shape: const StadiumBorder(),
                              ),
                              onPressed: () {
                                HapticFeedback.selectionClick();
                                unawaited(
                                  startComicQuickRead(
                                    context,
                                    comicId: record.comicId,
                                    from: record.source,
                                  ),
                                );
                              },
                              icon: const GlyphIcon(
                                AppGlyphs.playCircle,
                                size: 15,
                              ),
                              label: Text(
                                t.workspace.toContinue,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12.5,
                                ),
                              ),
                            ),
                          ),
                          if (primary) ...[
                            const SizedBox(width: 6),
                            TextButton(
                              style: TextButton.styleFrom(
                                foregroundColor: fg,
                                visualDensity: VisualDensity.compact,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                                shape: const StadiumBorder(),
                              ),
                              onPressed: () => openComicItem(
                                context,
                                comicId: record.comicId,
                                from: record.source,
                              ),
                              child: Text(
                                t.workspace.openDetail,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _relativeDay(DateTime at) {
    final now = DateTime.now();
    final day = DateTime(at.year, at.month, at.day);
    final today = DateTime(now.year, now.month, now.day);
    final diff = today.difference(day).inDays;
    if (diff <= 0) return t.workspace.todayLabel;
    if (diff == 1) return t.workspace.yesterdayLabel;
    if (diff <= 7) return t.workspace.daysAgoLabel(n: diff);
    return '${at.month} 月 ${at.day} 日';
  }

  String _progressLabel(UnifiedComicHistory record) {
    final page = '${record.pageIndex + 1} ${t.workspace.pageUnit}';
    if (record.chapterTitle.isEmpty) return page;
    return '${record.chapterTitle} · $page';
  }
}

/// 真实封面缩略图：有在线/缓存封面字段时走 [CoverWidget]，无封面时优雅回退书脊色块。
class _ComicCoverThumb extends StatelessWidget {
  const _ComicCoverThumb({required this.record});

  final UnifiedComicHistory record;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final comic = unifiedComicFromUnifiedHistory(record);
    final cover = comic.cover;
    final hasCoverSource =
        cover.url.trim().isNotEmpty || cover.cachePath.trim().isNotEmpty;

    final fallback = Container(
      width: 84,
      height: 120,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            scheme.primary.withValues(alpha: 0.9),
            scheme.tertiary.withValues(alpha: 0.65),
          ],
        ),
      ),
      alignment: Alignment.bottomLeft,
      padding: const EdgeInsets.all(8),
      child: Text(
        record.title,
        maxLines: 3,
        overflow: TextOverflow.ellipsis,
        style: theme.textTheme.labelSmall?.copyWith(
          color: scheme.onPrimary,
          fontWeight: FontWeight.w700,
          height: 1.15,
        ),
      ),
    );

    if (!hasCoverSource) return fallback;

    return SizedBox(
      width: 84,
      height: 120,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Stack(
          fit: StackFit.expand,
          children: [
            fallback,
            CoverWidget(
              fileServer: cover.url,
              path: cover.cachePath,
              id: record.comicId,
              pictureType: PictureType.cover,
              from: record.source,
              roundedCorner: false,
              width: 84,
              height: 120,
            ),
          ],
        ),
      ),
    );
  }
}
