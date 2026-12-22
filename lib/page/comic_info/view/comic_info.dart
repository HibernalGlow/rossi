import 'dart:async';
import 'dart:io';

import 'package:auto_route/auto_route.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_sticky_header/flutter_sticky_header.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:zephyr/util/ohos/platform.dart';
import 'package:zephyr/util/ohos/file_bridge.dart';
import 'package:zephyr/config/client_mode/app_client_mode.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/config/router/router.dart';
import 'package:zephyr/config/router/router.gr.dart' show ComicEditRoute;
import 'package:zephyr/cubit/string_select.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/main.dart';
import 'package:zephyr/page/comic_edit/method/comic_edit_service.dart';
import 'package:zephyr/page/comic_info/comic_info.dart';
import 'package:zephyr/provider/comic_follow_provider.dart';
import 'package:zephyr/provider/global_setting_provider.dart';
import 'package:zephyr/page/comic_info/json/normal/normal_comic_all_info.dart';
import 'package:zephyr/page/download/models/download_chapter.dart';
import 'package:zephyr/plugin/local_comic_plugin.dart';
import 'package:zephyr/type/enum.dart';
import 'package:zephyr/type/pipe.dart';
import 'package:zephyr/ui/ui.dart';
import 'package:zephyr/util/error/error_filter.dart';
import 'package:zephyr/util/storage/get_path.dart';
import 'package:zephyr/util/json/json_value.dart';
import 'package:zephyr/util/system/permission.dart';
import 'package:zephyr/util/text/chinese_convert.dart';
import 'package:zephyr/widgets/comic_entry/models/models.dart';
import 'package:zephyr/widgets/comic_cover_transition.dart';
import 'package:zephyr/widgets/error_view.dart';
import 'package:zephyr/widgets/toast.dart';
import 'package:zephyr/util/platform/platform_compat.dart';

enum MenuOption { export, follow, edit }

@RoutePage()
class ComicInfoPage extends StatelessWidget {
  final ComicCoverFlight? coverFlight;
  final String comicId;
  final String from;
  final ComicEntryType type;
  final Map<String, dynamic>? extern;
  final String? collectionTargetId;
  final String? collectionTargetName;

  const ComicInfoPage({
    super.key,
    this.coverFlight,
    required this.comicId,
    required this.from,
    required this.type,
    this.extern,
    this.collectionTargetId,
    this.collectionTargetName,
  });

  @override
  Widget build(BuildContext context) {
    final resolvedFrom = from.trim();
    // 本地导入的漫画没有插件详情接口，统一按下载入口处理：
    // 详情、章节与阅读都直接读本地下载记录。
    final resolvedType = resolveLocalComicEntryType(resolvedFrom, type);
    final detail = MultiBlocProvider(
      providers: [
        BlocProvider(create: (_) => StringSelectCubit()),
        BlocProvider(
          create: (context) =>
              GetComicInfoBloc(context.read<StringSelectCubit>())..add(
                GetComicInfoEvent(
                  comicId: comicId,
                  from: resolvedFrom,
                  type: resolvedType,
                  extern: extern,
                ),
              ),
        ),
      ],
      child: _ComicInfo(
        coverFlight: coverFlight,
        comicId: comicId,
        type: resolvedType,
        from: resolvedFrom,
        extern: extern,
        collectionTargetId: collectionTargetId,
        collectionTargetName: collectionTargetName,
      ),
    );
    return ComicCoverTransition(flight: coverFlight, child: detail);
  }
}

class _ComicInfo extends ConsumerStatefulWidget {
  final ComicCoverFlight? coverFlight;
  final String comicId;
  final ComicEntryType type;
  final String from;
  final Map<String, dynamic>? extern;
  final String? collectionTargetId;
  final String? collectionTargetName;

  const _ComicInfo({
    this.coverFlight,
    required this.comicId,
    required this.type,
    required this.from,
    this.extern,
    this.collectionTargetId,
    this.collectionTargetName,
  });

  @override
  ConsumerState<_ComicInfo> createState() => _ComicInfoState();
}

