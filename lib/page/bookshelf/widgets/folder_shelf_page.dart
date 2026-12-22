import 'dart:async';
import 'dart:math' show max, min;
import 'dart:ui' as ui;

import 'package:collection/collection.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:zephyr/widgets/comic_cover_transition.dart';
import 'package:zephyr/util/ohos/platform.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/main.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/object_box/model.dart';
import 'package:zephyr/page/bookshelf/bloc/folder_shelf_bloc.dart';
import 'package:zephyr/page/bookshelf/cubit/bookshelf_search_cubit.dart';
import 'package:zephyr/page/bookshelf/cubit/search_status.dart';
import 'package:zephyr/page/bookshelf/method/method.dart';
import 'package:zephyr/page/bookshelf/method/local_comic_import.dart';
import 'package:zephyr/page/bookshelf/method/local_comic_picker.dart';
import 'package:zephyr/page/bookshelf/models/models.dart';
import 'package:zephyr/page/bookshelf/service/comic_folder_service.dart';
import 'package:zephyr/page/bookshelf/service/comic_link_service.dart';
import 'package:zephyr/provider/global_setting_provider.dart';
import 'package:zephyr/provider/local_preference_provider.dart';
import 'package:zephyr/page/bookshelf/widgets/create_folder_dialog.dart';
import 'package:zephyr/page/bookshelf/widgets/folder_cover_picker.dart';
import 'package:zephyr/page/bookshelf/widgets/folder_order_dialog.dart';
import 'package:zephyr/page/bookshelf/widgets/folder_target_picker.dart';
import 'package:zephyr/page/bookshelf/widgets/bookshelf_empty_view.dart';
import 'package:zephyr/page/bookshelf/widgets/bookshelf_grid_shimmer.dart';
import 'package:zephyr/page/bookshelf/widgets/bookshelf_loading_view.dart';
import 'package:zephyr/page/bookshelf/widgets/folder_shelf_item.dart';
import 'package:zephyr/page/bookshelf/widgets/shelf_drag_selection.dart';
import 'package:zephyr/page/mobile_nav_metrics.dart';
import 'package:zephyr/page/comic_info/cubit/episode_download_status_cubit.dart';
import 'package:zephyr/page/comic_info/method/get_plugin_detail.dart';
import 'package:zephyr/page/comic_info/widgets/chapter_download_picker.dart';
import 'package:zephyr/page/download/adapters/download_chapter_adapter.dart';
import 'package:zephyr/page/download/models/download_chapter.dart';
import 'package:zephyr/plugin/local_comic_plugin.dart';
import 'package:zephyr/service/download/download_battery_hint.dart';
import 'package:zephyr/service/download/download_service_manager.dart';
import 'package:zephyr/service/download/models/download_task_json.dart';
import 'package:zephyr/type/enum.dart';
import 'package:zephyr/ui/ui.dart';
import 'package:zephyr/util/event/event.dart';
import 'package:zephyr/util/text/chinese_convert.dart';
import 'package:zephyr/widgets/comic_simplify_entry/comic_simplify_entry.dart';
import 'package:zephyr/widgets/comic_simplify_entry/comic_simplify_entry_grid.dart';
import 'package:zephyr/widgets/comic_simplify_entry/cover.dart';
import 'package:zephyr/widgets/comic_simplify_entry/detail_columns.dart';
import 'package:zephyr/widgets/comic_simplify_entry/comic_simplify_entry_info.dart';
import 'package:zephyr/widgets/picture_bloc/models/picture_info.dart';
import 'package:zephyr/widgets/toast.dart';
import 'package:zephyr/util/platform/platform_compat.dart';

part 'shelf_motion.dart';

typedef _ShelfId = ({bool folder, String key});

class FolderShelfPage extends ConsumerWidget {
  const FolderShelfPage({
    super.key,
    required this.mode,
    this.refreshSignal = 0,
    this.isActive = true,
  });

  final ShelfPageMode mode;
  final int refreshSignal;
  final bool isActive;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final search = context.select<BookshelfSearchCubit, SearchStatusState>(
      (cubit) => cubit.state.stateOf(mode),
    );
    // 只订阅本 tab 的「隐藏文件夹」：其它设置变化不应重建整个书架页。
    final (hideFolders, hideFolderComics) = ref.watch(
      globalSettingNotifierProvider.select(
        (state) => (
          _hideFoldersOf(mode, state.bookshelfSetting),
          _hideFolderComicsOf(mode, state.bookshelfSetting),
        ),
      ),
    );
    return BlocProvider(
      create: (_) => FolderShelfBloc(mode: mode)
        ..add(
          FolderShelfLoadRequested(
            search: search,
            hideFolders: hideFolders,
            hideFolderComics: hideFolderComics,
          ),
        ),
      child: _FolderShelfPageContent(
        refreshSignal: refreshSignal,
        search: search,
        hideFolders: hideFolders,
        hideFolderComics: hideFolderComics,
        isActive: isActive,
      ),
    );
  }
}

/// 「隐藏文件夹」按 tab 生效；历史没有文件夹体系，恒为 false。
bool _hideFoldersOf(ShelfPageMode mode, BookshelfSettingState setting) {
  return switch (mode) {
    ShelfPageMode.favorite => setting.hideFavoriteFolders,
    ShelfPageMode.download => setting.hideDownloadFolders,
    ShelfPageMode.history => false,
  };
}

/// 「隐藏文件夹及内部漫画」按 tab 生效；历史没有文件夹体系，恒为 false。
bool _hideFolderComicsOf(ShelfPageMode mode, BookshelfSettingState setting) {
  return switch (mode) {
    ShelfPageMode.favorite => setting.hideFavoriteFolderComics,
    ShelfPageMode.download => setting.hideDownloadFolderComics,
    ShelfPageMode.history => false,
  };
}

class _FolderShelfPageContent extends ConsumerStatefulWidget {
  const _FolderShelfPageContent({
    required this.refreshSignal,
    required this.search,
    required this.hideFolders,
    required this.hideFolderComics,
    required this.isActive,
  });

  final int refreshSignal;
  final SearchStatusState search;
  final bool hideFolders;
  final bool hideFolderComics;
  final bool isActive;

  @override
  ConsumerState<_FolderShelfPageContent> createState() =>
      _FolderShelfPageContentState();
}

