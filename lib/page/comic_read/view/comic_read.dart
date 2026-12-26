import 'package:zephyr/video/view/rossi_reader_video_navigation.dart';

import 'dart:async';
import 'dart:io';

import 'package:auto_route/auto_route.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zephyr/provider/comic_read_preference_provider.dart'
    hide ComicReadPreferenceService, ComicReadPreferenceState;
import 'package:zephyr/provider/global_setting_provider.dart';
import 'package:zephyr/util/platform/platform_compat.dart';
import 'package:scrollview_observer/scrollview_observer.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/cubit/comic_read_preference_cubit.dart';
import 'package:zephyr/cubit/string_select.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/main.dart';
import 'package:zephyr/page/comic_read/comic_read.dart';
import 'package:zephyr/page/comic_read/cubit/image_size_cubit.dart';
import 'package:zephyr/page/comic_read/cubit/reader_cubit.dart';
import 'package:zephyr/page/comic_read/cubit/reader_page_order_cubit.dart';
import 'package:zephyr/page/comic_read/cubit/reader_presentation_cubit.dart';
import 'package:zephyr/page/comic_read/cubit/reader_seamless_cubit.dart';
import 'package:zephyr/page/comic_read/cubit/reader_seamless_state.dart';
import 'package:zephyr/page/comic_read/controller/reader_image_prefetch_controller.dart';
import 'package:zephyr/page/comic_read/controller/reader_orientation_controller.dart';
import 'package:zephyr/page/comic_read/controller/reader_slideshow_controller.dart';
import 'package:zephyr/page/comic_read/cubit/reader_state.dart';
import 'package:zephyr/page/comic_read/model/normal_comic_ep_info.dart';
import 'package:zephyr/page/comic_read/model/reader_jump_history.dart';
import 'package:zephyr/page/comic_read/model/reader_page_order.dart';
import 'package:zephyr/page/comic_read/model/reader_slideshow.dart';
import 'package:zephyr/page/comic_read/widgets/overlay/reader_slideshow_progress.dart';
import 'package:zephyr/page/comic_read/widgets/magnifier/reader_magnifier_layer.dart';
import 'package:zephyr/page/comic_read/widgets/magnifier/reader_magnifier_source.dart';
import 'package:zephyr/page/comic_read/type/chapter_extern.dart';
import 'package:zephyr/page/comic_read/widgets/reader_auto_translate_page.dart';
import 'package:zephyr/page/comic_read/widgets/modes/read_mode_utils.dart';
import 'package:zephyr/platform/eink/eink_refresh.dart';
import 'package:zephyr/service/download/reader_activity_gate.dart';
import 'package:zephyr/util/context/context_extensions.dart';
import 'package:zephyr/util/device/responsive.dart';
import 'package:zephyr/type/enum.dart';
import 'package:zephyr/workspace/widgets/reader/workspace_reader_fullscreen_scope.dart';
import 'package:zephyr/icons/icons.dart';
import 'package:venire_design_system/icons.dart';
import 'package:zephyr/util/input/reader_input_bridge.dart';
import 'package:zephyr/page/comic_read/widgets/dialogs/button_dialog.dart';
import 'package:zephyr/network/http/picture/picture.dart';
import 'package:zephyr/reader/online_translated_page_track.dart';
import 'package:zephyr/service/reader/reader_chapter_jump_preference.dart';
import 'package:zephyr/service/reader/reader_session_coordinator.dart';
import 'package:zephyr/widgets/picture_bloc/models/picture_info.dart';
import 'package:zephyr/service/reader/switch_toast_service.dart';
import 'package:zephyr/service/reader/external_reader_chapters.dart';
import 'package:zephyr/service/reader/external_reader_media.dart';
import 'package:zephyr/service/reader/local_book_navigation_controller.dart';
import 'package:zephyr/service/reader/shelf_book_navigation.dart';
import 'package:zephyr/util/comic/comic_quick_read.dart';
import 'package:zephyr/config/router/router.gr.dart';
import 'package:zephyr/widgets/toast.dart';
import 'package:zephyr/workspace/model/workspace_reader_target.dart';
import 'package:zephyr/workspace/router/workspace_navigation_bridge.dart';

import 'package:zephyr/page/comic_read/widgets/settings/rossi_reader_quick_tuning_drawer.dart';
import 'package:zephyr/page/comic_read/widgets/settings/rossi_reader_super_resolution_drawer.dart';
import 'package:venire_design_system/venire_design_system.dart'
    show
        M3ELoadingIndicator,
        VenireAdaptiveSheet,
        VenireNonModalSideDrawer,
        VenireNonModalSideDrawerVariant;

