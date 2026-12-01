import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:zephyr/service/performance/performance_metrics.dart';

/// 环形健康评分仪表盘（Material 3 Expressive 风格）。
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
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final accent = severityAccentColor(scheme, severity);

    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _HealthGaugePainter(
          progress: (score.clamp(0, 100)) / 100.0,
          trackColor: scheme.surfaceContainerHighest,
          progressColor: accent,
        ),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '$score',
                style: theme.textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: accent,
                  height: 1.05,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                label,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HealthGaugePainter extends CustomPainter {
  const _HealthGaugePainter({
    required this.progress,
    required this.trackColor,
    required this.progressColor,
  });

  final double progress;
  final Color trackColor;
  final Color progressColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    const strokeWidth = 10.0;
    final radius = (math.min(size.width, size.height) - strokeWidth) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    const startAngle = math.pi * 0.78;
    const sweepTotal = math.pi * 1.44;

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    final progressPaint = Paint()
      ..color = progressColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(rect, startAngle, sweepTotal, false, trackPaint);
    if (progress > 0) {
      canvas.drawArc(
        rect,
        startAngle,
        sweepTotal * progress.clamp(0.0, 1.0),
        false,
        progressPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _HealthGaugePainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.trackColor != trackColor ||
      oldDelegate.progressColor != progressColor;
}

/// 实时折线面积图（支持可选预警阈值参考线）。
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
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final hasData = values.isNotEmpty;
    final latest = hasData ? values.last : 0.0;
    final peak = hasData ? values.reduce(math.max) : 0.0;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: scheme.outlineVariant.withValues(alpha: 0.45),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: scheme.onSurface,
                  ),
                ),
              ),
              if (hasData)
                Text(
                  '${latest.toStringAsFixed(1)} $unit · max ${peak.toStringAsFixed(1)}',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: height,
            child: !hasData
                ? Center(
                    child: Text(
                      emptyHint,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  )
                : CustomPaint(
                    painter: _SparklinePainter(
                      values: values,
                      lineColor: lineColor,
                      gridColor: scheme.outlineVariant.withValues(alpha: 0.35),
                      warningColor: scheme.error.withValues(alpha: 0.72),
                      minY: minY,
                      maxY: maxY,
                      warningThreshold: warningThreshold,
                    ),
                    child: warningLabel != null && warningThreshold != null
                        ? Align(
                            alignment: Alignment.topRight,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: scheme.surfaceContainerHigh.withValues(
                                  alpha: 0.85,
                                ),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                warningLabel!,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  fontSize: 10,
                                  color: scheme.error,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          )
                        : null,
                  ),
          ),
        ],
      ),
    );
  }
}

class _SparklinePainter extends CustomPainter {
  const _SparklinePainter({
    required this.values,
    required this.lineColor,
    required this.gridColor,
    required this.warningColor,
    this.minY,
    this.maxY,
    this.warningThreshold,
  });

