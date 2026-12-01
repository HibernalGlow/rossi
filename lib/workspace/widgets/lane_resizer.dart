import 'package:material_ui/material_ui.dart';
import 'package:zephyr/widgets/motion/expressive_motion.dart';
import 'package:zephyr/workspace/model/workspace_strip_metrics.dart';

/// 水平泳道拖拽分栏手柄（MD3 Expressive 悬浮胶囊把手风格）
class LaneResizer extends StatefulWidget {
  /// 手柄的**占位宽度**，与 [WorkspaceStripMetrics.defaultResizerWidth] 保持严格一致。
  static const double width = WorkspaceStripMetrics.defaultResizerWidth;

  final ValueChanged<double> onDragDelta;
  final VoidCallback? onDoubleTapReset;

  const LaneResizer({
    super.key,
    required this.onDragDelta,
    this.onDoubleTapReset,
  });

  @override
  State<LaneResizer> createState() => _LaneResizerState();
}

class _LaneResizerState extends State<LaneResizer> {
  bool _isHovered = false;
  bool _isDragging = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final active = _isHovered || _isDragging;

    final pillColor = _isDragging
        ? scheme.primary
        : _isHovered
        ? scheme.primary.withValues(alpha: 0.8)
        : scheme.outlineVariant.withValues(alpha: 0.65);

    return MouseRegion(
      cursor: SystemMouseCursors.resizeColumn,
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onDoubleTap: widget.onDoubleTapReset,
        onHorizontalDragStart: (_) => setState(() => _isDragging = true),
        onHorizontalDragEnd: (_) => setState(() => _isDragging = false),
        onHorizontalDragCancel: () => setState(() => _isDragging = false),
        onHorizontalDragUpdate: (details) {
          widget.onDragDelta(details.delta.dx);
        },
        child: SizedBox(
          width: LaneResizer.width,
          child: Center(
            child: AnimatedContainer(
              duration: ExpressiveMotion.duration(
                context,
                ExpressiveMotion.spatialDuration,
              ),
              curve: ExpressiveMotion.spatialCurveOf(context),
              width: _isDragging
                  ? 5.0
                  : active
                  ? 4.5
                  : 3.5,
              height: _isDragging
                  ? 84.0
                  : active
                  ? 68.0
                  : 44.0,
              decoration: BoxDecoration(
                color: pillColor,
                borderRadius: BorderRadius.circular(999),
                boxShadow: active
                    ? [
                        BoxShadow(
                          color: scheme.primary.withValues(alpha: 0.32),
                          blurRadius: 8,
                        ),
                      ]
                    : null,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
