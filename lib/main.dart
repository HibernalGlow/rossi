import 'dart:async';
import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'dart:ui' show AppExitResponse;

import 'package:auto_route/auto_route.dart';
import 'package:desktop_webview_linux/desktop_webview_linux.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:event_bus/event_bus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:logger/logger.dart';
import 'package:flutter/material.dart' as flutter show ColorScheme, ThemeMode;
import 'package:material_ui/material_ui.dart';
import 'package:venire_design_system/venire_design_system.dart';
import 'package:venire_window_chrome/venire_window_chrome.dart'
    show VenireTitleBarDragArea, VenireWindowChromeScope;
import 'package:zephyr/service/app_identity/freya_paths.dart';
import 'package:zephyr/service/app_identity/freya_preferences.dart';
import 'package:zephyr/service/reader/embedded_reader_navigator.dart';
import 'package:zephyr/service/reader/embedded_rossi_riverpod_scope.dart';
import 'package:zephyr/service/reader/embedded_reader_theme_cache.dart';
import 'package:zephyr/service/reader/embedded_rossi_translation_scope.dart';
import 'package:sentry_flutter/sentry_flutter.dart';
import 'package:window_manager/window_manager.dart';
import 'package:worker_manager/worker_manager.dart';
import 'package:zephyr/config/global/global.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/config/global/theme_shape.dart';
import 'package:zephyr/page/setting/common/rossi_settings_ui_controller.dart';
import 'package:zephyr/util/theme/expressive_theme.dart';
import 'package:zephyr/util/theme/expressive_theme_controller.dart';
import 'package:zephyr/util/theme/tweakcn_theme.dart';
import 'package:zephyr/config/router/router.dart';
import 'package:zephyr/cubit/comic_read_preference_cubit.dart';
import 'package:zephyr/cubit/plugin_registry_cubit.dart';
import 'package:zephyr/gpu/page_turn_probe.dart';
import 'package:zephyr/i18n/i18n_helper.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/i18n/system_locale_service.dart';
import 'package:zephyr/network/http/wind_http.dart';
import 'package:zephyr/util/network/doh_setting.dart';
import 'package:zephyr/util/network/network_policy.dart';
import 'package:zephyr/util/system/process_exit.dart';
import 'package:zephyr/util/network/proxy_setting.dart';
import 'package:zephyr/network/sync/sync_device_id.dart';
import 'package:zephyr/service/app_identity/startup.dart';
import 'package:zephyr/service/app_identity/migration_notice.dart';
import 'package:zephyr/database/database.dart';
import 'package:zephyr/database/app_database.dart';
import 'package:zephyr/object_box/model.dart';
import 'package:zephyr/page/comic_follow/cubit/comic_follow_cubit.dart';
import 'package:zephyr/provider/local_preference_provider.dart';
import 'package:zephyr/provider/global_setting_provider.dart';
import 'package:zephyr/platform/desktop/desktop_window.dart';
import 'package:zephyr/platform/desktop/system_tray.dart';
import 'package:zephyr/platform/desktop/window_logic.dart';
import 'package:zephyr/platform/eink/eink_device.dart';
import 'package:zephyr/service/operation_binding/operation_binding_store.dart';
import 'package:zephyr/service/open_intent/open_intents.dart';
import 'package:zephyr/service/venire_workspace_scope.dart';
import 'package:zephyr/service/performance/performance_monitor_service.dart';
import 'package:zephyr/service/reader/reader_chapter_jump_preference.dart';
import 'package:zephyr/service/reader/switch_toast_service.dart';
import 'package:zephyr/service/startup_database_snapshot_service.dart';
import 'package:zephyr/src/rust/api/qjs.dart';
import 'package:zephyr/src/rust/api/simple.dart';
import 'package:zephyr/src/rust/api/system.dart' as rust_system;
import 'package:zephyr/util/error/error_filter.dart';
import 'package:zephyr/util/error/uncaught_error_log.dart';
import 'package:zephyr/util/layout/layout_overflow_guard.dart';
import 'package:zephyr/util/ohos/platform.dart';
import 'package:zephyr/util/ohos/file_bridge.dart';
import 'package:zephyr/util/ohos/platform_plugins.dart';
import 'package:zephyr/util/font/font_profile.dart';
import 'package:zephyr/util/storage/get_path.dart';
import 'package:zephyr/util/storage/manage_cache.dart';
import 'package:zephyr/util/rust/rust_loader.dart';
import 'package:zephyr/widgets/comic_cover_transition.dart';
import 'package:zephyr/widgets/database_incompatible_app.dart';
import 'package:zephyr/widgets/startup_failure_app.dart';
import 'package:zephyr/widgets/desktop/intent.dart';
import 'package:zephyr/video/view/active_video_scope.dart';
import 'package:zephyr/widgets/desktop/desktop_shell_frame.dart';
import 'package:zephyr/widgets/motion/expressive_motion.dart';
import 'package:zephyr/widgets/popup_panel.dart';
import 'package:zephyr/icons/icons.dart';
export 'package:zephyr/network/http/wind_http.dart'
    show WindHttp, FetchResponse, FetchException, fetch, fetchDirect;

