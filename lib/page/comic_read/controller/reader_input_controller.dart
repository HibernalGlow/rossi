import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/provider/comic_read_preference_provider.dart';
import 'package:zephyr/cubit/comic_read_preference_cubit.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/page/comic_read/controller/reader_action_controller.dart';
import 'package:zephyr/page/comic_read/controller/reader_action_dispatcher.dart';
import 'package:zephyr/page/comic_read/cubit/reader_cubit.dart';
import 'package:zephyr/page/comic_read/controller/reader_keyboard_controller.dart';
import 'package:zephyr/page/comic_read/method/reader_gesture_logic.dart';
import 'package:zephyr/page/comic_read/method/reader_touch_controls.dart';
import 'package:zephyr/page/comic_read/method/zoomed_scroll_handoff.dart';
import 'package:zephyr/page/comic_read/widgets/layout/read_layout.dart';
import 'package:zephyr/page/comic_read/widgets/radial/reader_radial_menu_overlay.dart';
import 'package:zephyr/page/comic_read/widgets/settings/reader_settings_sheet.dart';
import 'package:zephyr/service/operation_binding/operation_binding_store.dart';
import 'package:zephyr/service/operation_binding/binding_doc.dart';
import 'package:zephyr/util/input/binding_input_capture.dart';
import 'package:zephyr/util/input/binding_pointer_tracker.dart';
import 'package:zephyr/util/input/binding_pointer_signal_guard.dart';
import 'package:zephyr/util/input/binding_tap_region.dart';
import 'package:zephyr/video/view/active_video_scope.dart';
import 'package:zephyr/workspace/widgets/reader/workspace_reader_fullscreen_scope.dart';

/// 阅读器输入控制器。
///
/// 负责键盘、手势、滚轮、缩放交互的识别与分发，
/// 把具体动作委托给 [ReaderActionController]，把页面级回调交回 State。
class ReaderInputController {
  ReaderInputController({
    required this.ref,
    required this.context,
    required this.readerCubit,
    required this.pageController,
    required this.scrollController,
    required this.transformationController,
    required this.onToggleMenu,
    required this._onToggleDesktopFullscreen,
    required this.onRefreshState,
    required this.isScrollLockedByMultiTouch,
    required this.onUpdateScrollLock,
    required this.buildColumnMode,
    required this.buildRowMode,
    this.onSwitchBook,
    this.onSwitchChapter,
  });

  final WidgetRef ref;
  final BuildContext context;
  final ReaderCubit readerCubit;
  late ReaderActionController actionController;
  final PageController pageController;
  final ScrollController scrollController;
  final ZoomedScrollHandoff _zoomedScrollHandoff = ZoomedScrollHandoff();
  final TransformationController transformationController;
  final VoidCallback onToggleMenu;
  final Future<void> Function(bool forward)? onSwitchBook;
  final Future<void> Function(bool previous)? onSwitchChapter;
  final Future<void> Function() _onToggleDesktopFullscreen;
  final VoidCallback onRefreshState;
  final bool Function() isScrollLockedByMultiTouch;
  final void Function(bool locked) onUpdateScrollLock;
  final Widget Function(bool enableDoublePage) buildColumnMode;
  final Widget Function() buildRowMode;

  final FocusNode focusNode = FocusNode();
  final Set<int> _activeTouchPointers = <int>{};

  /// 最近一次点击的**成对样本**（落点 + 接收它的那个盒子量出来的尺寸）。
  ///
  /// 两样必须同时记、同时用（见 [ReaderTapSample]）：分区算的是「落点落在这块面的
  /// 哪个三分之一里」，把尺寸换到别的坐标系就等于把整条分区平移。早先这两样分别
  /// 住在两个字段里（落点来自 `onTapDown`、尺寸来自 `LayoutBuilder` 的**每次** build），
  /// 而「这一刻的落点」只跟「这一块面的尺寸」成对 —— 分开存就允许配出
  /// 「窗口坐标的落点 × 泳道的尺寸」，那正是工作台里**点哪儿都翻下一页、
  /// 中间唤不出上下栏、左边点不出上一页**的原因。现在它们被同一个不可变值绑在一起，
  /// 落点与尺码不可能来自不同的两次时机。
  ReaderTapSample? _tap;
  PointerDeviceKind? _tapKind;
  TapDownDetails? _doubleTapDownDetails;
  PointerDeviceKind? _doubleTapKind;
  bool _isCtrlPressed = false;
  bool _customTouchDrag = false;
  Timer? _zoomDecodeDebounceTimer;

  bool get _isDesktopPlatform =>
      !kIsWeb && (Platform.isWindows || Platform.isLinux || Platform.isMacOS);

