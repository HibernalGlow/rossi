import 'package:auto_route/auto_route.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/workspace/model/workspace_board_layout.dart';
import 'package:zephyr/workspace/registry/workspace_card_registry.dart';

/// 移动端**单卡全屏宿主**：「同面板、两种宿主」里的第二种宿主。
///
/// 桌面上这张卡住在泳道面板 / 四边栏里；手机上它整页摊开 —— 内容一个字不重写，
/// 还是 [WorkspaceCardRegistry] 里那条 `builder`，只是 chrome 换成
/// `standalone: true`（不画折叠外壳与固定高度，卡自己就是整页主体，
/// 与桌面独占面板的直铺口径一致，见 `PanelCardList` 的 standalone 分支）。
///
/// 约束分流：自带完整滚动视口 / `Expanded` 列表的卡片（文件管理 / 历史 / 收藏 /
/// 下载 / 图源 / 页面导航）直接给有界全屏高度，避免外层 `ListView` 引发无界高度冲突；
/// 其余内容卡片（如洞察单卡、控制单卡）再包一层 `ListView`。
@RoutePage()
class WorkspaceMobileCardPage extends StatefulWidget {
  const WorkspaceMobileCardPage({super.key, required this.cardId});

  /// 要整页承载的卡片 id（`WorkspaceCardRegistry` 的常量之一）。
  final String cardId;

  @override
  State<WorkspaceMobileCardPage> createState() =>
      _WorkspaceMobileCardPageState();
}

class _WorkspaceMobileCardPageState extends State<WorkspaceMobileCardPage> {
  static const Set<String> _fullViewportStandaloneCards = {
    WorkspaceCardRegistry.localFolder,
    WorkspaceCardRegistry.history,
    WorkspaceCardRegistry.favorite,
    WorkspaceCardRegistry.download,
    WorkspaceCardRegistry.plugins,
    WorkspaceCardRegistry.pageList,
  };

  bool _expanded = true;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final def = WorkspaceCardRegistry.I.find(widget.cardId);
    final body = def == null
        ? Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              t.workspace.mobileCardMissing,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          )
        : Builder(
            builder: (context) {
              final supported = def.supportedHere?.call() ?? true;
              if (!supported) {
                return Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    def.unsupportedHint ?? t.workspace.mobileCardUnsupported,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                );
              }
              final layout = WorkspaceCardRegistry.I.effectiveLayout(
                def,
                const WorkspaceBoardLayout(),
              );
              final cardWidget = def.builder(
                context,
                WorkspaceCardChrome(
                  expanded: _expanded,
                  onToggle: () => setState(() => _expanded = !_expanded),
                  index: 0,
                  count: 1,
                  standalone: true,
                  widthSpan: layout.widthSpan ?? def.defaultWidthSpan,
                  heightSpan: layout.heightSpan ?? def.defaultHeightSpan,
                ),
              );

              if (_fullViewportStandaloneCards.contains(def.id)) {
                return SizedBox.expand(child: cardWidget);
              }

              return ListView(
                padding: const EdgeInsets.fromLTRB(8, 8, 8, 24),
                children: [cardWidget],
              );
            },
          );

    // 下载面板在 standalone 模式下直接复用自带 AppBar 的 DownloadTaskPage，
    // 避免双层 AppBar 叠加。
    final usesOwnScaffold = widget.cardId == WorkspaceCardRegistry.download;
    if (usesOwnScaffold && def != null) {
      return body;
    }

    return Scaffold(
      appBar: AppBar(title: Text(def?.title ?? t.workspace.workspaceHome)),
      body: body,
    );
  }
}