part 'parts/main_boot_fallback_part.dart';
part 'parts/main_app_part.dart';

Database? _database;
Database get database => _database!;
Database? get databaseOrNull => _database;
set database(Database value) => _database = value;

final appRouter = AppRouter();

// 全局事件总线实例
EventBus eventBus = EventBus();

var logger = Logger(
  printer: TersePrettyPrinter(),
  // filter: MyAlwaysLogFilter(),
  // output: RemoteOutput(),
);

List<String> cfIpList = [];

final flutterLocalNotificationsPlugin = FlutterLocalNotificationsPlugin();

/// 直接复用路由自己的 Navigator key：MaterialApp.router 会自建 Navigator，
/// 传进来的独立 GlobalKey 不会被挂上，只有这个 key 拿得到当前 overlay。
final navigatorKey = appRouter.navigatorKey;

class AppScrollBehavior extends MaterialScrollBehavior {
  const AppScrollBehavior({
    this.showScrollbar = true,
    this.alwaysVisible = false,
  });

  final bool showScrollbar;
  final bool alwaysVisible;

  @override
  Set<PointerDeviceKind> get dragDevices => {
    ...super.dragDevices,
    PointerDeviceKind.mouse,
  };

  @override
  bool shouldNotify(covariant ScrollBehavior oldDelegate) {
    return oldDelegate is! AppScrollBehavior ||
        showScrollbar != oldDelegate.showScrollbar ||
        alwaysVisible != oldDelegate.alwaysVisible;
  }

  @override
  Widget buildScrollbar(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) {
    // 与 Material 默认一致：横向 ScrollView 不自动加滚动条，
    // 避免 PageView / TabBarView 等周期滚动容器被加上常驻横条。
    if (!showScrollbar ||
        axisDirectionToAxis(details.direction) == Axis.horizontal) {
      return child;
    }
    // 触摸平台没有 hover 唤出滚动条，且 Android 默认 interactive=false；
    // 直接沿用 Material Scrollbar 还会在固定 600ms 后淡出，手指来不及按住。
    // 因此移动端改用 RawScrollbar：闲置后照常隐藏，但把可见窗口延长到 2s，
    // 期间可以直接拖动 thumb；“常驻”开关仍然控制是否永久显示。
    if (isTouchScrollbarPlatform) {
      final theme = Theme.of(context);
      final thumbColor = theme.platform == TargetPlatform.android
          ? theme.highlightColor
          : theme.colorScheme.onSurface.withValues(
              alpha: theme.brightness == Brightness.light ? 0.1 : 0.3,
            );
      return RawScrollbar(
        controller: details.controller,
        thumbVisibility: alwaysVisible,
        interactive: true,
        timeToFade: const Duration(seconds: 2),
        thickness: 6,
        radius: const Radius.circular(3),
        thumbColor: thumbColor,
        child: child,
      );
    }
    return Scrollbar(
      controller: details.controller,
      thumbVisibility: alwaysVisible,
      thickness: 6,
      radius: const Radius.circular(3),
      child: child,
    );
  }
}

class RemoteOutput extends LogOutput {
  final String url;

  RemoteOutput(this.url);

  @override
  void output(OutputEvent event) {
    _sendToServer(event.lines.join('\n'), event.level);
  }

  Future<void> _sendToServer(String message, Level level) async {
    try {
      await fetch(
        url,
        method: 'POST',
        headers: {'Content-Type': 'application/json'},
        body: {'level': level.name, 'message': '\n$message'},
        timeout: const Duration(seconds: 5),
      );
    } catch (e) {
      debugPrint(e.toString());
    }
  }
}

class MyAlwaysLogFilter extends LogFilter {
  @override
  bool shouldLog(LogEvent event) => true; // 强制通过所有日志
}

Future<void> _initOhosUncaughtErrorLogger() async {
  try {
    final logDirectory = await getLogDirectoryPath();
    await initUncaughtErrorFileLogger(logDirectory);
  } catch (_) {
    // 启动早期拿不到目录时保留控制台输出，不阻断应用启动。
  }
}

void _installFallbackErrorHandlers() {
  // 捕获 Flutter 框架层错误（如 Widget 构建中的异常）
  FlutterError.onError = (FlutterErrorDetails details) {
    logger.e(
      "Flutter Framework Error",
      error: details.exception,
      stackTrace: details.stack,
    );
    logUncaughtError(
      details.exception,
      details.stack ?? StackTrace.current,
      source: "Flutter Framework Error",
    );
  };

  // 捕获异步错误和底层错误（如 Future.error, Timer 等）
  PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
    logger.e("Async/Platform Error", error: error, stackTrace: stack);
    logUncaughtError(error, stack, source: "Async/Platform Error");
    return true; // 表示错误已被处理
  };
}

/// 最近一次启动阶段。失败页会显示它，方便定位是 Rust、数据库还是设置阶段出错。
String _startupStage = '初始化';

/// 失败页只显示一次；`main` 外层对 rethrow 的兜底不能再覆盖当前页面。
bool _startupFailureShown = false;

