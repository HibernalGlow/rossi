import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/provider/comic_read_preference_provider.dart';
import 'package:zephyr/page/comic_read/controller/reader_action_controller.dart';
import 'package:zephyr/page/comic_read/cubit/reader_cubit.dart';
import 'package:zephyr/page/comic_read/method/key.dart';
import 'package:zephyr/page/comic_read/method/reader_gesture_logic.dart';
import 'package:zephyr/page/comic_read/method/zoomed_scroll_handoff.dart';
import 'package:zephyr/page/comic_read/widgets/layout/read_layout.dart';
import 'package:zephyr/util/platform/platform_compat.dart';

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
  final Future<void> Function() _onToggleDesktopFullscreen;
  final VoidCallback onRefreshState;
  final bool Function() isScrollLockedByMultiTouch;
  final void Function(bool locked) onUpdateScrollLock;
  final Widget Function(bool enableDoublePage) buildColumnMode;
  final Widget Function() buildRowMode;

  final FocusNode focusNode = FocusNode();
  final Set<int> _activeTouchPointers = <int>{};

  TapDownDetails? _tapDownDetails;
  TapDownDetails? _doubleTapDownDetails;
  bool _isCtrlPressed = false;
  Timer? _zoomDecodeDebounceTimer;

  bool get _isDesktopPlatform =>
      !kIsWeb &&
      (BreezePlatform.isWindows ||
          BreezePlatform.isLinux ||
          BreezePlatform.isMacOS);

  void setActionController(ReaderActionController controller) {
    actionController = controller;
  }

  void init() {
    transformationController.addListener(_onTransformationChanged);
  }

  void dispose() {
    _zoomDecodeDebounceTimer?.cancel();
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
    final isDoubleTapActionEnabled =
        readSetting.doubleTapZoom || readSetting.doubleTapOpenMenu;
    final continuousScroll = zoomedContinuousScrollActive;

    return Focus(
      focusNode: focusNode,
      autofocus: true,
      onKeyEvent: _onKeyEvent,
      child: Listener(
        onPointerDown: _onPointerDown,
        onPointerUp: _onPointerUpOrCancel,
        onPointerCancel: _onPointerUpOrCancel,
        onPointerSignal: _onPointerSignal,
        child: GestureDetector(
          onTap: _onTap,
          onTapDown: (details) => _tapDownDetails = details,
          onDoubleTapDown: isDoubleTapActionEnabled
              ? (details) => _doubleTapDownDetails = details
              : null,
          onDoubleTap: isDoubleTapActionEnabled ? _onDoubleTap : null,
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
                ? (_) => _zoomedScrollHandoff.start(transformationController)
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
        ),
      ),
    );
  }

  KeyEventResult _onKeyEvent(FocusNode node, KeyEvent event) {
    if (event is KeyDownEvent && event.logicalKey == LogicalKeyboardKey.f11) {
      unawaited(_onToggleDesktopFullscreen());
      return KeyEventResult.handled;
    }
    final handled = handleGlobalKeyEvent(
      event,
      actionController,
      reverseHorizontal: ref
          .readEffectiveReadSetting()
          .reverseHorizontalPageTurn,
    );
    return handled ? KeyEventResult.handled : KeyEventResult.ignored;
  }

  Future<void> _onTap() async {
    // 延迟一帧处理，减少单击和双击的手势竞争。
    await Future.delayed(Duration.zero);
    if (_tapDownDetails == null || !context.mounted) return;

    final readSetting = ref.readEffectiveReadSetting();
    ReaderGestureLogic.handleTap(
      actionController: actionController,
      controller: pageController,
      context: context,
      readSetting: readSetting,
      details: _tapDownDetails!,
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
    _tapDownDetails = null;
  }

  void _onDoubleTap() {
    if (!context.mounted) return;
    _tapDownDetails = null;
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
    if (!_isTouchPointer(event.kind)) return;
    _activeTouchPointers.add(event.pointer);
    if (zoomedContinuousScrollActive) _zoomedScrollHandoff.cancel();
    _updateMultiTouchScrollLock();
  }

  void _onPointerUpOrCancel(PointerEvent event) {
    if (!_isTouchPointer(event.kind)) return;
    _activeTouchPointers.remove(event.pointer);
    if (event is PointerCancelEvent) _zoomedScrollHandoff.cancel();
    _updateMultiTouchScrollLock();
  }

  bool _isTouchPointer(PointerDeviceKind kind) {
    return kind == PointerDeviceKind.touch ||
        kind == PointerDeviceKind.stylus ||
        kind == PointerDeviceKind.invertedStylus;
  }

  void _onPointerSignal(PointerSignalEvent event) {
    if (event is! PointerScrollEvent || !_isDesktopPlatform) return;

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

    final readMode = ref.readEffectiveReadMode();
    if (!newCtrlPressed && readMode != 0) {
      if (event.scrollDelta.dy > 0) {
        actionController.onPageActionNext();
      } else if (event.scrollDelta.dy < 0) {
        actionController.onPageActionPrev();
      }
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
        _activeTouchPointers.length >= 2 || currentScale > kScaleLockThreshold;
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
