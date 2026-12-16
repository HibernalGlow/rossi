import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' show AppExitResponse;

import 'package:auto_route/auto_route.dart';
import 'package:desktop_webview_linux/desktop_webview_linux.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:dynamic_color/dynamic_color.dart';
import 'package:event_bus/event_bus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:logger/logger.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sentry_flutter/sentry_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:window_manager/window_manager.dart';
import 'package:worker_manager/worker_manager.dart';
import 'package:zephyr/config/global/global.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/config/router/router.dart';
import 'package:zephyr/provider/global_setting_provider.dart';
import 'package:zephyr/provider/local_preference_provider.dart';
import 'package:zephyr/i18n/i18n_helper.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/i18n/system_locale_service.dart';
import 'package:zephyr/network/http/wind_http.dart';
import 'package:zephyr/network/server/breeze_server_client.dart';
import 'package:zephyr/network/server/server_bootstrap.dart';
import 'package:zephyr/util/network/doh_setting.dart';
import 'package:zephyr/util/network/network_policy.dart';
import 'package:zephyr/util/system/process_arch.dart';
import 'package:zephyr/util/system/process_exit.dart';
import 'package:zephyr/util/network/proxy_setting.dart';
import 'package:zephyr/network/sync/sync_device_id.dart';
import 'package:zephyr/database/database.dart';
import 'package:zephyr/database/database_errors.dart';
import 'package:zephyr/object_box/model.dart';
import 'package:zephyr/platform/desktop/desktop_window.dart';
import 'package:zephyr/platform/desktop/system_tray.dart';
import 'package:zephyr/platform/desktop/window_logic.dart';
import 'package:zephyr/platform/eink/eink_device.dart';
import 'package:zephyr/service/reader/reader_desktop_fullscreen_service.dart';
import 'package:zephyr/service/startup_database_snapshot_service.dart';
import 'package:zephyr/src/rust/api/qjs.dart';
import 'package:zephyr/src/rust/api/simple.dart';
import 'package:zephyr/src/rust/api/system.dart' as rust_system;
import 'package:zephyr/ui/ui.dart';
import 'package:zephyr/util/device/responsive.dart';
import 'package:zephyr/util/error/error_filter.dart';
import 'package:zephyr/util/error/uncaught_error_log.dart';
import 'package:zephyr/util/ohos/platform.dart';
import 'package:zephyr/util/ohos/file_bridge.dart';
import 'package:zephyr/util/ohos/platform_plugins.dart';
import 'package:zephyr/util/font/font_profile.dart';
import 'package:zephyr/util/storage/get_path.dart';
import 'package:zephyr/util/storage/manage_cache.dart';
import 'package:zephyr/util/rust/rust_loader.dart';
import 'package:zephyr/widgets/comic_cover_transition.dart'
    show ComicCoverFlightObserver;
import 'package:zephyr/widgets/database_incompatible_app.dart';
import 'package:zephyr/widgets/server_setup_app.dart';
import 'package:zephyr/widgets/startup_failure_app.dart';
import 'package:zephyr/widgets/desktop/custom_title_bar.dart';
import 'package:zephyr/widgets/desktop/intent.dart';
import 'package:zephyr/main.dart';
import 'package:zephyr/util/platform/platform_compat.dart';

export 'package:zephyr/network/http/wind_http.dart'
    show WindHttp, FetchResponse, FetchException, fetch, fetchDirect;

Database? _database;
Database get database => _database!;
set database(Database value) => _database = value;

/// 数据库是否已打开；启动早期与纯内存单测里为 false。
bool get isDatabaseOpen => _database != null;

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
  // 1. 基础初始化
  WidgetsFlutterBinding.ensureInitialized();
  // 兜底处理器要在平台插件/业务初始化之前就位：任何启动失败都能显示页面，
  // rethrow 的异常也会被视为已处理，不让系统直接结束进程。
  _installFallbackErrorHandlers();

  // Web（dart2js / dart2wasm）瘦客户端：浏览器没有本地 SQLite、QuickJS 与窗口/托盘，
  // 数据与插件执行都在 breeze-server 上，因此走专门的启动流程，不进入下面的
  // Sentry 包装 + 原生初始化分支。
  if (kIsWeb) {
    await _runWebClient();
    return;
  }

  await _runNativeClient(args);
}

