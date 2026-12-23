import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/icons/icons.dart';
import 'package:zephyr/widgets/motion/expressive_motion.dart';
import 'package:venire_design_system/venire_design_system.dart';
import 'package:venire_settings_kit/venire_settings_kit.dart'
    show VenireExpressiveToggleChip;

/// 只在阅读设置面板启用渐进说明，共用控件在工作台里仍可直接展示说明。
class SettingsPresentationScope extends InheritedWidget {
  const SettingsPresentationScope({
    super.key,
    required this.showDescriptions,
    required this.animate,
    required super.child,
  });

  final bool showDescriptions;
  final bool animate;

  static SettingsPresentationScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SettingsPresentationScope>();

  @override
  bool updateShouldNotify(SettingsPresentationScope oldWidget) =>
      showDescriptions != oldWidget.showDescriptions ||
      animate != oldWidget.animate;
}

/// 设置动作与帮助有独立点击目标，展开说明不会改变设置值。
class SettingsDetailTile extends StatefulWidget {
  const SettingsDetailTile({
    super.key,
    required this.title,
    this.description,
    this.trailing,
    this.onTap,
    this.stackControlOnNarrow = false,
    this.enabled = true,
  });

  final String title;
  final String? description;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool stackControlOnNarrow;
  final bool enabled;

  @override
  State<SettingsDetailTile> createState() => _SettingsDetailTileState();
}

class _SettingsDetailTileState extends State<SettingsDetailTile> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final scope = SettingsPresentationScope.maybeOf(context);
    final hasDescription = widget.description?.isNotEmpty ?? false;
    final expanded =
        hasDescription && (_expanded || (scope?.showDescriptions ?? false));
    final animate =
        (scope?.animate ?? true) && !MediaQuery.disableAnimationsOf(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        InkWell(
          onTap: widget.enabled ? widget.onTap : null,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 3, 8, 3),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final stackControl =
                    widget.stackControlOnNarrow &&
                    (constraints.maxWidth < 340 ||
                        MediaQuery.textScalerOf(context).scale(14) > 20);
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 38),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              widget.title,
                              style: Theme.of(context).textTheme.bodyMedium
                                  ?.copyWith(
                                    fontWeight: FontWeight.w500,
                                    color: widget.enabled
                                        ? scheme.onSurface
                                        : scheme.onSurfaceVariant,
                                  ),
                            ),
                          ),
                          if (hasDescription)
                            Semantics(
                              expanded: expanded,
                              child: IconButton(
                                tooltip: '${t.common.help}: ${widget.title}',
                                isSelected: expanded,
                                visualDensity: VisualDensity.compact,
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints.tightFor(
                                  width: 32,
                                  height: 32,
                                ),
                                style: IconButton.styleFrom(
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                  foregroundColor: scheme.onSurfaceVariant,
                                ),
                                icon: const GlyphIcon(AppGlyphs.info, size: 15),
                                selectedIcon: GlyphIcon(
                                  AppGlyphs.info,
                                  size: 15,
                                  color: scheme.primary,
                                ),
                                onPressed: () {
                                  HapticFeedback.selectionClick();
                                  setState(() => _expanded = !_expanded);
                                },
                              ),
                            ),
                          if (!stackControl && widget.trailing != null)
                            widget.trailing!,
                        ],
                      ),
                    ),
                    if (stackControl && widget.trailing != null)
                      Align(
                        alignment: AlignmentDirectional.centerEnd,
                        child: widget.trailing!,
                      ),
                  ],
                );
              },
            ),
          ),
        ),
        AnimatedSize(
          duration: animate ? ExpressiveMotion.spatialDuration : Duration.zero,
          curve: ExpressiveMotion.spatialCurve,
          alignment: Alignment.topCenter,
          child: expanded
              ? Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 14, 10),
                  child: Text(
                    widget.description!,
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: scheme.onSurfaceVariant, height: 1.4),
                  ),
                )
              : const SizedBox.shrink(),
        ),
      ],
    );
  }
}

/// 次要调节按任务收纳，折叠时仍显示当前状态。
class SettingsFoldout extends StatelessWidget {
  const SettingsFoldout({
    super.key,
    required this.title,
    required this.child,
    this.summary,
    this.icon,
  });

  final String title;
  final String? summary;
  final Glyph? icon;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final animate =
        (SettingsPresentationScope.maybeOf(context)?.animate ?? true) &&
        !MediaQuery.disableAnimationsOf(context);
    return Material(
      color: scheme.surfaceContainer,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: scheme.outlineVariant.withValues(alpha: 0.28),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        shape: const Border(),
        collapsedShape: const Border(),
        dense: true,
        tilePadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
        childrenPadding: const EdgeInsets.fromLTRB(4, 0, 4, 6),
        leading: icon == null
            ? null
            : GlyphIcon(icon!, size: 17, color: scheme.primary),
        title: Text(
          title,
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        subtitle: summary == null
            ? null
            : Text(summary!, style: Theme.of(context).textTheme.bodySmall),
        expansionAnimationStyle: animate
            ? AnimationStyle(
                duration: ExpressiveMotion.spatialDuration,
                curve: ExpressiveMotion.spatialCurve,
              )
            : AnimationStyle.noAnimation,
        children: [child],
      ),
    );
  }
}

/// 同一任务里的多个独立开关以图标卡片组合，整块是一个选择区。
class SettingsToggleOption {
  const SettingsToggleOption({
    required this.title,
    required this.description,
    required this.icon,
    required this.selected,
    required this.onChanged,
  });
  final String title;
  final String description;
  final Glyph icon;
  final bool selected;
  final ValueChanged<bool> onChanged;
}

class SettingsToggleGroup extends StatelessWidget {
  const SettingsToggleGroup({super.key, required this.options});
  final List<SettingsToggleOption> options;

  @override
  Widget build(BuildContext context) {
    final showDescriptions =
        SettingsPresentationScope.maybeOf(context)?.showDescriptions ?? false;
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final option in options)
                VenireExpressiveToggleChip(
                  label: option.title,
                  glyph: option.icon,
                  selected: option.selected,
                  onTap: () => option.onChanged(!option.selected),
                ),
            ],
          ),
          if (showDescriptions) _descriptions(context),
        ],
      ),
    );
  }

  Widget _descriptions(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(6, 10, 6, 2),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final option in options) ...[
          Text(option.title, style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 2),
          Text(
            option.description,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 10),
        ],
      ],
    ),
  );
}
