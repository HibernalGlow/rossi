import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:venire_design_system/venire_design_system.dart';
import 'package:venire_window_chrome/venire_window_chrome.dart';
import 'package:zephyr/workspace/cubit/workspace_cubit.dart';
import 'package:zephyr/workspace/cubit/workspace_state.dart';
import 'package:zephyr/workspace/model/workspace_layout_config.dart';
import 'package:zephyr/workspace/model/workspace_mode.dart';
import 'package:zephyr/workspace/model/workspace_pointer_mode.dart';
import 'package:zephyr/workspace/model/workspace_reveal_zones.dart';
import 'package:zephyr/icons/icons.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/widgets/expressive/expressive_shape.dart';
import 'package:zephyr/workspace/widgets/cards/expressive_widgets.dart';
import 'package:zephyr/workspace/widgets/chrome/workspace_swimlane_kanban_dialog.dart';

/// 工作台顶栏的**两种形态** —— 区别不在长相，在**它占不占地方**。
///
/// 判据是「这个平台有没有鼠标指针」，不是「名字里带不带 desk」：
/// 带触摸屏的 Windows 笔记本仍然有指针，手机浏览器没有。
enum WorkspaceTopChromeMode {
  /// **有指针的平台（桌面）**：悬停揭示。内容从顶上铺满，顶栏叠在内容之上、
  /// 默认不可见也不吃鼠标，鼠标贴到窗口最顶端才淡入。
  reveal,

  /// **没有指针的平台（触摸屏）**：常驻。顶栏在**正常流**里占一行，
  /// 内容从它下面开始。
  persistent;

  /// 按平台给出形态。
  static WorkspaceTopChromeMode forTargetPlatform(TargetPlatform platform) {
    return switch (WorkspacePointerMode.forTargetPlatform(platform)) {
      WorkspacePointerMode.hover => WorkspaceTopChromeMode.reveal,
      WorkspacePointerMode.touchOnly => WorkspaceTopChromeMode.persistent,
    };
  }
}

/// 工作台顶栏**本体**（两种形态共用同一份内容）。
///
/// 统一接入 Venire 顶部自定义工作区组件（[VenireAdaptiveSegmentedTabs] +
/// [VenireCustomizableActionGroup] + [showVenireTopWorkspaceCustomizer]），
/// 全部采用 [ConnectedButtonGroup]，并支持一键直达「泳道与面板看板」自定义弹窗。
class WorkspaceTopChrome extends StatefulWidget {
  const WorkspaceTopChrome({
    super.key,
    required this.mode,
    this.pagedOnTouch = false,
    required this.onExit,
    required this.onResetLayout,
  });

  final WorkspaceTopChromeMode mode;
  final bool pagedOnTouch;
  final VoidCallback onExit;
  final VoidCallback onResetLayout;

  /// 顶栏那一行的高度（**不含**常驻形态的状态栏内边距）。
  /// 与泳道栏头同高 —— 揭示时正好接管那一行。
  static const double barHeight = 46;

  /// 触发带高度。只对 [WorkspaceTopChromeMode.reveal] 有意义。
  static const double triggerHeight = 10;

  @override
  State<WorkspaceTopChrome> createState() => _WorkspaceTopChromeState();
}

class _WorkspaceTopChromeState extends State<WorkspaceTopChrome> {
  @override
  void initState() {
    super.initState();
    RossiTopWorkspaceConfigStore.instance.ensureLoaded();
  }

  String _laneTitle(WorkspaceState state, String laneId) {
    final configured = state.layout.lanes[laneId]?.title;
    if (configured != null && configured.isNotEmpty) return configured;
    return switch (laneId) {
      LaneId.left => t.settings.leftLane,
      LaneId.reader => '阅读器',
      LaneId.right => t.settings.rightLane,
      _ => laneId,
    };
  }

