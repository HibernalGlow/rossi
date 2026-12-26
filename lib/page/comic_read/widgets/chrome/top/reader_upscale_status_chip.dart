import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:venire_design_system/venire_design_system.dart'
    show M3ELoadingIndicator, VenireMotionScope, VenireSwipeToggleCapsule;
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/icons/icons.dart';
import 'package:zephyr/page/comic_read/method/local_read_source_adapter.dart';
import 'package:zephyr/page/comic_read/model/current_page_image_info.dart';
import 'package:zephyr/page/comic_read/widgets/chrome/top/reader_upscale_detail_popover.dart';
import 'package:zephyr/page/setting/real_sr/service/image_denoise_settings.dart';
import 'package:zephyr/page/setting/real_sr/service/online_image_processing.dart';
import 'package:zephyr/page/setting/real_sr/service/real_sr_book_scope.dart';
import 'package:zephyr/page/setting/real_sr/service/real_sr_force_upscale.dart';
import 'package:zephyr/page/setting/real_sr/service/real_sr_settings.dart';
import 'package:zephyr/page/setting/real_sr/service/real_sr_super_resolution.dart';
import 'package:zephyr/reader/enhancement_telemetry.dart';
import 'package:zephyr/reader/gpu_present_controller.dart';
import 'package:zephyr/reader/super_resolution_status.dart';
import 'package:zephyr/service/reader/reader_session_coordinator.dart';
import 'package:zephyr/widgets/navigation/navigation_shape.dart' show AppShape;
import 'package:zephyr/widgets/common_popup.dart';
import 'package:zephyr/widgets/popup_panel.dart';
import 'package:zephyr/widgets/toast.dart';

/// 当前页超分状态指示与本书启停（Yoin 改良 Material 3 Expressive 单胶囊）。
///
/// - 单击展开实时详情浮层（临时强制超分、自动超分快捷设置、分辨率/模型/降噪遥测与拓展面板入口）；
/// - 桌面右键或滑动切换本书超分（宽屏左右滑、窄屏上下滑；开启临时强制时一并关闭强制态）；
/// - 长按实时对比原图。
class ReaderUpscaleStatusChip extends StatefulWidget {
  const ReaderUpscaleStatusChip({
    super.key,
    this.availableWidth = double.infinity,
    this.onOpenUpscaleDrawer,
  });

  /// 顶栏的可用宽度（逻辑像素）。控制徽标与文字紧凑度。
  final double availableWidth;

  /// 打开阅读器侧边超分拓展面板（窄屏由宿主降级为自适应弹层）。
  final VoidCallback? onOpenUpscaleDrawer;

  @override
  State<ReaderUpscaleStatusChip> createState() =>
      _ReaderUpscaleStatusChipState();
}

class _ReaderUpscaleStatusChipState extends State<ReaderUpscaleStatusChip> {
  GpuPresentController? _heldPresenter;
  bool? _previewBeforeHold;
  EnhancementModelDescriptor _descriptor = EnhancementModelDescriptor.fallback;

  @override
  void initState() {
    super.initState();
    unawaited(_loadDescriptor());
    RealSrSettings.modelChanges.addListener(_onModelChanged);
    RealSrSettings.thresholdChanges.addListener(_onModelChanged);
    RealSrForceUpscale.instance.addListener(_onForceChanged);
  }

  void _onModelChanged() {
    if (mounted) unawaited(_loadDescriptor());
  }

  void _onForceChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _loadDescriptor() async {
    final loaded = await loadActiveEnhancementDescriptor();
    if (mounted) setState(() => _descriptor = loaded);
  }

  void _startHold(GpuPresentController presenter) {
    if (_heldPresenter != null ||
        !(presenter.isEffectiveUpscaleEnabled || presenter.isDenoiseEnabled)) {
      return;
    }
    _heldPresenter = presenter;
    _previewBeforeHold = presenter.isOriginalPreview;
    if (!_previewBeforeHold!) unawaited(presenter.setOriginalPreview(true));
  }

  void _endHold() {
    final presenter = _heldPresenter;
    final restore = _previewBeforeHold;
    _heldPresenter = null;
    _previewBeforeHold = null;
    if (presenter != null && restore == false) {
      unawaited(presenter.setOriginalPreview(false));
    }
  }

  @override
  void dispose() {
    RealSrSettings.modelChanges.removeListener(_onModelChanged);
    RealSrSettings.thresholdChanges.removeListener(_onModelChanged);
    RealSrForceUpscale.instance.removeListener(_onForceChanged);
    _endHold();
    super.dispose();
  }

