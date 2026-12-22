import 'dart:async';

import 'package:auto_route/auto_route.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zephyr/page/mobile_tab_scaffold.dart';
import 'package:zephyr/config/client_mode/app_client_mode.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/config/router/router.gr.dart';
import 'package:zephyr/provider/comic_follow_provider.dart';
import 'package:zephyr/provider/global_setting_provider.dart';
import 'package:zephyr/provider/plugin_registry_provider.dart';
import 'package:zephyr/provider/search_subscription_provider.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/page/search/cubit/search_cubit.dart';
import 'package:zephyr/service/download/download_queue_manager.dart';
import 'package:zephyr/service/lifecycle/foreground_task/foreground_task_service.dart';
import 'package:zephyr/service/lifecycle/ios_background_keep_alive_service.dart';
import 'package:zephyr/service/lifecycle/ohos_background_task_service.dart';
import 'package:zephyr/service/lifecycle/notification_service.dart';
import 'package:zephyr/service/update/check_update.dart';
import 'package:zephyr/ui/ui.dart';
import 'package:zephyr/util/error/error_filter.dart';
import 'package:zephyr/util/storage/manage_cache.dart';
import 'package:zephyr/widgets/memory/memory_overlay_widget.dart';
import 'package:zephyr/widgets/toast.dart';

import 'package:zephyr/main.dart';
import 'package:zephyr/network/server/breeze_server_ws.dart';
import 'package:zephyr/network/server/server_session.dart';
import 'package:zephyr/network/sync/comic_sync_core.dart';
import 'package:zephyr/network/sync/sync_service.dart';
import 'package:zephyr/util/async/debouncer.dart';
import 'package:zephyr/util/device/responsive.dart';
import 'package:zephyr/util/event/event.dart';
import 'package:zephyr/widgets/dialog.dart';
import 'package:zephyr/page/bookshelf/bookshelf.dart';
import 'package:zephyr/page/discover/view/discover_page.dart';
import 'package:zephyr/page/more/view/more.dart';
import 'package:zephyr/page/plugin_home/plugin_home.dart';
import 'package:zephyr/util/platform/platform_compat.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

@RoutePage()
class NavigationBar extends ConsumerStatefulWidget {
  const NavigationBar({super.key});

  @override
  ConsumerState<NavigationBar> createState() => _NavigationBarState();
}

class _NavigationBarState extends ConsumerState<NavigationBar> {
  // _selectedBaseIndex 为规范 tab 序号：0 首页，1 云收藏，2 书架，3 发现，4 更多；
  // 前两项可隐藏，实际位置由可见列表换算，切换开关时保持指向同一页面。
  int _selectedBaseIndex = 0;
  final debouncer = Debouncer(milliseconds: 100);
  DateTime? _lastLoginNavigateAt;
  String? _lastLoginPluginId;
  DateTime? _lastToastShownAt;
  (ToastType, String?, String, Duration)? _lastToastEvent;
  Timer? _autoSyncTimer;
  ProviderSubscription<GlobalSettingState>? _globalSettingSubscription;
  StreamSubscription<BreezeServerEvent>? _serverSyncSubscription;
  StreamSubscription<NoticeSync>? _noticeSyncSubscription;
  StreamSubscription<NeedLogin>? _needLoginSubscription;
  StreamSubscription<ToastEvent>? _toastSubscription;
  late Duration _autoSyncInterval;
  bool _autoSyncRunning = false;

