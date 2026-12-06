import 'package:material_ui/material_ui.dart';
import 'package:zephyr/service/venire_workspace_scope.dart';

/// 泳道内渲染来自 Venire 上层宿主（例如 `module_ptilo`）注册的外部面板。
///
/// 当独立运行 `rossi_standalone` 或未注入对应面板构建器时，退化为清晰的占位提示，
/// 保证 `rossi_standalone` 不反向依赖任何平级业务模块。
class EmbeddedExternalPanel extends StatelessWidget {
  const EmbeddedExternalPanel({
    super.key,
    required this.panelId,
    this.fallbackLabel,
  });

  final String panelId;
  final String? fallbackLabel;

  @override
  Widget build(BuildContext context) {
    final bridge = VenireWorkspaceScope.maybeOf(context);
    final builder = bridge?.resolveExternalPanel;
    final built = builder?.call(context, panelId);
    if (built != null) {
      // 泳道头部与边距由 Rossi 泳道容器接管，裁去顶/底系统安全区避免嵌套留白。
      return MediaQuery.removePadding(
        context: context,
        removeTop: true,
        removeBottom: true,
        child: built,
      );
    }

    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          fallbackLabel ?? '外部面板「$panelId」当前未挂载',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}