  ReaderEnhancementTelemetry _buildTelemetry(GpuPresentController presenter) {
    final status = presenter.currentPageUpscaleStatus;
    final enabled = presenter.isUpscaleEnabled;
    final forceUpscale = presenter.isForceUpscaleEnabled;
    final denoiseEnabled = presenter.isDenoiseEnabled;
    final hasResult = superResolutionPhaseHasEnhancedResult(status.phase);
    return ReaderEnhancementTelemetry(
      phase: status.phase,
      upscaleEnabled: enabled,
      denoiseEnabled: denoiseEnabled,
      originalPreview: presenter.isOriginalPreview,
      upscaleApplied: hasResult && (enabled || forceUpscale),
      denoiseApplied: hasResult && denoiseEnabled,
      sourceSize: status.sourceSize,
      denoisedSize: denoiseEnabled ? status.sourceSize : null,
      enhancedSize: status.enhancedSize,
      upscaleModelLabel: _descriptor.upscaleModelLabel,
      configuredUpscaleScale: _descriptor.upscaleScale,
      denoiseModelLabel: _descriptor.denoiseModelLabel,
      denoiseScale: _descriptor.denoiseScale,
      thresholdLabel: _descriptor.thresholdLabel,
      skipReason: status.skipReason,
      forceUpscale: forceUpscale,
    );
  }

  @override
  Widget build(BuildContext context) {
    final GpuPresentController? presenter = LocalReadSession.instance.presenter;
    if (presenter == null) {
      return ReaderOnlineUpscaleChip(
        availableWidth: widget.availableWidth,
        onOpenUpscaleDrawer: widget.onOpenUpscaleDrawer,
      );
    }
    final listenable = Listenable.merge([
      presenter,
      RealSrForceUpscale.instance,
    ]);
    return ListenableBuilder(
      listenable: listenable,
      builder: (context, _) {
        if (!presenter.canPresent) {
          return const SizedBox.shrink();
        }
        final telemetry = _buildTelemetry(presenter);
        return _ExpressiveUpscaleToolbarChip(
          telemetry: telemetry,
          availableWidth: widget.availableWidth,
          telemetryListenable: listenable,
          telemetryBuilder: () => _buildTelemetry(presenter),
          onLongPressStart: () => _startHold(presenter),
          onLongPressEnd: _endHold,
          onToggleUpscale: () => presenter.isEffectiveUpscaleEnabled
              ? _disable(presenter)
              : _enable(context, presenter),
          onToggleDenoise: supportsMImageOnnx
              ? () => _toggleDenoise(presenter, !presenter.isDenoiseEnabled)
              : null,
          onToggleOriginalPreview: () => _toggleOriginalPreview(presenter),
          onToggleForceUpscale: (next) =>
              unawaited(_toggleForceUpscale(context, next)),
          onOpenFullSettings: widget.onOpenUpscaleDrawer,
        );
      },
    );
  }

  Future<void> _toggleOriginalPreview(GpuPresentController presenter) async {
    final next = !presenter.isOriginalPreview;
    await presenter.setOriginalPreview(next);
    showInfoToast(
      next
          ? t.reader.switchedToOriginalCompare
          : t.reader.switchedBackToProcessed,
    );
  }

  Future<void> _toggleDenoise(
    GpuPresentController presenter,
    bool value,
  ) async {
    await ImageDenoiseSettings.saveFor(RealSrBookScope.activeLocalBook, value);
    await presenter.setDenoiseEnabled(value);
  }

  Future<void> _toggleForceUpscale(BuildContext context, bool next) async {
    if (next && !await ensureSuperResolutionModel(context)) return;
    if (!context.mounted) return;
    RealSrForceUpscale.instance.setEnabled(next);
    showInfoToast(
      next
          ? t.reader.forceUpscaleEnabledToast
          : t.reader.forceUpscaleDisabledToast,
    );
  }

  /// 打开超分。模型没下载时不偷偷失败 —— 先问一句再下。
  Future<void> _enable(
    BuildContext context,
    GpuPresentController presenter,
  ) async {
    if (!await ensureSuperResolutionModel(context)) return;
    await RealSrBookScope.setForActiveLocalBook(true);
    await presenter.setUpscaleEnabled(true);
    showInfoToast(t.reader.bookAiUpscaleOn);
  }

