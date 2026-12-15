// Rossi 侧栏薄适配层：委托至 `venire_design_system` 的统一 `VenireSidebar`，
// 获得最新版随机系统形状、层叠图标、EnergyUI 光效与着色器动效、内嵌标题栏
// `topSpacerBuilder` 支持，同时保持 `NavigationSidebar` / `SidebarDestination` /
// `SidebarAction` 的公共 API 与既有组件测试 100% 兼容。

import 'package:material_ui/material_ui.dart';
import 'package:venire_design_system/venire_design_system.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/icons/icons.dart';

class SidebarDestination {
  const SidebarDestination({
    required this.glyph,
    required this.label,
    this.id,
    this.energyFamily,
    this.layers,
    this.layeredIcon = false,
    this.isAction = false,
  });

  final Glyph glyph;
  final String label;
  final String? id;
  final VenireEnergyAccentFamily? energyFamily;
  final VenireNavigationLayers? layers;
  final bool layeredIcon;
  final bool isAction;
}

/// 底部动作区的一条。与 [SidebarDestination] 长得一样、画法也一样，
/// 差别只在「点了不换页」—— 所以它没有 `selected`。
class SidebarAction {
  const SidebarAction({
    required this.glyph,
    required this.label,
    required this.onTap,
    this.id,
  });

  final Glyph glyph;
  final String label;
  final VoidCallback onTap;
  final String? id;
}

/// 统一委托至 [VenireSidebar] 的 Rossi 侧栏组件。
class NavigationSidebar extends StatelessWidget {
  const NavigationSidebar({
    super.key,
    required this.destinations,
    required this.selectedIndex,
    required this.expanded,
    required this.onSelected,
    this.onToggle,
    this.windowControls = Size.zero,
    this.topSpacerBuilder,
    this.actions = const [],
    this.onCustomize,
    this.customizeLabel,
    this.labelMode = VenireSidebarLabelMode.always,
    this.reduceMotion = false,
  });

  final List<SidebarDestination> destinations;
  final int selectedIndex;
  final bool expanded;
  final ValueChanged<int> onSelected;
  final VoidCallback? onToggle;
  final Size windowControls;
  final Widget Function(BuildContext context, double height)? topSpacerBuilder;

  /// 底部的动作区（打开本地漫画 / GPU 上屏 / 工作台 / 搜索…）。
  final List<SidebarAction> actions;

  /// 传了才画那颗「自定义导航」入口；不传就整条不出现。
  final VoidCallback? onCustomize;

  /// 那颗入口的文案。为空时退回通用词条。
  final String? customizeLabel;
  final VenireSidebarLabelMode labelMode;
  final bool reduceMotion;

  @override
  Widget build(BuildContext context) {
    return VenireSidebar(
      destinations: [
        for (final (index, destination) in destinations.indexed)
          VenireSidebarDestination(
            id: destination.id ?? 'rossi_dest_$index',
            label: destination.label,
            icon: GlyphIcon(destination.glyph, size: 22),
            selectedIcon: GlyphIcon(destination.glyph, size: 22, fill: 1.0),
            energyFamily: destination.energyFamily,
            layers: destination.layers,
            layeredIcon: destination.layeredIcon,
            isAction: destination.isAction,
          ),
      ],
      selectedIndex: selectedIndex,
      expanded: expanded,
      onSelected: onSelected,
      onToggle: onToggle,
      toggleCollapseLabel: t.navigation.sidebarCollapse,
      toggleExpandLabel: t.navigation.sidebarExpand,
      windowControls: windowControls,
      topSpacerBuilder: topSpacerBuilder,
      labelMode: labelMode,
      reduceMotion: reduceMotion,
      actions: [
        for (final (index, action) in actions.indexed)
          VenireSidebarAction(
            id: action.id ?? 'rossi_action_$index',
            label: action.label,
            icon: GlyphIcon(action.glyph, size: 20),
            tooltip: action.label,
            onTap: action.onTap,
          ),
      ],
      onCustomize: onCustomize,
      customizeLabel: customizeLabel ?? t.navigation.customize,
    );
  }
}
