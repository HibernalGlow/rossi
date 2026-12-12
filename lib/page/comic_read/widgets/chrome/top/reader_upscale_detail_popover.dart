import 'package:material_ui/material_ui.dart';
import 'package:venire_design_system/venire_design_system.dart'
    show
        ConnectedButtonGroup,
        ConnectedButtonItem,
        ConnectedButtonSize,
        ConnectedButtonStyle,
        M3ELoadingIndicator;
import 'package:zephyr/icons/icons.dart';
import 'package:zephyr/reader/enhancement_telemetry.dart';
import 'package:zephyr/reader/super_resolution_status.dart';
import 'package:zephyr/widgets/common_popup.dart';

/// 顶栏超分状态芯片点击后展开的 Material 3 Expressive 详情浮层。
///
/// 采用零滚动紧凑 Bento 卡片结构，完整呈现：
/// - 当前页超分状态（已超分 / 未超分 / 超分中 / 原图对比 / 失败）
/// - 超分前后分辨率、模型名称、超分倍数
/// - 降噪状态、降噪分辨率、降噪模型与降噪倍数
/// - 本书快捷启停与原图对比控制
class ReaderUpscaleDetailPopover extends StatelessWidget {
  const ReaderUpscaleDetailPopover({
    super.key,
    required this.telemetry,
    required this.onToggleUpscale,
    this.onToggleDenoise,
    this.onToggleOriginalPreview,
  });

  final ReaderEnhancementTelemetry telemetry;
  final VoidCallback onToggleUpscale;
  final VoidCallback? onToggleDenoise;
  final VoidCallback? onToggleOriginalPreview;

  @override
  Widget build(BuildContext context) {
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

    final denoiseActive = telemetry.denoiseEnabled || telemetry.denoiseApplied;
    final denoiseResText = denoiseActive
        ? (formatImageSize(telemetry.effectiveDenoisedSize) ?? '原尺寸')
        : '—';
    final denoiseScaleText = denoiseActive ? '${telemetry.denoiseScale}×' : '—';

    final subtitle = _resolveSubtitle(telemetry);

    return CommonPopupSurface(
      padding: const EdgeInsets.all(14),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 276, maxWidth: 316),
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
                  decoration: BoxDecoration(
                    color: statusColors.container,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  alignment: Alignment.center,
                  child: telemetry.isBusy &&
                          !MediaQuery.disableAnimationsOf(context)
                      ? SizedBox.square(
                          dimension: 18,
                          child: M3ELoadingIndicator(
                            size: 18,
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
                      Text(
                        telemetry.detailedStatusTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: scheme.onSurface,
                        ),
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
                _StatusPillBadge(
                  text: telemetry.compactScaleBadge ??
                      (telemetry.originalPreview ? '原图' : '未生效'),
                  background: statusColors.container,
                  foreground: statusColors.onContainer,
                ),
              ],
            ),
            const SizedBox(height: 10),

            // 2. 超分遥测 Bento 卡片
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

            // 3. 降噪遥测 Bento 卡片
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
                  value: denoiseActive ? telemetry.denoiseModelLabel : '—',
                ),
                _MetricRowData(
                  icon: AppGlyphs.blur,
                  label: '降噪倍数',
                  value: denoiseScaleText,
                ),
              ],
            ),
            const SizedBox(height: 10),

            // 4. 快捷操作 ConnectedButtonGroup
            ConnectedButtonGroup(
              height: 38,
              size: ConnectedButtonSize.s,
              style: ConnectedButtonStyle.tonal,
              spacing: 2,
              items: [
                ConnectedButtonItem(
                  icon: const GlyphIcon(AppGlyphs.sparkle, size: 15),
                  label: Text(telemetry.upscaleEnabled ? '超分已开' : '开启超分'),
                  selected: telemetry.upscaleEnabled,
                  onPressed: () {
                    Navigator.of(context).pop();
                    onToggleUpscale();
                  },
                ),
                if (onToggleDenoise != null)
                  ConnectedButtonItem(
                    icon: const GlyphIcon(AppGlyphs.wand, size: 15),
                    label: Text(telemetry.denoiseEnabled ? '降噪已开' : '降噪'),
                    selected: telemetry.denoiseEnabled,
                    onPressed: () {
                      Navigator.of(context).pop();
                      onToggleDenoise!();
                    },
                  ),
                if (onToggleOriginalPreview != null)
                  ConnectedButtonItem(
                    icon: const GlyphIcon(AppGlyphs.split, size: 15),
                    label: const Text('原图'),
                    selected: telemetry.originalPreview,
                    enabled: telemetry.anyEnabled,
                    onPressed: telemetry.anyEnabled
                        ? () {
                            Navigator.of(context).pop();
                            onToggleOriginalPreview!();
                          }
                        : null,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  static Glyph _headerGlyph(ReaderEnhancementTelemetry t) {
    if (t.originalPreview) return AppGlyphs.photos;
    if (t.isFailed) return AppGlyphs.error;
    if (t.isUnsupported) return AppGlyphs.block;
    if (t.isEnhancedActive) return AppGlyphs.checkCircle;
    return AppGlyphs.sparkle;
  }

  static String? _resolveSubtitle(ReaderEnhancementTelemetry t) {
    if (t.isFailed && t.errorMessage != null && t.errorMessage!.isNotEmpty) {
      return t.errorMessage;
    }
    if (t.isSkipped && t.skipReason != null && t.skipReason!.isNotEmpty) {
      return t.skipReason;
    }
    if (t.originalPreview) return '当前显示原图，点击「原图」恢复';
    if (t.thresholdLabel != null && t.thresholdLabel!.isNotEmpty) {
      return '生效阈值 ${t.thresholdLabel} · 长按芯片预览原图';
    }
    return '长按顶栏芯片可随时预览原图';
  }

  static String _upscaleStageBadge(ReaderEnhancementTelemetry t) {
    if (t.originalPreview) return '原图对比';
    if (t.isUpscaledActive) return '已超分';
    if (t.isBusy && t.upscaleEnabled) return '超分中';
    if (t.isSkipped) return '已跳过';
    if (t.isFailed && t.upscaleEnabled) return '失败';
    if (t.upscaleEnabled) return '待超分';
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
    if (t.isBusy) {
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
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(14),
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
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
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