  Future<void> _disable(GpuPresentController presenter) async {
    final hadBookEnabled = presenter.isUpscaleEnabled;
    if (RealSrForceUpscale.instance.enabled) {
      RealSrForceUpscale.instance.setEnabled(false);
    }
    if (hadBookEnabled) {
      await RealSrBookScope.setForActiveLocalBook(false);
      await presenter.setUpscaleEnabled(false);
      showInfoToast(t.reader.bookAiUpscaleOff);
    } else {
      showInfoToast(t.reader.forceUpscaleDisabledToast);
    }
  }
}

/// 顶栏紧凑型 Yoin 改良 Material 3 Expressive 超分状态单胶囊（本地 GPU 与在线图源共用）。
class _ExpressiveUpscaleToolbarChip extends StatelessWidget {
  const _ExpressiveUpscaleToolbarChip({
    required this.telemetry,
    required this.availableWidth,
    required this.onToggleUpscale,
    this.onToggleDenoise,
    this.onToggleOriginalPreview,
    this.onToggleForceUpscale,
    this.onOpenFullSettings,
    this.telemetryListenable,
    this.telemetryBuilder,
    this.onLongPressStart,
    this.onLongPressEnd,
  });

  final ReaderEnhancementTelemetry telemetry;
  final double availableWidth;
  final VoidCallback onToggleUpscale;
  final VoidCallback? onToggleDenoise;
  final VoidCallback? onToggleOriginalPreview;
  final ValueChanged<bool>? onToggleForceUpscale;
  final VoidCallback? onOpenFullSettings;
  final Listenable? telemetryListenable;
  final ReaderEnhancementTelemetry Function()? telemetryBuilder;
  final VoidCallback? onLongPressStart;
  final VoidCallback? onLongPressEnd;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final showText = availableWidth >= 560;
    final showScaleBadge =
        availableWidth >= 680 && telemetry.compactScaleBadge != null;
    final showForceBadge = showText && telemetry.forceUpscale;
    final showDualWand =
        showScaleBadge &&
        telemetry.isUpscaledActive &&
        telemetry.isDenoisedActive;

    final motionOff = VenireMotionScope.isOff(context);
    final (statusGlyph, staticIcon) = switch (telemetry.phase) {
      SuperResolutionPagePhase.originalPreview => (
        AppGlyphs.photos,
        Icons.photo_outlined,
      ),
      SuperResolutionPagePhase.failed => (AppGlyphs.error, Icons.error_outline),
      SuperResolutionPagePhase.unsupported => (AppGlyphs.block, Icons.block),
      _ when telemetry.originalPreview => (
        AppGlyphs.photos,
        Icons.photo_outlined,
      ),
      _ when !showText && telemetry.forceUpscale => (
        AppGlyphs.bolt,
        Icons.bolt,
      ),
      _ when telemetry.isDenoisedActive && !telemetry.isUpscaledActive => (
        AppGlyphs.wand,
        Icons.auto_fix_high,
      ),
      _ => (AppGlyphs.sparkle, Icons.auto_awesome),
    };

    final iconColor = telemetry.isFailed ? scheme.error : null;
    final Widget statusIcon = motionOff
        ? Icon(staticIcon, size: 17, color: iconColor)
        : telemetry.isBusy
        ? const M3ELoadingIndicator(size: 24)
        : GlyphIcon(statusGlyph, size: 17, color: iconColor);

    final badgeFg = telemetry.isEnhancedActive
        ? scheme.onPrimaryContainer
        : scheme.onSurfaceVariant;
    final badgeBg = telemetry.isEnhancedActive
        ? scheme.primaryContainer.withValues(alpha: 0.75)
        : scheme.surfaceContainerHighest;