class _ComicInfoState extends ConsumerState<_ComicInfo>
    with
        AutomaticKeepAliveClientMixin,
        SingleTickerProviderStateMixin,
        AutoRouteAwareStateMixin<_ComicInfo> {
  ComicEntryType get type => widget.type;

  @override
  bool get wantKeepAlive => true;

  dynamic comicInfoDyn;
  late ComicEntryType _type;
  late String _comicId;
  late final _reveal = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 120),
    value: 1,
  );
  late final Animation<double> _contentOpacity = _reveal.drive(
    CurveTween(curve: Curves.easeOut),
  );
  bool get _instant =>
      eInkInstantRoutes || MediaQuery.disableAnimationsOf(context);
  bool _isReversed = false;
  String _title = "";
  late final EpisodeDownloadController _dlController =
      EpisodeDownloadController();
  final ScrollController _scrollController = CalmScrollController();
  final ValueNotifier<bool> _scrolledPastHero = ValueNotifier<bool>(false);
  // 已折叠的章节组（存组标题 key）。默认全展开；漫画切换时清空。
  final Set<String> _collapsedGroups = {};
  String _collapsedForComic = '';
  NormalComicAllInfo? _currentInfo;
  // 追更线上总数同步护栏：记住已同步到的章节数。数字变大才再同步一次，
  // 下拉刷新后长出的新话不会被吞；下载入口的 comicInfoDyn 是本地快照
  // （已下载数），不能当线上总数写——只在 PluginComicDetailSource 时同步。
  final Map<String, int> _followSyncedCounts = {};

  // 章节显示顺序缓存：raw 列表实例不变且倒序开关不变时直接复用，
  // 避免每次 build 都 sort + reversed.toList()。
  // 非倒序时 display 与 sorted 同引用，零拷贝。
  List<dynamic>? _epsRawRef;
  List<dynamic> _sortedEps = const [];
  List<dynamic> _displayEps = const [];
  bool _displayEpsReversed = false;
  bool _displayEpsValid = false;

  // 章节分组缓存：displayEps 同引用时直接复用，避免每次 build 都
  // List.generate(N) + N 次 trim + Map 查找。倒序切换会换 displayEps
  // 引用（见 _resolveDisplayEps），自然 miss 重算。
  List<dynamic>? _groupedEpsRef;
  List<ChapterGroup<int>> _indexGroups = const [];

  List<dynamic> _resolveDisplayEps(List<dynamic> rawEps) {
    if (!identical(rawEps, _epsRawRef)) {
      _epsRawRef = rawEps;
      _sortedEps = sortChaptersByOrder(
        List<dynamic>.from(rawEps),
        (e) => (e as Ep).order,
      );
      _displayEpsValid = false;
    }
    if (!_displayEpsValid || _displayEpsReversed != _isReversed) {
      _displayEps = _isReversed ? _sortedEps.reversed.toList() : _sortedEps;
      _displayEpsReversed = _isReversed;
      _displayEpsValid = true;
    }
    return _displayEps;
  }

  @override
  void initState() {
    super.initState();
    _type = type;
    _comicId = widget.comicId;
    _isReversed = ref
        .read(globalSettingNotifierProvider)
        .bookshelfSetting
        .reverseChapters;
    _scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final past = _scrollController.offset > 280;
    if (_scrolledPastHero.value != past) {
      _scrolledPastHero.value = past;
    }
  }

  @override
  void didChangeDependencies() {
    try {
      super.didChangeDependencies();
    } on FlutterError catch (e) {
      if (!e.message.contains('RouterScope')) {
        rethrow;
      }
    }
  }

  @override
  void didPushNext() {
    // 跳转到阅读器或其他子页面时暂停详情页的下载表监听，
    // 避免后台下载期间压在路由栈底的详情页持续查库与重建。
    _dlController.pause();
  }

  @override
  void didPopNext() {
    _dlController.resume();
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _reveal.dispose();
    _scrolledPastHero.dispose();
    _dlController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final c = context.calm;
    return Scaffold(
      backgroundColor: c.bg,
      appBar: CalmStatusBar(color: c.surface),
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _buildTopBar(),
            Expanded(
              child: Stack(
                children: [
                  BlocConsumer<GetComicInfoBloc, GetComicInfoState>(
                    listenWhen: (before, after) =>
                        before.status != after.status &&
                        after.status == GetComicInfoStatus.success,
                    listener: (_, _) {
                      if (_instant) {
                        _reveal.value = 1;
                      } else {
                        _reveal.forward(from: 0);
                      }
                    },
                    builder: (context, state) {
                      switch (state.status) {
                        case GetComicInfoStatus.initial:
                          return _loadingDetail(context);
                        case GetComicInfoStatus.failure:
                          if (state.result.contains("under review") &&
                              state.result.contains("1014")) {
                            return Center(
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: 420,
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 24,
                                  ),
                                  child: CalmEmptyState(
                                    icon: Icons.block_rounded,
                                    title: t.comicInfo.discontinued,
                                    subtitle: state.result.toString(),
                                    action: CalmButton(
                                      label: t.comicInfo.back,
                                      icon: Icons.arrow_back_rounded,
                                      variant: CalmButtonVariant.tonal,
                                      onPressed: () => context.pop(),
                                    ),
                                  ),
                                ),
                              ),
                            );
                          }
                          return ErrorView(
                            errorMessage: t.comicInfo.loadFailedWithError(
                              error: state.result.toString(),
                            ),
                            onRetry: () {
                              context.read<GetComicInfoBloc>().add(
                                GetComicInfoEvent(
                                  comicId: _comicId,
                                  from: widget.from,
                                  type: _type,
                                  extern: widget.extern,
                                ),
                              );
                            },
                          );
                        case GetComicInfoStatus.success:
                          comicInfoDyn = state.comicInfo;
                          _currentInfo = state.allInfo;
                          _comicId = state.comicId ?? _comicId;
                          _syncFollowFromOnlineDetail(
                            state.comicInfo,
                            state.allInfo!,
                          );
                          // 已读集合由 bloc 订阅数据库变更维护，这里只消费。
                          final body = _infoView(
                            state.allInfo!,
                            state.localCollected,
                            state.readChapterIds,
                          );
                          return ComicCoverSurface(child: body);
                      }
                    },
                  ),
                  BlocBuilder<
                    EpisodeDownloadStatusCubit,
                    EpisodeDownloadStatusState
                  >(
                    bloc: _dlController.statusCubit,
                    builder: (context, _) =>
                        BlocBuilder<EpisodeSelectionCubit, int>(
                          bloc: _dlController.selectionCubit,
                          builder: (context, _) => _SelectionActionBar(
                            controller: _dlController,
                            isDownloadType: _type == ComicEntryType.download,
                          ),
                        ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      floatingActionButtonLocation:
          ref.watch(
            globalSettingNotifierProvider.select(
              (state) => state.leftHandModeEnabled,
            ),
          )
          ? FloatingActionButtonLocation.startFloat
          : FloatingActionButtonLocation.endFloat,
      floatingActionButton: BlocBuilder<EpisodeSelectionCubit, int>(
        bloc: _dlController.selectionCubit,
        builder: (context, _) {
          final status = context.select<GetComicInfoBloc, GetComicInfoStatus>(
            (bloc) => bloc.state.status,
          );

          if (status == GetComicInfoStatus.failure ||
              _dlController.selectionMode) {
            return const SizedBox.shrink();
          }
          final isWideDesktop = _isWideDesktop(
            MediaQuery.sizeOf(context).width,
          );
          Widget buildReadFab() {
            return BlocBuilder<StringSelectCubit, String>(
              builder: (context, stringSelectDate) {
                return _ReadActionButton(
                  hasHistory: stringSelectDate.isNotEmpty,
                  activation: _contentOpacity,
                  onPressed: status == GetComicInfoStatus.success
                      ? () => goToComicRead(
                          context,
                          _comicId,
                          widget.type,
                          comicInfoDyn,
                          widget.from,
                        )
                      : null,
                );
              },
            );
          }

          if (!isWideDesktop) return buildReadFab();
          return ValueListenableBuilder<bool>(
            valueListenable: _scrolledPastHero,
            builder: (context, pastHero, _) {
              return IgnorePointer(
                ignoring: !pastHero,
                child: AnimatedSwitcher(
                  duration: _instant
                      ? Duration.zero
                      : const Duration(milliseconds: 180),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  transitionBuilder: (child, anim) => FadeTransition(
                    opacity: anim,
                    child: ScaleTransition(
                      scale: Tween<double>(begin: 0.92, end: 1.0).animate(anim),
                      child: child,
                    ),
                  ),
                  child: pastHero
                      ? KeyedSubtree(
                          key: const ValueKey('read_fab'),
                          child: buildReadFab(),
                        )
                      : const SizedBox.shrink(key: ValueKey('read_fab_empty')),
                ),
              );
            },
          );
        },
      ),
    );
  }

  /// 轻盈顶栏：返回 / 回首页 / 追更 / 更多菜单，黑边框与阴影全部去掉。
  Widget _buildTopBar() {
    final isFollowing = ref.watch(
      comicFollowNotifierProvider.select(
        (state) => state.isFollowing(widget.from, _comicId),
      ),
    );
    return CalmAppBar(
      title: convertChineseForDisplay(
        context.select<GetComicInfoBloc, String?>(
              (bloc) => bloc.state.allInfo?.comicInfo.title,
            ) ??
            widget.coverFlight?.title ??
            '',
      ),
      onBack: () => context.pop(),
      actions: [
        CalmIconButton(
          icon: Icons.home_rounded,
          tooltip: t.navigation.home,
          onPressed: () => popToRoot(context),
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            CalmIconButton(
              icon: isFollowing
                  ? Icons.notifications_active_rounded
                  : Icons.notifications_none_rounded,
              tooltip: isFollowing ? t.comicInfo.unfollow : t.comicInfo.follow,
              selected: isFollowing,
              onPressed: () => _toggleFollow(isFollowing),
            ),
            const SizedBox(width: 6),
            CalmPopupMenuButton<MenuOption>(
              onSelected: (MenuOption item) {
                switch (item) {
                  case MenuOption.export:
                    _handleExport();
                    break;
                  case MenuOption.edit:
                    _handleEdit();
                    break;
                  case MenuOption.follow:
                    _toggleFollow(isFollowing);
                    break;
                }
              },
              entries: _buildMenuEntries(isFollowing),
              icon: Icons.more_horiz_rounded,
            ),
          ],
        ),
      ],
    );
  }

  List<CalmPopupMenuEntry<MenuOption>> _buildMenuEntries(bool isFollowing) {
    return [
      CalmPopupMenuEntry<MenuOption>.item(
        value: MenuOption.follow,
        label: isFollowing ? t.comicInfo.unfollow : t.comicInfo.follow,
        icon: isFollowing
            ? Icons.notifications_off_rounded
            : Icons.notifications_active_rounded,
      ),
      if (_type == ComicEntryType.download) ...[
        if (AppClientModeStore.isLocalMode)
          CalmPopupMenuEntry<MenuOption>.item(
            value: MenuOption.edit,
            label: t.comicEdit.title,
            icon: Icons.edit_outlined,
          ),
        CalmPopupMenuEntry<MenuOption>.item(
          value: MenuOption.export,
          label: t.comicInfo.exportComic,
          icon: Icons.save_alt_rounded,
        ),
      ],
    ];
  }

  Widget _loadingDetail(BuildContext context) {
    final wide = _isWideDesktop(MediaQuery.sizeOf(context).width);
    final staticLoading = ref.watch(
      globalSettingNotifierProvider.select(
        (state) => state.eInkSetting.shouldRemoveLoadingSpinner,
      ),
    );
    final actions =
        ref.watch(
          globalSettingNotifierProvider.select(
            (state) => state.comicDetailSetting.hasVisibleActions,
          ),
        )
        ? ComicOperationWidget.pending(from: widget.from, inline: wide)
        : null;
    final details = CalmCard(
      radius: 16,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CalmSectionHeader(title: t.comicInfo.description),
          const SizedBox(height: 8),
          const FractionallySizedBox(
            widthFactor: .72,
            child: CalmSkeletonBox(height: 14),
          ),
        ],
      ),
    );
    return TickerMode(
      enabled: !staticLoading && !MediaQuery.disableAnimationsOf(context),
      child: CustomScrollView(
        primary: false,
        slivers: [
          SliverPadding(
            padding: EdgeInsets.only(top: wide ? 14 : 8),
            sliver: _constrainedSliver(
              SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ComicParticularsWidget(
                      comicInfo: null,
                      from: widget.from,
                      type: _type,
                      coverFlight: widget.coverFlight,
                      wideDesktop: wide,
                      desktopInlineActions: wide ? actions : null,
                      desktopDetails: wide ? details : null,
                      desktopPrimaryAction: wide
                          ? _ReadActionButton(
                              hasHistory: context
                                  .watch<StringSelectCubit>()
                                  .state
                                  .isNotEmpty,
                              expand: true,
                            )
                          : null,
                    ),
                    if (!wide) ...[
                      if (actions != null) ...[_buildDivider(), actions],
                      _buildDivider(),
                      details,
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _infoView(
    NormalComicAllInfo normalComicAllInfo,
    bool localCollected,
    Set<String> readChapterIds,
  ) {
    final comicInfo = normalComicAllInfo.comicInfo;
    _title = comicInfo.title;
    final globalSetting = ref.watch(globalSettingNotifierProvider);
    final clickCoverToStartReading = globalSetting.clickCoverToStartReading;
    final showOperationActions =
        globalSetting.comicDetailSetting.hasVisibleActions;

    // 带缓存：bloc 同实例 + 倒序开关不变时零计算，直接复用上次结果。
    final displayEps = _resolveDisplayEps(normalComicAllInfo.eps);
    // 下载类型进来的一定是本地记录（只含已下载章节）；在线页插件允许下载时
    // 才显示章节下载按钮。
    final showDownloadUi =
        normalComicAllInfo.allowDownload || _type == ComicEntryType.download;
    // controller 绑定（key 不变时内部早退，零成本）；漫画切换时清空折叠态。
    _dlController.attach(
      from: widget.from,
      comicId: _comicId,
      comicTitle: comicInfo.title,
      allowDownload: showDownloadUi,
      // 封面随任务一起入队：批量下载时用户可能还没进过详情页，
      // 任务卡片与下载记录都能直接拿到封面。
      coverUrl: comicInfo.cover.url,
      coverPath: comicInfo.cover.path,
    );
    final comicKey = '${widget.from}:$_comicId';
    if (_collapsedForComic != comicKey) {
      _collapsedForComic = comicKey;
      _collapsedGroups.clear();
    }
    final previewCapability = ComicPreviewCapability.fromInfo(
      normalComicAllInfo,
    );
    final showPreview =
        _type != ComicEntryType.download && previewCapability.enabled;
    final recommendItems = normalComicAllInfo.recommend.isEmpty
        ? const <UnifiedComicListItem>[]
        : _resolveRecommendItems(normalComicAllInfo.recommend);
    final isWideDesktop = _isWideDesktop(MediaQuery.sizeOf(context).width);
    final hasMetadataOrDescription =
        comicInfo.metadata.isNotEmpty ||
        comicInfo.description.trim().isNotEmpty;
    final hasCreator =
        comicInfo.creator.name.trim().isNotEmpty ||
        comicInfo.creator.avatar.url.trim().isNotEmpty;
    final detailsCard = hasMetadataOrDescription
        ? SizedBox(
            width: double.infinity,
            child: CalmCard(
              radius: 16,
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var i = 0; i < comicInfo.metadata.length; i++) ...[
                    if (i > 0) const SizedBox(height: 8),
                    AllChipWidget(
                      comicId: comicInfo.id,
                      metadata: comicInfo.metadata[i],
                      from: widget.from,
                    ),
                  ],
                  if (comicInfo.metadata.isNotEmpty &&
                      comicInfo.description.trim().isNotEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 10),
                      child: CalmDivider(),
                    ),
                  if (comicInfo.description.trim().isNotEmpty)
                    _DescriptionSection(
                      description: comicInfo.description.let(
                        convertChineseForDisplay,
                      ),
                    ),
                ],
              ),
            ),
          )
        : null;
    final creatorCard = hasCreator
        ? (isWideDesktop
              ? CreatorInfoWidget(
                  creator: comicInfo.creator,
                  from: widget.from,
                  imageKey: comicInfo.id,
                )
              : Align(
                  alignment: Alignment.centerLeft,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 460),
                    child: CreatorInfoWidget(
                      creator: comicInfo.creator,
                      from: widget.from,
                      imageKey: comicInfo.id,
                    ),
                  ),
                ))
        : null;

    return BlocSelector<StringSelectCubit, String, bool>(
      selector: (state) => state.isNotEmpty,
      builder: (context, hasHistory) {
        void startRead() =>
            goToComicRead(context, _comicId, _type, comicInfoDyn, widget.from);
        final operationBar = showOperationActions
            ? ComicOperationWidget(
                normalInfo: normalComicAllInfo,
                from: widget.from,
                collectionTargetId: widget.collectionTargetId,
                collectionTargetName: widget.collectionTargetName,
                comicInfo: comicInfoDyn,
                initialCollected: localCollected,
                inline: isWideDesktop,
              )
            : null;
        Widget reveal(Widget child) =>
            FadeTransition(opacity: _contentOpacity, child: child);
        final refreshable = RefreshIndicator(
          onRefresh: () async {
            // 本地漫画没有线上详情可刷新，保持下载入口语义继续读本地记录。
            _type = resolveLocalComicEntryType(
              widget.from,
              ComicEntryType.normal,
            );
            _isReversed = ref
                .read(globalSettingNotifierProvider)
                .bookshelfSetting
                .reverseChapters;

            context.read<GetComicInfoBloc>().add(
              GetComicInfoEvent(
                comicId: _comicId,
                from: widget.from,
                type: _type,
                extern: widget.extern,
              ),
            );
          },
          child: CustomScrollView(
            controller: _scrollController,
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverPadding(
                padding: EdgeInsets.only(top: isWideDesktop ? 14 : 8),
                sliver: _constrainedSliver(
                  SliverToBoxAdapter(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ComicParticularsWidget(
                          coverFlight: widget.coverFlight,
                          comicInfo: comicInfo,
                          reveal: _contentOpacity,
                          from: widget.from,
                          type: _type,
                          onCoverTap: clickCoverToStartReading
                              ? startRead
                              : null,
                          onContinueRead: hasHistory ? startRead : null,
                          wideDesktop: isWideDesktop,
                          desktopPrimaryAction: isWideDesktop
                              ? _ReadActionButton(
                                  hasHistory: hasHistory,
                                  activation: _contentOpacity,
                                  expand: true,
                                  onPressed: startRead,
                                )
                              : null,
                          desktopLeftExtra: isWideDesktop && creatorCard != null
                              ? reveal(creatorCard)
                              : null,
                          desktopInlineActions:
                              isWideDesktop && operationBar != null
                              ? reveal(operationBar)
                              : null,
                          desktopDetails: isWideDesktop && detailsCard != null
                              ? reveal(detailsCard)
                              : null,
                        ),
                        if (!isWideDesktop) ...[
                          if (operationBar != null) ...[
                            _buildDivider(),
                            reveal(operationBar),
                          ],
                          if (detailsCard != null) ...[
                            _buildDivider(),
                            reveal(detailsCard),
                          ],
                          if (creatorCard != null) ...[
                            _buildDivider(),
                            reveal(creatorCard),
                          ],
                        ],
                      ],
                    ),
                  ),
                ),
              ),
              ...<Widget>[
                // 章节头：标题 + 计数/倒序 badge（虚拟化列表的 header sliver）。
                _constrainedSliver(
                  SliverToBoxAdapter(
                    child: Column(
                      children: [
                        _buildDivider(),
                        _EpisodeHeader(
                          title: t.comicInfo.chapterList,
                          countText: _chapterCountLabel(displayEps),
                          reversed: _isReversed,
                          onToggleOrder: _toggleOrder,
                          onDownloadChapters:
                              _type != ComicEntryType.download &&
                                  normalComicAllInfo.allowDownload &&
                                  displayEps.isNotEmpty
                              ? () => _openChapterDownloadPicker(displayEps)
                              : null,
                        ),
                      ],
                    ),
                  ),
                ),
                // 章节列表：单组走扁平 Sliver，多组直接展开为多个顶层 sliver
                // （组头 pinned + 组内容），后组吸顶时自然顶掉前组。
                ..._buildEpisodeSlivers(
                  context: context,
                  displayEps: displayEps,
                  showDownloadUi: showDownloadUi,
                  allInfo: comicInfoDyn,
                  epsLength: normalComicAllInfo.eps.length,
                  downloadDisabledReason:
                      normalComicAllInfo.allowDownloadReason,
                  readChapterIds: readChapterIds,
                ),
                if (recommendItems.isNotEmpty)
                  _constrainedSliver(
                    SliverToBoxAdapter(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildDivider(),
                          Padding(
                            padding: const EdgeInsets.only(top: 10, bottom: 10),
                            child: CalmSectionHeader(
                              title: t.comicInfo.related,
                            ),
                          ),
                          RecommendWidget(comicList: recommendItems),
                        ],
                      ),
                    ),
                  ),
                if (showPreview) ...[
                  _constrainedSliver(const ComicPreviewSliver()),
                ],
              ].map(
                (sliver) => SliverFadeTransition(
                  opacity: _contentOpacity,
                  sliver: sliver,
                ),
              ),
              const SliverPadding(
                padding: EdgeInsets.only(bottom: 180),
                sliver: SliverToBoxAdapter(child: SizedBox.shrink()),
              ),
            ],
          ),
        );

        if (!showPreview) return refreshable;

        return BlocProvider(
          key: ValueKey('preview:${widget.from}:$_comicId'),
          create: (_) => ComicPreviewBloc(
            comicId: _comicId,
            from: widget.from,
            capability: previewCapability,
            extern: widget.extern ?? const <String, dynamic>{},
          )..add(const LoadComicPreview()),
          child: Builder(
            builder: (context) => NotificationListener<ScrollNotification>(
              onNotification: (notification) {
                if (notification.metrics.pixels >=
                    notification.metrics.maxScrollExtent * 0.9) {
                  context.read<ComicPreviewBloc>().add(
                    const LoadComicPreview(loadMore: true),
                  );
                }
                return false;
              },
              child: refreshable,
            ),
          ),
        );
      },
    );
  }

  Widget _constrainedSliver(Widget sliver) {
    return SliverLayoutBuilder(
      builder: (context, constraints) {
        final horizontalPadding = _constrainedHorizontalPadding(
          constraints.crossAxisExtent,
        );
        return SliverPadding(
          padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
          sliver: sliver,
        );
      },
    );
  }

  Widget _buildDivider() {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 10),
      child: CalmDivider(),
    );
  }

  String _buildZipFileName() {
    final rawName = _title.trim().isEmpty ? _comicId : _title.trim();
    final safeName = rawName.replaceAll(RegExp(r'[<>:"/\\|?* ]'), '_');
    return '$safeName.zip';
  }

  Future<ExportType?> _pickExportType() async {
    if (BreezePlatform.isIOS || isOhos) return ExportType.zip;

    return showCalmDialog<ExportType>(
      context,
      title: t.comicInfo.exportTitle,
      subtitle: t.comicInfo.exportSubtitle,
      icon: Icons.save_alt_rounded,
      actionsBuilder: (dialogContext) => [
        CalmButton(
          label: t.common.cancel,
          variant: CalmButtonVariant.ghost,
          onPressed: () => Navigator.of(dialogContext).pop(),
        ),
        CalmButton(
          label: t.comicInfo.folder,
          icon: Icons.folder_outlined,
          variant: CalmButtonVariant.tonal,
          onPressed: () => Navigator.of(dialogContext).pop(ExportType.folder),
        ),
        CalmButton(
          label: t.comicInfo.zip,
          icon: Icons.folder_zip_outlined,
          variant: CalmButtonVariant.primary,
          onPressed: () => Navigator.of(dialogContext).pop(ExportType.zip),
        ),
      ],
      bodyBuilder: (dialogContext) => const SizedBox.shrink(),
    );
  }

  Future<String?> _pickExportDirectory() async => getDirectoryPath();

  Future<String?> _resolveExportDirectory() async {
    // iOS / OHOS 无可用目录选择器，导出到缓存后再系统保存/分享。
    if (BreezePlatform.isIOS || isOhos) {
      return getCachePath();
    }
    final customPath = globalSetting.customExportPath.trim();
    if (customPath.isNotEmpty) {
      return customPath;
    }
    if (BreezePlatform.isAndroid) {
      final granted = await requestExportPermission();
      if (!granted) {
        throw StateError(t.comicInfo.exportPermissionDenied);
      }
      return createDownloadDir();
    }
    return _pickExportDirectory();
  }

  void _logExportPath(String path) {
    if (!(BreezePlatform.isAndroid ||
        BreezePlatform.isMacOS ||
        BreezePlatform.isWindows ||
        BreezePlatform.isLinux)) {
      return;
    }

    final displayPath = BreezePlatform.isAndroid
        ? _simplifyAndroidPathForLog(path)
        : path;
    logger.d('Exported comic path: $displayPath');
  }

  String _simplifyAndroidPathForLog(String path) {
    final normalized = path.replaceAll('\\', '/');
    final downloadIndex = normalized.indexOf('/Download/');
    if (downloadIndex >= 0) {
      return normalized.substring(downloadIndex + 1);
    }
    return normalized;
  }

  void _showExportDirectory(String exportedPath, ExportType exportType) {
    if (!(BreezePlatform.isAndroid ||
        BreezePlatform.isMacOS ||
        BreezePlatform.isWindows ||
        BreezePlatform.isLinux)) {
      return;
    }

    final exportDirectory = exportType == ExportType.zip
        ? p.dirname(exportedPath)
        : exportedPath;
    final displayPath = BreezePlatform.isAndroid
        ? _simplifyAndroidPathForLog(exportDirectory)
        : exportDirectory;
    showInfoToast(
      t.comicInfo.exportDirectory(displayPath: displayPath),
      duration: const Duration(seconds: 5),
    );
  }

  // 编辑逻辑
  Future<void> _handleEdit() async {
    const service = ComicEditService();
    if (await service.hasIncompleteDownload(widget.from, _comicId)) {
      showErrorToast(t.comicEdit.lockedMessage);
      return;
    }
    if (!mounted) return;

    await context.pushRoute(
      ComicEditRoute(from: widget.from, comicId: _comicId),
    );
    if (!mounted) return;
    context.read<GetComicInfoBloc>().add(
      GetComicInfoEvent(
        comicId: _comicId,
        from: widget.from,
        type: _type,
        extern: widget.extern,
      ),
    );
  }

  // 导出逻辑
  Future<void> _handleExport() async {
    try {
      if (!mounted) return;

      final exportType = await _pickExportType();
      if (exportType == null) return;

      final exportDir = await _resolveExportDirectory();
      if (exportDir == null) return;

      final zipFileName = _buildZipFileName();
      final targetZipPath = p.join(exportDir, zipFileName);

      if (isOhos) {
        final saved = await saveOhosFileToPicker(
          targetZipPath,
          suggestedName: zipFileName,
        );
        if (saved) {
          showSuccessToast(t.comicInfo.exportSuccess);
          try {
            await File(targetZipPath).delete();
          } catch (_) {}
        }
        return;
      }

      if (BreezePlatform.isIOS) {
        // 不写入 cacheZipPath：open_file 在分享面板弹出后即返回，
        // finally 里删除会导致用户还没保存文件就被删掉。
        final iosZipPath = targetZipPath;
        final iosZipFile = File(iosZipPath);
        if (await iosZipFile.exists()) {
          await iosZipFile.delete();
        }

        await exportComic(
          _comicId,
          ExportType.zip,
          widget.from,
          path: iosZipPath,
        );

        // 弹出系统分享面板，用户可「存储到文件」
        await openFileWithSystem(iosZipPath);
        showSuccessToast(t.comicInfo.exportSuccess);
        _logExportPath(iosZipPath);
        return;
      }

      final exportPath = exportType == ExportType.zip
          ? targetZipPath
          : exportDir;

      final exportedPath = await exportComic(
        _comicId,
        exportType,
        widget.from,
        path: exportPath,
      );
      _showExportDirectory(exportedPath, exportType);
      _logExportPath(exportedPath);
    } catch (e) {
      logger.e(e);
      final errorMessage = e is StateError
          ? e.message.toString()
          : t.comicInfo.exportFailedWithError(
              error: normalizeSearchErrorMessage(e),
            );
      showErrorToast(errorMessage, duration: const Duration(seconds: 5));
    }
  }

  // 切换章节列表的倒序/正序显示
  void _toggleOrder() => setState(() => _isReversed = !_isReversed);

  /// 章节计数文案：只显示总数 `N 话`。各组明细已在组头上（`组名 · N 话`），
  /// 头部 badge 不再重复，窄屏下省位置。
  String _chapterCountLabel(List<dynamic> displayEps) {
    return t.comicInfo.episodeCount(count: displayEps.length);
  }

  Future<void> _toggleFollow(bool isFollowing) async {
    final info = _currentInfo;
    if (info == null) {
      showErrorToast(t.comicInfo.detailsNotLoaded);
      return;
    }

    if (isFollowing) {
      await _confirmAndRemoveFollow(info.comicInfo.title);
      return;
    }

    await ref
        .read(comicFollowNotifierProvider.notifier)
        .addOrUpdateFollow(
          source: widget.from,
          comicId: _comicId,
          info: info,
          lastChapterCount: info.eps.length,
        );
    if (mounted) {
      showSuccessToast(t.comicInfo.followed);
    }
  }

  Future<void> _confirmAndRemoveFollow(String title) async {
    final confirmed = await showCalmDialog<bool>(
      context,
      title: t.comicInfo.confirmUnfollowTitle,
      icon: Icons.notifications_off_rounded,
      tone: CalmTone.warning,
      bodyBuilder: (dialogContext) => Text(
        t.comicInfo.confirmUnfollowContent(title: title),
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
          label: t.common.ok,
          variant: CalmButtonVariant.danger,
          onPressed: () => Navigator.of(dialogContext).pop(true),
        ),
      ],
    );
    if (confirmed != true) {
      return;
    }
    if (!mounted) {
      return;
    }
    await ref
        .read(comicFollowNotifierProvider.notifier)
        .removeFollow(widget.from, _comicId);
    if (mounted) {
      showSuccessToast(t.comicInfo.unfollowed);
    }
  }

  List<UnifiedComicListItem> _resolveRecommendItems(List<Recommend> recommend) {
    return recommend
        .map((item) {
          // 优先使用 extern 中的 unifiedItem
          final unifiedJson = asJsonMap(item.extern)['unifiedItem'];
          if (unifiedJson != null) return asJsonMap(unifiedJson);

          // 否则从 Recommend 对象构造 JSON
          return item.toJson();
        })
        .where((json) => json.isNotEmpty)
        .map(
          (json) =>
              UnifiedComicListItem.fromJson(json).copyWith(source: widget.from),
        )
        .toList();
  }

  /// 进在线详情即确认：把当前线上总数记为已确认基线并清掉红点。
  ///
  /// 只有 `comicInfo` 是 [PluginComicDetailSource]（在线详情）时才同步：
  /// 下载入口的是本地快照（已下载数），不能当线上总数写。
  void _syncFollowFromOnlineDetail(dynamic comicInfo, NormalComicAllInfo info) {
    if (comicInfo is! PluginComicDetailSource) return;
    final comicId = info.comicInfo.id;
    final eps = comicInfo.eps;
    if (eps.isEmpty) return;
    // 同一数只同步一次；下拉刷新后变大才再同步。
    if ((_followSyncedCounts[comicId] ?? 0) >= eps.length) return;
    _followSyncedCounts[comicId] = eps.length;
    final latest = eps.reduce(
      (left, right) => left.order >= right.order ? left : right,
    );
    ref
        .read(comicFollowNotifierProvider.notifier)
        .syncFollowFromDetailAndPersist(
          source: widget.from,
          comicId: comicId,
          onlineChapterCount: eps.length,
          onlineLatestTitle: latest.name,
        );
  }

  void _toggleGroup(String groupKey) {
    setState(() {
      if (_collapsedGroups.contains(groupKey)) {
        _collapsedGroups.remove(groupKey);
      } else {
        _collapsedGroups.add(groupKey);
      }
    });
  }

  Future<void> _onChapterAction(
    BuildContext context,
    DownloadChapter chapter,
    bool downloadAllowed,
  ) async {
    if (!downloadAllowed) {
      _showDownloadDisabledToast('');
      return;
    }
    final status = _dlController.statusOf(chapter);
    switch (status) {
      case ChapterDownloadStatus.notDownloaded:
      case ChapterDownloadStatus.failed:
        await _dlController.downloadSingle(context, chapter);
        break;
      case ChapterDownloadStatus.queued:
      case ChapterDownloadStatus.downloading:
        await _dlController.cancelChapter(context, chapter);
        break;
      case ChapterDownloadStatus.downloaded:
        final wholeDeleted = await _dlController.deleteSingle(context, chapter);
        if (wholeDeleted && _type == ComicEntryType.download) {
          if (context.mounted) context.pop();
        }
        break;
    }
  }

  // 选中态/下载态不在这里读取，行内各自订阅 selectionCubit / statusCubit。
  // [doc] 与 [chapter] 一一对应（同一下标），[index] 为组内下标，
  // [displayTotal] 为组内总数（扁平路径传 null，即今天的行为）。
  Widget _buildEpisodeRow(
    BuildContext context, {
    required DownloadChapter chapter,
    required Ep doc,
    required int index,
    required int? displayTotal,
    required dynamic allInfo,
    required int epsLength,
    required bool downloadAllowed,
    required String downloadDisabledReason,
    required bool isRead,
  }) {
    return EpButtonWidget(
      key: ValueKey(chapter.id),
      doc: doc,
      chapter: chapter,
      controller: _dlController,
      allInfo: allInfo,
      epsLength: epsLength,
      displayTotal: displayTotal,
      type: _type,
      comicId: _comicId,
      from: widget.from,
      index: index,
      isReversed: _isReversed,
      isRead: isRead,
      downloadAllowed: downloadAllowed,
      downloadDisabledReason: downloadDisabledReason,
      onAction: () => _onChapterAction(context, chapter, downloadAllowed),
      onToggleSelect: () => _dlController.toggleSelect(chapter.id),
      onEnterSelect: () {
        if (!downloadAllowed) {
          _showDownloadDisabledToast(downloadDisabledReason);
          return;
        }
        _dlController.enterSelection(chapter.id);
      },
    );
  }

  void _showDownloadDisabledToast(String reason) {
    final trimmed = reason.trim();
    showInfoToast(trimmed.isNotEmpty ? trimmed : t.comicInfo.downloadForbidden);
  }

  /// 章节区顶层 slivers：单组走扁平 Sliver，多组直接展开
  /// （组头 pinned + 组内容），后组吸顶时自然顶掉前组。
  ///
  /// 组头/组内容各自包一层 SliverLayoutBuilder 算内容宽度（断点与水平边距），
  /// 与其它区共用 `_constrainedSliver` 逻辑，不再经 `SliverMainAxisGroup` 中转。
  List<Widget> _buildEpisodeSlivers({
    required BuildContext context,
    required List<dynamic> displayEps,
    required bool showDownloadUi,
    required dynamic allInfo,
    required int epsLength,
    required String downloadDisabledReason,
    required Set<String> readChapterIds,
  }) {
    // adapt 带元素级缓存：displayEps 引用不变时直接复用，不重建 DownloadChapter。
    final chapters = _dlController.adaptEps(displayEps);
    if (chapters.isEmpty) {
      return [
        _constrainedSliver(
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: CalmEmptyState(
                icon: Icons.menu_book_outlined,
                title: t.comicInfo.noChapters,
              ),
            ),
          ),
        ),
      ];
    }

    // 多组时按下标切段（displayEps 已全局排序，组顺序=首次出现顺序，
    // 倒序开关翻转的是整条 displayEps，即全局翻转）。
    final indexGroups = _groupDisplayIndices(displayEps);
    // 宽度快照：只与视口宽有关，build 期算一次。SliverConstraints 含
    // scrollOffset——继续用 SliverLayoutBuilder 算宽度会滚动每帧重跑，
    // header 的普通 LayoutBuilder 是 Box 约束不受影响，保留。
    final metrics = EpisodeSliverMetrics.of(MediaQuery.sizeOf(context).width);
    if (indexGroups.length <= 1) {
      return [
        _FlatEpisodeSliver(
          chapters: chapters,
          displayEps: displayEps,
          metrics: metrics,
          rowBuilder: (context, chapter, doc, index) => _buildEpisodeRow(
            context,
            chapter: chapter,
            doc: doc,
            index: index,
            displayTotal: null,
            allInfo: allInfo,
            epsLength: epsLength,
            downloadAllowed: showDownloadUi,
            downloadDisabledReason: downloadDisabledReason,
            isRead: readChapterIds.contains(chapter.id),
          ),
        ),
      ];
    }
    final slivers = <Widget>[];
    for (var g = 0; g < indexGroups.length; g++) {
      final indices = indexGroups[g].items;
      final groupKey = indexGroups[g].title;
      final expanded = !_collapsedGroups.contains(groupKey);
      slivers.add(
        // 用 flutter_sticky_header 的 SliverStickyHeader：header 与内容绑在
        // 同一个 render object 里，顶替由库原生处理。注意库不做组间间距，
        // 由本组内容底部统一留 12（见 _GroupEpisodeSliver），组头自身不再加
        // topPadding——header 内部留白会参与吸顶高度，导致顶替错位。
        SliverStickyHeader(
          header: _ChapterGroupHeaderBar(
            horizontalPadding: metrics.horizontalPadding,
            title: chapterGroupDisplayTitle(
              indexGroups[g].title,
              t.comicInfo.untitledGroup,
            ),
            countLabel: t.comicInfo.groupEpisodeCount(count: indices.length),
            // 下载列表点击时才按下标收集，不在每次 build 预分配 O(N) List。
            onDownloadGroup: showDownloadUi
                ? () => _downloadGroup(context, [
                    for (final i in indices) chapters[i],
                  ])
                : null,
            onToggle: () => _toggleGroup(groupKey),
            expanded: expanded,
          ),
          // 折叠组内容传 null：库只留吸顶头，章节行 widget 都不建。
          sliver: expanded
              ? _GroupEpisodeSliver(
                  chapters: chapters,
                  displayEps: displayEps,
                  indices: indices,
                  metrics: metrics,
                  rowBuilder: (context, chapter, doc, index) =>
                      _buildEpisodeRow(
                        context,
                        chapter: chapter,
                        doc: doc,
                        index: index,
                        displayTotal: indices.length,
                        allInfo: allInfo,
                        epsLength: epsLength,
                        downloadAllowed: showDownloadUi,
                        downloadDisabledReason: downloadDisabledReason,
                        isRead: readChapterIds.contains(chapter.id),
                      ),
                )
              : null,
        ),
      );
    }
    return slivers;
  }

  /// 组头“下载本组”：只下可下载子集（未下载/失败），空则 toast 提示。
  Future<void> _downloadGroup(
    BuildContext context,
    List<DownloadChapter> groupChapters,
  ) {
    return _dlController.downloadChapters(context, groupChapters);
  }

  /// 打开批量章节下载选择器（章节多选 -> 目标文件夹 -> 入队）。
  ///
  /// 选择器内部自带正/倒序切换（`descending == false` 时按传入顺序显示），
  /// 因此这里始终传入正序章节列表，避免详情页已倒序时发生二次翻转。
  Future<void> _openChapterDownloadPicker(List<dynamic> displayEps) {
    final adapted = _dlController.adaptEps(displayEps);
    final ascending = _isReversed ? adapted.reversed.toList() : adapted;
    return _dlController.pickChaptersAndDownload(
      context,
      ascending,
      descending: _isReversed,
    );
  }

  /// 按下标分组：返回与 displayEps 对齐的下标组（组顺序=首次出现顺序）。
  ///
  /// 带引用缓存：displayEps 同引用时直接复用上次切段。下载进度 tick、
  /// 选中态等触发的父 build 不再跑 `List.generate(N) + N 次 trim`。
  /// 倒序切换/刷新会换 displayEps 引用，自然 miss 重算。
  List<ChapterGroup<int>> _groupDisplayIndices(List<dynamic> displayEps) {
    final cachedRef = _groupedEpsRef;
    if (identical(displayEps, cachedRef)) return _indexGroups;
    final groups = groupIndicesByTitle(
      displayEps.length,
      (i) => resolveChapterGroupTitle(
        groupTitle: (displayEps[i] as Ep).groupTitle,
      ),
    );
    _groupedEpsRef = displayEps;
    _indexGroups = groups;
    return groups;
  }
}

