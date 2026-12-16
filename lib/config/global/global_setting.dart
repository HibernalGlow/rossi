import 'dart:async';
import 'dart:convert';

// 全局设置

import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
// `JsonKey`（下面 `readerBackgroundMode` 上的跨版本降级要用）由 freezed_annotation
// 一并重导出，不必单独 import json_annotation。
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zephyr/config/global/setting_updated_at.dart';
import 'package:zephyr/i18n/i18n_helper.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/type/breadcrumb_style.dart';
import 'package:zephyr/main.dart';
import 'package:zephyr/model/context_menu/context_menu.dart';
import 'package:zephyr/network/server/server_endpoint.dart';
import 'package:zephyr/service/operation_binding/operation_binding_migration.dart';
import 'package:zephyr/page/comic_read/model/reader_magnifier.dart';
import 'package:zephyr/page/comic_read/model/reader_page_order.dart';
import 'package:zephyr/page/comic_read/model/reader_presentation.dart';
import 'package:zephyr/page/comic_read/model/reader_slideshow.dart';
import 'package:zephyr/page/search/model/search_history_entry.dart';
import 'package:zephyr/util/comic/favorite_artist_matcher.dart';
import 'package:zephyr/util/json/converter.dart';
import 'package:zephyr/util/layout/layout_overflow_guard.dart';
import 'package:zephyr/util/text/tag_text.dart';
import 'package:zephyr/util/text/tag_translation.dart';
// 只是为了 `kDefaultNarrowNavigationWidth` 这个默认值 —— 判定层的常量，
// 设置层引用它，避免「默认值」与「判定用的阈值」各存一个数（见
// `navigation_layout.dart` 顶部说明）。
import 'package:zephyr/widgets/motion/motion_level.dart';
import 'package:zephyr/widgets/navigation/navigation_layout.dart';

part 'global_setting.freezed.dart';
part 'global_setting.g.dart';
part 'parts/global_setting_read_part.dart';
part 'parts/global_setting_toast_part.dart';
part 'parts/global_setting_notify_part.dart';
part 'parts/global_setting_favorite_part.dart';
part 'parts/global_setting_workspace_part.dart';
part 'parts/global_setting_navigation_part.dart';
part 'parts/global_setting_context_menu_part.dart';
part 'parts/global_setting_read_extras_part.dart';
part 'parts/global_setting_cubit_part.dart';
part 'parts/embedded_reader_settings_cubit_part.dart';

enum ReaderInfoVerticalPosition { top, bottom }

enum ReaderInfoHorizontalPosition { left, center, right }

/// 阅读背景档位。
///
/// `auto` 是「跟随主题明暗」，`adaptive` / `adaptiveEdge` 是「从当前画面取色」——
/// 两者不是一回事，所以 `adaptive` **不能**复用 `auto` 这个名字。
///
/// 后两档优先使用本地漫画的 GPU 页缓存；在线漫画在图片落盘后走轻量文件取样。
/// 两条链路都异步更新背景，首帧仍使用静态兜底色。
enum ReaderBackgroundMode { auto, black, white, grey, adaptive, adaptiveEdge }

/// 阅读页图片解码模式。
///
/// - [smart]：平时按屏幕物理像素宽度解码，放大后当前活跃页自动切换为原图分辨率。
/// - [screenFit]：始终按屏幕物理像素宽度解码，内存占用最低。
/// - [original]：始终按原图分辨率解码。
enum ReaderImageDecodeMode { smart, screenFit, original }

enum ReaderTapPageTurnMode { fullScreen, leftHand, rightHand }

enum SyncServiceType { none, webdav, s3 }

/// 自动同步间隔单位。
enum SyncIntervalUnit { second, minute, hour }

/// 代理协议类型。
enum ProxyType { http, socks5 }

/// 下载落盘目标。
///
/// - [local]：原有行为，由应用自己的下载队列把图片写到本机；
/// - [server]：把任务提交给 `breeze-server`，由服务端下载并存库，
///   应用只在阅读 / 导出时按需从服务端读取。
enum DownloadTargetMode { local, server }

