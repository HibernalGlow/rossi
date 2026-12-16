import 'dart:math' as math;
import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/icons/icons.dart';
import 'package:zephyr/reader/animated_frame_controller.dart';
import 'package:zephyr/widgets/motion/action_bubble.dart';
import 'package:zephyr/widgets/motion/expressive_motion.dart';
import 'package:venire_design_system/venire_design_system.dart';

/// 动图逐帧缩略图条（用于底栏展开缩略图时按每一帧显示动图内容）。
class AnimatedFrameThumbnailStrip extends StatefulWidget {
  const AnimatedFrameThumbnailStrip({
    super.key,
    required this.session,
    this.height = 104,
    this.originalAspectRatio = false,
    this.embedded = false,
    this.onOpenOverview,
  });

  final AnimatedFrameSession session;
  final double height;
  final bool originalAspectRatio;
  final bool embedded;
  final VoidCallback? onOpenOverview;

  @override
  State<AnimatedFrameThumbnailStrip> createState() =>
      _AnimatedFrameThumbnailStripState();
}

class _AnimatedFrameThumbnailStripState
    extends State<AnimatedFrameThumbnailStrip> {
  late final ScrollController _scrollController;
  static const double _desktopTileWidth = 76.0;
  static const double _mobileTileWidth = 64.0;
  static const double _tileSpacing = 7.0;

  double _baseTileWidth = _desktopTileWidth;
  double _tileHeight = 88;
  bool _followCurrent = true;
  bool _scrolledAway = false;
  int _lastCenteredFrame = -1;

  double get _frameAspectRatio {
    final meta = widget.session.metadata;
    if (meta == null || meta.width <= 0 || meta.height <= 0) return 1.0;
    return meta.width / meta.height;
  }

  double get _tileWidth => widget.originalAspectRatio
      ? (_tileHeight * _frameAspectRatio).clamp(44.0, 148.0)
      : _baseTileWidth;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController()..addListener(_onScrollChanged);
    widget.session.addListener(_onSessionChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scrollToFrame(widget.session.currentFrameIndex, animate: false);
    });
  }

  @override
  void didUpdateWidget(covariant AnimatedFrameThumbnailStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.session, widget.session)) {
      oldWidget.session.removeListener(_onSessionChanged);
      widget.session.addListener(_onSessionChanged);
      _followCurrent = true;
      _scrolledAway = false;
      _lastCenteredFrame = -1;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _scrollToFrame(widget.session.currentFrameIndex, animate: false);
      });
    }
  }

  @override
  void dispose() {
    widget.session.removeListener(_onSessionChanged);
    _scrollController.dispose();
    super.dispose();
  }

  void _onSessionChanged() {
    if (!mounted) return;
    final current = widget.session.currentFrameIndex;
    if (_followCurrent && current != _lastCenteredFrame) {
      // 播放过程中仅当当前帧接近移出可视区时平滑跟进，避免高速播放造成滚动抖动。
      _ensureFrameVisible(current);
    }
  }

  double _idealOffsetForFrame(int index) {
    if (!_scrollController.hasClients) return 0.0;
    final viewportWidth = _scrollController.position.viewportDimension;
    final itemStart = 8.0 + index * (_tileWidth + _tileSpacing);
    final target = itemStart + _tileWidth / 2 - viewportWidth / 2;
    return target.clamp(0.0, _scrollController.position.maxScrollExtent);
  }

  void _ensureFrameVisible(int index) {
    if (!_scrollController.hasClients) return;
    final viewportWidth = _scrollController.position.viewportDimension;
    final itemStart = 8.0 + index * (_tileWidth + _tileSpacing);
    final itemEnd = itemStart + _tileWidth;
    final currentOffset = _scrollController.offset;
    final margin = _tileWidth * 0.6;
    if (itemStart < currentOffset + margin ||
        itemEnd > currentOffset + viewportWidth - margin) {
      _scrollToFrame(index, animate: !widget.session.isPlaying);
    }
  }

  void _scrollToFrame(int index, {bool animate = true}) {
    if (!_scrollController.hasClients) return;
    if (index < 0 || index >= widget.session.frames.length) return;
    _lastCenteredFrame = index;
    final target = _idealOffsetForFrame(index);
    if (animate && !MediaQuery.disableAnimationsOf(context)) {
      _scrollController.animateTo(
        target,
        duration: ExpressiveMotion.spatialDuration,
        curve: ExpressiveMotion.spatialCurve,
      );
    } else {
      _scrollController.jumpTo(target);
    }
  }

  void _onScrollChanged() {
    if (!mounted || !_scrollController.hasClients) return;
    if (_followCurrent) {
      if (_scrolledAway) setState(() => _scrolledAway = false);
      return;
    }
    final ideal = _idealOffsetForFrame(widget.session.currentFrameIndex);
    final away = (_scrollController.offset - ideal).abs() > (_tileWidth * 2.2);
    if (away != _scrolledAway) {
      setState(() => _scrolledAway = away);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.session,
      builder: (context, _) {
        final frames = widget.session.frames;
        if (frames.isEmpty) return const SizedBox.shrink();
        final theme = Theme.of(context);
        final scheme = theme.colorScheme;
        final currentFrame = widget.session.currentFrameIndex;

        final reel = NotificationListener<UserScrollNotification>(
          onNotification: (notification) {
            if (notification.direction != ScrollDirection.idle) {
              _followCurrent = false;
            }
            return false;
          },
          child: ScrollConfiguration(
            behavior: ScrollConfiguration.of(context).copyWith(
              dragDevices: {
                PointerDeviceKind.touch,
                PointerDeviceKind.mouse,
                PointerDeviceKind.trackpad,
              },
            ),
            child: ListView.builder(
              key: const ValueKey('reader-animated-frame-strip-list'),
              controller: _scrollController,
              scrollDirection: Axis.horizontal,
              itemCount: frames.length,
              itemExtent: _tileWidth + _tileSpacing,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              itemBuilder: (context, index) {
                final frame = frames[index];
                final isActive = index == currentFrame;
                return Padding(
                  padding: const EdgeInsetsDirectional.only(end: _tileSpacing),
                  child: _buildFrameTile(
                    theme: theme,
                    frame: frame,
                    isActive: isActive,
                  ),
                );
              },
            ),
          ),
        );

        final fadedReel = ShaderMask(
          shaderCallback: (bounds) => const LinearGradient(
            colors: [
              Colors.transparent,
              Colors.white,
              Colors.white,
              Colors.transparent,
            ],
            stops: [0.0, 0.04, 0.96, 1.0],
          ).createShader(bounds),
          blendMode: BlendMode.dstIn,
          child: reel,
        );

        final content = Container(
          key: const ValueKey('reader-animated-frame-strip'),
          height: widget.height,
          padding: widget.embedded
              ? const EdgeInsets.fromLTRB(6, 8, 6, 4)
              : const EdgeInsets.symmetric(vertical: 6, horizontal: 6),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final targetBaseWidth = constraints.maxWidth < 520
                  ? _mobileTileWidth
                  : _desktopTileWidth;
              if (_tileHeight != constraints.maxHeight ||
                  _baseTileWidth != targetBaseWidth) {
                _tileHeight = constraints.maxHeight;
                _baseTileWidth = targetBaseWidth;
              }
              return ActionBubbleRegion(
                child: Stack(
                  children: [
                    fadedReel,
                    PositionedDirectional(
                      top: 4,
                      start: 8,
                      child: Material(
                        color: scheme.secondaryContainer.withValues(alpha: 0.92),
                        elevation: 1,
                        shape: RoundedSuperellipseBorder(
                          borderRadius: BorderRadius.circular(999),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          key: const ValueKey('reader-animated-strip-play-toggle'),
                          onTap: () {
                            HapticFeedback.selectionClick();
                            widget.session.togglePlayPause();
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                GlyphIcon(
                                  widget.session.isPlaying
                                      ? AppGlyphs.pause
                                      : AppGlyphs.play,
                                  size: 11,
                                  color: scheme.onSecondaryContainer,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  '${currentFrame + 1}/${frames.length} 帧',
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    fontSize: 10.5,
                                    color: scheme.onSecondaryContainer,
                                    fontWeight: FontWeight.w700,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (_scrolledAway)
                      PositionedDirectional(
                        bottom: 6,
                        end: 8,
                        child: Material(
                          color: scheme.primaryContainer,
                          elevation: 2,
                          shape: RoundedSuperellipseBorder(
                            borderRadius: BorderRadius.circular(999),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            onTap: () {
                              HapticFeedback.selectionClick();
                              setState(() {
                                _followCurrent = true;
                                _scrolledAway = false;
                              });
                              _scrollToFrame(currentFrame, animate: true);
                            },
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  GlyphIcon(
                                    AppGlyphs.target,
                                    size: 13,
                                    color: scheme.onPrimaryContainer,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    '回当前帧',
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: scheme.onPrimaryContainer,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
        );

        if (widget.embedded) return content;

        return Material(
          key: const ValueKey('reader-thumbnail-surface'),
          color: scheme.surfaceContainerLow,
          elevation: 3,
          borderRadius: BorderRadius.circular(28),
          clipBehavior: Clip.antiAlias,
          child: content,
        );
      },
    );
  }

  Widget _buildFrameTile({
    required ThemeData theme,
    required AnimatedFrameItem frame,
    required bool isActive,
  }) {
    final activeBorderColor = theme.colorScheme.primary;
    return ActionBubbleTarget(
      corner: 16,
      child: VenireElasticButton(
        enabled: !MediaQuery.disableAnimationsOf(context),
        child: Semantics(
          label: '第 ${frame.index + 1} 帧',
          selected: isActive,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(isActive ? 16 : 10),
              onTap: () {
                HapticFeedback.selectionClick();
                _followCurrent = true;
                widget.session.seekToFrame(frame.index, pause: true);
              },
              child: AnimatedContainer(
                duration: ExpressiveMotion.duration(
                  context,
                  ExpressiveMotion.spatialDuration,
                ),
                curve: ExpressiveMotion.spatialCurve,
                key: ValueKey('reader-frame-tile-${frame.index}'),
                width: _tileWidth,
                height: double.infinity,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(isActive ? 16 : 10),
                  border: Border.all(
                    color: isActive
                        ? activeBorderColor
                        : theme.colorScheme.outlineVariant.withValues(
                            alpha: 0.35,
                          ),
                    width: isActive ? 2.2 : 1.0,
                  ),
                  boxShadow: isActive
                      ? [
                          BoxShadow(
                            color: activeBorderColor.withValues(alpha: 0.28),
                            blurRadius: 6,
                          ),
                        ]
                      : null,
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(isActive ? 14 : 9),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      ColoredBox(
                        color: Colors.black.withValues(alpha: 0.35),
                        child: RawImage(
                          image: frame.image,
                          fit: widget.originalAspectRatio
                              ? BoxFit.contain
                              : BoxFit.cover,
                        ),
                      ),
                      Positioned(
                        bottom: 4,
                        left: 4,
                        right: 4,
                        child: Center(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 1.5,
                            ),
                            decoration: BoxDecoration(
                              color: isActive
                                  ? theme.colorScheme.primary
                                  : Colors.black.withValues(alpha: 0.68),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              '${frame.index + 1}',
                              maxLines: 1,
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: isActive
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: isActive
                                    ? theme.colorScheme.onPrimary
                                    : Colors.white,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 单页动图底栏帧进度条（与多页进度条视觉一致，支持拖动选帧、播放/暂停与点击打开完整内容）。
class AnimatedFrameProgressBar extends StatelessWidget {
  const AnimatedFrameProgressBar({
    super.key,
    required this.session,
    required this.onOpenOverview,
    this.embedded = false,
  });

  final AnimatedFrameSession session;
  final VoidCallback onOpenOverview;
  final bool embedded;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isCompactMobile = MediaQuery.sizeOf(context).width < 600;
    final barHeight = isCompactMobile ? 46.0 : 52.0;

    return ListenableBuilder(
      listenable: session,
      builder: (context, _) {
        final total = math.max(1, session.frameCount);
        final current = session.currentFrameIndex.clamp(0, total - 1);
        final inner = Container(
          key: const ValueKey('reader-animated-progress-bar'),
          height: barHeight,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Row(
            children: [
              IconButton(
                key: const ValueKey('reader-animated-play-pause'),
                tooltip: session.isPlaying ? '暂停动图' : '播放动图',
                visualDensity: VisualDensity.compact,
                onPressed: () {
                  HapticFeedback.selectionClick();
                  session.togglePlayPause();
                },
                icon: GlyphIcon(
                  session.isPlaying ? AppGlyphs.pause : AppGlyphs.play,
                  size: 18,
                  color: scheme.primary,
                ),
              ),
              Expanded(
                child: M3ESlider(
                  value: current.toDouble(),
                  min: 0,
                  max: (total - 1).toDouble(),
                  divisions: total > 1 ? total - 1 : null,
                  onChanged: (value) {
                    session.seekToFrame(value.round(), pause: true);
                  },
                ),
              ),
              const SizedBox(width: 6),
              Tooltip(
                message: '完整内容与动图信息 · 点击展开全部帧',
                child: Material(
                  key: const ValueKey('reader-animated-progress-count'),
                  color: scheme.secondaryContainer,
                  shape: RoundedSuperellipseBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      onOpenOverview();
                    },
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        maxWidth: 132,
                        minHeight: 34,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            GlyphIcon(
                              AppGlyphs.gridPlus,
                              size: 14,
                              color: scheme.onSecondaryContainer,
                            ),
                            const SizedBox(width: 5),
                            Flexible(
                              child: Text(
                                '${current + 1} / $total 帧',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.labelMedium?.copyWith(
                                  color: scheme.onSecondaryContainer,
                                  fontWeight: FontWeight.w600,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );

        if (embedded) return Expanded(child: inner);
        return Expanded(
          child: Material(
            key: const ValueKey('reader-progress-surface'),
            color: scheme.surfaceContainerLow,
            elevation: 3,
            borderRadius: BorderRadius.circular(28),
            clipBehavior: Clip.antiAlias,
            child: inner,
          ),
        );
      },
    );
  }
}

/// 完整内容弹窗顶部的动图元信息摘要卡（展示总图片/帧数、分辨率、时长、帧率与文件大小）。
class AnimatedImageInfoCard extends StatelessWidget {
  const AnimatedImageInfoCard({
    super.key,
    required this.session,
  });

  final AnimatedFrameSession session;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return ListenableBuilder(
      listenable: session,
      builder: (context, _) {
        final meta = session.metadata;
        if (meta == null) return const SizedBox.shrink();
        final current = session.currentFrameIndex + 1;
        final currentDelay = session.currentFrame?.durationMs ?? 0;

        return Container(
          key: const ValueKey('reader-animated-info-card'),
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: scheme.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: scheme.outlineVariant.withValues(alpha: 0.45),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: scheme.primaryContainer,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        GlyphIcon(
                          AppGlyphs.play,
                          size: 12,
                          color: scheme.onPrimaryContainer,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          meta.typeLabel,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: scheme.onPrimaryContainer,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      meta.frameCountSummary,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  FilledButton.tonalIcon(
                    onPressed: session.togglePlayPause,
                    style: FilledButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                    ),
                    icon: GlyphIcon(
                      session.isPlaying ? AppGlyphs.pause : AppGlyphs.play,
                      size: 14,
                    ),
                    label: Text(session.isPlaying ? '暂停' : '播放'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  _MetaPill(
                    icon: AppGlyphs.photos,
                    label: '图片数',
                    value: '${meta.frameCount} 张',
                  ),
                  _MetaPill(
                    icon: AppGlyphs.layers,
                    label: '当前帧',
                    value: '#$current / ${meta.frameCount} (${currentDelay}ms)',
                  ),
                  _MetaPill(
                    icon: AppGlyphs.cropFree,
                    label: '分辨率',
                    value: meta.resolutionLabel,
                  ),
                  _MetaPill(
                    icon: AppGlyphs.speed,
                    label: '时长 / 帧率',
                    value: '${meta.formattedDuration} · ${meta.formattedFps}',
                  ),
                  _MetaPill(
                    icon: AppGlyphs.compress,
                    label: '大小',
                    value: meta.formattedFileSize,
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

class _MetaPill extends StatelessWidget {
  const _MetaPill({
    required this.icon,
    required this.label,
    required this.value,
  });

  final Glyph icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          GlyphIcon(icon, size: 12, color: scheme.onSurfaceVariant),
          const SizedBox(width: 4),
          Text(
            '$label: ',
            style: theme.textTheme.labelSmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          Text(
            value,
            style: theme.textTheme.labelSmall?.copyWith(
              fontWeight: FontWeight.w700,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
