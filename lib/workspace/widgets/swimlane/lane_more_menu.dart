import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:venire_design_system/venire_design_system.dart'
    show CalmDivider, VenireMoreMenuItem;
import 'package:zephyr/icons/icons.dart';
import 'package:zephyr/widgets/common_popup.dart';
import 'package:zephyr/widgets/context_menu/context_menu_entry_view.dart';
import 'package:zephyr/workspace/cubit/workspace_cubit.dart';
import 'package:zephyr/workspace/model/lane_menu_definition.dart';
import 'package:zephyr/workspace/model/workspace_board_layout.dart';
import 'package:zephyr/workspace/model/workspace_layout_config.dart';
import 'package:zephyr/workspace/model/workspace_panel_bar.dart';
import 'package:zephyr/workspace/router/workspace_navigation_bridge.dart';
import 'package:zephyr/workspace/widgets/chrome/workspace_swimlane_kanban_dialog.dart';
import 'package:zephyr/workspace/widgets/swimlane/swimlane_edge_reveal_effect_sheet.dart';
import 'package:zephyr/i18n/strings.g.dart';

/// 「常规宽度」输入框的判据锚点。
///
/// 判据按 key 找它，而不是 `find.byType(TextField)`：`TextField` 这个名字
/// `material_ui` 与 `flutter/material` 各有一份，测试里 import 的是哪一份
/// 决定它找不找得到。
const Key laneWidthFieldKey = ValueKey<String>('lane-width-field');

/// 一条泳道「更多」菜单的**内容与分派**：这条泳道动作的完整清单。
///
/// 项集对齐 neoview 的 `ReaderLaneMoreMenu`
/// （`src/nodes/neoview/features/workspace/ReaderSwimlaneWorkspace.tsx`）：
/// 独占 → 常规宽度 / 恢复默认宽度 → 操作栏（面板栏）→ 折叠 → **工作台那一节**。
/// **唯独少了参考里的「窗口控件」那一节**（归属泳道 / 用顶部标题栏 / 收起按钮）——
/// 用户明确要求先不做。
///
/// 最后那一节（顶栏开关 + 退出工作台）不是从参考搬来的，是**可达性**逼出来的：
/// 工作台顶栏默认不画（`WorkspaceInteractionSettings.showTopChrome`），
/// 于是「退出工作台」在鼠标侧只剩这里一个入口。
///
/// 它是一个值对象而不是 widget，因为这份菜单有**两个入口**：栏头那颗
/// [`LaneMoreMenu`] 按钮（左键），以及右键栏头的任意一处。后者要的正是
/// 「按钮被挤掉 / 看不见时也能改回来」那条退路，所以两条路必须是同一份项集
/// 与同一套分派，不能各写一遍。
///
/// 弹出动画是 FlClash 那份（`common_popup.dart` 的 `CommonPopupRoute`）：
/// 一块托盘从锚点沿弧线飞出、长成卡片，内容在里面由糊变清 —— 与文件管理器
/// 那排「更多」菜单同一套，不再是 Fluent 的原地淡入缩放。
///
/// ## 为什么面板栏那一节要搬进这里
///
/// 参考把它放在**面板栏自己的**右键菜单上（`ReaderPanelBar`）。本项目默认形态是
/// 「面板栏挂进栏头」，而挂进栏头时**刻意不画拖动把手**
/// （`PanelTabStrip(showHandle: false)`）—— 没有把手就没有右键目标，于是
/// 「把页签条挪到别的边 / 转成悬浮」在默认布局下**根本不可达**：那套记账
/// （`panelBarMode / panelBarDock / panelBarConstrained`）读得到、存得下，
/// 就是改不动。搬进泳道菜单是补上这条通路。
///
/// ## 为什么独占项读的是记账，不是生效值
///
/// 标签必须与 `toggleSoloLane` 实际要做的那件事一致 —— 那个方法比的是
/// `state.layout.soloLaneId`。生效值（`effectiveSoloLaneId`）在两种情况下与它不同：
/// 一条**面板**泳道被独占而此刻激活的是别处（面板那档仍保留「同时被激活」的前提），
/// 以及阅读器全屏（生效值被强行算成 Reader）。用生效值做标签，这两种档位下都会
/// 显示「独占该栏」而按下去是**关掉**它。
///
/// （Reader 的独占**不**再随激活态失效 —— 见 `WorkspaceState.activeLaneId` 那条修订。）
class LaneMenu {
  const LaneMenu({
    required this.laneId,
    required this.viewportWidth,
    required this.onToggleCollapse,
    required this.onToggleSolo,
    this.onResetWidth,
    this.panelSide,
    this.showsAsRail = false,
    this.paged = false,
  });

