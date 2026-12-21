import 'package:zephyr/workspace/widgets/library_view/editorial/library_editorial_canvas.dart';
import 'package:zephyr/workspace/widgets/library_view/editorial/library_presentation_button.dart';

import 'dart:async';
import 'dart:io';

import 'package:auto_route/auto_route.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/config/router/router.gr.dart';
import 'package:zephyr/cubit/string_select.dart';
import 'package:zephyr/icons/icons.dart';
import 'package:zephyr/main.dart';
import 'package:zephyr/object_box/model.dart';
import 'package:zephyr/platform/desktop/reveal_in_file_manager.dart';
import 'package:zephyr/service/reader/local_book_navigation_controller.dart';
import 'package:zephyr/service/venire_workspace_scope.dart';
import 'package:zephyr/src/rust/api/file_manager/types.dart';
import 'package:zephyr/src/rust/api/file_ops.dart';
import 'package:zephyr/type/enum.dart';
import 'package:zephyr/util/storage/get_path.dart';
import 'package:zephyr/util/system/permission.dart';
import 'package:zephyr/workspace/method/file_manager_actions.dart';
import 'package:zephyr/workspace/method/shelf_entry_actions.dart';
import 'package:zephyr/workspace/model/file_manager_entry_menu_spec.dart';
import 'package:zephyr/workspace/model/file_manager_tab_menu_definition.dart';
import 'package:zephyr/workspace/model/file_manager_tab_session.dart';
import 'package:zephyr/workspace/model/file_manager_tab_target.dart';
import 'package:zephyr/workspace/registry/workspace_card_registry.dart';
import 'package:zephyr/workspace/service/file_manager_tab_bridge.dart';
import 'package:zephyr/workspace/service/file_manager_tab_session_store.dart';
import 'package:zephyr/workspace/widgets/cards/file_manager_entry_context_menu.dart';
import 'package:zephyr/workspace/widgets/cards/file_manager_thumbnail.dart';
import 'package:zephyr/workspace/widgets/cards/file_manager_content_layout.dart';
import 'package:zephyr/workspace/widgets/cards/file_manager_toolbar.dart';
import 'package:zephyr/workspace/widgets/collapsible_card.dart';
import 'package:zephyr/workspace/widgets/library_view/library_view.dart';
import 'package:zephyr/workspace/widgets/library_view/editorial/library_presentation.dart';
import 'package:zephyr/workspace/service/library_file_statistics.dart';
import 'package:zephyr/workspace/widgets/cards/file_manager_inline_details.dart';
import 'package:venire_design_system/venire_design_system.dart'
    hide PopupPlacement;
import 'package:zephyr/widgets/common_popup.dart';
import 'package:zephyr/widgets/context_menu/context_menu_entry_view.dart';
import 'package:zephyr/widgets/toast.dart';
import 'package:zephyr/widgets/motion/action_bubble.dart';
import 'package:zephyr/widgets/motion/expressive_motion.dart';
import 'package:zephyr/widgets/spring_lens/spring_lens_bar.dart';
import 'package:zephyr/src/rust/api/file_manager/browse.dart';
import 'package:zephyr/src/rust/api/file_manager/entry_ops.dart';
import 'package:zephyr/src/rust/api/file_manager/search.dart';
import 'package:zephyr/src/rust/api/file_manager/settings.dart';
import 'package:zephyr/src/rust/api/file_manager/tree.dart';
import 'package:zephyr/widgets/search/search_history_field.dart';
import 'package:zephyr/widgets/search/search_history_store.dart';
import 'package:zephyr/widgets/navigation/path_breadcrumb.dart';
import 'package:zephyr/type/breadcrumb_style.dart';
import 'package:zephyr/i18n/strings.g.dart';
part 'parts/file_manager_card_model_part.dart';
part 'parts/file_manager_card_session_part.dart';
part 'parts/file_manager_card_navigation_part.dart';
part 'parts/file_manager_card_tree_part.dart';
part 'parts/file_manager_card_search_part.dart';
part 'parts/file_manager_card_file_ops_part.dart';
part 'parts/file_manager_card_open_part.dart';
part 'parts/file_manager_card_action_surface_part.dart';
part 'parts/file_manager_card_view_part.dart';
part 'parts/file_manager_card_editorial_part.dart';