/// 章节网格断点（按内容宽度算）：<560 单列，<720 一列、<960 两列，
/// ≥960 按 320 maxExtent 网格。与今天扁平路径同一份规则。
SliverGridDelegate episodeGridDelegateFor(double contentWidth) {
  if (contentWidth >= 960) {
    return const SliverGridDelegateWithMaxCrossAxisExtent(
      maxCrossAxisExtent: 320,
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      mainAxisExtent: EpButtonWidget.fixedHeight,
    );
  }
  return SliverGridDelegateWithFixedCrossAxisCount(
    crossAxisCount: contentWidth >= 720 ? 2 : 1,
    mainAxisSpacing: 12,
    crossAxisSpacing: 12,
    mainAxisExtent: EpButtonWidget.fixedHeight,
  );
}

typedef EpisodeRowBuilder = Widget Function(
  BuildContext context,
  DownloadChapter chapter,
  Ep doc,
  int index,
);

/// 扁平章节 sliver（单组/老数据）：宽度由外层快照传入，只建可视行。
class _FlatEpisodeSliver extends StatelessWidget {
  const _FlatEpisodeSliver({
    required this.chapters,
    required this.displayEps,
    required this.rowBuilder,
    required this.metrics,
  });

  final List<DownloadChapter> chapters;
  final List<dynamic> displayEps;
  final EpisodeRowBuilder rowBuilder;