  /// 动作派发器（绑定表解析出的 action id → 本仓的执行体）。
  ///
  /// 懒建：它要握着 [actionController]，而后者是 `setActionController` 之后才有的。
  /// 第一次有输入进来时必然已经设好了。
  ReaderActionDispatcher? _dispatcher;
  ReaderActionDispatcher get _actionDispatcher =>
      _dispatcher ??= ReaderActionDispatcher(
        context: context,
        actions: actionController,
        onToggleMenu: onToggleMenu,
        onToggleFullscreen: toggleReaderFullscreen,
        onOpenSettings: () => unawaited(showReaderSettingsSheet(context)),
        onResetView: resetViewerTransformIfNeeded,
        onOpenRadialMenu: openRadialMenu,
        onConfirmRadialMenu: ReaderRadialMenu.confirm,
        onBeforePageTurn: restoreScaleForPageTurnAction,
        onSwitchBook: onSwitchBook,
        onSwitchChapter: onSwitchChapter,
      );

  /// 当前可用的绑定表（裸数组 JSON）。`null` = 不走绑定表：
  /// 开关关着，或者表还没播种 / 被导坏 —— 那种情况下回退到改造前的硬编码判断，
  /// 而不是「什么都不做」。
  String? get _runtimeBindings {
    final setting = context.read<GlobalSettingCubit>().state;
    return OperationBindingStore.runtimeBindingsJson(
      setting.operationBindingSetting,
    );
  }

  ReaderKeyboardController? _keyboard;
  ReaderKeyboardController get _keyboardController =>
      _keyboard ??= ReaderKeyboardController(
        context: context,
        actions: actionController,
        dispatcher: _actionDispatcher,
        runtimeBindings: () => _runtimeBindings,
        onToggleFullscreen: toggleReaderFullscreen,
      );
  Size _inputSize = Size.zero;
  late final _pointerBindings = BindingPointerTracker(
    deferAreaClicks: true,
    lookup: (input) {
      final bindings = _runtimeBindings;
      return bindings == null
          ? null
          : _actionDispatcher.resolveInput(input, bindings);
    },
    dispatch: (input) {
      if (!context.mounted) return false;
      final bindings = _runtimeBindings;
      return bindings != null &&
          _actionDispatcher.dispatchInput(
            jsonEncode(input),
            bindings,
            fromKeyboard: false,
          );
    },
  );

  String? _areaAt(Offset point) {
    if (_runtimeBindings == null) return null;
    return OperationBindingStore.areaAtPoint(
      x: point.dx,
      y: point.dy,
      width: _inputSize.width,
      height: _inputSize.height,
    );
  }

  // ── 轮盘：一条输入把它开出来 ────────────────────────────────────────────────

  /// 轮盘文档 JSON（形状）；`null` = 轮盘这条通道不走（总开关关着、轮盘自己关着、
  /// 或文档读不出）。
  String? get _radialConfigJson => OperationBindingStore.runtimeRadialJson(
    context.read<GlobalSettingCubit>().state.operationBindingSetting,
  );

  /// 最近一次按下的全局坐标 —— 轮盘开在这里（neoview 的 `lastInputPoint` 同一件事）。
  Offset? _lastPointerGlobal;

  /// 这次按下把轮盘开出来了 ⇒ 它的抬起要转交给浮层。
  ///
  /// 需要转交是因为 Flutter 对**进行中的指针**复用按下时的命中结果：浮层是按下之后
  /// 才插进 Overlay 的，于是同一次手势的抬起事件根本到不了它，只会回到阅读器。
  int? _radialOpeningPointer;

  /// 一次按下 → 问引擎「这一按是什么动作」→ 派发。
  ///
  /// 用 `Listener` 而不是 `GestureDetector.onSecondaryTap`：neoview 的出厂绑法是
  /// **右键按下**开轮盘（按下即出、拖到某一格松手即执行），而 tap 要等到抬起才成立。
  /// 走绑定表意味着用户可以把轮盘改绑到中键、某个修饰键组合，或者干脆不绑。
  /// 在 [globalCenter]（全局坐标）处开出轮盘。
  ///
  /// 浮层只拿到**形状**与**绑定表**：每一格是什么动作由引擎回答，所以「设置页改完
  /// 不用重启」这条判据在轮盘上同样成立。
  void showRadialMenu(Offset globalCenter) {
    if (!context.mounted) return;
    final bindings = _runtimeBindings;
    final config = _radialConfigJson;
    if (bindings == null || config == null) return;
    ReaderRadialMenu.show(
      context,
      globalCenter: globalCenter,
      configJson: config,
      bindingsArrayJson: bindings,
      dispatcher: _actionDispatcher,
      openingPointer: _radialOpeningPointer,
    );
  }

  /// 唤出轮盘：知道指针在哪就开在那儿，否则开在阅读区正中。
  ///
  /// 两个入口共用它（`radial.open-default` 的执行体）：鼠标按下时指针位置是准的，
  /// 而键盘（出厂 `Enter`）没有指针参与 —— 那时「正中间」是唯一不让人意外的落点。
  void openRadialMenu() {
    final at = _lastPointerGlobal;
    if (at != null) {
      showRadialMenu(at);
      return;
    }
    _openRadialMenuAtCenter();
  }

