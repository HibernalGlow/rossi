import 'dart:async';

import 'package:auto_route/auto_route.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:venire_window_chrome/venire_window_chrome.dart';
import 'package:zephyr/workspace/cubit/workspace_cubit.dart';
import 'package:zephyr/workspace/cubit/workspace_state.dart';
import 'package:zephyr/config/router/router.gr.dart';
import 'package:zephyr/util/input/reader_input_bridge.dart';
import 'package:zephyr/util/input/reader_input_guard.dart';
import 'package:zephyr/page/comic_read/widgets/radial/reader_radial_menu_overlay.dart';
import 'package:zephyr/util/input/reader_input_context.dart';
import 'package:zephyr/video/view/active_video_scope.dart';
import 'package:zephyr/workspace/model/workspace_layout_config.dart';
import 'package:zephyr/workspace/model/workspace_mode.dart';
import 'package:zephyr/workspace/model/workspace_presence.dart';
import 'package:zephyr/workspace/model/workspace_reader_target.dart';
import 'package:zephyr/workspace/router/workspace_navigation_bridge.dart';
import 'package:zephyr/workspace/service/workspace_layout_bridge.dart';
import 'package:zephyr/workspace/service/workspace_layout_store.dart';
import 'package:zephyr/workspace/widgets/chrome/workspace_top_chrome.dart';
import 'package:zephyr/workspace/widgets/edges/controlled_edge_shell.dart';
import 'package:zephyr/workspace/widgets/swimlane/swimlane_workspace.dart';

/// 工作台（neoview 式泳道 / 四边栏双呈现）。
///
/// 两条呈现共用同一份「现在在读哪一本」与同一份几何记账，**切模式不重开当前这一本**。
///
/// **本页没有自己的 AppBar**：泳道模式下每条泳道自带栏头，再压一条工作台顶栏
/// 就是第二层顶栏（下面还叠着 macOS 窗口标题栏）。工作台级别的动作
/// （退出 / 重置布局 / 切模式）收在 `WorkspaceTopChrome` 里，两种形态：
///
/// - **桌面（有指针）**：悬停揭示 —— 平时不占高度，鼠标贴到窗口最顶端才淡入，
///   `Esc` 是退出工作台的键盘路径；
/// - **触摸屏（没有指针）**：常驻 —— 揭示式顶栏在那边**唤不出来**，
///   而工作台这一整页没有 AppBar、也就没有系统返回按钮，
///   顶栏一撤就**没有可见出口**。所以那边顶栏占一行真实高度、内容从它下面开始。
///
/// **两种形态都只在 `interaction.showTopChrome` 打开时才有**，而它默认是**关**的：
/// 泳道模式下顶栏是叠在栏头之上的第二层，于是那一行的动作改由泳道「更多」菜单
/// 提供出口（`LaneMenu` 的「退出工作台」）。剩下的两条出口是 `Esc` 与
/// 触摸屏的系统返回键 —— 见 `WorkspaceInteractionSettings.showTopChrome`。
///
/// **持久化也在这一层**：布局记账（模式、泳道顺序与宽度、折叠、激活面板与泳道、
/// 独占偏好、悬停/揭示的开关与延时、面板栏记账、面板与卡片记账）在启动时读盘、
/// 变化时去抖落盘。什么进快照、什么刻意不进，口径写在 `WorkspaceLayoutSnapshot`。
@RoutePage()
class BreezeWorkspacePage extends StatefulWidget {
  const BreezeWorkspacePage({
    super.key,
    this.store,
    this.debugLaneContentBuilder,
  });

  /// 布局快照的存取口。`null` = 用应用数据目录下的那个文件（正常启动路径）；
  /// 测试传内存实现，于是「重启回来的是不是同一套布局」可以在测试里验完。
  final WorkspaceLayoutStore? store;