// 自动阅读相关：计时器、暂停/继续、悬浮按钮。
part 'parts/comic_read_auto_read_part.dart';
// 幻灯片放映：整页驻留计时、结束策略、暂停/继续与屏上回读。
part 'parts/comic_read_slideshow_part.dart';
// 放大镜：取样窗口（谁报告当前页、谁跟随指针）。
part 'parts/comic_read_magnifier_part.dart';
// 页面排序：把当前章的显示顺序交给会话中枢。
part 'parts/comic_read_page_order_part.dart';
// 初始化与释放：控制器、订阅、历史记录、启动收尾。
part 'parts/comic_read_init_part.dart';
// 交互相关：手势、缩放、指针事件、阅读模式容器。
part 'parts/comic_read_interaction_part.dart';
// 墨水屏相关：整屏刷新按钮与按页数自动刷新。
part 'parts/comic_read_eink_part.dart';
// 系统 UI 与音量键拦截相关。
part 'parts/comic_read_system_ui_part.dart';
// 页面拼装与历史定位相关。
part 'parts/comic_read_view_part.dart';
part 'parts/comic_read_external_chapters_part.dart';

enum _ReaderSideDrawerKind { quickTuning, superResolution }

@RoutePage()
class ComicReadPage extends StatelessWidget {
  final String comicId;
  final int order;
  final String chapterId;
  final String requestId;
  final String storageChapterId;
  final String logicalKey;
  final ChapterExtern chapterExtern;
  final int epsNumber;
  final String from;
  final ComicEntryType type;
  final dynamic comicInfo;
  final StringSelectCubit stringSelectCubit;

  const ComicReadPage({
    super.key,
    required this.comicId,
    required this.order,
    this.chapterId = '',
    this.requestId = '',
    this.storageChapterId = '',
    this.logicalKey = '',
    this.chapterExtern = const <String, dynamic>{},
    required this.epsNumber,
    required this.from,
    required this.stringSelectCubit,
    required this.type,
    required this.comicInfo,
  });

  @override
  Widget build(BuildContext context) {
    if (comicInfo case final ExternalReaderChapterCollection collection) {
      return _ExternalReaderChapterHost(
        key: ObjectKey(collection),
        collection: collection,
        stringSelectCubit: stringSelectCubit,
      );
    }
    return MultiBlocProvider(
      providers: [
        BlocProvider(
          create: (_) => PageBloc()
            ..add(
              PageEvent(
                comicId,
                order,
                chapterId,
                requestId,
                storageChapterId,
                logicalKey,
                chapterExtern,
                from,
                type,
                comicInfo: comicInfo,
              ),
            ),
        ),
        BlocProvider.value(value: stringSelectCubit),
        BlocProvider(create: (_) => ReaderCubit()),
        // 顶栏缩放/旋转面板的会话状态：一个 route 一份，换书换章即归零
        // （手动缩放与手动旋转刻意不落盘，见 `ReaderPresentationCubit`）。
        BlocProvider(
          create: (context) => ReaderPresentationCubit(
            settings: context.read<GlobalSettingCubit>(),
          ),
        ),
        // 手动页序那一档的排列。与上面同一个口径：只活在本次阅读会话里，
        // 换书换章归零（写在页表下标上的排列存盘就是在埋一颗雷）。
        BlocProvider(create: (_) => ReaderPageOrderCubit()),
        BlocProvider(
          create: (context) => ReaderSeamlessCubit(
            comicId: comicId,
            from: from,
            type: type,
            comicInfo: comicInfo,
            initialOrder: order,
            // 页面排序：档位在读设置里、手动排列在上面那个 cubit 里，
            // 到条目构建这一步只压成「这一章按什么顺序铺」这一个函数 ——
            // 无缝那侧不需要知道这两个来源，也不该知道。
            pageOrderResolver: (chapterId, docs) {
              return context.read<ReaderPageOrderCubit>().resolveOrder(
                chapterId: chapterId,
                mode: context
                    .read<GlobalSettingCubit>()
                    .state
                    .readSetting
                    .readerPageOrderMode,
                docs: docs,
              );
            },
          ),
        ),
      ],
      // 「翻到新的一页自动译」的执行端。它没有 UI，只能住在这种与正文同生同死的
      // 位置：放进上下栏里就会跟着栏一起被揭示掉，自动档于是时灵时不灵。
      child: ReaderAutoTranslatePage(
        child: _ComicReadPage(
          comicId: comicId,
          order: order,
          chapterId: chapterId,
          requestId: requestId,
          storageChapterId: storageChapterId,
          logicalKey: logicalKey,
          chapterExtern: chapterExtern,
          epsNumber: epsNumber,
          from: from,
          type: type,
          comicInfo: comicInfo,
        ),
      ),
    );
  }
}

class _ComicReadPage extends ConsumerStatefulWidget {
  final String comicId;
  final int order;
  final String chapterId;
  final String requestId;
  final String storageChapterId;
  final String logicalKey;
  final ChapterExtern chapterExtern;
  final int epsNumber; // 这个的意思是一共有多少章
  final String from;
  final ComicEntryType type;
  final dynamic comicInfo;

