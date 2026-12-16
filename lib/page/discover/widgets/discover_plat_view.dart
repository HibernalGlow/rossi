import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:plat/plat.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/page/discover/service/discover_router.dart';
import 'package:zephyr/page/discover/service/discover_tab_scope.dart';
import 'package:zephyr/page/discover/service/discover_tabs.dart';
import 'package:zephyr/page/discover/service/discover_tab_toolbar.dart';
import 'package:zephyr/widgets/plat/rossi_plat_pane_probe.dart';
import 'package:zephyr/widgets/plat/rossi_plat_tab_chip.dart';
import 'package:zephyr/page/discover/widgets/discover_cover_tab_chip.dart';
import 'package:zephyr/widgets/plat/rossi_plat_tab_menu.dart';
import 'package:zephyr/widgets/plat/rossi_plat_theme.dart';
import 'package:zephyr/page/search/cubit/search_cubit.dart';
import 'package:zephyr/page/search/view/search_page.dart';
import 'package:venire_design_system/venire_design_system.dart';
import 'package:zephyr/widgets/common_popup.dart';
import 'package:zephyr/widgets/image_sleep.dart';
import 'package:zephyr/widgets/plugin_icon.dart';
import 'package:zephyr/icons/icons.dart';
import 'package:zephyr/workspace/widgets/library_view/editorial/library_presentation_button.dart';

/// 发现页的标签宿主：一个 plat 的 `PlatTabGroup`。
///
/// 横向档（[TabBarSide.top]）时那一行标签条**就是**发现页的顶栏 —— 用户
/// 2026-09-20 的口径：另起一行与「发现」标题栏割裂。竖向档时同一份 chrome
/// 转到内容的左边或右边。
class DiscoverPlatView extends StatefulWidget {
  const DiscoverPlatView({
    super.key,
    required this.tabs,
    required this.setting,
    required this.onSearch,
    required this.onCustomizeOrder,
  });

  final DiscoverTabs tabs;
  final DiscoverSettingState setting;
  final VoidCallback onSearch;
  final VoidCallback onCustomizeOrder;

  /// 竖向轨厚度的可拖范围与兜底默认值（真正的值存在设置里）。
  ///
  /// 地板是**量**出来的：渲染台里把轨厚压到 56，标签那一行报
  /// `RenderFlex overflowed by 12 pixels on the right` ⇒ 零溢出的临界点就是 68，
  /// 这一档标签分到 0 宽（只剩图标与关闭钮，标题看不见）。再窄就是负宽度，
  /// 溢出会抛在设备更新相里，那正是「每帧刷 `!_debugDuringDeviceUpdate` 直到卡死」的引信。
  /// 与改造前的 64 同一量级：那一档的固定开销是 60，标签同样只剩 4 像素。
  static const double railMinWidth = 68;
  static const double railMaxWidth = 260;

  /// 横向档一条标签的上限（常量，不按朝向现算 —— 见 `_buildChip`）。
  static const double chipMaxWidth = 220;

  /// 内容区不能被压到比这更窄。
  ///
  /// 量出来的：轨厚 120 时整页 320 会把 `SearchPage` 的搜索栏压到 24 宽并报
  /// `RenderFlex overflowed`；留 280 给内容就干净。轨宽因此是「整页宽度 − 这个数」
  /// 的上限，用户拖也拖不过去。
  static const double contentMinWidth = 280;

  /// 把手本身的宽度（轨内侧那条边）。
  static const double _handleWidth = 6;

  /// 把手在树上的名字（判据要拖它）。
  static const Key railHandleKey = ValueKey<String>('discover-rail-handle');

  @override
  State<DiscoverPlatView> createState() => _DiscoverPlatViewState();
}

class _DiscoverPlatViewState extends State<DiscoverPlatView> {
  /// 拖动中的轨厚；`null` = 没在拖（读设置里的值）。
  double? _dragWidth;