/// 原生启动入口：纯本地模式与完整 C/S 模式共用，只是数据层与插件桥不同。
///
/// 完整 C/S 模式（[AppClientMode.server]）在网络不通时先展示 [ServerSetupApp]，
/// 用户既可以改地址重连，也可以一键切回纯本地模式，绝不会被锁在应用外面。
Future<void> _runNativeClient(List<String> args) async {
  _startupStage = '初始化平台插件';
  try {
    installOhosPlatformPlugins();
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
  if (!kIsWeb && BreezePlatform.isLinux && runWebViewTitleBarWidget(args)) {
    return;
  }

  // 运行模式在打开数据库之前就要定下来：C/S 模式下数据层是远端库。
  // 连不上服务端时停在设置页，不进入后面的重型初始化。
  if (!await _prepareNativeClientMode(args)) return;

  const sentryDsn = String.fromEnvironment('sentry_dsn', defaultValue: '');

  // OHOS 上 Sentry 的 native 侧不可用，直接跳过初始化（Dart 事件也没有传输通道）。
  if (sentryDsn.isEmpty || isOhos) {
    _startupStage = '初始化应用';
    try {
      // 2. 执行业务初始化
      await _initServices();

      _startupStage = '构建界面';
      runApp(const ProviderScope(child: MyApp()));
    } on DatabaseIncompatibleException {
      await _runDatabaseIncompatibleApp();
    } catch (e, stack) {
      // 显示失败页后 rethrow：全局错误处理器负责落盘/上报。
      logger.e(
        "App Setup Failed at $_startupStage",
        error: e,
        stackTrace: stack,
      );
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

        // 仅在调试模式下打印 Sentry 内部日志
        options.debug = kDebugMode;

        // --- Sentry Sponsored Business 特权配置 ---
        // 性能追踪采样率
        options.tracesSampleRate = 1.0;

        // sentry_flutter 10.0.0-alpha.5 暂不提供 Dart 侧性能剖析采样配置。

        // Android 上暂时关闭 Replay，规避原生侧生命周期卡顿/ANR 风险。
        if (BreezePlatform.isAndroid) {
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
          await _initServices();

          await addArchitectureTagsToSentry();

          _startupStage = '构建界面';
          runApp(SentryWidget(child: ProviderScope(child: MyApp())));
        } on DatabaseIncompatibleException {
          await _runDatabaseIncompatibleApp();
        } catch (exception, stackTrace) {
          _showStartupFailure(exception, stackTrace);
          rethrow;
        }
      },
    );
  } catch (e, stack) {
    _showStartupFailure(e, stack);
    rethrow;
  }
}