/// 在第一次正常 `runApp` 之前失败时，改为显示启动失败页。
///
/// 调用方随后必须 `rethrow`：Sentry 的 `OnErrorIntegration` 通过
/// `PlatformDispatcher.onError` 接收未处理异常；预先安装的兜底 handler
/// 返回 `true`，所以页面不会被系统结束进程。
void _showStartupFailure(Object error, StackTrace stackTrace) {
  if (_startupFailureShown) return;
  _startupFailureShown = true;
  try {
    runApp(
      StartupFailureApp(
        stage: _startupStage,
        error: error,
        stackTrace: stackTrace,
      ),
    );
  } catch (_) {
    // 连失败页都起不来时，让 rethrow 走全局错误处理器。
  }
}

Future<void> main(List<String> args) async {
  // 框架级错误也落盘：默认的 `presentError` 只往控制台写，而这里没有控制台，
  // 于是「平台视图创建失败」这类错误会彻底消失，表现仍然是一片黑。
  FlutterError.onError = (FlutterErrorDetails details) {
    // 「黄黑溢出斜纹」开关关掉时，溢出类错误整条不上报。
    // 口径与适用范围见 `lib/util/layout/layout_overflow_guard.dart` 顶部。
    if (!shouldReportFlutterError(details)) return;
    FlutterError.presentError(details);
    unawaited(
      _writeBootLog(
        'FlutterError(${details.context ?? '无上下文'})',
        details.exception,
        details.stack,
      ),
    );
  };

  // 1. 基础初始化
  WidgetsFlutterBinding.ensureInitialized();
  // 兜底处理器要在平台插件/业务初始化之前就位：任何启动失败都能显示页面，
  // rethrow 的异常也会被视为已处理，不让系统直接结束进程。
  _installFallbackErrorHandlers();

  // 翻页量具的无人值守模式：设了 `ROSSI_PAGE_TURN_LOG` 就**绕开整个 App 启动**，
  // 只跑 GPU 上屏那条路，把帧时间与分段耗时写成 CSV。
  //
  // 位置是有意的 —— 必须在 `_initServices()` **之前**。量时间的东西不该被数据库
  // 初始化、插件注册、窗口尺寸还原这些东西影响；而且它们跟这条链路本来无关。
  // 判据 C 只在 Release 下成立，而 `flutter test` 只能跑 Debug，
  // 所以量具只能挂在 App 自己身上。见 `lib/gpu/page_turn_probe.dart`。
  if (PageTurnProbe.isRequested) {
    // 量具要用 FRB 打开来源，所以 Rust 侧得先站起来（正常启动里这一步在
    // `_initServices()` 里，这里绕过去了）。
    //
    // 整段包住并把失败落盘：本进程是 GUI 子系统、没有控制台，`print` 与未捕获
    // 异常都不会出现在任何地方，表现成「rc=1、无输出、无文件」，跟「启动崩溃」
    // 分不开（这个坑实际吃过一次）。所以量具的失败路径**只认文件**。
    try {
      await initRustLib();
      runApp(const PageTurnProbeApp());
    } catch (e, stack) {
      await writeProbeBootFailure(e, stack);
      exit(4);
    }
    return;
  }

  _startupStage = '初始化平台插件';
  try {
    installOhosPlatformPlugins();
    // 必须早于任何 SharedPreferences.getInstance()：单例按进程只建一次。
    await installFreyaPreferencesBackendAsync();
  } catch (e, stack) {
    _showStartupFailure(e, stack);
    rethrow;
  }

  // OHOS 没有 Sentry；在启动最早期准备未捕获异常文件日志，
  // 普通业务日志不落盘，避免账号密码等敏感参数进入文件。
  if (isOhos) {
    await _initOhosUncaughtErrorLogger();
  }

  // desktop_webview_linux 必需的标题栏子进程入口
  // 不添加会导致 Linux 下 WebView 窗口关闭时 segfault 崩溃
  if (!kIsWeb && Platform.isLinux && runWebViewTitleBarWidget(args)) {
    return;
  }

  // 右键菜单「用 Rossi 打开」的入站。位置在 Linux 那个子进程入口**之后**：
  // 标题栏子进程也带着同样的命令行参数，在那之前收会把主窗口的参数抢走。
  // 这里只是把路径存起来，真正打开要等首页挂载（见 `lib/service/open_intent/`）。
  OpenIntents.instance.collectFromCommandLine(args);
  unawaited(OpenIntents.instance.attachMacChannel());

  const sentryDsn = String.fromEnvironment('sentry_dsn', defaultValue: '');

  // OHOS 上 Sentry 的 native 侧不可用，直接跳过初始化（Dart 事件也没有传输通道）。
  if (sentryDsn.isEmpty || isOhos) {
    _startupStage = '初始化应用';
    try {
      // 2. 执行业务初始化
      final (globalSettingCubit, pluginRegistryCubit) = await _initServices();

      final comicFollowCubit = ComicFollowCubit();
      final comicReadPreferenceCubit = ComicReadPreferenceCubit();

      _startupStage = '构建界面';
      runApp(
        ProviderScope(
          child: MultiBlocProvider(
            providers: [
              BlocProvider.value(value: globalSettingCubit),
              BlocProvider.value(value: pluginRegistryCubit),
              BlocProvider.value(value: comicFollowCubit),
              BlocProvider.value(value: comicReadPreferenceCubit),
            ],
            child: const MyApp(),
          ),
        ),
      );
    } on DatabaseIncompatibleException {
      await _runDatabaseIncompatibleApp();
    } catch (e, stack) {
      // 显示失败页后 rethrow：全局错误处理器负责落盘/上报。
      logger.e(
        "App Setup Failed at $_startupStage",
        error: e,
        stackTrace: stack,
      );
      await _writeBootLog('initServices（无 Sentry 路径）', e, stack);
      _showStartupFailure(e, stack);
      rethrow;
    }

    return;
  }

  // 2. 使用 Sentry 包装整个应用生命周期
  _startupStage = '初始化 Sentry';
  try {
    await SentryFlutter.init(
      (options) {
        options.dsn = sentryDsn;

        // 开启默认的个人信息采集（IP/Header），有助于分析用户分布
        options.sendDefaultPii = true;

        // 仅在非出货构建下打印 Sentry 内部日志
        options.debug = !kReleaseMode;

        // --- Sentry Sponsored Business 特权配置 ---
        // 性能追踪采样率
        options.tracesSampleRate = 1.0;

        // sentry_flutter 10.0.0-alpha.5 暂不提供 Dart 侧性能剖析采样配置。

        // Android 上暂时关闭 Replay，规避原生侧生命周期卡顿/ANR 风险。
        if (Platform.isAndroid) {
          options.replay.sessionSampleRate = 0.0;
          options.replay.onErrorSampleRate = 0.0;
        } else {
          // 会话回放设置：平时抽样 10%，遇到错误时 100% 录制
          options.replay.sessionSampleRate = 0.1;
          options.replay.onErrorSampleRate = 1.0;
        }

        // 附加线程信息和堆栈，增强原生层（Rust/C++）错误分析
        options.attachThreads = true;
        options.attachStacktrace = true;

        // 插件常把 `data:` URL（整张 base64 图）当 URL 传给 fetch：
        // 失败后巨型 base64 会污染异常文本、面包屑与附件。展示层清洗，
        // 原始异常与重试判定不受影响。
        options.beforeSend = sanitizeSentryEvent;
      },
      appRunner: () async {
        _startupStage = '初始化应用';
        try {
          final (globalSettingCubit, pluginRegistryCubit) =
              await _initServices();
          final comicFollowCubit = ComicFollowCubit();
          final comicReadPreferenceCubit = ComicReadPreferenceCubit();

          await addArchitectureTagsToSentry();

          _startupStage = '构建界面';
          runApp(
            SentryWidget(
              child: ProviderScope(
                child: MultiBlocProvider(
                  providers: [
                    BlocProvider.value(value: globalSettingCubit),
                    BlocProvider.value(value: pluginRegistryCubit),
                    BlocProvider.value(value: comicFollowCubit),
                    BlocProvider.value(value: comicReadPreferenceCubit),
                  ],
                  child: MyApp(),
                ),
              ),
            ),
          );
        } on DatabaseIncompatibleException {
          await _runDatabaseIncompatibleApp();
        } catch (exception, stackTrace) {
          await _writeBootLog('appRunner 启动失败', exception, stackTrace);
          _showStartupFailure(exception, stackTrace);
          rethrow;
        }
      },
    );
  } catch (e, stack) {
    await _writeBootLog('Sentry 初始化失败', e, stack);
    _showStartupFailure(e, stack);
    rethrow;
  }
}