  /// 每一格（窗格）**内容区**当前多大，键是它所在的组。
  ///
  /// 由叶子外层的 [RossiPlatPaneProbe] 在布局相里写进来：那一格就是「条/轨扣掉之后
  /// 还剩多少」。分屏之后每一格宽度都不一样，拿整页尺寸判断「还能不能再切一刀」会对
  /// 已经切过的那一格放行，切出一个摆不下的布局。
  final Map<String, Size> _paneSizes = {};
  final Map<String, DiscoverTabToolbarController> _tabToolbars = {};

  DiscoverTabToolbarController _toolbarOf(String tabId) =>
      _tabToolbars.putIfAbsent(tabId, DiscoverTabToolbarController.new);

  @override
  void initState() {
    super.initState();
    // **必须自己听**：朝向存在 plat 的树上，树变了 `PlatView` 会立刻按新朝向
    // 排布，而轨厚（`PlatTabBarTheme.size`）是这一层 build 时算出来的。
    // 只靠宿主重建的话，宿主一旦没监听，就会出现「竖排轨道 + 横条的 40 厚」
    // 同帧混排 —— 标签被压到 24 宽、RenderFlex 溢出，那一帧的异常就是
    // MouseTracker 不复位的引信（实机表现为每帧刷断言直到卡死）。
    widget.tabs.controller.addListener(_onTabsChanged);
  }