extension DownloadTargetModeExtension on DownloadTargetMode {
  String get label {
    switch (this) {
      case DownloadTargetMode.local:
        return t.settings.downloadTargetLocal;
      case DownloadTargetMode.server:
        return t.settings.downloadTargetServer;
    }
  }
}

/// DoH 默认端点，与 Rust 侧 `DEFAULT_DOH_PROVIDERS` 保持一致。
///
/// 腾讯 `doh.pub` 只有 JSON 路径干净且墙内最快；两家瑞士解析器走 RFC 8484。
const List<String> defaultDohProviders = [
  'https://doh.pub/dns-query',
  'https://dns.digitale-gesellschaft.ch/dns-query',
  'https://doh.applied-privacy.net/query',
];

extension SyncServiceTypeExtension on SyncServiceType {
  String get label {
    switch (this) {
      case SyncServiceType.none:
        return t.common.disabled;
      case SyncServiceType.webdav:
        return 'WebDAV';
      case SyncServiceType.s3:
        return 'S3';
    }
  }
}

extension SyncIntervalUnitExtension on SyncIntervalUnit {
  String get label {
    switch (this) {
      case SyncIntervalUnit.second:
        return t.settings.syncIntervalUnitSecond;
      case SyncIntervalUnit.minute:
        return t.settings.syncIntervalUnitMinute;
      case SyncIntervalUnit.hour:
        return t.settings.syncIntervalUnitHour;
    }
  }

  /// 把设置值换算成定时器间隔；0/负数按 1 处理，避免忙循环。
  Duration durationFor(int value) {
    final safeValue = value < 1 ? 1 : value;
    switch (this) {
      case SyncIntervalUnit.second:
        return Duration(seconds: safeValue);
      case SyncIntervalUnit.minute:
        return Duration(minutes: safeValue);
      case SyncIntervalUnit.hour:
        return Duration(hours: safeValue);
    }
  }
}

// 简繁转换模式:off 不转换;simplified 转简体;traditional 转繁体
enum ChineseConvertMode { off, simplified, traditional }

extension ChineseConvertModeExtension on ChineseConvertMode {
  String get label {
    switch (this) {
      case ChineseConvertMode.off:
        return t.settings.chineseConvertOff;
      case ChineseConvertMode.simplified:
        return t.settings.chineseConvertSimplified;
      case ChineseConvertMode.traditional:
        return t.settings.chineseConvertTraditional;
    }
  }

  // 对应的 OpenCC 配置文件名;off 时返回空字符串(不转换)
  String get openccConfig {
    switch (this) {
      case ChineseConvertMode.off:
        return '';
      case ChineseConvertMode.simplified:
        return 'tw2sp.json';
      case ChineseConvertMode.traditional:
        return 's2twp.json';
    }
  }
}

/// 墨水屏整屏刷新方式。
///
/// 应用拿不到厂商的 EPD 局部刷新接口，只能靠整屏色块切换迫使驱动走一次全刷。
enum EinkRefreshMode { none, whiteFlash, fullFlash }

extension EinkRefreshModeExtension on EinkRefreshMode {
  String get label {
    switch (this) {
      case EinkRefreshMode.none:
        return t.settings.einkRefreshNone;
      case EinkRefreshMode.whiteFlash:
        return t.settings.einkRefreshWhite;
      case EinkRefreshMode.fullFlash:
        return t.settings.einkRefreshFull;
    }
  }
}

/// 路由构建器拿不到 BuildContext，瞬时切页开关在这里留一份同步好的镜像。
bool eInkInstantRoutes = false;

const Color readerBackgroundBlack = Colors.black;
const Color readerBackgroundWhite = Colors.white;
const Color readerBackgroundGrey = Color(0xFF2D2D2D);

