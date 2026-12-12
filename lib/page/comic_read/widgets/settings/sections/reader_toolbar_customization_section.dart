import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:venire_design_system/venire_design_system.dart'
    show
        ConnectedButtonGroup,
        ConnectedButtonOption,
        ConnectedButtonSize,
        ConnectedButtonStyle;
import 'package:zephyr/icons/icons.dart';
import 'package:zephyr/page/comic_read/model/reader_toolbar_customization.dart';
import 'package:zephyr/page/comic_read/widgets/settings/reader_settings_primitives.dart';

/// 阅读器工具栏自定义分区（参考 Ptilo 顶部工具栏自定义体系，Rossi & Ptilo 共用）：
/// - 顶栏 / 底栏分组切换；
/// - 每项支持 `显示 / 更多 / 隐藏` 三态与上下排序；
/// - 支持一键控制外部源（Ptilo）快捷操作岛显隐与恢复默认。
class ReaderToolbarCustomizationSection extends StatefulWidget {
  const ReaderToolbarCustomizationSection({super.key});

  @override
  State<ReaderToolbarCustomizationSection> createState() =>
      _ReaderToolbarCustomizationSectionState();
}

class _ReaderToolbarCustomizationSectionState
    extends State<ReaderToolbarCustomizationSection> {
  bool _editingBottomBar = false;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;

    return ListenableBuilder(
      listenable: ReaderToolbarCustomizationStore.instance,
      builder: (context, _) {
        final store = ReaderToolbarCustomizationStore.instance;
        final cfg = store.value;
        final rules = _editingBottomBar
            ? cfg.normalizedBottomBarItems
            : cfg.normalizedTopBarItems;

        void updateRules(List<ReaderToolbarItemRule> next) {
          HapticFeedback.selectionClick();
          store.update(
            (c) => _editingBottomBar
                ? c.copyWith(bottomBarItems: next)
                : c.copyWith(topBarItems: next),
          );
        }

        void moveRule(int index, int delta) {
          final target = index + delta;
          if (target < 0 || target >= rules.length) return;
          final next = List<ReaderToolbarItemRule>.of(rules);
          final item = next.removeAt(index);
          next.insert(target, item);
          updateRules(next);
        }

        void setPlacement(int index, ReaderToolbarItemPlacement placement) {
          final next = List<ReaderToolbarItemRule>.of(rules);
          next[index] = next[index].copyWith(placement: placement);
          updateRules(next);
        }

        return SettingsSection(
          title: '阅读器工具栏自定义',
          icon: AppGlyphs.gridPlus,
          trailing: TextButton(
            onPressed: () {
              HapticFeedback.selectionClick();
              store.reset();
            },
            child: const Text('恢复默认'),
          ),
          children: [
            SettingsCardGroup(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
                  child: ConnectedButtonGroup.singleSelect<bool>(
                    equalWidth: true,
                    size: ConnectedButtonSize.s,
                    height: 38,
                    style: ConnectedButtonStyle.tonal,
                    selected: _editingBottomBar,
                    options: const [
                      ConnectedButtonOption<bool>(
                        value: false,
                        icon: GlyphIcon(AppGlyphs.rowsTwo, size: 16),
                        label: Text('顶栏按钮'),
                      ),
                      ConnectedButtonOption<bool>(
                        value: true,
                        icon: GlyphIcon(AppGlyphs.layoutList, size: 16),
                        label: Text('底栏按钮'),
                      ),
                    ],
                    onChanged: (v) {
                      HapticFeedback.selectionClick();
                      setState(() => _editingBottomBar = v);
                    },
                  ),
                ),
                SettingsSwitchTile(
                  title: '显示外部源操作岛（Ptilo）',
                  subtitle: '在顶栏或移动端底栏展示收藏、Keep、下载与标签快捷组',
                  value: cfg.showExternalSourceActions,
                  onChanged: (v) => store.update(
                    (c) => c.copyWith(showExternalSourceActions: v),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                  child: Column(
                    children: [
                      for (var i = 0; i < rules.length; i++) ...[
                        if (i > 0) const SizedBox(height: 6),
                        _ToolbarRuleRow(
                          label: _editingBottomBar
                              ? ReaderBottomBarActionIds.labelOf(rules[i].id)
                              : ReaderTopBarActionIds.labelOf(rules[i].id),
                          placement: rules[i].placement,
                          canMoveUp: i > 0,
                          canMoveDown: i < rules.length - 1,
                          onMoveUp: () => moveRule(i, -1),
                          onMoveDown: () => moveRule(i, 1),
                          onPlacementChanged: (p) => setPlacement(i, p),
                          scheme: scheme,
                          tt: tt,
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}

class _ToolbarRuleRow extends StatelessWidget {
  const _ToolbarRuleRow({
    required this.label,
    required this.placement,
    required this.canMoveUp,
    required this.canMoveDown,
    required this.onMoveUp,
    required this.onMoveDown,
    required this.onPlacementChanged,
    required this.scheme,
    required this.tt,
  });

  final String label;
  final ReaderToolbarItemPlacement placement;
  final bool canMoveUp;
  final bool canMoveDown;
  final VoidCallback onMoveUp;
  final VoidCallback onMoveDown;
  final ValueChanged<ReaderToolbarItemPlacement> onPlacementChanged;
  final ColorScheme scheme;
  final TextTheme tt;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              InkWell(
                borderRadius: BorderRadius.circular(6),
                onTap: canMoveUp ? onMoveUp : null,
                child: Padding(
                  padding: const EdgeInsets.all(2),
                  child: Icon(
                    Icons.keyboard_arrow_up_rounded,
                    size: 16,
                    color: canMoveUp
                        ? scheme.onSurfaceVariant
                        : scheme.onSurfaceVariant.withValues(alpha: 0.28),
                  ),
                ),
              ),
              InkWell(
                borderRadius: BorderRadius.circular(6),
                onTap: canMoveDown ? onMoveDown : null,
                child: Padding(
                  padding: const EdgeInsets.all(2),
                  child: Icon(
                    Icons.keyboard_arrow_down_rounded,
                    size: 16,
                    color: canMoveDown
                        ? scheme.onSurfaceVariant
                        : scheme.onSurfaceVariant.withValues(alpha: 0.28),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: tt.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
          const SizedBox(width: 6),
          ConnectedButtonGroup.singleSelect<ReaderToolbarItemPlacement>(
            size: ConnectedButtonSize.xs,
            height: 30,
            style: ConnectedButtonStyle.tonal,
            spacing: 2,
            selected: placement,
            options: [
              for (final p in ReaderToolbarItemPlacement.values)
                ConnectedButtonOption<ReaderToolbarItemPlacement>(
                  value: p,
                  label: Text(p.label),
                ),
            ],
            onChanged: onPlacementChanged,
          ),
        ],
      ),
    );
  }
}