/// 解析原生启动模式，并在完整 C/S 模式下先确认服务端可用。
///
/// 注：因精力问题，Web 瘦客户端与服务端（`breeze-server`）C/S 模式目前暂停推进，
/// 现有代码暂作保留。
///
/// 返回 false 表示已经展示了 [ServerSetupApp]（地址无效或服务端离线），
/// 调用方应直接结束本次启动；页内既可以改地址重连，也可以切回纯本地模式。
Future<bool> _prepareNativeClientMode(List<String> args) async {
  _startupStage = '读取运行模式';
  final boot = await resolveAppClientBoot();
  if (!boot.isServer) {
    logger.i('运行模式：纯本地');
    return true;
  }

  _startupStage = '连接 breeze-server';
  try {
    // 探活前先把 Rust 拉起来并沿用应用默认的 TLS 策略（关闭证书校验），
    // 否则 https + 自签证书的服务端会在这一步直接失败。
    // 代理 / DoH 来自本地 SQLite，C/S 模式下启动阶段还没打开，因此首次连接
    // 走直连；连上之后下载 / 插件等出站请求仍按设置里的代理生效。
    await initRustLib();
    setTlsVerifyEnabled(enabled: false);

    final resolution = await resolveServerEndpoint(overrideUrl: boot.serverUrl);
    logger.i(
      '运行模式：完整 C/S，已连接 ${resolution.baseUrl} '
      '(v${resolution.health.version})',
    );
    return true;
  } on RemoteServerUnavailable catch (error) {
    _startupStage = '等待服务器设置';
    runApp(
      ServerSetupApp(
        initialUrl: error.baseUrl.isEmpty ? boot.serverUrl : error.baseUrl,
        initialError: error.message,
        // 探活发生在 `initRustLib()` 之前（代理 / TLS 设置也还没从 SQLite 读出来），
        // 所以这里用标准 `http.Client()`，不套 WindHttp 适配器。
        clientFactory: (baseUrl) => BreezeServerClient(
          baseUrl: baseUrl,
          requestTimeout: const Duration(seconds: 8),
        ),
        onConnected: () => _runNativeClient(args),
        onSwitchToLocal: () async {
          await AppClientModeStore.switchMode(AppClientMode.local);
          await _runNativeClient(args);
        },
      ),
    );
    return false;
  }
}

/// Web 瘦客户端启动入口。
///
/// 注：因精力问题，Web 瘦客户端与服务端（`breeze-server`）C/S 模式目前暂停推进，
/// 现有代码暂作保留。
///
/// 浏览器里 `initRustLib()` 是空实现（`rust_loader_web.dart`），这里调用只是
/// 让启动顺序与原生保持一致；真正的初始化只有 SharedPreferences 与语言，
/// 之后由 [_startWebClient] 负责连 `breeze-server`。
Future<void> _runWebClient() async {
  _startupStage = '初始化 Rust';
  await initRustLib();

  // 引导页要渲染 `t.*` 文案，语言必须在展示任何界面之前定下来。
  _startupStage = '初始化国际化';
  LocaleSettings.setLocale(AppLocale.enUs);

  // Web 端唯一的本地存储是 SharedPreferences：服务器地址、本机偏好、设备 ID
  // 都在这里，先实例化一次，避免各调用点重复初始化。
  _startupStage = '初始化本地偏好';
  await SharedPreferences.getInstance();

  // Web 恒为服务端模式，这里读一次让缓存（含服务器地址）立即就绪。
  _startupStage = '读取运行模式';
  final boot = await resolveAppClientBoot();
  logger.i('运行模式：${boot.mode.name}（Web） serveUrl=${boot.serverUrl}');

  await _startWebClient();
}

/// 连接 `breeze-server` 并进入正常应用。
///
/// 地址缺失或连不上时展示 [ServerSetupApp]，用户填好并探活成功后重新执行本函数。
Future<void> _startWebClient() async {
  _startupStage = '连接 breeze-server';
  try {
    await _initWebServices();

    _startupStage = '构建界面';
    runApp(const ProviderScope(child: MyApp()));
  } on RemoteServerUnavailable catch (error) {
    _startupStage = '等待服务器设置';
    runApp(
      ServerSetupApp(
        initialUrl: error.baseUrl,
        initialError: error.message,
        onConnected: _startWebClient,
      ),
    );
  } catch (e, stack) {
    logger.e('Web 启动失败 at $_startupStage', error: e, stackTrace: stack);
    _showStartupFailure(e, stack);
  }
}

