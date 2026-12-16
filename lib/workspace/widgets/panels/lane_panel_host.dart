import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:venire_design_system/venire_design_system.dart'
    show ConnectedButtonSize, VenireCustomizableActionGroup, VenireMoreMenuButton, VenireMoreMenuItem, VenireRetainedPanelSwitcher, VenireTopWorkspaceActionSpec, VenireTopWorkspaceItemPlacement, showVenireTopWorkspaceCustomizer;
import 'package:zephyr/workspace/cubit/workspace_cubit.dart';
import 'package:zephyr/workspace/model/workspace_board_layout.dart';
import 'package:zephyr/workspace/registry/workspace_card_registry.dart';
import 'package:zephyr/workspace/registry/workspace_panel_registry.dart';
import 'package:zephyr/workspace/router/workspace_lane_dispatch.dart';
import 'package:zephyr/workspace/widgets/chrome/workspace_swimlane_kanban_dialog.dart';
import 'package:zephyr/workspace/widgets/containers/embedded_upstream_page.dart';
import 'package:zephyr/workspace/widgets/panels/panel_card_list.dart';
import 'package:zephyr/icons/icons.dart';
import 'package:zephyr/config/global/global_setting.dart'
    show eInkInstantRoutes;
import 'package:zephyr/widgets/motion/expressive_motion.dart';
import 'package:zephyr/workspace/widgets/cards/expressive_widgets.dart';
import 'package:zephyr/i18n/strings.g.dart';

/// **一条面板泳道的内容宿主**：只画「当前面板是什么」。
///
/// 切换面板的**工具栏不在这里** —— 它停在泳道**顶栏**
/// （见 `PanelTabStrip`，由 `SwimlaneColumn` / 抽屉栏头挂上去），
/// 于是这条泳道的内容区从顶到底都是面板本身，不再被一条竖轨占掉 48px。
///
/// 面板的保活纪律来自 neoview 的 `mountedPanels`：
/// **访问过才构建、构建过就留着** —— 切走再切回来不重跑上游页面的加载，
/// 也不丢滚动位置；但绝不一次性把所有面板都建出来（那会在首帧上冻住）。
///
/// 「整页面板」再包一层 `EmbeddedUpstreamPage`：给它一条局部导航栈，
/// 于是从这块卡片里点开的东西开在卡片里，而不是盖住整个工作台。
class LanePanelHost extends StatefulWidget {
  const LanePanelHost({super.key, required this.side});

  final WorkspacePanelSide side;

  @override
  State<LanePanelHost> createState() => _LanePanelHostState();
}

class _LanePanelHostState extends State<LanePanelHost> {
  /// 已经访问过的面板 id（只有访问过的才真正被构建）。
  final Set<String> _visited = <String>{};

  /// 每个面板独立保存编辑态。用 ValueNotifier 让已经挂在局部 Navigator
  /// 里的卡片内容也能立刻收到标题栏的状态变化。
  final Map<String, ValueNotifier<bool>> _editingPanels =
      <String, ValueNotifier<bool>>{};

  ValueNotifier<bool> _editingNotifierFor(String panelId) {
    return _editingPanels.putIfAbsent(
      panelId,
      () => ValueNotifier<bool>(false),
    );
  }

  @override
  void dispose() {
    for (final notifier in _editingPanels.values) {
      notifier.dispose();
    }
    _editingPanels.clear();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<WorkspaceCubit>();
    // **两项 select，不是整份 state 的 watch**：这条宿主住在泳道内容槽位里，
    // 而「谁被激活」对它没有意义 —— 原来那句 `context.watch` 会让每一次 emit
    // 都把 `IndexedStack` 里**每个访问过的面板**重 build 一遍，而每个整页面板
    // 都包着一条 `Navigator`（`EmbeddedUpstreamPage`），于是上游
    // `BookshelfPage` / `DiscoverPage` 也跟着整页重 build。
    // 读的两项就是这里真正用到的两项：面板集合的记账，与本泳道当前是哪个面板。
    final board = context.select<WorkspaceCubit, WorkspaceBoardLayout>(
      (c) => c.state.board,
    );
    final requested = context.select<WorkspaceCubit, String?>(
      (c) => c.state.activePanel[widget.side.laneId],
    );
    final registry = WorkspacePanelRegistry.I;

    final panels = registry.panelsForSide(widget.side, board);
    if (panels.isEmpty) {
      return _buildNoPanel(context);
    }

    var active = panels.indexWhere((p) => p.id == requested);
    if (active < 0) active = 0;
    final activePanel = panels[active];

    // 访问过就留着：切换只做视觉过渡，不摘掉面板的导航和业务状态。
    _visited.add(activePanel.id);

    return VenireRetainedPanelSwitcher(
      selectedId: activePanel.id,
      children: {
        for (final panel in panels)
          if (_visited.contains(panel.id))
            panel.id: _buildPanelContent(
              context,
              panel,
              board,
              cubit,
              // 只有**本泳道当前显示的那一个**面板才是推入的候选落点。
              isVisible: panel.id == activePanel.id,
            ),
      },
    );
  }