extension ReadSettingStateBackgroundColor on ReadSettingState {
  /// **静态**底色。
  ///
  /// 自适应档位返回的是**兜底**底色而不是取色结果，这是刻意的：
  /// 取色是一条异步链路（翻页 → 呈现 → 探针 → 插值），它到得比首帧晚。
  /// 把动态色并进这个函数，就等于让"取色到了"变成一次
  /// `readSetting` 变化 —— 而所有 `context.select(readSetting)` 的地方
  /// （含整棵阅读子树）都会跟着重建。动态色只走
  /// `ReaderAmbientBackground` 那一层，见那里的说明。
  Color resolveReaderBackgroundColor(Brightness brightness) {
    switch (readerBackgroundMode) {
      case ReaderBackgroundMode.auto:
      // 自适应档位的兜底底色与 `auto` 同值：取色还没到、或这一本是在线漫画
      // （取色那条路不适用）时，看到的应当是一个**用户预期内的**颜色 ——
      // 跟随主题明暗就是那个颜色，而不是一块没来由的灰。
      case ReaderBackgroundMode.adaptive:
      case ReaderBackgroundMode.adaptiveEdge:
        return brightness == Brightness.dark
            ? readerBackgroundBlack
            : readerBackgroundWhite;
      case ReaderBackgroundMode.black:
        return readerBackgroundBlack;
      case ReaderBackgroundMode.white:
        return readerBackgroundWhite;
      case ReaderBackgroundMode.grey:
        return readerBackgroundGrey;
    }
  }

  Color resolveReaderForegroundColor(Brightness brightness) {
    final backgroundColor = resolveReaderBackgroundColor(brightness);
    return backgroundColor.computeLuminance() < 0.5
        ? Colors.white
        : Colors.black;
  }

  /// 当前档位是不是「从当前画面取色」那一类。
  ///
  /// 抽成纯函数而不是在调用点写 `mode == adaptive || mode == adaptiveEdge`：
  /// 调用点有两处（呈现链路决定要不要去读探针、背景层决定要不要用调色板），
  /// 而**这两处必须同时为真**功能才成立 —— 分开写就会出现
  /// 「读了探针但背景层不理」这种白花钱的组合。
  bool get readerAmbientEnabled =>
      readerBackgroundMode == ReaderBackgroundMode.adaptive ||
      readerBackgroundMode == ReaderBackgroundMode.adaptiveEdge;

  /// 取色后铺成「边缘渐变」还是「单色」。
  bool get readerAmbientEdge =>
      readerBackgroundMode == ReaderBackgroundMode.adaptiveEdge;
}

GlobalSettingState _globalSettingState = const GlobalSettingState();

GlobalSettingState get globalSetting => _globalSettingState;

/// 包内同步：替换进程级全局设置快照。
///
/// 只允许全局设置状态层调用；业务代码请走
/// `globalSettingNotifierProvider` 或全局设置 Cubit。
void updateGlobalSettingSnapshot(GlobalSettingState value) {
  _globalSettingState = value;
}

/// 桌面平台（含 Web）：滚动条可以靠鼠标悬停重新唤出并拖动。
bool get isDesktopScrollbarPlatform {
  if (kIsWeb) return true;
  return defaultTargetPlatform == TargetPlatform.windows ||
      defaultTargetPlatform == TargetPlatform.linux ||
      defaultTargetPlatform == TargetPlatform.macOS;
}

/// 触摸平台（Android / iOS / OHOS）：没有悬停唤出，且 Android 默认
/// `interactive: false`，滚动停止后 thumb 既不可见也无法命中。
bool get isTouchScrollbarPlatform => !isDesktopScrollbarPlatform;

/// 滚动条显示开关的平台默认值：桌面端显示，移动端隐藏。
bool get defaultShowScrollbar => isDesktopScrollbarPlatform;