    Widget? statusLabel;
    if (showText) {
      statusLabel = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            telemetry.compactStatusLabel,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          if (showForceBadge) ...[
            const SizedBox(width: 5),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
              decoration: ShapeDecoration(
                color: telemetry.isFailed
                    ? scheme.tertiaryContainer
                    : scheme.onTertiaryContainer.withValues(alpha: 0.14),
                shape: AppShape.full,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  motionOff
                      ? Icon(
                          Icons.bolt,
                          size: 10,
                          color: scheme.onTertiaryContainer,
                        )
                      : GlyphIcon(
                          AppGlyphs.bolt,
                          size: 10,
                          color: scheme.onTertiaryContainer,
                        ),
                  const SizedBox(width: 2),
                  Text(
                    t.reader.forceUpscaleShort,
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: scheme.onTertiaryContainer,
                      height: 1.15,
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (showScaleBadge) ...[
            const SizedBox(width: 5),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
              decoration: ShapeDecoration(color: badgeBg, shape: AppShape.full),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (showDualWand) ...[
                    motionOff
                        ? Icon(Icons.auto_fix_high, size: 10, color: badgeFg)
                        : GlyphIcon(AppGlyphs.wand, size: 10, color: badgeFg),
                    const SizedBox(width: 2),
                  ],
                  Text(
                    telemetry.compactScaleBadge!,
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: badgeFg,
                      height: 1.15,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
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
    } else if (telemetry.compactScaleBadge != null) {
      statusLabel = Text(
        telemetry.compactScaleBadge!,
        style: theme.textTheme.labelSmall?.copyWith(
          fontWeight: FontWeight.w700,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      );
    }

    final effectiveOn = telemetry.upscaleEnabled || telemetry.forceUpscale;
    final verticalSwipe = availableWidth < 520;
    final trackColor = telemetry.isFailed
        ? scheme.errorContainer.withValues(alpha: 0.45)
        : scheme.surfaceContainerHigh;
    final inactiveForegroundColor = telemetry.isFailed
        ? scheme.onErrorContainer
        : scheme.onSurfaceVariant;
    final fillColor = telemetry.isFailed
        ? scheme.errorContainer
        : telemetry.forceUpscale
        ? scheme.tertiaryContainer
        : scheme.secondaryContainer;
    final activeForegroundColor = telemetry.isFailed
        ? scheme.onErrorContainer
        : telemetry.forceUpscale
        ? scheme.onTertiaryContainer
        : scheme.onSecondaryContainer;

    final capsuleContent = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        statusIcon,
        if (statusLabel != null) ...[const SizedBox(width: 6), statusLabel],
      ],
    );

    return CommonPopupBox<void>(
      targetBuilder: (open) => VenireSwipeToggleCapsule(
        key: const ValueKey('reader-upscale-status-capsule'),
        active: effectiveOn,
        swipeAxis: verticalSwipe ? Axis.vertical : Axis.horizontal,
        height: 44,
        minWidth: 44,
        padding: EdgeInsets.symmetric(horizontal: showText ? 12 : 10),
        trackColor: trackColor,
        fillColor: fillColor,
        inactiveForegroundColor: inactiveForegroundColor,
        activeForegroundColor: activeForegroundColor,
        tooltip: telemetry.buildTooltip(verticalSwipe: verticalSwipe),
        semanticLabel:
            '${telemetry.compactStatusLabel}，${effectiveOn ? t.reader.disableBookUpscale : t.reader.enableBookUpscale}',
        onTap: () => open(),
        onToggle: (_) => onToggleUpscale(),
        onLongPressStart: onLongPressStart,
        onLongPressEnd: onLongPressEnd,
        child: capsuleContent,
      ),
      popupBuilder: (_) => ReaderUpscaleDetailPopover(
        telemetry: telemetry,
        telemetryListenable: telemetryListenable,
        telemetryBuilder: telemetryBuilder,
        onToggleUpscale: onToggleUpscale,
        onToggleDenoise: onToggleDenoise,
        onToggleOriginalPreview: onToggleOriginalPreview,
        onToggleForceUpscale: onToggleForceUpscale,
        onOpenFullSettings: onOpenFullSettings,
      ),
    );
  }
}

/// 让超分模型就绪：已下载直接返回 true；没下载则先问一句再下。
Future<bool> ensureSuperResolutionModel(BuildContext context) async {
  if (await RealSrSuperResolution.isAvailable) return true;
  if (!context.mounted) return false;
  final bool? confirm = await showPopupPanel<bool>(
    context: context,
    presentation: PopupPresentation.modal,
    builder: (ctx) => PopupPanel(
      title: Text(t.reader.downloadAiUpscaleModel),
      content: Text(t.reader.mimageModelMissingPrompt),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(ctx).pop(true),
          child: Text(t.reader.downloadNow),
        ),
      ],
    ),
  );
  if (confirm != true) return false;
  showInfoToast(t.reader.downloadingUpscaleInBackground);
  try {
    await RealSrSuperResolution.downloadModel();
    return true;
  } catch (e) {
    showInfoToast(t.reader.modelDownloadFailed(error: e));
    return false;
  }
}

/// 在线图源的超分状态指示与本书启停：实时订阅当前页处理快照（[OnlineImageProcessing]）
/// 与 [CurrentPageImageInfo]，统一使用 Expressive 紧凑胶囊 + 实时详情浮层。
class ReaderOnlineUpscaleChip extends StatefulWidget {
  const ReaderOnlineUpscaleChip({
    super.key,
    this.availableWidth = double.infinity,
    this.onOpenUpscaleDrawer,
  });