/// 搜索层数的可选档位。`12` 是核心 `MAX_SEARCH_DEPTH` 的夹值，不是这里自己拍的数。
///
/// 放在库级而不是类成员上：卡片按职责拆成 parts 之后，extension 里引用宿主类的静态
/// 成员必须带类名限定，而库级常量没有这个限制。
const _searchDepths = <int>[3, 6, 12];

/// 核心的默认层数（`DEFAULT_SEARCH_DEPTH`）。层数 chip 用它判断「有没有被改离默认」，
/// 所以两边要一致；不一致的后果只是这颗 chip 多着色或少着色一次。
const _searchDefaultDepth = 6;

/// Rust 驱动的文件浏览卡片。
///
/// 卡片不保存路径、页签、历史或穿透结果；这些状态都来自
/// `wulfperl::FileManagerState` 的快照。Flutter 这里只做布局、事件转发和
/// 把 Rust 返回的 `openedPath` 交给已有 Reader 路由。
class FileManagerCard extends StatefulWidget {
  final bool isExpanded;
  final VoidCallback onToggle;
  final VoidCallback? onMoveUp;
  final VoidCallback? onMoveDown;
  final VoidCallback? onHide;
  final bool isStandalone;

  /// Integration fixture directory. Never changes the regular tab history.
  final String? debugDirectory;

  const FileManagerCard({
    super.key,
    required this.isExpanded,
    required this.onToggle,
    this.onMoveUp,
    this.onMoveDown,
    this.onHide,
    this.isStandalone = false,
    this.debugDirectory,
  });

  @override
  State<FileManagerCard> createState() => _FileManagerCardState();
}

class _FileManagerCardState extends State<FileManagerCard> {
  final _canvasKey = GlobalKey<LibraryEditorialCanvasState>();

  /// 增量搜索的防抖窗口。再短会让每敲一个字都发一次桥调用，再长打中文
  /// （拼音候选要来回改）会感觉没反应。
  static const _searchDebounceDuration = Duration(milliseconds: 180);

  final _searchController = TextEditingController();
  final _searchFocus = FocusNode();
  final _pathController = TextEditingController();
  final _homeButtonKey = GlobalKey();

  /// 目录列路径放不下时定位到最深一层。
  final _directoryColumnScroll = ScrollController();
  String? _columnsRevealedPath;

  bool _editingPath = false;
  bool _searchExpanded = false;
  Timer? _searchDebounce;
  BigInt? _liveSearchTabId;
  Future<void>? _searchTabCreation;
  String? _openingSearchQuery;
  bool _commitOpeningSearch = false;

  /// 最近一次**发给**核心的搜索原文。用来区分「核心把我的输入回显了」和
  /// 「核心自己改了查询」（切页签、导航会清空）—— 前者不能覆盖输入框里的原始文本。
  String? _pendingSearchQuery;
  bool _searchPending = false;

  /// 这一次搜索是否仍在遍历中。结果本身**不在**这里 —— 命中由 Rust 写进页签，
  /// 快照的 `entries` 就是它，UI 不另存一份（否则换布局重建卡片就会丢结果，
  /// 且列表出现两个真本）。
  bool _searchRunning = false;
  int _searchSerial = 0;

  /// 遍历进行中「已扫多少条」的实时读数（轮询核心的进度接口得到）。
  ///
  /// 慢盘上一次整库遍历要几十秒，只给一个不动的转圈，用户会开始怀疑自己搜错了词 ——
  /// 让数字自己往上走，是「它在干活」最直接的证据。
  int _searchScannedLive = 0;

  /// 引导条要不要亮：只在遍历**真的慢**的时候才亮（250ms 的闸门见
  /// [_beginSearchFeedback]）。收窄那条路几十毫秒就回来，为它闪一下反而像卡了。
  bool _searchSlow = false;
  Timer? _searchSlowTimer;
  Timer? _searchProgressPoll;
  bool _searchProgressInFlight = false;