@freezed
abstract class GlobalSettingState with _$GlobalSettingState {
  const factory GlobalSettingState({
    @Default(false) bool dynamicColor,
    @Default(ThemeMode.system) ThemeMode themeMode,
    @Default(true) bool isAMOLED,
    // 全局动效等级：默认标准平衡（流畅且显著降低 Ticker / 内存开销）。
    @Default(MotionLevel.standard) MotionLevel motionLevel,
    // MD3 Expressive 形状系统风格档位：仅作用于装饰与焦点徽章，常规容器保持干净圆角。
    @Default(ExpressiveShapeStyle.expressive)
    ExpressiveShapeStyle expressiveShapeStyle,
    // 取自应用图标的面具色（poc/mask-upright.svg 的 fill）。
    @ColorConverter() @Default(Color(0xFF9C4B5E)) Color seedColor,
    // 导入的 tweakcn / shadcn 主题：`TweakcnTheme.encode()` 的 JSON 串，空串 = 未导入。
    // 存**解析后的 token 表**而不是原始 CSS：解析只在导入那一次发生，
    // 每次主题重建只是 jsonDecode，且同步 / 导出时人能直接读懂。
    @Default('') String tweakcnThemeJson,
    // 导入的主题是否生效。与 [tweakcnThemeJson] 分开，是为了「先导入存着、随时开关」。
    @Default(false) bool tweakcnThemeEnabled,
    @Default(0) int themeInitState,
    @LocaleConverter() @Default(Locale('zh', 'CN')) Locale locale,
    @Default(true) bool localeFollowsSystem,
    @Default(0) int welcomePageNum,
    @Default(true) bool showPluginHome,
    @Default(true) bool showPluginCloudFavorite,
    @Default(false) bool useLegacyNavigationBar,
    @Default(true) bool showSearchBookmark,
    // 搜索订阅：关闭后隐藏追更页页签与结果页订阅入口，并停止启动检测。
    @Default(true) bool showSearchSubscription,
    // null = 跟随平台默认值（桌面端显示、移动端隐藏），用户切换后写入显式值。
    bool? showScrollbar,
    @Default(false) bool alwaysShowScrollbar,

    /// 每个设置项的最近修改时间（UTC 毫秒时间戳），键为设置 JSON 路径，
    /// 例如 `themeMode`、`readSetting.readMode`。只记录改动过的项，未记录
    /// 的项在同步时回退到旧版块级时间。
    @Default(<String, int>{}) Map<String, int> settingUpdatedAt,
    @Default(SyncSettingState()) SyncSettingState syncSetting,
    @Default([]) List<String> maskedKeywords,
    @Default([]) List<String> maskedCommentKeywords,
    @Default(true) bool socks5ProxyEnabled,
    @Default('') String socks5Proxy,
    @Default(false) bool needCleanCache,
    @Default(1) int comicChoice,
    @Default(false) bool disableBika,
    // 「完整来源列表」开关。默认关：发现页、搜索与插件商店都不展示被判定为
    // 受限来源的插件（判定见 `lib/plugin/source_visibility_policy.dart`），
    // 编译进二进制的内置源同样适用。只做展示层过滤，不会卸载已安装插件，
    // 也不影响已有历史与收藏。
    @Default(false) bool showRestrictedSources,
    @Default(false) bool enableMemoryDebug,
    @Default(false) bool blockRustHttpRequests,
    @Default('') String logAddress,
    // 布局溢出时那条「黄黑斜纹」画不画。默认开 ＝ Flutter 原生行为（改造前的行为）。
    // 关掉只覆盖**我们自己造的 Flex** 与错误上报 —— 框架没有全局开关，
    // 口径与适用范围见 `lib/util/layout/layout_overflow_guard.dart` 顶部。
    @Default(true) bool showLayoutOverflowStripes,
    @Default(false) bool forceEnableImpeller,
    @Default(false) bool androidKeepAliveEnabled,
    // iOS 实验性后台保活：循环播放无声音频，使插件驱动的下载在后台继续。
    @Default(false) bool iosBackgroundKeepAliveEnabled,
    @Default(false) bool backPressExitEnabled,
    @Default(true) bool updateAccelerate,
    // 启动时跳过「检查上游新版本」。**本仓是 fork**：版本号（0.1.x）永远低于
    // 上游（3.x），弹窗必然每次都弹，且安装按钮指向 deretame/Breeze 的产物 ——
    // 所以默认跳过。想恢复弹窗就在设置里把这个开关关掉。
    @Default(true) bool skipUpdateCheck,
    @Default(true) bool keepDownloadHistory,
    @Default(true) bool retryDownloadUntilSuccess,
    @Default(3) int downloadConcurrency,
    // 同时下载几个章节。默认 2：章节级并行是「同时下多个」最直接的旋钮，
    // 1 = 回到逐个下载；遇到风控/验证码时调小。
    @Default(2) int downloadTaskConcurrency,
    @Default(150) int downloadDelayMs,
    @Default(3) int downloadAutoRetryCount,
    @Default(false) bool autoFollowOnCollect,
    @Default(false) bool autoFavoriteOnDownload,
    // 下载完成后是否在下载目录的漫画根目录留下元数据 JSON（见 download_metadata_writer.dart）。
    // 默认关：下载目录本来就是「hash 目录 + hash 文件名」，只有 ObjectBox 认得，
    // 多写两份 JSON 属于用户主动要的可移植性，不该默认改变磁盘内容。
    @Default(false) bool writeDownloadMetadataFile,
    // 点击「下载」按钮时是否弹出下载选项（整本 / 最近 N 章 / 手动挑选）。
    // 默认关（false）：点击直接下载全本；开启后多章节漫画会弹窗询问，单集漫画仍直接下载。
    @Default(false) bool promptDownloadOptions,
    @Default(false) bool autoCloudCollectOnLocalFavorite,
    @Default(false) bool leftHandModeEnabled,
    @Default(false) bool clickCoverToStartReading,
    // 详情页「阅读」入口：桌面端放进操作行（「下载」旁边），并撤掉右下角的悬浮按钮。
    // 触摸端不受这个开关影响 —— 那边只有悬浮按钮一种落点。
    @Default(true) bool comicInfoInlineReadButton,
    // 详情页左右那颗悬浮胶囊用液态玻璃还是实底（`surfaceContainerHigh`）。
    //
    // **默认开**，与 `ToastSettingState.liquidGlass`（默认关）不一致，理由是刻意的：
    // 提示条那条要保住改造前的观感，而 rail 是新控件、没有旧观感可保护，且用户
    // 2026-09-21 点名要玻璃。关掉仍然能看清本体（实底 + 描边 + elevation）。
    @Default(true) bool comicInfoRailLiquidGlass,
    // 启动后是否直接进工作台（泳道 / 四边栏）。默认关 = 改造前的行为（落在导航栏）。
    // 只在**真有工作台入口**的布局（平板 / 桌面四边栏）落地，手机端忽略 ——
    // 判定收在 `lib/workspace/model/workspace_startup.dart`。
    @Default(false) bool startWithWorkspace,
    // 桌面端窗口宽度低于导航窄屏阈值（与导航栏「窄屏自动切」同一颗滑块）时，
    // 工作台入口改开**移动宿主**（`workspace/mobile/`）——与导航栏在窄窗口下
    // 自动切移动布局是同一个意图：窗口窄到那个程度，桌面泳道本来就不该出现。
    // 默认开；关掉 = 桌面端无论窗口多窄，工作台一律走桌面泳道（想始终用桌面的
    // 用户的出口）。显式指定桌面端用移动工作台时，不再看窗口宽度。
    // 判定收在 `workspaceHostsMobileView`（workspace_startup.dart）。
    @Default(true) bool workspaceDesktopNarrowHostsMobile,
    // 宿主偏好为本机设置，不改工作台的共享布局快照。
    @Default(false) bool workspaceMobileHostsDesktop,
    @Default(false) bool workspaceDesktopHostsMobile,
    // 工作台在场时，被盖住的首页壳要不要「休眠」：内容里的图片换成纯色占位，
    // 让出 imageCache 里的解码位图（live image 随 widget 卸载而释放），
    // 退场后按磁盘文件重新解码。默认开 —— 首页壳被盖住期间那些位图本来
    // 一帧都画不上，属于纯内存成本；关掉 = 保持位图常驻（回首页更快，但更吃内存）。
    @Default(true) bool workspaceSleepCoveredUi,
    // 桌面端自制标题栏（`lib/widgets/desktop/custom_title_bar.dart`）改不改成
    // **透明浮层**：不再占那 40px，内容顶到窗口顶部，标题栏只把应用名与窗口按钮
    // 浮在画面上。口径照 JHenTai 桌面端的 `TitleBarStyle.hidden` + 透明窗口背景。
    //
    // 默认关 = 改造前的样子（一条 40px 的实色栏占在内容之上），没进过设置页的
    // 用户零感知。桌面三平台之外不读它（手机端根本没有这条栏）。
    // 摆放判定收在 `resolveDesktopTitleBarPlacement`，判据不用起整个 app。
    @Default(false) bool transparentDesktopTitleBar,
    // 透明标题栏的**摆放方式**：false = 独立行（栏仍占一行、只是不带底色，
    // 与页面背景连成一体，JHenTai 桌面端自制标题栏就是这一档），true =
    // 融合浮层（内容顶到窗口顶部，栏浮在画面上）。默认独立行。
    // 只在 transparentDesktopTitleBar 打开时才被读到；关着时它是死数据。
    @Default(false) bool transparentTitleBarFused,
    // 搜索历史。顺序即时间序（新的在前），每条带一个图源归属。
    // 读的时候走 [searchHistoryFromJson]，兼容老版本那份纯 `List<String>`，
    // 所以不需要一次数据库迁移。
    @Default([])
    @JsonKey(fromJson: searchHistoryFromJson)
    List<SearchHistoryEntry> searchHistory,
    // 「按插件分时间线」开关。开 = 历史按图源分组，每个插件各自一条；
    // 关 = 改造前的样子，全部堆在一条时间线上。默认关，保住老观感。
    @Default(false) bool searchHistoryGroupBySource,
    @Default(ProxySettingState()) ProxySettingState proxySetting,
    // DoH：默认开启并使用内置推荐端点；用户可关闭或增删端点。
    @Default(DohSettingState()) DohSettingState dohSetting,
    // 内网拦截：默认关闭（放行内网 / 保留地址段），与 Rust 侧初始值一致。
    @Default(false) bool blockPrivateNetwork,
    // 搜索书签邻页找回：向后最多探测页数（0=只找本页）；向前固定 1 页。
    @Default(3) int searchBookmarkProbePages,
    @Default(1280.0) double windowWidth,
    @Default(720.0) double windowHeight,
    @Default(0) double windowX,
    @Default(0) double windowY,
    @Default(ReadSettingState()) ReadSettingState readSetting,
    @Default('') String customExportPath,

    /// 远程下载服务（`breeze-server`）地址；空表示未配置，此时只能本地下载。
    @Default('') String serverUrl,

    /// 下载落盘目标；[DownloadTargetMode.server] 需要 [serverUrl] 非空。
    @Default(DownloadTargetMode.local) DownloadTargetMode downloadTargetMode,
    // 导出的产物（文件夹 / zip）里要不要带上封面图。默认关。
    //
    // 关的理由不是「省那一张图」：导出侧的封面**不是本地已有的一份拷贝**，而是
    // `_tryDownloadCover` 走 `downloadPicture(pictureType: cover)` 现场再取一次
    // （见 `export_comic.dart`）。导出要保证的是该导的页都进了归档，一张封面属于
    // 顺手塞进来的额外内容。
    // 关掉后 `original_comic_info.json` 里仍有封面地址，书架卡片与详情页展示的
    // 也是同一个 `downloadPicture`，本地没有就按地址在线取，不会因为不打包而空白。
    @Default(false) bool exportIncludeCover,
    @Default(AppLockSettingState()) AppLockSettingState appLockSetting,
    @Default("") String compatibleVersion,
    @Default(CacheSettingState()) CacheSettingState cacheSetting,
    @Default(ChineseConvertMode.off) ChineseConvertMode chineseConvertMode,
    @Default(BookshelfSettingState()) BookshelfSettingState bookshelfSetting,
    @Default(FavoriteArtistSettingState())
    FavoriteArtistSettingState favoriteArtistSetting,
    @Default(FavoriteTagSettingState())
    FavoriteTagSettingState favoriteTagSetting,
    @Default(ComicCardSettingState()) ComicCardSettingState comicCardSetting,
    @Default(ToastSettingState()) ToastSettingState toastSetting,
    @Default(SwitchToastSettingState())
    SwitchToastSettingState switchToastSetting,
    @Default(NotifySettingState()) NotifySettingState notifySetting,
    @Default(FileManagerSettingState())
    FileManagerSettingState fileManagerSetting,
    @Default(DiscoverSettingState()) DiscoverSettingState discoverSetting,
    @Default(OperationBindingSettingState())
    OperationBindingSettingState operationBindingSetting,
    @Default(EInkSettingState()) EInkSettingState eInkSetting,
    // 顶部导航栏（Arc 侧栏 / 悬浮 Dock）的偏好。默认值全在
    // `parts/global_setting_navigation_part.dart` 里带说明。
    @Default(NavigationSettingState()) NavigationSettingState navigationSetting,
    // 右键 / 长按上下文菜单的偏好。默认值全在
    // `parts/global_setting_context_menu_part.dart` 里带说明。
    @Default(ContextMenuSettingState())
    ContextMenuSettingState contextMenuSetting,
    @Default(ComicDetailSettingState())
    ComicDetailSettingState comicDetailSetting,
  }) = _GlobalSettingState;

