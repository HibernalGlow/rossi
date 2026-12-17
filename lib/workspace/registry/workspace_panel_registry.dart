import 'package:material_ui/material_ui.dart';
import 'package:zephyr/workspace/model/workspace_board_layout.dart';
import 'package:zephyr/workspace/registry/workspace_card_registry.dart';
import 'package:zephyr/workspace/registry/workspace_ids.dart';
import 'package:zephyr/workspace/widgets/containers/embedded_auxiliary_lane.dart';
import 'package:zephyr/workspace/widgets/containers/embedded_bookshelf_lane.dart';
import 'package:zephyr/workspace/widgets/containers/embedded_browser_lane.dart';
import 'package:zephyr/workspace/widgets/containers/embedded_discover_lane.dart';
import 'package:zephyr/icons/icons.dart';
import 'package:zephyr/i18n/strings.g.dart';

/// 一个**面板**的定义 —— 与 neoview 的 `ReaderPanelDefinition` 同构。
///
/// 面板是「泳道内部的一个功能位」，由泳道栏头的**图标轨**切换。
/// 它有两种内容来源，这是本项目对 neoview 的一处**有意扩展**：
///
/// - [acceptsCards] `true`：内容来自[卡片注册表]，卡片可以增删、重排、隐藏；
/// - [acceptsCards] `false`：内容是一整张**上游原版页面**（[page]）——
///   为了「上游 0 侵入 + 功能 100% 保留」，书架 / 发现 / 设置这三个上游页面
///   整页住进面板，而不是被拆成卡片重写一遍。
///
/// [exclusive] 表示内容自带 chrome（整页、或自己就是一块板），
/// 面板不再多画一行标题。
@immutable
class WorkspacePanelDefinition {
  final String id;
  final String title;
  final Glyph icon;
  final WorkspacePanelSide side;

  /// 同侧内的默认次序（小者在前）。
  final int defaultOrder;

  final bool defaultVisible;

  /// 内容自带 chrome，面板不再画标题行。
  final bool exclusive;

  /// 是否允许用户把它拖到另一条泳道。
  final bool canMove;

  /// 是否允许用户把它从图标轨上隐藏（至少保留一个可见面板）。
  final bool canHide;

  /// 是否由卡片注册表填充。
  final bool acceptsCards;

  /// [acceptsCards] 为 `false` 时的整页内容。
  final WidgetBuilder? page;

  const WorkspacePanelDefinition({
    required this.id,
    required this.title,
    required this.icon,
    required this.side,
    required this.defaultOrder,
    this.defaultVisible = true,
    this.exclusive = false,
    this.canMove = true,
    this.canHide = true,
    this.acceptsCards = true,
    this.page,
  });
}

/// 面板注册表：**面板清单的唯一出处**。
class WorkspacePanelRegistry {
  WorkspacePanelRegistry._();

  static final WorkspacePanelRegistry I = WorkspacePanelRegistry._();