  Glyph _laneGlyph(String laneId) => switch (laneId) {
    LaneId.left => AppGlyphs.book,
    LaneId.reader => AppGlyphs.columnsThree,
    LaneId.right => AppGlyphs.compass,
    _ => AppGlyphs.layoutTabs,
  };

  List<VenireTopWorkspaceTabOption<String>> _buildLaneTabs(
    WorkspaceState state,
  ) {
    return [
      for (final laneId in state.layout.laneOrder)
        if (state.layout.lanes.containsKey(laneId))
          VenireTopWorkspaceTabOption<String>(
            key: ValueKey<String>('rossi_top_lane_tab:$laneId'),
            value: laneId,
            label: _laneTitle(state, laneId),
            tooltip: _laneTitle(state, laneId),
            iconBuilder: (selected) => GlyphIcon(
              _laneGlyph(laneId),
              fill: selected ? 1.0 : 0.0,
              size: 15,
            ),
          ),
    ];
  }

  List<VenireTopWorkspaceActionSpec> _buildActionSpecs(
    BuildContext context,
    WorkspaceCubit cubit,
    WorkspaceState state,
  ) {
    final isSwimlane = state.mode == WorkspaceMode.swimlane;
    final target = state.readerTarget;
    final interaction = state.interaction;
    final activeLaneId = state.activeLaneId ?? LaneId.reader;
    final isSoloActive = state.layout.soloLaneId == activeLaneId;

    return [
      VenireTopWorkspaceActionSpec(
        id: 'swimlaneKanban',
        key: const ValueKey<String>('rossi_top_action:swimlaneKanban'),
        label: t.settings.swimlanePanelKanban,
        tooltip: t.settings.swimlanePanelKanban,
        icon: const GlyphIcon(AppGlyphs.dashboard, size: 16),
        onPressed: () => showWorkspaceSwimlaneKanbanDialog(context, cubit),
        defaultPlacement: VenireTopWorkspaceItemPlacement.visible,
      ),
      VenireTopWorkspaceActionSpec(
        id: 'panelSortMode',
        key: const ValueKey<String>('rossi_top_action:panelSortMode'),
        label: interaction.panelTabSortMode
            ? t.workspace.finishEditing
            : t.workspace.editLayout,
        tooltip: interaction.panelTabSortMode
            ? t.workspace.finishEditing
            : t.workspace.editLayout,
        icon: const GlyphIcon(AppGlyphs.sort, size: 16),
        selected: interaction.panelTabSortMode,
        onPressed: () => cubit.setInteraction(
          interaction.copyWith(panelTabSortMode: !interaction.panelTabSortMode),
        ),
        defaultPlacement: VenireTopWorkspaceItemPlacement.visible,
      ),
      if (!widget.pagedOnTouch)
        VenireTopWorkspaceActionSpec(
          id: 'toggleMode',
          key: const ValueKey<String>('rossi_top_action:toggleMode'),
          label: isSwimlane
              ? t.workspace.switchToWorkhole
              : t.workspace.switchToSwimlane,
          tooltip: isSwimlane
              ? t.workspace.switchToWorkhole
              : t.workspace.switchToSwimlane,
          icon: GlyphIcon(
            isSwimlane ? AppGlyphs.columnsTwo : AppGlyphs.columnsThree,
            size: 16,
          ),
          onPressed: cubit.toggleMode,
          defaultPlacement: VenireTopWorkspaceItemPlacement.visible,
        ),
      if (target != null)
        VenireTopWorkspaceActionSpec(
          id: 'closeReader',
          key: const ValueKey<String>('rossi_top_action:closeReader'),
          label: t.workspace.closeCurrentComicFull,
          tooltip: t.workspace.closeCurrentComicFull,
          icon: const GlyphIcon(AppGlyphs.close, size: 16),
          onPressed: cubit.closeReader,
          defaultPlacement: VenireTopWorkspaceItemPlacement.visible,
        ),
      VenireTopWorkspaceActionSpec(
        id: 'resetLayout',
        key: const ValueKey<String>('rossi_top_action:resetLayout'),
        label: t.workspace.resetLayoutHint,
        tooltip: t.workspace.resetLayoutHint,
        icon: const GlyphIcon(AppGlyphs.reset, size: 16),
        onPressed: widget.onResetLayout,
        defaultPlacement: VenireTopWorkspaceItemPlacement.visible,
      ),
      if (!widget.pagedOnTouch && isSwimlane)
        VenireTopWorkspaceActionSpec(
          id: 'soloActiveLane',
          key: const ValueKey<String>('rossi_top_action:soloActiveLane'),
          label: isSoloActive
              ? t.workspace.exitSolo
              : t.workspace.soloThisLane,
          tooltip: isSoloActive
              ? t.workspace.exitSolo
              : t.workspace.soloThisLane,
          icon: const GlyphIcon(AppGlyphs.target, size: 16),
          selected: isSoloActive,
          onPressed: () => cubit.toggleSoloLane(activeLaneId),
          defaultPlacement: VenireTopWorkspaceItemPlacement.overflow,
        ),
      if (!widget.pagedOnTouch)
        VenireTopWorkspaceActionSpec(
          id: 'widthBadge',
          key: const ValueKey<String>('rossi_top_action:widthBadge'),
          label: interaction.showLaneWidthBadge
              ? t.workspace.hideLaneWidthBadge
              : t.contextMenu.widthBadge,
          tooltip: t.contextMenu.widthBadge,
          icon: const GlyphIcon(AppGlyphs.resize, size: 16),
          selected: interaction.showLaneWidthBadge,
          onPressed: () => cubit.setInteraction(
            interaction.copyWith(
              showLaneWidthBadge: !interaction.showLaneWidthBadge,
            ),
          ),
          defaultPlacement: VenireTopWorkspaceItemPlacement.overflow,
        ),
      if (!widget.pagedOnTouch)
        VenireTopWorkspaceActionSpec(
          id: 'hoverFocus',
          key: const ValueKey<String>('rossi_top_action:hoverFocus'),
          label: '悬停激活泳道',
          tooltip: '悬停激活泳道',
          icon: const GlyphIcon(AppGlyphs.compass, size: 16),
          selected: interaction.hoverFocusEnabled,
          onPressed: () => cubit.setInteraction(
            interaction.copyWith(
              hoverFocusEnabled: !interaction.hoverFocusEnabled,
            ),
          ),
          defaultPlacement: VenireTopWorkspaceItemPlacement.overflow,
        ),
    ];
  }

