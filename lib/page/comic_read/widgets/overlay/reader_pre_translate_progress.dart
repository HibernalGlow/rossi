import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:venire_design_system/venire_design_system.dart'
    show M3ELoadingIndicator;
import 'package:zephyr/cubit/comic_read_preference_cubit.dart';
import 'package:zephyr/icons/icons.dart';
import 'package:zephyr/page/comic_read/cubit/reader_cubit.dart';
import 'package:zephyr/reader/chapter_pre_translate_controller.dart';

/// 阅读器正文上的整章预处理实时进度胶囊。
///
/// - 仅在整章预翻译运行中、已暂停、或存在失败页时显示；
/// - 顶栏展开（`isMenuVisible` 或常驻顶栏）时自动隐藏，避免与顶栏译文芯片重复；
/// - 贴在顶部安全区下方居中，不遮挡底部页码与幻灯片读数，且仅胶囊区域响应暂停/续跑/重试点击。
class ReaderPreTranslateProgressOverlay extends StatelessWidget {
  const ReaderPreTranslateProgressOverlay({super.key});

  @override
  Widget build(BuildContext context) {
    final chapter = ChapterPreTranslateController.instance;
    final menuVisible = context.select<ReaderCubit, bool>(
      (c) => c.state.isMenuVisible,
    );
    final topBarPinned = context.watchEffectiveReadSetting().topBarPinned;

    return ListenableBuilder(
      listenable: chapter,
      builder: (context, _) {
        final shouldShow =
            !menuVisible &&
            !topBarPinned &&
            chapter.totalPages > 0 &&
            (chapter.isRunning ||
                chapter.isPaused ||
                (chapter.isCompleted && chapter.hasFailed));
        if (!shouldShow) {
          return const Positioned(top: 0, left: 0, child: SizedBox.shrink());
        }

        final theme = Theme.of(context);
        final scheme = theme.colorScheme;
        final eta = chapter.formatEstimatedRemaining();
        final isError = !chapter.isRunning && chapter.hasFailed;
        final statusText = chapter.isRunning
            ? '${chapter.compactStageLabel}'
                  '${chapter.activePage != null ? ' · P${chapter.activePage! + 1}' : ''}'
            : chapter.isPaused
            ? '预译已暂停'
            : '预译完成 · 失败 ${chapter.failedCount}';

        final countText =
            '${chapter.doneCount}/${chapter.totalPages} (${chapter.progressPercent}%)'
            '${eta != null ? ' · 约 $eta' : ''}';

        return Positioned(
          top: MediaQuery.paddingOf(context).top + 10,
          left: 16,
          right: 16,
          child: Center(
            child: Material(
              color: Colors.transparent,
              child: Container(
                constraints: const BoxConstraints(maxWidth: 360),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHigh.withValues(alpha: 0.94),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: isError
                        ? scheme.error.withValues(alpha: 0.4)
                        : scheme.outlineVariant.withValues(alpha: 0.45),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.14),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(10, 6, 6, 6),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (chapter.isRunning &&
                              !MediaQuery.disableAnimationsOf(context))
                            const SizedBox.square(
                              dimension: 15,
                              child: M3ELoadingIndicator(size: 16),
                            )
                          else
                            GlyphIcon(
                              isError
                                  ? AppGlyphs.error
                                  : chapter.isPaused
                                  ? AppGlyphs.pauseCircle
                                  : AppGlyphs.translate,
                              size: 15,
                              color: isError ? scheme.error : scheme.primary,
                            ),
                          const SizedBox(width: 7),
                          Flexible(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  statusText,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.labelMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                    color: isError
                                        ? scheme.error
                                        : scheme.onSurface,
                                    height: 1.15,
                                  ),
                                ),
                                Text(
                                  countText,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    fontSize: 10.5,
                                    color: scheme.onSurfaceVariant,
                                    height: 1.15,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 6),
                          if (chapter.isRunning)
                            _CompactOverlayAction(
                              icon: AppGlyphs.pause,
                              tooltip: '暂停整章预翻译',
                              onTap: chapter.pause,
                            )
                          else if (chapter.isPaused)
                            _CompactOverlayAction(
                              icon: AppGlyphs.play,
                              tooltip: '续跑整章预翻译',
                              onTap: () => unawaited(chapter.resume()),
                            ),
                          if (!chapter.isRunning && chapter.hasFailed)
                            _CompactOverlayAction(
                              icon: AppGlyphs.refresh,
                              tooltip: '重试失败页',
                              onTap: () => unawaited(chapter.retryFailed()),
                            ),
                          _CompactOverlayAction(
                            icon: AppGlyphs.close,
                            tooltip: '停止并隐藏',
                            onTap: chapter.cancel,
                          ),
                        ],
                      ),
                    ),
                    LinearProgressIndicator(
                      value: chapter.progress,
                      minHeight: 2.5,
                      backgroundColor: scheme.surfaceContainerHighest,
                      color: isError ? scheme.error : scheme.primary,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _CompactOverlayAction extends StatelessWidget {
  const _CompactOverlayAction({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final Glyph icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Tooltip(
      message: tooltip,
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(5),
          child: GlyphIcon(icon, size: 14, color: scheme.onSurfaceVariant),
        ),
      ),
    );
  }
}