  /// 外层一次算好的宽度/边距：SliverLayoutBuilder 的 builder 含 scrollOffset，
  /// 滚动每帧重跑；这里直接复用，不再参与滚动重建。
  final EpisodeSliverMetrics metrics;

  @override
  Widget build(BuildContext context) {
    final padding = EdgeInsets.only(
      left: metrics.horizontalPadding,
      right: metrics.horizontalPadding,
      top: 12,
      bottom: 12,
    );
    if (chapters.length == 1) {
      final chapter = chapters.first;
      return SliverPadding(
        padding: padding,
        sliver: SliverToBoxAdapter(
          child: Align(
            alignment: Alignment.centerLeft,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: rowBuilder(context, chapter, displayEps.first as Ep, 0),
            ),
          ),
        ),
      );
    }
    if (metrics.singleColumn) {
      return SliverPadding(
        padding: padding,
        sliver: SliverList.builder(
          itemCount: chapters.length,
          itemBuilder: (context, i) {
            final chapter = chapters[i];
            return Padding(
              key: ValueKey('pad:${chapter.id}'),
              padding: const EdgeInsets.only(bottom: 10),
              child: rowBuilder(context, chapter, displayEps[i] as Ep, i),
            );
          },
        ),
      );
    }
    final gridDelegate = chapters.length == 2
        ? const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            mainAxisExtent: EpButtonWidget.fixedHeight,
          )
        : metrics.gridDelegate!;
    return SliverPadding(
      padding: padding,
      sliver: SliverGrid.builder(
        itemCount: chapters.length,
        gridDelegate: gridDelegate,
        itemBuilder: (context, i) =>
            rowBuilder(context, chapters[i], displayEps[i] as Ep, i),
      ),
    );
  }
}

