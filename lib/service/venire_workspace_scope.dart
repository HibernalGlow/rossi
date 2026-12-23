import 'package:material_ui/material_ui.dart';
import 'package:zephyr/page/setting/global/widgets/app_icon_setting_section.dart';

import 'package:venire_design_system/icons.dart';
import 'package:venire_design_system/venire_design_system.dart'
    show M3ECard, M3ECardVariant, VenireSwitchListTile;
/// 可从 Rossi 设置/更多页切换的 Venire 宿主工作区目标描述符（纯模型，零外部包依赖）。
final class VenireHostTarget {
  const VenireHostTarget({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.active,
  });

  final String id;
  final String title;
  final String subtitle;
  final bool active;
}

/// Venire 全局主题色板描述符。
final class VenireHostPreset {
  const VenireHostPreset({
    required this.id,
    required this.label,
    required this.active,
  });

  final String id;
  final String label;
  final bool active;
}

/// The host owns the platform view. Standalone Rossi has no native dependency.
typedef VenireSkwirFileViewBuilder = Widget Function({
  required String? initialPath,
  required String locale,
  required bool penetrationEnabled,
  required bool openFolderInNewTab,
  required void Function({
    bool? penetrationEnabled,
    bool? openFolderInNewTab,
  }) onOptionsChanged,
  required void Function(
    String source,
    String? initialPageName,
    String? bookNavigationJson,
  ) onOpenEntry,
  required void Function(String path, String name, bool isDirectory)
  onToggleFavorite,
  required ValueChanged<Future<bool> Function(String path)?> onTabOpenerChanged,
  required ValueChanged<String> onLocationChanged,
  required VoidCallback onFailed,
  required VoidCallback onClose,
});

/// 由上层 `module_rossi` 注入的 Venire 宿主控制契约。
/// 当 `rossi_standalone` 独立运行时为 null，相关入口自动隐藏，保持零耦合。
final class VenireHostBridge {
  const VenireHostBridge({
    required this.targets,
    required this.activeModuleId,
    required this.onSwitchModule,
    required this.isDarkMode,
    required this.onToggleThemeMode,
    required this.presets,
    required this.onSelectPreset,
    this.themePackId,
    this.onSelectThemePack,
    this.useDynamicColor,
    this.onSetUseDynamicColor,
    this.resolveExternalPanel,
    this.isSkwirFileViewAvailable,
    this.buildSkwirFileView,
  });

  final Future<bool> Function()? isSkwirFileViewAvailable;
  final VenireSkwirFileViewBuilder? buildSkwirFileView;
  final List<VenireHostTarget> targets;
  final String activeModuleId;
  final ValueChanged<String> onSwitchModule;
  final bool isDarkMode;
  final VoidCallback onToggleThemeMode;
  final List<VenireHostPreset> presets;
  final ValueChanged<String> onSelectPreset;
  final String? themePackId;
  final ValueChanged<String>? onSelectThemePack;
  final bool? useDynamicColor;
  final ValueChanged<bool>? onSetUseDynamicColor;
  final Widget? Function(BuildContext context, String panelId)?
  resolveExternalPanel;

  VenireHostTarget? get nextOtherTarget {
    for (final target in targets) {
      if (target.id != activeModuleId) return target;
    }
    return null;
  }

  VenireHostPreset? get activePreset {
    for (final preset in presets) {
      if (preset.active) return preset;
    }
    return presets.isEmpty ? null : presets.first;
  }
}

class VenireWorkspaceScope extends InheritedWidget {
  const VenireWorkspaceScope({
    super.key,
    required this.bridge,
    required super.child,
  });

  final VenireHostBridge bridge;

  static VenireHostBridge? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<VenireWorkspaceScope>()?.bridge;

  @override
  bool updateShouldNotify(VenireWorkspaceScope oldWidget) => true;
}

/// Rossi 全局设置与独立二级页共用的 Venire 工作区切换面板。
class VenireWorkspaceSwitcherPanel extends StatelessWidget {
  const VenireWorkspaceSwitcherPanel({super.key, this.onAfterSwitch});

  final VoidCallback? onAfterSwitch;

  @override
  Widget build(BuildContext context) {
    final bridge = VenireWorkspaceScope.maybeOf(context);
    final scheme = Theme.of(context).colorScheme;
    if (bridge == null) {
      return const Center(child: Text('当前为独立 Rossi 模式'));
    }

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(
          '工作区切换',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          '在子模块之间切换时保持各自路由与页面状态，也可以使用 macOS 顶部菜单「工作区」快捷切换。',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 12),
        for (final target in bridge.targets)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: M3ECard(
              variant: M3ECardVariant.filled,
              padding: EdgeInsets.zero,
              color: target.active
                  ? scheme.primaryContainer
                  : scheme.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(18),
              child: ListTile(
                leading: VenireAutoGlyphIcon.fromIconData(target.id == 'rossi'
                      ? Icons.menu_book_rounded
                      : Icons.grid_view_rounded, color: target.active
                      ? scheme.onPrimaryContainer
                      : scheme.primary),
                title: Text(
                  target.title,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: target.active
                        ? scheme.onPrimaryContainer
                        : scheme.onSurface,
                  ),
                ),
                subtitle: Text(
                  target.subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: target.active
                        ? scheme.onPrimaryContainer.withValues(alpha: 0.85)
                        : scheme.onSurfaceVariant,
                  ),
                ),
                trailing: target.active
                    ? Chip(
                        label: const Text('当前工作区'),
                        visualDensity: VisualDensity.compact,
                      )
                    : FilledButton.tonal(
                        onPressed: () {
                          onAfterSwitch?.call();
                          bridge.onSwitchModule(target.id);
                        },
                        child: const Text('切换'),
                      ),
                onTap: target.active
                    ? null
                    : () {
                        onAfterSwitch?.call();
                        bridge.onSwitchModule(target.id);
                      },
              ),
            ),
          ),
        const SizedBox(height: 16),
        Text(
          'Venire 外观与色板',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 10),
        Material(
          color: scheme.surfaceContainerHigh,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          clipBehavior: Clip.antiAlias,
          child: VenireSwitchListTile(
            value: bridge.isDarkMode,
            onChanged: (_) => bridge.onToggleThemeMode(),
            title: const Text('深色外观'),
            subtitle: Text(bridge.isDarkMode ? '当前：深色模式' : '当前：浅色模式'),
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final preset in bridge.presets)
              ChoiceChip(
                label: Text(preset.label),
                selected: preset.active,
                onSelected: (_) => bridge.onSelectPreset(preset.id),
              ),
          ],
        ),
        const SizedBox(height: 16),
        const AppIconSettingSection(),
      ],
    );
  }
}

/// 移动端/单栏模式推入的工作区切换路由页（无需改写 AutoRoute 路由生成表）。
class VenireWorkspaceSwitchRoutePage extends StatelessWidget {
  const VenireWorkspaceSwitchRoutePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Venire 工作区')),
      body: VenireWorkspaceSwitcherPanel(
        onAfterSwitch: () => Navigator.of(context).maybePop(),
      ),
    );
  }
}