  late final List<WorkspacePanelDefinition> _builtinPanels = List.unmodifiable(
    <WorkspacePanelDefinition>[
      // ── 左泳道 ────────────────────────────────────────────────────────
      WorkspacePanelDefinition(
        id: WorkspacePanelId.bookshelf,
        title: t.workspace.bookshelfUpstream,
        icon: AppGlyphs.book,
        side: WorkspacePanelSide.left,
        defaultOrder: 0,
        exclusive: true,
        canMove: false,
        canHide: false,
        acceptsCards: false,
        page: (_) => const EmbeddedBookshelfLane(),
      ),
      WorkspacePanelDefinition(
        id: WorkspacePanelId.favorite,
        title: t.workspace.bookmarks,
        icon: AppGlyphs.bookmark,
        side: WorkspacePanelSide.left,
        defaultOrder: 1,
        exclusive: true,
      ),
      WorkspacePanelDefinition(
        id: WorkspacePanelId.history,
        title: t.workspace.readingHistory,
        icon: AppGlyphs.history,
        side: WorkspacePanelSide.left,
        defaultOrder: 2,
        exclusive: true,
      ),
      WorkspacePanelDefinition(
        id: WorkspacePanelId.download,
        title: t.workspace.downloadsOffline,
        icon: AppGlyphs.downloadDone,
        side: WorkspacePanelSide.left,
        defaultOrder: 3,
        exclusive: true,
      ),
      WorkspacePanelDefinition(
        id: WorkspacePanelId.shelf,
        title: t.workspace.bookshelfAggregateCard,
        icon: AppGlyphs.gridPlus,
        side: WorkspacePanelSide.left,
        defaultOrder: 4,
        defaultVisible: false,
      ),
      // neoview 的 `insights` 面板在**右**泳道；Rossi 放左边，因为它统计的东西
      // 全部来自左泳道那张「阅读历史」—— 洞察与它的原始数据隔一条泳道最难读。
      WorkspacePanelDefinition(
        id: WorkspacePanelId.insights,
        title: t.workspace.readingInsights,
        icon: AppGlyphs.trend,
        side: WorkspacePanelSide.left,
        defaultOrder: 5,
      ),

      // ── 右泳道 ────────────────────────────────────────────────────────
      // 与 neoview 一样，「信息」是右栏页签轨上的**第一**面板
      // （`panel("info", "信息", "right", true, 0)`）；卡片面板规则照旧 ——
      // 一张卡都没有时不上图标轨（见 panelsForSide）。
      WorkspacePanelDefinition(
        id: WorkspacePanelId.info,
        title: '信息',
        icon: AppGlyphs.info,
        side: WorkspacePanelSide.right,
        defaultOrder: 0,
      ),
      // 发现页独占面板；插件小组件暂时隐藏。
      WorkspacePanelDefinition(
        id: WorkspacePanelId.discover,
        title: '发现',
        icon: AppGlyphs.compass,
        side: WorkspacePanelSide.right,
        defaultOrder: 1,
        exclusive: true,
        canMove: false,
        canHide: false,
        acceptsCards: false,
        page: (_) => const EmbeddedDiscoverLane(),
      ),
      WorkspacePanelDefinition(
        id: WorkspacePanelId.fileManager,
        title: t.workspace.fileManagement,
        icon: AppGlyphs.folderCopy,
        side: WorkspacePanelSide.right,
        defaultOrder: 2,
        exclusive: true,
      ),
      WorkspacePanelDefinition(
        id: WorkspacePanelId.pageList,
        title: t.workspace.pageNavigation,
        icon: AppGlyphs.cardMedium,
        side: WorkspacePanelSide.right,
        defaultOrder: 3,
        exclusive: true,
      ),
      WorkspacePanelDefinition(
        id: WorkspacePanelId.plugins,
        title: t.workspace.sourceExtensions,
        icon: AppGlyphs.puzzle,
        side: WorkspacePanelSide.right,
        defaultOrder: 4,
        defaultVisible: false,
        exclusive: true,
      ),
      WorkspacePanelDefinition(
        id: WorkspacePanelId.sources,
        title: t.workspace.sourceLocalAggregate,
        icon: AppGlyphs.sparkle,
        side: WorkspacePanelSide.right,
        defaultOrder: 5,
        defaultVisible: false,
      ),
      WorkspacePanelDefinition(
        id: WorkspacePanelId.tools,
        title: t.workspace.settingsAndTools,
        icon: AppGlyphs.sliders,
        side: WorkspacePanelSide.right,
        defaultOrder: 6,
        exclusive: true,
        canMove: false,
        canHide: false,
        acceptsCards: false,
        page: (_) => const EmbeddedAuxiliaryLane(),
      ),
      WorkspacePanelDefinition(
        id: WorkspacePanelId.browser,
        title: t.changelog.viewInBrowser,
        icon: AppGlyphs.globe,
        side: WorkspacePanelSide.right,
        defaultOrder: 8,
        exclusive: true,
        acceptsCards: false,
        page: (_) => const EmbeddedBrowserLane(),
      ),
      // neoview `panel("control", "控制", "right")` 的同款落点：收「读改设置」
      // 类功能卡片（第一张是 N-17 切换提示）。卡片面板规则照旧 ——
      // 一张卡都没有时不上图标轨（见 panelsForSide）。
      WorkspacePanelDefinition(
        id: WorkspacePanelId.control,
        title: t.workspace.controlPanel,
        icon: AppGlyphs.dashboard,
        side: WorkspacePanelSide.right,
        defaultOrder: 7,
      ),
    ],
  );