  factory GlobalSettingState.fromJson(Map<String, dynamic> json) =>
      _$GlobalSettingStateFromJson(json);
}

extension GlobalSettingStateScrollbarX on GlobalSettingState {
  /// 实际是否显示滚动条；用户未切换过时按平台默认值。
  bool get effectiveShowScrollbar => showScrollbar ?? defaultShowScrollbar;
}

extension GlobalSettingStateServerX on GlobalSettingState {
  /// 是否配置了可用的远程服务地址。
  bool get hasServerUrl => serverUrl.trim().isNotEmpty;

  /// 是否应该把新下载提交到服务端。
  ///
  /// 选了 [DownloadTargetMode.server] 但没填地址时仍按本地处理，调用方负责
  /// 给用户提示，避免下载直接失败。
  bool get useServerDownload =>
      downloadTargetMode == DownloadTargetMode.server && hasServerUrl;
}

@freezed
abstract class CacheSettingState with _$CacheSettingState {
  const factory CacheSettingState({
    @Default(true) bool autoCleanCache,
    @Default(1073741824) int cacheSizeLimit,
    // 启动时自动检查并清理缓存
    @Default(true) bool autoCleanOnStartup,
    // 图片处理缓存（reader_image_processing：超分与降噪）
    @Default(true) bool autoCleanReaderImageProcessing,
    // 图片处理缓存保留天数（0 表示不限时间，默认 7 天）
    @Default(7) int readerImageProcessingMaxAgeDays,
    // 图片处理缓存容量上限（0 表示不独立限制，默认 2GB = 2147483648）
    @Default(2147483648) int readerImageProcessingSizeLimit,
    // 漫画在线阅读页面缓存
    @Default(true) bool autoCleanComicPages,
    // 漫画页面缓存保留天数（0 表示不限时间，默认 30 天）
    @Default(30) int comicPagesMaxAgeDays,
    // 本地缩略图与目录缓存自动清理（默认关闭，因重算成本高）
    @Default(false) bool autoCleanThumbnails,
    // 视频海报缓存自动清理
    @Default(true) bool autoCleanVideoPosters,
  }) = _CacheSettingState;

