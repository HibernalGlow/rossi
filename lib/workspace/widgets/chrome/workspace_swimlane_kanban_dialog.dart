import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:venire_design_system/venire_design_system.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/page/setting/global/widgets/swimlane_panel_kanban_card.dart';
import 'package:zephyr/workspace/cubit/workspace_cubit.dart';
import 'package:zephyr/workspace/cubit/workspace_state.dart';

/// Rossi 顶部工作区自定义配置持久化存储（与 Ptilo 共用 [VenireTopWorkspaceConfig] 协议）。
///
/// 支持全局顶部 chrome（[instance]）以及任意泳道/面板顶栏（[forSurface]）独立持久化。
class RossiTopWorkspaceConfigStore extends ChangeNotifier {
  RossiTopWorkspaceConfigStore._({
    required String prefsKey,
    required VenireTopWorkspaceConfig initialConfig,
  }) : _prefsKey = prefsKey,
       _config = initialConfig;

  static final RossiTopWorkspaceConfigStore instance =
      RossiTopWorkspaceConfigStore._(
        prefsKey: 'rossi.workspace.top_chrome.config.v1',
        initialConfig: const VenireTopWorkspaceConfig(
          showInlineSearch: false,
          mergeHeaderRows: true,
          tabDisplayMode: VenireTopWorkspaceTabMode.selectedOnly,
          actionDisplayMode: ConnectedButtonDisplayMode.iconOnly,
        ),
      );

  static final Map<String, RossiTopWorkspaceConfigStore> _surfaces =
      <String, RossiTopWorkspaceConfigStore>{};

  static RossiTopWorkspaceConfigStore forSurface(
    String surfaceId, {
    VenireTopWorkspaceConfig? fallback,
  }) {
    final store = _surfaces.putIfAbsent(
      surfaceId,
      () => RossiTopWorkspaceConfigStore._(
        prefsKey: 'rossi.workspace.surface.$surfaceId.config.v1',
        initialConfig:
            fallback ??
            const VenireTopWorkspaceConfig(
              showInlineSearch: false,
              mergeHeaderRows: true,
              tabDisplayMode: VenireTopWorkspaceTabMode.expanded,
              actionDisplayMode: ConnectedButtonDisplayMode.iconOnly,
            ),
      ),
    );
    store.ensureLoaded();
    return store;
  }

  final String _prefsKey;
  VenireTopWorkspaceConfig _config;
  bool _loaded = false;

  VenireTopWorkspaceConfig get config => _config;

  Future<void> ensureLoaded() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsKey);
      if (raw != null && raw.trim().isNotEmpty) {
        _config = VenireTopWorkspaceConfig.tryParseJsonString(raw);
        notifyListeners();
      }
    } catch (_) {
      // 持久化读取失败时保留默认配置。
    }
  }

  Future<void> update(VenireTopWorkspaceConfig next) async {
    if (_config == next) return;
    _config = next;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefsKey, next.toJsonString());
    } catch (_) {
      // 忽略测试环境无 SharedPreferences 实现时的写入异常。
    }
  }
}

/// 从工作台顶栏或泳道菜单直接打开「泳道与面板看板」自定义弹窗（免去进入全局设置深层查找）。
Future<void> showWorkspaceSwimlaneKanbanDialog(
  BuildContext context,
  WorkspaceCubit cubit,
) {
  return showDialog<void>(
    context: context,
    builder: (dialogContext) {
      final theme = Theme.of(dialogContext);
      final scheme = theme.colorScheme;
      final size = MediaQuery.sizeOf(dialogContext);
      final dialogWidth = (size.width * 0.88).clamp(360.0, 960.0);
      final dialogMaxHeight = (size.height * 0.86).clamp(420.0, 820.0);

      return BlocProvider<WorkspaceCubit>.value(
        value: cubit,
        child: Dialog(
          backgroundColor: scheme.surfaceContainerLow,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(28),
          ),
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 20,
            vertical: 24,
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: dialogWidth,
              maxHeight: dialogMaxHeight,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 12, 10),
                  child: Row(
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: scheme.primaryContainer,
                          borderRadius: BorderRadius.circular(11),
                        ),
                        alignment: Alignment.center,
                        child: GlyphIcon(
                          AppGlyphs.dashboard,
                          size: 18,
                          color: scheme.onPrimaryContainer,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              t.settings.swimlanePanelKanban,
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              '拖拽调整泳道次序、跨泳道移动面板并即时生效',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: '关闭',
                        onPressed: () => Navigator.of(dialogContext).pop(),
                        icon: const GlyphIcon(AppGlyphs.close, size: 18),
                      ),
                    ],
                  ),
                ),
                const CalmDivider(),
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: BlocBuilder<WorkspaceCubit, WorkspaceState>(
                      builder: (context, _) {
                        return WorkspaceSwimlanePanelKanbanCard(
                          snapshot: cubit.snapshot,
                          onChanged: cubit.restore,
                          showHeader: false,
                        );
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}