  final String laneId;

  /// 视口宽：阅读器泳道记的是**视口比例**，宽度输入框要把像素换算回比例，
  /// 只有宿主拿得到这个数（`SwimlaneWorkspace` 的条带 LayoutBuilder）。
  final double viewportWidth;

  /// 折叠 / 独占走宿主传下来的回调，而不是自己调 cubit：这两个动作在
  /// `SwimlaneWorkspace` 那一层还捎带着「激活这条泳道」的记账，
  /// 在这里另开一条路会让同一个按钮有两种结果。
  final VoidCallback onToggleCollapse;
  final VoidCallback onToggleSolo;
  final VoidCallback? onResetWidth;

  /// 有面板的泳道才有面板栏那一节（阅读器泳道没有）。
  final WorkspacePanelSide? panelSide;

  /// 这条泳道此刻**是不是按紧凑轨画的**。
  ///
  /// 「折叠 / 展开」那一项的标签读的是**用户看见的形态**，不是 `collapsed` 这条
  /// 记账：Reader 独占时的切换栏会把其余泳道挤成 44px 的轨，可它们并没有被谁折叠，
  /// 而且宿主在那一档把 `onToggleCollapse` 换成了「激活这条泳道」
  /// （见 `SwimlaneWorkspace._buildLane`）。对着一条轨写「折叠为紧凑条」、
  /// 按下去却是展开，标签就成了假话 —— 只有画它的那一层知道此刻是哪一种。
  final bool showsAsRail;
  final bool paged;

  /// 在**全局坐标** [position] 处弹出这份菜单（右键栏头那条路）。
  ///
  /// 走 `showCommonPopupMenu` 的 `belowPoint` 摆位：锚点是右键那一点，
  /// 托盘从这一点长出来，放不下会自己朝上翻。项的回调在 [_legacyItems] 里
  /// 已经闭包了这里的 `context`（页面的 context，`BlocProvider` 够得着），
  /// 所以路由里不再需要拿任何东西。
  Future<void> show(BuildContext context, Offset position) async {
    final resolved = build(context);
    await showCommonPopupMenu(
      context: context,
      position: position,
      items: resolved.items,
      header: resolved.header,
      minWidth: resolved.minWidth,
    );
  }

  /// 按统一模型解析出这次要显示的项。
  ///
  /// 项的内容仍由 [_legacyItems] 手写（宽度输入框与两段子菜单不适合映射成
  /// 纯数据），这里只把「有哪些项」按 id 对上去，再交给解析器决定次序 /
  /// 显隐 / pin / 折叠。`_legacyItems` 去掉分隔线后的顺序必须与定义里的
  /// entry 顺序一致（含 `available` 过滤），否则会错位。
  ContextMenuBuildResult build(BuildContext context) {
    final definition = buildLaneMenuDefinition(
      hasPanelSide: panelSide != null,
      paged: paged,
    );
    final legacy = _legacyItems(context);
    if (legacy.isEmpty) {
      return const ContextMenuBuildResult(items: <CommonPopupMenuItem>[]);
    }

    final ids = <String>[
      for (final entry in definition.entries)
        if (entry.available) entry.id,
    ];
    final byId = <String, CommonPopupMenuItem>{};
    var index = 0;
    for (final item in legacy) {
      if (item.isDivider) continue;
      if (index >= ids.length) break;
      byId[ids[index++]] = item;
    }

    return buildContextMenuItemsWith(
      context: context,
      definition: definition,
      itemOf: (entry) => byId[entry.id] ?? const CommonPopupMenuItem(label: ''),
    );
  }

