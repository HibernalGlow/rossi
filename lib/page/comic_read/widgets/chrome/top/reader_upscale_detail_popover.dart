import 'dart:async';

import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';
import 'package:venire_design_system/venire_design_system.dart'
    show
        ConnectedButtonGroup,
        ConnectedButtonItem,
        ConnectedButtonOption,
        ConnectedButtonSize,
        ConnectedButtonStyle,
        M3ELoadingIndicator;
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/icons/icons.dart';
import 'package:zephyr/page/setting/real_sr/service/real_sr_force_upscale.dart';
import 'package:zephyr/page/setting/real_sr/service/real_sr_settings.dart';
import 'package:zephyr/reader/enhancement_telemetry.dart';
import 'package:zephyr/reader/super_resolution_status.dart';
import 'package:zephyr/type/enum.dart';
import 'package:zephyr/widgets/navigation/navigation_shape.dart' show AppShape;
import 'package:zephyr/widgets/common_popup.dart';

/// 顶栏超分状态芯片点击后展开的 Material 3 Expressive 详情浮层。
///
/// 采用紧凑 Bento 卡片结构，支持实时反馈并就地调节：
/// - 临时「允许强制超分」（仅当前阅读会话有效，无视跳过与阈值限制）
/// - 常用「自动超分设置」（全局自动超分、分辨率阈值、条件超分）及拓展面板入口
/// - 当前页超分与降噪遥测（分辨率、模型、倍数）
/// - 快捷操作（超分 / 降噪 / 原图对比）
class ReaderUpscaleDetailPopover extends StatefulWidget {
  const ReaderUpscaleDetailPopover({
    super.key,
    required this.telemetry,
    required this.onToggleUpscale,
    this.onToggleDenoise,
    this.onToggleOriginalPreview,
    this.telemetryListenable,
    this.telemetryBuilder,
    this.onToggleForceUpscale,
    this.onOpenFullSettings,
  });

  final ReaderEnhancementTelemetry telemetry;
  final VoidCallback onToggleUpscale;
  final VoidCallback? onToggleDenoise;
  final VoidCallback? onToggleOriginalPreview;
  final Listenable? telemetryListenable;
  final ReaderEnhancementTelemetry Function()? telemetryBuilder;
  final ValueChanged<bool>? onToggleForceUpscale;
  final VoidCallback? onOpenFullSettings;

  @override
  State<ReaderUpscaleDetailPopover> createState() =>
      _ReaderUpscaleDetailPopoverState();
}

