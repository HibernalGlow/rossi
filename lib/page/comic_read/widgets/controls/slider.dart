import 'dart:async';
import 'dart:ui';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:zephyr/cubit/comic_read_preference_cubit.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/icons/icons.dart';
import 'package:zephyr/page/comic_read/cubit/reader_cubit.dart';
import 'package:zephyr/page/comic_read/model/reader_jump_history.dart';
import 'package:zephyr/page/comic_read/widgets/chrome/reader_page_overview_sheet.dart';
import 'package:zephyr/page/comic_read/widgets/layout/read_layout.dart';
import 'package:zephyr/service/reader/reader_session_coordinator.dart';
import 'package:zephyr/service/reader/reader_thumbnail_service.dart';
import 'package:venire_design_system/venire_design_system.dart';
import 'package:zephyr/util/theme/expressive_theme_controller.dart';
import 'package:zephyr/util/context/context_extensions.dart';
import 'package:zephyr/widgets/common_popup.dart';
import 'package:zephyr/config/global/global_setting.dart';

class SliderWidget extends StatefulWidget {
  final int Function()? getCurrentChapterSlotCount;
  final int Function(int globalSlot)? mapGlobalToLocalSlot;
  final int Function(int localSlot)? mapLocalToGlobalSlot;
  final bool Function(int globalSlot)? isTransitionSlot;
  final String transitionLabel;

  /// 提交跳页的唯一出口 —— 必须走阅读页那份带「跳完回读、没落地补一跳」的实现，
  /// 滑块自己 `jumpToPage` 会静默不落地（见 `didLandOnSlot`）。
  final ValueChanged<int>? onJumpToSlot;

  /// 同话内返回/前进跳转落点刻度（已按 RTL 方向归一化）。
  final ReaderJumpSliderMarks? jumpMarks;

  /// 嵌入底部缩略图/进度组合面板时，复用父级材质和圆角。
  final bool embedded;

  const SliderWidget({
    super.key,
    this.getCurrentChapterSlotCount,
    this.mapGlobalToLocalSlot,
    this.mapLocalToGlobalSlot,
    this.isTransitionSlot,
    this.transitionLabel = '',
    this.onJumpToSlot,
    this.jumpMarks,
    this.embedded = false,
  });

  @override
  State<SliderWidget> createState() => _SliderWidgetState();
}

class _SliderWidgetState extends State<SliderWidget> {
  // 悬浮层的收起与跳页是两个互不相干的动作，必须各自一个 Timer：合成一个字段时，
  // 鼠标在轨道上移动会 cancel 掉「待跳页」那个 Timer，于是滑块动了、页面永远不跳。
  Timer? _overlayHideTimer; // 悬停提示的延时收起
  Timer? _jumpTimer; // 拖动防抖后提交跳页
  Timer? _comicRollingTimer; // 漫画本身是否在滚动
  OverlayEntry? _overlayEntry;
  String _previewMessage = '';
  int? _previewSlot;
  bool _previewVisible = false;
  double? _previewGlobalX;
  int? _lastHapticStep;
  int? _pendingJumpSlot;

  void _commitJump(ReaderCubit cubit, int targetGlobalSlot) {
    _jumpTimer?.cancel();
    _pendingJumpSlot = null;
    final commit = widget.onJumpToSlot;
    if (commit != null) {
      commit(targetGlobalSlot);
    } else {
      unawaited(ReaderSessionCoordinator.instance.jumpTo(targetGlobalSlot));
    }
    _comicRollingTimer?.cancel();
    _comicRollingTimer = Timer(const Duration(milliseconds: 300), () {
      cubit.updateSliderRolling(false);
      cubit.updateIsComicRolling(false);
      _hidePreview();
    });
  }