  const _ComicReadPage({
    required this.comicId,
    required this.order,
    this.chapterId = '',
    this.requestId = '',
    this.storageChapterId = '',
    this.logicalKey = '',
    this.chapterExtern = const <String, dynamic>{},
    required this.epsNumber,
    required this.from,
    required this.type,
    required this.comicInfo,
  });

  @override
  ConsumerState<_ComicReadPage> createState() => _ComicReadPageState();
}

class _ComicReadPageState extends ConsumerState<_ComicReadPage>
    with WidgetsBindingObserver {
  dynamic get comicInfo => widget.comicInfo;
  String get comicId => widget.comicId;

  late final ComicEntryType _type;
  late bool isSkipped = false; // 是否跳转过
  final _pageController = PageController(initialPage: 0); // 横版阅读器
  late JumpChapter _jumpChapter; // 用来跳转章节的通用类
  late final ReaderActionController _actionController; // 统一动作控制器
  late final ReaderVolumeController _volumeController; // 音量键翻页控制器
  late final ReaderHistoryController _historyController; // 历史记录控制器
  late final ReaderAutoReadController _autoReadController; // 自动阅读控制器

  /// 幻灯片放映控制器。与自动滚屏**各一张表**：一个是连续滚动、一个是整页驻留，
  /// 共用一张表会让「改放映间隔」连带把滚屏节奏改掉。
  late final ReaderSlideshowController _slideshowController =
      ReaderSlideshowController();

  /// 放大镜的取样窗口（当前页落位 + 那一份位图）。
  ///
  /// 一个 route 一份，换书即换一份：它存的是**这一本的某一页**的像素，
  /// 放进全局单例会串到下一本书的第一页上。
  final ReaderMagnifierSource _magnifierSource = ReaderMagnifierSource();

  /// 会话级非连续跳转历史栈（仅内存存活，不写持久化存储）。
  final ReaderJumpHistory _jumpHistory = ReaderJumpHistory();
  late final ReaderSystemUiController _systemUiController; // 系统 UI 控制器
  late final ReaderLifecycleController _lifecycleController; // 生命周期控制器
  late final ReaderOrientationController _orientationController;
  late final ReaderInputController _inputController; // 输入控制器
  LocalBookNavigationController? _bookNavigation;
  ShelfBookNavigationController? _shelfBookNavigation;
  final _externalMediaSessionLeaseOwner =
      ExternalReaderMediaSessionLeaseOwner();

  /// 登记到 [ReaderInputBridge] 的按键处理器。留住**同一个 tear-off**，
  /// 注销时才能对上（`detach` 用 `identical` 判定）。
  KeyEventResult Function(KeyEvent event)? _readerKeyDispatch;
  final _imagePrefetchController = ReaderImagePrefetchController();
  NormalComicEpInfo epInfo = NormalComicEpInfo(); // 通用漫画章节信息
  NormalComicEpInfo _initialEpInfo = NormalComicEpInfo();
  late final ListObserverController observerController; // 列表观察控制器
  final scrollController = ScrollController(); // 列表滚动控制器
  BuildContext? _imageSizeContext;
  final TransformationController _transformationController =
      TransformationController();
  ProviderSubscription<bool>? _volumeKeyPageTurnSubscription;
  ProviderSubscription<bool?>? _perComicVolumeKeySubscription;
  ProviderSubscription<bool>? _showStatusBarSubscription;
  ProviderSubscription<bool?>? _perComicShowStatusBarSubscription;
  ProviderSubscription<bool>? _autoDoublePageSubscription;
  ProviderSubscription<GlobalSettingState>? _effectiveGlobalSettingSubscription;
  ProviderSubscription<({ReadSettingState setting, Set<String> keys})?>?
  _effectivePerComicSettingSubscription;
  StreamSubscription<ReaderState>? _einkRefreshSubscription;
  ReadSettingState? _lastEffectiveReadSetting;
  bool _suppressViewportSlotSync = false;
  int _slotSyncGeneration = 0;
  bool _lastLandscape = false;
  ReadSettingState? _lastPairingSetting;
  int _einkLastSlot = -1;
  int _einkTurnCount = 0;
  bool _isScrollLockedByMultiTouch = false;
  bool _isUserScrollActive = false; // 用户是否正在拖拽/惯性滚动列表
  bool _isChapterSwitching = false;
  _ReaderSideDrawerKind? _activeSideDrawer;
  bool get _quickTuningDrawerOpen =>
      _activeSideDrawer == _ReaderSideDrawerKind.quickTuning;
  bool get _upscaleDrawerOpen =>
      _activeSideDrawer == _ReaderSideDrawerKind.superResolution;
  bool get _isHistory =>
      _type == ComicEntryType.history ||
      _type == ComicEntryType.historyAndDownload;

  @override
  void initState() {
    super.initState();
    ReaderActivityGate.instance.enterReader();
    observerController = ListObserverController(controller: scrollController);
    _type = widget.type;
    unawaited(
      _replaceExternalMediaSessionLease(
        ExternalReaderMediaRegistry.instance
            .lookup(widget.from, widget.comicId)
            ?.createSessionLease(),
      ),
    );
    // 绑定本漫独立阅读设置（仅 readMode），供有效值计算使用。
    ref
        .read(comicReadPreferenceNotifierProvider.notifier)
        .bind(widget.from, widget.comicId);

    _lastLandscape = isLandscapeWithOutContext();
    _syncAutoDoublePageOnEntry();

    _initAutoReadController();
    _initSystemUiController();
    _initHistoryController();
    _initVolumeController();
    _initLifecycleController();
    _orientationController = ReaderOrientationController();
    _initBookNavigation();
    _initInputController();
    _initActionController();
    _setVolumeControllerAction();
    _inputController.setActionController(_actionController);
    _inputController.init();
    // 把**同一个**按键处理器登记到应用级桥：焦点离开阅读器子树时（例如打开阅读
    // 设置面板，模态路由会把主焦点拿走），由工作台按「阅读器上下文优先」把冒泡上来的
    // 按键转交回来 —— 否则左右键会落到 WidgetsApp 默认的方向焦点遍历上，表现为
    // 「按键被设置面板吃掉」。见 `ReaderInputBridge`。
    _readerKeyDispatch = _inputController.handleKeyEvent;
    ReaderInputBridge.instance.attach(_readerKeyDispatch!);
    _initVolumeKeyPageTurnSubscription();
    _initShowStatusBarSubscription();
    _initAutoDoublePageSubscription();
    _initEffectiveReadSettingSubscription();
    _initEinkAutoRefresh();

    WidgetsBinding.instance.addObserver(this);
    _lifecycleController.init();
    unawaited(
      _orientationController.setLandscape(
        ref.read(globalSettingNotifierProvider).readSetting.landscapeReader,
      ),
    );
    _initJumpChapter(context.read<ReaderCubit>().state.isMenuVisible);
  }

  @override
  void didUpdateWidget(covariant _ComicReadPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.from != widget.from || oldWidget.comicId != widget.comicId) {
      unawaited(
        _replaceExternalMediaSessionLease(
          ExternalReaderMediaRegistry.instance
              .lookup(widget.from, widget.comicId)
              ?.createSessionLease(),
        ),
      );
      ref
          .read(comicReadPreferenceNotifierProvider.notifier)
          .bind(widget.from, widget.comicId);
    }
  }

  @override
  void dispose() {
    ReaderActivityGate.instance.exitReader();
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_closeExternalMediaSession());
    unawaited(_lifecycleController.dispose());
    _volumeKeyPageTurnSubscription?.close();
    final readerKeyDispatch = _readerKeyDispatch;
    if (readerKeyDispatch != null) {
      ReaderInputBridge.instance.detach(readerKeyDispatch);
    }
    _perComicVolumeKeySubscription?.close();
    _showStatusBarSubscription?.close();
    _perComicShowStatusBarSubscription?.close();
    _autoDoublePageSubscription?.close();
    _effectiveGlobalSettingSubscription?.close();
    _effectivePerComicSettingSubscription?.close();
    _einkRefreshSubscription?.cancel();
    _inputController.dispose();
    _bookNavigation?.dispose();
    _shelfBookNavigation?.dispose();
    _imagePrefetchController.dispose();
    _volumeController.dispose();
    _slideshowController.dispose();
    _magnifierSource.dispose();
    _pageController.dispose();
    scrollController.dispose();
    _transformationController.dispose();
    unawaited(_orientationController.restoreSystemOrientation());
    if (isLocalComicSource(widget.from, comicId)) {
      unawaited(LocalReadSession.instance.dispose(expectedPath: comicId));
    }
    ReaderSessionCoordinator.instance.detachSession(comicId);
    try {
      ref.read(comicReadPreferenceNotifierProvider.notifier).unbind();
    } catch (_) {}
    super.dispose();
  }

  Future<void> _replaceExternalMediaSessionLease(
    ExternalReaderMediaSessionLease? lease,
  ) async {
    try {
      await _externalMediaSessionLeaseOwner.replace(lease);
    } catch (_) {
      // 来源资源清理失败不得阻止 Rossi Reader 页面卸载。
    }
  }

  Future<void> _closeExternalMediaSession() async {
    try {
      await _externalMediaSessionLeaseOwner.close();
    } catch (_) {
      // 来源资源清理失败不得阻止 Rossi Reader 页面卸载。
    }
  }

  void _setReaderLandscape(bool enabled) {
    unawaited(_orientationController.setLandscape(enabled));
  }

  void _openUpscaleQuickPanel() {
    if (MediaQuery.sizeOf(context).width < 600) {
      unawaited(
        VenireAdaptiveSheet.show<void>(
          context: context,
          builder: (sheetCtx, _) => SizedBox(
            height: MediaQuery.sizeOf(context).height * 0.78,
            child: RossiReaderSuperResolutionDrawer(
              onClose: () => Navigator.of(sheetCtx).pop(),
            ),
          ),
        ),
      );
      return;
    }
    _refreshState(() {
      _activeSideDrawer = _upscaleDrawerOpen
          ? null
          : _ReaderSideDrawerKind.superResolution;
    });
  }

  @override
  Widget build(BuildContext context) => ReaderMagnifierScope(
    // 必须是正文的祖先：每一页落位之后自己报告「这一页画在哪、像素从哪取」
    // （见 `ReadImageWidget._reportMagnifierPage`），而覆盖层在同一个 Stack 里读它。
    source: _magnifierSource,
    child: Scaffold(
      // 阅读器根背景显式设成「阅读背景色」，不留给主题默认值。
      //
      // 主题默认在浅色模式下就是白的，而页面区域的各层（slot / 占位 / 位图 / 纹理）
      // 在切页那一两帧里完全可能什么都没画上去 —— 漏出来的正是这层底色。
      // 设成阅读背景色之后，即使漏，漏出来的也是用户本来就该看到的颜色，
      // 而不是一道白闪。
      backgroundColor: context.select(
        (GlobalSettingCubit c) => c.state.readSetting
            .resolveReaderBackgroundColor(Theme.of(context).brightness),
      ),
      body: BlocListener<ReaderSeamlessCubit, ReaderSeamlessState>(
        listener: (context, seamlessState) {
          final order = seamlessState.currentChapterOrder;
          if (order != null && order != _jumpChapter.order) {
            _syncJumpChapterState(order: order);
          }
          // 章节加载/卸载会改变总槽位和条目，触发重建以同步 ReaderCubit.totalSlots。
          final totalSlots = context
              .read<ReaderSeamlessCubit>()
              .resolveTotalSlots(
                context.read<GlobalSettingCubit>().state.readSetting,
              );
          final currentSlot = context.read<ReaderCubit>().state.currentSlot;
          ReaderSessionCoordinator.instance.updateProgress(
            currentSlot: currentSlot,
            totalSlots: totalSlots,
          );
          setState(() {});
        },
        child: BlocBuilder<PageBloc, PageState>(
          builder: (context, state) {
            switch (state.status) {
              case PageStatus.initial:
                return const Center(child: M3ELoadingIndicator());
              case PageStatus.failure:
                return ComicErrorWidget(
                  state: state,
                  event: PageEvent(
                    comicId,
                    widget.order,
                    widget.chapterId,
                    widget.requestId,
                    widget.storageChapterId,
                    widget.logicalKey,
                    widget.chapterExtern,
                    widget.from,
                    widget.type,
                    comicInfo: comicInfo,
                  ),
                );
              case PageStatus.success:
                if (!_lifecycleController.hasBootstrappedReadState) {
                  _lifecycleController.markReadStateBootstrapped();
                  epInfo = state.epInfo!;
                  _initialEpInfo = state.epInfo!;
                  final readSetting = ref.readEffectiveReadSetting();
                  context.read<ReaderSeamlessCubit>().bootstrap(
                    epInfo,
                    widget.order,
                    readSetting,
                  );
                }
                return RossiReaderVideoNavigation(
                  toggleFullscreen: _isDesktopPlatform
                      ? () =>
                            unawaited(_inputController.toggleReaderFullscreen())
                      : null,
                  openLocalPage: (pageIndex) {
                    final seamless = context.read<ReaderSeamlessCubit>();
                    final slot = seamless.globalSlotForImagePage(
                      chapterOrder:
                          seamless.state.currentChapterOrder ?? widget.order,
                      chapterPageIndex: pageIndex,
                      readSetting: ref.readEffectiveReadSetting(),
                    );
                    if (slot != null) unawaited(_jumpToGlobalSlot(slot));
                  },
                  child: VenireNonModalSideDrawer(
                    key: const ValueKey('rossi_reader_quick_tuning_drawer'),
                    isOpen: _activeSideDrawer != null,
                    drawerWidth: _upscaleDrawerOpen ? 360 : null,
                    variant: VenireNonModalSideDrawerVariant.landscapeSplit,
                    onDismiss: () =>
                        _refreshState(() => _activeSideDrawer = null),
                    drawer: _upscaleDrawerOpen
                        ? RossiReaderSuperResolutionDrawer(
                            onClose: () =>
                                _refreshState(() => _activeSideDrawer = null),
                          )
                        : RossiReaderQuickTuningDrawer(
                            onClose: () =>
                                _refreshState(() => _activeSideDrawer = null),
                          ),
                    child: ComicReadSuccessWidget(
                    comicId: comicId,
                    from: widget.from,
                    epInfo: _initialEpInfo,
                    chapterOrder: widget.order,
                    resolveTotalSlots: (readSetting) => context
                        .read<ReaderSeamlessCubit>()
                        .resolveTotalSlots(readSetting),
                    buildInteractiveViewer: (_) =>
                        _inputController.buildInteractiveViewer(),
                    buildPageCount: (_) => _pageCountWidget(),
                    buildProgressBar: (_) => _readerProgressBarWidget(),
                    buildAppBar: (_) => _comicReadAppBar(),
                    buildBottom: (innerContext) => _bottomWidget(innerContext),
                    buildAutoReadControl: (_) => _autoReadControlWidget(),
                    buildEinkControl: (_) => _einkRefreshControlWidget(),
                    buildSlideshowControl: (innerContext) =>
                        _slideshowControlWidget(innerContext),
                    buildMagnifierLayer: (innerContext) =>
                        _magnifierLayerWidget(innerContext),
                    onReady: (innerContext, readSetting, readMode) {
                      // 单/双页、首页留白刚被切换过：把位置按「同一张图」对齐，
                      // 别让它停在旧槽位号上（那是「页数跳回开头」的另一半原因，
                      // 另一半见 chrome 里那些被删掉的 `changePageIndex(0)`）。
                      _syncPairingLayoutChange(readSetting);
                      _syncAutoRead(
                        readSetting: readSetting,
                        readMode: readMode,
                      );
                      _syncSlideshow(
                        readSetting: readSetting,
                        readMode: readMode,
                      );
                      _publishPageOrder(readSetting);
                      _prefetchImagesAroundSlot(
                        context.read<ReaderCubit>().state.currentSlot,
                        readSetting,
                      );
                      _imageSizeContext = innerContext;
                      _historyController.markLoaded();
                      unawaited(
                        _historyController.handleHistoryScroll(innerContext),
                      );

                      final readerCubit = context.read<ReaderCubit>();
                      final seamlessCubit = context.read<ReaderSeamlessCubit>();
                      final totalSlots = seamlessCubit.resolveTotalSlots(
                        readSetting,
                      );
                      ReaderSessionCoordinator.instance.attachSession(
                        comicId: comicId,
                        from: widget.from,
                        title: epInfo.epName,
                        epInfo: epInfo,
                        localSource: LocalReadSession.instance.currentSource,
                        currentSlot: readerCubit.state.currentSlot,
                        totalSlots: totalSlots,
                        jumpToSlot: (slot) => _jumpToGlobalSlot(slot),
                      );
                      _syncOnlineTranslatedTrack();
                    },
                  ),
                ),
                );
            }
          },
        ),
      ),
    ),
  );

  /// 为在线漫画（Rossi 插件源与 Ptilo 外部画廊）注册当前章节的总页数与按页拉图解析器，
  /// 使整章预翻译与自动向后预热可在未翻到该页前提前获取本地缓存原图。
  void _syncOnlineTranslatedTrack() {
    if (isLocalComicSource(widget.from, comicId)) return;
    final docs = epInfo.docs;
    if (docs.isEmpty) return;
    final chapterId = epInfo.epId.isNotEmpty ? epInfo.epId : widget.chapterId;
    final first = docs.first;
    final firstStorageId = first.storageChapterId.trim().isNotEmpty
        ? first.storageChapterId.trim()
        : widget.storageChapterId;
    final scope = onlineTranslatedPageScope(
      PictureInfo(
        from: widget.from,
        url: first.fileServer,
        path: first.path,
        cartoonId: comicId,
        chapterId: chapterId,
        storageChapterId: firstStorageId,
        pictureType: PictureType.page,
        extern: first.extern,
      ),
    );
    if (scope == null) return;
    final snapshotDocs = List.of(docs, growable: false);
    final boundFrom = widget.from;
    final boundComicId = comicId;
    final boundStorageChapterId = widget.storageChapterId;
    OnlineTranslatedPageTrack.instance.registerChapter(
      scope: scope,
      totalPages: snapshotDocs.length,
      pagePathResolver: (index) async {
        if (index < 0 || index >= snapshotDocs.length) return null;
        final doc = snapshotDocs[index];
        if (doc.extern['isLocalGpu'] == true || doc.extern['isVideo'] == true) {
          return null;
        }
        final storageId = doc.storageChapterId.trim().isNotEmpty
            ? doc.storageChapterId.trim()
            : boundStorageChapterId;
        final resolved = await getCachePicture(
          from: boundFrom,
          url: doc.fileServer,
          path: doc.path,
          cartoonId: boundComicId,
          chapterId: chapterId,
          storageChapterId: storageId,
          pictureType: PictureType.page,
          extern: doc.extern,
          applyRealSr: false,
        );
        return resolved == '404' ? null : resolved;
      },
    );
  }
  @override
  void didChangeMetrics() {
    _handleOrientationMetrics();
    _lifecycleController.didChangeMetrics();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _lifecycleController.didChangeAppLifecycleState(state);
  }

  void _refreshState(VoidCallback fn) {
    // 统一走这里触发刷新，避免在异步回调中误调用 setState。
    if (!mounted) return;
    setState(fn);
  }

  void _jumpColumnRoughOffset(int safeTarget, ReadSettingState readSetting) {
    if (!mounted || !scrollController.hasClients) return;
    if (safeTarget <= 0) {
      scrollController.jumpTo(0.0);
      return;
    }

    final imageContext = _imageSizeContext;
    if (imageContext == null || !imageContext.mounted) return;
    final imageSizeCubit = imageContext.read<ImageSizeCubit>();
    final seamlessCubit = context.read<ReaderSeamlessCubit>();
    final containerWidth = MediaQuery.sizeOf(context).width;
    final contentWidth = getConstrainedImageWidth(
      containerWidth: containerWidth,
      enableSidePadding: readSetting.sidePaddingEnabled,
      sidePaddingPercent: readSetting.sidePaddingPercent,
    );
    final estimatedHeight = seamlessCubit.estimateColumnHeightBeforeGlobalSlot(
      safeTarget,
      readSetting,
      imageSizeCubit,
      contentWidth,
    );
    if (estimatedHeight > 0) {
      final newOffset = estimatedHeight + getReaderTopOffset(context);
      scrollController.jumpTo(
        newOffset.clamp(
          scrollController.position.minScrollExtent,
          scrollController.position.maxScrollExtent,
        ),
      );
    }
  }

  /// 版式配对（单/双页、首页留白）变化后，把阅读位置对齐到**同一张图**。
  ///
  /// 调用点在 `ComicReadSuccessWidget.onReady` —— 每次设置变化都会走一遍，
  /// 但只有配对真的变了才动手，否则每次重建（新章节拼进来、主题切换…）
  /// 都会把位置重算一遍。
  ///
  /// 重算出来不能就地跳：此刻还在 build 阶段，[ReaderCubit.updateCurrentSlot]
  /// 会带着一票 `context.select(currentSlot)` 的监听者在 build 里 markNeedsBuild。
  /// 所以排到 postFrame —— 那时新配对的列表 / PageView 已经带着新的槽位数
  /// 建好了，跳过去才落得准。
  void _syncPairingLayoutChange(ReadSettingState readSetting) {
    final previous = _lastPairingSetting;
    _lastPairingSetting = readSetting;
    if (previous == null) return;
    if (previous.doublePageMode == readSetting.doublePageMode &&
        previous.doublePageLeadingBlank == readSetting.doublePageLeadingBlank) {
      return;
    }

    final seamlessCubit = context.read<ReaderSeamlessCubit>();
    final entries = isColumnReadMode(readSetting.readMode)
        ? seamlessCubit.buildColumnEntries(readSetting)
        : seamlessCubit.buildRowEntries(readSetting);
    final targetSlot = remapReadModeSlotIndexForPairingChange(
      entries: entries,
      slotIndex: context.read<ReaderCubit>().state.currentSlot,
      wasDoublePage: previous.doublePageMode,
      wasLeadingBlank: previous.doublePageLeadingBlank,
      useDoublePage: readSetting.doublePageMode,
      useLeadingBlank: readSetting.doublePageLeadingBlank,
      wasSoloWidePages: seamlessCubit.soloWidePagesEnabled,
      useSoloWidePages: seamlessCubit.soloWidePagesEnabled,
      previousAnchorEntryIndex: seamlessCubit.spreadAnchorEntryIndex,
      nextAnchorEntryIndex: seamlessCubit.spreadAnchorEntryIndex,
      isLandscape: seamlessCubit.soloWideAtOrNull,
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(_jumpToGlobalSlot(targetSlot));
    });
  }

  Future<void> _jumpToGlobalSlot(
    int targetGlobalSlot, {
    int prependedSlotCount = 0,
  }) async {
    if (!mounted) return;
    final cubit = context.read<ReaderCubit>();
    final readSetting = ref.readEffectiveReadSetting();
    final seamlessCubit = context.read<ReaderSeamlessCubit>();
    final totalSlots = seamlessCubit.resolveTotalSlots(readSetting);
    final maxSlot = (totalSlots - 1).clamp(0, 999999999);
    final safeTarget = targetGlobalSlot.clamp(0, maxSlot);
    cubit.updateCurrentSlot(safeTarget);
    cubit.updateSliderChanged(safeTarget.toDouble());
    seamlessCubit.applyCurrentChapterByGlobalSlot(safeTarget, readSetting);
    ReaderSessionCoordinator.instance.updateProgress(
      currentSlot: safeTarget,
      totalSlots: totalSlots,
    );

    final readMode = readSetting.readMode;
    if (isColumnReadMode(readMode)) {
      if (!scrollController.hasClients) {
        // 列表还没挂上：以前这里直接放弃，于是状态已经指到 safeTarget、画面
        // 还停在原处，而没有任何东西会再来纠正它。下一帧补一次。
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          if (!scrollController.hasClients) {
            logger.w(
              '阅读器跳槽位未落地（列模式列表未挂上）：目标 $safeTarget / 共 $totalSlots, '
              'book=$comicId',
            );
            return;
          }
          unawaited(_jumpColumnAndVerify(safeTarget));
        });
        return;
      }

      // 列模式：先根据已缓存/默认尺寸做粗略同步偏移，
      // 再由 observerController.jumpTo 在 postFrame 做精确修正，
      // 减弱历史恢复、滑动条跳转、章节拼接等场景的视觉跳变。
      final imageContext = _imageSizeContext;
      if (imageContext != null && imageContext.mounted) {
        final imageSizeCubit = imageContext.read<ImageSizeCubit>();
        final containerWidth = MediaQuery.sizeOf(context).width;
        final contentWidth = getConstrainedImageWidth(
          containerWidth: containerWidth,
          enableSidePadding: readSetting.sidePaddingEnabled,
          sidePaddingPercent: readSetting.sidePaddingPercent,
        );
        final estimatedHeight = seamlessCubit
            .estimateColumnHeightBeforeGlobalSlot(
              safeTarget,
              readSetting,
              imageSizeCubit,
              contentWidth,
            );
        if (estimatedHeight > 0) {
          final newOffset = estimatedHeight + getReaderTopOffset(context);
          scrollController.jumpTo(
            newOffset.clamp(
              scrollController.position.minScrollExtent,
              scrollController.position.maxScrollExtent,
            ),
          );
        }
      }

      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !scrollController.hasClients) return;
        unawaited(_jumpColumnAndVerify(safeTarget));
      });
      return;
    }

    // 行模式：跳完**回读实际页**。`jumpToPage` 有几条静默不落地的路（控制器
    // 还没挂上、视口尺寸还是 0 时只记进 `_cachedPage`、越界被物理弹回），
    // 而状态在跳之前就写好了 —— 不核对就会停在「状态指 X、画面在别处」，
    // 且没有任何东西会纠正它：唯一能纠正的 `onPageChanged` 只在真的换页时
    // 才来（症状：点进度条跳到画面已经在的那一页，"没反应"）。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_jumpRowAndVerify(safeTarget)) return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (_jumpRowAndVerify(safeTarget)) return;
        logger.w(
          '阅读器跳槽位未落地（行模式）：目标 $safeTarget / 共 $totalSlots, '
          '实际页 ${_currentRowPage()}, book=$comicId',
        );
      });
    });
  }

  /// 行模式当前实际页；控制器没挂上时返回 null。
  double? _currentRowPage() =>
      _pageController.hasClients ? _pageController.page : null;

  /// 行模式跳一次并回读，返回是否真的落在目标页上。
  bool _jumpRowAndVerify(int targetSlot) {
    if (!_pageController.hasClients) return false;
    _pageController.jumpToPage(targetSlot);
    return didLandOnSlot(actualPage: _currentRowPage(), targetSlot: targetSlot);
  }

  /// 列模式：跳完回读一次（目标有没有进视口），没进就再试一次并留日志。
  Future<void> _jumpColumnAndVerify(int targetSlot) async {
    // 偏移先取出来：`jumpTo` 可能在等待期间才回调 offset，那时 context
    // 未必还在树上。
    final topOffset = getReaderTopOffset(context);
    await observerController.jumpTo(
      index: targetSlot,
      offset: (_) => topOffset,
    );
    if (!mounted || _columnSlotIsVisible(targetSlot)) return;
    await observerController.jumpTo(
      index: targetSlot,
      offset: (_) => topOffset,
    );
    if (!mounted || _columnSlotIsVisible(targetSlot)) return;
    logger.w('阅读器跳槽位未落地（列模式）：目标 $targetSlot, book=$comicId');
  }

  /// 目标槽位此刻是否在列模式视口里。观察器还没接上时按「可见」处理 ——
  /// 拿不到判据就不该乱重试。
  bool _columnSlotIsVisible(int targetSlot) {
    try {
      return observerController.observeItem(index: targetSlot) != null;
    } catch (_) {
      return true;
    }
  }
}