/// 章节区宽度快照：build 时按视口宽算一次，滚动路径不再重算。
///
/// SliverConstraints 含 scrollOffset，SliverLayoutBuilder.builder 滚动每帧
/// 重跑（constraints != 上次必然 rebuild）。而宽度只与 crossAxisExtent 有关，
/// CustomScrollView 里它等于视口宽（除旋转/分屏外不变），这里用 MediaQuery
/// 在 build 期快照，彻底脱离滚动 layout 回调。
class EpisodeSliverMetrics {
  const EpisodeSliverMetrics({
    required this.horizontalPadding,
    required this.singleColumn,
    required this.gridDelegate,
  });

  factory EpisodeSliverMetrics.of(double viewportWidth) {
    final horizontalPadding = _constrainedHorizontalPadding(viewportWidth);
    final contentWidth = viewportWidth - horizontalPadding * 2;
    return EpisodeSliverMetrics(
      horizontalPadding: horizontalPadding,
      singleColumn: contentWidth < 560,
      gridDelegate: contentWidth < 560
          ? null
          : episodeGridDelegateFor(contentWidth),
    );
  }

  final double horizontalPadding;
  final bool singleColumn;
  final SliverGridDelegate? gridDelegate;
}

/// 单组章节 sliver：宽度由外层快照传入，无外层边距（组头已占位）。
class _GroupEpisodeSliver extends StatelessWidget {
  const _GroupEpisodeSliver({
    required this.chapters,
    required this.displayEps,
    required this.indices,
    required this.rowBuilder,
    required this.metrics,
  });