/// 数据库版本高于当前代码时，用最小应用提示用户升级，而不是直接崩溃。
Future<void> _runDatabaseIncompatibleApp() async {
  try {
    final systemInfo = await SystemLocaleService.getInfo();
    final appLocale = I18nHelper.toAppLocale(systemInfo.locale);
    if (appLocale != null) {
      LocaleSettings.setLocale(appLocale);
    }
  } catch (_) {
    // 语言探测失败时保持默认语言。
  }
  runApp(const DatabaseIncompatibleApp());
}

Future<(GlobalSettingCubit, PluginRegistryCubit)> _initServices({
  bool embeddedInVenire = false,
}) async {
  _startupStage = '准备应用目录与身份';
  await prepareAppIdentity();

  // 初始化rust
  _startupStage = '初始化 Rust';
  await initRustLib();
  // 同步设备 ID 必须在打开数据库（v5→v6 迁移会用它提升版本向量）之前就绪。
  // 写入 Rust 侧缓存后，后台 isolate 也能同步读到同一个值。
  _startupStage = '同步设备 ID';
  await ensureSyncDeviceId();

  // 书架网格列数只存本机 SharedPreferences（不进 SQLite、不参与同步），
  // 启动时读一次，书架与筛选弹窗直接共享 ValueNotifier。
  _startupStage = '初始化书架偏好';
  await LocalPreferenceStore.ensureLoaded();

  // 章节跳转确认同样是本机偏好；默认关闭，启动时读一次即可。
  _startupStage = '初始化阅读偏好';
  await ReaderChapterJumpPreference.ensureLoaded();

  // 初始化 i18n：先设置默认中文，待 GlobalSettingCubit 加载后再根据用户设置或系统语言切换。
  _startupStage = '初始化国际化';
  LocaleSettings.setLocale(AppLocale.enUs);
  I18nHelper.setRustErrorLanguage(AppLocale.enUs);

  // 初始化工作线程
  _startupStage = '初始化工作线程';
  await workerManager.init(isolatesCount: Platform.numberOfProcessors);

  // 关掉rust端，主要是anyhow的堆栈调用信息
  _startupStage = '配置 Rust 运行时';
  enableStacktrace(enabled: false);

  // 判据是「非出货构建」或 --dart-define=rust_log=true：
  // 日常开发跑 `--profile` 时也能保留观测日志。
  enableRustLog(
    enabled: !kReleaseMode || const bool.fromEnvironment('rust_log'),
  );

  _startupStage = '配置调试环境';
  if (!kReleaseMode) {
    setQjsErrorStackEnabled(enabled: true);
    // debug 下展示原样，方便调试；精简开关默认关闭。
    setSimplifyPluginErrorDisplay(enabled: false);
    // 配置http代理，方便开发测试
    await _tryApplyHttpProxyFromEnv();
  } else {
    setQjsErrorStackEnabled(enabled: false);
    // release 下 logAddress 已知后才决定是否精简，见下方日志转发分支。
    setSimplifyPluginErrorDisplay(enabled: false);
  }

  // 初始化前台任务（Android 专用）
  _startupStage = '初始化前台任务';
  if (Platform.isAndroid) {
    FlutterForegroundTask.initCommunicationPort();
  }

  // 重采样触控刷新率
  GestureBinding.instance.resamplingEnabled = true;

  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarDividerColor: Colors.transparent,
      statusBarColor: Colors.transparent,
    ),
  );

  final cache = PaintingBinding.instance.imageCache;

  // 设置图片缓存数量和内存占用大小。
  //
  // 上限是「允许占用」：吃到上限才驱逐，不是泄漏，但它决定了常驻内存一直往
  // 哪里涨。原值 200MB + 50 条、Windows ×3（=600MB / 150 条）：50 条对封面
  // 网格太小（一张解码位图 ~0.5MB，50 条约 25MB 就先撞条数上限，来回重解码），
  // 600MB 对 32GB 的 Windows 无感、对 Mac 太大方 —— 2026-10-10 用户反馈内存
  // 占用高：条数放宽到 200（真正起作用的是它），字节上限 Windows 撤 ×3，
  // macOS 单独收到 100MB（统一内存 8–16GB，列表封面为主，够用）。
  cache.maximumSizeBytes = 200 * 1024 * 1024;
  if (Platform.isMacOS) {
    cache.maximumSizeBytes = 100 * 1024 * 1024;
  }
  cache.maximumSize = 200;

  _startupStage = '定位数据库目录';
  final dbRoot = await getDbPath();
  final freyaSnap = currentFreyaRossiSnapshot;
  final freyaActive = freyaSnap != null && freyaSnap.isActive;
  _startupStage = '打开数据库（含旧数据导入）';
  database = await Database.open(
    path: '$dbRoot/breeze_db.sqlite3',
    legacyObjectBoxDir: '$dbRoot/breeze_db',
    archiveLegacyData: true,
    storageMode: freyaActive ? 'freya_dotdir' : 'private_pending_freya',
    freyaRoot: freyaSnap?.freyaRoot,
  );
  // 设置库（Rust `SettingsDb`）的路径也在启动期定好：用它的是工作台里的文件浏览卡片，
  // 卡片在 initState 里就要路径，不该在那里现走一次 path_provider。
  await prepareSettingsDbPath();
  _startupStage = '读取用户设置';
  final setting = await database.userSettings.get();
  if (setting == null) {
    await database.userSettings.put(UserSetting());
  }

  _startupStage = '加载设置';
  final globalSettingCubit = GlobalSettingStore.instance.cubit;
  await globalSettingCubit.initBox();
  // 操作绑定的出厂表在**这里**播种（不在 cubit 的 fromJson 里）：默认值是引擎生成的
  // 数据（ADR-0015），而引擎要等 `initRustLib()` 才能问 —— 这一行就是那个时机。
  // 播种失败/表为空时运行时会自动回退到改造前的硬编码分区，阅读器不会因此失灵。
  OperationBindingStore.seedIfNeeded(globalSettingCubit);
  // 「切换提示」运行时（N-17）：只登记一个总线监听，弹不弹、弹什么都在事件时
  // 现读设置，所以放启动期零成本；objectbox 已在上面就绪，读设置是安全的。
  SwitchToastService.instance.start();
  PerformanceMonitorService.instance.attachFrameObserver();
  setHttpRequestsBlocked(
    blocked: globalSettingCubit.state.blockRustHttpRequests,
  );

  // 根据用户设置或系统语言初始化应用语言
  _startupStage = '初始化应用语言';
  if (globalSettingCubit.state.localeFollowsSystem) {
    final systemInfo = await SystemLocaleService.getInfo();
    await globalSettingCubit.setSystemLocale(systemInfo.locale);
  } else {
    await globalSettingCubit.setLocale(globalSettingCubit.state.locale);
  }

  _startupStage = '初始化字体';
  await FontProfileController.instance.init();
  await ExpressiveThemeController.instance.init();
  await RossiSettingsUiController.instance.init();
  await AppIconController.instance.init(embeddedInVenire: embeddedInVenire);

  _startupStage = '初始化插件注册';
  final pluginRegistryCubit = PluginRegistryCubit();

  _startupStage = '清理缓存';
  if (globalSettingCubit.state.needCleanCache) {
    await clearCache(await getCachePath());
    globalSettingCubit.updateState(
      (current) => current.copyWith(needCleanCache: false),
    );
  } else if (globalSettingCubit.state.cacheSetting.autoCleanOnStartup) {
    unawaited(
      autoCleanExpiredAndExcessCaches(globalSettingCubit.state.cacheSetting),
    );
  }

  _startupStage = '应用网络设置';
  applyProxySetting(globalSettingCubit.state.proxySetting);
  applyDohSetting(globalSettingCubit.state.dohSetting);
  applyPrivateNetworkPolicy(
    blockPrivateNetwork: globalSettingCubit.state.blockPrivateNetwork,
  );

  // 设置日志转发（包含flutter和qjs的日志）
  _startupStage = '配置日志转发';
  final logAddress = globalSettingCubit.state.logAddress;

  if (logAddress.trim().isNotEmpty) {
    if (!kDebugMode) {
      logger = Logger(
        printer: TersePrettyPrinter(),
        filter: MyAlwaysLogFilter(),
        output: RemoteOutput(logAddress),
      );
    }
    setLogHttpForward(url: logAddress);
    setQjsErrorStackEnabled(enabled: true);
    // release + 配了日志转发：Rust 下发完整堆栈供远端诊断，
    // 本地展示精简为 Error: 一行；debug 下保持原样。
    // 调试页改动 logAddress 后重启生效。
    if (!kDebugMode) {
      setSimplifyPluginErrorDisplay(enabled: true);
    }
  }

  // 关掉缓存定时清理(rust端)
  setHostCacheGcEnabled(enabled: false);

  setTlsVerifyEnabled(enabled: false);

  // 「哪些后缀算媒体」的表判在 Rust 侧（文件管理器列不列一个条目靠它），
  // 所以启动时就要推一次：不推的话，用户自定义的格式在第一屏是隐身的，
  // 要等他进过一次阅读页或设置页才出现。`load()` 顺带把表装进 native。
  await VideoSettingsStore.instance.load();

  _startupStage = '检测墨水屏';
  await applyEinkAutoDetection(GlobalSettingStore.instance);

  _startupStage = '启动完成';
  // Rust 已在本函数开头初始化；快照查询和 Brotli 压缩都在后台 isolate 执行，
  // 再延后到首帧之后，避免启动阶段和 UI 争抢 CPU/磁盘。
  WidgetsBinding.instance.addPostFrameCallback((_) {
    Future<void>.delayed(
      const Duration(seconds: 2),
      saveStartupDatabaseSnapshot,
    ).ignore();
  });

  return (globalSettingCubit, pluginRegistryCubit);
}