  void _openRadialMenuAtCenter() {
    final renderObject = context.findRenderObject();
    if (renderObject is! RenderBox || !renderObject.hasSize) return;
    showRadialMenu(
      renderObject.localToGlobal(renderObject.size.center(Offset.zero)),
    );
  }

  /// 轮盘开着时，**唤出那次手势**的后续事件转交给浮层。
  ///
  /// 转交成功就不再让阅读器的手势采集器看见这一拖 —— 否则松手还会被当成滑动/点击。
  /// 阅读器看得见这根指针的每一次 move/up/cancel：Flutter 对进行中的指针复用按下时的
  /// 命中结果，而按下那一刻浮层还没插进 Overlay，所以那次手势整段都回到阅读器。
  bool _forwardToRadialMenu(PointerEvent event) {
    final opening = _radialOpeningPointer;
    return opening != null && ReaderRadialMenu.forwardPointer(event, opening);
  }

  /// 阅读器全屏切换：工作台泳道里交给宿主，独立阅读器自己切。
  ///
  /// 按键（F11）与 `reader.fullscreen` 动作共用这一处 —— 两条路必须落同一个实现，
  /// 否则「同一个动作按来源有两种结果」会在某个布局下诡异地不一致。
  Future<void> toggleReaderFullscreen() async {
    final fullscreenScope = ReaderFullscreenScope.maybeOf(context);
    if (fullscreenScope != null) {
      fullscreenScope.onToggleFullscreen();
      return;
    }
    await _onToggleDesktopFullscreen();
  }

  void setActionController(ReaderActionController controller) {
    actionController = controller;
  }

  void init() {
    transformationController.addListener(_onTransformationChanged);
  }

  void dispose() {
    // 阅读器整棵拆掉时轮盘还开着，会留下一层没人收的遮罩。
    ReaderRadialMenu.dismiss();
    _wheelScrollAccumulator = 0;
    _lastWheelActionTime = null;
    _lastWheelActionDirection = null;
    _lastWheelEventTime = null;
    _lastWheelAbsDelta = 0;
    _wheelAbsorbingInertia = false;
    _zoomDecodeDebounceTimer?.cancel();
    _keyboard?.dispose();
    _pointerBindings.dispose();
    transformationController.removeListener(_onTransformationChanged);
    _zoomedScrollHandoff.cancel();
    focusNode.dispose();
  }

  /// 条漫放大后连续滚动是否生效：仅条漫模式且设置开启。
  bool get zoomedContinuousScrollActive {
    final setting = ref.readEffectiveReadSetting();
    return setting.zoomedContinuousScroll && isColumnReadMode(setting.readMode);
  }

  bool get isUserInteracting =>
      zoomedContinuousScrollActive &&
      (_activeTouchPointers.isNotEmpty || _zoomedScrollHandoff.isActive);