  final double availableWidth;
  final VoidCallback? onOpenUpscaleDrawer;

  @override
  State<ReaderOnlineUpscaleChip> createState() =>
      _ReaderOnlineUpscaleChipState();
}

class _ReaderOnlineUpscaleChipState extends State<ReaderOnlineUpscaleChip> {
  /// null = 还在读设置（这一帧不画，免得开关先弹一下再翻）。
  bool? _bookEnabled;
  bool _denoiseEnabled = false;
  EnhancementModelDescriptor _descriptor = EnhancementModelDescriptor.fallback;
  bool? _previewBeforeHold;

  @override
  void initState() {
    super.initState();
    _load();
    RealSrBookScope.changes.addListener(_onScopeChanged);
    ImageDenoiseSettings.changes.addListener(_onScopeChanged);
    RealSrSettings.modelChanges.addListener(_onScopeChanged);
    RealSrSettings.thresholdChanges.addListener(_onScopeChanged);
    RealSrForceUpscale.instance.addListener(_onForceChanged);
  }

  @override
  void dispose() {
    RealSrBookScope.changes.removeListener(_onScopeChanged);
    ImageDenoiseSettings.changes.removeListener(_onScopeChanged);
    RealSrSettings.modelChanges.removeListener(_onScopeChanged);
    RealSrSettings.thresholdChanges.removeListener(_onScopeChanged);
    RealSrForceUpscale.instance.removeListener(_onForceChanged);
    _endHold();
    super.dispose();
  }

  void _onScopeChanged() {
    if (mounted) unawaited(_load());
  }

  void _onForceChanged() {
    if (mounted) setState(() {});
  }

  String? get _bookKey => RealSrBookScope.keyFor(
    from: ReaderSessionCoordinator.instance.from,
    comicId: ReaderSessionCoordinator.instance.comicId,
  );

  Future<void> _load() async {
    var book = false;
    var denoise = false;
    try {
      book = await RealSrBookScope.enabledFor(_bookKey);
      denoise =
          supportsMImageOnnx && await ImageDenoiseSettings.enabledFor(_bookKey);
    } catch (_) {}
    if (mounted) {
      setState(() {
        _bookEnabled = book;
        _denoiseEnabled = denoise;
      });
    }
    try {
      final descriptor = await loadActiveEnhancementDescriptor();
      if (mounted) {
        setState(() => _descriptor = descriptor);
      }
    } catch (_) {}
  }

  void _startHold() {
    if (!(_bookEnabled == true ||
        RealSrForceUpscale.instance.enabled ||
        _denoiseEnabled)) {
      return;
    }
    _previewBeforeHold = OnlineImageProcessing.previewsOriginal(_bookKey);
    if (_previewBeforeHold == false) {
      OnlineImageProcessing.setOriginalPreview(_bookKey, true);
    }
  }

  void _endHold() {
    final restore = _previewBeforeHold;
    _previewBeforeHold = null;
    if (restore == false) {
      OnlineImageProcessing.setOriginalPreview(_bookKey, false);
    }
  }

  Future<void> _toggleUpscale(bool currentBookValue) async {
    final forceOn = RealSrForceUpscale.instance.enabled;
    final effectiveOn = currentBookValue || forceOn;
    if (effectiveOn) {
      if (forceOn) RealSrForceUpscale.instance.setEnabled(false);
      if (currentBookValue) {
        await RealSrBookScope.save(_bookKey, false);
        if (!mounted) return;
        setState(() => _bookEnabled = false);
        showInfoToast(t.reader.bookUpscaleOff);
      } else {
        showInfoToast(t.reader.forceUpscaleDisabledToast);
      }
      return;
    }
    if (!await ensureSuperResolutionModel(context)) return;
    await RealSrBookScope.save(_bookKey, true);
    if (!mounted) return;
    setState(() => _bookEnabled = true);
    showInfoToast(t.reader.bookUpscaleOnFetch);
  }