Future<void> _tryApplyHttpProxyFromEnv() async {
  if (!kDebugMode) return;

  final rawProxy = await _readProxyFromEnvAsset();
  if (rawProxy == null || rawProxy.isEmpty) return;

  final proxyUrl =
      rawProxy.startsWith('http://') || rawProxy.startsWith('https://')
      ? rawProxy
      : 'http://$rawProxy';

  final reachable = await _probeProxyWithTimeout(proxyUrl);
  if (!reachable) return;

  applyProxySetting(
    ProxySettingState(enabled: true, type: ProxyType.http, address: proxyUrl),
  );
}

Future<String?> _readProxyFromEnvAsset() async {
  try {
    final content = await rootBundle.loadString('.env.proxy');
    for (final rawLine in const LineSplitter().convert(content)) {
      final line = rawLine.trim();
      if (line.isEmpty || line.startsWith('#')) continue;
      if (!line.startsWith('proxy=')) continue;
      final value = line.substring('proxy='.length).trim();
      if (value.isNotEmpty) return value;
    }
  } catch (_) {
    return null;
  }
  return null;
}

Future<bool> _probeProxyWithTimeout(String proxyUrl) async {
  try {
    final response = await WindHttp(
      httpProxy: proxyUrl,
      connectTimeout: const Duration(seconds: 3),
      receiveTimeout: const Duration(seconds: 3),
      followRedirects: false,
    ).fetch('http://www.gstatic.com/generate_204');
    return response.status >= 200 && response.status < 500;
  } on FetchException catch (e) {
    return e.status >= 200 && e.status < 500;
  } catch (_) {
    return false;
  }
}

