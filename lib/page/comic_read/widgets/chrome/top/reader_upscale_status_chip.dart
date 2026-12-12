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
import 'package:zephyr/page/comic_read/method/local_read_source_adapter.dart';
import 'package:zephyr/page/comic_read/model/current_page_image_info.dart';
import 'package:zephyr/page/comic_read/widgets/chrome/top/reader_upscale_detail_popover.dart';
import 'package:zephyr/page/setting/real_sr/service/image_denoise_settings.dart';
import 'package:zephyr/page/setting/real_sr/service/online_image_processing.dart';
import 'package:zephyr/page/setting/real_sr/service/real_sr_book_scope.dart';
import 'package:zephyr/page/setting/real_sr/service/real_sr_settings.dart';
import 'package:zephyr/page/setting/real_sr/service/real_sr_super_resolution.dart';
import 'package:zephyr/reader/enhancement_telemetry.dart';
import 'package:zephyr/reader/gpu_present_controller.dart';
import 'package:zephyr/reader/super_resolution_status.dart';
import 'package:zephyr/service/reader/reader_session_coordinator.dart';
import 'package:zephyr/widgets/common_popup.dart';
import 'package:zephyr/widgets/popup_panel.dart';
import 'package:zephyr/widgets/toast.dart';

/// 当前页超分状态指示与本书启停（Material 3 Expressive 紧凑连接胶囊）。
///
/// - 左侧状态段清晰区分「已超分 / 未超分 / 超分中 / 原图 / 失败」，带倍率微徽标；
///   点击展开详情浮层（分辨率、模型、超分倍数、降噪分辨率与倍数及快捷开关），
///   长按实时对比原图；
/// - 右侧电源段一键启停本书超分。
class ReaderUpscaleStatusChip extends StatefulWidget {
  const ReaderUpscaleStatusChip({
    super.key,
    this.availableWidth = double.infinity,
  });