  /// 这一份菜单的项集。**在页面的 context 里构造**（两个入口都是）：
  /// 每一项的回调闭包这里的 `context`，弹出之后项住在根路由里，
  /// 那边反而找不到 `BlocProvider<WorkspaceCubit>`。
  List<CommonPopupMenuItem> _legacyItems(BuildContext context) {
    final cubit = context.read<WorkspaceCubit>();
    final state = cubit.state;
    final lane = state.layout.lanes[laneId];
    if (lane == null) return const <CommonPopupMenuItem>[];

    final solo = state.layout.soloLaneId == laneId;
    final bar = lane.panelBar;
    final collapsed = lane.collapsed || showsAsRail;
    final chrome = state.interaction.showTopChrome;
    final widthBadge = state.interaction.showLaneWidthBadge;

    CommonPopupMenuItem item({
      required String value,
      Glyph? glyph,
      required String label,
      bool enabled = true,
      bool checked = false,
      String? hint,
    }) {
      return CommonPopupMenuItem(
        label: label,
        glyph: glyph,
        checked: checked,
        onPressed: enabled ? () => apply(context, value) : null,
        // 带次要说明的项用两行正文；说明是补充信息，不该把它塞进
        // 单行 `label` 里截断。
        content: hint == null
            ? null
            : CommonPopupMenuTitle(label: label, hint: hint),
      );
    }

    return [
      item(
        value: 'panelEditMode',
        glyph: AppGlyphs.sort,
        label: state.interaction.panelTabSortMode
            ? t.workspace.finishEditing
            : t.workspace.editLayout,
        checked: state.interaction.panelTabSortMode,
        hint: t.workspace.editLongPressHints,
      ),
      item(
        value: 'customizeSwimlane',
        glyph: AppGlyphs.dashboard,
        label: t.settings.swimlanePanelKanban,
        hint: '直接打开泳道与面板排序/显隐看板',
      ),
      if (!paged) ...[
        item(
          value: 'solo',
          glyph: AppGlyphs.target,
          label: solo ? t.workspace.exitSolo : t.workspace.soloThisLane,
          checked: solo,
        ),
        item(
          value: 'collapse',
          glyph: AppGlyphs.fold,
          label: collapsed ? t.workspace.expandLane : t.workspace.collapseToBar,
          checked: collapsed,
        ),
        const CommonPopupMenuItem.divider(),
        // 二级分类：宽度那一组与面板栏那一组各收成一个父行。全展开时这张菜单
        // 有 15 行（其中四行还带次要说明），高度已经越过一屏菜单的量。
        // 父行标签必须带当前值 —— 子菜单行画的是箭头而不是勾选标记
        // （`common_popup.dart` 的 `_buildRow` 里 subItems 优先），
        // 收起之后父行就是唯一的状态出口；子项也不再重复组名。
        CommonPopupMenuItem(
          label: t.workspace.laneWidthPx(
            px: lane.resolveWidth(viewportWidth).round(),
          ),
          glyph: AppGlyphs.resize,
          subItems: [
            // 宽度这一项点下去**不能**收起菜单：里面住着输入框。
            //
            // 在这一份弹出器里这是自然成立的 —— 行的 `onTap` 为 null（有 `content`
            // 的行只保留亮色，不挂点击），菜单卡片自己也不吃「点空白即关」
            // （dismiss 层在卡片**后面**），所以点输入框不会冒到任何关闭逻辑上。
            //
            // `BlocProvider.value` 仍是必须的：菜单卡片住在**根**路由里，
            // 那棵子树往上找不到页面的 `BlocProvider<WorkspaceCubit>`，
            // 而输入框内部的 `context.select` 要用它。
            CommonPopupMenuItem(
              glyph: AppGlyphs.resize,
              content: BlocProvider<WorkspaceCubit>.value(
                value: cubit,
                child: _LaneWidthField(
                  laneId: laneId,
                  viewportWidth: viewportWidth,
                ),
              ),
            ),
            item(
              value: 'reset',
              glyph: AppGlyphs.reset,
              label: t.workspace.restoreDefaultWidth,
              enabled: onResetWidth != null,
              hint: t.workspace.samePathAsHeaderDoubleClick,
            ),
          ],
        ),
      ],
      if (panelSide != null)
        CommonPopupMenuItem(
          label: bar.mode == PanelBarMode.pinned
              ? t.contextMenu.panelBarDockTo(label: _dockLabel(bar.dock))
              : t.workspace.panelBarFloating,
          glyph: bar.mode == PanelBarMode.pinned
              ? _dockGlyph(bar.dock)
              : AppGlyphs.pip,
          subItems: [
            item(
              value: 'barMode',
              glyph: AppGlyphs.pin,
              label: bar.mode == PanelBarMode.pinned
                  ? t.workspace.switchToFloating
                  : t.workspace.pinHere,
            ),
            item(
              value: 'barConstrained',
              glyph: bar.constrained ? AppGlyphs.lockOpen : AppGlyphs.lock,
              label: bar.constrained
                  ? t.workspace.allowLeaveLane
                  : t.workspace.confineToLane,
              checked: !bar.constrained,
            ),
            for (final dock in PanelBarDock.values)
              item(
                value: 'dock:${dock.name}',
                glyph: _dockGlyph(dock),
                label: t.workspace.dockToName(label: _dockLabel(dock)),
                checked: bar.mode == PanelBarMode.pinned && bar.dock == dock,
              ),
            item(
              value: 'barReset',
              glyph: AppGlyphs.undo,
              label: t.workspace.restorePanelBarPosition,
              hint: t.workspace.backToLaneHeaderDefault,
            ),
          ],
        ),
      // ── 工作台级的那一节 ────────────────────────────────────────────────
      //
      // 顶栏默认不画（`WorkspaceInteractionSettings.showTopChrome`），于是「退出」
      // 与「把顶栏叫回来」这两件事在界面上只剩这里。它们出现在**每一条**泳道的
      // 菜单里，而不是只在哪一条：独占与折叠都会让别的栏头从视口里消失，
      // 出口不该跟着一起消失。
      const CommonPopupMenuItem.divider(),
      // 栏头宽度徽标的总开关（默认关）。与「顶栏」同一节：
      // 两者都是「栏头 / 工作台那一层画什么」，不是某条泳道自己的记账 ——
      // 所以它出现在每一条泳道的菜单里，改的是同一个值。
      if (!paged) ...[
        item(
          value: 'widthBadge',
          glyph: AppGlyphs.resize,
          label: widthBadge
              ? t.workspace.hideLaneWidthBadge
              : t.contextMenu.widthBadge,
          checked: widthBadge,
          hint: t.workspace.theWidthBadgeNextToHeader,
        ),
        item(
          value: 'edgeRevealEffect',
          glyph: AppGlyphs.sparkle,
          label: t.settings.edgeRevealEffect,
          hint: t.settings.edgeRevealEffectMenuHint,
        ),
      ],
      item(
        value: 'topChrome',
        glyph: chrome ? AppGlyphs.eye : AppGlyphs.eyeOff,
        label: chrome
            ? t.workspace.hideWorkspaceTopBar
            : t.workspace.showWorkspaceTopBar,
        checked: chrome,
        hint: t.workspace.topBarIsThatRow,
      ),
      item(
        value: 'exit',
        glyph: AppGlyphs.arrowBack,
        label: t.workspace.exitWorkspace,
        hint: t.workspace.samePathAsBackKey,
      ),
    ];
  }