  factory CacheSettingState.fromJson(Map<String, dynamic> json) =>
      _$CacheSettingStateFromJson(json);
}

@freezed
abstract class AppLockSettingState with _$AppLockSettingState {
  const AppLockSettingState._();

  const factory AppLockSettingState({
    @Default(false) bool enabled,
    @Default('') String gesturePasswordHash,
    @Default('') String resetPinHash,
  }) = _AppLockSettingState;

  factory AppLockSettingState.fromJson(Map<String, dynamic> json) =>
      _$AppLockSettingStateFromJson(json);

  bool get hasGesturePassword => gesturePasswordHash.trim().isNotEmpty;

  bool get hasResetPin => resetPinHash.trim().isNotEmpty;

  bool get isReady => hasGesturePassword && hasResetPin;
}

@freezed
abstract class ProxySettingState with _$ProxySettingState {
  const factory ProxySettingState({
    @Default(false) bool enabled,
    @Default(ProxyType.http) ProxyType type,
    @Default('') String address,
  }) = _ProxySettingState;

  factory ProxySettingState.fromJson(Map<String, dynamic> json) =>
      _$ProxySettingStateFromJson(json);
}

@freezed
abstract class DohSettingState with _$DohSettingState {
  const factory DohSettingState({
    @Default(false) bool enabled,
    @Default(defaultDohProviders) List<String> providers,
  }) = _DohSettingState;