  /// **判据用**的泳道内容替身，转手交给 `SwimlaneWorkspace`（理由与 [store] 同）。
  ///
  /// 这一页自己那点事 —— 启动读盘、变化去抖落盘、重置把磁盘上那份一起作废 ——
  /// 只有把这一页真的挂起来才验得到；而它的真内容（上游 `BookshelfPage` /
  /// `ComicReadPage`）要 ObjectBox、图源注册表、应用数据目录，判据里起不来。
  /// 应用路径**永不**传它。
  final Widget Function(String laneId)? debugLaneContentBuilder;

  /// 本页在导航栈里的名字。
  ///
  /// 推入走的是路由表（`context.pushRoute(BreezeWorkspaceRoute())`），所以名字
  /// 由生成物给（`AutoRoutePage` 把它填进 `RouteSettings.name`）—— 工作台靠它
  /// 判断「我是不是最上面那一页」。
  static const String routeName = BreezeWorkspaceRoute.name;

  @override
  State<BreezeWorkspacePage> createState() => _BreezeWorkspacePageState();
}

class _BreezeWorkspacePageState extends State<BreezeWorkspacePage> {
  late final WorkspaceCubit _cubit;

  /// 只取一次 tear-off 并留住它 —— 注销时必须传**同一个**回调对象。
  late final void Function(WorkspaceReaderTarget target) _openInLane;

  /// 同上，给出口通道用（`attachWorkspaceExit` / `detachWorkspaceExit`）。
  late final VoidCallback _exitTearOff;

  WorkspaceLayoutPersistence? _persistence;
  StreamSubscription<WorkspaceState>? _stateSubscription;

  /// 本页自己的路由对象（`didChangeDependencies` 里登记，`dispose` 里注销）。
  ///
  /// 根路由要靠它判断「现在最上面那一页是不是工作台」：面板里的一下「返回」只有
  /// 在那一刻才该由泳道接管（见 `WorkspaceNavigationBridge.handleBackInLane`）。
  ModalRoute<dynamic>? _workspaceRoute;

  /// 在场宣告的守卫：`didChangeDependencies` 可能来多次（依赖变化），
  /// status listener 只挂一次。
  bool _presenceAnnounced = false;

  /// 进场后宣告「在场」的一次性计时器（见 `didChangeDependencies` 的说明）。
  Timer? _presenceTimer;

  /// 正在用读回来的快照替换状态：这一轮**不要再存一遍**（刚读完就写回去
  /// 是纯浪费，而且在慢盘上会与下一次真实改动抢同一个文件）。
  ///
  /// **旗子不能在 `restore()` 之后立刻撤**：`Cubit` 的状态流是
  /// `StreamController.broadcast()`（不是 `sync: true`），那次 `emit` 的通知
  /// 要等一个 microtask 才到监听者 —— 而那时旗子已经撤了，于是守卫等于没有，
  /// 症状是「每次启动都无端写一次盘」。所以把撤旗排到**那次投递之后**：
  /// `add` 先排队、这里后排队，顺序由 `scheduleMicrotask` 的 FIFO 保证。
  bool _restoring = false;

