import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart' show defaultTargetPlatform;

import 'package:auto_route/auto_route.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:persistent_bottom_nav_bar/persistent_bottom_nav_bar.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/config/router/router.gr.dart';
import 'package:zephyr/gpu/gpu_present_page.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/page/search/cubit/search_cubit.dart';
import 'package:zephyr/service/download/download_queue_manager.dart';
import 'package:zephyr/page/comic_follow/cubit/comic_follow_cubit.dart';
import 'package:zephyr/service/lifecycle/foreground_task/foreground_task_service.dart';
import 'package:zephyr/service/lifecycle/notification_service.dart';
import 'package:zephyr/service/notify/notify_topic.dart';
import 'package:zephyr/service/open_intent/open_intent_consumer.dart';
import 'package:zephyr/service/update/check_update.dart';
import 'package:zephyr/cubit/string_select.dart';
import 'package:zephyr/gpu/local_file_tree_sheet.dart';
import 'package:zephyr/type/enum.dart';
import 'package:zephyr/util/context/context_extensions.dart';
import 'package:zephyr/util/error/error_filter.dart';
import 'package:zephyr/util/storage/manage_cache.dart';
import 'package:zephyr/widgets/memory/memory_overlay_widget.dart';
import 'package:zephyr/widgets/image_sleep.dart';
import 'package:zephyr/widgets/toast.dart';

import 'package:zephyr/main.dart';
import 'package:zephyr/network/sync/comic_sync_core.dart';
import 'package:zephyr/network/sync/sync_service.dart';
import 'package:zephyr/util/async/debouncer.dart';
import 'package:zephyr/util/event/event.dart';
import 'package:venire_design_system/venire_design_system.dart'
    hide
        NavigationDock,
        NavigationDockDestination,
        clampNarrowNavigationWidth,
        kDefaultNarrowNavigationWidth,
        kMaxNarrowNavigationWidth,
        kMinNarrowNavigationWidth;
import 'package:venire_window_chrome/venire_window_chrome.dart';
import 'package:zephyr/widgets/navigation/navigation_customization_dialog.dart';
import 'package:zephyr/widgets/navigation/navigation_dock.dart';
import 'package:zephyr/widgets/navigation/navigation_layout.dart';
import 'package:zephyr/widgets/navigation/rossi_navigation_visual_prefs.dart';
import 'package:zephyr/widgets/navigation/navigation_entries.dart';
import 'package:zephyr/widgets/navigation/navigation_sidebar.dart';
import 'package:zephyr/workspace/model/workspace_presence.dart';
import 'package:zephyr/workspace/model/workspace_startup.dart';
import 'package:zephyr/workspace/router/configured_workspace_route.dart';
import 'package:zephyr/icons/icons.dart';

part 'navigation_bar_layout.dart';

@RoutePage()
class NavigationBar extends StatefulWidget {
  const NavigationBar({super.key});

  @override
  State<NavigationBar> createState() => _NavigationBarState();
}

class _NavigationBarState extends State<NavigationBar> {
  // _controller 控制底部导航栏 / 底栏插槽与页面切换
  late PersistentTabController _controller;

  /// 当前页的**身份**，不是下标。
  ///
  /// 侧栏与底部 Dock 各有自己的条目清单（用户在「自定义导航」里能增删排序），
  /// 同一页在两边下标不同 —— 记下标会在切布局或改清单时指到别的页上。
  ///
  /// 它**永远落在一个页面上**：清单里还有「动作」（工作台 / 打开本地漫画 /
  /// GPU 上屏 / 搜索），那些点了推路由、不换页，不能当「当前页」。
  /// `null` = 还没定：`build` 会把它落到清单里第一条页面（开屏页见
  /// `_entryForWelcomeIndex`）。
  NavigationEntryId? _currentPageId;

  /// 当前这一支布局的条目清单（身份，按显示顺序）。由 `build` 每帧刷新，
  /// 供 `_handleExitOnBack` 这类离 build 很远的回调把身份换算成下标。
  List<NavigationEntryId> _activePageIds = const [];

  /// 去过哪些页。
  ///
  /// `IndexedStack` 会把所有页一次建起来（改造前手机那支是懒建的），而开屏
  /// 只该建书架那一页 —— 于是没去过的页一律摆个空盒子。按**身份**记而不是
  /// 按下标：清单一改（用户在自定义里增删排序），下标会指到别的页上。
  final Set<NavigationEntryId> _visitedPages = <NavigationEntryId>{};