/// Web 可用的初始化子集。
///
/// 与 [_initServices] 的差异都是「浏览器没有对应能力」的部分：不初始化 FRB
/// 动态库、不开 worker isolate、不读本地字体文件、不清理本地缓存、不应用
/// Rust 侧的代理 / DoH / 日志转发设置。数据读写经 `RemoteDatabase` 走 HTTP，
/// 实时变更来自 `RemoteDatabase.connect` 启动的 `/api/v1/ws` 订阅。
Future<void> _initWebServices() async {
  // 本机偏好（书架列数、条漫滑动限速、RealSR、窗口、字体、同步块元数据）
  // 统一存一个 JSON 键，首次启动时把历史散落键一次性迁移进来。
  _startupStage = '初始化本机偏好';
  await LocalPreferenceStore.ensureLoaded();

  _startupStage = '打开远端数据库';
  // path / legacyObjectBoxDir 在 Web 实现里被忽略（见 database_opener_web.dart）。
  database = await Database.open(path: '', legacyObjectBoxDir: '');

  _startupStage = '加载设置';
  // getOrCreate 会从服务端拉取用户设置（含插件配置与阅读偏好）。
  final globalSettingStore = await GlobalSettingStore.ensureLoaded();

  _startupStage = '初始化应用语言';
  if (globalSettingStore.state.localeFollowsSystem) {
    final systemInfo = await SystemLocaleService.getInfo();
    await globalSettingStore.setSystemLocale(systemInfo.locale);
  } else {
    await globalSettingStore.setLocale(globalSettingStore.state.locale);
  }

  _startupStage = '启动完成';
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

Future<void> _initServices() async {
  // 初始化rust
  _startupStage = '初始化 Rust';
  await initRustLib();
  // 同步设备 ID 必须在打开数据库（v5→v6 迁移会用它提升版本向量）之前就绪。
  // 写入 Rust 侧缓存后，后台 isolate 也能同步读到同一个值。
  _startupStage = '同步设备 ID';
  await ensureSyncDeviceId();

  // 本机偏好（书架列数、条漫滑动限速、RealSR、窗口、字体、同步块元数据）
  // 统一存一个 JSON 键，首次启动时把历史散落键一次性迁移进来。
  // 必须在 FontProfileController.init() 之前完成，它要从这里读自定义字体。
  _startupStage = '初始化本机偏好';
  await LocalPreferenceStore.ensureLoaded();

  // 初始化 i18n：先设置默认英文，待 GlobalSettingStore 加载后再根据用户设置或系统语言切换。
  _startupStage = '初始化国际化';
  LocaleSettings.setLocale(AppLocale.enUs);
  I18nHelper.setRustErrorLanguage(AppLocale.enUs);

  // 初始化工作线程
  _startupStage = '初始化工作线程';
  await workerManager.init(isolatesCount: BreezePlatform.numberOfProcessors);

  // 关掉rust端，主要是anyhow的堆栈调用信息
  _startupStage = '配置 Rust 运行时';
  enableStacktrace(enabled: false);

  // release 下可用 --dart-define=rust_log=true 打开 Rust 日志；
  // 级别仍可被 RUST_LOG 覆盖（默认 debug，DNS/HTTP 噪音已静音）。
  enableRustLog(enabled: kDebugMode || const bool.fromEnvironment('rust_log'));

  _startupStage = '配置调试环境';
  if (kDebugMode) {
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
  if (BreezePlatform.isAndroid) {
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

  final isWin = BreezePlatform.isWindows;
  final cache = PaintingBinding.instance.imageCache;

  // 设置图片缓存数量和内存占用大小（桌面端设置的稍微大点）
  cache.maximumSizeBytes = 200 * 1024 * 1024 * (isWin ? 3 : 1);
  cache.maximumSize = 50 * (isWin ? 3 : 1);

  // 如果是手机的话就固定为只能使用横屏模式
  if (!isTabletWithOutContext()) {
    await SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);
  }

  _startupStage = '定位数据库目录';
  final dbRoot = await getDbPath();
  _startupStage = '打开数据库（含旧数据导入）';
  database = await Database.open(
    path: '$dbRoot/breeze_db.sqlite3',
    legacyObjectBoxDir: '$dbRoot/breeze_db',
    archiveLegacyData: true,
  );
  _startupStage = '读取用户设置';
  final settingFuture = database.userSettings.get();
  final setting = await settingFuture;
  if (setting == null) {
    await database.userSettings.put(UserSetting());
  }

  _startupStage = '加载设置';
  final globalSettingStore = await GlobalSettingStore.ensureLoaded();
  setHttpRequestsBlocked(
    blocked: globalSettingStore.state.blockRustHttpRequests,
  );

  // 根据用户设置或系统语言初始化应用语言
  _startupStage = '初始化应用语言';
  if (globalSettingStore.state.localeFollowsSystem) {
    final systemInfo = await SystemLocaleService.getInfo();
    await globalSettingStore.setSystemLocale(systemInfo.locale);
  } else {
    await globalSettingStore.setLocale(globalSettingStore.state.locale);
  }

  _startupStage = '初始化字体';
  await FontProfileController.instance.init();

  _startupStage = '清理缓存';
  if (globalSettingStore.state.needCleanCache) {
    await clearCache(await getCachePath());
  }

  _startupStage = '应用网络设置';
  applyProxySetting(globalSettingStore.state.proxySetting);
  applyDohSetting(globalSettingStore.state.dohSetting);
  applyPrivateNetworkPolicy(
    blockPrivateNetwork: globalSettingStore.state.blockPrivateNetwork,
  );

  // 设置日志转发（包含flutter和qjs的日志）
  _startupStage = '配置日志转发';
  final logAddress = globalSettingStore.state.logAddress;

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

  _startupStage = '检测墨水屏';
  await applyEinkAutoDetection(globalSettingStore);

  _startupStage = '启动完成';
  // Rust 已在本函数开头初始化；快照查询和 Brotli 压缩都在后台 isolate 执行，
  // 再延后到首帧之后，避免启动阶段和 UI 争抢 CPU/磁盘。
  WidgetsBinding.instance.addPostFrameCallback((_) {
    // C/S 模式的「本地库」其实是远端库，生成快照没有意义且会把整库拉回来。
    if (AppClientModeStore.isServerMode) return;
    Future<void>.delayed(
      const Duration(seconds: 2),
      saveStartupDatabaseSnapshot,
    ).ignore();
  });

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

Widget _buildDynamicColor({
  required Widget Function(ColorScheme? light, ColorScheme? dark) builder,
}) {
  if (isOhos) {
    // OHOS 没有 dynamic_color 平台实现，直接跳过插件调用。
    return builder(null, null);
  }
  return DynamicColorBuilder(builder: builder);
}

Future<void> addArchitectureTagsToSentry() async {
  try {
    final is64Bit = is64BitProcess;
    final appArchitecture = is64Bit ? '64-bit' : '32-bit';

    String deviceSupportedAbis = 'unknown';

    if (BreezePlatform.isAndroid) {
      final androidInfo = await DeviceInfoPlugin().androidInfo;
      deviceSupportedAbis = androidInfo.supportedAbis.join(', ');
    } else if (BreezePlatform.isIOS) {
      final iosInfo = await DeviceInfoPlugin().iosInfo;
      deviceSupportedAbis = 'arm64 (${iosInfo.utsname.machine})';
    } else if (isOhos) {
      final info = await getOhosDeviceInfo();
      deviceSupportedAbis = info?.abis.join(', ') ?? 'unknown';
    } else if (BreezePlatform.isWindows) {
      deviceSupportedAbis =
          BreezePlatform.environment['PROCESSOR_ARCHITECTURE'] ?? 'unknown';
    } else if (BreezePlatform.isLinux) {
      try {
        final result = Process.runSync('uname', ['-m']);
        deviceSupportedAbis = result.stdout.toString().trim();
      } catch (_) {
        deviceSupportedAbis = 'unknown';
      }
    } else if (BreezePlatform.isMacOS) {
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

class MyApp extends ConsumerStatefulWidget {
  const MyApp({super.key});

  @override
  ConsumerState<MyApp> createState() => _MyAppState();
}

class _MyAppState extends ConsumerState<MyApp> with WidgetsBindingObserver {
  /// 主窗口事件监听句柄，dispose 时注销。
  ListenerId? _windowListenerId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (BreezePlatform.isWindows ||
        BreezePlatform.isMacOS ||
        BreezePlatform.isLinux) {
      _attachWindowEvents();
      WindowLogic.initWindow();
    }
    initSystemTray(
      onShowWindow: showMainWindow,
      onExitApp: _performGracefulExit,
    );

    if (BreezePlatform.isLinux) {
      _linuxWindowChannel.setMethodCallHandler((call) async {
        if (call.method == 'windowCloseRequested') {
          _handleCloseRequest();
        }
      });
    }

    // 启动命名管道监听，用于接收外部退出信号（仅 Windows）
    if (BreezePlatform.isWindows) {
      rust_system.startShutdownListener().listen((shouldExit) {
        if (shouldExit) {
          _performGracefulExit();
        }
      });
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (BreezePlatform.isWindows ||
        BreezePlatform.isMacOS ||
        BreezePlatform.isLinux) {
      final listenerId = _windowListenerId;
      if (listenerId != null) {
        mainWindow?.removeListener(listenerId);
        _windowListenerId = null;
      }
      disposeSystemTray();
    }
    super.dispose();
  }

  /// 注册主窗口事件监听（窗口尚未创建时下一帧重试一次）。
  void _attachWindowEvents() {
    if (_windowListenerId != null) return;
    final window = mainWindow;
    if (window == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _windowListenerId != null) return;
        final retryWindow = mainWindow;
        if (retryWindow == null) {
          logger.w('主窗口事件监听注册失败：窗口尚未就绪');
          return;
        }
        _windowListenerId = retryWindow.addListener(_handleWindowEvent);
      });
      return;
    }
    _windowListenerId = window.addListener(_handleWindowEvent);
  }

  void _handleWindowEvent(WindowEvent event) {
    switch (event) {
      case WindowResizedEvent():
      case WindowMovedEvent():
        WindowLogic.saveWindowState();
      // 最大化/还原（含从最小化恢复）都会影响保存的尺寸，立即落盘。
      case WindowMaximizedEvent():
      case WindowRestoredEvent():
        WindowLogic.saveWindowStateImmediately();
      case WindowFocusedEvent():
        if (mounted) setState(() {});
      // 关闭请求一律先拦下，由 _handleCloseRequest 决定隐藏还是退出。
      case WindowCloseRequestedEvent(:final request):
        request.cancel();
        _handleCloseRequest();
      // ignore: unreachable_switch_case
      case _:
        break;
    }
  }

  /// 应用级退出请求不一定经过窗口关闭回调，退出前补存一次窗口状态。
  @override
  Future<AppExitResponse> didRequestAppExit() async {
    if (BreezePlatform.isWindows ||
        BreezePlatform.isMacOS ||
        BreezePlatform.isLinux) {
      await WindowLogic.saveWindowStateImmediately();
    }
    return AppExitResponse.exit;
  }

  /// 立即隐藏窗口再退出，让用户感知不到 Dart VM 清理的延迟
  Future<void> _forceExit() async {
    await WindowLogic.saveWindowStateImmediately();
    // 先隐藏窗口（同步 FFI 调用，零延迟），再强杀进程，
    // 让用户感知不到 Dart VM 回收的延迟。
    mainWindow?.hide();
    await database.close();
    nuclearKillProcess();
  }

  bool _handlingCloseRequest = false;

  static const MethodChannel _linuxWindowChannel = MethodChannel(
    'breeze/linux/window',
  );

  Future<void> _handleCloseRequest() async {
    if (_handlingCloseRequest) return;
    _handlingCloseRequest = true;
    try {
      final closeBehavior = await WindowLogic.loadCloseBehavior();
      switch (closeBehavior) {
        case DesktopCloseBehavior.hide:
          await _hideWindow();
          return;
        case DesktopCloseBehavior.close:
          await _forceExit();
          return;
        case DesktopCloseBehavior.ask:
          break;
      }

      if (BreezePlatform.isLinux) {
        mainWindow?.show();
      }
      final dialogContext = appRouter.navigatorKey.currentContext;
      if (dialogContext == null || !dialogContext.mounted) {
        await _forceExit();
        return;
      }
      var rememberChoice = false;
      final choice = await showCalmDialog<_CloseConfirmAction>(
        dialogContext,
        title: '提示',
        subtitle: '隐藏到托盘或关闭程序',
        icon: Icons.power_settings_new_rounded,
        tone: CalmTone.warning,
        bodyBuilder: (ctx) => StatefulBuilder(
          builder: (ctx, setDialogState) => CalmCheckboxTile(
            label: '记住我的选择',
            value: rememberChoice,
            onChanged: (value) => setDialogState(() => rememberChoice = value),
          ),
        ),
        actionsBuilder: (ctx) => [
          CalmButton(
            label: '取消',
            variant: CalmButtonVariant.ghost,
            onPressed: () => Navigator.of(ctx).pop(),
          ),
          CalmButton(
            label: '隐藏',
            variant: CalmButtonVariant.tonal,
            onPressed: () => Navigator.of(ctx).pop(_CloseConfirmAction.hide),
          ),
          CalmButton(
            label: '关闭',
            variant: CalmButtonVariant.danger,
            onPressed: () => Navigator.of(ctx).pop(_CloseConfirmAction.close),
          ),
        ],
      );
      switch (choice) {
        case _CloseConfirmAction.hide:
          if (rememberChoice) {
            await WindowLogic.saveCloseBehavior(DesktopCloseBehavior.hide);
          }
          await _hideWindow();
        case _CloseConfirmAction.close:
          if (rememberChoice) {
            await WindowLogic.saveCloseBehavior(DesktopCloseBehavior.close);
          }
          await _forceExit();
        case null:
          break;
      }
    } finally {
      _handlingCloseRequest = false;
    }
  }

  /// 隐藏窗口到任务栏托盘，不退出程序
  Future<void> _hideWindow() async {
    await WindowLogic.saveWindowStateImmediately();
    mainWindow?.hide();
  }

  Future<void> _performGracefulExit() async {
    await _forceExit();
  }

  @override
  Widget build(BuildContext context) {
    return TranslationProvider(
      child: AnimatedBuilder(
        animation: FontProfileController.instance,
        builder: (context, _) {
          final globalSettingState = ref.watch(globalSettingNotifierProvider);

          return _buildDynamicColor(
            builder: (ColorScheme? lightDynamic, ColorScheme? darkDynamic) {
              // 动态取色可用时直接用系统主色，否则回退到用户自定义主题色。
              final lightSeed =
                  (globalSettingState.dynamicColor &&
                      !isOhos &&
                      lightDynamic != null)
                  ? lightDynamic.primary
                  : globalSettingState.seedColor;
              final darkSeed =
                  (globalSettingState.dynamicColor &&
                      !isOhos &&
                      darkDynamic != null)
                  ? darkDynamic.primary
                  : globalSettingState.seedColor;

              // CalmTheme 自己按平台注入中文字体（含 Linux Noto Sans CJK SC），
              // 这里只负责挂载用户在 FontProfileController 选的自定义字体。
              TextTheme withConfiguredFonts(TextTheme base) =>
                  FontProfileController.instance.applyToTextTheme(base);

              return MaterialApp.router(
                routerConfig: appRouter.config(
                  // 深层跳转 / 跨层退栈时吊销封面返程飞行，避免飞回已失效的位置。
                  navigatorObservers: () => [
                    AutoRouteObserver(),
                    ComicCoverFlightObserver(),
                  ],
                ),
                scrollBehavior: AppScrollBehavior(
                  showScrollbar: globalSettingState.effectiveShowScrollbar,
                  alwaysVisible: globalSettingState.alwaysShowScrollbar,
                ),
                builder: (context, child) {
                  Widget content = Actions(
                    actions: <Type, Action<Intent>>{
                      EscapeIntent: CallbackAction<EscapeIntent>(
                        onInvoke: (intent) {
                          // 先让当前焦点失焦，避免 pop 时 InputDecorator 才第一次变 dirty；
                          // 再把 pop 推迟到下一帧，让失焦引发的重建在当前帧完成。
                          FocusManager.instance.primaryFocus?.unfocus();
                          WidgetsBinding.instance.addPostFrameCallback((_) {
                            appRouter.maybePop();
                          });
                          return null;
                        },
                      ),
                    },
                    child: Shortcuts(
                      shortcuts: <ShortcutActivator, Intent>{
                        const SingleActivator(LogicalKeyboardKey.escape):
                            const EscapeIntent(),
                      },
                      child: Focus(autofocus: true, child: child!),
                    ),
                  );

                  content = Listener(
                    onPointerDown: (PointerDownEvent event) {
                      if (event.buttons & kBackMouseButton != 0) {
                        appRouter.maybePop();
                      }
                    },
                    child: content,
                  );

                  if (BreezePlatform.isWindows ||
                      BreezePlatform.isLinux ||
                      BreezePlatform.isMacOS) {
                    final desktopContent = content;
                    content = ValueListenableBuilder<bool>(
                      valueListenable: ReaderDesktopFullscreenService
                          .instance
                          .fullscreenNotifier,
                      builder: (context, isReaderFullscreen, _) {
                        return Column(
                          children: [
                            if (!isReaderFullscreen) const CustomTitleBar(),
                            Expanded(child: desktopContent),
                          ],
                        );
                      },
                    );
                  }
                  // 第三方依赖仍有 legacy Material widget，需要这个桥接层提供旧主题
                  // 与本地化上下文；待依赖迁移后可移除。
                  // ignore: deprecated_member_use
                  return MaterialUiCompatibilityBridge(child: content);
                },
                locale: TranslationProvider.of(context).flutterLocale,
                title: appName,
                themeMode: globalSettingState.themeMode,
                supportedLocales: AppLocaleUtils.supportedLocales,
                localizationsDelegates: GlobalMaterialLocalizations.delegates,
                theme: CalmTheme.build(
                  brightness: Brightness.light,
                  seedColor: lightSeed,
                  textThemeTransform: withConfiguredFonts,
                ),
                // 墨水屏：CalmTheme 默认已是 NoSplash，不会在 EPD 上留残影。
                darkTheme: CalmTheme.build(
                  brightness: Brightness.dark,
                  seedColor: darkSeed,
                  isAmoled: globalSettingState.isAMOLED,
                  textThemeTransform: withConfiguredFonts,
                ),
              );
            },
          );
        },
      ),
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
  await applyEinkAutoDetection(globalSettingCubit);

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
      final widget = MultiBlocProvider(
        providers: [
          BlocProvider.value(value: globalSettingCubit),
          BlocProvider.value(value: pluginRegistryCubit),
          BlocProvider.value(value: comicFollowCubit),
          BlocProvider.value(value: comicReadPreferenceCubit),
        ],
        child: const MyApp(embeddedInVenire: true),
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
      Error.throwWithStackTrace(
        StateError('[$_startupStage] $error'),
        stack,
      );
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
  return MultiBlocProvider(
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
          final themeData = EmbeddedReaderThemeCache.instance.resolveThemeData(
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
              onPointerDown: (event) => PopupPointerOrigin.record(event.position),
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