  final List<double> values;
  final Color lineColor;
  final Color gridColor;
  final Color warningColor;
  final double? minY;
  final double? maxY;
  final double? warningThreshold;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty || size.width <= 0 || size.height <= 0) return;

    final dataMin = values.reduce(math.min);
    final dataMax = values.reduce(math.max);
    final low = minY ?? math.min(0.0, dataMin);
    var high = maxY ?? math.max(dataMax * 1.15, low + 1.0);
    if (warningThreshold != null && warningThreshold! > high) {
      high = warningThreshold! * 1.1;
    }
    final range = math.max(high - low, 1.0);

    // 水平参考网格线
    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 1;
    for (var i = 0; i <= 2; i++) {
      final y = size.height * (i / 2);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    // 预警阈值虚线
    if (warningThreshold != null) {
      final norm = ((warningThreshold! - low) / range).clamp(0.0, 1.0);
      final wy = size.height * (1.0 - norm);
      final dashPaint = Paint()
        ..color = warningColor
        ..strokeWidth = 1.2;
      const dashWidth = 5.0;
      const dashGap = 4.0;
      var x = 0.0;
      while (x < size.width) {
        canvas.drawLine(
          Offset(x, wy),
          Offset(math.min(x + dashWidth, size.width), wy),
          dashPaint,
        );
        x += dashWidth + dashGap;
      }
    }

    final points = <Offset>[];
    final count = values.length;
    for (var i = 0; i < count; i++) {
      final x = count == 1 ? size.width : (i / (count - 1)) * size.width;
      final norm = ((values[i] - low) / range).clamp(0.0, 1.0);
      final y = size.height * (1.0 - norm);
      points.add(Offset(x, y));
    }

    final linePath = Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 1; i < points.length; i++) {
      final prev = points[i - 1];
      final curr = points[i];
      final midX = (prev.dx + curr.dx) / 2;
      linePath.cubicTo(midX, prev.dy, midX, curr.dy, curr.dx, curr.dy);
    }

    final areaPath = Path.from(linePath)
      ..lineTo(points.last.dx, size.height)
      ..lineTo(points.first.dx, size.height)
      ..close();

    final areaPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          lineColor.withValues(alpha: 0.28),
          lineColor.withValues(alpha: 0.02),
        ],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));

    final strokePaint = Paint()
      ..color = lineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    canvas.drawPath(areaPath, areaPaint);
    canvas.drawPath(linePath, strokePaint);

    // 末点高亮圆点
    final dotPaint = Paint()..color = lineColor;
    canvas.drawCircle(points.last, 3.5, dotPaint);
  }

  @override
  bool shouldRepaint(covariant _SparklinePainter oldDelegate) =>
      oldDelegate.values != values ||
      oldDelegate.lineColor != lineColor ||
      oldDelegate.warningThreshold != warningThreshold;
}

/// 分段堆叠进度条（用于磁盘缓存分类占比展示）。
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
    final scheme = Theme.of(context).colorScheme;
    final total = segments.fold<int>(0, (sum, s) => sum + math.max(0, s.bytes));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: Container(
            height: height,
            color: scheme.surfaceContainerHighest,
            child: total <= 0
                ? null
                : Row(
                    children: [
                      for (final seg in segments)
                        if (seg.bytes > 0)
                          Expanded(
                            flex: math.max(1, (seg.bytes * 1000 ~/ total)),
                            child: Container(color: seg.color),
                          ),
                    ],
                  ),
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 14,
          runSpacing: 6,
          children: [
            for (final seg in segments)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: seg.color,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '${seg.label}: ${formatPerfBytes(seg.bytes)}',
                    style: Theme.of(context).textTheme.labelSmall
                        ?.copyWith(color: scheme.onSurfaceVariant),
                  ),
                ],
              ),
          ],
        ),
      ],
    );
  }
}

/// 按严重等级解析强调色。
Color severityAccentColor(ColorScheme scheme, PerformanceSeverity severity) {
  return switch (severity) {
    PerformanceSeverity.healthy => const Color(0xFF2E7D32),
    PerformanceSeverity.info => scheme.primary,
    PerformanceSeverity.warning => const Color(0xFFD97706),
    PerformanceSeverity.critical => scheme.error,
  };
}

/// 按严重等级解析容器底色。
Color severityContainerColor(ColorScheme scheme, PerformanceSeverity severity) {
  return switch (severity) {
    PerformanceSeverity.healthy => const Color(
      0xFF2E7D32,
    ).withValues(alpha: 0.12),
    PerformanceSeverity.info => scheme.primaryContainer.withValues(alpha: 0.65),
    PerformanceSeverity.warning => const Color(
      0xFFD97706,
    ).withValues(alpha: 0.14),
    PerformanceSeverity.critical => scheme.errorContainer.withValues(
      alpha: 0.75,
    ),
  };
}