  /// 顶栏的可用宽度（逻辑像素）。控制徽标与文字紧凑度。
  final double availableWidth;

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
  }

  void _onModelChanged() {
    if (mounted) unawaited(_loadDescriptor());
  }

  Future<void> _loadDescriptor() async {
    final loaded = await loadActiveEnhancementDescriptor();
    if (mounted) setState(() => _descriptor = loaded);
  }

  void _startHold(GpuPresentController presenter) {
    if (_heldPresenter != null ||
        !(presenter.isUpscaleEnabled || presenter.isDenoiseEnabled)) {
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
    _endHold();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final GpuPresentController? presenter = LocalReadSession.instance.presenter;
    if (presenter == null) {
      return ReaderOnlineUpscaleChip(availableWidth: widget.availableWidth);
    }
    return ListenableBuilder(
      listenable: presenter,
      builder: (context, _) {
        if (!presenter.canPresent) {
          return const SizedBox.shrink();
        }
        final status = presenter.currentPageUpscaleStatus;
        final enabled = presenter.isUpscaleEnabled;
        final denoiseEnabled = presenter.isDenoiseEnabled;
        final hasResult = superResolutionPhaseHasEnhancedResult(status.phase);
        final telemetry = ReaderEnhancementTelemetry(
          phase: status.phase,
          upscaleEnabled: enabled,
          denoiseEnabled: denoiseEnabled,
          originalPreview: presenter.isOriginalPreview,
          upscaleApplied: hasResult && enabled,
          denoiseApplied: hasResult && denoiseEnabled,
          sourceSize: status.sourceSize,
          denoisedSize: denoiseEnabled ? status.sourceSize : null,
          enhancedSize: status.enhancedSize,
          upscaleModelLabel: _descriptor.upscaleModelLabel,
          configuredUpscaleScale: _descriptor.upscaleScale,
          denoiseModelLabel: _descriptor.denoiseModelLabel,
          denoiseScale: _descriptor.denoiseScale,
          thresholdLabel: _descriptor.thresholdLabel,
        );
        return _ExpressiveUpscaleToolbarChip(
          telemetry: telemetry,
          availableWidth: widget.availableWidth,
          onLongPressStart: () => _startHold(presenter),
          onLongPressEnd: _endHold,
          onToggleUpscale: () =>
              enabled ? _disable(presenter) : _enable(context, presenter),
          onToggleDenoise: supportsMImageOnnx
              ? () => _toggleDenoise(presenter, !denoiseEnabled)
              : null,
          onToggleOriginalPreview: () => _toggleOriginalPreview(presenter),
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
    await RealSrBookScope.setForActiveLocalBook(false);
    await presenter.setUpscaleEnabled(false);
    showInfoToast(t.reader.bookAiUpscaleOff);
  }
}

/// 顶栏紧凑型 Material 3 Expressive 超分状态连接胶囊（本地 GPU 与在线图源共用）。
class _ExpressiveUpscaleToolbarChip extends StatelessWidget {
  const _ExpressiveUpscaleToolbarChip({
    required this.telemetry,
    required this.availableWidth,
    required this.onToggleUpscale,
    this.onToggleDenoise,
    this.onToggleOriginalPreview,
    this.onLongPressStart,
    this.onLongPressEnd,
  });

  final ReaderEnhancementTelemetry telemetry;
  final double availableWidth;
  final VoidCallback onToggleUpscale;
  final VoidCallback? onToggleDenoise;
  final VoidCallback? onToggleOriginalPreview;
  final VoidCallback? onLongPressStart;
  final VoidCallback? onLongPressEnd;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final showText = availableWidth >= 560;
    final showScaleBadge =
        availableWidth >= 680 && telemetry.compactScaleBadge != null;
    final showDualWand =
        showScaleBadge &&
        telemetry.isUpscaledActive &&
        telemetry.isDenoisedActive;

    final statusGlyph = switch (telemetry.phase) {
      SuperResolutionPagePhase.originalPreview => AppGlyphs.photos,
      SuperResolutionPagePhase.failed => AppGlyphs.error,
      SuperResolutionPagePhase.unsupported => AppGlyphs.block,
      _ when telemetry.originalPreview => AppGlyphs.photos,
      _ when telemetry.isDenoisedActive && !telemetry.isUpscaledActive =>
        AppGlyphs.wand,
      _ => AppGlyphs.sparkle,
    };

    final Widget statusIcon =
        telemetry.isBusy && !MediaQuery.disableAnimationsOf(context)
        ? const SizedBox.square(
            dimension: 16,
            child: M3ELoadingIndicator(size: 18),
          )
        : GlyphIcon(
            statusGlyph,
            size: 17,
            color: telemetry.isFailed ? scheme.error : null,
          );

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
          if (showScaleBadge) ...[
            const SizedBox(width: 5),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
              decoration: BoxDecoration(
                color: badgeBg,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (showDualWand) ...[
                    GlyphIcon(AppGlyphs.wand, size: 10, color: badgeFg),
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
          const Opacity(
            opacity: 0.72,
            child: GlyphIcon(AppGlyphs.chevronDown, size: 12),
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

    return GestureDetector(
      onLongPressStart: onLongPressStart == null
          ? null
          : (_) => onLongPressStart!(),
      onLongPressEnd: onLongPressEnd == null ? null : (_) => onLongPressEnd!(),
      onLongPressCancel: onLongPressEnd,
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
              tooltip: telemetry.buildTooltip(),
              selected: telemetry.isEnhancedActive,
              onPressed: () => open(),
            ),
            ConnectedButtonItem(
              icon: const GlyphIcon(AppGlyphs.power, size: 17),
              tooltip: telemetry.upscaleEnabled
                  ? t.reader.disableBookUpscale
                  : t.reader.enableBookUpscale,
              selected: telemetry.upscaleEnabled,
              onPressed: onToggleUpscale,
            ),
          ],
        ),
        popupBuilder: (_) => ReaderUpscaleDetailPopover(
          telemetry: telemetry,
          onToggleUpscale: onToggleUpscale,
          onToggleDenoise: onToggleDenoise,
          onToggleOriginalPreview: onToggleOriginalPreview,
        ),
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
/// 与 [CurrentPageImageInfo]，统一使用 Expressive 紧凑胶囊 + 详情浮层。
class ReaderOnlineUpscaleChip extends StatefulWidget {
  const ReaderOnlineUpscaleChip({
    super.key,
    this.availableWidth = double.infinity,
  });

  final double availableWidth;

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
  }

  @override
  void dispose() {
    RealSrBookScope.changes.removeListener(_onScopeChanged);
    ImageDenoiseSettings.changes.removeListener(_onScopeChanged);
    RealSrSettings.modelChanges.removeListener(_onScopeChanged);
    _endHold();
    super.dispose();
  }

  void _onScopeChanged() {
    if (mounted) unawaited(_load());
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
          supportsMImageOnnx &&
          await ImageDenoiseSettings.enabledFor(_bookKey);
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
    if (!(_bookEnabled == true || _denoiseEnabled)) return;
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

  Future<void> _toggleUpscale(bool value) async {
    if (value && !await ensureSuperResolutionModel(context)) return;
    await RealSrBookScope.save(_bookKey, value);
    if (!mounted) return;
    setState(() => _bookEnabled = value);
    showInfoToast(
      value ? t.reader.bookUpscaleOnFetch : t.reader.bookUpscaleOff,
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

  @override
  Widget build(BuildContext context) {
    final value = _bookEnabled;
    if (value == null) return const SizedBox.shrink();
    return ListenableBuilder(
      listenable: Listenable.merge([
        CurrentPageImageInfo.instance,
        OnlineImageProcessing.statusChanges,
        OnlineImageProcessing.originalPreview,
      ]),
      builder: (context, _) {
        final currentRef = CurrentPageImageInfo.instance.current;
        final sourcePath = currentRef?.originalPath ?? currentRef?.filePath;
        final bookKey = currentRef?.bookKey ?? _bookKey;
        final snapshot = OnlineImageProcessing.statusFor(
          sourcePath,
          bookKey: bookKey,
        );
        final originalPreview = OnlineImageProcessing.previewsOriginal(bookKey);
        final anyEnabled = value || _denoiseEnabled;
        final SuperResolutionPagePhase phase;
        if (!anyEnabled) {
          phase = SuperResolutionPagePhase.disabled;
        } else if (originalPreview) {
          phase = SuperResolutionPagePhase.originalPreview;
        } else {
          phase = snapshot?.phase ?? SuperResolutionPagePhase.idle;
        }

        final telemetry = ReaderEnhancementTelemetry(
          phase: phase,
          upscaleEnabled: value,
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
          thresholdLabel:
              snapshot?.thresholdLabel ?? _descriptor.thresholdLabel,
          skipReason: snapshot?.skipReason,
          errorMessage: snapshot?.errorMessage,
          isOnline: true,
        );

        return _ExpressiveUpscaleToolbarChip(
          telemetry: telemetry,
          availableWidth: widget.availableWidth,
          onLongPressStart: _startHold,
          onLongPressEnd: _endHold,
          onToggleUpscale: () => _toggleUpscale(!value),
          onToggleDenoise: supportsMImageOnnx
              ? () => _toggleDenoise(!_denoiseEnabled)
              : null,
          onToggleOriginalPreview: _toggleOriginalPreview,
        );
      },
    );
  }
}