  final List<WorkspacePanelDefinition> _externalPanels =
      <WorkspacePanelDefinition>[];

  List<WorkspacePanelDefinition> get panels =>
      List.unmodifiable([..._builtinPanels, ..._externalPanels]);

  void registerExternalPanel(WorkspacePanelDefinition panel) {
    _externalPanels.removeWhere((item) => item.id == panel.id);
    _externalPanels.add(panel);
  }

  void unregisterExternalPanel(String panelId) {
    _externalPanels.removeWhere((item) => item.id == panelId);
  }

  void clearExternalPanels() {
    _externalPanels.clear();
  }

  WorkspacePanelDefinition? find(String panelId) {
    for (final panel in panels) {
      if (panel.id == panelId) return panel;
    }
    return null;
  }

  /// 判断某个面板是否为有实际内容的可用面板（排除无卡片归属的空聚合壳如 `shelf` / `sources`）。
  bool _hasPanelContent(
    WorkspacePanelDefinition panel,
    WorkspaceBoardLayout board,
    WorkspaceCardRegistry registry,
  ) {
    if (!panel.acceptsCards) return true;
    for (final card in registry.cards) {
      final layout = board.cardLayout(card.id);
      final effectivePanel = layout?.panelId ?? card.defaultPanelId;
      if (effectivePanel == panel.id) return true;
    }
    return false;
  }

  /// 某条泳道**当前应当显示的**面板（已排序、已滤掉隐藏项）；
  /// 与 neoview 一样，一个**一张卡都没有**的卡片面板不出现在图标轨上。
  List<WorkspacePanelDefinition> panelsForSide(
    WorkspacePanelSide side,
    WorkspaceBoardLayout board, {
    WorkspaceCardRegistry? cards,
  }) {
    final registry = cards ?? WorkspaceCardRegistry.I;
    final visible = <String>[];
    for (final panel in panels) {
      final effective = effectivePanelLayout(panel, board);
      if (effective.side != side || !effective.visible) continue;
      if (panel.acceptsCards &&
          registry.cardsForPanel(panel.id, board).isEmpty) {
        continue;
      }
      visible.add(panel.id);
    }
    final ordered = sortByOrder(visible, (id) {
      final panel = find(id);
      return panel == null ? 0 : effectivePanelLayout(panel, board).order;
    });
    return [
      for (final id in ordered)
        if (find(id) != null) find(id)!,
    ];
  }

  /// 某条泳道在**布局看板**中应当列出的全部面板（含已显示与已隐藏项，已按次序排列）。
  List<WorkspacePanelDefinition> allPanelsForSide(
    WorkspacePanelSide side,
    WorkspaceBoardLayout board, {
    WorkspaceCardRegistry? cards,
  }) {
    final registry = cards ?? WorkspaceCardRegistry.I;
    final matched = <String>[];
    for (final panel in panels) {
      final effective = effectivePanelLayout(panel, board);
      if (effective.side != side) continue;
      if (!_hasPanelContent(panel, board, registry)) continue;
      matched.add(panel.id);
    }
    final ordered = sortByOrder(matched, (id) {
      final panel = find(id);
      return panel == null ? 0 : effectivePanelLayout(panel, board).order;
    });
    return [
      for (final id in ordered)
        if (find(id) != null) find(id)!,
    ];
  }

  /// 一个面板**当前**的生效布局（没有覆盖项时用定义里的默认值）。
  PanelLayout effectivePanelLayout(
    WorkspacePanelDefinition panel,
    WorkspaceBoardLayout board,
  ) {
    return board.panelLayout(panel.id) ??
        PanelLayout(
          visible: panel.defaultVisible,
          order: panel.defaultOrder,
          side: panel.side,
        );
  }

  /// 图标轨上被隐藏掉的面板（仅统计有实际内容的面板，排除空聚合壳）。
  List<WorkspacePanelDefinition> hiddenPanels(WorkspaceBoardLayout board) {
    return [
      for (final panel in panels)
        if (!effectivePanelLayout(panel, board).visible &&
            _hasPanelContent(panel, board, WorkspaceCardRegistry.I))
          panel,
    ];
  }
}