  @override
  void dispose() {
    _overlayHideTimer?.cancel();
    _jumpTimer?.cancel();
    _comicRollingTimer?.cancel();
    _overlayEntry?.remove();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isCompactMobile = MediaQuery.sizeOf(context).width < 600;
    final barHeight = isCompactMobile ? 46.0 : 52.0;
    final content = Container(
      height: barHeight,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: _SliderContents(
        configuration: widget,
        owner: this,
        compact: isCompactMobile,
      ),
    );

    // 与缩略图同处一张面板时复用父级材质。
    if (widget.embedded) return Expanded(child: content);

    if (ExpressiveThemeController.instance.isCalmTheme) {
      final c = context.calm;
      return Expanded(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
            child: Container(
              height: barHeight,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                color: c.surface.withValues(alpha: 0.94),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: c.border),
                boxShadow: c.shadowMd,
              ),
              child: _SliderContents(
                configuration: widget,
                owner: this,
                compact: isCompactMobile,
              ),
            ),
          ),
        ),
      );
    }

    return Expanded(
      // 独立进度面板使用主题的 Expressive 实色表面。
      child: Material(
        key: const ValueKey('reader-progress-surface'),
        color: context.theme.colorScheme.surfaceContainerLow,
        elevation: 3,
        borderRadius: BorderRadius.circular(28),
        clipBehavior: Clip.antiAlias,
        child: content,
      ),
    );
  }

  void _showOverlayToast(
    String message, {
    int? slotIndex,
    double? globalX,
  }) {
    _previewMessage = message;
    _previewSlot = slotIndex;
    if (globalX != null) _previewGlobalX = globalX;
    _previewVisible = true;
    if (_overlayEntry != null) {
      // 悬停/拖动只更新内容，保留正在进行的托盘入场和物理速度。
      _overlayEntry!.markNeedsBuild();
      return;
    }
    _overlayEntry = OverlayEntry(builder: _buildPreviewOverlay);
    Overlay.of(context).insert(_overlayEntry!);
  }

  void _hidePreview() {
    if (_overlayEntry == null) return;
    _previewVisible = false;
    _overlayEntry!.markNeedsBuild();
  }

  void _removeHiddenPreview() {
    if (_previewVisible || !mounted) return;
    _overlayEntry?.remove();
    _overlayEntry?.dispose();
    _overlayEntry = null;
  }

  Widget _buildPreviewOverlay(BuildContext overlayContext) {
    final coordinator = ReaderSessionCoordinator.instance;
    final slot = _previewSlot;
    final thumbnail = slot != null && coordinator.hasActiveSession;
    final size = thumbnail ? const Size(104, 148) : const Size(280, 128);
    final overlayBox =
        Overlay.of(context).context.findRenderObject()! as RenderBox;
    final sourceBox = context.findRenderObject()! as RenderBox;
    final sourceCenter = overlayBox.globalToLocal(
      sourceBox.localToGlobal(sourceBox.size.center(Offset.zero)),
    );
    final desiredCenterX = _previewGlobalX != null
        ? overlayBox.globalToLocal(Offset(_previewGlobalX!, 0)).dx
        : sourceCenter.dx;
    final maxLeft = (overlayBox.size.width - size.width - 12).clamp(
      12.0,
      double.infinity,
    );
    final left = (desiredCenterX - size.width / 2).clamp(12.0, maxLeft);
    final bottom = 88.0 + overlayContext.bottomSafeHeight;
    final previewOrigin = Offset(
      left,
      overlayBox.size.height - bottom - size.height,
    );
    final source = Offset(desiredCenterX, sourceCenter.dy);
    final setting = context.read<GlobalSettingCubit>().state;
    final reduced =
        setting.readSetting.noAnimation ||
        setting.eInkSetting.enabled ||
        MediaQuery.disableAnimationsOf(context);
    // 预览要的是「这一格显示的那一页」，所以按显示顺序取，不是按页表下标取
    // （开了页面排序之后两者不等价）。
    final ordered = coordinator.orderedDocs;
    final doc = thumbnail && slot < ordered.length ? ordered[slot] : null;
    return Positioned(
      bottom: bottom,
      left: left,
      child: IgnorePointer(
        child: MediaQuery(
            data: MediaQuery.of(overlayContext)
                .copyWith(disableAnimations: reduced),
            child: CommonPopupOverlayMotion(
              size: size,
              anchor: Rect.fromCenter(
                center: source - previewOrigin,
                width: 48,
                height: 24,
              ),
              visible: _previewVisible,
              onDismissed: _removeHiddenPreview,
              child: Material(
                color: overlayContext.theme.colorScheme.surfaceContainerHigh,
                elevation: 3,
                borderRadius: BorderRadius.circular(24),
                clipBehavior: Clip.antiAlias,
                child: Padding(
                  padding: const EdgeInsets.all(6),
                  child: thumbnail
                      ? Column(
                          children: [
                            Expanded(
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(18),
                                child: ReaderThumbnailWidget(
                                  index: slot,
                                  doc: doc,
                                  localSource: coordinator.localSource,
                                  comicId: coordinator.comicId ?? '',
                                  from: coordinator.from ?? '',
                                  fit: BoxFit.cover,
                                ),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              _previewMessage.startsWith('#') ||
                                      _previewMessage.contains(
                                        t.reader.chapterShort,
                                      )
                                  ? _previewMessage
                                  : '第 $_previewMessage 页',
                              style: overlayContext.theme.textTheme.labelSmall
                                  ?.copyWith(
                                    color: overlayContext
                                        .theme
                                        .colorScheme
                                        .primary,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                            ),
                          ],
                        )
                      : Center(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                              ),
                              child: Text(
                                _previewMessage,
                                style: TextStyle(
                                  fontSize:
                                      int.tryParse(_previewMessage) != null
                                      ? 60
                                      : 34,
                                  color: overlayContext
                                      .theme
                                      .colorScheme
                                      .onSurface,
                                ),
                              ),
                            ),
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

class _SliderContents extends StatelessWidget {
  const _SliderContents({
    required this.configuration,
    required this.owner,
    this.compact = false,
  });

  final SliderWidget configuration;
  final _SliderWidgetState owner;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<ReaderCubit>();
    final totalSlots = context.select(
      (ReaderCubit cubit) => cubit.state.totalSlots,
    );
    // 只订阅有效 readMode：RTL 翻转只跟它有关，需同时监听全局与本漫覆盖。
    final effectiveReadMode = context.watchEffectiveReadMode();
    final isRtl = isReverseRowReadMode(effectiveReadMode);
    final sliderValue = context.select(
      (ReaderCubit cubit) => cubit.state.sliderValue,
    );
    final globalMaxValue = totalSlots > 0 ? totalSlots.toDouble() - 1 : 0;
    final safeGlobalSliderValue = sliderValue
        .clamp(0.0, globalMaxValue)
        .toDouble();
    final currentChapterSlotCount =
        configuration.getCurrentChapterSlotCount?.call() ?? totalSlots;
    final localMaxValue = currentChapterSlotCount > 0
        ? currentChapterSlotCount.toDouble() - 1
        : 0.0;
    final mappedLocalSliderValue =
        configuration.mapGlobalToLocalSlot?.call(
          safeGlobalSliderValue.round(),
        ) ??
        safeGlobalSliderValue.round();
    final safeSliderValue = mappedLocalSliderValue.toDouble().clamp(
      0.0,
      localMaxValue,
    );

    final effective = context.watchEffectiveReadSetting();
    final doublePageMode = effective.doublePageMode;
    final doublePageLeadingBlank = effective.doublePageLeadingBlank;
    final insertLeadingBlank = doublePageMode && doublePageLeadingBlank;
    final sliderDisplayPage = getDisplayPageNumber(
      slotIndex: safeSliderValue.round(),
      enableDoublePage: doublePageMode,
      insertLeadingBlank: insertLeadingBlank,
    );
    final currentGlobalSlot = safeGlobalSliderValue.round();
    final isCurrentTransitionSlot =
        configuration.isTransitionSlot?.call(currentGlobalSlot) ?? false;
    final effectiveTransitionLabel = configuration.transitionLabel.isEmpty
        ? t.reader.chapterTransition
        : configuration.transitionLabel;
    final sliderLabelText = isCurrentTransitionSlot
        ? effectiveTransitionLabel
        : sliderDisplayPage.toString();

    if (safeGlobalSliderValue != sliderValue) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!owner.mounted) return;
        cubit.updateSliderChanged(safeGlobalSliderValue);
      });
    }

    final scheme = context.theme.colorScheme;
    final isCalm = ExpressiveThemeController.instance.isCalmTheme;
    final totalDivisions = localMaxValue > 0 ? localMaxValue.toInt() : 0;
    // 页数很多时自动抽稀可见刻度点（约 32 个），避免点挤成实线；divisions 仍保持逐页精确。
    final dotStride = totalDivisions <= 36
        ? 1
        : (totalDivisions / 32).ceil();

    // 从右到左阅读时反转滑杆：起始页落在右侧，拖动方向与翻页方向一致。
    final track = SliderTheme(
      data: SliderTheme.of(context).copyWith(
        trackHeight: compact ? 10 : 12,
        thumbShape: const HandleThumbShape(),
        thumbSize: WidgetStatePropertyAll(
          compact ? const Size(4, 24) : const Size(4, 30),
        ),
        trackShape: const GappedSliderTrackShape(),
        trackGap: 4,
        tickMarkShape: _ReaderSteppedTickMarkShape(
          radius: compact ? 1.8 : 2.1,
          stride: dotStride,
        ),
        activeTickMarkColor: isCalm
            ? Colors.white.withValues(alpha: 0.72)
            : scheme.onPrimary.withValues(alpha: 0.72),
        inactiveTickMarkColor: isCalm
            ? context.calm.text.withValues(alpha: 0.45)
            : scheme.onSecondaryContainer.withValues(alpha: 0.5),
        overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
        activeTrackColor: isCalm ? context.calm.accent : scheme.primary,
        inactiveTrackColor: isCalm
            ? context.calm.surface2
            : scheme.secondaryContainer,
        thumbColor: isCalm ? context.calm.accent : scheme.primary,
        overlayColor: isCalm
            ? context.calm.accentSoft
            : scheme.primary.withValues(alpha: 0.16),
        showValueIndicator: ShowValueIndicator.never,
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          double? globalXForStep(int step) {
            if (localMaxValue <= 0 || constraints.maxWidth <= 0) return null;
            final box = context.findRenderObject();
            if (box is! RenderBox) return null;
            final ratio = (step / localMaxValue).clamp(0.0, 1.0);
            final visualRatio = isRtl ? 1.0 - ratio : ratio;
            const horizontalInset = 14.0;
            final usableWidth = (constraints.maxWidth - horizontalInset * 2)
                .clamp(1.0, double.infinity);
            final localX = horizontalInset + visualRatio * usableWidth;
            return box.localToGlobal(Offset(localX, 0)).dx;
          }

          return MouseRegion(
            onHover: (event) {
              if (localMaxValue <= 0 || constraints.maxWidth <= 0) return;
              final rawPercent = (event.localPosition.dx / constraints.maxWidth)
                  .clamp(0.0, 1.0);
              // 镜像之后物理左端对应的是**最大**那一页 —— 悬停取页要按方向翻一次。
              final percent = isRtl ? 1.0 - rawPercent : rawPercent;
              final hoverStep = (percent * localMaxValue).round();
              final targetGlobalSlot =
                  configuration.mapLocalToGlobalSlot?.call(hoverStep) ??
                  hoverStep;
              final displayPage = getDisplayPageNumber(
                slotIndex: hoverStep,
                enableDoublePage: doublePageMode,
                insertLeadingBlank: insertLeadingBlank,
              );
              final toastMessage =
                  configuration.isTransitionSlot?.call(targetGlobalSlot) ??
                      false
                  ? effectiveTransitionLabel
                  : displayPage.toString();
              owner._showOverlayToast(
                toastMessage,
                slotIndex: targetGlobalSlot,
                globalX: event.position.dx,
              );
              owner._overlayHideTimer?.cancel();
              owner._overlayHideTimer = Timer(
                const Duration(milliseconds: 1400),
                () {
                  owner._hidePreview();
                },
              );
            },
            onExit: (_) {
              owner._overlayHideTimer?.cancel();
              owner._hidePreview();
            },
            // 镜像轨道与命中：Slider 自己认 Directionality（轨道从哪头填、拖拽
            // 坐标怎么换算都在内部反好），所以这里只换方向，不动 value。
            child: Directionality(
              textDirection: isRtl ? TextDirection.rtl : TextDirection.ltr,
              child: Slider(
                value: safeSliderValue,
                min: 0,
                max: localMaxValue,
                divisions: localMaxValue > 0 ? localMaxValue.toInt() : null,
                label: sliderLabelText,
                onChangeStart: (value) {
                  owner._lastHapticStep = value.round();
                },
                onChanged: (double newValue) {
                  final clampedLocalValue = newValue.clamp(0.0, localMaxValue);
                  final currentStep = clampedLocalValue.round();
                  final targetGlobalSlot =
                      configuration.mapLocalToGlobalSlot?.call(currentStep) ??
                      currentStep;
                  final targetGlobalValue = targetGlobalSlot.toDouble();
                  final isTransition =
                      configuration.isTransitionSlot?.call(targetGlobalSlot) ??
                      false;
                  if (owner._lastHapticStep != currentStep) {
                    if (isTransition) {
                      HapticFeedback.mediumImpact();
                    } else {
                      HapticFeedback.selectionClick();
                    }
                    owner._lastHapticStep = currentStep;
                  }

                  if (sliderValue != targetGlobalValue) {
                    cubit.updateSliderChanged(targetGlobalValue);
                  }

                  // 拖动标记要在第一次 onChanged 就立起来：等防抖 Timer 里才置位的话，
                  // 中间这 300ms 里 onPageChanged 会把滑块拽回画面当前那一页。
                  cubit.updateSliderRolling(true);
                  cubit.updateIsComicRolling(true);
                  owner._jumpTimer?.cancel();

                  final displayPage = getDisplayPageNumber(
                    slotIndex: currentStep,
                    enableDoublePage: doublePageMode,
                    insertLeadingBlank: insertLeadingBlank,
                  );
                  final toastMessage = isTransition
                      ? effectiveTransitionLabel
                      : displayPage.toString();
                  owner._showOverlayToast(
                    toastMessage,
                    slotIndex: targetGlobalSlot,
                    globalX: globalXForStep(currentStep),
                  );

                  owner._pendingJumpSlot = targetGlobalSlot;
                  owner._jumpTimer = Timer(
                    const Duration(milliseconds: 260),
                    () => owner._commitJump(cubit, targetGlobalSlot),
                  );
                },
                onChangeEnd: (_) {
                  owner._lastHapticStep = null;
                  final pending = owner._pendingJumpSlot;
                  if (pending != null) {
                    owner._commitJump(cubit, pending);
                  }
                },
              ),
            ),
          );
        },
      ),
    );
    final jumpMarks = configuration.jumpMarks;
    final trackWithMarks = jumpMarks == null || jumpMarks.isEmpty
        ? track
        : Stack(
            alignment: Alignment.center,
            children: [
              track,
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(
                    painter: _ReaderJumpMarksPainter(
                      marks: jumpMarks,
                      backColor: isCalm
                          ? context.calm.accent
                          : scheme.primary,
                      forwardColor: isCalm
                          ? context.calm.text.withValues(alpha: 0.65)
                          : scheme.tertiary,
                    ),
                  ),
                ),
              ),
            ],
          );
    return Row(
      children: [
        Expanded(child: trackWithMarks),
        const SizedBox(width: 8),
        Tooltip(
          message: '全部页面 · 点击快速跳转',
          child: Material(
            key: const ValueKey('reader-progress-count'),
            color: scheme.secondaryContainer,
            shape: RoundedSuperellipseBorder(
              borderRadius: BorderRadius.circular(18),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () {
                HapticFeedback.selectionClick();
                showReaderPageOverviewSheet(
                  context,
                  onJumpToSlot: configuration.onJumpToSlot,
                );
              },
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 118, minHeight: 34),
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
                          '$sliderLabelText / $currentChapterSlotCount',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.theme.textTheme.labelMedium?.copyWith(
                            color: scheme.onSecondaryContainer,
                            fontWeight: FontWeight.w600,
                            fontFeatures: const [FontFeature.tabularFigures()],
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
    );
  }
}

/// 离散分段圆点刻度绘制器：逐页显示清晰圆点，页数很多时按步长抽稀并始终保留首尾点。
class _ReaderSteppedTickMarkShape extends SliderTickMarkShape {
  const _ReaderSteppedTickMarkShape({required this.radius, this.stride = 1});

  final double radius;
  final int stride;

  @override
  Size getPreferredSize({
    required SliderThemeData sliderTheme,
    required bool isEnabled,
  }) => Size.fromRadius(radius);

  @override
  void paint(
    PaintingContext context,
    Offset center, {
    required RenderBox parentBox,
    required SliderThemeData sliderTheme,
    required Animation<double> enableAnimation,
    required TextDirection textDirection,
    required Offset thumbCenter,
    required bool isEnabled,
  }) {
    // 避免圆点与手柄直接重叠产生视觉噪点。
    if ((center.dx - thumbCenter.dx).abs() < 8.0) return;
    if (stride > 1) {
      final trackWidth = (parentBox.size.width - 28.0).clamp(1.0, double.infinity);
      final approxSlot = ((center.dx - 14.0) / trackWidth * 1000).round();
      final stepBucket = (1000 / 32).round();
      final nearEdge = center.dx < 20.0 || center.dx > parentBox.size.width - 20.0;
      if (!nearEdge && (approxSlot % stepBucket).abs() > 14) return;
    }
    final isActive = switch (textDirection) {
      TextDirection.ltr => center.dx < thumbCenter.dx,
      TextDirection.rtl => center.dx > thumbCenter.dx,
    };
    final color = isActive
        ? sliderTheme.activeTickMarkColor
        : sliderTheme.inactiveTickMarkColor;
    if (color == null) return;
    context.canvas.drawCircle(center, radius, Paint()..color = color);
  }
}

/// 在进度条轨道上叠加同话内的返回/前进跳转历史落点刻度。
class _ReaderJumpMarksPainter extends CustomPainter {
  const _ReaderJumpMarksPainter({
    required this.marks,
    required this.backColor,
    required this.forwardColor,
  });

  final ReaderJumpSliderMarks marks;
  final Color backColor;
  final Color forwardColor;

  @override
  void paint(Canvas canvas, Size size) {
    const horizontalInset = 14.0;
    final usableWidth = (size.width - horizontalInset * 2).clamp(
      1.0,
      double.infinity,
    );
    final centerY = size.height / 2;
    final paint = Paint()..strokeCap = StrokeCap.round;

    void drawTick(double fraction, Color color, double height, double width) {
      final x = horizontalInset + fraction.clamp(0.0, 1.0) * usableWidth;
      paint
        ..color = color
        ..strokeWidth = width;
      canvas.drawLine(
        Offset(x, centerY - height / 2),
        Offset(x, centerY + height / 2),
        paint,
      );
    }

    for (final fraction in marks.forward) {
      drawTick(fraction, forwardColor.withValues(alpha: 0.85), 14, 2.0);
    }
    for (final fraction in marks.back) {
      drawTick(fraction, backColor.withValues(alpha: 0.92), 18, 2.4);
    }
  }

  @override
  bool shouldRepaint(covariant _ReaderJumpMarksPainter oldDelegate) =>
      oldDelegate.marks != marks ||
      oldDelegate.backColor != backColor ||
      oldDelegate.forwardColor != forwardColor;
}
