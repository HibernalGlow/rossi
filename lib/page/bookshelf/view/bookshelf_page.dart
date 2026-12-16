import 'dart:async';

import 'package:auto_route/auto_route.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/provider/global_setting_provider.dart';
import 'package:zephyr/provider/plugin_registry_provider.dart';
import 'package:zephyr/provider/local_preference_provider.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/page/bookshelf/bookshelf.dart';
import 'package:zephyr/page/search/widget/search_input_dialog.dart';
import 'package:zephyr/plugin/plugin_registry_service.dart';
import 'package:zephyr/ui/ui.dart';
import 'package:zephyr/util/async/debouncer.dart';
import 'package:zephyr/widgets/toast.dart';

@RoutePage()
class BookshelfPage extends ConsumerWidget {
  const BookshelfPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bookshelfSetting = ref
        .read(globalSettingNotifierProvider)
        .bookshelfSetting;
    return MultiBlocProvider(
      providers: [
        BlocProvider<BookshelfSearchCubit>(
          create: (context) => BookshelfSearchCubit(
            favorite: SearchStatusState(
              sort: bookshelfSetting.rememberFavoriteSort
                  ? bookshelfSetting.favoriteSort
                  : 'dd',
            ),
            history: SearchStatusState(
              sort: bookshelfSetting.rememberHistorySort
                  ? bookshelfSetting.historySort
                  : 'dd',
            ),
            download: SearchStatusState(
              sort: bookshelfSetting.rememberDownloadSort
                  ? bookshelfSetting.downloadSort
                  : 'dd',
            ),
          ),
        ),
      ],
      child: _BookshelfPageContent(
        initialIndex: bookshelfSetting.homePageIndex,
      ),
    );
  }
}

class _BookshelfPageContent extends ConsumerStatefulWidget {
  const _BookshelfPageContent({required this.initialIndex});

  final int initialIndex;

  @override
  ConsumerState<_BookshelfPageContent> createState() =>
      _BookshelfPageContentState();
}