  void apply(BuildContext context, String value) {
    final cubit = context.read<WorkspaceCubit>();
    final lane = cubit.state.layout.lanes[laneId];
    if (lane == null) return;
    final bar = lane.panelBar;

    if (value.startsWith('dock:')) {
      final dock = PanelBarDock.values.firstWhere(
        (candidate) => candidate.name == value.substring('dock:'.length),
      );
      // 停靠与「钉住」是一件事的两半：从悬浮态点某条边就该同时钉回去 ——
      // 与拖动把手松手时 `panelBarDockCandidate` 那条路径同一个结果。
      cubit.setLanePanelBar(
        laneId,
        bar.copyWith(mode: PanelBarMode.pinned, dock: dock),
      );
      return;
    }

    switch (value) {
      case 'solo':
        onToggleSolo();
      case 'collapse':
        onToggleCollapse();
      case 'reset':
        onResetWidth?.call();
      case 'panelEditMode':
        final interaction = cubit.state.interaction;
        cubit.setInteraction(
          interaction.copyWith(panelTabSortMode: !interaction.panelTabSortMode),
        );
      case 'customizeSwimlane':
        showWorkspaceSwimlaneKanbanDialog(context, cubit);
      case 'barMode':
        cubit.setLanePanelBar(
          laneId,
          bar.copyWith(
            mode: bar.mode == PanelBarMode.pinned
                ? PanelBarMode.floating
                : PanelBarMode.pinned,
          ),
        );
      case 'barConstrained':
        cubit.setLanePanelBar(
          laneId,
          bar.copyWith(constrained: !bar.constrained),
        );
      case 'barReset':
        // 「默认」取的是**本项目**的默认（钉在顶部 = 挂进栏头），不是参考里那个
        // 悬浮默认值 —— 见 `PanelBarDock.defaultDock` 的说明。
        cubit.setLanePanelBar(laneId, const PanelBarLayout());
      case 'widthBadge':
        final badgeSettings = cubit.state.interaction;
        cubit.setInteraction(
          badgeSettings.copyWith(
            showLaneWidthBadge: !badgeSettings.showLaneWidthBadge,
          ),
        );
      case 'edgeRevealEffect':
        showSwimlaneEdgeRevealEffectSheet(context, cubit: cubit);
      case 'topChrome':
        final interaction = cubit.state.interaction;
        cubit.setInteraction(
          interaction.copyWith(showTopChrome: !interaction.showTopChrome),
        );
      case 'exit':
        // 走桥而不是在这里 `Navigator.maybePop()`：退出这一步在页面上还捎带
        // 「先退全屏」与「不是栈顶就不动」两条判断，抄一份就有两处会漂移。
        WorkspaceNavigationBridge.instance.exitWorkspace();
    }
  }