  /// 构建阅读核心交互层：键盘、手势、缩放、多指锁滚动。
  Widget buildInteractiveViewer() {
    final readSetting = ref.watchEffectiveReadSetting();
    final continuousScroll = zoomedContinuousScrollActive;

    return Focus(
      focusNode: focusNode,
      onFocusChange: (focused) {
        if (!focused) _keyboard?.cancel();
      },
      autofocus: true,
      onKeyEvent: _onKeyEvent,
      child: Listener(
        onPointerDown: _onPointerDown,
        onPointerMove: (event) {
          if (_forwardToRadialMenu(event)) {
            _pointerBindings.cancel();
          } else if (ReaderRadialMenu.isOpen) {
            _pointerBindings.cancel();
          } else {
            _pointerBindings.move(event);
          }
        },
        onPointerUp: _onPointerUpOrCancel,
        onPointerCancel: _onPointerUpOrCancel,
        // `LayoutBuilder` 紧贴 `GestureDetector` 外沿：它拿到的 `constraints.biggest`
        // 就是那个盒子的尺寸，于是与 `onTapDown` 给的 `localPosition` **同一个
        // 坐标系**。点击分区要的正是这两样东西，而它们只在这一层能成对拿到 ——
        // 于是把尺寸**捕获在这个闭包里**、和落点一起做成 [ReaderTapSample]：
        // 落点来自哪个盒子，尺码就必然是那个盒子的。
        child: BindingPointerSignalRegion(
          onPointerSignal: _onPointerSignal,
          onPointerPanZoomStart: _onPointerPanZoomStart,
          onPointerPanZoomUpdate: _onPointerPanZoomUpdate,
          onPointerPanZoomEnd: _onPointerPanZoomEnd,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final surface = constraints.biggest;
              _inputSize = surface;
              return BindingTapRegion(
                acceptsDoubleTap: _acceptsDoubleTap,
                onTap: _onTap,
                onTapDown: (details) {
                  _tapKind = details.kind;
                  _tap = ReaderTapSample(
                    localPosition: details.localPosition,
                    viewportSize: surface,
                  );
                },
                onDoubleTapDown: (details) {
                  _doubleTapDownDetails = details;
                  _doubleTapKind = details.kind;
                },
                onDoubleTap: _onDoubleTap,
                child: InteractiveViewer(
                  panAxis: continuousScroll ? PanAxis.horizontal : PanAxis.free,
                  transformationController: transformationController,
                  boundaryMargin: EdgeInsets.zero,
                  minScale: kMinReaderScale,
                  maxScale: kMaxReaderScale,
                  scaleEnabled:
                      !_isDesktopPlatform ||
                      _isCtrlPressed ||
                      _activeTouchPointers.length >= 2 ||
                      transformationController.value.getMaxScaleOnAxis() >
                          kScaleLockThreshold,
                  interactionEndFrictionCoefficient: kReaderPanFriction,
                  onInteractionStart: continuousScroll
                      ? (_) =>
                            _zoomedScrollHandoff.start(transformationController)
                      : null,
                  onInteractionUpdate: (details) {
                    _zoomedScrollHandoff.update(
                      details: details,
                      transformation: transformationController,
                      scrollController: scrollController,
                      enabled: continuousScroll,
                    );
                    _updateMultiTouchScrollLock();
                  },
                  onInteractionEnd: (details) {
                    _zoomedScrollHandoff.end(details);
                    _updateMultiTouchScrollLock();
                    _syncZoomDecodeState(immediate: true);
                  },
                  child: isColumnReadMode(readSetting.readMode)
                      ? buildColumnMode(readSetting.doublePageMode)
                      : buildRowMode(),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  KeyEventResult _onKeyEvent(FocusNode node, KeyEvent event) =>
      handleKeyEvent(event);

  bool _acceptsDoubleTap(PointerDownEvent event) {
    final readSetting = ref.readEffectiveReadSetting();
    // 旧设置是全阅读区双击，保留其作用范围。自定义绑定则交给同一个核心按
    // 本次设备、按键、区域和活跃上下文判定，不用遍历整张表猜是否需要等待。
    if (readSetting.doubleTapZoom || readSetting.doubleTapOpenMenu) return true;
    final bindings = _runtimeBindings;
    return bindings != null &&
        _actionDispatcher.resolveInput({
              if (isBindingTouchPointer(event.kind)) ...{
                'device': InputDevice.touch,
                'gesture': 'double-tap',
                'fingers': 1,
              } else ...{
                'device': InputDevice.mouse,
                'action': 'double-click',
                'button': bindingMouseButton(event.buttons) ?? 0,
              },
              'area': ?_areaAt(event.localPosition),
            }, bindings) !=
            null;
  }

  /// 阅读器的按键处理入口。
  ///
  /// 它有两个入口，逻辑**只有这一处**：① 挂在本子树的 `Focus` 上
  /// （见 [buildInteractiveViewer]）；② 经 `ReaderInputBridge` 登记给工作台 ——
  /// 普通泳道间切换由工作台转发；编辑、模态面板与轮盘保留自己的键盘。
  /// 两个入口及长按定时器统一检查当前目标，不能由旧的真实焦点绕过保护。
  ///
  /// 「这个键是什么动作」的判断有两份，按开关切换：绑定表在位时是 **Rust 引擎**
  /// （`operation_binding`，改绑定不重新编译即生效）；表不可用时是 `key.dart` 里
  /// 改造前的硬编码名单。两份**不叠加**：表在位时没人认的键一律放行，
  /// 不回落名单 —— 回落等于「把一条绑定删掉它还在生效」。
  KeyEventResult handleKeyEvent(KeyEvent event) =>
      _keyboardController.handleKeyEvent(event);

  Future<void> _onTap() async {
    final tap = _tap;
    final kind = _tapKind;
    _tap = null;
    // 子 GestureDetector 可能先于父 Listener 收到 up，等采集器记录本次点击。
    await Future<void>.value();
    final input = _pointerBindings.deferredAreaClick;
    final claimed = _pointerBindings.claimed;
    if (tap == null || !context.mounted) return;
    final readSetting = ref.readEffectiveReadSetting();
    if (!claimed &&
        kind != null &&
        isBindingTouchPointer(kind) &&
        input?['fingers'] == 1 &&
        isReaderTouchControlsEdge(tap, readSetting)) {
      if (!readerCubit.state.isMenuVisible) onToggleMenu();
      return;
    }
    final bindings = _runtimeBindings;
    if (bindings != null) {
      // 手势竞争胜出后，执行指针采集器记录的真实格子。视频子控件赢得点击时
      // 不会走到这里，避免它自己的暂停/跳转与外层重复触发。未绑定格子也到此结束，
      // 不能再回退到旧三分区，否则 Neo 留空的左上格会被当成左中格翻页。
      _tap = null;
      if (!claimed && input != null) {
        _actionDispatcher.dispatchInput(
          jsonEncode(input),
          bindings,
          fromKeyboard: false,
        );
      }
      return;
    }
    _tap = null;

    // 落点与尺码都取这次点击**自己**那一对（[ReaderTapSample]）：前者相对接收手势的
    // 那个盒子，后者是那个盒子量出来的尺寸。它们同一个坐标系，分区才分得对；
    // 换成 `details.globalPosition`（窗口坐标）会让分区整体平移「泳道左边缘」
    // 那么多，表现为泳道模式下**点哪儿都翻下一页**。
    ReaderGestureLogic.handleTap(
      actionController: actionController,
      context: context,
      sample: tap,
      dispatcher: _actionDispatcher,
      bindingsArrayJson: _runtimeBindings,
      onToggleMenu: readSetting.doubleTapOpenMenu
          ? () {
              final cubit = context.read<ReaderCubit>();
              if (cubit.state.isMenuVisible) {
                onToggleMenu();
              }
            }
          : onToggleMenu,
      onBeforePageTurn: restoreScaleForPageTurnAction,
    );
  }

  void _onDoubleTap() {
    if (!context.mounted) return;
    _tap = null;
    final bindings = _runtimeBindings;
    final details = _doubleTapDownDetails;
    final kind = _doubleTapKind;
    if (bindings != null &&
        details != null &&
        kind != null &&
        !_pointerBindings.claimed) {
      final input = {
        if (isBindingTouchPointer(kind)) ...{
          'device': InputDevice.touch,
          'gesture': 'double-tap',
          'fingers': 1,
        } else ...{
          'device': InputDevice.mouse,
          'action': 'double-click',
          'button': 0,
        },
        'area': ?_areaAt(details.localPosition),
      };
      if (_actionDispatcher.resolveInput(input, bindings) != null) {
        _actionDispatcher.dispatchInput(
          jsonEncode(input),
          bindings,
          fromKeyboard: false,
        );
        _doubleTapDownDetails = null;
        return;
      }
    }
    if (bindings != null && _pointerBindings.claimed) return;
    final readSetting = ref.readEffectiveReadSetting();
    if (readSetting.doubleTapZoom) {
      _onDoubleTapZoom();
      return;
    }
    if (readSetting.doubleTapOpenMenu) {
      _onDoubleTapOpenMenu();
    }
  }

  void _onDoubleTapOpenMenu() {
    onToggleMenu();
    _doubleTapDownDetails = null;
  }

  void _onDoubleTapZoom() {
    final details = _doubleTapDownDetails;
    if (details == null) return;

    if (resetViewerTransformIfNeeded()) {
      _doubleTapDownDetails = null;
      return;
    }

    final renderObject = context.findRenderObject();
    if (renderObject is! RenderBox || !renderObject.hasSize) {
      _doubleTapDownDetails = null;
      return;
    }

    // 以双击点为锚点放大，手感更自然。
    final localPosition = renderObject.globalToLocal(details.globalPosition);
    const targetScale = kDoubleTapZoomScale;
    final matrix = Matrix4.identity()
      ..translateByDouble(
        renderObject.size.width / 2 - localPosition.dx * targetScale,
        renderObject.size.height / 2 - localPosition.dy * targetScale,
        0,
        1,
      )
      ..scaleByDouble(targetScale, targetScale, 1, 1);

    transformationController.value = matrix;
    _updateMultiTouchScrollLock();
    _syncZoomDecodeState(immediate: true);
    _doubleTapDownDetails = null;
  }

  void _onPointerDown(PointerDownEvent event) {
    _radialOpeningPointer = event.pointer;
    _lastPointerGlobal = event.position;
    _pointerBindings.down(event, _areaAt(event.localPosition));

    if (!isBindingTouchPointer(event.kind)) return;
    _activeTouchPointers.add(event.pointer);
    final bindings = _runtimeBindings;
    _customTouchDrag =
        bindings != null &&
        ['left', 'right', 'up', 'down'].any(
          (direction) =>
              _actionDispatcher.resolveInput({
                'device': 'touch',
                'gesture': 'swipe-$direction',
                'fingers': _activeTouchPointers.length,
                'area': ?_areaAt(event.localPosition),
              }, bindings) !=
              null,
        );
    if (zoomedContinuousScrollActive) _zoomedScrollHandoff.cancel();
    _updateMultiTouchScrollLock();
  }

  void _onPointerUpOrCancel(PointerEvent event) {
    // 先转交再清：轮盘要用这个「唤出指针」认出这次抬起是不是它那一根。
    final forwarded = _forwardToRadialMenu(event);
    _radialOpeningPointer = null;
    if (event is PointerCancelEvent || forwarded || ReaderRadialMenu.isOpen) {
      // 轮盘接住了这次抬起，避免同时触发阅读器 click 绑定。
      _pointerBindings.cancel();
    } else if (event is PointerUpEvent) {
      _pointerBindings.up(event);
    }
    if (!isBindingTouchPointer(event.kind)) return;
    _activeTouchPointers.remove(event.pointer);
    if (_activeTouchPointers.isEmpty) _customTouchDrag = false;
    if (event is PointerCancelEvent) _zoomedScrollHandoff.cancel();
    _updateMultiTouchScrollLock();
  }

  double _trackpadPanAccumulator = 0;
  DateTime? _lastTrackpadWheelTime;

  /// 滚轮增量累加器与惯性吸收态（对齐 Ptilo `ComicWheelPageStepper` / `4bc8da324`）。
  /// 抑制 macOS 触控板惯性滚动与 MOS/LinearMouse 平滑插件余波，确保“拨一下只翻一页”。
  double _wheelScrollAccumulator = 0;
  DateTime? _lastWheelActionTime;
  String? _lastWheelActionDirection;
  DateTime? _lastWheelEventTime;
  double _lastWheelAbsDelta = 0;
  bool _wheelAbsorbingInertia = false;

  /// 滚轮动作触发的位移阈值（与触控板 24px 对齐）。
  static const double kWheelDeltaThreshold = 24.0;

  /// 同方向翻页冷却（280ms）与反向快速回翻短冷却（120ms）。
  static const Duration kWheelActionCooldown = Duration(milliseconds: 280);
  static const Duration kWheelReverseCooldown = Duration(milliseconds: 120);

  /// 手势间隙（超过 90ms 视作惯性结束）与完整手势超时（300ms）。
  static const Duration kWheelGestureGap = Duration(milliseconds: 90);
  static const Duration kWheelGestureTimeout = Duration(milliseconds: 300);

  bool _resolveWheelHit(double dy) {
    final bindings = _runtimeBindings;
    if (bindings == null) {
      final newCtrlPressed =
          HardwareKeyboard.instance.logicalKeysPressed.contains(
            LogicalKeyboardKey.controlLeft,
          ) ||
          HardwareKeyboard.instance.logicalKeysPressed.contains(
            LogicalKeyboardKey.controlRight,
          );
      final readMode = context.readEffectiveReadMode();
      return !newCtrlPressed && readMode != 0;
    }
    final invert = OperationBindingStore.wheelDirectionFollowsHand(
      context.read<GlobalSettingCubit>().state.operationBindingSetting,
    );
    final input = bindingWheelInput(dy, invert: invert);
    final contexts = [
      'reader',
      if (ActiveVideoScope.instance.hasTarget) 'video',
    ];
    return _actionDispatcher.resolveInput(
          input,
          bindings,
          contexts: contexts,
        ) !=
        null;
  }

  bool _dispatchWheelDelta(double dy, {PointerSignalEvent? signalEvent}) {
    if (!_isDesktopPlatform || dy == 0) return false;
    final bindings = _runtimeBindings;
    if (bindings == null) return false;
    // macOS 的系统「自然滚动」已经翻过一次 dy，所以方向词要不要按手推的方向算，
    // 三处采集口（这里、录制器、下面那条旧硬编码）必须读同一个判定。
    final invert = OperationBindingStore.wheelDirectionFollowsHand(
      context.read<GlobalSettingCubit>().state.operationBindingSetting,
    );
    final input = bindingWheelInput(dy, invert: invert);
    // 滚轮由命中测试送到阅读区，不依赖键盘焦点。右侧设置页可能把桥的上下文
    // 留在 panel；复用它会使 reader 绑定失配，必须按当前内容采集本次上下文。
    final contexts = [
      'reader',
      if (ActiveVideoScope.instance.hasTarget) 'video',
    ];
    final hit = _actionDispatcher.resolveInput(
      input,
      bindings,
      contexts: contexts,
    );
    if (hit == null) return false;
    // 现场诊断：滚轮增量在一根轴上，方向词（上/下）由平台给，左右开又只改画面的那一侧。
    // 「下滚到底命中了哪条动作、当时在第几页」这三件事只有在真机上对得上，出问题时看这一行。
    debugPrint(
      '滚轮 dy=${dy.round()}${invert ? '(取反)' : ''} → ${input['direction']} · '
      '${hit['action']} · '
      'slot=${readerCubit.state.currentSlot}/${readerCubit.state.totalSlots}',
    );
    final before = transformationController.value.clone();
    void execute() {
      transformationController.value = before;
      _actionDispatcher.dispatchInput(
        jsonEncode(input),
        bindings,
        fromKeyboard: false,
        contexts: contexts,
      );
    }

    if (signalEvent != null) {
      // InteractiveViewer 直接处理缩放信号；消费绑定输入时复原它的本次变换。
      GestureBinding.instance.pointerSignalResolver.register(signalEvent, (_) {
        execute();
      });
    } else {
      execute();
    }
    return true;
  }

  void _onPointerPanZoomStart(PointerPanZoomStartEvent event) {
    _trackpadPanAccumulator = 0;
    _lastTrackpadWheelTime = null;
  }

  void _onPointerPanZoomUpdate(PointerPanZoomUpdateEvent event) {
    if (!_isDesktopPlatform) return;
    final dy = event.panDelta.dy;
    if (dy == 0) return;
    if ((_trackpadPanAccumulator > 0 && dy < 0) ||
        (_trackpadPanAccumulator < 0 && dy > 0)) {
      _trackpadPanAccumulator = 0;
    }
    _trackpadPanAccumulator += dy;
    // 触控板滑动累计超过 24px 时触发一次滚轮动作并步进防抖
    if (_trackpadPanAccumulator.abs() >= 24) {
      final now = DateTime.now();
      if (_lastTrackpadWheelTime == null ||
          now.difference(_lastTrackpadWheelTime!).inMilliseconds >= 120) {
        final consumed = _dispatchWheelDelta(_trackpadPanAccumulator);
        if (consumed) {
          _lastTrackpadWheelTime = now;
        }
      }
      _trackpadPanAccumulator = 0;
    }
  }

  void _onPointerPanZoomEnd(PointerPanZoomEndEvent event) {
    _trackpadPanAccumulator = 0;
    _lastTrackpadWheelTime = null;
  }

  void _onPointerSignal(PointerSignalEvent event) {
    if (BindingPointerSignalGuard.isRejected(event)) {
      final before = transformationController.value.clone();
      BindingPointerSignalGuard.afterRejected(event, () {
        transformationController.value = before;
      });
      return;
    }
    if (event is! PointerScrollEvent || !_isDesktopPlatform) return;

    final rawDy = event.scrollDelta.dy;
    if (rawDy == 0) return;

    final isBound = _resolveWheelHit(rawDy);
    if (!isBound) {
      // 未被绑定的滚轮（如条漫模式原生 ListView 像素滚动、右侧面板等）：
      // 立即重置累加器，不拦截，透传给底层 Scrollable
      _wheelScrollAccumulator = 0;
      _lastWheelActionTime = null;
      _lastWheelActionDirection = null;

      final newCtrlPressed =
          HardwareKeyboard.instance.logicalKeysPressed.contains(
            LogicalKeyboardKey.controlLeft,
          ) ||
          HardwareKeyboard.instance.logicalKeysPressed.contains(
            LogicalKeyboardKey.controlRight,
          );

      if (_isCtrlPressed != newCtrlPressed) {
        _isCtrlPressed = newCtrlPressed;
        onRefreshState();
      }
      return;
    }

    final invert = OperationBindingStore.wheelDirectionFollowsHand(
      context.read<GlobalSettingCubit>().state.operationBindingSetting,
    );
    // 方向词只由 bindingWheelDirection 判定，不在外层再写一遍 invert/符号比较。
    final currentDirection = bindingWheelDirection(rawDy, invert: invert);
    final now = DateTime.now();

    final absDelta = rawDy.abs();
    final gapSinceLastEvent = _lastWheelEventTime == null
        ? kWheelGestureTimeout
        : now.difference(_lastWheelEventTime!);

    // 手势间隙超过 90ms 视作上一次惯性滚动结束；超过 300ms 彻底清理旧状态
    if (gapSinceLastEvent >= kWheelGestureGap) {
      _wheelScrollAccumulator = 0;
      _wheelAbsorbingInertia = false;
    }
    if (gapSinceLastEvent > kWheelGestureTimeout) {
      _lastWheelActionTime = null;
      _lastWheelActionDirection = null;
    }
    _lastWheelEventTime = now;

    // 1. 冷却检查：同向 280ms 强冷却，反向 120ms 快速回翻短冷却
    final isReverse =
        _lastWheelActionDirection != null &&
        _lastWheelActionDirection != currentDirection;
    final requiredCooldown = isReverse
        ? kWheelReverseCooldown
        : kWheelActionCooldown;
    if (_lastWheelActionTime != null &&
        now.difference(_lastWheelActionTime!) < requiredCooldown) {
      _lastWheelAbsDelta = absDelta;
      _wheelScrollAccumulator = 0;
      final before = transformationController.value.clone();
      GestureBinding.instance.pointerSignalResolver.register(event, (_) {
        transformationController.value = before;
      });
      return;
    }

    // 2. 惯性余波吸收：冷却结束后仍处于同向减速微步流时继续吞掉，仅当新冲量突增时解锁
    if (_wheelAbsorbingInertia &&
        !isReverse &&
        gapSinceLastEvent < kWheelGestureGap) {
      final isNewImpulse =
          absDelta > _lastWheelAbsDelta * 1.5 && absDelta >= 12.0;
      if (!isNewImpulse) {
        _lastWheelAbsDelta = absDelta;
        final before = transformationController.value.clone();
        GestureBinding.instance.pointerSignalResolver.register(event, (_) {
          transformationController.value = before;
        });
        return;
      }
      _wheelAbsorbingInertia = false;
      _wheelScrollAccumulator = 0;
    }

    if (isReverse ||
        (_wheelScrollAccumulator > 0 && rawDy < 0) ||
        (_wheelScrollAccumulator < 0 && rawDy > 0)) {
      _wheelScrollAccumulator = 0;
    }

    _wheelScrollAccumulator += rawDy;
    _lastWheelAbsDelta = absDelta;

    // 3. 达到阈值才触发一次动作并进入惯性吸收态
    if (_wheelScrollAccumulator.abs() >= kWheelDeltaThreshold) {
      final effectiveDy = _wheelScrollAccumulator;
      _wheelScrollAccumulator = 0;
      _wheelAbsorbingInertia = true;

      if (_runtimeBindings != null) {
        if (_dispatchWheelDelta(effectiveDy, signalEvent: event)) {
          _lastWheelActionTime = now;
          _lastWheelActionDirection = currentDirection;
          return;
        }
      } else {
        final before = transformationController.value.clone();
        GestureBinding.instance.pointerSignalResolver.register(event, (_) {
          transformationController.value = before;
        });
        _lastWheelActionTime = now;
        final effectiveDirection = bindingWheelDirection(
          effectiveDy,
          invert: invert,
        );
        _lastWheelActionDirection = effectiveDirection;
        if (effectiveDirection == 'down') {
          actionController.onPageActionNext();
        } else {
          actionController.onPageActionPrev();
        }
        return;
      }
    } else {
      // 4. 尚未达到阈值的微步平滑包：命中绑定时先在 resolver 登记防止被底层缩放篡夺
      final before = transformationController.value.clone();
      GestureBinding.instance.pointerSignalResolver.register(event, (_) {
        transformationController.value = before;
      });
      return;
    }
  }

  void _onTransformationChanged() {
    _updateMultiTouchScrollLock();
    _syncZoomDecodeState();
  }

  void _syncZoomDecodeState({bool immediate = false}) {
    final currentScale = transformationController.value.getMaxScaleOnAxis();
    if (currentScale <= kScaleLockThreshold) {
      _zoomDecodeDebounceTimer?.cancel();
      readerCubit.updateIsZoomed(false);
      return;
    }
    if (currentScale <= kZoomDecodeThreshold) {
      return;
    }
    if (immediate) {
      _zoomDecodeDebounceTimer?.cancel();
      readerCubit.updateIsZoomed(true);
      return;
    }
    // 捏合或滚轮缩放途中先防抖，停手或稳定后再触发原图解码，避免手势卡顿。
    _zoomDecodeDebounceTimer?.cancel();
    _zoomDecodeDebounceTimer = Timer(const Duration(milliseconds: 120), () {
      if (!context.mounted) return;
      final scale = transformationController.value.getMaxScaleOnAxis();
      if (scale > kZoomDecodeThreshold) {
        readerCubit.updateIsZoomed(true);
      }
    });
  }

  // 多指触控或放大状态下锁定滚动，减少与翻页手势互相干扰。
  void _updateMultiTouchScrollLock() {
    final currentScale = transformationController.value.getMaxScaleOnAxis();
    final shouldLock =
        _customTouchDrag ||
        _activeTouchPointers.length >= 2 ||
        currentScale > kScaleLockThreshold;
    if (isScrollLockedByMultiTouch() == shouldLock || !context.mounted) return;
    onUpdateScrollLock(shouldLock);
  }

  /// 翻页前统一归位缩放与位移，避免跨页后仍停留在局部放大状态。
  bool resetViewerTransformIfNeeded() {
    _zoomedScrollHandoff.cancel();
    final matrix = transformationController.value;
    final scale = matrix.getMaxScaleOnAxis();
    final tx = matrix.storage[12].abs();
    final ty = matrix.storage[13].abs();
    final shouldReset = scale > kScaleLockThreshold || tx > 0.5 || ty > 0.5;
    if (!shouldReset) return false;

    transformationController.value = Matrix4.identity();
    _activeTouchPointers.clear();
    _updateMultiTouchScrollLock();
    return true;
  }

  /// 供 [ReaderActionController] 翻页前调用。
  bool restoreScaleBeforeTurnPage(bool _) {
    resetViewerTransformIfNeeded();
    return false;
  }

  /// 供 State 在点击翻页前调用。
  void restoreScaleForPageTurnAction() {
    resetViewerTransformIfNeeded();
  }

  /// 供 State 在拖拽翻页前调用。
  void restoreScaleForPageDrag() {
    resetViewerTransformIfNeeded();
  }
}