  Future<void> _openTopWorkspaceCustomizer(
    BuildContext context,
    WorkspaceCubit cubit,
    WorkspaceState state,
  ) async {
    final store = RossiTopWorkspaceConfigStore.instance;
    final laneTabs = !widget.pagedOnTouch && state.mode == WorkspaceMode.swimlane
        ? _buildLaneTabs(state)
        : null;
    final updated = await showVenireTopWorkspaceCustomizer<String>(
      context,
      title: 'Rossi 工作台',
      initialConfig: store.config,
      actionSpecs: _buildActionSpecs(context, cubit, state),
      tabs: laneTabs,
      initialSelectedTab: state.activeLaneId ?? LaneId.reader,
      supportsInlineSearch: false,
    );
    if (updated != null) {
      await store.update(updated);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final floating = widget.mode == WorkspaceTopChromeMode.reveal;

    // 常驻形态给状态栏让位。揭示形态是浮在桌面窗口上的。
    final topInset = floating ? 0.0 : MediaQuery.paddingOf(context).top;

    // 总高精确等于 barHeight + topInset（满足布局几何判据）。
    return SizedBox(
      height: WorkspaceTopChrome.barHeight + topInset,
      child: Container(
        padding: EdgeInsets.only(top: topInset),
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerLow,
          border: Border(
            bottom: BorderSide(
              color: theme.colorScheme.outlineVariant.withValues(alpha: 0.25),
            ),
          ),
          boxShadow: floating
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.14),
                    blurRadius: 12,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: ListenableBuilder(
          listenable: RossiTopWorkspaceConfigStore.instance,
          builder: (context, _) => BlocBuilder<WorkspaceCubit, WorkspaceState>(
            builder: (context, state) => _buildRow(context, state),
          ),
        ),
      ),
    );
  }