class _FolderShelfPageContentState
    extends ConsumerState<_FolderShelfPageContent>
    with AutomaticKeepAliveClientMixin, TickerProviderStateMixin {
  final _cells = <_ShelfCellState>{};
  final _viewport = GlobalKey();
  final _bodyBoundary = GlobalKey();
  final _drag = GlobalKey<ShelfDragSelectionState<_ShelfId>>();
  late final _motion = _ShelfMotion(this);
  final _breadcrumbs = ScrollController(keepScrollOffset: false);
  late final _pathMotion = AnimationController(
    vsync: this,
    value: 1,
    duration: const Duration(milliseconds: 220),
  );
  double _pathDirection = 1;
  bool _changingPath = false;
  ui.Image? _pathSnapshot;
  final _menuComic = ValueNotifier<String?>(null);

  @override
  bool get wantKeepAlive => true;

  /// 书架 tab 内部路由上的返回拦截点：有待处理返回（退选择/退文件夹）时持有，
  /// 到根时清掉放行。见 shelf_back_action.dart 头部注释。
  ///
  /// 用 entry 而不是 PopScope：PersistentTabView 在非首页 tab 上按返回时，
  /// 内部 Navigator `canPop == false` 就直接切回首页，事件到不了 PopScope。
  LocalHistoryEntry? _backEntry;

  /// 程序化释放 entry 时置 true：entry.remove() 会同步触发 onRemove，
  /// 此时必须跳过 _handleShelfBack，否则切 tab/回根/dispose 都会误回退一级。
  /// 系统返回消费 entry 时为 false，才真正消费一次返回。
  bool _removingBackEntry = false;

  /// 上次的路径：listener 里与新 state 比较，只在路径变化时回顶+置显 bar。
  /// error/选择模式变化走同一 listener，不能顺手把用户藏起来的 bar 弹出来。
  String? _lastPath;

  /// 每个路径一个 ScrollController：列表 key 带路径，换路径会销毁旧 Scrollable，
  /// 返回上级时复用同一个控制器，再按保存的偏移 jumpTo 回去。
  final Map<String, ScrollController> _scrollControllers =
      <String, ScrollController>{};

  /// 各路径最后一次的纵向偏移，返回上级目录时用来恢复。
  final Map<String, double> _savedScrollOffsets = <String, double>{};

  /// 待恢复目标：路径 + 偏移。等该路径 load 完成、列表首帧布局后再跳。
  String? _pendingRestorePath;
  double? _pendingRestoreOffset;

  /// 帧后恢复回调是否已排：同一帧只排一次。
  bool _restoreScheduled = false;

  /// 云同步写入数据库后，只在列表完全为空时补一次加载。
  /// 已有内容时绝不自动重载，避免清掉用户的滚动与分页进度。
  StreamSubscription<NoticeComicDataChanged>? _comicDataChangedSubscription;
  StreamSubscription<FolderShelfState>? _shelfStateSubscription;
  bool _pendingComicDataReload = false;

  @override
  void initState() {
    super.initState();
    final bloc = context.read<FolderShelfBloc>();
    _lastPath = bloc.state.currentPath;
    _pathMotion.addStatusListener(_handlePathMotionStatus);
    if (_isDesktop) {
      HardwareKeyboard.instance.addHandler(_handleKeyEvent);
    }
    _comicDataChangedSubscription = eventBus
        .on<NoticeComicDataChanged>()
        .listen((_) => _handleComicDataChanged(bloc));
    _shelfStateSubscription = bloc.stream.listen((state) {
      if (!_pendingComicDataReload || state.isLoading || state.isLoadingMore) {
        return;
      }
      _pendingComicDataReload = false;
      _reloadEmptyShelfAfterComicDataChanged(bloc);
    });
  }

  void _handleComicDataChanged(FolderShelfBloc bloc) {
    if (!mounted) return;
    final state = bloc.state;
    if (state.isLoading || state.isLoadingMore) {
      // 首屏还在查库：等这次查询结束后再判断是否为空。
      _pendingComicDataReload = true;
      return;
    }
    _reloadEmptyShelfAfterComicDataChanged(bloc);
  }

  void _reloadEmptyShelfAfterComicDataChanged(FolderShelfBloc bloc) {
    if (!mounted) return;
    final state = bloc.state;
    if (state.isLoading || state.isLoadingMore) {
      _pendingComicDataReload = true;
      return;
    }
    // 只补加载完全为空的根列表：已有内容、分页、选择或搜索时保持现状，
    // 避免同步触发重载把用户翻到一半的列表清回第一页。
    if (state.comics.isNotEmpty || state.folders.isNotEmpty) return;
    if (state.currentPath.isNotEmpty || state.selectionMode) return;
    final keyword = state.search?.keyword.trim() ?? '';
    if (keyword.isNotEmpty) return;
    bloc.add(
      FolderShelfLoadRequested(
        search: widget.search,
        hideFolders: widget.hideFolders,
        hideFolderComics: widget.hideFolderComics,
      ),
    );
  }

  @override
  void dispose() {
    _comicDataChangedSubscription?.cancel();
    _shelfStateSubscription?.cancel();
    if (_isDesktop) {
      HardwareKeyboard.instance.removeHandler(_handleKeyEvent);
    }
    _breadcrumbs.dispose();
    _pathMotion.removeStatusListener(_handlePathMotionStatus);
    _pathMotion.dispose();
    final snapshot = _pathSnapshot;
    _pathSnapshot = null;
    snapshot?.dispose();
    _menuComic.dispose();
    _motion.dispose();
    _removeBackEntry();
    for (final controller in _scrollControllers.values) {
      controller.dispose();
    }
    _scrollControllers.clear();
    _savedScrollOffsets.clear();
    super.dispose();
  }

  void _handlePathMotionStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed) {
      _clearPathSnapshot();
    }
  }

  void _releasePathSnapshot(ui.Image? image) {
    if (image == null) return;
    if (mounted) {
      WidgetsBinding.instance.addPostFrameCallback((_) => image.dispose());
    } else {
      image.dispose();
    }
  }

  void _clearPathSnapshot() {
    final image = _pathSnapshot;
    if (image == null) return;
    _pathSnapshot = null;
    if (mounted) setState(() {});
    _releasePathSnapshot(image);
  }

  void _capturePathSnapshot() {
    final previous = _pathSnapshot;
    _pathSnapshot = null;
    _releasePathSnapshot(previous);
    final boundaryContext = _bodyBoundary.currentContext;
    if (boundaryContext == null) return;
    final renderObject = boundaryContext.findRenderObject();
    if (renderObject is! RenderRepaintBoundary ||
        !renderObject.hasSize ||
        renderObject.size.isEmpty ||
        renderObject.debugNeedsPaint) {
      return;
    }
    try {
      final dpr = MediaQuery.devicePixelRatioOf(context).clamp(1.0, 2.0);
      _pathSnapshot = renderObject.toImageSync(pixelRatio: dpr);
    } catch (_) {
      _pathSnapshot = null;
    }
  }

  static bool get _isDesktop =>
      BreezePlatform.isWindows ||
      BreezePlatform.isMacOS ||
      BreezePlatform.isLinux;
  bool _handleKeyEvent(KeyEvent event) {
    if (event is! KeyDownEvent) return false;
    if (event.logicalKey != LogicalKeyboardKey.escape) return false;
    if (!mounted || !widget.isActive) return false;
    final route = ModalRoute.of(context);
    if (route == null || !route.isCurrent) return false;

    return _handleShelfBack(context.read<FolderShelfBloc>().state);
  }

  /// 书架内返回：选择模式先退选，否则文件夹回退一级；根目录返回 false。
  /// 返回键（经 LocalHistoryEntry）与桌面 Escape 共用，保证行为一致。
  bool _handleShelfBack(FolderShelfState state) {
    if (_motion.busy) return true;
    switch (shelfBackActionFor(
      selectionMode: state.selectionMode,
      isRoot: state.isRoot,
    )) {
      case ShelfBackAction.exitSelection:
        context.read<FolderShelfBloc>().add(
          const FolderShelfExitSelectionMode(),
        );
        return true;
      case ShelfBackAction.goBack:
        context.read<FolderShelfBloc>().add(const FolderShelfGoBack());
        return true;
      case ShelfBackAction.none:
        return false;
    }
  }

  /// 与 bloc 状态同步 entry 的持有/释放。entry 的 onRemove 即一次返回事件，
  /// 直接消费状态机；entry 被消费后 onRemove 内按新状态重新同步（无残留时放行）。
  void _syncBackEntry(FolderShelfState state) {
    final want = wantShelfBackEntry(
      isActive: widget.isActive,
      selectionMode: state.selectionMode,
      isRoot: state.isRoot,
    );
    final has = _backEntry != null;
    if (want == has) return;
    if (!want) {
      _removeBackEntry();
      return;
    }
    final route = ModalRoute.of(context);
    if (route == null || !route.isCurrent) return;
    final entry = LocalHistoryEntry(
      // 书架 AppBar 自绘返回/关闭按钮，不需要框架按 entry 补 leading。
      impliesAppBarDismissal: false,
      onRemove: () {
        _backEntry = null;
        if (!mounted) return;
        // 程序化释放（切 tab/回根/dispose）：只清标记，不消费返回。
        if (_removingBackEntry) return;
        _handleShelfBack(context.read<FolderShelfBloc>().state);
        // 状态更新后按新状态重新同步：仍有可退层级则补回 entry，
        // 到根则保持放行。
        _syncBackEntry(context.read<FolderShelfBloc>().state);
      },
    );
    _backEntry = entry;
    route.addLocalHistoryEntry(entry);
  }

  void _removeBackEntry() {
    final entry = _backEntry;
    _backEntry = null;
    if (entry == null) return;
    // 同步触发 onRemove：置旗跳过其中的 _handleShelfBack。
    _removingBackEntry = true;
    try {
      entry.remove();
    } finally {
      _removingBackEntry = false;
    }
  }

  @override
  void didUpdateWidget(covariant _FolderShelfPageContent oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 隐藏文件夹是查询层行为：切换后必须重载，否则平铺列表拿不到
    // 文件夹内的漫画（单纯重过滤只能把文件夹卡片藏起来）。
    if (oldWidget.search.keyword != widget.search.keyword ||
        oldWidget.refreshSignal != widget.refreshSignal ||
        oldWidget.hideFolders != widget.hideFolders ||
        oldWidget.hideFolderComics != widget.hideFolderComics) {
      context.read<FolderShelfBloc>().add(
        FolderShelfLoadRequested(
          search: widget.search,
          hideFolders: widget.hideFolders,
          hideFolderComics: widget.hideFolderComics,
        ),
      );
    }
    if (oldWidget.isActive != widget.isActive && mounted) {
      // 切 tab 只同步返回拦截 entry，不自动重载列表：用户没要求刷新时
      // 列表不应因切 tab 而重排/换封面。
      // 切 tab 时按新可见性同步：后台 tab 释放 entry，避免抢返回；
      // 前台 tab 按当前 bloc 状态补回 entry。
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _syncBackEntry(context.read<FolderShelfBloc>().state);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    // 同目录增删时在列表重建前记下旧卡位。翻页和跨目录已有各自的过渡。
    return BlocListener<FolderShelfBloc, FolderShelfState>(
      listenWhen: (previous, current) =>
          widget.isActive &&
          !_changingPath &&
          !_motion.busy &&
          _cells.isNotEmpty &&
          !previous.isLoadingMore &&
          !current.isLoadingMore &&
          !current.isLoading &&
          current.error == null &&
          previous.currentPath == current.currentPath &&
          previous.search == current.search &&
          previous.hideFolders == current.hideFolders &&
          previous.hideFolderComics == current.hideFolderComics &&
          (previous.folders.length != current.folders.length ||
              previous.comics.length != current.comics.length),
      listener: (context, state) => unawaited(_motion.run()),
      child: _buildShelf(),
    );
  }

  Widget _buildShelf() {
    return BlocConsumer<FolderShelfBloc, FolderShelfState>(
      // 选中项变化只刷新底栏和订阅对应 id 的卡片，滑选不重建整张列表。
      buildWhen: (previous, current) =>
          previous.selectionMode != current.selectionMode ||
          previous.currentPath != current.currentPath ||
          previous.hideFolders != current.hideFolders ||
          previous.mode != current.mode ||
          (previous.folders.length > 1) != (current.folders.length > 1),
      // 返回拦截 entry 与 error 提示共用 listener：error、选择模式、
      // 路径变化都要同步 entry 的持有/释放。
      listenWhen: (previous, current) =>
          (current.error != null && current.error != previous.error) ||
          current.selectionMode != previous.selectionMode ||
          current.currentPath != previous.currentPath ||
          current.isLoading != previous.isLoading ||
          current.isLoadingMore != previous.isLoadingMore,
      listener: (context, state) {
        final error = state.error;
        if (error != null && error.isNotEmpty) {
          showErrorToast(error);
        }
        if (state.currentPath != _lastPath || _changingPath) {
          final animate =
              !eInkInstantRoutes && !MediaQuery.disableAnimationsOf(context);
          if (state.isLoading) {
            _revealCurrentFolder(state.currentPath, animate: animate);
            _setNavVisible(true);
            _changingPath = true;
            _pathDirection = _isAncestorPath(state.currentPath, _lastPath ?? '')
                ? -1
                : 1;
            if (animate) {
              _capturePathSnapshot();
            } else {
              _clearPathSnapshot();
            }
          } else {
            _changingPath = false;
            final pathChanged = state.currentPath != _lastPath;
            if (pathChanged) {
              _handleFolderPathChanged(state.currentPath);
            }
            if (animate && pathChanged) {
              _pathMotion.forward(from: 0);
            } else {
              _pathMotion.value = 1;
              _clearPathSnapshot();
              if (mounted) setState(() {});
            }
          }
        }
        _maybeScheduleScrollRestore(state);
        _syncBackEntry(state);
      },
      builder: (context, state) {
        return ListenableBuilder(
          listenable: _motion,
          builder: (_, child) =>
              AbsorbPointer(absorbing: _motion.busy, child: child),
          child: NotificationListener<ScrollNotification>(
            onNotification: _onGridScroll,
            child: Stack(
              children: [
                Positioned.fill(
                  child: Consumer(
                    builder: (context, ref, _) {
                      final customGridColumns = ref.watch(
                        localPreferenceProvider.select(
                          (state) => state.bookshelf.customGridColumns,
                        ),
                      );
                      return ClipRect(
                        child: AnimatedBuilder(
                          animation: _pathMotion,
                          child: RepaintBoundary(
                            key: _bodyBoundary,
                            child: _buildBody(
                              context,
                              customGridColumns: customGridColumns,
                            ),
                          ),
                          builder: (context, child) {
                            if (_changingPath) {
                              return IgnorePointer(
                                ignoring: true,
                                child: child!,
                              );
                            }
                            final raw = _pathMotion.value;
                            final snapshot = _pathSnapshot;
                            if (raw >= 1.0 && snapshot == null) {
                              return child!;
                            }
                            final t = Curves.easeOutCubic.transform(raw);
                            final fadeIn = const Interval(
                              0.0,
                              0.85,
                              curve: Curves.easeOut,
                            ).transform(raw);
                            final fadeOut =
                                1.0 -
                                const Interval(
                                  0.0,
                                  0.75,
                                  curve: Curves.easeOut,
                                ).transform(raw);
                            final entering = _pathDirection > 0;
                            final incoming = Transform.translate(
                              offset: Offset(
                                entering ? 48.0 * (1 - t) : -36.0 * (1 - t),
                                0,
                              ),
                              child: Transform.scale(
                                scale: entering ? 1.0 : 0.98 + 0.02 * t,
                                child: Opacity(
                                  opacity: fadeIn,
                                  child: entering && snapshot != null
                                      ? ColoredBox(
                                          color: context.calm.bg,
                                          child: child!,
                                        )
                                      : child!,
                                ),
                              ),
                            );
                            if (snapshot == null) {
                              return incoming;
                            }
                            final outgoing = IgnorePointer(
                              child: Transform.translate(
                                offset: Offset(
                                  entering ? -48.0 * t : 56.0 * t,
                                  0,
                                ),
                                child: Transform.scale(
                                  scale: entering ? 1.0 - 0.03 * t : 1.0,
                                  child: Opacity(
                                    opacity: fadeOut,
                                    child: ColoredBox(
                                      color: context.calm.bg,
                                      child: RawImage(
                                        image: snapshot,
                                        fit: BoxFit.fill,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            );
                            return Stack(
                              fit: StackFit.expand,
                              children: entering
                                  ? [outgoing, incoming]
                                  : [incoming, outgoing],
                            );
                          },
                        ),
                      );
                    },
                  ),
                ),
                Positioned.fill(
                  child: IgnorePointer(child: _ShelfFlights(motion: _motion)),
                ),
                BlocBuilder<FolderShelfBloc, FolderShelfState>(
                  builder: _buildSelectionBar,
                ),
                // 顶部悬浮导航：选择模式下隐藏，由底部悬浮操作条接管。
                if (!state.selectionMode) ..._buildFloatingNav(context, state),
              ],
            ),
          ),
        );
      },
    );
  }

  /// 顶部悬浮物的显隐（滚动联动），变化时才 setState，避免逐帧重建。
  bool _navVisible = true;

  void _setNavVisible(bool visible) {
    if (_navVisible == visible || !mounted) {
      return;
    }
    setState(() => _navVisible = visible);
  }

  /// 列表滚动通知：保存当前路径的偏移，并联动悬浮物显隐。
  /// 只处理垂直主列表的通知，底部横向操作条不参与；不吞通知，RefreshIndicator 照常工作。
  bool _onGridScroll(ScrollNotification notification) {
    if (notification.metrics.axis != Axis.vertical) {
      return false;
    }
    if (notification is ScrollStartNotification &&
        notification.dragDetails != null) {
      // 手指接管滚动：放弃未完成的恢复，避免加载完成后列表又突然跳走。
      _pendingRestorePath = null;
      _pendingRestoreOffset = null;
    }
    // 恢复中的 jumpTo 不写入，否则会把半路位置当成用户位置。
    if ((notification is ScrollUpdateNotification ||
            notification is ScrollEndNotification) &&
        !context.read<FolderShelfBloc>().state.isLoading &&
        _pendingRestorePath == null &&
        _lastPath != null) {
      _savedScrollOffsets[_lastPath!] = notification.metrics.pixels;
    }
    if (notification.metrics.pixels <= notification.metrics.minScrollExtent) {
      _setNavVisible(true);
    } else if (notification is ScrollUpdateNotification &&
        notification.dragDetails != null) {
      // 手指拖动中按手指方向直接判定（比 UserScroll 更跟手）；
      // 惯性/程序滚动（dragDetails 为空）不参与，避免回顶动画中途闪烁。
      final dy = notification.dragDetails!.delta.dy;
      if (dy < 0) {
        _setNavVisible(false);
      } else if (dy > 0) {
        _setNavVisible(true);
      }
    } else if (notification is UserScrollNotification) {
      switch (notification.direction) {
        case ScrollDirection.reverse:
          _setNavVisible(false);
        case ScrollDirection.forward:
          _setNavVisible(true);
        case ScrollDirection.idle:
          break;
      }
    }
    return false;
  }

  ScrollController _scrollControllerFor(String path) {
    return _scrollControllers.putIfAbsent(path, CalmScrollController.new);
  }

  /// [candidateAncestor] 是否 [path] 的严格祖先（根路径 '' 是所有非空路径的祖先）。
  bool _isAncestorPath(String candidateAncestor, String path) {
    if (candidateAncestor == path) return false;
    if (candidateAncestor.isEmpty) return path.isNotEmpty;
    return path.startsWith('$candidateAncestor/');
  }

  /// 删除指定路径的控制器与偏移，控制器延后到帧结束再 dispose。
  /// 当前帧里即将卸载的列表还持有这些控制器，立即释放会触发已释放访问。
  void _dropScrollState(Iterable<String> paths) {
    final removed = <ScrollController>[];
    for (final path in paths.toList()) {
      _savedScrollOffsets.remove(path);
      final controller = _scrollControllers.remove(path);
      if (controller != null) removed.add(controller);
    }
    if (removed.isEmpty) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final controller in removed) {
        controller.dispose();
      }
    });
  }

  /// 路径变化：保存旧路径位置；返回上级时取出上级位置待恢复，
  /// 进入子目录时清掉目标路径残留，保证从 0 开始。
  void _handleFolderPathChanged(String newPath) {
    final oldPath = _lastPath;
    if (oldPath != null) {
      // 如果旧路径上有被打断的恢复目标，它才是用户最后看到的位置。
      final pendingOffset = _pendingRestorePath == oldPath
          ? _pendingRestoreOffset
          : null;
      if (pendingOffset != null) {
        _savedScrollOffsets[oldPath] = pendingOffset;
      } else {
        final controller = _scrollControllers[oldPath];
        if (controller != null && controller.hasClients) {
          _savedScrollOffsets[oldPath] = controller.offset;
        }
      }
    }

    _lastPath = newPath;
    // 换路径=全新列表：悬浮导航直接置显，不依赖滚动通知。
    // 靠 jumpTo 间接触发通知的链路不可靠（新列表替换/高度修正会吞掉
    // 那次通知），内容不够滑时 bar 会永远出不来。
    _setNavVisible(true);

    final knownPaths = <String>{
      ..._savedScrollOffsets.keys,
      ..._scrollControllers.keys,
    };

    if (oldPath != null && _isAncestorPath(newPath, oldPath)) {
      // 返回上级（返回键 / 面包屑 / 回根）：回收离开分支的缓存，
      // 只保留新路径自己的位置。
      _dropScrollState(
        knownPaths.where((path) => _isAncestorPath(newPath, path)),
      );
      final savedOffset = _savedScrollOffsets[newPath];
      if (savedOffset != null && savedOffset > 0) {
        _pendingRestorePath = newPath;
        _pendingRestoreOffset = savedOffset;
      } else {
        _pendingRestorePath = null;
        _pendingRestoreOffset = null;
      }
    } else {
      // 进入子目录 / 其它目录：目标是全新列表，清掉它的残留，从 0 开始。
      _pendingRestorePath = null;
      _pendingRestoreOffset = null;
      _dropScrollState(
        knownPaths.where(
          (path) => path == newPath || _isAncestorPath(newPath, path),
        ),
      );
    }
  }

  /// 待恢复目标就绪（load/loadMore 结束）时安排一次帧后恢复。
  void _maybeScheduleScrollRestore(FolderShelfState state) {
    if (_pendingRestorePath != state.currentPath ||
        _pendingRestoreOffset == null ||
        state.isLoading ||
        state.isLoadingMore) {
      return;
    }
    if (state.error != null) {
      _pendingRestorePath = null;
      _pendingRestoreOffset = null;
      return;
    }
    _scheduleScrollRestore();
  }

  /// 同一帧只排一次恢复回调：首帧布局结束才知道 maxScrollExtent。
  void _scheduleScrollRestore() {
    if (_restoreScheduled) return;
    _restoreScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _restoreScheduled = false;
      _tryRestoreScrollOffset();
    });
  }

  /// 把待恢复偏移落到列表上；目标超出已加载内容时先翻页再继续。
  void _tryRestoreScrollOffset() {
    if (!mounted) return;
    final state = context.read<FolderShelfBloc>().state;
    final pendingPath = _pendingRestorePath;
    final targetOffset = _pendingRestoreOffset;
    if (state.isLoading ||
        state.isLoadingMore ||
        pendingPath == null ||
        targetOffset == null ||
        state.currentPath != pendingPath) {
      return;
    }
    final controller = _scrollControllers[state.currentPath];
    if (controller == null || !controller.hasClients) {
      // 空文件夹（或首帧列表还没挂上）：没有可恢复的位置。
      _pendingRestorePath = null;
      _pendingRestoreOffset = null;
      return;
    }
    final position = controller.position;
    final maxExtent = position.maxScrollExtent;
    final minExtent = position.minScrollExtent;
    if (targetOffset <= maxExtent || !state.hasMore) {
      final clamped = targetOffset.clamp(minExtent, maxExtent).toDouble();
      if ((position.pixels - clamped).abs() > 0.5) {
        controller.jumpTo(clamped);
      }
      _pendingRestorePath = null;
      _pendingRestoreOffset = null;
      return;
    }
    // 目标在已加载内容之外：先落到已加载末尾，再靠分页补足。
    if ((position.pixels - maxExtent).abs() > 0.5) {
      controller.jumpTo(maxExtent);
    }
    if (!state.isLoading && !state.isLoadingMore && state.hasMore) {
      context.read<FolderShelfBloc>().add(const FolderShelfLoadMoreRequested());
    }
  }

  /// 悬浮物拆成两个独立 Positioned：
  /// - 面包屑置顶（只在子文件夹出现，滑入淡出）；
  /// - 菜单为右下角 SpeedDial（与搜索结果页同款），跟随滚动显隐。
  List<Widget> _buildFloatingNav(BuildContext context, FolderShelfState state) {
    // 面包屑：子文件夹 + 未上滑隐藏时才出现；右下角菜单：只跟随滚动显隐。
    final pillHidden = state.isRoot || !_navVisible;
    final leftHandMode = ref.watch(
      globalSettingNotifierProvider.select(
        (state) => state.leftHandModeEnabled,
      ),
    );
    return [
      Positioned(
        bottom: 16 + MobileNavScope.maybeInsetOf(context),
        left: leftHandMode ? 16 : null,
        right: leftHandMode ? null : 16,
        child: IgnorePointer(
          ignoring: !_navVisible,
          child: AnimatedSlide(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            offset: _navVisible ? Offset.zero : const Offset(0, 1),
            child: AnimatedOpacity(
              duration: const Duration(milliseconds: 160),
              opacity: _navVisible ? 1 : 0,
              child: _buildNavMenuButton(context, state),
            ),
          ),
        ),
      ),
      Positioned(
        top: 8,
        left: 12,
        right: 12,
        child: IgnorePointer(
          ignoring: pillHidden,
          child: AnimatedSlide(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            offset: pillHidden ? const Offset(0, -1) : Offset.zero,
            child: AnimatedOpacity(
              duration: const Duration(milliseconds: 160),
              opacity: pillHidden ? 0 : 1,
              child: _buildBreadcrumbPill(context, state),
            ),
          ),
        ),
      ),
    ];
  }

  /// 面包屑：返回 / 路径 / 回根。菜单由右端常驻按钮负责，这里不重复放。
  Widget _buildBreadcrumbPill(BuildContext context, FolderShelfState state) {
    final c = context.calm;
    final buttonSize = max(36.0, context.calmMetrics.iconButtonSize);
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: c.border),
        boxShadow: c.shadowMd,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          CalmIconButton(
            size: buttonSize,
            icon: Icons.arrow_back_rounded,
            tooltip: t.common.back,
            onPressed: () =>
                context.read<FolderShelfBloc>().add(const FolderShelfGoBack()),
          ),
          const SizedBox(width: 8),
          Expanded(
            // 路径很长时横向滚动，不把浮条撑成多行。
            child: SingleChildScrollView(
              controller: _breadcrumbs,
              scrollDirection: Axis.horizontal,
              child: Center(
                widthFactor: 1,
                child: CalmBreadcrumb(
                  segments: state.breadcrumbSegments,
                  onTapSegment: (index) => _jumpToBreadcrumb(state, index),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          CalmIconButton(
            size: buttonSize,
            icon: Icons.home_rounded,
            tooltip: t.common.root,
            onPressed: () =>
                context.read<FolderShelfBloc>().add(const FolderShelfGoHome()),
          ),
        ],
      ),
    );
  }

  // 只在导航后调整横向偏移，普通重建保留用户手动滚动的位置。
  void _revealCurrentFolder(String path, {required bool animate}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          !_breadcrumbs.hasClients ||
          context.read<FolderShelfBloc>().state.currentPath != path) {
        return;
      }
      final end = _breadcrumbs.position.maxScrollExtent;
      if (animate && end > 0) {
        unawaited(
          _breadcrumbs.animateTo(
            end,
            duration: const Duration(milliseconds: 130),
            curve: Curves.easeOutCubic,
          ),
        );
      } else {
        _breadcrumbs.jumpTo(end);
      }
    });
  }

  /// 点面包屑的祖先层级直接跳到该目录（末尾的当前目录不可点）。
  /// 段 0 是 tab 名，对应回根目录；其余段按层级拼回绝对路径。
  void _jumpToBreadcrumb(FolderShelfState state, int index) {
    final bloc = context.read<FolderShelfBloc>();
    if (index <= 0) {
      bloc.add(const FolderShelfGoHome());
      return;
    }
    final parts = state.currentPath
        .split('/')
        .where((part) => part.isNotEmpty)
        .toList();
    if (index >= parts.length) return;
    bloc.add(FolderShelfEnterFolder('/${parts.take(index).join('/')}'));
  }

  /// 右下角全局操作菜单：轻盈胶囊 SpeedDial（展开为紧凑操作卡）。
  /// 长按条目 → 多选已覆盖“管理”入口，这里不再重复放。
  /// 历史无文件夹体系：只有多选入口，直接给一颗主色胶囊按钮。
  Widget _buildNavMenuButton(BuildContext context, FolderShelfState state) {
    if (state.mode == ShelfPageMode.history) {
      return CalmButton(
        label: t.bookshelf.multiSelect,
        icon: Icons.checklist_rounded,
        variant: CalmButtonVariant.primary,
        size: CalmButtonSize.md,
        onPressed: () => context.read<FolderShelfBloc>().add(
          const FolderShelfEnterSelectionMode(),
        ),
      );
    }
    final leftHandMode = ref.watch(
      globalSettingNotifierProvider.select(
        (state) => state.leftHandModeEnabled,
      ),
    );
    return CalmSpeedDial(
      label: t.common.more,
      alignLeft: leftHandMode,
      actions: [
        (
          label: t.bookshelf.multiSelect,
          icon: Icons.checklist_rounded,
          onTap: () => context.read<FolderShelfBloc>().add(
            const FolderShelfEnterSelectionMode(),
          ),
        ),
        // 平铺模式下没有文件夹概念，不提供新建入口。
        if (!state.hideFolders)
          (
            label: t.bookshelf.newFolder,
            icon: Icons.create_new_folder_outlined,
            onTap: () => _showCreateFolderDialog(context),
          ),
        if (!state.hideFolders && state.folders.length > 1)
          (
            label: t.bookshelf.reorderFolders,
            icon: Icons.reorder_rounded,
            onTap: () => _showFolderOrderDialog(context),
          ),
        if (state.mode == ShelfPageMode.download) ...[
          (
            label: t.bookshelf.importExternalComic,
            icon: Icons.library_add_outlined,
            onTap: () => _importExternalComic(context),
          ),
          (
            label: t.bookshelf.importComic,
            icon: Icons.file_download_outlined,
            onTap: () => _importComic(context),
          ),
        ],
        (
          label: t.common.help,
          icon: Icons.help_outline_rounded,
          onTap: () => _showShelfHelpDialog(context),
        ),
      ],
    );
  }

  Future<void> _showShelfHelpDialog(BuildContext context) async {
    return showCalmDialog<void>(
      context,
      title: t.bookshelf.folderHint,
      icon: Icons.help_outline_rounded,
      bodyBuilder: (dialogContext) => Text(
        t.bookshelf.helpContent,
        style: TextStyle(
          fontSize: dialogContext.calmMetrics.body,
          color: dialogContext.calm.text2,
          height: 1.5,
        ),
      ),
      actionsBuilder: (dialogContext) => [
        CalmButton(
          label: t.common.gotIt,
          variant: CalmButtonVariant.primary,
          onPressed: () => Navigator.of(dialogContext).pop(),
        ),
      ],
    );
  }

  Widget _buildBody(BuildContext context, {required int? customGridColumns}) {
    return BlocBuilder<BookshelfSearchCubit, BookshelfSearchState>(
      builder: (context, searchState) {
        return BlocBuilder<FolderShelfBloc, FolderShelfState>(
          // 纯选中变化不重建整表：每行各自订阅自己的选中态（见 _ShelfComicEntry /
          // _ShelfFolderEntry）。否则每次点选都重建几百行，封面重新 resolve 会闪。
          // 路径先于数据更新。旧列表留在原控制器上退场，不在新路径重建旧条目。
          buildWhen: (prev, curr) =>
              !(curr.isLoading && curr.currentPath != _lastPath) &&
              (prev.folders != curr.folders ||
                  prev.comics != curr.comics ||
                  prev.comicSearchTexts != curr.comicSearchTexts ||
                  prev.folderComicCounts != curr.folderComicCounts ||
                  prev.folderCovers != curr.folderCovers ||
                  prev.search != curr.search ||
                  prev.isLoading != curr.isLoading ||
                  prev.isLoadingMore != curr.isLoadingMore ||
                  prev.hasMore != curr.hasMore ||
                  prev.error != curr.error ||
                  prev.sortAscending != curr.sortAscending ||
                  prev.selectionMode != curr.selectionMode ||
                  prev.hideFolders != curr.hideFolders ||
                  prev.hideFolderComics != curr.hideFolderComics ||
                  prev.currentPath != curr.currentPath),
          builder: (context, state) {
            final bookshelfSetting = ref.watch(
              globalSettingNotifierProvider.select(
                (state) => state.bookshelfSetting,
              ),
            );
            final detailed = bookshelfSetting.detailLayout;
            // 自定义列数只对手机生效；平板与桌面保持自适应，鸿蒙同样由
            // CalmMetrics 按目标平台与显示器短边判定。
            final phoneColumns = context.calmMetrics.isPhone
                ? customGridColumns
                : null;
            final hideFolders = state.hideFolders;
            final keyword = normalizeSearchText(
              searchState.stateOf(state.mode).keyword,
            );
            // 搜索时只展示漫画；筛选里开了“不显示文件夹”也一起隐藏。
            final filteredFolders = keyword.isEmpty && !hideFolders
                ? state.folders
                : <ComicFolder>[];
            final filteredComics = keyword.isEmpty
                ? state.comics
                : state.comics.where((c) {
                    final key = '${c.from.trim()}:${c.id}';
                    final searchText = state.comicSearchTexts[key] ?? '';
                    return searchText.contains(keyword);
                  }).toList();

            final totalCount = filteredFolders.length + filteredComics.length;
            final isInitialLoading = state.isLoading && totalCount == 0;

            if (isInitialLoading) {
              return Stack(
                children: [
                  BookshelfGridShimmer(crossAxisCount: phoneColumns),
                  const Center(child: BookshelfLoadingView()),
                ],
              );
            }

            if (totalCount == 0) {
              return BookshelfEmptyView(
                onRefresh: () => context.read<FolderShelfBloc>().add(
                  const FolderShelfLoadRequested(),
                ),
              );
            }

            final comicType = _comicEntryTypeOf(state.mode);
            // 列表里的文件夹都是当前路径的直接子文件夹，路径可直接由当前路径拼出，
            // 避免在 build 里做异步查询。
            String folderPathOf(ComicFolder f) => state.currentPath.isEmpty
                ? '/${f.name}'
                : '${state.currentPath}/${f.name}';
            final navInset = MobileNavScope.maybeInsetOf(context);
            final listPadding = EdgeInsets.fromLTRB(
              10,
              state.selectionMode ? 10 : (state.isRoot ? 10 : 64),
              10,
              navInset > 0 ? navInset + 88 : 88,
            );
            final ids = <_ShelfId>[
              for (final folder in filteredFolders)
                (folder: true, key: folderPathOf(folder)),
              for (final comic in filteredComics)
                (folder: false, key: comicFavoriteKey(comic.from, comic.id)),
            ];
            // 删掉前面的条目时，按稳定标识迁移已有的封面和 PictureBloc。
            final positions = {for (var i = 0; i < ids.length; i++) ids[i]: i};
            int? indexOf(Key key) =>
                key is ValueKey<_ShelfId> ? positions[key.value] : null;
            Widget shelfItemBuilder(BuildContext context, int index) =>
                _ShelfCell(
                  key: ValueKey(ids[index]),
                  index: index,
                  id: ids[index],
                  builder: (coverKey) {
                    if (index < filteredFolders.length) {
                      final folder = filteredFolders[index];
                      final folderPath = folderPathOf(folder);
                      return _ShelfFolderEntry(
                        coverKey: coverKey,
                        folder: folder,
                        folderPath: folderPath,
                        detailed: detailed,
                        comicCount: state.folderComicCounts[folderPath],
                        coverInfo: state.folderCovers[folderPath],
                        onFolderAction: (position) => _showFolderActions(
                          context,
                          folder,
                          folderPath,
                          position,
                        ),
                      );
                    }
                    final comicIndex = index - filteredFolders.length;
                    final comic = filteredComics[comicIndex];
                    return _ShelfComicEntry(
                      key: ValueKey('comic-${comic.from}:${comic.id}'),
                      info: comic,
                      type: comicType,
                      detailed: detailed,
                      // 本地导入漫画本身已是下载记录，再拉插件详情只会
                      // 报「target is not function」。
                      canDownload:
                          state.mode == ShelfPageMode.favorite &&
                          !isLocalComicPluginId(_pluginIdOf(comic)),
                      onComicAction: (info, position) =>
                          _showComicActions(context, info, position),
                      onDownload: (info) =>
                          unawaited(_downloadComicChapters(context, info)),
                    );
                  },
                );

            // 文件夹与漫画混排：详情模式多列懒加载（见 DetailColumnsSliver）。
            // 列数只与视口宽有关，build 期快照一次，不进 SliverLayoutBuilder。
            final columns = detailed
                ? detailColumnCount(
                    MediaQuery.sizeOf(context).width - listPadding.horizontal,
                  )
                : 1;
            // 路径 key：换路径时列表 element 销毁重建，原生 offset 就是 0，
            // 没有 jumpTo 的中间动效（旧列表先闪回顶再换内容，看着像里面滚了一段）。
            // 同路径刷新（如下拉）key 不变，offset 保留。
            final shelfList = detailed
                ? CustomScrollView(
                    key: ValueKey('shelf-${state.currentPath}'),
                    controller: _scrollControllerFor(state.currentPath),
                    // 内容不足一屏时也要能下拉，否则 RefreshIndicator 收不到手势。
                    physics: const AlwaysScrollableScrollPhysics(),
                    slivers: [
                      SliverPadding(
                        padding: listPadding,
                        sliver: DetailColumnsSliver(
                          columns: columns,
                          itemCount: totalCount,
                          itemBuilder: shelfItemBuilder,
                          findItemIndexCallback: indexOf,
                        ),
                      ),
                    ],
                  )
                : GridView.builder(
                    key: ValueKey('shelf-${state.currentPath}'),
                    controller: _scrollControllerFor(state.currentPath),
                    // 内容不足一屏时也要能下拉，否则 RefreshIndicator 收不到手势。
                    physics: const AlwaysScrollableScrollPhysics(),
                    // 悬浮物盖在列表上层：子文件夹有面包屑浮栏，留 64px 顶部滚动边距；
                    // 根目录无顶部悬浮物，选择模式无悬浮物，均保持 10。
                    // 右下角按钮 56px + bottom 16：底部留 88，避免挡住最后一行漫画。
                    padding: listPadding,
                    gridDelegate: buildComicSimplifyEntryGridDelegate(
                      crossAxisCount: phoneColumns,
                    ),
                    itemCount: totalCount,
                    itemBuilder: shelfItemBuilder,
                    findChildIndexCallback: indexOf,
                  );
            // 滚到底部附近时自动加载下一页；droppable 保证并发触发只跑一次。
            final scrollable = NotificationListener<ScrollNotification>(
              onNotification: (notification) {
                if (_motion.busy ||
                    !state.hasMore ||
                    state.isLoading ||
                    state.isLoadingMore) {
                  return false;
                }
                final metrics = notification.metrics;
                if (metrics.axis != Axis.vertical) return false;
                if (metrics.maxScrollExtent - metrics.pixels <= 600) {
                  context.read<FolderShelfBloc>().add(
                    const FolderShelfLoadMoreRequested(),
                  );
                }
                return false;
              },
              child: ShelfDragSelection<_ShelfId>(
                key: _drag,
                ids: ids,
                selected: () {
                  final selection = context.read<FolderShelfBloc>().state;
                  return {
                    for (final path in selection.selectedFolderPaths)
                      (folder: true, key: path),
                    for (final key in selection.selectedComicKeys)
                      (folder: false, key: key),
                  };
                },
                onChanged: (selected) => context.read<FolderShelfBloc>().add(
                  FolderShelfSelectRange(
                    {
                      for (final id in selected)
                        if (id.folder) id.key,
                    },
                    {
                      for (final id in selected)
                        if (!id.folder) id.key,
                    },
                  ),
                ),
                selectionMode: state.selectionMode,
                controller: _scrollControllerFor(state.currentPath),
                child: CoverThumbnailScope(
                  images: _motion.images,
                  child: ComicCoverSurface(key: _viewport, child: shelfList),
                ),
              ),
            );
            return RefreshIndicator(
              onRefresh: () async {
                context.read<FolderShelfBloc>().add(
                  const FolderShelfLoadRequested(),
                );
              },
              child: Stack(
                children: [
                  scrollable,
                  if (state.isLoading || state.isLoadingMore)
                    const Positioned(
                      top: 0,
                      left: 0,
                      right: 0,
                      // 不定长胶囊进度条：颜色取 c.accent，与主题联动。
                      child: CalmProgressBar(height: 3),
                    ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildSelectionBar(BuildContext context, FolderShelfState state) {
    final m = context.calmMetrics;
    final selectionMode = state.selectionMode;
    final hasSelection = state.hasSelection;
    final mode = state.mode;
    final bloc = context.read<FolderShelfBloc>();
    return CalmBatchActionOverlay(
      visible: selectionMode,
      // 移动端悬浮底栏在 extendBody 下盖在页面之上，操作条必须抬到它上面；
      // 平板/桌面与旧版底栏没有这个 scope，取值为 0。
      bottomInset: MobileNavScope.maybeInsetOf(context),
      child: CalmBatchActionBar(
        selectedCount: state.selectedCount,
        onClose: () => bloc.add(const FolderShelfExitSelectionMode()),
        selectAllLabel: t.common.selectAll,
        onSelectAll: () => bloc.add(const FolderShelfSelectAll()),
        actions: [
          if (mode != ShelfPageMode.history)
            Tooltip(
              message: t.bookshelf.folderActions,
              child: IgnorePointer(
                ignoring: !hasSelection,
                child: Opacity(
                  opacity: hasSelection ? 1 : .45,
                  child: CalmPopupMenuButton<String>(
                    icon: Icons.folder_outlined,
                    entries: [
                      CalmPopupMenuEntry.item(
                        value: 'create',
                        label: t.bookshelf.newFolder,
                        icon: Icons.create_new_folder_outlined,
                      ),
                      CalmPopupMenuEntry.item(
                        value: 'move',
                        label: t.bookshelf.moveTo,
                        icon: Icons.drive_file_move_outline,
                      ),
                      CalmPopupMenuEntry.item(
                        value: 'copy',
                        label: t.bookshelf.copyTo,
                        icon: Icons.folder_copy_outlined,
                      ),
                      if (state.selectedFolderPaths.isNotEmpty)
                        CalmPopupMenuEntry.item(
                          value: 'dissolve',
                          label: t.bookshelf.dissolveFolders,
                          icon: Icons.folder_off_outlined,
                        ),
                    ],
                    onSelected: (action) {
                      switch (action) {
                        case 'create':
                          _showCreateFolderDialog(
                            context,
                            selection: bloc.state,
                          );
                        case 'dissolve':
                          _confirmDissolve(
                            context,
                            bloc.state.selectedFolderPaths,
                          );
                        case 'move':
                        case 'copy':
                          _showTargetFolderDialog(
                            context,
                            copy: action == 'copy',
                            onConfirmed: (targets) {
                              if (!mounted) return;
                              _motion.run(
                                action == 'copy'
                                    ? FolderShelfCopySelected(targets)
                                    : FolderShelfMoveSelected(targets),
                              );
                            },
                          );
                      }
                    },
                  ),
                ),
              ),
            ),
          if (mode == ShelfPageMode.favorite)
            CalmIconButton(
              icon: Icons.download_outlined,
              tooltip: t.download.downloadChapters,
              size: m.isMobile ? 34 : 28,
              iconSize: m.isMobile ? 18 : 15,
              onPressed: state.selectedComicKeys.isEmpty
                  ? null
                  : () => _downloadSelectedComics(context, bloc.state),
            ),
          if (mode == ShelfPageMode.download)
            CalmIconButton(
              icon: Icons.file_upload_outlined,
              tooltip: t.bookshelf.batchExport,
              size: m.isMobile ? 34 : 28,
              iconSize: m.isMobile ? 18 : 15,
              onPressed: hasSelection
                  ? () => _batchExportSelected(
                      context,
                      context.read<FolderShelfBloc>().state,
                    )
                  : null,
            ),
          CalmIconButton(
            icon: Icons.delete_outline,
            tooltip: t.common.delete,
            size: m.isMobile ? 34 : 28,
            iconSize: m.isMobile ? 18 : 15,
            onPressed: hasSelection
                ? () => _confirmDeleteSelected(context)
                : null,
          ),
        ],
      ),
    );
  }

  Future<void> _showCreateFolderDialog(
    BuildContext context, {
    FolderShelfState? selection,
  }) async {
    final state = context.read<FolderShelfBloc>().state;
    final folders =
        state.hideFolders || (state.search?.keyword.isNotEmpty ?? false)
        ? await ComicFolderService.listChildFolders(
            state.currentPath,
            _folderTypeOf(state.mode),
          )
        : state.folders;
    if (!context.mounted) return;
    final draft = await showCreateFolderDialog(
      context,
      selection: selection,
      siblingNames: folders.map((f) => f.name),
    );
    if (draft == null || !context.mounted) return;
    if (selection == null) {
      final create = FolderShelfCreateFolder(draft.name);
      if (state.hideFolders ||
          (state.search?.keyword.trim().isNotEmpty ?? false)) {
        context.read<FolderShelfBloc>().add(create);
      } else {
        await _motion.run(create);
      }
    } else {
      await _motion.run(
        FolderShelfMoveSelected(
          const {},
          createFolderName: draft.name,
          sourceFolderPaths: draft.folders,
          sourceComicKeys: draft.comics,
        ),
      );
    }
  }

  Future<void> _confirmDissolve(BuildContext context, Set<String> paths) async {
    final confirmed = await showCalmDialog<bool>(
      context,
      title: t.bookshelf.dissolveFolders,
      icon: Icons.folder_off_outlined,
      tone: CalmTone.danger,
      bodyBuilder: (ctx) => Text(
        t.bookshelf.dissolveDescription,
        style: TextStyle(
          fontSize: ctx.calmMetrics.body,
          color: ctx.calm.text2,
          height: 1.5,
        ),
      ),
      actionsBuilder: (ctx) => [
        CalmButton(
          label: t.common.cancel,
          variant: CalmButtonVariant.ghost,
          onPressed: () => Navigator.of(ctx).pop(false),
        ),
        CalmButton(
          label: t.bookshelf.dissolveFolders,
          variant: CalmButtonVariant.danger,
          onPressed: () => Navigator.of(ctx).pop(true),
        ),
      ],
    );
    if (confirmed == true && context.mounted) {
      await _motion.run(FolderShelfDissolveFolders(paths));
    }
  }

  void _showFolderActions(
    BuildContext context,
    ComicFolder folder,
    String folderPath,
    Offset position,
  ) {
    final canReorder = context.read<FolderShelfBloc>().state.folders.length > 1;
    // 右键 / 长按统一走轻盈上下文菜单（自动避让屏幕边缘）。
    unawaited(
      showCalmContextMenu<String>(
        context,
        globalPosition: position,
        entries: [
          CalmPopupMenuEntry.item(
            onDrag: (position) => _drag.currentState?.dragFromMenu((
              folder: true,
              key: folderPath,
            ), position),
            value: 'multi_select',
            label: t.bookshelf.multiSelect,
            icon: Icons.checklist_rounded,
          ),
          CalmPopupMenuEntry.item(
            value: 'rename',
            label: t.common.rename,
            icon: Icons.drive_file_rename_outline,
          ),
          CalmPopupMenuEntry.item(
            value: 'move',
            label: t.bookshelf.moveTo,
            icon: Icons.drive_file_move_outline,
          ),
          if (canReorder)
            CalmPopupMenuEntry.item(
              value: 'reorder',
              label: t.bookshelf.reorderFolders,
              icon: Icons.reorder_rounded,
            ),
          CalmPopupMenuEntry.item(
            value: 'cover',
            label: t.bookshelf.changeFolderCover,
            icon: Icons.image_outlined,
          ),
          CalmPopupMenuEntry.item(
            value: 'dissolve',
            label: t.bookshelf.dissolveFolders,
            icon: Icons.folder_off_outlined,
          ),
          const CalmPopupMenuEntry.divider(),
          CalmPopupMenuEntry.item(
            value: 'delete',
            label: t.common.delete,
            icon: Icons.delete_outline,
            danger: true,
          ),
        ],
      ).then((value) {
        if (!context.mounted) return;
        switch (value) {
          case 'multi_select':
            context.read<FolderShelfBloc>().add(
              FolderShelfToggleFolderSelection(folderPath),
            );
          case 'dissolve':
            unawaited(_confirmDissolve(context, {folderPath}));
          case 'rename':
            unawaited(_showRenameFolderDialog(context, folder, folderPath));
          case 'reorder':
            unawaited(_showFolderOrderDialog(context));
          case 'move':
            unawaited(
              _showTargetFolderDialog(
                context,
                selectedFolderPaths: {folderPath},
                onConfirmed: (targets) {
                  if (!mounted) return;
                  _motion.run(
                    FolderShelfMoveSelected(
                      targets,
                      sourceFolderPaths: {folderPath},
                    ),
                  );
                },
              ),
            );
          case 'cover':
            unawaited(_chooseFolderCover(context, folder));
          case 'delete':
            unawaited(_confirmDeleteSingleFolder(context, folderPath));
        }
      }),
    );
  }

  /// 打开当前目录的文件夹手动排序弹窗，并在确认后写入排序。
  Future<void> _showFolderOrderDialog(BuildContext context) async {
    final bloc = context.read<FolderShelfBloc>();
    final state = bloc.state;
    if (state.mode == ShelfPageMode.history ||
        state.hideFolders ||
        state.folders.length < 2) {
      return;
    }
    final result = await showFolderOrderDialog(
      context,
      folders: state.folders,
      currentPath: state.currentPath,
      subtitle: state.breadcrumbSegments.join(' / '),
      folderComicCounts: state.folderComicCounts,
      folderCovers: state.folderCovers,
    );
    if (result == null || !context.mounted) return;
    switch (result) {
      case FolderOrderApply(:final orderedSyncIds):
        bloc.add(FolderShelfReorderFolders(orderedSyncIds));
      case FolderOrderReset():
        bloc.add(const FolderShelfResetFolderOrder());
    }
  }

  /// 选择文件夹封面：从文件夹内漫画里挑一本，或恢复自动封面。
  Future<void> _chooseFolderCover(
    BuildContext context,
    ComicFolder folder,
  ) async {
    final choice = await showFolderCoverPicker(context, folder: folder);
    if (choice == null || !context.mounted) return;
    try {
      await ComicFolderService.setFolderCover(folder, choice.comicUniqueKey);
    } catch (e) {
      logger.e(e);
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.toString())));
      }
      return;
    }
    if (!context.mounted) return;
    context.read<FolderShelfBloc>().add(const FolderShelfLoadRequested());
  }

  Future<void> _confirmDeleteSingleFolder(
    BuildContext context,
    String path,
  ) async {
    final confirmed = await showCalmDialog<bool>(
      context,
      title: t.bookshelf.confirmDeleteFolderTitle,
      icon: Icons.delete_outline,
      tone: CalmTone.danger,
      bodyBuilder: (dialogContext) => Text(
        t.bookshelf.confirmDeleteFolderContent,
        style: TextStyle(
          fontSize: dialogContext.calmMetrics.body,
          color: dialogContext.calm.text2,
          height: 1.5,
        ),
      ),
      actionsBuilder: (dialogContext) => [
        CalmButton(
          label: t.common.cancel,
          variant: CalmButtonVariant.ghost,
          onPressed: () => Navigator.of(dialogContext).pop(false),
        ),
        CalmButton(
          label: t.common.delete,
          variant: CalmButtonVariant.danger,
          onPressed: () => Navigator.of(dialogContext).pop(true),
        ),
      ],
    );
    if (confirmed == true && context.mounted) {
      context.read<FolderShelfBloc>().add(FolderShelfDeleteFolder(path));
    }
  }

  Future<void> _showRenameFolderDialog(
    BuildContext context,
    ComicFolder folder,
    String folderPath,
  ) async {
    final controller = TextEditingController(text: folder.name);
    final name = await showCalmDialog<String>(
      context,
      title: t.bookshelf.renameFolder,
      icon: Icons.drive_file_rename_outline,
      bodyBuilder: (dialogContext) => CalmTextField(
        controller: controller,
        hintText: t.common.rename,
        prefixIcon: Icons.folder_outlined,
        onSubmitted: (text) {
          final value = text.trim();
          if (value.isNotEmpty) Navigator.of(dialogContext).pop(value);
        },
      ),
      actionsBuilder: (dialogContext) => [
        CalmButton(
          label: t.common.cancel,
          variant: CalmButtonVariant.ghost,
          onPressed: () => Navigator.of(dialogContext).pop(),
        ),
        CalmButton(
          label: t.common.ok,
          variant: CalmButtonVariant.primary,
          onPressed: () {
            final text = controller.text.trim();
            if (text.isNotEmpty) Navigator.of(dialogContext).pop(text);
          },
        ),
      ],
    );
    controller.dispose();
    if (name != null && name.isNotEmpty && context.mounted) {
      context.read<FolderShelfBloc>().add(
        FolderShelfRenameFolder(folderPath, name),
      );
    }
  }

  static ComicEntryType _comicEntryTypeOf(ShelfPageMode mode) {
    return switch (mode) {
      ShelfPageMode.favorite => ComicEntryType.favorite,
      ShelfPageMode.history => ComicEntryType.history,
      ShelfPageMode.download => ComicEntryType.download,
    };
  }

  void _showComicActions(
    BuildContext context,
    ComicSimplifyEntryInfo info,
    Offset position,
  ) {
    final key = comicFavoriteKey(info.from, info.id);
    _menuComic.value = key;
    unawaited(
      showCalmContextMenu<String>(
        context,
        globalPosition: position,
        entries: [
          CalmPopupMenuEntry.item(
            onDrag: (position) => _drag.currentState?.dragFromMenu((
              folder: false,
              key: comicFavoriteKey(info.from, info.id),
            ), position),
            value: 'multi_select',
            label: t.bookshelf.multiSelect,
            icon: Icons.checklist_rounded,
          ),
          if (context.read<FolderShelfBloc>().state.mode ==
                  ShelfPageMode.favorite &&
              !isLocalComicPluginId(_pluginIdOf(info)))
            CalmPopupMenuEntry.item(
              value: 'download',
              label: t.download.downloadChapters,
              icon: Icons.download_outlined,
            ),
          const CalmPopupMenuEntry.divider(),
          CalmPopupMenuEntry.item(
            value: 'delete',
            label: t.common.delete,
            icon: Icons.delete_outline,
            danger: true,
          ),
        ],
      ).then((value) {
        if (!mounted) return;
        if (_menuComic.value == key) _menuComic.value = null;
        if (!context.mounted) return;
        switch (value) {
          case 'multi_select':
            context.read<FolderShelfBloc>().add(
              FolderShelfToggleComicSelection(key),
            );
          case 'download':
            final key = comicFavoriteKey(info.from, info.id);
            _menuComic.value = key;
            unawaited(_downloadComicChapters(context, info));
          case 'delete':
            final key = comicFavoriteKey(info.from, info.id);
            _menuComic.value = key;
            unawaited(_confirmRemoveComic(context, info));
        }
      }),
    );
  }

  // ==================== 收藏页快捷下载 ====================

  /// 单本快捷下载：停留在收藏页，拉详情 -> 选章节 -> 选文件夹 -> 入队。
  ///
  /// 不跳详情页是刻意的：用户正在书架里批量整理收藏，跳页会打断操作，
  /// 返回时列表滚动位置与选择态都要重建。
  Future<void> _downloadComicChapters(
    BuildContext context,
    ComicSimplifyEntryInfo info,
  ) async {
    final pluginId = _pluginIdOf(info);
    if (pluginId.isEmpty) {
      showErrorToast(
        t.error.missingPluginSource(action: t.download.downloadChapters),
      );
      return;
    }
    final bundle = await _runDownloadLoadingDialog<_ComicDownloadBundle>(
      context,
      message: t.download.fetchingComicDetail,
      task: () => _loadComicDownloadBundle(info, pluginId),
    );
    if (bundle == null || !context.mounted) return;
    if (!bundle.allowDownload) {
      final reason = bundle.allowDownloadReason.trim();
      showInfoToast(reason.isNotEmpty ? reason : t.download.downloadNotAllowed);
      return;
    }
    if (bundle.chapters.isEmpty) {
      showInfoToast(t.download.noDownloadableChapters);
      return;
    }
    await runComicChapterDownloadFlow(
      context,
      from: pluginId,
      comicId: bundle.comicId,
      comicName: bundle.title,
      chapters: bundle.chapters,
      status: bundle.status,
      coverUrl: bundle.coverUrl,
      coverPath: bundle.coverPath,
    );
  }

  /// 多选下载：先选目标文件夹，再把每本漫画的未下载章节全部入队。
  Future<void> _downloadSelectedComics(
    BuildContext context,
    FolderShelfState state,
  ) async {
    final selectedKeys = state.selectedComicKeys.toList();
    if (selectedKeys.isEmpty) return;
    final infos = <ComicSimplifyEntryInfo>[];
    for (final key in selectedKeys) {
      final info = state.comics.firstWhereOrNull(
        (comic) => _comicKeyOf(comic) == key,
      );
      if (info != null) infos.add(info);
    }
    if (infos.isEmpty) return;

    // 只选了一本：走单本流程（章节可选、目标文件夹可改）。
    if (infos.length == 1 && state.selectedFolderPaths.isEmpty) {
      await _downloadComicChapters(context, infos.first);
      return;
    }

    await maybeShowDownloadBatteryHint(context);
    if (!context.mounted) return;

    List<String> targetFolderPaths = const <String>[];
    if (DownloadServiceManager.instance.mode == DownloadTargetMode.local) {
      final setting = ref.read(globalSettingNotifierProvider).bookshelfSetting;
      final sort = setting.rememberDownloadSort ? setting.downloadSort : 'dd';
      final picked = await showFolderTargetPicker(
        context,
        type: ComicFolderType.download,
        multiSelect: false,
        rootEnabled: true,
        allowCreateFolder: true,
        initialSelectedPaths: const {kComicFolderRootPath},
        title: t.download.selectTargetFolder,
        sortAscending: sort == 'da',
      );
      if (picked == null || !context.mounted) return;
      final targetPath = picked.isEmpty ? kComicFolderRootPath : picked.first;
      targetFolderPaths = <String>[targetPath];
    }

    final queued = await _runDownloadLoadingDialog<int>(
      context,
      message: t.download.fetchingComicDetail,
      task: () => _enqueueSelectedComics(infos, targetFolderPaths),
    );
    if (queued == null || !context.mounted) return;
    if (queued == 0) {
      showInfoToast(t.download.noDownloadableChapters);
      return;
    }
    showInfoToast(t.download.batchQueued(count: queued));
    context.read<FolderShelfBloc>().add(const FolderShelfExitSelectionMode());
  }

  /// 逐本拉详情并把未下载章节入队；返回成功入队的漫画数。
  Future<int> _enqueueSelectedComics(
    List<ComicSimplifyEntryInfo> infos,
    List<String> targetFolderPaths,
  ) async {
    var queued = 0;
    for (final info in infos) {
      final pluginId = _pluginIdOf(info);
      if (pluginId.isEmpty) continue;
      try {
        final bundle = await _loadComicDownloadBundle(info, pluginId);
        if (!bundle.allowDownload) continue;
        final tasks = <DownloadTaskJson>[
          for (final chapter in bundle.chapters)
            if (bundle.status.statusOf(chapter) ==
                    ChapterDownloadStatus.notDownloaded ||
                bundle.status.statusOf(chapter) == ChapterDownloadStatus.failed)
              buildChapterDownloadTask(
                from: pluginId,
                comicId: bundle.comicId,
                comicName: bundle.title,
                chapter: chapter,
                coverUrl: bundle.coverUrl,
                coverPath: bundle.coverPath,
                targetFolderPaths: targetFolderPaths,
              ),
        ];
        if (tasks.isEmpty) continue;
        await startDownloadTasks(tasks);
        queued++;
      } catch (e, st) {
        logger.w(
          '收藏页批量下载失败: ${info.from}:${info.id}',
          error: e,
          stackTrace: st,
        );
      }
    }
    return queued;
  }

  Future<void> _confirmRemoveComic(
    BuildContext context,
    ComicSimplifyEntryInfo info,
  ) async {
    final confirmed = await showCalmDialog<bool>(
      context,
      title: t.bookshelf.confirmRemoveComicTitle,
      icon: Icons.delete_outline,
      tone: CalmTone.danger,
      bodyBuilder: (dialogContext) => Text(
        t.bookshelf.confirmRemoveComicContent(title: info.title),
        style: TextStyle(
          fontSize: dialogContext.calmMetrics.body,
          color: dialogContext.calm.text2,
          height: 1.5,
        ),
      ),
      actionsBuilder: (dialogContext) => [
        CalmButton(
          label: t.common.cancel,
          variant: CalmButtonVariant.ghost,
          onPressed: () => Navigator.of(dialogContext).pop(false),
        ),
        CalmButton(
          label: t.common.remove,
          variant: CalmButtonVariant.danger,
          onPressed: () => Navigator.of(dialogContext).pop(true),
        ),
      ],
    );
    if (confirmed == true && context.mounted) {
      final uniqueKey = '${info.from.trim()}:${info.id}';
      final state = context.read<FolderShelfBloc>().state;
      // 历史无 ComicLink：直接软删除历史本体（与旧 LocalShelfPage 一致）。
      if (state.mode == ShelfPageMode.history) {
        await database.histories.markDeletedByKey(uniqueKey);
        if (!context.mounted) return;
        context.read<FolderShelfBloc>().add(const FolderShelfLoadRequested());
        return;
      }
      final folderType = switch (state.mode) {
        ShelfPageMode.favorite => ComicFolderType.favorite,
        ShelfPageMode.download => ComicFolderType.download,
        ShelfPageMode.history => ComicFolderType.history,
      };
      if (state.hideFolders && !state.hideFolderComics) {
        // 平铺列表不显示目录归属：从所有文件夹移除，否则子文件夹里的链接
        // 仍在，刷新后漫画会立刻回来。
        await ComicLinkService.removeComicFromAll(uniqueKey, folderType);
      } else {
        await ComicLinkService.removeComic(
          uniqueKey,
          state.currentPath.isEmpty ? null : state.currentPath,
          folderType,
        );
      }
      if (!context.mounted) return;
      context.read<FolderShelfBloc>().add(const FolderShelfLoadRequested());
    }
  }
}

Future<void> _showTargetFolderDialog(
  BuildContext context, {
  Set<String>? selectedFolderPaths,
  bool copy = false,
  required ValueChanged<Set<String>> onConfirmed,
}) async {
  final state = context.read<FolderShelfBloc>().state;
  final mode = state.mode;
  final sourceFolderPaths = selectedFolderPaths ?? state.selectedFolderPaths;
  final type = _folderTypeOf(mode);
  final allFolders = await ComicFolderService.listAllFolders(
    type,
    sortAscending: state.sortAscending,
  );
  if (!context.mounted) return;
  final syncIdMap = {for (final folder in allFolders) folder.syncId: folder};
  final pathMap = {
    for (final folder in allFolders)
      folder.syncId: ComicFolderService.folderPath(
        folder,
        syncIdMap: syncIdMap,
      ),
  };
  // 排除当前所在文件夹（仅自身）、被选中的文件夹及其子树
  final forbiddenSyncIds = <String>{};
  for (final path in sourceFolderPaths) {
    final folder = allFolders.firstWhereOrNull(
      (f) => pathMap[f.syncId] == path,
    );
    if (folder != null) {
      collectForbiddenSyncIds(folder.syncId, allFolders, forbiddenSyncIds);
    }
  }
  final currentPath = state.currentPath;
  final currentFolder = currentPath.isEmpty
      ? null
      : allFolders.firstWhereOrNull((f) => pathMap[f.syncId] == currentPath);

  // 根目录下移动/复制时禁用根目录目标（留在原地无意义）；
  // 平铺模式下选中的漫画可能来自子文件夹，移动到根目录是有效操作。
  final flat = state.hideFolders && !state.hideFolderComics;
  final picked = await showFolderTargetPicker(
    context,
    type: type,
    allowCreateFolder: false,
    title: copy ? t.bookshelf.copyTo : t.bookshelf.moveTo,
    multiSelect: copy || sourceFolderPaths.isEmpty,
    shelf: state,
    availableFolders: allFolders,
    disabledSyncIds: forbiddenSyncIds,
    rootEnabled: flat || currentPath.isNotEmpty,
    currentSyncId: flat ? null : currentFolder?.syncId,
    sortAscending: state.sortAscending,
  );
  if (!context.mounted || picked == null || picked.isEmpty) return;
  onConfirmed(picked);
}

ComicFolderType _folderTypeOf(ShelfPageMode mode) {
  return switch (mode) {
    ShelfPageMode.favorite => ComicFolderType.favorite,
    ShelfPageMode.download => ComicFolderType.download,
    ShelfPageMode.history => ComicFolderType.history,
  };
}

Future<void> _importExternalComic(BuildContext context) async {
  final choice = await showCalmDialog<String>(
    context,
    title: t.bookshelf.importExternalComic,
    icon: Icons.library_add_outlined,
    bodyBuilder: (dialogContext) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!BreezePlatform.isIOS && !isOhos)
          CalmListTile(
            leading: Icon(
              Icons.folder_open_outlined,
              size: dialogContext.calmMetrics.iconButtonIconSize,
              color: dialogContext.calm.accent,
            ),
            title: t.bookshelf.importExternalFolder,
            subtitle: t.bookshelf.importExternalFolderHint,
            onTap: () => Navigator.of(dialogContext).pop('folder'),
          ),
        CalmListTile(
          leading: Icon(
            Icons.archive_outlined,
            size: dialogContext.calmMetrics.iconButtonIconSize,
            color: dialogContext.calm.accent,
          ),
          title: t.bookshelf.importExternalArchive,
          subtitle: t.bookshelf.importExternalArchiveHint,
          onTap: () => Navigator.of(dialogContext).pop('archive'),
        ),
      ],
    ),
    actionsBuilder: (dialogContext) => [
      CalmButton(
        label: t.common.cancel,
        variant: CalmButtonVariant.ghost,
        onPressed: () => Navigator.of(dialogContext).pop(),
      ),
    ],
  );
  if (choice == null) return;

  try {
    final picked = choice == 'folder'
        ? await pickLocalComicDirectory()
        : await pickLocalComicArchive();
    if (picked == null) return;
    if (!context.mounted) return;
    showSuccessToast(t.bookshelf.importExternalStarted);

    final result = await importLocalComic(
      sourcePath: picked.path,
      isDirectory: picked.isDirectory,
      cleanupRoot: picked.cleanupRoot,
      uncategorizedName: t.bookshelf.importUncategorized,
    );

    if (!context.mounted) return;
    showSuccessToast(
      t.bookshelf.importExternalCompleted(
        title: result.title,
        chapters: result.chapterCount,
        images: result.imageCount,
      ),
    );
    context.read<FolderShelfBloc>().add(const FolderShelfLoadRequested());
  } catch (e, st) {
    logger.e(e, stackTrace: st);
    if (!context.mounted) return;
    showErrorToast(t.error.importFailed(error: e.toString()));
  }
}

Future<void> _importComic(BuildContext context) async {
  String? importRoot;
  String? cleanupDir;
  try {
    if (BreezePlatform.isAndroid) {
      importRoot = await pickComicZipAndroid();
      if (importRoot != null) {
        cleanupDir = p.dirname(p.dirname(importRoot));
      }
    } else {
      final file = await openFile(
        acceptedTypeGroups: [
          const XTypeGroup(
            label: 'zip',
            extensions: ['zip'],
            uniformTypeIdentifiers: ['public.zip-archive'],
          ),
        ],
      );
      importRoot = file?.path;
    }
    if (importRoot == null || importRoot.trim().isEmpty) return;

    if (!context.mounted) return;
    showSuccessToast(t.bookshelf.importStarted);

    final result = await importComicFromZip(
      importRoot,
      cleanupDir: cleanupDir,
      onConfirmOverwrite: (title) =>
          _confirmComicImportOverwrite(context, title),
    );

    if (!context.mounted) return;
    showSuccessToast(t.bookshelf.importCompleted(title: result.title));
    context.read<FolderShelfBloc>().add(const FolderShelfLoadRequested());
  } on ComicImportCancelledException catch (e, st) {
    logger.e(e, stackTrace: st);
    if (!context.mounted) return;
    showErrorToast(t.common.cancelled);
  } catch (e) {
    logger.e(e);
    if (!context.mounted) return;
    showErrorToast(t.error.importFailed(error: e.toString()));
  }
}

Future<bool> _confirmComicImportOverwrite(
  BuildContext context,
  String title,
) async {
  final result = await showCalmDialog<bool>(
    context,
    title: t.bookshelf.comicExists,
    icon: Icons.file_download_outlined,
    tone: CalmTone.warning,
    bodyBuilder: (dialogContext) => Text(
      t.bookshelf.confirmOverwriteImport(title: title),
      style: TextStyle(
        fontSize: dialogContext.calmMetrics.body,
        color: dialogContext.calm.text2,
        height: 1.5,
      ),
    ),
    actionsBuilder: (dialogContext) => [
      CalmButton(
        label: t.common.cancel,
        variant: CalmButtonVariant.ghost,
        onPressed: () => Navigator.of(dialogContext).pop(false),
      ),
      CalmButton(
        label: t.common.overwrite,
        variant: CalmButtonVariant.primary,
        onPressed: () => Navigator.of(dialogContext).pop(true),
      ),
    ],
  );
  return result ?? false;
}

Future<void> _batchExportSelected(
  BuildContext context,
  FolderShelfState state,
) async {
  final selectedComics = state.comics
      .where(
        (c) => state.selectedComicKeys.contains('${c.from.trim()}:${c.id}'),
      )
      .toList();

  if (selectedComics.isEmpty) {
    showInfoToast(t.bookshelf.noExportableComics);
    return;
  }

  try {
    final success = await batchExportComics(
      context: context,
      comics: selectedComics,
    );
    if (!context.mounted) return;
    showSuccessToast(
      t.bookshelf.batchExportCompleted(
        success: success,
        total: selectedComics.length,
      ),
    );
    context.read<FolderShelfBloc>().add(const FolderShelfExitSelectionMode());
  } catch (e) {
    logger.e(e);
    if (!context.mounted) return;
    showErrorToast(t.bookshelf.batchExportFailed(error: e.toString()));
  }
}

Future<void> _confirmDeleteSelected(BuildContext context) async {
  final confirmed = await showCalmDialog<bool>(
    context,
    title: t.bookshelf.confirmDeleteSelectedTitle,
    icon: Icons.delete_outline,
    tone: CalmTone.danger,
    bodyBuilder: (dialogContext) => Text(
      t.bookshelf.confirmDeleteSelectedContent,
      style: TextStyle(
        fontSize: dialogContext.calmMetrics.body,
        color: dialogContext.calm.text2,
        height: 1.5,
      ),
    ),
    actionsBuilder: (dialogContext) => [
      CalmButton(
        label: t.common.cancel,
        variant: CalmButtonVariant.ghost,
        onPressed: () => Navigator.of(dialogContext).pop(false),
      ),
      CalmButton(
        label: t.common.delete,
        variant: CalmButtonVariant.danger,
        onPressed: () => Navigator.of(dialogContext).pop(true),
      ),
    ],
  );
  if (confirmed == true && context.mounted) {
    context.read<FolderShelfBloc>().add(const FolderShelfDeleteSelected());
  }
}

/// 文件夹行：只订阅自己的选中态 + 选择模式。
///
/// 顶层 buildWhen 已跳过纯选中变化，这里的 select 让点选时只有相关行重建，
/// 封面/整表不动（见 _buildBody 注释）。
/// 注意：select 只能出现在行 widget 内部，不能直接写在 sliver 的 itemBuilder 里
///（会触发 widget is! SliverWithKeepAliveWidget 断言）。
class _ShelfFolderEntry extends StatelessWidget {
  const _ShelfFolderEntry({
    required this.folder,
    required this.folderPath,
    required this.coverKey,
    required this.detailed,
    this.comicCount,
    this.coverInfo,
    required this.onFolderAction,
  });

  final ComicFolder folder;
  final String folderPath;
  final Key coverKey;
  final bool detailed;
  final int? comicCount;
  final ComicSimplifyEntryInfo? coverInfo;
  final void Function(Offset position) onFolderAction;

  @override
  Widget build(BuildContext context) {
    final selectionMode = context.select(
      (FolderShelfBloc bloc) => bloc.state.selectionMode,
    );
    final isSelected = context.select(
      (FolderShelfBloc bloc) =>
          bloc.state.selectedFolderPaths.contains(folderPath),
    );
    return FolderShelfItem(
      coverKey: coverKey,
      folder: folder,
      selectionMode: selectionMode,
      isSelected: isSelected,
      detailed: detailed,
      comicCount: comicCount,
      coverInfo: coverInfo,
      onTap: selectionMode
          ? () => context.read<FolderShelfBloc>().add(
              FolderShelfToggleFolderSelection(folderPath),
            )
          : () => context.read<FolderShelfBloc>().add(
              FolderShelfEnterFolder(folderPath),
            ),
      onLongPress: (details) {
        if (selectionMode) {
          context.read<FolderShelfBloc>().add(
            FolderShelfToggleFolderSelection(folderPath),
          );
        } else {
          onFolderAction(details.globalPosition);
        }
      },
      onSecondaryTapDown: selectionMode
          ? null
          : (details) => onFolderAction(details.globalPosition),
    );
  }
}

/// 漫画行：只订阅自己的选中态 + 选择模式，同上。
class _ShelfComicEntry extends StatelessWidget {
  const _ShelfComicEntry({
    super.key,
    required this.info,
    required this.type,
    required this.detailed,
    required this.onComicAction,
    this.canDownload = false,
    this.onDownload,
  });

  final ComicSimplifyEntryInfo info;
  final ComicEntryType type;
  final bool detailed;
  final void Function(ComicSimplifyEntryInfo info, Offset position)
  onComicAction;

  /// 是否提供卡片上的一键下载（收藏页才有）。
  final bool canDownload;
  final ValueChanged<ComicSimplifyEntryInfo>? onDownload;

  @override
  Widget build(BuildContext context) {
    final selectionMode = context.select(
      (FolderShelfBloc bloc) => bloc.state.selectionMode,
    );
    final comicKey = '${info.from.trim()}:${info.id}';
    final isSelected = context.select(
      (FolderShelfBloc bloc) => bloc.state.selectedComicKeys.contains(comicKey),
    );
    final downloadHandler = onDownload;
    return ComicSimplifyEntry(
      info: info,
      type: type,
      selectionMode: selectionMode,
      isSelected: isSelected,
      detailed: detailed,
      onDownload: canDownload && !selectionMode && downloadHandler != null
          ? () => downloadHandler(info)
          : null,
      refresh: () =>
          context.read<FolderShelfBloc>().add(const FolderShelfLoadRequested()),
      onTapOverride: selectionMode
          ? (info) => context.read<FolderShelfBloc>().add(
              FolderShelfToggleComicSelection(comicKey),
            )
          : null,
      onLongPressOverride: (info, details) {
        if (selectionMode) {
          context.read<FolderShelfBloc>().add(
            FolderShelfToggleComicSelection(comicKey),
          );
        } else {
          onComicAction(info, details.globalPosition);
        }
      },
      onSecondaryTapDown: selectionMode
          ? null
          : (info, details) => onComicAction(info, details.globalPosition),
    );
  }
}

/// 收藏页快捷下载用的详情包：在线目录 + 下载状态一次取齐。
class _ComicDownloadBundle {
  const _ComicDownloadBundle({
    required this.comicId,
    required this.title,
    required this.coverUrl,
    required this.coverPath,
    required this.allowDownload,
    required this.allowDownloadReason,
    required this.chapters,
    required this.status,
  });

  final String comicId;
  final String title;
  final String coverUrl;
  final String coverPath;
  final bool allowDownload;
  final String allowDownloadReason;
  final List<DownloadChapter> chapters;
  final EpisodeDownloadStatusState status;
}

String _pluginIdOf(ComicSimplifyEntryInfo info) =>
    (info.source.trim().isNotEmpty ? info.source : info.from).trim();

String _comicKeyOf(ComicSimplifyEntryInfo info) =>
    '${info.from.trim()}:${info.id}';

/// 拉详情 + 已下载章节 + 未完成任务快照。
Future<_ComicDownloadBundle> _loadComicDownloadBundle(
  ComicSimplifyEntryInfo info,
  String pluginId,
) async {
  const adapter = DownloadChapterAdapter();
  final detail = await getComicDetailByPlugin(
    info.id,
    pluginId,
    pluginId: pluginId,
  );
  final comicId = detail.comicId;
  final downloadedIds = await DownloadServiceManager.instance
      .downloadedChapterIds(from: pluginId, comicId: comicId);
  final tasks = await database.downloadTasks.listByComicId(comicId);
  final cover = detail.normalInfo.comicInfo.cover;
  return _ComicDownloadBundle(
    comicId: comicId,
    title: detail.normalInfo.comicInfo.title,
    coverUrl: cover.url,
    coverPath: cover.path,
    allowDownload: detail.normalInfo.allowDownload,
    allowDownloadReason: detail.normalInfo.allowDownloadReason,
    chapters: [for (final ep in detail.normalInfo.eps) adapter.fromEp(ep)],
    status: EpisodeDownloadStatusState(
      downloadedIds: downloadedIds,
      taskSnaps: buildChapterTaskSnaps(tasks, from: pluginId, comicId: comicId),
    ),
  );
}

/// 带取消按钮的加载弹窗：任务结束后自动关闭并返回结果，取消则返回 null。
Future<T?> _runDownloadLoadingDialog<T>(
  BuildContext context, {
  required String message,
  required Future<T> Function() task,
}) {
  return showCalmDialog<T>(
    context,
    title: message,
    icon: Icons.download_outlined,
    bodyBuilder: (_) => _LoadingTaskRunner<T>(task: task),
    actionsBuilder: (dialogContext) => [
      CalmButton(
        label: t.common.cancel,
        variant: CalmButtonVariant.ghost,
        onPressed: () => Navigator.of(dialogContext).pop(),
      ),
    ],
  );
}

/// 在弹窗内执行异步任务，完成后带结果关闭弹窗。
///
/// 用户取消会先销毁本 widget，[mounted] 为 false 时不再 pop，避免二次关闭。
class _LoadingTaskRunner<T> extends StatefulWidget {
  const _LoadingTaskRunner({required this.task});

  final Future<T> Function() task;

  @override
  State<_LoadingTaskRunner<T>> createState() => _LoadingTaskRunnerState<T>();
}

class _LoadingTaskRunnerState<T> extends State<_LoadingTaskRunner<T>> {
  @override
  void initState() {
    super.initState();
    unawaited(_run());
  }

  Future<void> _run() async {
    T? value;
    Object? failure;
    try {
      value = await widget.task();
    } catch (e, st) {
      failure = e;
      logger.e('快捷下载获取信息失败', error: e, stackTrace: st);
    }
    if (!mounted) return;
    Navigator.of(context).pop(value);
    if (failure != null) {
      showErrorToast(failure.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 12),
      child: Center(child: CalmLoading(size: 22)),
    );
  }
}