  /// 上一次为「搜索条件签名」跑过遍历的签名，见 [_searchSignatureOf]。
  String _searchSignature = '';

  /// 「上次打开的页签」的读写口（落盘在 SharedPreferences）。
  ///
  /// 挂在这个实例上而不是全局单例：它记的是「**这一个会话**已经落到哪一步」，
  /// 换布局把卡片重建一次，那份签名就该重来（理由同 `ShelfViewMemory`）。
  final _tabMemory = FileManagerTabMemory();

  FileManagerNewTabOptions? _newTabOptions;
  BigInt? _sessionId;
  FileManagerSnapshot? _snapshot;
  String? _error;
  bool _busy = false;
  bool _picking = false;

  Future<void> _pickImage(
    FileManagerSnapshot snapshot,
    VenireImagePicker picker,
  ) async {
    if (_picking || _busy || snapshot != _snapshot) return;
    final serial = _requestSerial;
    final images = Map<int, String>.unmodifiable({
      for (final (index, entry) in snapshot.entries.indexed)
        if (entry.isImage && !entry.isDir) index: entry.name,
    });
    if (images.isEmpty) return;
    setState(() => _picking = true);
    try {
      final index = await picker(
        context,
        images: images,
        checkAccess: Platform.isAndroid
            ? (id) async {
                if (!mounted || _disposed || serial != _requestSerial ||
                    !identical(snapshot, _snapshot) || !images.containsKey(id)) {
                  return false;
                }
                // Resolve the row here. No path or URI enters the NSH runtime.
                const channel = MethodChannel('com.zephyr.breeze/file_picker');
                return await channel.invokeMethod<bool>('canReadPickerImage', {
                  'path': snapshot.entries[id].path,
                }) == true;
              }
            : null,
        revision: '${snapshot.sessionId}/${snapshot.activeTabId}/${snapshot.generation}',
        title: t.workspace.imagesLabel,
        cancel: t.common.cancel,
      );
      if (!mounted || _disposed || _busy || index == null ||
          serial != _requestSerial || !identical(snapshot, _snapshot) ||
          !images.containsKey(index) || !TickerMode.valuesOf(context).enabled ||
          ModalRoute.of(context)?.isCurrent == false) return;
      await _openEntry(snapshot.entries[index]);
    } catch (error) {
      debugPrint('Image picker unavailable: $error');
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  int _requestSerial = 0;
  bool _disposed = false;

  /// 选中态 / 内部剪贴板 / 撤销栈的投影。**正本在 Rust 的 `FileOpsSession` 里**
  /// ——和路径、页签、搜索命中一样，卡片不自己存一份（存了就会出现两个真本，
  /// 换布局重建卡片时其中一个会丢）。
  ///
  /// 它与 [_snapshot] 的 `generation` 是配套的：列表换代后（前进/后退/搜索/排序）
  /// 旧的选中下标就作废了，Rust 会在下一次读选中态时按路径重新绑定，
  /// 所以这里必须跟着重读（见 [_refreshOps]）。
  FileOpsSnapshot? _ops;

  /// [_ops] 里 `selectedPaths` 的集合形式。列表逐行问「我在不在选中集合里」，
  /// 用 List 的 `contains` 就成了每帧 O(行数 × 选中数)。
  Set<String> _selectedPaths = const {};

  /// 选中态有自己的请求序号：它和列表快照是两条独立的线，共用一个序号会
  /// 让「点一下选中」和「敲一下搜索」互相把对方的回包当陈旧结果丢掉。
  int _opsSerial = 0;

  /// 这一帧的「文件操作」总开关（全局设置）。
  ///
  /// 存成字段而不是每次现查：`context.select` 不去重，而列表里**每一行**都要问
  /// 一次「要不要挂右键菜单」——每行各订阅一次，一屏就是几十个订阅。
  /// 在 [build] 里订阅一次、同一个 build pass 里大家读它。
  bool _fileOpsEnabled = true;

  /// 这一帧的「快速切换栏」显隐（全局设置，卷 / 根目录 / 主目录那一排胶囊）。
  ///
  /// 与 [_fileOpsEnabled] 同样在 [build] 里订阅一次：这一行画不画由它决定，
  /// 而工具栏「更多」菜单里那一行也要读它来画勾选态。
  bool _showRootsBar = true;

  /// 这一帧的「默认在新页签打开文件夹」开关（全局设置）。
  bool _openFolderInNewTab = false;

  /// 工具栏那颗「多选」开关摁没摁下。
  ///
  /// 只有这一个布尔留在 Dart：**它是「用户要哪种手感」的意图，不是选中集合的副本**
  /// （集合的正本在 Rust 的 `FileOpsSession`，理由见 ADR-0017）。书架那边同样是
  /// 「模式位 + 集合」两件事分开（`FolderShelfState.selectionMode`）。
  bool _selectionModeRequested = false;

  /// 文件树面板。展开/懒扫描/游标的正本在 Rust 的 `FolderPaneState` 里，
  /// 这里只有「开没开」与最近一次投影。
  final _fileStatistics = LibraryFileStatisticsCache();
  bool _recursiveStatistics = false;
  String? _statisticsRevision;
  String? _previewPath;
  final _previewAutoExpanded = <String>{};
  bool _previewExpanding = false;
  bool get _treeRequested => _treeEnabled || _previewPath != null;
  bool get _treeEnabled => _snapshot?.layoutMode == FileManagerLayoutMode.tree;
  FileManagerTreeSnapshot? _tree;
  BigInt? _treeGeneration;
  Timer? _treePoll;
  int _treeSerial = 0;

  /// 树的纵向滚动。行是 `ListView.builder` 按需建的，「把当前目录那一行搬进视口」
  /// 只有这一层做得动 —— 核心只投影行，不知道视口有多高。
  final _treeScroll = ScrollController();

  /// 已经为哪一条当前目录定位过，路径变化时才重新定位。
  ///
  /// 不按投影次数搬视口：懒扫描期间树每 80ms 重来一份，那样会把视口一直往中间拽，
  /// 用户正低头看哪儿都被抢走。
  String? _treeRevealedPath;
  StreamSubscription<List<UnifiedComicFavorite>>? _favoritesSub;
  Set<String> _favoriteKeys = const <String>{};

  @override
  void initState() {
    super.initState();
    _favoritesSub = databaseOrNull?.favorites.watchActive().listen((items) {
      if (!mounted) return;
      setState(() {
        _favoriteKeys = {for (final item in items) item.uniqueKey};
      });
    });
    _startSession();
  }

  @override
  void dispose() {
    _favoritesSub?.cancel();
    _fileStatistics.dispose();
    _disposed = true;
    _searchDebounce?.cancel();
    _endSearchFeedback();
    _treePoll?.cancel();
    _treeScroll.dispose();
    // 先摘登记再关会话：反过来的话，两个动作之间有一个窗口期，
    // 别人正好在这时候请求「新页签」会拿到一个马上要消失的会话。
    FileManagerTabBridge.instance.detach(this);
    _searchController.dispose();
    _searchFocus.dispose();
    _pathController.dispose();
    _directoryColumnScroll.dispose();
    final id = _sessionId;
    if (id != null) {
      fileManagerClose(id: id);
      // 与 `file_manager_close` 成对：选中态 / 剪贴板 / 撤销栈住在另一张表里，
      // 只关前者会留下一份没人再用的会话状态（以及一个还挂着的取消旗子）。
      fileOpsClose(id: id);
    }
    super.dispose();
  }

  /// 落盘的主页路径（全局设置）。空串 = 用户还没设过。
  ///
  /// 这是「跨重启」的唯一来源：Rust 会话里的 `home_path` 只活在这一次会话里，
  /// 卡片重建（换布局、收起再展开）或重启应用都会重新问这里要。
  String get _persistedHomePath =>
      context.read<GlobalSettingCubit>().state.fileManagerSetting.homePath;

  /// 「记住每个目录的视图与排序」的落盘开关（全局设置）。
  bool get _persistedRememberViewState => context
      .read<GlobalSettingCubit>()
      .state
      .fileManagerSetting
      .rememberViewState;

  /// 「自动恢复上次打开的页签」的落盘开关（全局设置）。
  bool get _persistedRestoreTabs =>
      !(kDebugMode && widget.debugDirectory != null) &&
      context.read<GlobalSettingCubit>().state.fileManagerSetting.restoreTabs;

  /// 「新建页签默认连子目录一起搜」的落盘开关（全局设置）。
  ///
  /// 只在**建会话**时交给核心一次，之后由核心发给每个新建的页签：卡片不该每来一份
  /// 快照就把用户手动关掉的「含子目录」翻回来（判据见 Rust 侧的同一处注释）。
  bool get _persistedSearchSubfoldersDefault => context
      .read<GlobalSettingCubit>()
      .state
      .fileManagerSetting
      .searchSubfoldersDefault;

  /// 新建会话该落在哪个目录，`null` = 交给核心选默认目录。
  ///
  /// 「启动时默认打开主页」是一条**用户主动要**的行为，而主页键开着与否是他对
  /// 「主页」这一节的总表态 —— 关掉主页键后还偷偷把启动落点挪到主页目录，
  /// 就成了一个没处解释的第三条路径，所以这里与主页键同源。
  /// 失效路径不必在这里挡：核心的 `resolve_openable_path` 认不出目录时会向上找到
  /// 最近的、还在的父目录（一个都没有才落到默认目录），
  /// 于是「主页目录被删了」表现为「停在它原来的位置」，而不是开卡即报错。
  String? get _startPath {
    if (kDebugMode && widget.debugDirectory != null) return widget.debugDirectory;
    final setting = context.read<GlobalSettingCubit>().state.fileManagerSetting;
    if (!setting.openHomeOnStart || !setting.homeEnabled) return null;
    return setting.homePath.isEmpty ? null : setting.homePath;
  }

  /// 已经提交给会话的「记忆视图」开关值。
  ///
  /// 守卫的意义：同步是发在 build 之后的，判据来自快照；如果这一次提交没有生效
  /// （比如会话刚好出错），两边会一直不一致 —— 没有这个守卫就是每帧重发一次桥调用。
  /// 有它以后语义变成「每次用户改动最多补发一次」：要重试得等用户再改。
  bool? _syncedRememberViewState;

  // ── 多选与文件操作 ────────────────────────────────────────────────────────
  //
  // 三层分工，与卡片其余部分同构：
  //
  // - **有哪些项、哪一项可用、点一下算打开还是选上** —— 纯函数，见
  //   `lib/workspace/model/file_manager_entry_menu_spec.dart`（判据
  //   `dart run test/workspace/file_manager_entry_menu_check.dart`）；
  // - **问用户要参数、把结果说给他听** —— `lib/workspace/method/file_manager_actions.dart`；
  // - **把动作发给核心** —— 只有这里知道会话 id、忙状态与请求序号，所以桥调用留在这一层。

  /// 输入即搜：首次查询新开结果页签，后续输入在该页签内防抖更新。
  void _scheduleSearch(String query) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(_searchDebounceDuration, () => _searchInTab(query));
  }

  @override
  Widget build(BuildContext context) {
    final snapshot = _snapshot;
    final theme = Theme.of(context);
    // 设置页改开关时这张卡片不会重建，所以在这里对齐一次；排到帧后是因为
    // 同步本身会 `setState`，在 build 期间发起会撞上「构建期间改状态」。
    final remember = context.select<GlobalSettingCubit, bool>(
      (cubit) => cubit.state.fileManagerSetting.rememberViewState,
    );
    // 写操作总开关。订阅放在这里（而不是逐行 `select`）的理由见 [_fileOpsEnabled]。
    _fileOpsEnabled = context.select<GlobalSettingCubit, bool>(
      (cubit) => cubit.state.fileManagerSetting.fileOperations,
    );
    _showRootsBar = context.select<GlobalSettingCubit, bool>(
      (cubit) => cubit.state.fileManagerSetting.showRootsBar,
    );
    _openFolderInNewTab = context.select<GlobalSettingCubit, bool>(
      (cubit) => cubit.state.fileManagerSetting.openFolderInNewTab,
    );
    if (snapshot != null &&
        !_busy &&
        _syncedRememberViewState != remember &&
        snapshot.rememberViewState != remember) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _syncRememberViewState(remember);
      });
    }
    if (snapshot != null) {
      _followTreeOn(snapshot.generation);
    }
    if (widget.isStandalone) {
      return Material(
        type: MaterialType.transparency,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: _buildBody(context, snapshot),
        ),
      );
    }
    return CollapsibleCard(
      cardId: WorkspaceCardRegistry.localFolder,
      title: t.workspace.fileBrowsing,
      icon: AppGlyphs.folderCopy,
      isExpanded: widget.isExpanded,
      onToggle: widget.onToggle,
      onMoveUp: widget.onMoveUp,
      onMoveDown: widget.onMoveDown,
      onHide: widget.onHide,
      trailing: snapshot == null
          ? null
          : Text(
              '${snapshot.tabs.length}/${snapshot.maxTabs}',
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.primary,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
      child: _buildBody(context, snapshot),
    );
  }

  Widget _buildBody(BuildContext context, FileManagerSnapshot? snapshot) {
    if (snapshot == null) {
      final loadingWidget = Center(
        child: _error == null
            ? const M3ELoadingIndicator()
            : _ErrorState(message: _error!, onRetry: _startSession),
      );
      if (widget.isStandalone) {
        return loadingWidget;
      }
      return SizedBox(height: 180, child: loadingWidget);
    }
    final picker = VenireWorkspaceScope.maybeOf(context)?.pickImage;
    final controls = ActionBubbleRegion(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 只有一个页签时整行没有信息量（对齐 neo 的 tabs-single-hidden）：
          // 新建与恢复改由面包屑的「路径操作」菜单承担，见 [_buildPathActionsMenu]。
          if (snapshot.tabs.length > 1) ...[
            _buildTabs(context, snapshot),
            const SizedBox(height: 6),
          ],
          _buildToolbar(context, snapshot),
          _buildBreadcrumbRow(context, snapshot),
          if (picker != null &&
              snapshot.entries.any((e) => e.isImage && !e.isDir))
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton(
                key: const ValueKey('rossi.pick-image'),
                onPressed: _busy || _picking
                    ? null
                    : () => _pickImage(snapshot, picker),
                child: Text(t.workspace.imagesLabel),
              ),
            ),
          const SizedBox(height: 6),
          ExpressiveReveal(
            visible: _searchExpanded || snapshot.searchQuery.isNotEmpty,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ActionBubbleTarget(child: _buildSearchField(context, snapshot)),
                // 引导条紧贴输入框：这一行永远与框同宽可见，而下面那行选项是横向滚动的，
                // 窄卡片上它会跑出视口 —— 「看不到任何动画，以为自己搜错了」就是这么来的。
                if (_searchSlow) ...[
                  const SizedBox(height: 6),
                  _buildSearchProgress(context),
                ],
                const SizedBox(height: 4),
                _buildSearchOptions(context, snapshot),
                const SizedBox(height: 6),
              ],
            ),
          ),
          // 快速切换栏（挂载卷 / 根目录 / 主目录）：「更多」菜单里那颗开关收掉整行。
          // 与下面的「文件操作」同一口径 —— 卡片级偏好只看这一处，
          // `_buildRoots` 只管「有卷的时候怎么画」。
          if (_showRootsBar) _buildRoots(context, snapshot),
          if (_error != null) _buildInlineError(context),
          // 操作条紧贴列表上方：它管的就是下面那一批行。
          if (_fileOpsEnabled && _selectedPaths.isNotEmpty) ...[
            const SizedBox(height: 6),
            _buildSelectionBar(context, snapshot),
          ],
          const SizedBox(height: 6),
        ],
      ),
    );
    if (!widget.isStandalone) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [controls, _buildContent(context, snapshot)],
      );
    }
    // 上/下边栏可能很矮：控件区域可滚动，始终给目录内容保留可用高度。
    return LayoutBuilder(
      builder: (context, constraints) {
        final reservedListHeight = (constraints.maxHeight * 0.4).clamp(
          0.0,
          120.0,
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: constraints.maxHeight - reservedListHeight,
              ),
              child: SingleChildScrollView(child: controls),
            ),
            Expanded(child: _buildContent(context, snapshot)),
          ],
        );
      },
    );
  }

  /// 视图模式映射。渲染全部走 `LibraryEntryList`，这一层只剩
  /// 「把 `FileManagerEntry` 说成共享行模型听得懂的话」。
  static const _thumbModes = {
    LibraryViewMode.coverList,
    LibraryViewMode.mosaicList,
    LibraryViewMode.coverGrid,
    LibraryViewMode.mosaicGrid,
  };

  static LibraryColumn get _detailsTitleColumn => LibraryColumn(
    key: 'name',
    label: t.workspace.nameLabel,
    flex: LibraryViewLayout.detailsTitleFlex,
  );

  static List<LibraryColumn> get _detailsColumns => [
    LibraryColumn(key: 'type', label: '类型', width: 70),
    LibraryColumn(
      key: 'size',
      label: t.workspace.sizeLabel,
      width: 75,
      alignRight: true,
    ),
    LibraryColumn(key: 'date', label: t.workspace.modifiedTime, width: 110),
  ];

  Widget _buildEntries(
    BuildContext context,
    FileManagerSnapshot snapshot, {
    List<FileManagerEntry>? entries,
    bool? standalone,
    ValueChanged<FileManagerEntry>? onEntryTap,
    Widget Function(BuildContext, LibraryEntry, Widget)? decorateRow,
  }) {
    final mode = fileManagerLibraryMode(snapshot.viewMode);
    // 「完整显示文件名」那一档由设置页决定，这张卡片是它接到浏览面上的落点：
    // 共享视图层不读设置，所以在这里读一次再传下去。
    final wrapTitle = context.select<GlobalSettingCubit, bool>(
      (cubit) => cubit.state.fileManagerSetting.wrapGridTitle,
    );
    final searching =
        snapshot.searchQuery.isNotEmpty ||
        snapshot.entryFilter != FileManagerEntryFilter.all;
    // `snapshot.entries` 就是该画的东西：普通浏览时是当前目录，搜索结果页签时
    // 是命中列表。这一层不需要知道这两种情况的存在。
    final query = snapshot.searchQuery;
    final displayed = entries ?? snapshot.entries;
    _queueFileStatistics(snapshot, displayed);
    return LibraryEntryList(
      key: ValueKey('file-wall:${snapshot.activeTabId}:${snapshot.activePath}'),
      editorialScope: entries == null ? 'file-manager' : null,
      editorialKey: entries == null ? _canvasKey : null,
      tapOpensDetail: false,
      fileStats: true,
      onPresentationChanged: _onFilePresentationChanged,
      onDetailChanged: _onFileDetailChanged,
      detailBuilder: (context, row, close) =>
          _fileInlineDetails(context, row, close),
      mode: mode,
      entries: [
        for (final entry in displayed) _libraryEntry(context, entry, mode),
      ],
      emptyText: _searchSlow
          ? t.workspace.recursiveSearchPending
          : snapshot.searchActive && query.isNotEmpty
          ? t.workspace.noMatchInSubdirs(query: query)
          : query.isNotEmpty && !snapshot.searchIncludeSubfolders
          ? t.workspace.noMatchThisLevelSuggest(query: query)
          : searching
          ? t.workspace.noEntriesAfterFilter
          : t.workspace.folderNoMedia,
      enabled: !_busy,
      busy: _busy,
      standalone: standalone ?? widget.isStandalone,
      wrapTitle: wrapTitle,
      // 「文件操作」关掉时**仍然挂菜单宿主**：那颗开关管的是会不会动盘，
      // 摘掉整个宿主等于把「打开 / 复制 / 复制路径」这些只读项一起变没，
      // 而右键落在行上一点反应都没有 —— 界面上没有任何地方解释为什么。
      // 灰哪几项由 `FileManagerEntryMenuInput.canWrite` 判（口径：置灰不隐藏）。
      wrapRow: (context, row, child) {
        final surface = _wrapEntryRow(context, row, child);
        return decorateRow?.call(context, row, surface) ?? surface;
      },
      onTap: (row) =>
          (onEntryTap ?? _onEntryTap)(row.source! as FileManagerEntry),
      // 双击只对两类行有意义：压缩包（不动位置直接开）；以及**会被穿透劫走**的文件夹 ——
      // 那里单击交出的是链末的那本书，双击把「进这一层」还回去（核心的 force_enter，
      // 与紧凑/封面档那颗「进入文件夹」按钮同一条路）。
      // 多选模式下「打开」由那颗模式开关管着（不在模式里时单击就够得着打开），
      // 所以其余行不值得为它挂双击。
      // 挂上双击识别器的代价是这一行的单击要等满 kDoubleTapTimeout（300ms），
      // 所以只在单击与双击**真的**是两件事时才挂：核心把「单击会不会被穿透劫走」
      // 投影成 `penetratable`，判不出来的行（搜索结果页签）一律不挂。
      canDoubleTap: (row) {
        final entry = row.source! as FileManagerEntry;
        return entry.isArchive || entry.penetratable;
      },
      onDoubleTap: (row) => _onEntryDoubleTap(row.source! as FileManagerEntry),
      titleColumn: _detailsTitleColumn,
      columns: _detailsColumns,
      sortKey: snapshot.sortField.name,
      sortAscending: snapshot.sortOrder == FileManagerSortOrder.ascending,
      onSort: (key) =>
          _toggleSort(snapshot, FileManagerSortField.values.byName(key)),
    );
  }

  LibraryEntry _libraryEntry(
    BuildContext context,
    FileManagerEntry entry,
    LibraryViewMode mode,
  ) {
    final hasSize = !entry.isDir && entry.size > BigInt.zero;
    return LibraryEntry(
      key: entry.path,
      title: entry.name,
      source: entry,
      preserveMedia: true,
      section: entry.isDir
          ? '文件夹'
          : entry.isArchive
          ? t.workspace.comicArchive
          : entry.isImage
          ? t.workspace.imagesLabel
          : t.workspace.otherMedia,
      timestamp: DateTime.fromMillisecondsSinceEpoch(
        entry.modifiedSecs.toInt() * 1000,
      ),
      itemCount: entry.isDir ? _fileStatistics.values[entry.path]?.count : 1,
      byteSize: entry.isDir
          ? _fileStatistics.values[entry.path]?.bytes.toDouble()
          : entry.size.toDouble(),
      subtitle: _subtitle(entry, mode),
      metaText: entry.isDir
          ? _directoryStatisticsLabel(entry.path)
          : hasSize
          ? _formatSize(entry.size)
          : null,
      media:
          (
            context, {
            required width,
            required height,
            required radius,
            required fit,
          }) => FileManagerThumbnailWidget(
            entry: entry,
            width: width,
            height: height,
            borderRadius: radius,
            fit: BoxFit.contain,
          ),
      badge: _semanticIcon(context, entry),
      thumbModes: _thumbModes,
      subLines: [for (final child in entry.childNames) _subLine(child)],
      detailCells: [
        _formatType(entry),
        _formatSize(entry.size),
        _formatDate(entry.modifiedSecs.toInt()),
      ],
      overlayText: entry.childNames.isEmpty
          ? null
          : t.workspace.childCount(n: entry.childNames.length),
      trailing: _trailing(context, entry, mode),
    );
  }
}