  // 切换侧栏 / Dock 时在同一帧搬移内容栈，保留两边共有页面的滚动及交互状态。
  final _pageSwitcherKey = GlobalKey();
  final debouncer = Debouncer(milliseconds: 100);
  DateTime? _lastLoginNavigateAt;
  String? _lastLoginPluginId;
  late HideOnScrollSettings hideOnScrollSettings;
  Timer? _autoSyncTimer;
  StreamSubscription<GlobalSettingState>? _globalSettingSubscription;
  StreamSubscription<NoticeSync>? _noticeSyncSubscription;
  StreamSubscription<NeedLogin>? _needLoginSubscription;
  late Duration _autoSyncInterval;
  bool _autoSyncRunning = false;

  /// 系统右键菜单递来的路径（见 `lib/service/open_intent/`）。
  StreamSubscription<List<String>>? _openIntentSubscription;

  static bool _notificationsInitialized = false; // ← 使用静态变量，跨实例共享
  bool _isInitializingNotifications = false;
  static bool _followUpdateChecked = false;

  /// 「启动直接进工作台」**每个进程只做一次**。
  ///
  /// 这一层万一被重建（换语言、换主题都会把整棵树重建），不该再弹一次工作台 ——
  /// 那时用户多半已经主动从里面退出来过了，再弹就成了关不掉的东西。
  static bool _workspaceAutoOpenHandled = false;