  Widget _buildPanelContent(
    BuildContext context,
    WorkspacePanelDefinition panel,
    WorkspaceBoardLayout board,
    WorkspaceCubit cubit, {
    required bool isVisible,
  }) {
    final page = panel.page;
    final editing = _editingNotifierFor(panel.id);
    if (!panel.acceptsCards && page != null) {
      // 整页复用：面板不多画标题，上游页面自带 chrome。
      // 外面这层负责「从这里点开的东西开在这里」（局部导航栈）。
      return EmbeddedUpstreamPage(
        host: WorkspaceLaneHost(widget.side.laneId, panel.id),
        instanceKey: panel.id,
        isVisible: isVisible,
        builder: page,
      );
    }

    // 两块内容**都**要装局部导航栈：整页面板里的「设置」、卡片里的「历史 → 漫画详情」
    // 都属于「点开会铺满整个应用」的入口，只包一边等于漏一半。
    return KeyedSubtree(
      key: ValueKey<String>('panel-cards:${panel.id}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 非独占面板才画标题行（独占面板的内容自带 chrome）。
          // 标题行留在导航栈**外面**：它是这块面板自己的 chrome，
          // 不该被推进来的页面盖住（用户还得靠它换面板 / 恢复卡片）。
          if (!panel.exclusive)
            PanelHeaderBar(
              panelId: panel.id,
              board: board,
              isEditing: editing.value,
              onToggleEditing: () {
                setState(() {
                  editing.value = !editing.value;
                });
              },
            ),
          Expanded(
            child: EmbeddedUpstreamPage(
              host: WorkspaceLaneHost(widget.side.laneId, panel.id),
              instanceKey: '${panel.id}:cards',
              isVisible: isVisible,
              builder: (context) => ValueListenableBuilder<bool>(
                valueListenable: editing,
                builder: (context, isEditing, _) {
                  // 局部 Navigator 的首页不会因为宿主 rebuild 自动重建；
                  // 在卡片子树里订阅布局，拖拽结束后的尺寸和排序才能即时更新。
                  final currentBoard = context
                      .select<WorkspaceCubit, WorkspaceBoardLayout>(
                        (c) => c.state.board,
                      );
                  return PanelCardList(
                    panelId: panel.id,
                    board: currentBoard,
                    isEditing: isEditing,
                    onToggleEditing: () {
                      setState(() {
                        editing.value = !editing.value;
                      });
                    },
                    onSetExpanded: (cardId, expanded) =>
                        cubit.setCardExpanded(cardId, expanded),
                    onMoveCard: (cardId, direction) =>
                        cubit.moveCardInPanel(panel.id, cardId, direction),
                    onHideCard: (cardId) => cubit.setCardVisible(cardId, false),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNoPanel(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Text(
          t.settings.allLanePanelsHidden,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}

/// 面板标题行（非独占面板用）：标题 + 被收起卡片的恢复入口。
///
/// 注意：这是**面板**的标题行，不是泳道的顶栏 —— 泳道顶栏在 `SwimlaneColumn`。
class PanelHeaderBar extends StatelessWidget {
  const PanelHeaderBar({
    super.key,
    required this.panelId,
    required this.board,
    required this.isEditing,
    required this.onToggleEditing,
  });

  final String panelId;
  final WorkspaceBoardLayout board;
  final bool isEditing;
  final VoidCallback onToggleEditing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final cubit = context.read<WorkspaceCubit>();
    final panel = WorkspacePanelRegistry.I.find(panelId);
    final hidden = WorkspaceCardRegistry.I.hiddenCardsForPanel(panelId, board);
    if (panel == null) return const SizedBox.shrink();

    final store = RossiTopWorkspaceConfigStore.forSurface('panel_header');

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final showHiddenCount = width >= 420;

        Widget buildHiddenPill(bool previewOnly) => VenireMoreMenuButton(
          tooltip: t.workspace.restoreCollapsedCards,
          itemsBuilder: (_) => [
            for (final card in hidden)
              VenireMoreMenuItem(
                leading: GlyphIcon(card.icon, size: 18, color: scheme.primary),
                label: card.title,
                onPressed: previewOnly
                    ? () {}
                    : () => cubit.setCardVisible(card.id, true),
              ),
          ],
          child: Container(
            width: showHiddenCount ? 52 : 40,
            height: 32,
            padding: EdgeInsets.symmetric(horizontal: showHiddenCount ? 8 : 0),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Stack(
              alignment: Alignment.center,
              clipBehavior: Clip.none,
              children: [
                GlyphIcon(
                  AppGlyphs.eyeOff,
                  size: 17,
                  color: scheme.onSurfaceVariant,
                ),
                Positioned(
                  right: showHiddenCount ? -2 : -5,
                  top: -4,
                  child: Container(
                    constraints: const BoxConstraints(minWidth: 16),
                    height: 16,
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: scheme.secondaryContainer,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '${hidden.length}',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onSecondaryContainer,
                        fontWeight: FontWeight.w700,
                        height: 1,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );

        final actionSpecs = <VenireTopWorkspaceActionSpec>[
          if (hidden.isNotEmpty)
            VenireTopWorkspaceActionSpec(
              id: 'restore-hidden',
              label: t.workspace.restoreCollapsedCards,
              tooltip: t.workspace.restoreCollapsedCards,
              icon: const GlyphIcon(AppGlyphs.eyeOff, size: 16),
              contentBuilder: (context, previewOnly) =>
                  buildHiddenPill(previewOnly),
              overflowItemBuilder: (context, previewOnly) => VenireMoreMenuItem(
                label: '${t.workspace.restoreCollapsedCards} (${hidden.length})',
                leading: const GlyphIcon(AppGlyphs.eyeOff, size: 16),
                subItems: [
                  for (final card in hidden)
                    VenireMoreMenuItem(
                      leading: GlyphIcon(
                        card.icon,
                        size: 16,
                        color: scheme.primary,
                      ),
                      label: card.title,
                      onPressed: previewOnly
                          ? () {}
                          : () => cubit.setCardVisible(card.id, true),
                    ),
                ],
              ),
            ),
          VenireTopWorkspaceActionSpec(
            id: 'edit-layout',
            label: isEditing
                ? t.workspace.finishLayout
                : t.workspace.customLayout,
            tooltip: isEditing
                ? t.workspace.finishLayout
                : t.workspace.customLayout,
            icon: GlyphIcon(
              isEditing ? AppGlyphs.checkCircle : AppGlyphs.gridPlus,
              size: 16,
            ),
            selected: isEditing,
            onPressed: onToggleEditing,
          ),
          VenireTopWorkspaceActionSpec(
            id: 'swimlane-kanban',
            label: t.settings.swimlanePanelKanban,
            tooltip: t.settings.swimlanePanelKanban,
            icon: const GlyphIcon(AppGlyphs.dashboard, size: 16),
            defaultPlacement: VenireTopWorkspaceItemPlacement.overflow,
            onPressed: () => showWorkspaceSwimlaneKanbanDialog(context, cubit),
          ),
        ];

        Future<void> openCustomizer() async {
          final result = await showVenireTopWorkspaceCustomizer<void>(
            context,
            title: panel.title,
            initialConfig: store.config,
            actionSpecs: actionSpecs,
            supportsInlineSearch: false,
          );
          if (result != null) {
            await store.update(result);
          }
        }

        final chromeDuration = eInkInstantRoutes
            ? Duration.zero
            : ExpressiveMotion.duration(
                context,
                ExpressiveMotion.spatialDuration,
              );

        return GestureDetector(
          behavior: HitTestBehavior.translucent,
          onLongPress: openCustomizer,
          onSecondaryTap: openCustomizer,
          child: AnimatedContainer(
            duration: chromeDuration,
            curve: ExpressiveMotion.spatialCurve,
            height: 44,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: isEditing
                  ? scheme.primaryContainer.withValues(alpha: 0.28)
                  : scheme.surfaceContainer,
              border: Border(
                bottom: BorderSide(
                  color: isEditing
                      ? scheme.primary.withValues(alpha: 0.42)
                      : scheme.outlineVariant.withValues(alpha: 0.28),
                ),
              ),
            ),
            child: Row(
              children: [
                // 面板图标座与卡片图标座同一套语言（cookie 形），
                // 编辑态换边数与配色，形状之间用淡入淡出而不是硬切。
                AnimatedSwitcher(
                  duration: chromeDuration,
                  switchInCurve: Curves.easeOutBack,
                  switchOutCurve: Curves.easeIn,
                  child: ExpressiveIconBadge(
                    key: ValueKey<bool>(isEditing),
                    icon: panel.icon,
                    size: 32,
                    glyphSize: 18,
                    color: isEditing ? scheme.primary : scheme.primaryContainer,
                    foreground: isEditing
                        ? scheme.onPrimary
                        : scheme.onPrimaryContainer,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    panel.title,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.05,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                ListenableBuilder(
                  listenable: store,
                  builder: (context, _) {
                    final surfaceConfig = store.config;
                    return VenireCustomizableActionGroup(
                      specs: actionSpecs,
                      rules: surfaceConfig.actions,
                      displayMode: surfaceConfig.actionDisplayMode,
                      onOpenCustomize: openCustomizer,
                      customizeActionLabel: '自定义面板顶栏',
                      overflowTooltip: t.common.more,
                      size: ConnectedButtonSize.xs,
                      height: 32,
                      spacing: 2,
                      autoOverflow: false,
                    );
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
