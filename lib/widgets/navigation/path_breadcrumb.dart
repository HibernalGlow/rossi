import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/type/breadcrumb_style.dart';
import 'package:zephyr/widgets/motion/action_bubble.dart';
import 'package:venire_design_system/venire_design_system.dart';

part 'path_breadcrumb_surface.dart';

class PathCrumb {
  const PathCrumb({
    required this.id,
    required this.label,
    this.isRoot = false,
    this.isCurrent = false,
  });
  final String id;
  final String label;
  final bool isRoot;
  final bool isCurrent;
}

/// 两种外观共用布局与交互；折叠菜单只转发路径，不维护导航状态。
class PathBreadcrumb extends StatelessWidget {
  const PathBreadcrumb({
    super.key,
    required this.entries,
    required this.onSelected,
    required this.overflowLabel,
    this.style = BreadcrumbStyle.restrained,
    this.enabled = true,
    this.animate = true,
    this.trailing,
    this.itemKey,
    this.viewportKey,
  });

  final List<PathCrumb> entries;
  final ValueChanged<PathCrumb> onSelected;
  final String overflowLabel;
  final BreadcrumbStyle style;
  final bool enabled;
  final bool animate;
  final Widget? trailing;
  final Key Function(PathCrumb)? itemKey;
  final Key? viewportKey;

  bool get _expressive => style == BreadcrumbStyle.expressive;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final textStyle = theme.textTheme.labelLarge!.copyWith(
      fontWeight: FontWeight.w500,
    );
    final motion = animate && !MediaQuery.disableAnimationsOf(context);
    return Semantics(
      container: true,
      child: ActionBubbleRegion(
        child: DecoratedBox(
          decoration: ShapeDecoration(
            color: scheme.surfaceContainerHigh,
            shape: _expressive
                ? const _BreadcrumbWaveBorder()
                : const StadiumBorder(),
          ),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: 6,
              vertical: _expressive ? 2 : 0,
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final available = constraints.maxWidth.isFinite
                    ? constraints.maxWidth
                    : MediaQuery.sizeOf(context).width;
                final children = <Widget>[];
                for (var index = 0; index < entries.length; index++) {
                  if (index > 0) children.add(_separator(scheme));
                  final entry = entries[index];
                  final painter = TextPainter(
                    text: TextSpan(text: entry.label, style: textStyle),
                    textDirection: Directionality.of(context),
                    textScaler: MediaQuery.textScalerOf(context),
                  )..layout(maxWidth: available);
                  final width = entry.isRoot
                      ? 48.0
                      : (painter.width + (_expressive ? 44 : 28)).clamp(
                          48.0,
                          available,
                        );
                  painter.dispose();
                  children.add(
                    _crumbButton(
                      context,
                      key: itemKey?.call(entry),
                      motion: motion,
                      width: width,
                      tooltip: entry.id,
                      current: entry.isCurrent,
                      root: entry.isRoot,
                      onPressed: enabled
                          ? () {
                              HapticFeedback.selectionClick();
                              onSelected(entry);
                            }
                          : null,
                      child: entry.isRoot
                          ? const GlyphIcon(AppGlyphs.home, size: 22)
                          : Text(
                              entry.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.start,
                              style: textStyle.copyWith(
                                color: !enabled
                                    ? scheme.onSurface.withValues(alpha: .38)
                                    : entry.isCurrent
                                    ? (_expressive
                                          ? scheme.onPrimaryContainer
                                          : scheme.primary)
                                    : scheme.onSurfaceVariant,
                                fontWeight: entry.isCurrent
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                              ),
                            ),
                    ),
                  );
                }
                if (trailing != null) {
                  children.add(
                    ActionBubbleTarget(
                      corner: 24,
                      enabled: animate && enabled,
                      child: VenireElasticPress(
                        enabled: motion && enabled,
                        child: SizedBox(
                          width: 48,
                          height: 48,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              if (_expressive)
                                Padding(
                                  padding: const EdgeInsets.all(6),
                                  child: M3EShapeContainer(
                                    kind: M3EShapeKind.cookie4Sided,
                                    color: scheme.secondaryContainer,
                                  ),
                                ),
                              trailing!,
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }
                return Wrap(
                  key: viewportKey,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: children,
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _separator(ColorScheme scheme) => SizedBox(
    width: 16,
    child: ExcludeSemantics(
      child: GlyphIcon(
        AppGlyphs.chevronForward,
        size: 14,
        color: scheme.onSurfaceVariant,
      ),
    ),
  );

  Widget _crumbButton(
    BuildContext context, {
    Key? key,
    required bool motion,
    required double width,
    required String tooltip,
    required Widget child,
    VoidCallback? onPressed,
    bool current = false,
    bool root = false,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final accent = _expressive && (current || root);
    return Tooltip(
      message: tooltip,
      child: Semantics(
        selected: current,
        child: ActionBubbleTarget(
          corner: 24,
          enabled: animate && onPressed != null,
          child: VenireElasticPress(
            enabled: motion && onPressed != null,
            child: SizedBox(
              key: key,
              width: width,
              height: 48,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (accent)
                    Padding(
                      padding: root
                          ? const EdgeInsets.all(6)
                          : const EdgeInsets.symmetric(vertical: 4),
                      child: M3EShapeContainer(
                        kind: current
                            ? M3EShapeKind.pill
                            : M3EShapeKind.cookie4Sided,
                        color: current
                            ? scheme.primaryContainer
                            : scheme.secondaryContainer,
                      ),
                    ),
                  TextButton(
                    style:
                        TextButton.styleFrom(
                              foregroundColor: accent
                                  ? (current
                                        ? scheme.onPrimaryContainer
                                        : scheme.onSecondaryContainer)
                                  : (current
                                        ? scheme.primary
                                        : scheme.onSurfaceVariant),
                              padding: EdgeInsets.symmetric(
                                horizontal: root ? 10 : (_expressive ? 18 : 12),
                              ),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              shape: const StadiumBorder(),
                            )
                            .merge(VenireElasticPress.materialUiButtonStyle)
                            .copyWith(
                              overlayColor: const WidgetStatePropertyAll(
                                Colors.transparent,
                              ),
                            ),
                    onPressed: onPressed,
                    child: child,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