class _ReaderUpscaleDetailPopoverState
    extends State<ReaderUpscaleDetailPopover> {
  bool _autoUpscale = false;
  RealSrResolutionThreshold _threshold = RealSrResolutionThreshold.p720;
  bool _conditionalEnabled = false;
  int _loadRevision = 0;

  @override
  void initState() {
    super.initState();
    RealSrSettings.autoUpscaleChanges.addListener(_onExternalChanged);
    RealSrSettings.thresholdChanges.addListener(_onExternalChanged);
    RealSrSettings.modelChanges.addListener(_onExternalChanged);
    unawaited(_loadQuickSettings());
  }

  @override
  void dispose() {
    RealSrSettings.autoUpscaleChanges.removeListener(_onExternalChanged);
    RealSrSettings.thresholdChanges.removeListener(_onExternalChanged);
    RealSrSettings.modelChanges.removeListener(_onExternalChanged);
    super.dispose();
  }

  void _onExternalChanged() {
    if (mounted) unawaited(_loadQuickSettings());
  }

  Future<void> _loadQuickSettings() async {
    final revision = ++_loadRevision;
    try {
      final results = await Future.wait<Object>([
        RealSrSettings.loadAutoUpscale(),
        RealSrSettings.loadResolutionThreshold(),
        RealSrSettings.loadConditionalEnabled(),
      ]);
      if (!mounted || revision != _loadRevision) return;
      setState(() {
        _autoUpscale = results[0] as bool;
        _threshold = results[1] as RealSrResolutionThreshold;
        _conditionalEnabled = results[2] as bool;
      });
    } catch (error) {
      debugPrint('Failed to load reader upscale settings: $error');
    }
  }

  Future<void> _setAutoUpscale(bool value) async {
    setState(() => _autoUpscale = value);
    try {
      await RealSrSettings.saveAutoUpscale(value);
    } catch (_) {
      if (mounted) await _loadQuickSettings();
    }
  }

  Future<void> _setThreshold(RealSrResolutionThreshold value) async {
    setState(() => _threshold = value);
    try {
      await RealSrSettings.saveResolutionThreshold(value);
    } catch (_) {
      if (mounted) await _loadQuickSettings();
    }
  }

  Future<void> _setConditionalEnabled(bool value) async {
    setState(() => _conditionalEnabled = value);
    try {
      await RealSrSettings.saveConditionalEnabled(value);
    } catch (_) {
      if (mounted) await _loadQuickSettings();
    }
  }

  void _handleForceToggle(bool value) {
    final callback = widget.onToggleForceUpscale;
    if (callback != null) {
      callback(value);
    } else {
      RealSrForceUpscale.instance.setEnabled(value);
    }
  }

  @override
  Widget build(BuildContext context) {
    final listenable = Listenable.merge([
      if (widget.telemetryListenable != null) widget.telemetryListenable!,
      RealSrForceUpscale.instance,
    ]);
    return ListenableBuilder(
      listenable: listenable,
      builder: (context, _) {
        final telemetry = widget.telemetryBuilder?.call() ?? widget.telemetry;
        final effectiveForce =
            telemetry.forceUpscale || RealSrForceUpscale.instance.enabled;
        final effectiveOn = telemetry.upscaleEnabled || effectiveForce;
        final theme = Theme.of(context);
        final scheme = theme.colorScheme;
        final statusColors = _resolveStatusColors(scheme, telemetry);

        final srcText = formatImageSize(telemetry.sourceSize);
        final enhText = formatImageSize(telemetry.enhancedSize);
        final upscaleResText = switch ((srcText, enhText)) {
          (final s?, final e?) when s != e => '$s → $e',
          (_, final e?) when telemetry.isUpscaledActive => e,
          (final s?, _) => '原图 $s',
          _ => '—',
        };

        final upscaleScaleText = telemetry.effectiveUpscaleScale != null
            ? formatScaleFactor(telemetry.effectiveUpscaleScale!)
            : '—';

        final denoiseActive =
            telemetry.denoiseEnabled || telemetry.denoiseApplied;
        final denoiseResText = denoiseActive
            ? (formatImageSize(telemetry.effectiveDenoisedSize) ?? '原尺寸')
            : '—';
        final denoiseScaleText = denoiseActive
            ? '${telemetry.denoiseScale}×'
            : '—';

        final subtitle = _resolveSubtitle(telemetry, effectiveForce);
        final maxHeight = (MediaQuery.sizeOf(context).height * 0.80).clamp(
          320.0,
          680.0,
        );
        final effectiveThreshold = RealSrSettings.effectiveThreshold(
          _threshold,
        );

        return CommonPopupSurface(
          padding: const EdgeInsets.all(14),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minWidth: 292,
              maxWidth: 336,
              maxHeight: maxHeight,
            ),
            child: SingleChildScrollView(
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
                        decoration: ShapeDecoration(
                          color: statusColors.container,
                          shape: AppShape.all(12),
                        ),
                        alignment: Alignment.center,
                        child:
                            telemetry.isBusy &&
                                !MediaQuery.disableAnimationsOf(context)
                            ? SizedBox.square(
                                dimension: 24,
                                child: M3ELoadingIndicator(
                                  size: 24,
                                  color: statusColors.onContainer,
                                ),
                              )
                            : GlyphIcon(
                                _headerGlyph(telemetry),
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
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    telemetry.detailedStatusTitle,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.titleSmall?.copyWith(
                                      fontWeight: FontWeight.w700,
                                      color: scheme.onSurface,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                _StatusPillBadge(
                                  text:
                                      telemetry.compactScaleBadge ??
                                      (telemetry.originalPreview
                                          ? '原图'
                                          : '未生效'),
                                  background: statusColors.container,
                                  foreground: statusColors.onContainer,
                                ),
                              ],
                            ),
                            if (subtitle != null) ...[
                              const SizedBox(height: 1),
                              Text(
                                subtitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Tooltip(
                        message: effectiveOn
                            ? t.reader.disableBookUpscale
                            : t.reader.enableBookUpscale,
                        child: M3ESwitch(
                          semanticLabel: effectiveOn
                              ? t.reader.disableBookUpscale
                              : t.reader.enableBookUpscale,
                          key: const ValueKey(
                            'reader-upscale-popover-master-switch',
                          ),
                          selectedIcon: const GlyphIcon(
                            AppGlyphs.check,
                            size: 16,
                          ),
                          value: effectiveOn,
                          onChanged: (_) => widget.onToggleUpscale(),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),

                  // 2. 临时「允许强制超分」开关卡片
                  _ForceUpscaleQuickCard(
                    enabled: effectiveForce,
                    onChanged: _handleForceToggle,
                  ),
                  const SizedBox(height: 8),

                  // 3. 就地「自动超分设置」快捷卡片
                  _QuickAutoUpscaleCard(
                    autoUpscale: _autoUpscale,
                    threshold: effectiveThreshold,
                    availableThresholds: RealSrSettings.availableThresholds,
                    conditionalEnabled: _conditionalEnabled,
                    forceActive: effectiveForce,
                    onAutoUpscaleChanged: _setAutoUpscale,
                    onThresholdChanged: _setThreshold,
                    onConditionalChanged: _setConditionalEnabled,
                    onOpenFullSettings: widget.onOpenFullSettings == null
                        ? null
                        : () {
                            Navigator.of(context).pop();
                            widget.onOpenFullSettings!();
                          },
                  ),
                  const SizedBox(height: 8),

                  // 4. 超分遥测 Bento 卡片
                  _MetricBentoCard(
                    icon: AppGlyphs.sparkle,
                    title: '超分',
                    statusText: _upscaleStageBadge(telemetry),
                    active: telemetry.isUpscaledActive,
                    rows: [
                      _MetricRowData(
                        icon: AppGlyphs.aspectRatio,
                        label: '分辨率',
                        value: upscaleResText,
                      ),
                      _MetricRowData(
                        icon: AppGlyphs.cpu,
                        label: '模型',
                        value: telemetry.upscaleModelLabel ?? '—',
                      ),
                      _MetricRowData(
                        icon: AppGlyphs.zoomIn,
                        label: '超分倍数',
                        value: upscaleScaleText,
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  // 5. 降噪遥测 Bento 卡片
                  _MetricBentoCard(
                    icon: AppGlyphs.wand,
                    title: '降噪',
                    statusText: _denoiseStageBadge(telemetry),
                    active: telemetry.isDenoisedActive,
                    rows: [
                      _MetricRowData(
                        icon: AppGlyphs.aspectRatio,
                        label: '降噪分辨率',
                        value: denoiseResText,
                      ),
                      _MetricRowData(
                        icon: AppGlyphs.cpu,
                        label: '模型',
                        value: denoiseActive
                            ? telemetry.denoiseModelLabel
                            : '—',
                      ),
                      _MetricRowData(
                        icon: AppGlyphs.blur,
                        label: '降噪倍数',
                        value: denoiseScaleText,
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),

                  // 6. 快捷操作 ConnectedButtonGroup（实时更新不强行关闭浮层）
                  ConnectedButtonGroup(
                    height: 38,
                    size: ConnectedButtonSize.s,
                    style: ConnectedButtonStyle.tonal,
                    spacing: 2,
                    items: [
                      ConnectedButtonItem(
                        icon: const GlyphIcon(AppGlyphs.sparkle, size: 15),
                        label: Text(effectiveOn ? '超分已开' : '开启超分'),
                        selected: effectiveOn,
                        onPressed: widget.onToggleUpscale,
                      ),
                      if (widget.onToggleDenoise != null)
                        ConnectedButtonItem(
                          icon: const GlyphIcon(AppGlyphs.wand, size: 15),
                          label: Text(telemetry.denoiseEnabled ? '降噪已开' : '降噪'),
                          selected: telemetry.denoiseEnabled,
                          onPressed: widget.onToggleDenoise!,
                        ),
                      if (widget.onToggleOriginalPreview != null)
                        ConnectedButtonItem(
                          icon: const GlyphIcon(AppGlyphs.split, size: 15),
                          label: const Text('原图'),
                          selected: telemetry.originalPreview,
                          enabled: telemetry.anyEnabled || effectiveForce,
                          onPressed: (telemetry.anyEnabled || effectiveForce)
                              ? widget.onToggleOriginalPreview!
                              : null,
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  static Glyph _headerGlyph(ReaderEnhancementTelemetry t) {
    if (t.originalPreview) return AppGlyphs.photos;
    if (t.isFailed) return AppGlyphs.error;
    if (t.isUnsupported) return AppGlyphs.block;
    if (t.isEnhancedActive) return AppGlyphs.checkCircle;
    if (t.forceUpscale) return AppGlyphs.bolt;
    return AppGlyphs.sparkle;
  }

  static String? _resolveSubtitle(
    ReaderEnhancementTelemetry telemetry,
    bool forceActive,
  ) {
    if (telemetry.isFailed &&
        telemetry.errorMessage != null &&
        telemetry.errorMessage!.isNotEmpty) {
      return telemetry.errorMessage;
    }
    if (forceActive) {
      return t.reader.forceUpscaleActiveHint;
    }
    if (telemetry.isSkipped &&
        telemetry.skipReason != null &&
        telemetry.skipReason!.isNotEmpty) {
      return telemetry.skipReason;
    }
    if (telemetry.originalPreview) return '当前显示原图，点击「原图」恢复';
    if (telemetry.thresholdLabel != null &&
        telemetry.thresholdLabel!.isNotEmpty) {
      return '生效阈值 ${telemetry.thresholdLabel} · 长按芯片预览原图';
    }
    return '长按顶栏芯片可随时预览原图';
  }

  static String _upscaleStageBadge(ReaderEnhancementTelemetry t) {
    if (t.originalPreview) return '原图对比';
    if (t.isUpscaledActive) return '已超分';
    if (t.isBusy && (t.upscaleEnabled || t.forceUpscale)) return '超分中';
    if (t.isSkipped) return '已跳过';
    if (t.isFailed && (t.upscaleEnabled || t.forceUpscale)) return '失败';
    if (t.upscaleEnabled || t.forceUpscale) return '待超分';
    return '未开启';
  }

  static String _denoiseStageBadge(ReaderEnhancementTelemetry t) {
    if (t.originalPreview && t.denoiseEnabled) return '原图对比';
    if (t.isDenoisedActive) return '已降噪';
    if (t.isBusy && t.denoiseEnabled) return '降噪中';
    if (t.isFailed && t.denoiseEnabled) return '失败';
    if (t.denoiseEnabled) return '待降噪';
    return '未开启';
  }

  static ({Color container, Color onContainer}) _resolveStatusColors(
    ColorScheme scheme,
    ReaderEnhancementTelemetry t,
  ) {
    if (t.isFailed) {
      return (
        container: scheme.errorContainer,
        onContainer: scheme.onErrorContainer,
      );
    }
    if (t.isBusy || t.forceUpscale) {
      return (
        container: scheme.tertiaryContainer,
        onContainer: scheme.onTertiaryContainer,
      );
    }
    if (t.isEnhancedActive) {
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

class _ForceUpscaleQuickCard extends StatelessWidget {
  const _ForceUpscaleQuickCard({
    required this.enabled,
    required this.onChanged,
  });

  final bool enabled;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      key: const ValueKey('reader-force-upscale-card'),
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
      decoration: ShapeDecoration(
        color: enabled
            ? scheme.tertiaryContainer.withValues(alpha: 0.52)
            : scheme.surfaceContainerHigh,
        shape: AppShape.all(14).copyWith(
          side: enabled
              ? BorderSide(color: scheme.tertiary.withValues(alpha: 0.45))
              : BorderSide.none,
        ),
      ),
      child: Row(
        children: [
          GlyphIcon(
            AppGlyphs.bolt,
            size: 16,
            color: enabled ? scheme.tertiary : scheme.onSurfaceVariant,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        t.reader.forceUpscale,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: scheme.onSurface,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    _StatusPillBadge(
                      text: t.reader.temporaryTag,
                      background: enabled
                          ? scheme.tertiaryContainer
                          : scheme.surfaceContainerHighest,
                      foreground: enabled
                          ? scheme.onTertiaryContainer
                          : scheme.onSurfaceVariant,
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  t.reader.forceUpscaleSubtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    height: 1.25,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          M3ESwitch(
            key: const ValueKey('reader-force-upscale-switch'),
            selectedIcon: const GlyphIcon(AppGlyphs.check, size: 16),
            value: enabled,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}

class _QuickAutoUpscaleCard extends StatelessWidget {
  const _QuickAutoUpscaleCard({
    required this.autoUpscale,
    required this.threshold,
    required this.availableThresholds,
    required this.conditionalEnabled,
    required this.forceActive,
    required this.onAutoUpscaleChanged,
    required this.onThresholdChanged,
    required this.onConditionalChanged,
    this.onOpenFullSettings,
  });

  final bool autoUpscale;
  final RealSrResolutionThreshold threshold;
  final List<RealSrResolutionThreshold> availableThresholds;
  final bool conditionalEnabled;
  final bool forceActive;
  final ValueChanged<bool> onAutoUpscaleChanged;
  final ValueChanged<RealSrResolutionThreshold> onThresholdChanged;
  final ValueChanged<bool> onConditionalChanged;
  final VoidCallback? onOpenFullSettings;

  static String _shortThresholdLabel(RealSrResolutionThreshold value) =>
      switch (value) {
        RealSrResolutionThreshold.p540 => '540p',
        RealSrResolutionThreshold.p720 => '720p',
        RealSrResolutionThreshold.p1080 => '1080p',
        RealSrResolutionThreshold.p1440 => '1440p',
        RealSrResolutionThreshold.p2160 => '2160p',
      };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      key: const ValueKey('reader-quick-auto-upscale-card'),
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
                AppGlyphs.sliders,
                size: 15,
                color: autoUpscale ? scheme.primary : scheme.onSurfaceVariant,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  t.reader.quickAutoUpscaleSettings,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: scheme.onSurface,
                  ),
                ),
              ),
              if (onOpenFullSettings != null)
                TextButton.icon(
                  key: const ValueKey('reader-upscale-open-drawer-button'),
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    minimumSize: const Size(0, 28),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  onPressed: onOpenFullSettings,
                  icon: const GlyphIcon(AppGlyphs.openExternal, size: 13),
                  label: Text(
                    t.reader.openUpscaleDrawer,
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: scheme.primary,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      t.realSr.autoUpscale,
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: scheme.onSurface,
                      ),
                    ),
                    Text(
                      t.reader.quickAutoUpscaleHint,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontSize: 10.5,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              M3ESwitch(
                key: const ValueKey('reader-quick-auto-upscale-switch'),
                selectedIcon: const GlyphIcon(AppGlyphs.check, size: 16),
                value: autoUpscale,
                onChanged: onAutoUpscaleChanged,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Text(
                t.realSr.resolutionThreshold,
                style: theme.textTheme.labelSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: scheme.onSurface,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  forceActive
                      ? t.reader.thresholdIgnoredWhenForced
                      : threshold.label,
                  textAlign: TextAlign.end,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: forceActive
                        ? scheme.tertiary
                        : scheme.onSurfaceVariant,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: ConnectedButtonGroup.singleSelect<RealSrResolutionThreshold>(
              size: ConnectedButtonSize.s,
              height: 32,
              spacing: 2,
              style: ConnectedButtonStyle.tonal,
              selected: threshold,
              options: [
                for (final item in availableThresholds)
                  ConnectedButtonOption<RealSrResolutionThreshold>(
                    value: item,
                    label: Text(
                      _shortThresholdLabel(item),
                      style: const TextStyle(
                        fontSize: 11,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
              ],
              onChanged: onThresholdChanged,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text(
                  t.realSr.conditionUpscaleTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: scheme.onSurface,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              M3ESwitch(
                key: const ValueKey('reader-quick-conditional-upscale-switch'),
                selectedIcon: const GlyphIcon(AppGlyphs.check, size: 16),
                value: conditionalEnabled,
                onChanged: onConditionalChanged,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MetricRowData {
  const _MetricRowData({
    required this.icon,
    required this.label,
    required this.value,
  });

  final Glyph icon;
  final String label;
  final String value;
}

class _MetricBentoCard extends StatelessWidget {
  const _MetricBentoCard({
    required this.icon,
    required this.title,
    required this.statusText,
    required this.active,
    required this.rows,
  });

  final Glyph icon;
  final String title;
  final String statusText;
  final bool active;
  final List<_MetricRowData> rows;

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
              _StatusPillBadge(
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
          const SizedBox(height: 6),
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) const SizedBox(height: 4),
            Row(
              children: [
                GlyphIcon(
                  rows[i].icon,
                  size: 13,
                  color: scheme.onSurfaceVariant,
                ),
                const SizedBox(width: 6),
                Text(
                  rows[i].label,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    rows[i].value,
                    textAlign: TextAlign.end,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: scheme.onSurface,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _StatusPillBadge extends StatelessWidget {
  const _StatusPillBadge({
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
        ),
      ),
    );
  }
}