  @override
  void didUpdateWidget(DiscoverPlatView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.tabs, widget.tabs)) {
      oldWidget.tabs.controller.removeListener(_onTabsChanged);
      widget.tabs.controller.addListener(_onTabsChanged);
    }
  }

  @override
  void dispose() {
    widget.tabs.controller.removeListener(_onTabsChanged);
    for (final toolbar in _tabToolbars.values) {
      toolbar.dispose();
    }
    super.dispose();
  }

  void _onTabsChanged() {
    if (!mounted) return;
    // 关掉一格之后那个组就没了，别让它的大小留在表里（id 是 plat 生成的，会复用）。
    final live = tabs.groupIds.toSet();
    _paneSizes.removeWhere((id, _) => !live.contains(id));
    setState(() {});
    // 朝向混排（plat 的 Cmd + \ 切出来的新组永远是横档）不在这里修：`build`
    // 那一档发现混了就先把这一片摘出布局、帧尾再拧树。这里只负责叫起 build。
  }

  DiscoverTabs get tabs => widget.tabs;
  DiscoverSettingState get setting => widget.setting;
  VoidCallback get onSearch => widget.onSearch;
  VoidCallback get onCustomizeOrder => widget.onCustomizeOrder;
  bool get _vertical => widget.tabs.vertical;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final effective = _effectiveSide(constraints.maxWidth);
        // 朝向要变的那一帧**不布局**：拿旧朝向硬画新宽度会把标签内容压到布局
        // 溢出（实测窄页面里搜索栏被挤成 24 宽、竖轨里标签被挤成 24 宽），
        // 而那一帧的异常就是 MouseTracker 不复位的引信。
        //
        // 同样的道理适用于**树上的组朝向不一致**：plat 分出来的新组永远是横档，
        // 而轨厚全页只有一个值 —— 那一档会被画成「有轨那么高的一条空栏」（用户
        // 看过的那张分屏截图）。一并先不布局、帧尾把每一组都拧过来。
        //
        // 包装必须是**恒在**的：`Offstage` 换进换出等于给子树换了个祖先，
        // element 无法复用，标签内容会整棵重挂 —— 那正是用户说的
        // 「热切换触发页签重载」。所以这里只切标志位，绝不换包装。
        final transitioning = effective != tabs.tabSide || tabs.sidesMixed;
        if (transitioning) _applySideSoon(context, effective);
        return Offstage(offstage: transitioning, child: _view(context));
      },
    );
  }

  /// 窄页面上把竖向档钳回横向：这里只**算**该用哪一档，不改树。
  ///
  /// 每一格都要养活一条轨 + 一份内容，所以留出的是 `格数 × 内容下限`：
  /// 分过屏的那一页再转竖轨，两条轨会把内容挤到溢出。
  DiscoverTabBarSide _effectiveSide(double pageWidth) {
    final preferred = setting.tabSide;
    if (preferred == DiscoverTabBarSide.top) return preferred;
    // 宽度还没定（隐藏/切面板/开标签的过渡帧会给 0 或极小约束）：**保持当前朝向**，
    // 不要据此判「太窄、应该横过来」。否则 0 宽那一帧会把树 latch 成 top，而树里
    // 原本是 left/right；下一帧若不再来（静态页不出帧），`transitioning` 就永远
    // 停在 true，整页被 `Offstage` 藏住。这是防御性兜底（白屏真正根因是
    // `discover_page.dart` 里 Stack 被 `SizedBox.shrink()` 压成 0，已在那里修掉）。
    if (!pageWidth.isFinite || pageWidth <= 0) return tabs.tabSide;
    final panes = tabs.groupIds.length;
    if (pageWidth <
        _railWidth +
            DiscoverPlatView.contentMinWidth * (panes < 1 ? 1 : panes)) {
      return DiscoverTabBarSide.top;
    }
    return preferred;
  }

  /// 当前轨厚：拖动中先用本地值（不写盘），松手才落设置。
  double get _railWidth =>
      _dragWidth ??
      widget.setting.tabRailWidth.clamp(
        DiscoverPlatView.railMinWidth,
        DiscoverPlatView.railMaxWidth,
      );

  void _dragRail(double dx, bool railOnLeft) {
    // 往内容方向拖是「变窄」还是「变宽」取决于轨在哪一边。
    final next = (_railWidth + (railOnLeft ? dx : -dx)).clamp(
      DiscoverPlatView.railMinWidth,
      DiscoverPlatView.railMaxWidth,
    );
    if (next == _dragWidth) return;
    setState(() => _dragWidth = next);
  }

  void _commitRailWidth() {
    final width = _dragWidth;
    if (width == null) return;
    _dragWidth = null;
    context.read<GlobalSettingCubit>().updateDiscoverSetting(
      (current) => current.copyWith(tabRailWidth: width),
    );
    if (mounted) setState(() {});
  }

  /// 改树排到帧尾：build 期间动 controller 等于在构建过程中改状态。
  ///
  /// 为什么不「照样竖着、让内容挤一挤」：挤出来的结果是布局溢出并抛异常，
  /// 而布局异常发生在设备更新相里会跳过 `MouseTracker` 的复位标志。
  /// 偏好不动，所以页面一变宽它自己会转回竖向。
  void _applySideSoon(BuildContext context, DiscoverTabBarSide effective) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (context.mounted) tabs.setSide(effective);
    });
  }

  /// 这一格现在多大（右键换边要拿它判断「切一半还摆得下吗」）。
  ///
  /// 取不到 = 那一格还没布局过（第一次右键之前必然已经布过了），此时通用件不做
  /// 置灰判断。
  Size? _paneSizeOf(String tabId) => _paneSizes[tabs.groupOf(tabId)];

  /// 横向档一条标签的高度：MD3 Tabs 的一档就是 48。
  ///
  /// 这一行**就是**发现页的顶栏（见本类文档），所以它跟着顶栏的高度走，
  /// 而不是跟着「标签看起来挤不挤」调；标签的呼吸由 `RossiPlatTheme` 的内边距给。
  static const double _barThickness = 48;

  Widget _view(BuildContext context) {
    return RossiPlatTheme(
      // 竖向轨要窄：它是列表的边，不该吃掉内容的三分之一。
      barThickness: _vertical ? _railWidth : _barThickness,
      vertical: _vertical,
      child: Stack(
        children: [
          Positioned.fill(child: _platView(context)),
          if (_vertical) _railHandle(context),
        ],
      ),
    );
  }

  Widget _platView(BuildContext context) {
    return PlatView(
      controller: tabs.controller,
      // 不在挂载时抢键盘焦点：焦点一抢走，Cmd/Ctrl + Z 这类键就先被 plat 的
      // 标签命令看见（见 [_leafShortcuts]）。让用户点进这一片再生效。
      autofocus: false,
      leafBuilder: _buildLeaf,
      tabBar: (context, group) => PlatTabBar(
        tabBuilder: _buildChip,
        trailing: _BarActions(
          vertical: _vertical,
          onSearch: onSearch,
          onCustomizeOrder: onCustomizeOrder,
          tabs: tabs,
          toolbar: _toolbarOf(tabs.controller.activeTabId(group.id) ?? ''),
          onHome: tabs.controller.activeTabId(group.id) == DiscoverTabs.homeId,
        ),
      ),
    );
  }

  /// 轨内侧那条可拖的边：改的是「轨从内容区扣走多少」，所以它得贴着内容那一侧。
  Widget _railHandle(BuildContext context) {
    final railOnLeft = tabs.side == TabBarSide.left;
    const handle = DiscoverPlatView._handleWidth;
    return Positioned(
      key: DiscoverPlatView.railHandleKey,
      top: 0,
      bottom: 0,
      left: railOnLeft ? _railWidth - handle : null,
      right: railOnLeft ? null : _railWidth - handle,
      width: handle,
      child: MouseRegion(
        cursor: SystemMouseCursors.resizeColumn,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onHorizontalDragUpdate: (details) =>
              _dragRail(details.delta.dx, railOnLeft),
          onHorizontalDragEnd: (_) => _commitRailWidth(),
          child: Center(
            child: Container(
              width: 2,
              color: Theme.of(context).colorScheme.outlineVariant,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLeaf(BuildContext context, LeafSnapshot leaf) {
    final spec = DiscoverTabs.specOfLeaf(leaf);
    if (spec == null) return const SizedBox.shrink();
    final groupId = tabs.groupOf(leaf.id);
    return _DiscoverTabActivityGate(
      tabs: tabs,
      leafId: leaf.id,
      child: RossiPlatPaneProbe(
        // 顺手记下这一格的大小（见 `_paneSizes`）：叶子建在条/轨**之外**的那一格里，
        // 它的约束就是「这一格能给内容用多少」。
        onSize: (size) {
          if (groupId != null) _paneSizes[groupId] = size;
        },
        child: DiscoverTabToolbarScope(
          controller: _toolbarOf(leaf.id),
          child: DiscoverTabScope(
            actions: _LeafActions(
              tabs: tabs,
              leafId: leaf.id,
              source: spec.source,
            ),
            child: _leafShortcuts(context, spec.content),
          ),
        ),
      ),
    );
  }

  /// 把 plat 抢走的撤销键还给输入框。
  ///
  /// `PlatView` 在自己的子树里装了 `Shortcuts`，其中 `Cmd/Ctrl + Z` 被映射成
  /// 「撤销一次标签操作」。它比应用层的文本编辑绑定更深，于是标签里那个搜索框
  /// 按 Cmd+Z 撤销不了字。这里在**更深**一层把这两个键重新映射回 `UndoTextIntent`：
  /// 焦点在输入框上时应用层的 Action 接得住；接不住时 `Shortcuts` 会返回
  /// `ignored` 继续往外找，plat 的标签撤销照常生效。
  Widget _leafShortcuts(BuildContext context, WidgetBuilder content) {
    final apple = defaultTargetPlatform == TargetPlatform.macOS;
    return Shortcuts(
      shortcuts: {
        SingleActivator(LogicalKeyboardKey.keyZ, meta: apple, control: !apple):
            const UndoTextIntent(SelectionChangedCause.keyboard),
        SingleActivator(
          LogicalKeyboardKey.keyZ,
          meta: apple,
          control: !apple,
          shift: true,
        ): const RedoTextIntent(
          SelectionChangedCause.keyboard,
        ),
      },
      child: Builder(builder: content),
    );
  }

  Widget _buildChip(BuildContext context, PlatTabDetails tab) {
    final child = tab.snapshot.child;
    final leaf = child is LeafSnapshot ? DiscoverTabs.specOfLeaf(child) : null;
    if (leaf == null) return const SizedBox.shrink();

    final label = DiscoverTabs.labelOf(
      leaf,
      showPluginShort: setting.tabPluginShortEnabled,
    );
    final text = Text(label, maxLines: 1, overflow: TextOverflow.ellipsis);

    // 横向档一条标签的上限。**是个常量，不按朝向现算**：
    // 先前按「轨厚 − 开销」现算，而朝向是切出来的、chip 不重建，旧档的上限
    // 会留在新布局里（竖轨溢出 20px 那次就是这么来的）。
    // 竖轨里 plat 给每条标签的是「轨厚 − 内边距」这一有界宽度，比这个数小，
    // 所以这一层在竖向是空操作，只把横向那条长标题（日文全名能到 60 字）掐住。
    final labelWidget = ConstrainedBox(
      constraints: const BoxConstraints(
        maxWidth: DiscoverPlatView.chipMaxWidth,
      ),
      child: text,
    );

    return RossiPlatTabMenuRegion(
      controller: tabs.controller,
      tabId: tab.snapshot.id,
      // 横向档这一项决定「能不能把这条标签挪出去」，竖向档决定「能不能在轨里
      // 多开一条」；locked 的那条（首页）两样都不给。
      detachable: !tab.snapshot.locked,
      duplicateTab: () => tabs.duplicateTabOf(tab.snapshot.id),
      onClose: tab.snapshot.locked ? null : () => tabs.close(tab.snapshot.id),
      // 双击直接关闭（开关在「显示选项」菜单）：locked 的首页同样不给。
      // 旁路观察不给单击加延迟 —— 见 RossiPlatTabMenuRegion.onDoubleTap。
      onDoubleTap: tab.snapshot.locked || !setting.tabDoubleClickClose
          ? null
          : () => tabs.close(tab.snapshot.id),
      // 切一半之后每格还剩多宽/多高，决定四个方向里哪些点了会炸。
      paneSize: () => _paneSizeOf(tab.snapshot.id),
      // 结构恒定的 rossi chip（见 RossiPlatTabChip 类注释）：plat 自带的
      // PlatTabChip 会在按下/悬停时翻转 foregroundDecoration，导致内容子树
      // 在按住期间重挂 —— 触摸上点 × 十次九空就是它。
      child: setting.tabCoverMode
          ? DiscoverCoverTabChip(
              leaf: leaf,
              states: tab.states,
              side: tabs.side,
              showPluginShort: setting.tabPluginShortEnabled,
              onClose: tab.snapshot.locked
                  ? null
                  : () => tabs.close(tab.snapshot.id),
            )
          : RossiPlatTabChip(
              states: tab.states,
              side: tabs.side,
              leading: setting.tabIconEnabled
                  ? _chipLeading(context, leaf)
                  : null,
              gap: _vertical ? 4 : 8,
              label: labelWidget,
              trailing: tab.snapshot.locked
                  ? null
                  : PlatTabCloseButton(
                      size: _vertical ? 16 : 20,
                      iconSize: _vertical ? 12 : 13,
                    ),
            ),
    );
  }

  Widget _chipLeading(BuildContext context, DiscoverLeafSpec leaf) {
    // 横档 18、轨里仍是 16：轨厚出来的每一像素都是从内容区扣的，
    // 图标从 16 涨到 18，「绅士 · よろず」就要少一个字。
    final size = _vertical ? 16.0 : 18.0;
    if (leaf.source.isEmpty) {
      // 不给 color：让 plat 的 IconTheme 把标签前景色传下来，
      // 于是选中/未选中、以及竖轨那块 secondaryContainer 底板上的字色都自动跟着走。
      return GlyphIcon(leaf.icon ?? AppGlyphs.compass, size: size);
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(4),
      child: SizedBox(
        width: size,
        height: size,
        child: PluginIcon(
          url: leaf.iconUrl,
          placeholder: GeneratedPluginIcon(
            seed: leaf.source,
            name: leaf.pluginName,
          ),
        ),
      ),
    );
  }
}

/// 标签条末尾那一组动作。横向档排在行的最右，竖向档排在轨的最下。
///
/// 走全应用统一的那一份（`widgets/action_group.dart`）：药丸槽 +
/// `VenireActionIconButton`（内含 `ElasticButton` 的跟手形变）。
///
/// **别在这里写裸 `IconButton`** —— 那样这一组就没有「按住鼓一下、按住拖会跟着
/// 手指走」的动效，见方与圆角也与别的工具条各漂一点（2026-10-11 用户指出：
/// 发现页右上角没统一）。
///
/// 两种朝向只是**换一个 `axis`**：横条里三颗横排、竖轨里三颗竖排；
/// 槽的圆角、槽壁厚度、组内间距都由 `VenireActionGroup` 给，不另写一套。
class _BarActions extends StatelessWidget {
  const _BarActions({
    required this.vertical,
    required this.onHome,
    required this.onSearch,
    required this.onCustomizeOrder,
    required this.tabs,
    required this.toolbar,
  });

  final bool vertical;
  final bool onHome;
  final VoidCallback onSearch;
  final VoidCallback onCustomizeOrder;
  final DiscoverTabs tabs;
  final DiscoverTabToolbarController toolbar;

  @override
  Widget build(BuildContext context) {
    // `VenireActionGroup` 不负责组内间距，由调用方插 —— 与 `navigation_bar.dart` 的
    // Dock 尾部同一口径（组内 4、组间 12，间距分级就是分组本身）。
    Widget gap() => SizedBox(
      width: vertical ? 0 : VenireActionGroupMetrics.gapWithinGroup,
      height: vertical ? VenireActionGroupMetrics.gapWithinGroup : 0,
    );

    return ListenableBuilder(
      listenable: toolbar,
      builder: (context, _) => VenireActionGroup(
        axis: vertical ? Axis.vertical : Axis.horizontal,
        children: [
          if (toolbar.presentation != null) ...[
            Builder(
              builder: (anchor) => VenireActionIconButton(
                glyph: AppGlyphs.palette,
                // 与工具条上那颗展墙键共用一句提示：单击进面板、长按快速开关。
                tooltip: LibraryPresentationButton.tooltip,
                onPressed: () => toolbar.presentation?.call(anchor),
                onLongPress: toolbar.togglePresentation,
              ),
            ),
            gap(),
          ],
          // 「自定义插件顺序」改的是首页那张列表，只在首页摆出来。
          if (onHome) ...[
            VenireActionIconButton(
              glyph: AppGlyphs.sort,
              tooltip: t.discover.customOrder,
              onPressed: onCustomizeOrder,
            ),
            gap(),
          ],
          VenireActionIconButton(
            glyph: AppGlyphs.search,
            tooltip: t.discover.search,
            onPressed: onSearch,
          ),
          gap(),
          _DisplayOptionsButton(tabs: tabs),
        ],
      ),
    );
  }
}

/// 「标签上显示什么 + 怎么关」：图标、缩写、双击关闭三颗开关，加一档朝向。
///
/// 为什么不搬去设置页：这几颗改的是**眼前这一条**标签条的长相与手感，就地调、
/// 就地看到。值本身仍写进全局设置（见 `DiscoverSettingState`），所以跨重启留着。
///
/// 弹出走 `common_popup.dart` 那套 FlClash 托盘动画（托盘从锚点长出来、内容由糊变
/// 清）—— 与工作台那排「更多」、书架 / 页签的右键同一套。这里原来是
/// `FluentPopupMenuButton`（淡入 + 从锚点缩放），是全仓最后一颗没收敛的左键菜单。
///
/// 触发键**不套** `ElasticButton`：托盘自己就从这颗键长出来，两套形变叠在一起会读成
/// 脏（与 `VenireActionIconButton` 里把 ripple 关掉是同一个理由）。
///
/// 顺带修掉一处地雷：旧版给 `PopupMenuButton` 传了 `constraints: 32×32`，
/// 而那个参数是**菜单**的尺寸约束（SDK 原文 "Optional size constraints for the
/// menu"，直接转给 `showMenu(constraints:)`）—— 菜单被掐成 32×32、五项内容
/// 当场撑破布局，而布局异常会跳过 `MouseTracker` 复位，点一下之后每帧刷断言
/// 直到卡死（见 `2026-10-10.md`）。换成这一套之后没有那个参数了。
class _DisplayOptionsButton extends StatelessWidget {
  const _DisplayOptionsButton({required this.tabs});

  final DiscoverTabs tabs;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<GlobalSettingCubit>();
    final setting = context.select(
      (GlobalSettingCubit c) => c.state.discoverSetting,
    );
    void applySide(DiscoverTabBarSide side) {
      cubit.updateDiscoverSetting((current) => current.copyWith(tabSide: side));
      // 朝向是**树**上的状态（plat 把它记在标签组节点里），只改设置
      // 不会让眼前这一条转过去；两处一起动，才不会出现「下次才是这样」。
      tabs.setSide(side);
    }

    return CommonPopupBox<void>(
      // 与同一排另外两颗共用一份度量（`VenireActionIconButton.style`）：
      // 少传这一档它会退回 48 的缺省档，把整行顶高（而这一排横向只有 48）。
      targetBuilder: (open) => IconButton(
        tooltip: t.discover.tabDisplay,
        onPressed: open,
        style: VenireActionIconButton.materialUiStyle(context),
        icon: const GlyphIcon(AppGlyphs.sliders),
      ),
      popupBuilder: (_) => CommonPopupMenu(
        items: [
          CommonPopupMenuItem(
            label: t.discover.tabShowIcon,
            glyph: AppGlyphs.iconTile,
            checked: setting.tabIconEnabled,
            onPressed: () => cubit.updateDiscoverSetting(
              (current) =>
                  current.copyWith(tabIconEnabled: !current.tabIconEnabled),
            ),
          ),
          CommonPopupMenuItem(
            label: t.discover.tabShowPluginShort,
            glyph: AppGlyphs.puzzle,
            checked: setting.tabPluginShortEnabled,
            onPressed: () => cubit.updateDiscoverSetting(
              (current) => current.copyWith(
                tabPluginShortEnabled: !current.tabPluginShortEnabled,
              ),
            ),
          ),
          CommonPopupMenuItem(
            label: t.discover.tabDoubleClickClose,
            glyph: AppGlyphs.close,
            checked: setting.tabDoubleClickClose,
            onPressed: () => cubit.updateDiscoverSetting(
              (current) => current.copyWith(
                tabDoubleClickClose: !current.tabDoubleClickClose,
              ),
            ),
          ),
          CommonPopupMenuItem(
            label: t.discover.tabCoverMode,
            glyph: AppGlyphs.book,
            checked: setting.tabCoverMode,
            onPressed: () => cubit.updateDiscoverSetting(
              (current) =>
                  current.copyWith(tabCoverMode: !current.tabCoverMode),
            ),
          ),
          const CommonPopupMenuItem.divider(),
          for (final side in DiscoverTabBarSide.values)
            CommonPopupMenuItem(
              label: side.label,
              // 与泳道面板栏停靠那四条同一套读法：横向 rowsTwo、竖向 columnsTwo。
              glyph: side == DiscoverTabBarSide.top
                  ? AppGlyphs.rowsTwo
                  : AppGlyphs.columnsTwo,
              checked: setting.tabSide == side,
              onPressed: () => applySide(side),
            ),
        ],
      ),
    );
  }
}

/// 每个叶子内容拿到的那份把手（见 [DiscoverTabScope]）。
class _LeafActions implements DiscoverTabActions {
  const _LeafActions({
    required this.tabs,
    required this.leafId,
    required this.source,
  });

  final DiscoverTabs tabs;
  final String leafId;

  /// 当前这条标签的插件来源；从结果页跳回搜索输入页时接着用同一份，
  /// 不然「在 e-hentai 的搜索结果里点搜索框」会跳成一个没来源的搜索。
  final String source;

  @override
  void openComicInfo({
    required String comicId,
    required String from,
    required String title,
    String? coverUrl,
    String? coverPath,
    String? collectionTargetId,
    String? collectionTargetName,
  }) {
    DiscoverRouter.openComicInfoTab(
      tabs,
      comicId: comicId,
      from: from,
      title: title,
      coverUrl: coverUrl,
      coverPath: coverPath,
      collectionTargetId: collectionTargetId,
      collectionTargetName: collectionTargetName,
    );
  }

  @override
  void reportFirstCover({
    required String url,
    String? path,
    String? from,
    String? cartoonId,
  }) {
    final spec = tabs.specOf(leafId);
    if (spec == null) return;
    if (spec.coverNotifier.value?.url == url) return;
    spec.coverNotifier.value = DiscoverCoverData(
      url: url,
      path: path,
      from: from ?? spec.source,
      cartoonId: cartoonId ?? spec.comicId,
    );
  }

  @override
  void openPage({
    required String label,
    required String source,
    required WidgetBuilder content,
    Glyph? icon,
  }) {
    tabs.open(label: label, source: source, content: content, icon: icon);
  }

  @override
  void openSearchInput(SearchStates state, {required bool aggregateMode}) {
    tabs.open(
      label: t.discover.search,
      // 聚合搜索跨全部插件，不隶属某一个插件（与发现页顶栏那颗同口径）。
      source: aggregateMode ? '' : source,
      icon: aggregateMode ? AppGlyphs.search : null,
      content: (context) =>
          SearchPage(searchState: state, aggregateMode: aggregateMode),
    );
  }

  @override
  void closeCurrentTab() => tabs.close(leafId);

  @override
  void goHome() => tabs.goHome();
}

/// 发现页多页签活跃门控（对齐 FlClash `home.dart` 的 `TickerMode` + `ExcludeFocus`
/// 并联动本仓 `WorkspaceImageSleepScope`）：
///
/// 同时打开 3~4+ 个发现页签时，非当前活跃页签会自动：
/// 1. 冻结子树 Ticker（停止加载转圈、动效与隐式动画）；
/// 2. 排除焦点遍历（`ExcludeFocus`）；
/// 3. 声明图片休眠作用域，让后台页签里的封面位图通过 `ImageSleep` 释放显存/内存；
/// 4. 用 `RepaintBoundary` 隔离各页签的绘制树。
class _DiscoverTabActivityGate extends StatelessWidget {
  const _DiscoverTabActivityGate({
    required this.tabs,
    required this.leafId,
    required this.child,
  });

  final DiscoverTabs tabs;
  final String leafId;
  final Widget child;

  bool _isActive() {
    final groupId = tabs.groupOf(leafId);
    if (groupId == null) return false;
    return tabs.controller.activeTabId(groupId) == leafId;
  }

  @override
  Widget build(BuildContext context) {
    final parentAsleep =
        context
            .dependOnInheritedWidgetOfExactType<WorkspaceImageSleepScope>()
            ?.asleep ??
        false;
    return ListenableBuilder(
      listenable: tabs.controller,
      child: RepaintBoundary(child: child),
      builder: (context, boundaryChild) {
        final active = _isActive();
        return WorkspaceImageSleepScope(
          asleep: parentAsleep || !active,
          child: TickerMode(
            enabled: active && !parentAsleep,
            child: ExcludeFocus(excluding: !active, child: boundaryChild!),
          ),
        );
      },
    );
  }
}