  Widget _buildRow(BuildContext context, WorkspaceState state) {
    final theme = Theme.of(context);
    final cubit = context.read<WorkspaceCubit>();
    final config = RossiTopWorkspaceConfigStore.instance.config;
    final isSwimlane = state.mode == WorkspaceMode.swimlane;
    final target = state.readerTarget;
    final chrome = VenireWindowChromeScope.maybeOf(context);
    final isEmbedded = chrome != null && chrome.topInset > 0;
    final laneTabs = !widget.pagedOnTouch && isSwimlane
        ? _buildLaneTabs(state)
        : const <VenireTopWorkspaceTabOption<String>>[];
    final selectedLane = state.layout.lanes.containsKey(state.activeLaneId)
        ? state.activeLaneId!
        : (laneTabs.isNotEmpty ? laneTabs.first.value : LaneId.reader);
    final actionSpecs = _buildActionSpecs(context, cubit, state);

    Widget spacer = const SizedBox.expand();
    if (isEmbedded) {
      spacer = const VenireTitleBarDragArea(
        doubleTapEnabled: false,
        child: SizedBox.expand(),
      );
    }

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onLongPress: () => _openTopWorkspaceCustomizer(context, cubit, state),
      onSecondaryTap: () => _openTopWorkspaceCustomizer(context, cubit, state),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Row(
          children: [
            IconButton(
              icon: const GlyphIcon(AppGlyphs.arrowBack, size: 18),
              tooltip: t.workspace.exitWorkspaceHint,
              visualDensity: VisualDensity.compact,
              onPressed: widget.onExit,
            ),
            const SizedBox(width: 4),
            const ExpressiveShapeBadge(
              icon: AppGlyphs.gridPlus,
              seed: 42,
              role: ExpressiveShapeRole.heroDecor,
              size: 26,
              glyphSize: 14,
              tone: ExpressiveTone.primary,
            ),
            const SizedBox(width: 8),
            Text(
              '工作台',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            if (laneTabs.isNotEmpty) ...[
              const SizedBox(width: 8),
              VenireAdaptiveSegmentedTabs<String>(
                options: laneTabs,
                selected: selectedLane,
                mode: config.tabDisplayMode,
                size: ConnectedButtonSize.xs,
                height: 30,
                spacing: 2,
                onChanged: cubit.activateLane,
              ),
            ] else ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 3,
                ),
                decoration: ShapeDecoration(
                  color: theme.colorScheme.secondaryContainer,
                  shape: const StadiumBorder(),
                ),
                child: Text(
                  widget.pagedOnTouch
                      ? context.t.settings.startupViewSwimlane
                      : t.workspace.immersiveWorkhole,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSecondaryContainer,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
            if (target != null) ...[
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  '· ${target.displayTitle}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
            Expanded(child: spacer),
            VenireCustomizableActionGroup(
              specs: actionSpecs,
              rules: config.actions,
              displayMode: config.actionDisplayMode,
              size: ConnectedButtonSize.xs,
              height: 30,
              spacing: 2,
              autoOverflow: false,
              onOpenCustomize: () =>
                  _openTopWorkspaceCustomizer(context, cubit, state),
            ),
          ],
        ),
      ),
    );
  }
}