class _BookshelfPageContentState extends ConsumerState<_BookshelfPageContent>
    with SingleTickerProviderStateMixin {
  late final List<String> _labels = [
    t.bookshelf.favorite,
    t.bookshelf.history,
    t.bookshelf.download,
  ];

  late int _currentIndex;
  late final TabController _tabController;
  final List<int> _refreshSignals = [0, 0, 0];
  final FocusNode _searchFocusNode = FocusNode();
  // 关键词防抖：短时间内连续输入只保留最后一次，停顿后才真正写入过滤；
  // 回车提交走 onSubmitted 立即生效，不经过这里。
  final _keywordDebouncers = {
    for (final mode in ShelfPageMode.values) mode: Debouncer(milliseconds: 500),
  };
  List<String> _lastAvailableSources = const <String>[];
  bool _isSearchExpanded = false;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex.clamp(0, _labels.length - 1);
    _tabController = TabController(
      initialIndex: _currentIndex,
      length: _labels.length,
      vsync: this,
    )..addListener(_handleTabControllerChanged);
    _syncSourcesFromRegistry(ref.read(pluginRegistryProvider).plugins);
  }

  @override
  void dispose() {
    _tabController
      ..removeListener(_handleTabControllerChanged)
      ..dispose();
    _searchFocusNode.dispose();
    for (final debouncer in _keywordDebouncers.values) {
      debouncer.cancel();
    }
    super.dispose();
  }

  Future<void> _refreshExternalSources() async {
    final db = databaseOrNull;
    if (db == null) return;
    try {
      final active = await db.downloads.listActiveSources();
      if (!mounted) return;
      final plugins = context.read<PluginRegistryCubit>().state.plugins;
      final external = active
          .where((s) => s != 'local' && !plugins.containsKey(s))
          .toSet()
          .toList()
        ..sort();
      if (listEquals(_externalSources, external)) return;
      _externalSources = external;
      _syncSourcesFromRegistry(plugins);
      setState(() {});
    } catch (_) {
      // 外部来源扫描失败不阻断书架正常加载。
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = MediaQuery.sizeOf(context).width >= 600;
    final c = context.calm;
    final m = context.calmMetrics;

    // 插件可用性（启用/删除）变化才刷新书架：用 revision 做 select 去重，
    // 等价于旧 BlocListener 的 listenWhen。
    ref.listen(
      pluginRegistryProvider.select(
        (registry) => _pluginAvailabilityRevision(registry.plugins),
      ),
      (previous, next) {
        _syncSourcesFromRegistry(ref.read(pluginRegistryProvider).plugins);
        _triggerRefreshAll();
      },
    );

    return Scaffold(
      backgroundColor: c.bg,
      appBar: CalmStatusBar(color: c.surface),
      body: SafeArea(
        child: Column(
          children: [
            // 与 PluginHomeScaffold 顶栏同款：表面色 + 底部分隔线，
            // 分类标签使用同一套下划线样式。
            Container(
              constraints: BoxConstraints(minHeight: m.appBarHeight),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: c.surface,
                border: Border(bottom: BorderSide(color: c.border)),
              ),
              child: isDesktop ? _buildDesktopHeader() : _buildMobileHeader(),
            ),
            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  FolderShelfPage(
                    mode: ShelfPageMode.favorite,
                    refreshSignal: _refreshSignals[0],
                    isActive: _currentIndex == 0,
                  ),
                  FolderShelfPage(
                    mode: ShelfPageMode.history,
                    refreshSignal: _refreshSignals[1],
                    isActive: _currentIndex == 1,
                  ),
                  FolderShelfPage(
                    mode: ShelfPageMode.download,
                    refreshSignal: _refreshSignals[2],
                    isActive: _currentIndex == 2,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDesktopHeader() {
    return Row(
      children: [
        _buildTabs(),
        const SizedBox(width: 24),
        Expanded(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.start,
            children: [
              Flexible(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 400),
                  child: _buildShelfSearchField(autoExpand: false),
                ),
              ),
              const SizedBox(width: 8),
              _buildFilterButton(onPressed: _openFilter),
            ],
          ),
        ),
      ],
    );
  }

  /// 筛选入口。当前 tab 存在非默认筛选条件时在图标上挂个小圆点，
  /// 让用户在收起弹窗后仍知道筛选是生效的。
  Widget _buildFilterButton({required VoidCallback onPressed}) {
    return BlocBuilder<BookshelfSearchCubit, BookshelfSearchState>(
      // 只关心当前 tab 的排序与源勾选：输入关键词、切换别 tab 的源都不必重建。
      buildWhen: (previous, current) {
        final mode = _currentMode();
        final before = previous.stateOf(mode);
        final after = current.stateOf(mode);
        return before.sort != after.sort ||
            !listEquals(before.sources, after.sources);
      },
      builder: (context, searchState) {
        return Consumer(
          builder: (context, ref, _) {
            // 只有「隐藏文件夹」或「隐藏文件夹及内部漫画」会影响圆点，其余全局设置变化直接跳过。
            final (hideFolders, hideFolderComics) = ref.watch(
              globalSettingNotifierProvider.select(
                (state) => (
                  _hideFoldersOf(_currentMode(), state.bookshelfSetting),
                  _hideFolderComicsOf(_currentMode(), state.bookshelfSetting),
                ),
              ),
            );
            final c = context.calm;
            final hasActiveFilter = _hasActiveFilter(
              searchState,
              hideFolders || hideFolderComics,
            );
            return Stack(
              clipBehavior: Clip.none,
              children: [
                CalmIconButton(
                  icon: Icons.tune_rounded,
                  tooltip: t.bookshelf.filter,
                  selected: hasActiveFilter,
                  onPressed: onPressed,
                ),
                // 筛选生效时右上角挂个小圆点：收起弹窗后仍能一眼看到状态。
                if (hasActiveFilter)
                  Positioned(
                    right: 2,
                    top: 2,
                    child: IgnorePointer(
                      child: Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          color: c.accent,
                          shape: BoxShape.circle,
                          border: Border.all(color: c.surface, width: 1.5),
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        );
      },
    );
  }

  /// 该 tab 实际生效的排序：历史模式下残留的 `vd`/`va` 或异常值一律归一化为
  /// 默认 `dd`。`_openFilter` 的初始值与「是否有筛选」的判定必须共用它，
  /// 否则会出现顶栏亮着圆点、点开却是默认值且重置禁用的矛盾。
  String _effectiveSort(ShelfPageMode mode, String rawSort) {
    return switch ((mode, rawSort)) {
      (ShelfPageMode.favorite || ShelfPageMode.download, 'vd' || 'va') =>
        rawSort,
      (_, 'da') => 'da',
      _ => 'dd',
    };
  }

  /// 各 tab 的「隐藏文件夹」开关；历史没有文件夹体系，恒为 false。
  bool _hideFoldersOf(ShelfPageMode mode, BookshelfSettingState setting) {
    return switch (mode) {
      ShelfPageMode.favorite => setting.hideFavoriteFolders,
      ShelfPageMode.download => setting.hideDownloadFolders,
      ShelfPageMode.history => false,
    };
  }

  /// 各 tab 的「隐藏文件夹及内部漫画」开关；历史没有文件夹体系，恒为 false。
  bool _hideFolderComicsOf(ShelfPageMode mode, BookshelfSettingState setting) {
    return switch (mode) {
      ShelfPageMode.favorite => setting.hideFavoriteFolderComics,
      ShelfPageMode.download => setting.hideDownloadFolderComics,
      ShelfPageMode.history => false,
    };
  }

  /// 非默认筛选判定：自定义排序、隐藏文件夹，或只勾选了部分漫画源。
  bool _hasActiveFilter(BookshelfSearchState searchState, bool hideFolders) {
    final mode = _currentMode();
    final current = searchState.stateOf(mode);
    if (_effectiveSort(mode, current.sort) != 'dd') {
      return true;
    }
    if (hideFolders) {
      return true;
    }
    final availableSources = _lastAvailableSources;
    if (availableSources.isNotEmpty) {
      final selectedCount = current.sources
          .where(availableSources.contains)
          .toSet()
          .length;
      if (selectedCount > 0 && selectedCount < availableSources.length) {
        return true;
      }
    }
    return false;
  }

  /// 展开移动端搜索栏。挂载的 SearchQueryField 自带 autoExpand，
  /// 首帧后自动聚焦，键盘随之弹出。
  void _expandSearch() {
    if (_isSearchExpanded) {
      return;
    }
    setState(() => _isSearchExpanded = true);
  }

  /// 退出搜索：先收起键盘；若有关键词则清空并刷新列表，再收起搜索栏。
  /// 输入框内的 × 只清空文字，方便继续输入。
  void _exitSearch() {
    _keywordDebouncers[_currentMode()]!.cancel();
    _searchFocusNode.unfocus();
    if (_currentSearchState().keyword.isNotEmpty) {
      _setKeyword('');
      _triggerRefresh(goTop: true);
    }
    if (_isSearchExpanded) {
      setState(() => _isSearchExpanded = false);
    }
  }

  /// 展开态打开筛选：弹窗会抢走焦点，关闭后若还在搜索态则恢复聚焦，键盘回来接着输。
  Future<void> _openFilterFromSearch() async {
    await _openFilter();
    if (mounted && _isSearchExpanded) {
      _searchFocusNode.requestFocus();
    }
  }

  Widget _buildMobileHeader() {
    if (_isSearchExpanded) {
      return Row(
        children: [
          CalmIconButton(
            icon: Icons.arrow_back_rounded,
            tooltip: t.common.back,
            onPressed: _exitSearch,
          ),
          const SizedBox(width: 4),
          Expanded(child: _buildShelfSearchField(autoExpand: true)),
          const SizedBox(width: 4),
          _buildFilterButton(onPressed: _openFilterFromSearch),
        ],
      );
    }

    return Row(
      children: [
        _buildTabs(),
        const Spacer(),
        CalmIconButton(
          icon: Icons.search_rounded,
          tooltip: t.common.search,
          onPressed: _expandSearch,
        ),
        const SizedBox(width: 6),
        _buildFilterButton(onPressed: _openFilter),
      ],
    );
  }

  /// 与首页插件分类一致的下划线标签栏，和 [TabBarView] 共用同一控制器。
  Widget _buildTabs() {
    return CalmUnderlineTabBar(controller: _tabController, labels: _labels);
  }

  /// 关键词防抖写入。mode 在调用时快照，避免防抖期间切 tab 把词写到别的 tab。
  void _setKeywordDebounced(ShelfPageMode mode, String keyword) {
    _keywordDebouncers[mode]!.run(() {
      if (!mounted) {
        return;
      }
      final cubit = context.read<BookshelfSearchCubit>();
      if (cubit.state.stateOf(mode).keyword == keyword) {
        return;
      }
      cubit.setKeyword(mode, keyword);
    });
  }

  /// 宽屏常驻搜索框，手机从顶栏展开。提交后保持焦点，可继续改词。
  Widget _buildShelfSearchField({required bool autoExpand}) {
    final mode = _currentMode();
    return BlocBuilder<BookshelfSearchCubit, BookshelfSearchState>(
      buildWhen: (prev, curr) =>
          prev.stateOf(mode).keyword != curr.stateOf(mode).keyword,
      builder: (context, state) {
        return SearchQueryField(
          // 切换标签时重建编辑器，各标签独立保留关键词。
          key: ValueKey('shelf_search_$_currentIndex'),
          query: state.stateOf(mode).keyword,
          autoExpand: autoExpand,
          editInPlace: true,
          animateEntrance: autoExpand,
          focusNode: _searchFocusNode,
          closeOnSubmit: false,
          hintText: t.bookshelf.searchList,
          semanticLabel: t.bookshelf.searchList,
          onChanged: (keyword) {
            if (keyword.isEmpty) {
              // 清空是明确的单次操作，立即生效，不走防抖。
              _keywordDebouncers[mode]!.cancel();
              if (_currentSearchState().keyword.isNotEmpty) {
                _setKeyword('');
                _triggerRefresh(goTop: true);
              }
              return;
            }
            _setKeywordDebounced(mode, keyword);
          },
          onSubmitted: (keyword) {
            _keywordDebouncers[mode]!.cancel();
            _setKeyword(keyword.trim());
            _triggerRefresh(goTop: true);
          },
        );
      },
    );
  }

  void _handleTabControllerChanged() {
    if (!mounted || _currentIndex == _tabController.index) {
      return;
    }
    setState(() {
      _currentIndex = _tabController.index;
    });
  }

  ShelfPageMode _currentMode() {
    return switch (_currentIndex) {
      0 => ShelfPageMode.favorite,
      1 => ShelfPageMode.history,
      2 => ShelfPageMode.download,
      _ => ShelfPageMode.favorite,
    };
  }

  void _maybePersistSort(ShelfPageMode mode, String sort) {
    final settingNotifier = ref.read(globalSettingNotifierProvider.notifier);
    final setting = settingNotifier.currentState.bookshelfSetting;
    final shouldPersist = switch (mode) {
      ShelfPageMode.favorite => setting.rememberFavoriteSort,
      ShelfPageMode.history => setting.rememberHistorySort,
      ShelfPageMode.download => setting.rememberDownloadSort,
    };
    if (!shouldPersist) return;
    settingNotifier.updateBookshelfSetting(
      (current) => switch (mode) {
        ShelfPageMode.favorite => current.copyWith(favoriteSort: sort),
        ShelfPageMode.history => current.copyWith(historySort: sort),
        ShelfPageMode.download => current.copyWith(downloadSort: sort),
      },
    );
  }

  SearchStatusState _currentSearchState() {
    final cubit = context.read<BookshelfSearchCubit>();
    return cubit.state.stateOf(_currentMode());
  }

  void _setKeyword(String keyword) {
    context.read<BookshelfSearchCubit>().setKeyword(_currentMode(), keyword);
  }

  void _triggerRefresh({bool goTop = false}) {
    setState(() {
      _refreshSignals[_currentIndex] = _refreshSignals[_currentIndex] + 1;
    });
  }

  void _triggerRefreshAll() {
    if (!mounted) {
      return;
    }
    setState(() {
      for (var i = 0; i < _refreshSignals.length; i++) {
        _refreshSignals[i] = _refreshSignals[i] + 1;
      }
    });
  }

  Future<void> _openFilter() async {
    final searchCubit = context.read<BookshelfSearchCubit>();
    final currentMode = _currentMode();
    final current = searchCubit.state.stateOf(currentMode);
    final sourceOptions = _buildFilterSourceOptions();
    final availableSources = sourceOptions
        .map((source) => source.pluginId)
        .toList();

    if (availableSources.isEmpty && currentMode == ShelfPageMode.history) {
      showInfoToast(t.bookshelf.noFilterSource);
      return;
    }

    final globalSettingState = ref.read(globalSettingNotifierProvider);
    final initialHideFolders = _hideFoldersOf(
      currentMode,
      globalSettingState.bookshelfSetting,
    );
    final initialHideFolderComics = _hideFolderComicsOf(
      currentMode,
      globalSettingState.bookshelfSetting,
    );

    var selectedSources = current.sources
        .where(availableSources.contains)
        .toSet();
    if (selectedSources.isEmpty) {
      selectedSources = availableSources.toSet();
    }

    final result = await showBookshelfFilterSheet(
      context,
      mode: currentMode,
      initialSort: _effectiveSort(currentMode, current.sort),
      initialSources: selectedSources,
      availableSources: availableSources,
      sourceOptions: sourceOptions,
      initialHideFolders: initialHideFolders,
      initialHideFolderComics: initialHideFolderComics,
      initialGridColumns: ref
          .read(localPreferenceProvider)
          .bookshelf
          .gridColumns,
    );

    if (result == null || !mounted) return;

    if (context.calmMetrics.isPhone) {
      unawaited(
        ref
            .read(localPreferenceProvider.notifier)
            .setBookshelfGridColumns(result.gridColumns),
      );
    }

    ref
        .read(globalSettingNotifierProvider.notifier)
        .updateBookshelfSetting(
          (setting) => switch (currentMode) {
            ShelfPageMode.favorite => setting.copyWith(
              hideFavoriteFolders: result.hideFolders,
              hideFavoriteFolderComics: result.hideFolderComics,
            ),
            ShelfPageMode.download => setting.copyWith(
              hideDownloadFolders: result.hideFolders,
              hideDownloadFolderComics: result.hideFolderComics,
            ),
            ShelfPageMode.history => setting,
          },
        );
    searchCubit.setSort(currentMode, result.sort);
    _maybePersistSort(currentMode, result.sort);

    final nextSources = result.sources.toList();
    searchCubit.setSources(currentMode, nextSources);
    _triggerRefresh(goTop: true);
  }

  List<BookshelfFilterSourceOption> _buildFilterSourceOptions() {
    final registry = ref.read(pluginRegistryProvider);
    final sourceOptions = PluginRegistryService.I.sortPlugins(
      registry.plugins.values.where(
        (plugin) => plugin.isEnabled && !plugin.isDeleted,
      ),
    );
    return sourceOptions
        .map(
          (plugin) => BookshelfFilterSourceOption(
            pluginId: plugin.uuid,
            title: registry.pluginName(plugin.uuid),
          ),
        )
        .toList();
  }

  void _syncSourcesFromRegistry(Map<String, PluginRuntimeState> pluginStates) {
    final available =
        pluginStates.values
            .where((plugin) => plugin.isEnabled && !plugin.isDeleted)
            .map((plugin) => plugin.uuid)
            .toList()
          ..sort();

    if (listEquals(_lastAvailableSources, available)) {
      return;
    }
    final addedSources = available
        .where((item) => !_lastAvailableSources.contains(item))
        .toList();
    _lastAvailableSources = List<String>.from(available);

    context.read<BookshelfSearchCubit>().syncSources(
      available,
      autoSelect: addedSources,
    );
  }

  String _pluginAvailabilityRevision(
    Map<String, PluginRuntimeState> pluginStates,
  ) {
    final entries =
        pluginStates.entries
            .map(
              (entry) =>
                  '${entry.key}:${entry.value.isEnabled ? 1 : 0}:${entry.value.isDeleted ? 1 : 0}',
            )
            .toList()
          ..sort();
    return entries.join('|');
  }
}

/// 打开筛选时算好的那一份「种子」。
///
/// 排序与图源选择都是**按模式分开记**的（收藏 / 历史 / 下载各一套），
/// 所以面板必须连「现在在哪个模式」一起拿到，不能只给它两个值。
/// 用记录类型而不是再定义一个类：它是三个字段的一次性打包，
/// 生命周期只到这一次弹出结束。
typedef _FilterSeed = ({
  ShelfPageMode mode,
  String sort,
  Set<String> sources,
  List<FilterSourceOption> options,
});