  Future<void> _toggleForceUpscale(bool next) async {
    if (next && !await ensureSuperResolutionModel(context)) return;
    if (!context.mounted) return;
    RealSrForceUpscale.instance.setEnabled(next);
    showInfoToast(
      next
          ? t.reader.forceUpscaleEnabledToast
          : t.reader.forceUpscaleDisabledToast,
    );
  }

  Future<void> _toggleDenoise(bool value) async {
    await ImageDenoiseSettings.saveFor(_bookKey, value);
    if (!mounted) return;
    setState(() => _denoiseEnabled = value);
  }

  void _toggleOriginalPreview() {
    final next = !OnlineImageProcessing.previewsOriginal(_bookKey);
    OnlineImageProcessing.setOriginalPreview(_bookKey, next);
    showInfoToast(
      next
          ? t.reader.switchedToOriginalCompare
          : t.reader.switchedBackToProcessed,
    );
  }

  ReaderEnhancementTelemetry _buildTelemetry() {
    final bookEnabled = _bookEnabled ?? false;
    final forceUpscale = RealSrForceUpscale.instance.enabled;
    final currentRef = CurrentPageImageInfo.instance.current;
    final sourcePath = currentRef?.originalPath ?? currentRef?.filePath;
    final bookKey = currentRef?.bookKey ?? _bookKey;
    final snapshot = OnlineImageProcessing.statusFor(
      sourcePath,
      bookKey: bookKey,
    );
    final originalPreview = OnlineImageProcessing.previewsOriginal(bookKey);
    final anyEnabled = bookEnabled || forceUpscale || _denoiseEnabled;
    final SuperResolutionPagePhase phase;
    if (!anyEnabled) {
      phase = SuperResolutionPagePhase.disabled;
    } else if (originalPreview) {
      phase = SuperResolutionPagePhase.originalPreview;
    } else {
      phase = snapshot?.phase ?? SuperResolutionPagePhase.idle;
    }
    return ReaderEnhancementTelemetry(
      phase: phase,
      upscaleEnabled: bookEnabled,
      denoiseEnabled: _denoiseEnabled,
      originalPreview: originalPreview,
      upscaleApplied: snapshot?.upscaleApplied ?? false,
      denoiseApplied: snapshot?.denoiseApplied ?? false,
      sourceSize: snapshot?.sourceSize,
      denoisedSize: snapshot?.denoisedSize,
      enhancedSize: snapshot?.enhancedSize,
      upscaleModelLabel:
          snapshot?.upscaleModelLabel ?? _descriptor.upscaleModelLabel,
      configuredUpscaleScale:
          snapshot?.configuredUpscaleScale ?? _descriptor.upscaleScale,
      denoiseModelLabel:
          snapshot?.denoiseModelLabel ?? _descriptor.denoiseModelLabel,
      denoiseScale: snapshot?.denoiseScale ?? _descriptor.denoiseScale,
      thresholdLabel: snapshot?.thresholdLabel ?? _descriptor.thresholdLabel,
      skipReason: snapshot?.skipReason,
      errorMessage: snapshot?.errorMessage,
      isOnline: true,
      forceUpscale: forceUpscale,
    );
  }

  @override
  Widget build(BuildContext context) {
    final value = _bookEnabled;
    if (value == null) return const SizedBox.shrink();
    final listenable = Listenable.merge([
      CurrentPageImageInfo.instance,
      OnlineImageProcessing.statusChanges,
      OnlineImageProcessing.originalPreview,
      RealSrForceUpscale.instance,
      RealSrBookScope.changes,
      ImageDenoiseSettings.changes,
      RealSrSettings.thresholdChanges,
    ]);
    return ListenableBuilder(
      listenable: listenable,
      builder: (context, _) {
        final telemetry = _buildTelemetry();
        return _ExpressiveUpscaleToolbarChip(
          telemetry: telemetry,
          availableWidth: widget.availableWidth,
          telemetryListenable: listenable,
          telemetryBuilder: _buildTelemetry,
          onLongPressStart: _startHold,
          onLongPressEnd: _endHold,
          onToggleUpscale: () => _toggleUpscale(_bookEnabled ?? value),
          onToggleDenoise: supportsMImageOnnx
              ? () => _toggleDenoise(!_denoiseEnabled)
              : null,
          onToggleOriginalPreview: _toggleOriginalPreview,
          onToggleForceUpscale: (next) => unawaited(_toggleForceUpscale(next)),
          onOpenFullSettings: widget.onOpenUpscaleDrawer,
        );
      },
    );
  }
}
