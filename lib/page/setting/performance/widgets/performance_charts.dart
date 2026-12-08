import 'package:material_ui/material_ui.dart';
import 'package:venire_diagnostics/venire_diagnostics.dart';
import 'package:zephyr/service/performance/performance_metrics.dart';

VenirePerformanceSeverity _toVenireSeverity(PerformanceSeverity severity) {
  return switch (severity) {
    PerformanceSeverity.healthy => VenirePerformanceSeverity.healthy,
    PerformanceSeverity.info => VenirePerformanceSeverity.info,
    PerformanceSeverity.warning => VenirePerformanceSeverity.warning,
    PerformanceSeverity.critical => VenirePerformanceSeverity.critical,
  };
}

/// 环形健康评分仪表盘（委托复用共享包 `venire_diagnostics` 的 `VenireHealthScoreGauge`）。
class HealthScoreGauge extends StatelessWidget {
  const HealthScoreGauge({
    super.key,
    required this.score,
    required this.severity,
    required this.label,
    this.size = 104,
  });

  final int score;
  final PerformanceSeverity severity;
  final String label;
  final double size;

  @override
  Widget build(BuildContext context) {
    return VenireHealthScoreGauge(
      score: score,
      severity: _toVenireSeverity(severity),
      label: label,
      size: size,
    );
  }
}

/// 实时折线面积图（委托复用共享包 `venire_diagnostics` 的 `VenirePerformanceSparklineChart`）。
class PerformanceSparklineChart extends StatelessWidget {
  const PerformanceSparklineChart({
    super.key,
    required this.title,
    required this.values,
    required this.unit,
    required this.lineColor,
    this.emptyHint = '—',
    this.minY,
    this.maxY,
    this.warningThreshold,
    this.warningLabel,
    this.height = 112,
  });

  final String title;
  final List<double> values;
  final String unit;
  final Color lineColor;
  final String emptyHint;
  final double? minY;
  final double? maxY;
  final double? warningThreshold;
  final String? warningLabel;
  final double height;

  @override
  Widget build(BuildContext context) {
    return VenirePerformanceSparklineChart(
      title: title,
      values: values,
      unit: unit,
      lineColor: lineColor,
      emptyHint: emptyHint,
      minY: minY,
      maxY: maxY,
      warningThreshold: warningThreshold,
      warningLabel: warningLabel,
      height: height,
    );
  }
}

/// 分段堆叠进度条（委托复用共享包 `venire_diagnostics` 的 `VenireSegmentedUsageBar`）。
class SegmentedUsageBar extends StatelessWidget {
  const SegmentedUsageBar({
    super.key,
    required this.segments,
    this.height = 12,
  });

  final List<({String label, int bytes, Color color})> segments;
  final double height;

  @override
  Widget build(BuildContext context) {
    return VenireSegmentedUsageBar(segments: segments, height: height);
  }
}

/// 按严重等级解析强调色（与 `venire_diagnostics` 配色规范一致）。
Color severityAccentColor(ColorScheme scheme, PerformanceSeverity severity) {
  return switch (severity) {
    PerformanceSeverity.healthy => const Color(0xFF2E7D32),
    PerformanceSeverity.info => scheme.primary,
    PerformanceSeverity.warning => const Color(0xFFD97706),
    PerformanceSeverity.critical => scheme.error,
  };
}

/// 按严重等级解析容器底色（与 `venire_diagnostics` 配色规范一致）。
Color severityContainerColor(
  ColorScheme scheme,
  PerformanceSeverity severity,
) {
  return switch (severity) {
    PerformanceSeverity.healthy =>
      const Color(0xFF2E7D32).withValues(alpha: 0.12),
    PerformanceSeverity.info => scheme.primaryContainer.withValues(alpha: 0.65),
    PerformanceSeverity.warning =>
      const Color(0xFFD97706).withValues(alpha: 0.14),
    PerformanceSeverity.critical =>
      scheme.errorContainer.withValues(alpha: 0.75),
  };
}