Future<void> addArchitectureTagsToSentry() async {
  try {
    final is64Bit = sizeOf<Pointer>() == 8;
    final appArchitecture = is64Bit ? '64-bit' : '32-bit';

    String deviceSupportedAbis = 'unknown';

    if (Platform.isAndroid) {
      final androidInfo = await DeviceInfoPlugin().androidInfo;
      deviceSupportedAbis = androidInfo.supportedAbis.join(', ');
    } else if (Platform.isIOS) {
      final iosInfo = await DeviceInfoPlugin().iosInfo;
      deviceSupportedAbis = 'arm64 (${iosInfo.utsname.machine})';
    } else if (isOhos) {
      final info = await getOhosDeviceInfo();
      deviceSupportedAbis = info?.abis.join(', ') ?? 'unknown';
    } else if (Platform.isWindows) {
      deviceSupportedAbis =
          Platform.environment['PROCESSOR_ARCHITECTURE'] ?? 'unknown';
    } else if (Platform.isLinux) {
      try {
        final result = Process.runSync('uname', ['-m']);
        deviceSupportedAbis = result.stdout.toString().trim();
      } catch (_) {
        deviceSupportedAbis = 'unknown';
      }
    } else if (Platform.isMacOS) {
      final macInfo = await DeviceInfoPlugin().macOsInfo;
      deviceSupportedAbis = macInfo.arch;
    }

    Sentry.configureScope((scope) {
      scope.setTag('app_runtime_arch', appArchitecture);
      scope.setTag('device_supported_abis', deviceSupportedAbis);

      scope.addBreadcrumb(
        Breadcrumb(
          message:
              'Architecture Info - App: $appArchitecture, Device: $deviceSupportedAbis',
          category: 'system.architecture',
        ),
      );
    });
  } catch (e, stack) {
    await Sentry.captureException(e, stackTrace: stack);
  }
}