  final List<DownloadChapter> chapters;
  final List<dynamic> displayEps;
  final List<int> indices;
  final EpisodeRowBuilder rowBuilder;
  final EpisodeSliverMetrics metrics;

  @override
  Widget build(BuildContext context) {
    // 组内容左右对齐组头：组头包了同样的水平 padding；
    // 底部留 12 与下组头呼应。
    final padding = EdgeInsets.only(
      left: metrics.horizontalPadding,
      right: metrics.horizontalPadding,
      bottom: 12,
    );
    if (metrics.singleColumn) {
      return SliverPadding(
        padding: padding,
        sliver: SliverList.builder(
          itemCount: indices.length,
          itemBuilder: (context, j) {
            final i = indices[j];
            final chapter = chapters[i];
            return Padding(
              key: ValueKey('pad:${chapter.id}'),
              padding: const EdgeInsets.only(bottom: 10),
              child: rowBuilder(context, chapter, displayEps[i] as Ep, j),
            );
          },
        ),
      );
    }
    return SliverPadding(
      padding: padding,
      sliver: SliverGrid.builder(
        itemCount: indices.length,
        gridDelegate: metrics.gridDelegate!,
        itemBuilder: (context, j) {
          final i = indices[j];
          return rowBuilder(context, chapters[i], displayEps[i] as Ep, j);
        },
      ),
    );
  }
}