  @override
  void initState() {
    super.initState();
    _cubit = WorkspaceCubit();
    _openInLane = _handleOpenInLane;
    _exitTearOff = _exitWorkspace;
    // 工作台在场期间，上游页面推入的 ComicReadRoute 一律改派进阅读器泳道；
    // 其余推入由守卫交给「发起交互的那个面板」的局部导航栈
    // （登记随面板自己 attach / detach，见 `EmbeddedUpstreamPage`）。
    WorkspaceNavigationBridge.instance.attachReader(_openInLane);
    // 顶栏默认不画 ⇒ 泳道「更多」菜单里那颗「退出工作台」是鼠标侧唯一的出口，
    // 它经由这条通道回到本页面 `_exitWorkspace` 那两条判断上。
    WorkspaceNavigationBridge.instance.attachWorkspaceExit(_exitTearOff);
    // 「设置 → 布局」在工作台在场时改的是**这份活的**状态（直接写盘会被下面的
    // 去抖落盘覆盖回去），登记与注销见 `WorkspaceLayoutBridge`。
    WorkspaceLayoutBridge.instance.attach(_cubit);
    _stateSubscription = _cubit.stream.listen(_handleStateChanged);
    unawaited(_restoreLayout());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // 登记「我这一页」。重复登记同一个对象是幂等的。
    final route = ModalRoute.of(context);
    if (route != null) {
      _workspaceRoute = route;
      WorkspaceNavigationBridge.instance.attachWorkspaceRoute(route);
      // 进场动画**结束后**才宣告「工作台在场」：过渡期间底下那页还看得见，
      // 这时把它换灰块会闪一下。这里的 `ModalRoute` 名字被 auto_route 的
      // 同名类遮着（拿不到 status listener），所以用一条一次性延时对齐
      // 转场时长 —— 提早一点点宣告无害，只是底下那页提前半秒变灰。
      if (!_presenceAnnounced) {
        _presenceAnnounced = true;
        _presenceTimer = Timer(_presenceAnnounceDelay, _announcePresence);
      }
    }
  }

  /// 比默认页面转场（300ms）宽裕一点的宣告延时。
  static const Duration _presenceAnnounceDelay = Duration(milliseconds: 700);