/// 桌面关闭确认框的两个出口；取消用 null 表示。
enum _CloseConfirmAction { hide, close }

Widget? _cachedEmbeddedRossiWidget;
Future<Widget>? _embeddedRossiBootFuture;
GlobalSettingCubit? _sharedGlobalSettingCubit;
PluginRegistryCubit? _sharedPluginRegistryCubit;
ComicFollowCubit? _sharedComicFollowCubit;
ComicReadPreferenceCubit? _sharedComicReadPreferenceCubit;

/// 供 Venire `module_rossi` 惰性拉起完整 Rossi（Rust 引擎 + SQLite + BLoC + 泳道 + 阅读器）。
/// 幂等：重复调用复用已初始化实例，不重复打开数据库或初始化 Rust。
Future<Widget> bootstrapEmbeddedRossiWidget() {
  if (_cachedEmbeddedRossiWidget != null) {
    return Future<Widget>.value(_cachedEmbeddedRossiWidget!);
  }
  return _embeddedRossiBootFuture ??= () async {
    try {
      unawaited(OpenIntents.instance.attachMacChannel());
      final (globalSettingCubit, pluginRegistryCubit) = await _initServices(
        embeddedInVenire: true,
      );
      final comicFollowCubit = ComicFollowCubit();
      final comicReadPreferenceCubit = ComicReadPreferenceCubit();
      _sharedGlobalSettingCubit = globalSettingCubit;
      _sharedPluginRegistryCubit = pluginRegistryCubit;
      _sharedComicFollowCubit = comicFollowCubit;
      _sharedComicReadPreferenceCubit = comicReadPreferenceCubit;
      final widget = ProviderScope(
        child: MultiBlocProvider(
          providers: [
            BlocProvider.value(value: globalSettingCubit),
            BlocProvider.value(value: pluginRegistryCubit),
            BlocProvider.value(value: comicFollowCubit),
            BlocProvider.value(value: comicReadPreferenceCubit),
          ],
          child: const MyApp(embeddedInVenire: true),
        ),
      );
      _cachedEmbeddedRossiWidget = widget;
      return widget;
    } catch (error, stack) {
      // 失败时不缓存坏 Future，并带上精确启动阶段，方便宿主壳“重试加载”。
      _embeddedRossiBootFuture = null;
      logger.e(
        'Embedded Rossi init failed at $_startupStage',
        error: error,
        stackTrace: stack,
      );
      Error.throwWithStackTrace(StateError('[$_startupStage] $error'), stack);
    }
  }();
}

/// After Rossi bootstrap, let the Venire module own the Ptilo reader profile.
Future<EmbeddedReaderSettingsCubit> openEmbeddedPtiloReaderSettings() =>
    EmbeddedReaderSettingsCubit.openForPtilo(_sharedGlobalSettingCubit!);

/// 缓存外部调用方（如 Ptilo 或宿主外壳）传入的阅读器配色，后续打开阅读器自动复用，
/// 无需每次打开都重新传入整套 `ColorScheme` 或重复构造 `ThemeData`。
void cacheEmbeddedRossiReaderPalette({
  flutter.ColorScheme? colorScheme,
  flutter.ColorScheme? lightScheme,
  flutter.ColorScheme? darkScheme,
  flutter.ThemeMode? themeMode,
}) {
  EmbeddedReaderThemeCache.instance.cachePalette(
    colorScheme: colorScheme,
    lightScheme: lightScheme,
    darkScheme: darkScheme,
    themeMode: themeMode,
  );
}