  /// 供 `SwimlaneColumn` 的单个 `VenireCustomizableActionGroup` 尾部 `···` 菜单复用的
  /// 泳道级扩展项（与右键栏头共用同一套 `apply` 分派，避免栏头出现两颗重复的 `···` 按钮）。
  List<VenireMoreMenuItem> buildVenireOverflowItems(BuildContext context) {
    final cubit = context.read<WorkspaceCubit>();
    final state = cubit.state;
    final lane = state.layout.lanes[laneId];
    if (lane == null) return const <VenireMoreMenuItem>[];

    final bar = lane.panelBar;
    final chrome = state.interaction.showTopChrome;
    final widthBadge = state.interaction.showLaneWidthBadge;

    return <VenireMoreMenuItem>[
      if (!paged)
        VenireMoreMenuItem(
          label: t.workspace.laneWidthPx(
            px: lane.resolveWidth(viewportWidth).round(),
          ),
          subtitle: t.workspace.allowedRange(
            min: lane.minWidth.round(),
            max: lane.maxWidth.round(),
          ),
          glyph: AppGlyphs.resize,
          onPressed: () => showLaneWidthDialog(context),
        ),
      if (panelSide != null)
        VenireMoreMenuItem(
          label: bar.mode == PanelBarMode.pinned
              ? t.contextMenu.panelBarDockTo(label: _dockLabel(bar.dock))
              : t.workspace.panelBarFloating,
          glyph: bar.mode == PanelBarMode.pinned
              ? _dockGlyph(bar.dock)
              : AppGlyphs.pip,
          subItems: [
            VenireMoreMenuItem(
              label: bar.mode == PanelBarMode.pinned
                  ? t.workspace.switchToFloating
                  : t.workspace.pinHere,
              glyph: AppGlyphs.pin,
              onPressed: () => apply(context, 'barMode'),
            ),
            VenireMoreMenuItem(
              label: bar.constrained
                  ? t.workspace.allowLeaveLane
                  : t.workspace.confineToLane,
              glyph: bar.constrained ? AppGlyphs.lockOpen : AppGlyphs.lock,
              checked: !bar.constrained,
              onPressed: () => apply(context, 'barConstrained'),
            ),
            for (final dock in PanelBarDock.values)
              VenireMoreMenuItem(
                label: t.workspace.dockToName(label: _dockLabel(dock)),
                glyph: _dockGlyph(dock),
                checked: bar.mode == PanelBarMode.pinned && bar.dock == dock,
                onPressed: () => apply(context, 'dock:${dock.name}'),
              ),
            VenireMoreMenuItem(
              label: t.workspace.restorePanelBarPosition,
              subtitle: t.workspace.backToLaneHeaderDefault,
              glyph: AppGlyphs.undo,
              dividerBefore: true,
              onPressed: () => apply(context, 'barReset'),
            ),
          ],
        ),
      if (!paged) ...[
        VenireMoreMenuItem(
          label: widthBadge
              ? t.workspace.hideLaneWidthBadge
              : t.contextMenu.widthBadge,
          subtitle: t.workspace.theWidthBadgeNextToHeader,
          glyph: AppGlyphs.resize,
          checked: widthBadge,
          onPressed: () => apply(context, 'widthBadge'),
        ),
        VenireMoreMenuItem(
          label: t.settings.edgeRevealEffect,
          subtitle: t.settings.edgeRevealEffectMenuHint,
          glyph: AppGlyphs.sparkle,
          onPressed: () => apply(context, 'edgeRevealEffect'),
        ),
      ],
      VenireMoreMenuItem(
        label: chrome
            ? t.workspace.hideWorkspaceTopBar
            : t.workspace.showWorkspaceTopBar,
        subtitle: t.workspace.topBarIsThatRow,
        glyph: chrome ? AppGlyphs.eye : AppGlyphs.eyeOff,
        checked: chrome,
        onPressed: () => apply(context, 'topChrome'),
      ),
      VenireMoreMenuItem(
        label: t.workspace.exitWorkspace,
        subtitle: t.workspace.samePathAsBackKey,
        glyph: AppGlyphs.arrowBack,
        onPressed: () => apply(context, 'exit'),
      ),
    ];
  }