/// 顶栏的**揭示形态**（桌面）：把 [WorkspaceTopChrome] 做成浮层，
/// 鼠标贴到窗口最顶端才淡入。
///
/// 返回的是一个 `Positioned`，所以**必须**放在 `Stack` 里 —— 这也是它
/// 与 [WorkspaceTopChrome] 分开的原因：本体是个正常流里的盒子，
/// 两种形态各自决定怎么摆它。
///
/// 揭示规则（两段 hover，互不打架）：
/// - 触发带 = 「设置 → 布局」里画的那块**上唤出区**（视口百分比矩形），**垫在顶栏下层**。
///   于是顶栏不可见时鼠标能穿到它、可见时被顶栏接住 —— 顶栏自己也是
///   [MouseRegion]，鼠标从触发带滑到顶栏上时 `_barHover` 立刻接管，
///   不会出现「滑下去就收起来」的抖动。
///   没给唤出区时退回改造前的形态：整条顶边、固定 [WorkspaceTopChrome.triggerHeight] 像素。
/// - 鼠标离开顶栏（往下超过 [WorkspaceTopChrome.barHeight] 或移出窗口）才收起。
class WorkspaceTopChromeReveal extends StatefulWidget {
  const WorkspaceTopChromeReveal({
    super.key,
    required this.onExit,
    required this.onResetLayout,
    this.triggerZone,
  });

  final VoidCallback onExit;
  final VoidCallback onResetLayout;

  /// 上唤出区（视口宽 / 高的百分比）。
  ///
  /// 换算基准是**窗口**而不是这一行的可用宽：触发带要贴在窗口顶边上，
  /// 而它所在的那个 `Positioned` 本身就横跨整个窗口。
  final WorkspaceRevealZone? triggerZone;

  @override
  State<WorkspaceTopChromeReveal> createState() =>
      _WorkspaceTopChromeRevealState();
}

class _WorkspaceTopChromeRevealState extends State<WorkspaceTopChromeReveal> {
  bool _triggerHover = false;
  bool _barHover = false;

  bool get _visible => _triggerHover || _barHover;

  @override
  Widget build(BuildContext context) {
    final zone = widget.triggerZone;
    final window = MediaQuery.sizeOf(context);
    final px = zone?.toPixels(
      viewportWidth: window.width,
      viewportHeight: window.height,
    );
    final bandHeight = px?.height ?? WorkspaceTopChrome.triggerHeight;
    final bandTop = px?.top ?? 0.0;
    // 唤出区可以画得比顶栏那一行还高（比如整块上半屏）。这一行的容器必须
    // 跟着长高，否则 `Stack` 会把越界的那截裁掉，而裁剪掉的部分**连指针都收不到**
    // —— 界面上表现为「画布上框了上面一半，实际只有贴顶那 10px 有效」。
    final rowHeight = bandTop + bandHeight > WorkspaceTopChrome.barHeight
        ? bandTop + bandHeight
        : WorkspaceTopChrome.barHeight;

    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: SizedBox(
        height: rowHeight,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            // 触发带（下层）：顶栏不可见时鼠标穿到这里召唤它。
            Positioned(
              top: bandTop,
              left: px?.left ?? 0,
              right: px == null ? 0 : null,
              width: px?.width,
              height: bandHeight,
              child: MouseRegion(
                onEnter: (_) => setState(() => _triggerHover = true),
                onExit: (_) => setState(() => _triggerHover = false),
                child: const SizedBox.expand(),
              ),
            ),

            // 顶栏本体（上层）：不可见时不吃鼠标事件。
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: WorkspaceTopChrome.barHeight,
              child: IgnorePointer(
                ignoring: !_visible,
                child: MouseRegion(
                  onEnter: (_) => setState(() => _barHover = true),
                  onExit: (_) => setState(() => _barHover = false),
                  child: AnimatedOpacity(
                    duration: const Duration(milliseconds: 140),
                    curve: Curves.easeOut,
                    opacity: _visible ? 1 : 0,
                    child: WorkspaceTopChrome(
                      mode: WorkspaceTopChromeMode.reveal,
                      onExit: widget.onExit,
                      onResetLayout: widget.onResetLayout,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