class _DescriptionSection extends StatelessWidget {
  const _DescriptionSection({required this.description});

  final String description;

  @override
  Widget build(BuildContext context) {
    final c = context.calm;
    final m = context.calmMetrics;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CalmSectionHeader(title: t.comicInfo.description),
        const SizedBox(height: 8),
        CalmExpandableText(
          text: description,
          maxLines: 5,
          expandLabel: t.comicInfo.expandFullText,
          collapseLabel: t.comicInfo.collapse,
          style: TextStyle(fontSize: m.body, color: c.text2, height: 1.65),
        ),
      ],
    );
  }
}

/// 内容区水平边距：与 _ComicInfoState._constrainedSliver 同一份算法，
/// 章节 sliver 自带 SliverLayoutBuilder，用它算出内容宽度后再选单列/网格。
double _constrainedHorizontalPadding(double crossAxisExtent) =>
    ((crossAxisExtent - 1120) / 2).clamp(20.0, double.infinity).toDouble();

bool _isWideDesktop(double viewportWidth) {
  final contentWidth =
      viewportWidth - _constrainedHorizontalPadding(viewportWidth) * 2;
  return contentWidth >= 820;
}

/// 章节列表头：轻盈分组头 + 计数 + 批量下载 + 倒序切换。
class _EpisodeHeader extends StatelessWidget {
  const _EpisodeHeader({
    required this.title,
    required this.countText,
    required this.reversed,
    required this.onToggleOrder,
    this.onDownloadChapters,
  });

  final String title;
  final String countText;
  final bool reversed;
  final VoidCallback onToggleOrder;

  /// 「下载章节」入口；为 null 时不渲染（插件不允许下载 / 下载类型页面）。
  final VoidCallback? onDownloadChapters;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 10, bottom: 6),
      child: CalmSectionHeader(
        title: title,
        countText: countText,
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (onDownloadChapters != null) ...[
              CalmButton(
                label: t.download.downloadChapters,
                icon: Icons.download_outlined,
                variant: CalmButtonVariant.tonal,
                size: CalmButtonSize.xs,
                onPressed: onDownloadChapters,
              ),
              const SizedBox(width: 6),
            ],
            CalmIconButton(
              icon: Icons.north_rounded,
              turns: reversed ? 0.5 : 0,
              tooltip: t.bookshelf.sort,
              onPressed: onToggleOrder,
            ),
          ],
        ),
      ),
    );
  }
}