  Future<void> showLaneWidthDialog(BuildContext context) {
    final cubit = context.read<WorkspaceCubit>();
    return showDialog<void>(
      context: context,
      builder: (dialogContext) => BlocProvider<WorkspaceCubit>.value(
        value: cubit,
        child: _LaneWidthDialog(
          laneId: laneId,
          viewportWidth: viewportWidth,
          onResetWidth: onResetWidth,
        ),
      ),
    );
  }

  /// 停靠左右 = 竖分两栏，停靠上下 = 横分两行（`rowsTwo` 是本仓给词表补的）。
  static Glyph _dockGlyph(PanelBarDock dock) => switch (dock) {
    PanelBarDock.left || PanelBarDock.right => AppGlyphs.columnsTwo,
    PanelBarDock.top || PanelBarDock.bottom => AppGlyphs.rowsTwo,
  };

  static String _dockLabel(PanelBarDock dock) => switch (dock) {
    PanelBarDock.left => t.contextMenu.dockLeft,
    PanelBarDock.right => t.contextMenu.dockRight,
    PanelBarDock.top => t.contextMenu.dockTop,
    PanelBarDock.bottom => t.contextMenu.dockBottom,
  };
}

/// 栏头那颗「更多」按钮：[LaneMenu] 的左键入口。
///
/// 走 [CommonPopupBox]：托盘从这颗按钮的位置长出来（按钮先被拍成快照、
/// 随托盘一起飞），与右键栏头那条路同一份动画、同一份项集。
/// 按钮本体刻意不用 `IconButton`：栏头那一行的预算已经很紧（见
/// `SwimlaneColumn._buildHeader` 里给页签条算宽的那段），
/// 这颗按钮只值 24px —— 与 `PanelTabStrip` 的「已收起」入口同一档。
class LaneMoreMenu extends StatelessWidget {
  const LaneMoreMenu({super.key, required this.menu});

  final LaneMenu menu;