  void _announcePresence() {
    if (!mounted) return;
    WorkspacePresence.present.value = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!WorkspacePresence.present.value) return;
      // 占位的重建在同一帧里已经跑完（scope 的 dependOn 通知），
      // 此时无监听的条目才能被 clearLiveImages 放掉。
      PaintingBinding.instance.imageCache.clear();
      PaintingBinding.instance.imageCache.clearLiveImages();
    });
  }

  @override
  void dispose() {
    final route = _workspaceRoute;
    if (route != null) {
      WorkspaceNavigationBridge.instance.detachWorkspaceRoute(route);
    }
    // 进了工作台又立刻退出（计时器还没到）：取消，别把「在场」宣告给一具尸体。
    _presenceTimer?.cancel();
    // 退场即解除在场宣告：首页壳把占位换回图片（按文件重新解码）。
    WorkspacePresence.present.value = false;
    _stateSubscription?.cancel();
    WorkspaceLayoutBridge.instance.detach(_cubit);
    WorkspaceNavigationBridge.instance.detachWorkspaceExit(_exitTearOff);
    // 退出前把压着的改动写掉：拖完立刻关窗口这一下正好会落在去抖窗口里。
    unawaited(_persistence?.flush() ?? Future<void>.value());
    _persistence?.dispose();
    WorkspaceNavigationBridge.instance.detachReader(_openInLane);
    _cubit.close();
    super.dispose();
  }

  // ── 持久化 ─────────────────────────────────────────────────────────────

  Future<void> _restoreLayout() async {
    try {
      final store =
          widget.store ??
          WorkspaceLayoutFileStore(await workspaceLayoutDirectory());
      final persistence = WorkspaceLayoutPersistence(store: store);
      _persistence = persistence;
      final snapshot = await store.load();
      if (!mounted || snapshot == null) return;
      _restoring = true;
      _cubit.restore(snapshot);
      // 见 `_restoring` 的说明：必须等那次 `emit` 真的投递到监听者之后再撤旗。
      scheduleMicrotask(() => _restoring = false);
    } on Object {
      // 布局是**可重建**的东西：读盘失败不该挡住工作台打开。
      // （`WorkspaceLayoutFileStore` 内部已经吞掉了坏文件，这里兜的是
      //  「拿不到数据目录」这类环境问题。）
    }
  }

  void _handleStateChanged(WorkspaceState state) {
    if (_restoring) return;
    _persistence?.schedule(_cubit.snapshot);
  }

  /// 重置布局：状态回默认，**磁盘上那份也要作废**。
  ///
  /// 只重置状态的话，重启之后旧快照会把它覆盖回来 —— 用户看到的是
  /// 「重置了，但重启又变回去了」。
  ///
  /// 两件事的**顺序**也要紧，而且是反直觉的那一头：`resetLayout()` 那次
  /// `emit` 的通知是**异步**投递的，它会给去抖器排一次写盘；所以「作废磁盘」
  /// 必须排在**那之后**（`scheduleMicrotask`）。不然刚清掉的快照会被默认值
  /// 重新写回去 —— 重启结果虽然一样，但那已经不是「作废」，而是
  /// 「写了一份默认的」，白落一次盘。
  void _resetLayout() {
    _cubit.resetLayout();
    scheduleMicrotask(
      () => unawaited(_persistence?.reset() ?? Future<void>.value()),
    );
  }

  /// 守卫把一本漫画交给了泳道，工作台要负责**让用户看得见**。
  ///
  /// 「书架 → 详情页 → 开始阅读」这条路径上，详情页是压在工作台**上面**的一整页；
  /// 只把漫画塞进泳道而不管路由栈，用户会停在详情页上一脸茫然（书开在他身后）。
  /// 所以开完泳道后把工作台上面的页面弹掉 —— 一次 post-frame 之后再做，
  /// 让守卫那次被中止的导航先收尾。
  ///
  /// 判据用 `ModalRoute.isCurrent`（Navigator 层面的事实：我上面还有没有别的一页）。
  /// 先问这一句再 `popUntil`，挡的是一个真会出事的写法 —— 谓词比的是路由名，
  /// 名字一旦对不上（或这一页压根不在栈里），`popUntil` 会一路弹到根页面，
  /// 把整个应用弹空。
  void _handleOpenInLane(WorkspaceReaderTarget target) {
    _cubit.openReader(target);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final workspaceRoute = ModalRoute.of(context);
      if (workspaceRoute == null || workspaceRoute.isCurrent) return;
      context.router.popUntil(
        (route) => route.settings.name == BreezeWorkspacePage.routeName,
      );
    });
  }

  /// 退出工作台（若阅读器处于全屏铺满状态则优先退出全屏）。
  ///
  /// 工作台这一整页没有 AppBar，**没有系统返回按钮** ——
  /// 顶栏一撤，它就是唯一的可见出口（键盘侧由 `Esc` 兜底，
  /// Android 侧另有系统返回键）。只在「工作台确实是栈顶」时才弹：
  /// 详情页之类压在上面时不该把用户弹走。
  void _exitWorkspace() {
    if (!mounted) return;
    if (_cubit.state.isReaderFullscreen) {
      _cubit.exitReaderFullscreen();
      return;
    }
    final route = ModalRoute.of(context);
    if (route == null || !route.isCurrent) return;
    Navigator.of(context).maybePop();
  }

  /// 顶栏形态 —— **触摸屏上揭示式顶栏等于没有出口**（`MouseRegion` 永远不触发，
  /// 而工作台这一整页没有系统返回按钮、`Esc` 也用不上）。
  /// 所以那边保留**常驻**顶栏：占一行真实高度，内容从它下面开始。
  ///
  /// 判据是**平台有没有鼠标指针**（`defaultTargetPlatform`），不是「名字里带不带
  /// desk」—— 带触摸屏的 Windows 笔记本仍然有指针。用 `defaultTargetPlatform`
  /// 而不是 `dart:io` 的 `Platform` 还让判据能用 `debugDefaultTargetPlatformOverride`
  /// 把两种形态都跑一遍。
  WorkspaceTopChromeMode get _chromeMode =>
      WorkspaceTopChromeMode.forTargetPlatform(defaultTargetPlatform);

  /// **阅读器 context 优先**（用户 2026-09-19 定；对应 ADR-0015 的 context 优先级）。
  ///
  /// 阅读器的按键处理挂在它自己子树的 `Focus` 上，而打开阅读设置面板时
  /// `showModalBottomSheet` 会推入一条模态路由、把主焦点从阅读器子树拿走 ——
  /// 按键于是落到 `WidgetsApp` 默认的 `DirectionalFocusIntent`（方向焦点遍历）上，
  /// 表现为「左右键被设置面板吃掉、翻不动页」。
  ///
  /// 工作台这条 `Focus` 是那些模态路由的**祖先**：按键没被消费时会顺着焦点树冒到这里。
  /// 在这里把它转交给活跃阅读器，阅读器的键于是**不依赖焦点落在哪**。
  /// 又因为本 `Focus` 位于 `WidgetsApp` 默认快捷键的**后代**位置，
  /// 它会先于默认的 `DirectionalFocusIntent` 被咨询 —— 这正是能压过它的原因。
  ///
  /// 例外只有一条：**焦点在可编辑控件里时不抢** —— 方向键在输入框里是光标移动，
  /// 而文本编辑快捷键在焦点树上比这里更靠上（`DefaultTextEditingShortcuts`），
  /// 不豁免就会把光标移动吃掉。
  KeyEventResult _handleReaderFirstKeyEvent(KeyEvent event) {
    final bridge = ReaderInputBridge.instance;
    if (!bridge.hasHandler) return KeyEventResult.ignored;
    // Dart 侧只做 adapter：报告「真实活跃的 context」，判定交给桥（将来是核心，ADR-0015）。
    //
    // 状态是**现读** `_cubit.state`，不是从 build 里闭包进来的那份 —— 按键回调发生在
    // build 之后，而那条路上页面层的 `BlocBuilder` 可能压根没重跑（聚焦一类的变化
    // 被 `buildWhen` 跳过了，见 `build` 里那段说明）。闭包那份会停在旧值上，
    // 表现成「鼠标已经移到左栏了，方向键还在按阅读器的翻页」。
    bridge.setActiveContexts(_activeContextsFor(_cubit.state));
    if (ReaderInputGuard.blocksKeyboard ||
        ReaderRadialMenu.isOpen ||
        (_workspaceRoute != null && !_workspaceRoute!.isCurrent)) {
      return KeyEventResult.ignored;
    }
    return bridge.dispatch(event);
  }

  /// 非泳道模式的上下文回退；泳道模式由即时目标 source 提供同一套 context。
  Set<ReaderInputContext> _activeContextsFor(WorkspaceState state) {
    final activeLaneId = state.activeLaneId;
    if (activeLaneId == null || activeLaneId == LaneId.reader) {
      // 阅读器的当前页是一段视频时，`video`（优先级 150）与 `reader`（100）同时在场：
      // 绑了视频动作的输入归视频，没绑的照旧落回翻页 —— 这正是 neoview 的
      // context 叠加语义，也是那 24 条 `video.*` 动作唯一的可达路径。
      return ActiveVideoScope.instance.hasTarget
          ? const <ReaderInputContext>{
              ReaderInputContext.reader,
              ReaderInputContext.video,
            }
          : const <ReaderInputContext>{ReaderInputContext.reader};
    }
    return const <ReaderInputContext>{ReaderInputContext.panel};
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider<WorkspaceCubit>.value(
      value: _cubit,
      child: BlocBuilder<WorkspaceCubit, WorkspaceState>(
        // **只换了一次激活泳道**就别重 build 这一整层：这一层的产物是 `Scaffold` +
        // `AnimatedSwitcher` + `SwimlaneWorkspace`，重跑会顺着
        // `WorkspaceReaderHost` 里的 `Navigator` 走到 `changedExternalState`，
        // 把上游 `ComicReadPage` **整页**重 build 一遍 —— 而「谁被激活」对它毫无影响。
        // 判据是字段级的（`WorkspaceState.differsOnlyByActiveLane`），不是「除了
        // 激活什么都不看」的口头承诺。
        buildWhen: (previous, next) => !previous.differsOnlyByActiveLane(next),
        builder: (context, state) {
          final chromeMode = _chromeMode;
          // Touch never renders the desktop's multi-column or edge geometry.
          // Leave its stored startup mode intact for when it is used on desktop.
          final pagedOnTouch = chromeMode == WorkspaceTopChromeMode.persistent;
          final isSwimlane =
              pagedOnTouch || state.mode == WorkspaceMode.swimlane;
          // 顶栏到底画不画。**默认不画**（`showTopChrome` 的默认值），全屏铺满时
          // 也一律不画 —— 这两档原先各写一个 `!state.isReaderFullscreen`，合成一个
          // 值是为了让「此刻顶栏在不在」只有一处真相。
          final chromeVisible =
              state.interaction.showTopChrome && !state.isReaderFullscreen;

          final windowChrome = VenireWindowChromeScope.maybeOf(context);
          final chromeTopInset = windowChrome?.topInset ?? 0.0;
          final fusedTitleBar = windowChrome?.contentUnderTitleBar ?? false;
          final transparentTitleBar = !fusedTitleBar && chromeTopInset > 0;

          // 内容从顶上铺满：没有 appBar，也没有额外的一行内边距。
          final content = AnimatedSwitcher(
            duration: const Duration(milliseconds: 250),
            child: isSwimlane
                ? SwimlaneWorkspace(
                    key: const ValueKey('swimlane'),
                    pagedOnTouch: pagedOnTouch,
                    debugLaneContentBuilder: widget.debugLaneContentBuilder,
                  )
                : const ControlledEdgeShell(key: ValueKey('edges')),
          );

          final mainArea = chromeMode == WorkspaceTopChromeMode.persistent &&
                  chromeVisible
              ? Column(
                  children: [
                    WorkspaceTopChrome(
                      mode: chromeMode,
                      pagedOnTouch: pagedOnTouch,
                      onExit: _exitWorkspace,
                      onResetLayout: _resetLayout,
                    ),
                    Expanded(child: SafeArea(top: false, child: content)),
                  ],
                )
              : SafeArea(
                  top: !state.isReaderFullscreen,
                  minimum: fusedTitleBar && !state.isReaderFullscreen
                      ? EdgeInsets.only(top: chromeTopInset)
                      : EdgeInsets.zero,
                  child: content,
                );

          return Scaffold(
            body: CallbackShortcuts(
              bindings: {
                const SingleActivator(LogicalKeyboardKey.escape): () {
                  if (!ReaderInputGuard.blocksKeyboard &&
                      !ReaderRadialMenu.isOpen) {
                    _exitWorkspace();
                  }
                },
              },
              // 有焦点才收得到按键；泳道里的输入框拿到焦点时，
              // `CallbackShortcuts` 仍会在它们没消费时沿焦点树上冒到这里。
              child: Focus(
                autofocus: true,
                onKeyEvent: (_, event) => _handleReaderFirstKeyEvent(event),
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: transparentTitleBar && !state.isReaderFullscreen
                          ? Column(
                              children: [
                                VenireTrafficLightsSpacer(
                                  height: chromeTopInset,
                                ),
                                Expanded(child: mainArea),
                              ],
                            )
                          : mainArea,
                    ),

                    // 内嵌标题栏时，顶部保留原生拖拽热区，不遮挡按钮点击。
                    if (fusedTitleBar &&
                        chromeTopInset > 0 &&
                        !state.isReaderFullscreen)
                      Positioned(
                        top: 0,
                        left: 0,
                        right: 0,
                        height: chromeTopInset,
                        child: const VenireTitleBarDragArea(
                          doubleTapEnabled: false,
                          child: SizedBox.expand(),
                        ),
                      ),

                    // 揭示形态的顶栏：叠在内容上层，默认不可见（不占高度、不吃鼠标）。
                    // 全屏铺满时隐藏顶栏，避免划过顶边时弹出遮挡。
                    if (chromeMode == WorkspaceTopChromeMode.reveal &&
                        chromeVisible)
                      WorkspaceTopChromeReveal(
                        onExit: _exitWorkspace,
                        onResetLayout: _resetLayout,
                        triggerZone: state.interaction.revealZones.top,
                      ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