/// 供 `module_rossi` 直接向 Ptilo 等模块提供可原地内嵌的 Rossi 阅读器组件（无需切换工作区）。
///
/// 配色解析走 [EmbeddedReaderThemeCache]：首次传入（或从 `VenireColorScope` 捕获）后
/// 自动缓存已编译的 `ThemeData`，后续不传 [colorScheme] 也能直接复用并跳过重复主题构造。
/// 同时补齐与 `MyApp` 对齐的 `MaterialUiCompatibilityBridge`、`MotionLevelScope`、
/// `ThemeShapeScope` 与弹出锚点记录；当 [isolateNavigator] 为 true 时，阅读器及其弹层
/// 全部隔离在局部 `Navigator` 内，避免 `CommonPopupRoute` 逃逸到 `VenireApp` 根路由栈。
Widget? buildEmbeddedRossiReaderWidget(
  Widget readerChild, {
  flutter.ColorScheme? colorScheme,
  bool isolateNavigator = false,
  String? navigatorIdentityKey,
  GlobalSettingCubit? readerSettings,
}) {
  final globalSetting = readerSettings ?? _sharedGlobalSettingCubit;
  final pluginRegistry = _sharedPluginRegistryCubit;
  final comicFollow = _sharedComicFollowCubit;
  final comicReadPref = _sharedComicReadPreferenceCubit;
  if (globalSetting == null ||
      pluginRegistry == null ||
      comicFollow == null ||
      comicReadPref == null) {
    return null;
  }
  final content = isolateNavigator
      ? EmbeddedRossiReaderNavigator(
          key: navigatorIdentityKey == null
              ? null
              : ValueKey<String>('embedded-reader-nav:$navigatorIdentityKey'),
          child: readerChild,
        )
      : readerChild;
  return EmbeddedRossiRiverpodScope(
    child: MultiBlocProvider(
      providers: [
        BlocProvider.value(value: globalSetting),
        BlocProvider.value(value: pluginRegistry),
        BlocProvider.value(value: comicFollow),
        BlocProvider.value(value: comicReadPref),
      ],
      child: EmbeddedRossiTranslationScope(
        child: Builder(
          builder: (context) {
            final settingState = context.watch<GlobalSettingCubit>().state;
            final themeData = EmbeddedReaderThemeCache.instance
                .resolveThemeData(
                  context,
                  incomingColorScheme: colorScheme,
                  eInkEnabled: settingState.eInkSetting.enabled,
                );
            final scopedChild = Localizations.override(
              context: context,
              locale: TranslationProvider.of(context).flutterLocale,
              delegates: GlobalMaterialLocalizations.delegates,
              child: Listener(
                behavior: HitTestBehavior.translucent,
                onPointerDown: (event) =>
                    PopupPointerOrigin.record(event.position),
                child: VenireMotionScope(
                  tier:
                      VenireMotionScope.maybeOf(context) ??
                      toVenireMotionTier(
                        settingState.eInkSetting.shouldRemoveRouteTransition
                            ? MotionLevel.off
                            : settingState.motionLevel,
                      ),
                  child: MotionLevelScope(
                    level: settingState.eInkSetting.shouldRemoveRouteTransition
                        ? MotionLevel.off
                        : settingState.motionLevel,
                    child: ThemeShapeScope(
                      radius: kDefaultPanelRadius,
                      style: settingState.expressiveShapeStyle,
                      child: content,
                    ),
                  ),
                ),
              ),
            );
            // 结构必须稳定：themeData 首帧可能为 null、随后才命中缓存。若此处在
            // 「裸 scopedChild」与「Theme 包裹」之间切换，整棵子树（含局部 Navigator
            // 与多个 Inherited scope）会被拆掉重建，macOS 上触发
            // `_dependents.isEmpty` 断言。null 时沿用外层主题，保持同一层级。
            return Theme(
              data: themeData ?? Theme.of(context),
              // 与 MyApp 对齐：确保嵌入式阅读器及局部弹层中的 legacy Material 控件
              // 与 material_ui 主题保持同一明暗色板与本地化上下文。
              // ignore: deprecated_member_use
              child: MaterialUiCompatibilityBridge(
                child: CalmColorsThemeBridge(child: scopedChild),
              ),
            );
          },
        ),
      ),
    ),
  );
}

/// 供 `module_rossi` 在外部设置页（如 Ptilo「阅读器与操作」）原地嵌入轻量 Rossi 设置卡。
///
/// 与 [buildEmbeddedRossiReaderWidget] 不同，这里不重建整套 `MultiBlocProvider`、
/// `Theme`、`MaterialUiCompatibilityBridge`、`Localizations.override`、`MotionLevelScope`
/// 与 `ThemeShapeScope`，避免在 Rossi 宿主内嵌 Ptilo 时发生重型壳层双重嵌套导致卡死；
/// 仅注入必需的 [GlobalSettingCubit] 与不占 GlobalKey 的 [EmbeddedRossiTranslationScope]。
/// 卡片内点击「完整阅读器设置」或「操作绑定」时，由目标弹窗/页面按需挂载完整阅读器包装。
Widget? buildEmbeddedRossiSettingsCardWidget(
  Widget settingsChild, {
  GlobalSettingCubit? readerSettings,
}) {
  final globalSetting = readerSettings ?? _sharedGlobalSettingCubit;
  if (globalSetting == null) {
    return null;
  }
  return BlocProvider<GlobalSettingCubit>.value(
    value: globalSetting,
    child: EmbeddedRossiTranslationScope(child: settingsChild),
  );
}