  @override
  void initState() {
    super.initState();
    unawaited(RossiNavigationVisualPrefs.instance.ensureLoaded());
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      checkUpdate(context);
      _autoSync();
      manageCacheSize(context);
      await DownloadQueueManager.instance.resetStuckTasks();
      await DownloadQueueManager.instance.watchTasks(
        startupResumeDelay: const Duration(minutes: 1),
      );
      if (Platform.isAndroid) {
        await ForegroundTaskService.instance.syncOnAppStart();
      }
    });
    final globalSetting = context.read<GlobalSettingCubit>().state;
    // 开屏页存的仍然是**下标**（`welcomePageNum`，可能带着云端同步来的旧值），
    // 这里按**出厂清单**解成身份。
    _currentPageId = _entryForWelcomeIndex(globalSetting.welcomePageNum);
    _controller = PersistentTabController(initialIndex: 0);
    // 启动落点。开关关着、或本机没有工作台入口时它逐字不动。
    _maybeOpenWorkspaceOnStart(globalSetting.startWithWorkspace);
    ForegroundTaskService.instance.init();

    initializeNotificationsOnce();
    _scheduleFollowUpdateCheck(context);

    // 自动同步间隔来自同步设置；设置变化时重建定时器。
    _autoSyncInterval = globalSetting.syncSetting.syncIntervalUnit.durationFor(
      globalSetting.syncSetting.syncInterval,
    );
    _restartAutoSyncTimer();
    _globalSettingSubscription = context
        .read<GlobalSettingCubit>()
        .stream
        .listen((state) {
          final next = state.syncSetting.syncIntervalUnit.durationFor(
            state.syncSetting.syncInterval,
          );
          if (next == _autoSyncInterval) {
            return;
          }
          _autoSyncInterval = next;
          _restartAutoSyncTimer();
        });

    // 用来手动触发同步
    _noticeSyncSubscription = eventBus.on<NoticeSync>().listen((event) {
      if (!mounted) return;
      _autoSync(force: event.force);
    });

    _needLoginSubscription = eventBus.on<NeedLogin>().listen((event) {
      if (!mounted) return;
      _goToLoginPage(event.from, message: event.message);
    });

    _openIntentSubscription = bindOpenIntents(context);
  }

  @override
  void dispose() {
    _globalSettingSubscription?.cancel();
    _autoSyncTimer?.cancel();
    _noticeSyncSubscription?.cancel();
    _needLoginSubscription?.cancel();
    _openIntentSubscription?.cancel();
    _controller.dispose();
    super.dispose();
  }

  /// 导航动作、侧栏按钮和启动落点共用的入口。
  void _openWorkspace() => openConfiguredWorkspace(context);

  /// 启动后是否**直接**进工作台（判定见 `resolveStartupLanding`）。
  ///
  /// 排到首帧之后：工作台是整页、`initState` 期间这一层
  /// 还没进 Navigator；而「有没有入口」要看 `MediaQuery`（`isTablet`）——
  /// 两者都要求先有帧。落点（桌面 / 移动宿主）由 [_openWorkspace] 统一分流。
  void _maybeOpenWorkspaceOnStart(bool startWithWorkspace) {
    if (_workspaceAutoOpenHandled) return;
    _workspaceAutoOpenHandled = true;
    // 移动版启动不再自动跳转到工作台，仅保留桌面端的开屏直达。
    if (!isWorkspaceDesktopPlatform(defaultTargetPlatform)) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final landing = resolveStartupLanding(
        startWithWorkspace: startWithWorkspace,
        workspaceEntryAvailable: workspaceAvailableOnDevice(context),
      );
      if (landing != StartupLanding.workspace) return;
      _openWorkspace();
    });
  }

  @override
  Widget build(BuildContext context) => _buildNavigationLayout();

  /// 把「当前页身份」落到这一支的清单上，返回它在清单里的下标。
  ///
  /// 身份**不是**从下标反推的：清单被改过（某条被隐藏、被拖到别处）之后，
  /// 原来的下标指向的是另一条，而身份仍然指得回同一条。
  ///
  /// 返回的下标**一定落在一个页面上**：清单里可能有动作（工作台 / 搜索…），
  /// 它们点了不换页、不能当选中项 —— 否则「按下的那一格」与「画面上那一页」
  /// 会错开。清单里一条页面都不剩的极端情况本该由 `decodeNavigationEntryIds`
  /// 挡住（那样会退回出厂清单），这里再用 `orElse` 兜一层，不留空指针。
  int _syncSelection(List<NavigationEntryId> entries) {
    final current = _currentPageId;
    final resolved =
        (current != null && current.isPage && entries.contains(current))
        ? current
        : entries.firstWhere((id) => id.isPage, orElse: () => entries.first);
    _currentPageId = resolved;
    _activePageIds = entries;
    return entries.indexOf(resolved);
  }

  /// 切到某一条（侧栏、Dock、旧布局底栏三个入口共用）。
  ///
  /// 动作条目走的是「推一条路由」而不是换页：它不改 `_currentPageId`，
  /// 底栏的 lens 因此留在原地 —— 与改造前那几颗固定在侧栏底部的按钮同一行为。
  void _handleToEntry(NavigationEntryId id) {
    if (id.isAction) {
      _invokeAction(id);
      return;
    }
    if (_currentPageId == id) return;
    setState(() => _currentPageId = id);
  }

  /// 动作条目点下去干什么。
  ///
  /// 「推哪条路由」留在这一层（只有这里牵得进 `router.gr.dart`），
  /// `navigation_entries.dart` 因此还是纯的、判据里挂得起来。
  void _invokeAction(NavigationEntryId id) {
    switch (id) {
      case NavigationEntryId.workspace:
        _openWorkspace();
      case NavigationEntryId.openLocalComic:
        unawaited(_openLocalComic());
      case NavigationEntryId.gpuPresent:
        _openGpuPresent();
      case NavigationEntryId.search:
        _openSearch();
      case NavigationEntryId.customizeNavigation:
        unawaited(_openNavigationCustomization());
      // 页面不是动作 —— `isAction` 已经挡在上面，这几个 case 只是让 switch
      // 穷尽；加新动作时忘了在这儿派发，编译器不会响，所以宁可穷举。
      case NavigationEntryId.bookshelf:
      case NavigationEntryId.discover:
      case NavigationEntryId.more:
      case NavigationEntryId.pluginHome:
      case NavigationEntryId.pluginCloudFavorite:
        break;
    }
  }

  /// 旧布局（`NavigationRail` / `PersistentTabView`）只认得页面。
  ///
  /// 那两支没有「点一下推路由、也不高亮」这种格子，所以被用户摆进主区的
  /// 动作在这一支里会让位 —— 它们由 [build] 里的 `_legacyRailActions` 补到
  /// 栏底那一排去，不会因为换个壳就消失。
  List<NavigationEntryId> _pageEntries(List<NavigationEntryId> entries) => [
    for (final id in entries)
      if (id.isPage) id,
  ];

  /// 旧侧栏（`NavigationRail`）栏底那一排动作。
  ///
  /// 取**全部**动作而不是用户那段底部清单，理由见 [build] 里调用点的注释
  /// （「关掉开关 = 回到改造前那一屏」，且主区里的动作在旧布局里没有位置）。
  /// 唯一的例外是「搜索」—— 那一支在栏底单独挂了它一颗按钮（改造前就是
  /// 这样），全量传进去会画两遍。
  List<NavigationEntryId> _legacyRailActions(List<NavigationEntryId> allowed) =>
      [
        for (final id in allowed)
          if (id.isAction && id != NavigationEntryId.search) id,
      ];

  /// 当前页在 [pages] 里的下标（旧布局用 —— 那边的下标空间是「只有页面」）。
  int _indexInPages(List<NavigationEntryId> pages) {
    final current = _currentPageId;
    final index = current == null ? -1 : pages.indexOf(current);
    return index < 0 ? 0 : index;
  }

  /// 页面栈。
  ///
  /// 用 `IndexedStack` 而不是每帧重建：切走再切回来时，页面自己的滚动位置与
  /// 内部状态都还在（与改造前 `PersistentTabView` 的 `stateManagement` 同效）。
  /// 未去过的页摆空盒子，理由见 `_visitedPages`。
  ///
  /// 下标按**条目**对齐（`IndexedStack` 的 index 就是清单下标），动作条目那几格
  /// 拿到的永远是 `SizedBox.shrink()`（`build()` 的约定）且从不是选中项。
  Widget _buildPageSwitcher({
    required List<NavigationEntryId> entries,
    required int selectedIndex,
  }) {
    _visitedPages
      ..removeWhere((id) => !entries.contains(id))
      ..add(entries[selectedIndex]);
    return ListenableBuilder(
      key: _pageSwitcherKey,
      listenable: WorkspacePresence.present,
      builder: (context, _) {
        final workspacePresent = WorkspacePresence.present.value;
        return WorkspaceImageSleepScope(
          asleep: workspacePresent,
          child: IndexedStack(
            index: selectedIndex,
            sizing: StackFit.expand,
            children: [
              for (final (index, id) in entries.indexed)
                KeyedSubtree(
                  key: ValueKey(id),
                  child: TickerMode(
                    enabled: !workspacePresent && index == selectedIndex,
                    child: ExcludeFocus(
                      excluding: workspacePresent || index != selectedIndex,
                      child: RepaintBoundary(
                        child: _visitedPages.contains(id)
                            ? id.build()
                            : const SizedBox.shrink(),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  // ── 新版：Arc 侧栏（桌面 / 平板） ──────────────────────────────────────────

  /// 桌面 / 平板这一支：左侧栏（FlClash 的 Arc 化改造）+ 右侧内容。
  ///
  /// 侧栏自己处理展开态（够宽就地撑开、不够宽走浮层），也自己带底部动作区，
  /// 所以这里只负责把两列拼起来。
  ///
  /// [entries] 是**主区**（页面与动作都能放，动作点了推路由、不高亮）；
  /// [bottomEntries] 是**底部快捷区**（只放动作）。两段互斥，见 `build`。
  ///
  /// 那颗写死的「自定义导航」按钮退役了：它现在是一条普通动作
  /// （[NavigationEntryId.customizeNavigation]，默认就摆在底部快捷区里），
  /// 于是既能换位置也能隐藏。`onCustomize` 传 `null` 之后侧栏就不会再画它；
  /// 那个参数留着是为了不离上游太远（见 `navigation_sidebar.dart` 的边界表）。
  Widget _buildSidebarLayout({
    required List<NavigationEntryId> entries,
    required int selectedIndex,
    required bool expanded,
    required List<NavigationEntryId> bottomEntries,
  }) {
    final chrome = VenireWindowChromeScope.maybeOf(context);
    final chromeTopInset = chrome?.topInset ?? 0.0;
    final fusedTitleBar = chrome?.contentUnderTitleBar ?? false;
    final transparentTitleBar = !fusedTitleBar && chromeTopInset > 0;
    final activeId = entries[selectedIndex].name;
    final visualPrefs = RossiNavigationVisualPrefs.instance;

    final rightPane = _buildPageSwitcher(
      entries: entries,
      selectedIndex: selectedIndex,
    );

    return ListenableBuilder(
      listenable: visualPrefs,
      builder: (context, _) {
        final resolvedLayers = visualPrefs.resolvedLayersMap(entries);
        return VenireNavigationLayerBuilder(
          layers: resolvedLayers,
          activeId: activeId,
          builder: (context, activeLayers) {
            final row = Row(
              children: [
                NavigationSidebar(
                  destinations: [
                    for (final id in entries)
                      SidebarDestination(
                        id: id.name,
                        glyph: id.glyph,
                        label: id.label,
                        energyFamily: energyFamilyForRossiEntry(id),
                        layers: activeLayers[id.name],
                        layeredIcon: visualPrefs.layeredIcons,
                        isAction: id.isAction,
                      ),
                  ],
                  selectedIndex: selectedIndex,
                  expanded: expanded,
                  onSelected: (index) => _handleToEntry(entries[index]),
                  onToggle: _toggleSidebarExpanded,
                  windowControls: fusedTitleBar
                      ? chrome!.trafficLightsArea
                      : Size.zero,
                  topSpacerBuilder: fusedTitleBar && chromeTopInset > 0
                      ? (_, height) => VenireTrafficLightsSpacer(height: height)
                      : null,
                  actions: [
                    for (final id in bottomEntries)
                      SidebarAction(
                        id: id.name,
                        glyph: id.glyph,
                        label: id.label,
                        onTap: () => _invokeAction(id),
                      ),
                  ],
                  onCustomize: null,
                  customizeLabel: null,
                ),
                Expanded(
                  child: fusedTitleBar && chromeTopInset > 0
                      ? Stack(
                          children: [
                            Positioned.fill(child: rightPane),
                            Positioned(
                              top: 0,
                              left: 0,
                              right: 0,
                              height: chromeTopInset,
                              child: VenireTitleBarDragArea(
                                doubleTapEnabled: false,
                                child: SizedBox.expand(),
                              ),
                            ),
                          ],
                        )
                      : rightPane,
                ),
              ],
            );

            return Scaffold(
              backgroundColor: context.backgroundColor,
              body: SafeArea(
                top: false,
                bottom: false,
                child: transparentTitleBar
                    ? Column(
                        children: [
                          VenireTrafficLightsSpacer(height: chromeTopInset),
                          Expanded(child: row),
                        ],
                      )
                    : row,
              ),
            );
          },
        );
      },
    );
  }

  // ── 新版：悬浮 Dock（窄屏 / 手机） ─────────────────────────────────────────

  Widget _buildDockLayout({
    required List<NavigationEntryId> entries,
    required int selectedIndex,
    required bool backPressExitEnabled,
    required List<NavigationEntryId> bottomEntries,
    required bool longPressCustomize,
    required Duration longPressDuration,
  }) {
    final chrome = VenireWindowChromeScope.maybeOf(context);
    final chromeTopInset = chrome?.topInset ?? 0.0;
    final fusedTitleBar = chrome?.contentUnderTitleBar ?? false;
    final transparentTitleBar = !fusedTitleBar && chromeTopInset > 0;
    final activeId = entries[selectedIndex].name;
    final visualPrefs = RossiNavigationVisualPrefs.instance;

    Widget body = _buildPageSwitcher(
      entries: entries,
      selectedIndex: selectedIndex,
    );
    if (transparentTitleBar) {
      body = Column(
        children: [
          VenireTrafficLightsSpacer(height: chromeTopInset),
          Expanded(child: body),
        ],
      );
    } else if (fusedTitleBar && chromeTopInset > 0) {
      body = Stack(
        children: [
          Positioned.fill(child: body),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: chromeTopInset,
            child: VenireTitleBarDragArea(
              doubleTapEnabled: false,
              child: SizedBox.expand(),
            ),
          ),
        ],
      );
    }
    final scaffoldBody = backPressExitEnabled
        ? PopScope(
            canPop: false,
            onPopInvokedWithResult: (didPop, _) {
              if (didPop) return;
              unawaited(_handleExitOnBack(null));
            },
            child: body,
          )
        : body;

    return ListenableBuilder(
      listenable: visualPrefs,
      builder: (context, _) {
        final resolvedLayers = visualPrefs.resolvedLayersMap(entries);
        return VenireNavigationLayerBuilder(
          layers: resolvedLayers,
          activeId: activeId,
          builder: (context, activeLayers) {
            return Scaffold(
              backgroundColor: context.backgroundColor,
              resizeToAvoidBottomInset: false,
              extendBody: true,
              bottomNavigationBar: NavigationDock(
                destinations: [
                  for (final id in entries)
                    NavigationDockDestination(
                      id: id.name,
                      glyph: id.glyph,
                      label: id.label,
                      energyFamily: energyFamilyForRossiEntry(id),
                      layers: activeLayers[id.name],
                      layeredIcon: visualPrefs.layeredIcons,
                    ),
                ],
                selectedIndex: selectedIndex,
                onSelected: (index) => _handleToEntry(entries[index]),
                onLongPress: longPressCustomize
                    ? _openNavigationCustomization
                    : null,
                longPressDuration: longPressDuration,
                style: visualPrefs.dockStyle,
                labelMode: visualPrefs.dockLabelMode,
                trailing: bottomEntries.isEmpty
                    ? null
                    : VenireActionGroup(
                        children: [
                          for (final (index, id) in bottomEntries.indexed) ...[
                            if (index > 0)
                              const SizedBox(
                                width: VenireActionGroupMetrics.gapWithinGroup,
                              ),
                            VenireActionIconButton(
                              glyph: id.glyph,
                              tooltip: id.label,
                              onPressed: () => _invokeAction(id),
                            ),
                          ],
                        ],
                      ),
              ),
              body: scaffoldBody,
            );
          },
        );
      },
    );
  }

  // ── 旧布局（开关关掉时的退路） ─────────────────────────────────────────────

  Widget _buildLegacyRailLayout({
    required List<NavigationEntryId> entries,
    required List<NavigationEntryId> actions,
  }) {
    final pages = _pageEntries(entries);
    final selectedIndex = _indexInPages(pages);
    return Scaffold(
      backgroundColor: context.backgroundColor,
      body: SafeArea(
        top: false,
        bottom: false,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Column(
              children: [
                Expanded(
                  child: NavigationRail(
                    selectedIndex: selectedIndex,
                    onDestinationSelected: (index) =>
                        _handleToEntry(pages[index]),
                    labelType: NavigationRailLabelType.all,
                    scrollable: true,
                    backgroundColor: context.backgroundColor,
                    destinations: [
                      for (final id in pages)
                        NavigationRailDestination(
                          icon: GlyphIcon(id.legacyIcon),
                          selectedIcon: GlyphIcon(id.legacySelectedIcon),
                          label: Text(id.label),
                        ),
                    ],
                    trailing: Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          for (final id in actions)
                            IconButton(
                              icon: GlyphIcon(id.legacyIcon),
                              tooltip: id.tooltip,
                              onPressed: () => _invokeAction(id),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: IconButton(
                    icon: const GlyphIcon(AppGlyphs.search),
                    tooltip: t.common.search,
                    onPressed: _openSearch,
                  ),
                ),
              ],
            ),
            Expanded(
              child: _buildPageSwitcher(
                entries: pages,
                selectedIndex: selectedIndex,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLegacyTabView({
    required List<NavigationEntryId> entries,
    required bool backPressExitEnabled,
  }) {
    final pages = _pageEntries(entries);
    final selectedIndex = _indexInPages(pages);
    if (_controller.index != selectedIndex) {
      _controller.index = selectedIndex;
    }
    final activeColor = context.theme.colorScheme.primary;
    final inactiveColor = context.textColor;
    return PersistentTabView(
      context,
      controller: _controller,
      screens: [for (final id in pages) id.build()],
      items: [
        for (final id in pages)
          PersistentBottomNavBarItem(
            icon: GlyphIcon(id.legacyIcon),
            title: id.label,
            activeColorPrimary: activeColor,
            inactiveColorPrimary: inactiveColor,
          ),
      ],
      backgroundColor: context.backgroundColor,
      handleAndroidBackButtonPress: !backPressExitEnabled,
      onWillPop: backPressExitEnabled ? _handleExitOnBack : null,
      resizeToAvoidBottomInset: false,
      hideNavigationBarWhenKeyboardAppears: false,
      stateManagement: true,
      navBarStyle: NavBarStyle.style3,
      onItemSelected: (index) => _handleToEntry(pages[index]),
    );
  }

  /// 返回键：先回第一条页面，已经在第一条就交给系统。
  Future<bool> _handleExitOnBack(BuildContext? _) async {
    // 子页面仍由各自的 Navigator 正常返回；只有当前页已无子页面时才会走到这里。
    // 取**第一条页面**而不是第一条条目 —— 清单第一位可能是动作（点了推路由，
    // 那样按返回键会莫名其妙弹出一个页面）。
    final pages = _pageEntries(_activePageIds);
    final first = pages.isEmpty ? null : pages.first;
    if (first != null && _currentPageId != first) {
      _handleToEntry(first);
      return false;
    }

    await SystemNavigator.pop();
    // 已由系统关闭 Activity，不再让组件继续 pop 根路由。
    return false;
  }

  // ── 侧栏底部动作区 / Dock 尾部溢出菜单（同一份清单） ───────────────────────

  /// 打开本地漫画。像素从 Rust 侧直接进合成链（见 `lib/gpu/`）。
  Future<void> _openLocalComic() async {
    try {
      final selected = await showLocalFileTreeSheet(context: context);
      if (selected == null || selected.isEmpty || !mounted) return;
      context.pushRoute(
        ComicReadRoute(
          comicId: selected,
          order: 0,
          from: 'local',
          epsNumber: 1,
          type: ComicEntryType.normal,
          comicInfo: selected,
          stringSelectCubit: StringSelectCubit(),
        ),
      );
    } catch (e, st) {
      debugPrint('打开本地漫画出错: $e\n$st');
    }
  }

  /// GPU 上屏（D3D12 共享纹理）：像素从 Rust 侧直接进合成链，
  /// 不再经 `ui.decodeImageFromPixels`。
  void _openGpuPresent() => Navigator.of(context)
      .push(MaterialPageRoute<void>(builder: (_) => const GpuPresentPage()));

  void _openSearch() => context.pushRoute(
    SearchRoute(searchState: SearchStates.initial(), aggregateMode: true),
  );

  /// 侧栏展开 / 收起。
  ///
  /// 存进**全局设置**而不是页面 State：换语言、换主题都会把整棵树重建，
  /// 住 State 的开关会跟着回默认（与阅读版式开关同一条口径）。
  void _toggleSidebarExpanded() {
    context.read<GlobalSettingCubit>().updateNavigationSetting(
      (current) => current.copyWith(sidebarExpanded: !current.sidebarExpanded),
    );
  }

  /// 打开「自定义导航栏」：两支布局各一张页签，每张里两段可拖拽清单
  /// （主区 / 底部快捷区）。
  ///
  /// 每次编辑立刻落进全局设置（弹窗自己持草稿、不点「保存」），所以关掉弹窗
  /// 之后侧栏 / Dock 已经跟着变了 —— 与 FlClash 那份 notifier 同一时机。
  ///
  /// 清单解析（存的是 id 字符串；主区那一段空 = 用出厂，底部那一段 `null` =
  /// 没设置过）交给 [showCustomNavigationDialogFor]，与「设置 → 外观」那一处
  /// 同一个入口。
  Future<void> _openNavigationCustomization() {
    final cubit = context.read<GlobalSettingCubit>();
    final state = cubit.state;
    return showCustomNavigationDialogFor(
      context,
      storedDesktopPageIds: state.navigationSetting.desktopPageIds,
      storedDesktopActionIds: state.navigationSetting.desktopActionIds,
      storedMobilePageIds: state.navigationSetting.mobilePageIds,
      storedMobileActionIds: state.navigationSetting.mobileActionIds,
      onChanged: (desktop, mobile) {
        cubit.updateNavigationSetting(
          (current) => current.copyWith(
            desktopPageIds: encodeNavigationEntryIds(desktop.main),
            mobilePageIds: encodeNavigationEntryIds(mobile.main),
            desktopActionIds: encodeNavigationEntryIds(desktop.actions),
            mobileActionIds: encodeNavigationEntryIds(mobile.actions),
          ),
        );
      },
    );
  }

  NavigationEntryId _entryForWelcomeIndex(int rawIndex) {
    final defaults = defaultNavigationEntries();
    return defaults[rawIndex.clamp(0, defaults.length - 1)];
  }

  void _restartAutoSyncTimer() {
    _autoSyncTimer?.cancel();
    _autoSyncTimer = Timer.periodic(_autoSyncInterval, (_) async {
      if (!mounted) {
        _autoSyncTimer?.cancel();
        return;
      }
      await _autoSync();
    });
  }

  Future<void> _autoSync({bool force = false}) async {
    if (!mounted || _autoSyncRunning) {
      return;
    }
    _autoSyncRunning = true;
    try {
      final globalSettingCubit = context.read<GlobalSettingCubit>();
      final globalState = globalSettingCubit.state;

      try {
        final ran = await autoSync(
          globalState,
          globalSettingCubit: globalSettingCubit,
          comicFollowCubit: context.read<ComicFollowCubit>(),
          requireAutoEnabled: !force,
        );
        if (!ran || !mounted) return;
        notifyAmbient(
          NotifyTopic.syncAutoSuccess,
          force ? t.navigation.syncSuccess : t.navigation.autoSyncSuccess,
          type: ToastType.success,
          userInitiated: force,
        );
      } catch (e, stackTrace) {
        logger.e(e.toString(), stackTrace: stackTrace);
        final isKeyError = e is SyncDecryptionException;
        notifyAmbient(
          NotifyTopic.syncAutoFailure,
          isKeyError
              ? t.settings.syncKeyErrorCannotDecrypt
              : t.navigation.syncFailedMessage(
                  error: normalizeSearchErrorMessage(e),
                ),
          title: isKeyError
              ? t.settings.syncKeyErrorTitle
              : (force ? t.navigation.syncFailed : t.navigation.autoSyncFailed),
          type: ToastType.error,
          userInitiated: force || isKeyError,
        );
      }
    } finally {
      _autoSyncRunning = false;
    }
  }

  void _goToLoginPage(String from, {String? message}) {
    if (!mounted) return;
    try {
      final pluginId = from.trim();
      if (pluginId.isEmpty) {
        logger.w('Skip login navigation: empty plugin id');
        return;
      }

      final navigator = Navigator.maybeOf(context);
      if (navigator == null) {
        logger.w('Navigator not available');
        return;
      }

      debouncer.run(() {
        if (!mounted) {
          return;
        }

        final now = DateTime.now();
        final recentDuplicate =
            _lastLoginPluginId == pluginId &&
            _lastLoginNavigateAt != null &&
            now.difference(_lastLoginNavigateAt!).inMilliseconds < 1500;
        if (recentDuplicate) {
          return;
        }

        final hasLoginRoute = navigator.widget.pages.any(
          (route) => (route.name ?? '').contains('LoginRoute'),
        );
        if (hasLoginRoute) {
          return;
        }
        _lastLoginNavigateAt = now;
        _lastLoginPluginId = pluginId;
        unawaited(_confirmAndGoToLogin(pluginId, message: message));
      });
    } catch (e, stackTrace) {
      logger.e('Failed to navigate to login', error: e, stackTrace: stackTrace);
    }
  }

  Future<void> _confirmAndGoToLogin(String pluginId, {String? message}) async {
    if (!mounted) {
      return;
    }
    final goLogin = await showCalmDialog<bool>(
      context,
      title: t.navigation.needLoginTitle,
      icon: Icons.lock_outline_rounded,
      tone: CalmTone.warning,
      bodyBuilder: (ctx) => Text(
        message ?? t.navigation.loginExpired,
        style: TextStyle(
          fontSize: ctx.calmMetrics.bodyLarge,
          color: ctx.calm.text2,
          height: 1.45,
        ),
      ),
      actionsBuilder: (dialogContext) => [
        CalmButton(
          label: t.common.cancel,
          variant: CalmButtonVariant.ghost,
          onPressed: () => Navigator.of(dialogContext).pop(false),
        ),
        CalmButton(
          label: t.navigation.goLogin,
          variant: CalmButtonVariant.primary,
          onPressed: () => Navigator.of(dialogContext).pop(true),
        ),
      ],
    );
    if (goLogin != true || !mounted) {
      return;
    }
    try {
      final navigator = Navigator.maybeOf(context);
      if (navigator == null) {
        return;
      }
      final hasLoginRoute = navigator.widget.pages.any(
        (route) => (route.name ?? '').contains('LoginRoute'),
      );
      if (hasLoginRoute) {
        return;
      }
      context.navigateTo(LoginRoute(from: pluginId));
    } catch (e, stackTrace) {
      logger.e('Failed to navigate to login', error: e, stackTrace: stackTrace);
    }
  }

  void _scheduleFollowUpdateCheck(BuildContext context) {
    if (_followUpdateChecked) {
      return;
    }
    _followUpdateChecked = true;

    Future.delayed(const Duration(minutes: 1), () async {
      try {
        if (!context.mounted) {
          return;
        }
        await context.read<ComicFollowCubit>().checkUpdates();
      } catch (e, stackTrace) {
        logger.e('启动后追更检测失败', error: e, stackTrace: stackTrace);
      }
    });
  }

  Future<void> initializeNotificationsOnce() async {
    // 应用级别检查
    if (_notificationsInitialized) {
      logger.d('Notifications already initialized globally');
      return;
    }

    // 实例级别检查
    if (_isInitializingNotifications) {
      logger.w('Notification initialization already in progress');
      return;
    }

    try {
      _isInitializingNotifications = true;

      // 延迟执行，避免与其他初始化冲突
      await Future.delayed(const Duration(milliseconds: 300));

      if (!mounted) return;

      await initializeNotifications();

      _notificationsInitialized = true;
      logger.d('Notifications initialized successfully');
    } catch (e, stackTrace) {
      logger.e(
        'Failed to initialize notifications',
        error: e,
        stackTrace: stackTrace,
      );
    } finally {
      _isInitializingNotifications = false;
    }
  }
}