/// 分组吸顶头：组名 + 计数 + 下载本组。背景不透明，吸顶时内容从下方滑过。
///
/// 普通 widget（高度自适应），交给 flutter_sticky_header 的
/// [SliverStickyHeader] 处理吸顶与顶替，不再手写 delegate 高度。
/// 与章节内容区同一套居中（窄屏左右 20，宽屏与章节行对齐）。

class _ChapterGroupHeaderBar extends StatefulWidget {
  const _ChapterGroupHeaderBar({
    required this.title,
    required this.countLabel,
    required this.onDownloadGroup,
    required this.onToggle,
    required this.expanded,
    required this.horizontalPadding,
  });

  final String title;
  final String countLabel;
  final VoidCallback? onDownloadGroup;
  final VoidCallback onToggle;
  final bool expanded;

  /// 外层 build 期按视口宽算好的水平边距（见 EpisodeSliverMetrics）。
  /// 组头在 SliverStickyHeader 的 header 槽里是 RenderBox 约束，
  /// 复用同一份值即可，不再包 LayoutBuilder。
  final double horizontalPadding;

  @override
  State<_ChapterGroupHeaderBar> createState() => _ChapterGroupHeaderBarState();
}

class _ChapterGroupHeaderBarState extends State<_ChapterGroupHeaderBar> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    // 与章节内容区同一套居中：全宽 Container 下 Center + 最大内容宽约束，
    // 窄屏下左右 20，宽屏下与章节行左右对齐。吸顶时整条背景不断层。
    final c = context.calm;
    final m = context.calmMetrics;
    final viewportWidth = MediaQuery.sizeOf(context).width;
    return Container(
      color: c.bg,
      padding: const EdgeInsets.only(bottom: 8),
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: (viewportWidth - widget.horizontalPadding * 2).clamp(
              0.0,
              double.infinity,
            ),
          ),
          // 整条胶囊可点展开/折叠；下载按钮自己拦截手势，不冒泡。
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            onEnter: (_) => setState(() => _hovered = true),
            onExit: (_) => setState(() => _hovered = false),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: widget.onToggle,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 140),
                curve: Curves.easeOut,
                constraints: BoxConstraints(
                  minHeight: m.isMobile ? m.iconButtonSize + 8 : 38,
                ),
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  color: _hovered ? c.surfaceHover : c.surface2,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    AnimatedRotation(
                      turns: widget.expanded ? 0.5 : 0,
                      duration: const Duration(milliseconds: 160),
                      curve: Curves.easeOutCubic,
                      child: Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: m.isMobile ? 20 : 17,
                        color: c.text2,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Flexible(
                            child: Text(
                              widget.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textHeightBehavior: kCalmTextHeightBehavior,
                              strutStyle: calmStrut(m.bodyLarge),
                              style: TextStyle(
                                fontSize: m.bodyLarge,
                                fontWeight: FontWeight.w600,
                                color: c.text,
                                height: 1.2,
                                leadingDistribution:
                                    TextLeadingDistribution.even,
                              ),
                            ),
                          ),
                          const SizedBox(width: 7),
                          CalmBadge(
                            label: widget.countLabel,
                            tone: CalmBadgeTone.neutral,
                          ),
                        ],
                      ),
                    ),
                    if (widget.onDownloadGroup != null) ...[
                      const SizedBox(width: 8),
                      CalmIconButton(
                        icon: Icons.download_outlined,
                        tooltip: t.comicInfo.downloadGroup,
                        onPressed: widget.onDownloadGroup,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SelectionActionBar extends StatelessWidget {
  const _SelectionActionBar({
    required this.controller,
    required this.isDownloadType,
  });

  final EpisodeDownloadController controller;
  final bool isDownloadType;

  @override
  Widget build(BuildContext context) {
    final chapters = controller.lastChapters;
    final selected = chapters
        .where((c) => controller.selectedIds.contains(c.id))
        .toList();
    final downloadable = controller.downloadableOf(selected);
    final cancellable = controller.cancellableOf(selected);
    final deletable = controller.downloadedOf(selected);
    final allSelected =
        chapters.isNotEmpty && selected.length >= chapters.length;

    final inSelection = controller.selectionMode;
    // 悬浮胶囊条跟随系统手势区，避免被底部安全区压住。
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    return Positioned(
      bottom: 8 + bottomInset,
      left: 8,
      right: 8,
      child: IgnorePointer(
        ignoring: !inSelection,
        child: AnimatedSlide(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          offset: inSelection ? Offset.zero : const Offset(0, 1.0),
          child: AnimatedOpacity(
            duration: const Duration(milliseconds: 160),
            opacity: inSelection ? 1 : 0,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: CalmBatchActionBar(
                  selectedCount: controller.selectedIds.length,
                  onClose: controller.exitSelection,
                  actions: [
                    CalmButton(
                      label: allSelected
                          ? t.bookshelf.deselectAll
                          : t.common.selectAll,
                      icon: allSelected
                          ? Icons.deselect_rounded
                          : Icons.select_all_rounded,
                      variant: CalmButtonVariant.ghost,
                      size: CalmButtonSize.xs,
                      onPressed: chapters.isEmpty
                          ? null
                          : () {
                              if (allSelected) {
                                controller.clearSelection();
                              } else {
                                controller.selectAll(chapters.map((c) => c.id));
                              }
                            },
                    ),
                    CalmButton(
                      label: t.comicInfo.download,
                      icon: Icons.download_outlined,
                      variant: CalmButtonVariant.primary,
                      size: CalmButtonSize.xs,
                      onPressed: downloadable.isEmpty
                          ? null
                          : () async {
                              await controller.downloadChapters(
                                context,
                                selected,
                              );
                            },
                    ),
                    if (cancellable.isNotEmpty)
                      CalmButton(
                        label: t.download.cancelDownload,
                        icon: Icons.cancel_outlined,
                        variant: CalmButtonVariant.danger,
                        size: CalmButtonSize.xs,
                        onPressed: () async {
                          await controller.cancelChapters(context, selected);
                        },
                      ),
                    CalmButton(
                      label: t.common.delete,
                      icon: Icons.delete_outline_rounded,
                      variant: CalmButtonVariant.danger,
                      size: CalmButtonSize.xs,
                      onPressed: deletable.isEmpty
                          ? null
                          : () async {
                              final wholeDeleted = await controller
                                  .deleteChapters(context, selected);
                              if (wholeDeleted) {
                                controller.exitSelection();
                                if (isDownloadType && context.mounted) {
                                  context.pop();
                                }
                              }
                            },
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ReadActionButton extends ConsumerWidget {
  const _ReadActionButton({
    required this.hasHistory,
    this.onPressed,
    this.expand = false,
    this.activation = kAlwaysCompleteAnimation,
  });

  final bool hasHistory;
  final VoidCallback? onPressed;
  final bool expand;
  final Animation<double> activation;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // 轻盈浮空胶囊：不用 FloatingActionButton，也就没有 Hero tag 撞车问题
    // （从带 FAB 的页面 push 进来时旧路由共享默认 tag 会抛错）。
    final loading = onPressed == null;
    final staticLoading = ref.watch(
      globalSettingNotifierProvider.select(
        (state) => state.eInkSetting.shouldRemoveLoadingSpinner,
      ),
    );
    return TickerMode(
      enabled: !staticLoading && !MediaQuery.disableAnimationsOf(context),
      child: CalmButton(
        label: hasHistory ? t.comicInfo.continueRead : t.comicInfo.startRead,
        icon: hasHistory ? Icons.history_rounded : Icons.menu_book_rounded,
        variant: CalmButtonVariant.primary,
        size: CalmButtonSize.md,
        expand: expand,
        loading: loading,
        loadingTransition: loading
            ? kAlwaysDismissedAnimation
            : staticLoading
            ? kAlwaysCompleteAnimation
            : activation,
        onPressed: onPressed,
      ),
    );
  }
}