  static bool _notificationsInitialized = false; // ← 使用静态变量，跨实例共享
  bool _isInitializingNotifications = false;
  static bool _followUpdateChecked = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      // 应用更新检查依赖原生安装包 / dart:io 下载，浏览器里没有对应能力。
      if (!isWeb) {
        checkUpdate(context);
      }
      _autoSync();
      manageCacheSize(ref);
      await DownloadQueueManager.instance.resetStuckTasks();
      await DownloadQueueManager.instance.watchTasks(
        startupResumeDelay: const Duration(minutes: 1),
      );
      if (BreezePlatform.isAndroid) {
        await ForegroundTaskService.instance.syncOnAppStart();
      } else if (BreezePlatform.isOhos) {
        await OhosBackgroundTaskService.instance.syncOnAppStart();
      } else if (BreezePlatform.isIOS) {
        await IosBackgroundKeepAliveService.instance.syncOnAppStart();
      }
    });
    final globalSetting = ref.read(globalSettingNotifierProvider);
    _selectedBaseIndex = _normalizeBaseIndex(
      globalSetting.welcomePageNum,
      globalSetting,
    );
    ForegroundTaskService.instance.init();

    initializeNotificationsOnce();
    _scheduleFollowUpdateCheck(context);

    // 自动同步间隔来自同步设置；设置变化时重建定时器。
    _autoSyncInterval = globalSetting.syncSetting.syncIntervalUnit.durationFor(
      globalSetting.syncSetting.syncInterval,
    );
    // 完整 C/S 模式下同步全部由服务端执行（数据只在服务端一份），客户端
    // 不再跑本地定时器，而是订阅 `/api/v1/ws` 的 `sync.succeeded` / `sync.failed`
    // 来刷新缓存与提示。
    if (AppClientModeStore.isServerMode) {
      _watchServerSync();
    } else {
      _restartAutoSyncTimer();
    }
    _globalSettingSubscription = ref.listenManual(
      globalSettingNotifierProvider,
      (previous, state) {
        if (AppClientModeStore.isServerMode) return;
        final next = state.syncSetting.syncIntervalUnit.durationFor(
          state.syncSetting.syncInterval,
        );
        if (next == _autoSyncInterval) {
          return;
        }
        _autoSyncInterval = next;
        _restartAutoSyncTimer();
      },
    );

    // 用来手动触发同步（C/S 模式下 `_autoSync` 自己会跳过，服务端排期器负责跑）。
    _noticeSyncSubscription = eventBus.on<NoticeSync>().listen((event) {
      _autoSync(force: event.force);
    });

    _needLoginSubscription = eventBus.on<NeedLogin>().listen((event) {
      _goToLoginPage(event.from, message: event.message);
    });

    _toastSubscription = eventBus.on<ToastEvent>().listen((event) {
      _showToast(event);
    });
  }

  @override
  void dispose() {
    _globalSettingSubscription?.close();
    _autoSyncTimer?.cancel();
    _serverSyncSubscription?.cancel();
    _noticeSyncSubscription?.cancel();
    _needLoginSubscription?.cancel();
    _toastSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final globalSettingState = ref.watch(globalSettingNotifierProvider);
    // 开关仅在 Android 展示；同时限制实际行为，避免同步设置后影响其他平台。
    final backPressExitEnabled =
        BreezePlatform.isAndroid && globalSettingState.backPressExitEnabled;
    // 隐藏中的当前页可能是被开关关掉的 tab，这里把它挪到最近的可见页，
    // 可见位置由规范序号换算，确保开关切换时仍停留在同一页面。
    _selectedBaseIndex = _normalizeBaseIndex(
      _selectedBaseIndex,
      globalSettingState,
    );
    final visibleBaseIndexes = _visibleBaseIndexes(globalSettingState);
    final pageList = _buildPageList(globalSettingState);
    final navItems = _navItems(globalSettingState);
    return MemoryOverlayWidget(
      enabled: globalSettingState.enableMemoryDebug,
      updateInterval: Duration(seconds: 1),
      child: Builder(
        builder: (context) {
          if (isTablet(context) ||
              BreezePlatform.isWindows ||
              BreezePlatform.isLinux ||
              BreezePlatform.isMacOS) {
            return _buildTabletLayout(
              pageList: pageList,
              navItems: navItems,
              visibleBaseIndexes: visibleBaseIndexes,
            );
          } else {
            final visibleIndex = visibleBaseIndexes.indexOf(_selectedBaseIndex);
            return MobileTabScaffold(
              key: ValueKey(Object.hashAll(visibleBaseIndexes)),
              pages: pageList,
              items: navItems,
              index: visibleIndex < 0 ? 0 : visibleIndex,
              onChanged: (index) => setState(() {
                _selectedBaseIndex = visibleBaseIndexes[index];
              }),
              exitOnBack: backPressExitEnabled,
              useLegacyNavBar: globalSettingState.useLegacyNavigationBar,
            );
          }
        },
      ),
    );
  }

  // 平板 / 桌面布局：CalmUI 轻盈侧边导航轨
  Widget _buildTabletLayout({
    required List<Widget> pageList,
    required List<CalmNavItem> navItems,
    required List<int> visibleBaseIndexes,
  }) {
    final c = context.calm;
    final m = context.calmMetrics;
    final visibleIndex = visibleBaseIndexes.indexOf(_selectedBaseIndex);
    final selectedIndex = visibleIndex < 0 ? 0 : visibleIndex;
    return Scaffold(
      backgroundColor: c.bg,
      body: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CalmNavRail(
            items: navItems,
            currentIndex: selectedIndex,
            fullHeight: true,
            instant: eInkInstantRoutes,
            onChanged: (int index) {
              setState(() {
                _selectedBaseIndex = visibleBaseIndexes[index];
              });
            },
            footer: CalmIconButton(
              icon: Icons.search_rounded,
              tooltip: t.common.search,
              size: m.isMobile ? 48 : null,
              iconSize: m.isMobile ? 24 : null,
              onPressed: () {
                context.pushRoute(
                  SearchRoute(
                    searchState: SearchStates.initial(),
                    aggregateMode: true,
                  ),
                );
              },
            ),
          ),
          Expanded(
            child: MediaQuery.removePadding(
              context: context,
              removeLeft: true,
              child: IndexedStack(index: selectedIndex, children: pageList),
            ),
          ),
        ],
      ),
    );
  }

  /// 规范序号转可见位置；隐藏中的序号回退到最近的可见页。
  int _visibleIndexOf(int baseIndex, GlobalSettingState state) {
    final visible = _visibleBaseIndexes(state);
    final position = visible.indexOf(baseIndex);
    if (position >= 0) return position;
    // 向前找最近可见，找不到则取第一个可见（至少书架/发现/更多常驻）。
    for (var candidate = baseIndex - 1; candidate >= 0; candidate--) {
      final fallback = visible.indexOf(candidate);
      if (fallback >= 0) return fallback;
    }
    return 0;
  }

  /// 规范序号归一化：越界钳制，隐藏中的序号挪到最近可见页。
  int _normalizeBaseIndex(int rawIndex, GlobalSettingState state) {
    final visible = _visibleBaseIndexes(state);
    if (visible.isEmpty) return 2;
    if (visible.contains(rawIndex)) return rawIndex;
    return visible[_visibleIndexOf(rawIndex, state)];
  }

  /// 当前可见 tab 的规范序号列表，顺序与页面列表一致。
  List<int> _visibleBaseIndexes(GlobalSettingState state) {
    return [
      if (state.showPluginHome) 0,
      if (state.showPluginCloudFavorite) 1,
      2,
      3,
      4,
    ];
  }

  List<T> _pickVisible<T>(GlobalSettingState state, List<T> all) {
    final visible = _visibleBaseIndexes(state);
    return [for (final baseIndex in visible) all[baseIndex]];
  }

  // 平板 / 桌面侧边导航项（按开关过滤）
  List<CalmNavItem> _navItems(GlobalSettingState state) {
    final all = [
      CalmNavItem(
        label: t.navigation.home,
        icon: Icons.home_outlined,
        activeIcon: Icons.home_rounded,
      ),
      CalmNavItem(
        label: t.oldHome.cloudFavorite,
        icon: Icons.cloud_outlined,
        activeIcon: Icons.cloud_rounded,
      ),
      CalmNavItem(
        label: t.navigation.bookshelf,
        icon: Icons.menu_book_outlined,
        activeIcon: Icons.menu_book_rounded,
      ),
      CalmNavItem(
        label: t.navigation.discover,
        icon: Icons.explore_outlined,
        activeIcon: Icons.explore_rounded,
      ),
      CalmNavItem(
        label: t.navigation.more,
        icon: Icons.apps_outlined,
        activeIcon: Icons.apps_rounded,
      ),
    ];
    return _pickVisible(state, all);
  }

  List<Widget> _buildPageList(GlobalSettingState state) {
    const all = [
      PluginHomePage(),
      PluginCloudFavoritePage(),
      BookshelfPage(),
      DiscoverPage(),
      MorePage(),
    ];
    return _pickVisible(state, all);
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
    // 完整 C/S 模式：同步由服务端负责（排期器 + 设置页的手动触发），
    // 客户端既没有本地库也不该再推一份，这里直接跳过。
    if (AppClientModeStore.isServerMode) {
      return;
    }
    _autoSyncRunning = true;
    try {
      final globalSettingStore = GlobalSettingStore.instance;
      final globalState = globalSettingStore.state;

      if (!force && globalState.syncSetting.autoSync == false) {
        return;
      }

      if (!isSyncServiceConfigured(globalState)) {
        return;
      }

      try {
        await autoSync(
          globalState,
          globalSettingStore: globalSettingStore,
          comicFollowNotifier: ref.read(comicFollowNotifierProvider.notifier),
          searchSubscriptionNotifier: ref.read(
            searchSubscriptionNotifierProvider.notifier,
          ),
        );
        if (globalState.syncSetting.syncNotify) {
          showSuccessToast(
            force ? t.navigation.syncSuccess : t.navigation.autoSyncSuccess,
          );
        }
      } catch (e, stackTrace) {
        logger.e(e.toString(), stackTrace: stackTrace);
        final isKeyError = e is SyncDecryptionException;
        showErrorToast(
          isKeyError
              ? t.settings.syncKeyErrorCannotDecrypt
              : t.navigation.syncFailedMessage(
                  error: normalizeSearchErrorMessage(e),
                ),
          title: isKeyError
              ? t.settings.syncKeyErrorTitle
              : (force ? t.navigation.syncFailed : t.navigation.autoSyncFailed),
        );
      }
    } finally {
      _autoSyncRunning = false;
    }
  }

  /// 订阅服务端同步结果事件。
  ///
  /// WS 连接由 `RemoteDatabase.connect` 建立并挂在 [ServerSession] 上，这里只是
  /// 复用同一条连接再订阅一次事件流，不新建 WS，也不会影响下载侧的订阅。
  /// 正常启动顺序下会话早于导航栏就绪；万一晚了一帧，补两次延迟重试后放弃。
  void _watchServerSync({int attempt = 0}) {
    final ws = ServerSession.instance.ws;
    if (ws != null) {
      _serverSyncSubscription?.cancel();
      _serverSyncSubscription = ws.events
          .where((event) => event.isSyncEvent)
          .listen(_handleServerSyncEvent);
      return;
    }
    if (!mounted || attempt >= 2) {
      logger.w('未取得 breeze-server 的 WS 会话，跳过同步事件订阅');
      return;
    }
    Timer(const Duration(seconds: 1), () {
      if (mounted) _watchServerSync(attempt: attempt + 1);
    });
  }

  /// 服务端同步结束后刷新客户端缓存，并按 `syncNotify` 提示结果。
  Future<void> _handleServerSyncEvent(BreezeServerEvent event) async {
    if (!mounted) return;
    final succeeded = event.kind == BreezeServerEventKinds.syncSucceeded;
    final manual = event.syncManual;
    final notify = ref
        .read(globalSettingNotifierProvider)
        .syncSetting
        .syncNotify;
    if (succeeded) {
      await _refreshAfterServerSync();
      if (!mounted || !notify) return;
      showSuccessToast(
        manual ? t.navigation.syncSuccess : t.navigation.autoSyncSuccess,
      );
      return;
    }
    final decryptionFailed = event.syncDecryptionFailed;
    logger.w('服务端同步失败: ${event.syncError}');
    if (!mounted || !notify) return;
    showErrorToast(
      decryptionFailed
          ? t.settings.syncKeyErrorCannotDecrypt
          : t.navigation.syncFailedMessage(
              error: normalizeSearchErrorMessage(event.syncError),
            ),
      title: decryptionFailed
          ? t.settings.syncKeyErrorTitle
          : (manual ? t.navigation.syncFailed : t.navigation.autoSyncFailed),
    );
  }

  /// 服务端同步 / 恢复之后重新拉一次客户端缓存（追更、插件、全局设置）。
  Future<void> _refreshAfterServerSync() async {
    if (!mounted) return;
    final comicFollowNotifier = ref.read(comicFollowNotifierProvider.notifier);
    final searchSubscriptionNotifier = ref.read(
      searchSubscriptionNotifierProvider.notifier,
    );
    final pluginRegistryNotifier = ref.read(pluginRegistryProvider.notifier);
    final globalSettingNotifier = ref.read(
      globalSettingNotifierProvider.notifier,
    );
    try {
      await comicFollowNotifier.loadFromDatabase();
    } catch (e, stackTrace) {
      logger.w('刷新追更列表失败', error: e, stackTrace: stackTrace);
    }
    try {
      await searchSubscriptionNotifier.loadFromDatabase();
    } catch (e, stackTrace) {
      logger.w('刷新搜索订阅列表失败', error: e, stackTrace: stackTrace);
    }
    try {
      await pluginRegistryNotifier.refresh();
    } catch (e, stackTrace) {
      logger.w('刷新插件注册表失败', error: e, stackTrace: stackTrace);
    }
    try {
      await globalSettingNotifier.initBox();
    } catch (e, stackTrace) {
      logger.w('刷新全局设置失败', error: e, stackTrace: stackTrace);
    }
    eventBus.fire(const NoticeComicDataChanged());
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

  void _showToast(ToastEvent event) {
    if (!mounted) return;
    final now = DateTime.now();
    final toastEvent = (event.type, event.title, event.message, event.duration);
    if (_lastToastEvent == toastEvent &&
        _lastToastShownAt != null &&
        now.difference(_lastToastShownAt!) < const Duration(seconds: 2)) {
      return;
    }
    _lastToastEvent = toastEvent;
    _lastToastShownAt = now;

    final tone = switch (event.type) {
      ToastType.success => CalmTone.success,
      ToastType.error => CalmTone.danger,
      ToastType.warning => CalmTone.warning,
      ToastType.info => CalmTone.info,
    };

    if (event.message.runes.length < 30) {
      // 有独立标题时标题在上、正文在下；否则把正文当成标题，避免重复两遍。
      final hasTitle = event.title != null && event.title!.trim().isNotEmpty;
      CalmToast.show(
        context,
        title: hasTitle ? event.title! : event.message,
        description: hasTitle ? event.message : null,
        tone: tone,
        duration: event.duration,
      );
    } else {
      late String title;
      if (event.title != null) {
        title = event.title!;
      } else {
        switch (event.type) {
          case ToastType.success:
            title = t.common.success;
            break;
          case ToastType.error:
            title = t.common.error;
            break;
          case ToastType.warning:
            title = t.common.warning;
            break;
          case ToastType.info:
            title = t.common.info;
            break;
        }
      }
      commonDialog(context, title, event.message);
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
        await ref.read(comicFollowNotifierProvider.notifier).checkUpdates();
      } catch (e, stackTrace) {
        logger.e('启动后追更检测失败', error: e, stackTrace: stackTrace);
      }
      try {
        if (!context.mounted) {
          return;
        }
        if (!ref.read(globalSettingNotifierProvider).showSearchSubscription) {
          return;
        }
        await ref
            .read(searchSubscriptionNotifierProvider.notifier)
            .checkUpdates();
      } catch (e, stackTrace) {
        logger.e('启动后搜索订阅检测失败', error: e, stackTrace: stackTrace);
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