  @override
  Widget build(BuildContext context) {
    // 项集在页面的 context 里构造好再交给弹出器：`CommonPopupMenu` 住在
    // 路由里，从它的 context 往上找不到 `BlocProvider<WorkspaceCubit>`。
    final resolved = menu.build(context);
    return CommonPopupBox(
      targetBuilder: (open) => Tooltip(
        message:
            context.watch<WorkspaceCubit>().state.interaction.panelTabSortMode
            ? t.workspace.editingLayoutFinishInMenu
            : t.workspace.laneMoreEditLayout,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: open,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
            child: GlyphIcon(
              AppGlyphs.more,
              size: 16,
              color:
                  context
                      .watch<WorkspaceCubit>()
                      .state
                      .interaction
                      .panelTabSortMode
                  ? Theme.of(context).colorScheme.primary
                  : Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ),
      popupBuilder: (_) => CommonPopupMenu(
        items: resolved.items,
        header: resolved.header,
        footer: resolved.footer,
        minWidth: resolved.minWidth,
      ),
    );
  }
}

/// 「常规宽度」输入框：改这一条泳道的宽度（参考里的 `commitWidth` 是 onBlur）。
class _LaneWidthField extends StatefulWidget {
  const _LaneWidthField({required this.laneId, required this.viewportWidth});

  final String laneId;
  final double viewportWidth;

  @override
  State<_LaneWidthField> createState() => _LaneWidthFieldState();
}

class _LaneWidthFieldState extends State<_LaneWidthField> {
  late final WorkspaceCubit _cubit;
  late final TextEditingController _controller;
  final FocusNode _focusNode = FocusNode();

  /// 打开菜单时的宽度（也是「有没有改过」的基准）。
  late int _seed;

  /// 已经落过账就不重复落：失焦与回车会连着来，销毁时还会再来一次。
  bool _committed = false;

  @override
  void initState() {
    super.initState();
    // cubit 在 initState 就抓在手里：`dispose` 里还要用它（那时
    // `context` 已经不能读了），而它比这个菜单活得久。
    _cubit = context.read<WorkspaceCubit>();
    final lane = _cubit.state.layout.lanes[widget.laneId];
    _seed = (lane?.resolveWidth(widget.viewportWidth) ?? 0).round();
    _controller = TextEditingController(text: '$_seed');
    _focusNode.addListener(() {
      if (!_focusNode.hasFocus) _commit();
    });
  }