  factory DohSettingState.fromJson(Map<String, dynamic> json) =>
      _$DohSettingStateFromJson(json);
}

@freezed
abstract class WebDavSettingState with _$WebDavSettingState {
  const factory WebDavSettingState({
    @Default('') String host,
    @Default('') String username,
    @Default('') String password,
  }) = _WebDavSettingState;

  factory WebDavSettingState.fromJson(Map<String, dynamic> json) =>
      _$WebDavSettingStateFromJson(json);
}

@freezed
abstract class S3SettingState with _$S3SettingState {
  const factory S3SettingState({
    @Default('') String endpoint,
    @Default('') String accessKey,
    @Default('') String secretKey,
    @Default('') String bucket,
    @Default('') String region,
    @Default(true) bool useSSL,
    @Default(0) int port,
    @Default(false) bool pathStyle,
  }) = _S3SettingState;

  factory S3SettingState.fromJson(Map<String, dynamic> json) =>
      _$S3SettingStateFromJson(json);
}

@freezed
abstract class SyncSettingState with _$SyncSettingState {
  const factory SyncSettingState({
    @Default(SyncServiceType.none) SyncServiceType syncServiceType,

    /// 自定义同步加密密钥；空串使用内置默认密钥，兼容旧同步数据。
    @Default('') String encryptionKey,
    @Default(WebDavSettingState()) WebDavSettingState webdavSetting,
    @Default(S3SettingState()) S3SettingState s3Setting,
    @Default(false) bool syncSettings,
    @Default(false) bool syncPlugins,
    @Default(true) bool autoSync,

    /// 自动同步间隔数值 + 单位，默认 5 分钟。
    @Default(5) int syncInterval,
    @Default(SyncIntervalUnit.minute) SyncIntervalUnit syncIntervalUnit,
    @Default(true) bool syncNotify,
    @Default(0) int settingsSyncTime,
  }) = _SyncSettingState;

  factory SyncSettingState.fromJson(Map<String, dynamic> json) =>
      _$SyncSettingStateFromJson(json);
}

/// 漫画详情页显示样式。
///
/// 功能按钮区固定有四个按钮，各自独立控制显隐；隐藏只影响展示，
/// 不影响收藏、点赞等实际状态与自动逻辑。
@freezed
abstract class ComicDetailSettingState with _$ComicDetailSettingState {
  const factory ComicDetailSettingState({
    @Default(true) bool showLikeAction,
    @Default(true) bool showCommentAction,
    @Default(true) bool showLocalCollectAction,
    @Default(true) bool showCloudCollectAction,
  }) = _ComicDetailSettingState;

  factory ComicDetailSettingState.fromJson(Map<String, dynamic> json) =>
      _$ComicDetailSettingStateFromJson(json);
}

extension ComicDetailSettingStateX on ComicDetailSettingState {
  /// 四个功能按钮是否至少显示一个；全关时详情页整块操作区（含分隔线）不占位。
  bool get hasVisibleActions =>
      showLikeAction ||
      showCommentAction ||
      showLocalCollectAction ||
      showCloudCollectAction;
}
