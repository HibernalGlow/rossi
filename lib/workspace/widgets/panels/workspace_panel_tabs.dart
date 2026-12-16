import 'package:material_ui/material_ui.dart';
import 'package:venire_design_system/venire_design_system.dart';
import 'package:zephyr/workspace/registry/workspace_panel_registry.dart';

/// 泳道面板切换条：统一采用 Venire Material 3 Expressive [ConnectedButtonGroup]。
///
/// 遵循泳道栏头「面板图标必须完整展示」契约：关闭 `autoOverflow`，避免把
/// 「下载任务」等靠后的面板折叠进溢出菜单；极窄泳道下由外层横向滚动兜底。
class WorkspacePanelTabs extends StatelessWidget {
  const WorkspacePanelTabs({
    super.key,
    required this.panels,
    required this.activeId,
    required this.onSelected,
    required this.onHide,
    this.vertical = false,
    this.canRightClickHide = true,
  });

  final List<WorkspacePanelDefinition> panels;
  final String? activeId;
  final ValueChanged<WorkspacePanelDefinition> onSelected;
  final ValueChanged<WorkspacePanelDefinition> onHide;
  final bool vertical;

  /// 「右键图标 = 收起这块面板」要不要生效（见
  /// `WorkspaceInteractionSettings.panelTabRightClickHide`，设置页那颗开关）。
  final bool canRightClickHide;

  @override
  Widget build(BuildContext context) {
    if (panels.isEmpty) return const SizedBox.shrink();
    final effectiveActiveId = panels.any((p) => p.id == activeId)
        ? activeId
        : panels.first.id;

    return SingleChildScrollView(
      scrollDirection: vertical ? Axis.vertical : Axis.horizontal,
      primary: false,
      child: ConnectedButtonGroup(
        direction: vertical ? Axis.vertical : Axis.horizontal,
        size: ConnectedButtonSize.xs,
        style: ConnectedButtonStyle.filled,
        displayMode: ConnectedButtonDisplayMode.iconOnly,
        collapseLabelsOnOverflow: false,
        autoOverflow: false,
        height: 30,
        spacing: 2,
        items: [
          for (final panel in panels)
            ConnectedButtonItem(
              key: ValueKey<String>('rossi_lane_panel_tab:${panel.id}'),
              label: Text(panel.title),
              tooltip:
                  '${panel.title}'
                  '${panel.canMove ? '（编辑布局后长按排序 / 换泳道）' : ''}'
                  '${panel.canHide && canRightClickHide ? '　右键收起' : ''}',
              selected: panel.id == effectiveActiveId,
              icon: GlyphIcon(
                panel.icon,
                fill: panel.id == effectiveActiveId ? 1.0 : 0.0,
                size: 15,
              ),
              onPressed: () => onSelected(panel),
              onLongPress: panel.canHide && canRightClickHide
                  ? () => onHide(panel)
                  : null,
            ),
        ],
      ),
    );
  }
}