  @override
  void dispose() {
    // 输入完直接点菜单别处 / 按 Esc：焦点不一定还在文本框上，
    // 于是「失焦即落账」这条路走不到。销毁时补一次，用户看到的
    // 就是「我打的数生效了」，而不是「菜单一关数字又弹回去」。
    _commit();
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _commit() {
    if (_committed) return;
    final px = int.tryParse(_controller.text.trim());
    if (px == null || px == _seed) return;
    _committed = true;
    final laneId = widget.laneId;
    final viewportWidth = widget.viewportWidth;
    // emit 推到**下一帧**：这两条路都可能在菜单路由被摘掉的那一帧里走到
    // （路由在自己的 build 里摘节点，失焦也发生在那前后），
    // 在那里同步改状态会撞上「build 期间 markNeedsBuild」的断言。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _cubit.setLaneWidth(laneId, px.toDouble(), viewportWidth);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final lane = context.select<WorkspaceCubit, LaneConfig?>(
      (c) => c.state.layout.lanes[widget.laneId],
    );
    final min = lane?.minWidth ?? 0;
    final max = lane?.maxWidth ?? 0;

    // 两行，与菜单里其余各项同构（第一行正文、第二行小字）。
    // 菜单卡的宽度被 `CommonPopupMenu` 的 min/max（160/280）夹着，
    // 一行塞下「标签 + 输入框 + px + 范围」就要溢出；夹取范围因此下移到
    // 第二行 —— 它本来就是补充信息。
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Text(t.workspace.regularWidth, style: theme.textTheme.bodySmall),
            const Spacer(),
            SizedBox(
              width: 56,
              child: TextField(
                key: laneWidthFieldKey,
                controller: _controller,
                focusNode: _focusNode,
                keyboardType: TextInputType.number,
                textAlign: TextAlign.right,
                style: theme.textTheme.bodySmall,
                decoration: const InputDecoration(
                  isDense: true,
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 5,
                  ),
                ),
                onChanged: (_) => setState(() => _committed = false),
                onSubmitted: (_) {
                  _commit();
                  _focusNode.unfocus();
                },
              ),
            ),
            const SizedBox(width: 4),
            Text('px', style: theme.textTheme.labelSmall),
          ],
        ),
        // 夹取范围是这条泳道自己记的 min/max（`setLaneWidth` 按它夹）。
        Text(
          t.workspace.allowedRange(min: min.round(), max: max.round()),
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

/// 合并后的「更多」菜单点击「泳道宽度」时弹出的紧凑宽度调整弹窗：
/// 支持滑块实时调节、输入精确像素值，以及一键恢复默认宽度。
class _LaneWidthDialog extends StatefulWidget {
  const _LaneWidthDialog({
    required this.laneId,
    required this.viewportWidth,
    this.onResetWidth,
  });

  final String laneId;
  final double viewportWidth;
  final VoidCallback? onResetWidth;

  @override
  State<_LaneWidthDialog> createState() => _LaneWidthDialogState();
}

class _LaneWidthDialogState extends State<_LaneWidthDialog> {
  late final WorkspaceCubit _cubit;
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _cubit = context.read<WorkspaceCubit>();
    final lane = _cubit.state.layout.lanes[widget.laneId];
    final current = (lane?.resolveWidth(widget.viewportWidth) ?? 0).round();
    _controller = TextEditingController(text: '$current');
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _applyPx(double px, {bool syncText = true}) {
    final lane = _cubit.state.layout.lanes[widget.laneId];
    if (lane == null) return;
    final clamped = px.clamp(lane.minWidth, lane.maxWidth).toDouble();
    _cubit.setLaneWidth(widget.laneId, clamped, widget.viewportWidth);
    if (syncText) {
      final rounded = '${clamped.round()}';
      if (_controller.text != rounded) {
        _controller.value = TextEditingValue(
          text: rounded,
          selection: TextSelection.collapsed(offset: rounded.length),
        );
      }
    }
  }

  void _commitText() {
    final parsed = double.tryParse(_controller.text.trim());
    if (parsed == null) return;
    _applyPx(parsed);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final lane = context.select<WorkspaceCubit, LaneConfig?>(
      (c) => c.state.layout.lanes[widget.laneId],
    );
    if (lane == null) {
      return const SizedBox.shrink();
    }

    final min = lane.minWidth;
    final max = lane.maxWidth > min ? lane.maxWidth : min + 1;
    final current = lane
        .resolveWidth(widget.viewportWidth)
        .clamp(min, max)
        .toDouble();

    return Dialog(
      backgroundColor: scheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 380),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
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
                      AppGlyphs.resize,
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
                          '${lane.title} · ${t.workspace.regularWidth}',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          t.workspace.allowedRange(
                            min: min.round(),
                            max: max.round(),
                          ),
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: '关闭',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const GlyphIcon(AppGlyphs.close, size: 18),
                  ),
                ],
              ),
            ),
            const CalmDivider(),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Text(
                        t.workspace.regularWidth,
                        style: theme.textTheme.bodyMedium,
                      ),
                      const Spacer(),
                      SizedBox(
                        width: 84,
                        child: TextField(
                          key: laneWidthFieldKey,
                          controller: _controller,
                          keyboardType: TextInputType.number,
                          textAlign: TextAlign.right,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                          decoration: const InputDecoration(
                            isDense: true,
                            contentPadding: EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 8,
                            ),
                          ),
                          onSubmitted: (_) => _commitText(),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'px',
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Slider(
                    value: current,
                    min: min,
                    max: max,
                    onChanged: (value) => _applyPx(value),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
              child: Row(
                children: [
                  if (widget.onResetWidth != null)
                    TextButton.icon(
                      onPressed: () {
                        widget.onResetWidth?.call();
                        WidgetsBinding.instance.addPostFrameCallback((_) {
                          if (!mounted) return;
                          final updated =
                              _cubit.state.layout.lanes[widget.laneId];
                          if (updated == null) return;
                          final next =
                              '${updated.resolveWidth(widget.viewportWidth).round()}';
                          _controller.value = TextEditingValue(
                            text: next,
                            selection: TextSelection.collapsed(
                              offset: next.length,
                            ),
                          );
                        });
                      },
                      icon: const GlyphIcon(AppGlyphs.reset, size: 16),
                      label: Text(t.workspace.restoreDefaultWidth),
                    ),
                  const Spacer(),
                  FilledButton(
                    onPressed: () {
                      _commitText();
                      Navigator.of(context).pop();
                    },
                    child: const Text('完成'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
