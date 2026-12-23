// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'global_setting.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$GlobalSettingState implements DiagnosticableTreeMixin {

 bool get dynamicColor; ThemeMode get themeMode; bool get isAMOLED; MotionLevel get motionLevel; ExpressiveShapeStyle get expressiveShapeStyle;@ColorConverter() Color get seedColor; String get tweakcnThemeJson; bool get tweakcnThemeEnabled; int get themeInitState;@LocaleConverter() Locale get locale; bool get localeFollowsSystem; int get welcomePageNum; bool get showPluginHome; bool get showPluginCloudFavorite; bool get useLegacyNavigationBar; bool get showSearchBookmark; bool get showSearchSubscription; bool? get showScrollbar; bool get alwaysShowScrollbar;/// 每个设置项的最近修改时间（UTC 毫秒时间戳），键为设置 JSON 路径，
/// 例如 `themeMode`、`readSetting.readMode`。只记录改动过的项，未记录
/// 的项在同步时回退到旧版块级时间。
 Map<String, int> get settingUpdatedAt; SyncSettingState get syncSetting; List<String> get maskedKeywords; List<String> get maskedCommentKeywords; bool get socks5ProxyEnabled; String get socks5Proxy; bool get needCleanCache; int get comicChoice; bool get disableBika; bool get showRestrictedSources; bool get enableMemoryDebug; bool get blockRustHttpRequests; String get logAddress; bool get showLayoutOverflowStripes; bool get forceEnableImpeller; bool get androidKeepAliveEnabled; bool get iosBackgroundKeepAliveEnabled; bool get backPressExitEnabled; bool get updateAccelerate; bool get skipUpdateCheck; bool get keepDownloadHistory; bool get retryDownloadUntilSuccess; int get downloadConcurrency; int get downloadTaskConcurrency; int get downloadDelayMs; int get downloadAutoRetryCount; bool get autoFollowOnCollect; bool get autoFavoriteOnDownload; bool get writeDownloadMetadataFile; bool get promptDownloadOptions; bool get autoCloudCollectOnLocalFavorite; bool get leftHandModeEnabled; bool get clickCoverToStartReading; bool get comicInfoInlineReadButton; bool get comicInfoRailLiquidGlass; bool get startWithWorkspace; bool get workspaceDesktopNarrowHostsMobile; bool get workspaceMobileHostsDesktop; bool get workspaceDesktopHostsMobile; bool get workspaceSleepCoveredUi; bool get transparentDesktopTitleBar; bool get transparentTitleBarFused;@JsonKey(fromJson: searchHistoryFromJson) List<SearchHistoryEntry> get searchHistory; bool get searchHistoryGroupBySource; ProxySettingState get proxySetting; DohSettingState get dohSetting; bool get blockPrivateNetwork; int get searchBookmarkProbePages; double get windowWidth; double get windowHeight; double get windowX; double get windowY; ReadSettingState get readSetting; String get customExportPath;/// 远程下载服务（`breeze-server`）地址；空表示未配置，此时只能本地下载。
 String get serverUrl;/// 下载落盘目标；[DownloadTargetMode.server] 需要 [serverUrl] 非空。
 DownloadTargetMode get downloadTargetMode; bool get exportIncludeCover; AppLockSettingState get appLockSetting; String get compatibleVersion; CacheSettingState get cacheSetting; ChineseConvertMode get chineseConvertMode; BookshelfSettingState get bookshelfSetting; FavoriteArtistSettingState get favoriteArtistSetting; FavoriteTagSettingState get favoriteTagSetting; ComicCardSettingState get comicCardSetting; ToastSettingState get toastSetting; SwitchToastSettingState get switchToastSetting; NotifySettingState get notifySetting; FileManagerSettingState get fileManagerSetting; DiscoverSettingState get discoverSetting; OperationBindingSettingState get operationBindingSetting; EInkSettingState get eInkSetting; NavigationSettingState get navigationSetting; ContextMenuSettingState get contextMenuSetting; ComicDetailSettingState get comicDetailSetting;
/// Create a copy of GlobalSettingState
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$GlobalSettingStateCopyWith<GlobalSettingState> get copyWith => _$GlobalSettingStateCopyWithImpl<GlobalSettingState>(this as GlobalSettingState, _$identity);

  /// Serializes this GlobalSettingState to a JSON map.
  Map<String, dynamic> toJson();

@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
  final _this = this as GlobalSettingState;
  properties
    ..add(DiagnosticsProperty('type', 'GlobalSettingState'))
    ..add(DiagnosticsProperty('dynamicColor', _this.dynamicColor))..add(DiagnosticsProperty('themeMode', _this.themeMode))..add(DiagnosticsProperty('isAMOLED', _this.isAMOLED))..add(DiagnosticsProperty('motionLevel', _this.motionLevel))..add(DiagnosticsProperty('expressiveShapeStyle', _this.expressiveShapeStyle))..add(DiagnosticsProperty('seedColor', _this.seedColor))..add(DiagnosticsProperty('tweakcnThemeJson', _this.tweakcnThemeJson))..add(DiagnosticsProperty('tweakcnThemeEnabled', _this.tweakcnThemeEnabled))..add(DiagnosticsProperty('themeInitState', _this.themeInitState))..add(DiagnosticsProperty('locale', _this.locale))..add(DiagnosticsProperty('localeFollowsSystem', _this.localeFollowsSystem))..add(DiagnosticsProperty('welcomePageNum', _this.welcomePageNum))..add(DiagnosticsProperty('showPluginHome', _this.showPluginHome))..add(DiagnosticsProperty('showPluginCloudFavorite', _this.showPluginCloudFavorite))..add(DiagnosticsProperty('useLegacyNavigationBar', _this.useLegacyNavigationBar))..add(DiagnosticsProperty('showSearchBookmark', _this.showSearchBookmark))..add(DiagnosticsProperty('showSearchSubscription', _this.showSearchSubscription))..add(DiagnosticsProperty('showScrollbar', _this.showScrollbar))..add(DiagnosticsProperty('alwaysShowScrollbar', _this.alwaysShowScrollbar))..add(DiagnosticsProperty('settingUpdatedAt', _this.settingUpdatedAt))..add(DiagnosticsProperty('syncSetting', _this.syncSetting))..add(DiagnosticsProperty('maskedKeywords', _this.maskedKeywords))..add(DiagnosticsProperty('maskedCommentKeywords', _this.maskedCommentKeywords))..add(DiagnosticsProperty('socks5ProxyEnabled', _this.socks5ProxyEnabled))..add(DiagnosticsProperty('socks5Proxy', _this.socks5Proxy))..add(DiagnosticsProperty('needCleanCache', _this.needCleanCache))..add(DiagnosticsProperty('comicChoice', _this.comicChoice))..add(DiagnosticsProperty('disableBika', _this.disableBika))..add(DiagnosticsProperty('showRestrictedSources', _this.showRestrictedSources))..add(DiagnosticsProperty('enableMemoryDebug', _this.enableMemoryDebug))..add(DiagnosticsProperty('blockRustHttpRequests', _this.blockRustHttpRequests))..add(DiagnosticsProperty('logAddress', _this.logAddress))..add(DiagnosticsProperty('showLayoutOverflowStripes', _this.showLayoutOverflowStripes))..add(DiagnosticsProperty('forceEnableImpeller', _this.forceEnableImpeller))..add(DiagnosticsProperty('androidKeepAliveEnabled', _this.androidKeepAliveEnabled))..add(DiagnosticsProperty('iosBackgroundKeepAliveEnabled', _this.iosBackgroundKeepAliveEnabled))..add(DiagnosticsProperty('backPressExitEnabled', _this.backPressExitEnabled))..add(DiagnosticsProperty('updateAccelerate', _this.updateAccelerate))..add(DiagnosticsProperty('skipUpdateCheck', _this.skipUpdateCheck))..add(DiagnosticsProperty('keepDownloadHistory', _this.keepDownloadHistory))..add(DiagnosticsProperty('retryDownloadUntilSuccess', _this.retryDownloadUntilSuccess))..add(DiagnosticsProperty('downloadConcurrency', _this.downloadConcurrency))..add(DiagnosticsProperty('downloadTaskConcurrency', _this.downloadTaskConcurrency))..add(DiagnosticsProperty('downloadDelayMs', _this.downloadDelayMs))..add(DiagnosticsProperty('downloadAutoRetryCount', _this.downloadAutoRetryCount))..add(DiagnosticsProperty('autoFollowOnCollect', _this.autoFollowOnCollect))..add(DiagnosticsProperty('autoFavoriteOnDownload', _this.autoFavoriteOnDownload))..add(DiagnosticsProperty('writeDownloadMetadataFile', _this.writeDownloadMetadataFile))..add(DiagnosticsProperty('promptDownloadOptions', _this.promptDownloadOptions))..add(DiagnosticsProperty('autoCloudCollectOnLocalFavorite', _this.autoCloudCollectOnLocalFavorite))..add(DiagnosticsProperty('leftHandModeEnabled', _this.leftHandModeEnabled))..add(DiagnosticsProperty('clickCoverToStartReading', _this.clickCoverToStartReading))..add(DiagnosticsProperty('comicInfoInlineReadButton', _this.comicInfoInlineReadButton))..add(DiagnosticsProperty('comicInfoRailLiquidGlass', _this.comicInfoRailLiquidGlass))..add(DiagnosticsProperty('startWithWorkspace', _this.startWithWorkspace))..add(DiagnosticsProperty('workspaceDesktopNarrowHostsMobile', _this.workspaceDesktopNarrowHostsMobile))..add(DiagnosticsProperty('workspaceMobileHostsDesktop', _this.workspaceMobileHostsDesktop))..add(DiagnosticsProperty('workspaceDesktopHostsMobile', _this.workspaceDesktopHostsMobile))..add(DiagnosticsProperty('workspaceSleepCoveredUi', _this.workspaceSleepCoveredUi))..add(DiagnosticsProperty('transparentDesktopTitleBar', _this.transparentDesktopTitleBar))..add(DiagnosticsProperty('transparentTitleBarFused', _this.transparentTitleBarFused))..add(DiagnosticsProperty('searchHistory', _this.searchHistory))..add(DiagnosticsProperty('searchHistoryGroupBySource', _this.searchHistoryGroupBySource))..add(DiagnosticsProperty('proxySetting', _this.proxySetting))..add(DiagnosticsProperty('dohSetting', _this.dohSetting))..add(DiagnosticsProperty('blockPrivateNetwork', _this.blockPrivateNetwork))..add(DiagnosticsProperty('searchBookmarkProbePages', _this.searchBookmarkProbePages))..add(DiagnosticsProperty('windowWidth', _this.windowWidth))..add(DiagnosticsProperty('windowHeight', _this.windowHeight))..add(DiagnosticsProperty('windowX', _this.windowX))..add(DiagnosticsProperty('windowY', _this.windowY))..add(DiagnosticsProperty('readSetting', _this.readSetting))..add(DiagnosticsProperty('customExportPath', _this.customExportPath))..add(DiagnosticsProperty('serverUrl', _this.serverUrl))..add(DiagnosticsProperty('downloadTargetMode', _this.downloadTargetMode))..add(DiagnosticsProperty('exportIncludeCover', _this.exportIncludeCover))..add(DiagnosticsProperty('appLockSetting', _this.appLockSetting))..add(DiagnosticsProperty('compatibleVersion', _this.compatibleVersion))..add(DiagnosticsProperty('cacheSetting', _this.cacheSetting))..add(DiagnosticsProperty('chineseConvertMode', _this.chineseConvertMode))..add(DiagnosticsProperty('bookshelfSetting', _this.bookshelfSetting))..add(DiagnosticsProperty('favoriteArtistSetting', _this.favoriteArtistSetting))..add(DiagnosticsProperty('favoriteTagSetting', _this.favoriteTagSetting))..add(DiagnosticsProperty('comicCardSetting', _this.comicCardSetting))..add(DiagnosticsProperty('toastSetting', _this.toastSetting))..add(DiagnosticsProperty('switchToastSetting', _this.switchToastSetting))..add(DiagnosticsProperty('notifySetting', _this.notifySetting))..add(DiagnosticsProperty('fileManagerSetting', _this.fileManagerSetting))..add(DiagnosticsProperty('discoverSetting', _this.discoverSetting))..add(DiagnosticsProperty('operationBindingSetting', _this.operationBindingSetting))..add(DiagnosticsProperty('eInkSetting', _this.eInkSetting))..add(DiagnosticsProperty('navigationSetting', _this.navigationSetting))..add(DiagnosticsProperty('contextMenuSetting', _this.contextMenuSetting))..add(DiagnosticsProperty('comicDetailSetting', _this.comicDetailSetting));
}

@override
bool operator ==(Object other) {
  final _this = this as GlobalSettingState;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is GlobalSettingState&&(identical(other.dynamicColor, _this.dynamicColor) || other.dynamicColor == _this.dynamicColor)&&(identical(other.themeMode, _this.themeMode) || other.themeMode == _this.themeMode)&&(identical(other.isAMOLED, _this.isAMOLED) || other.isAMOLED == _this.isAMOLED)&&(identical(other.motionLevel, _this.motionLevel) || other.motionLevel == _this.motionLevel)&&(identical(other.expressiveShapeStyle, _this.expressiveShapeStyle) || other.expressiveShapeStyle == _this.expressiveShapeStyle)&&(identical(other.seedColor, _this.seedColor) || other.seedColor == _this.seedColor)&&(identical(other.tweakcnThemeJson, _this.tweakcnThemeJson) || other.tweakcnThemeJson == _this.tweakcnThemeJson)&&(identical(other.tweakcnThemeEnabled, _this.tweakcnThemeEnabled) || other.tweakcnThemeEnabled == _this.tweakcnThemeEnabled)&&(identical(other.themeInitState, _this.themeInitState) || other.themeInitState == _this.themeInitState)&&(identical(other.locale, _this.locale) || other.locale == _this.locale)&&(identical(other.localeFollowsSystem, _this.localeFollowsSystem) || other.localeFollowsSystem == _this.localeFollowsSystem)&&(identical(other.welcomePageNum, _this.welcomePageNum) || other.welcomePageNum == _this.welcomePageNum)&&(identical(other.showPluginHome, _this.showPluginHome) || other.showPluginHome == _this.showPluginHome)&&(identical(other.showPluginCloudFavorite, _this.showPluginCloudFavorite) || other.showPluginCloudFavorite == _this.showPluginCloudFavorite)&&(identical(other.useLegacyNavigationBar, _this.useLegacyNavigationBar) || other.useLegacyNavigationBar == _this.useLegacyNavigationBar)&&(identical(other.showSearchBookmark, _this.showSearchBookmark) || other.showSearchBookmark == _this.showSearchBookmark)&&(identical(other.showSearchSubscription, _this.showSearchSubscription) || other.showSearchSubscription == _this.showSearchSubscription)&&(identical(other.showScrollbar, _this.showScrollbar) || other.showScrollbar == _this.showScrollbar)&&(identical(other.alwaysShowScrollbar, _this.alwaysShowScrollbar) || other.alwaysShowScrollbar == _this.alwaysShowScrollbar)&&const DeepCollectionEquality().equals(other.settingUpdatedAt, _this.settingUpdatedAt)&&(identical(other.syncSetting, _this.syncSetting) || other.syncSetting == _this.syncSetting)&&const DeepCollectionEquality().equals(other.maskedKeywords, _this.maskedKeywords)&&const DeepCollectionEquality().equals(other.maskedCommentKeywords, _this.maskedCommentKeywords)&&(identical(other.socks5ProxyEnabled, _this.socks5ProxyEnabled) || other.socks5ProxyEnabled == _this.socks5ProxyEnabled)&&(identical(other.socks5Proxy, _this.socks5Proxy) || other.socks5Proxy == _this.socks5Proxy)&&(identical(other.needCleanCache, _this.needCleanCache) || other.needCleanCache == _this.needCleanCache)&&(identical(other.comicChoice, _this.comicChoice) || other.comicChoice == _this.comicChoice)&&(identical(other.disableBika, _this.disableBika) || other.disableBika == _this.disableBika)&&(identical(other.showRestrictedSources, _this.showRestrictedSources) || other.showRestrictedSources == _this.showRestrictedSources)&&(identical(other.enableMemoryDebug, _this.enableMemoryDebug) || other.enableMemoryDebug == _this.enableMemoryDebug)&&(identical(other.blockRustHttpRequests, _this.blockRustHttpRequests) || other.blockRustHttpRequests == _this.blockRustHttpRequests)&&(identical(other.logAddress, _this.logAddress) || other.logAddress == _this.logAddress)&&(identical(other.showLayoutOverflowStripes, _this.showLayoutOverflowStripes) || other.showLayoutOverflowStripes == _this.showLayoutOverflowStripes)&&(identical(other.forceEnableImpeller, _this.forceEnableImpeller) || other.forceEnableImpeller == _this.forceEnableImpeller)&&(identical(other.androidKeepAliveEnabled, _this.androidKeepAliveEnabled) || other.androidKeepAliveEnabled == _this.androidKeepAliveEnabled)&&(identical(other.iosBackgroundKeepAliveEnabled, _this.iosBackgroundKeepAliveEnabled) || other.iosBackgroundKeepAliveEnabled == _this.iosBackgroundKeepAliveEnabled)&&(identical(other.backPressExitEnabled, _this.backPressExitEnabled) || other.backPressExitEnabled == _this.backPressExitEnabled)&&(identical(other.updateAccelerate, _this.updateAccelerate) || other.updateAccelerate == _this.updateAccelerate)&&(identical(other.skipUpdateCheck, _this.skipUpdateCheck) || other.skipUpdateCheck == _this.skipUpdateCheck)&&(identical(other.keepDownloadHistory, _this.keepDownloadHistory) || other.keepDownloadHistory == _this.keepDownloadHistory)&&(identical(other.retryDownloadUntilSuccess, _this.retryDownloadUntilSuccess) || other.retryDownloadUntilSuccess == _this.retryDownloadUntilSuccess)&&(identical(other.downloadConcurrency, _this.downloadConcurrency) || other.downloadConcurrency == _this.downloadConcurrency)&&(identical(other.downloadTaskConcurrency, _this.downloadTaskConcurrency) || other.downloadTaskConcurrency == _this.downloadTaskConcurrency)&&(identical(other.downloadDelayMs, _this.downloadDelayMs) || other.downloadDelayMs == _this.downloadDelayMs)&&(identical(other.downloadAutoRetryCount, _this.downloadAutoRetryCount) || other.downloadAutoRetryCount == _this.downloadAutoRetryCount)&&(identical(other.autoFollowOnCollect, _this.autoFollowOnCollect) || other.autoFollowOnCollect == _this.autoFollowOnCollect)&&(identical(other.autoFavoriteOnDownload, _this.autoFavoriteOnDownload) || other.autoFavoriteOnDownload == _this.autoFavoriteOnDownload)&&(identical(other.writeDownloadMetadataFile, _this.writeDownloadMetadataFile) || other.writeDownloadMetadataFile == _this.writeDownloadMetadataFile)&&(identical(other.promptDownloadOptions, _this.promptDownloadOptions) || other.promptDownloadOptions == _this.promptDownloadOptions)&&(identical(other.autoCloudCollectOnLocalFavorite, _this.autoCloudCollectOnLocalFavorite) || other.autoCloudCollectOnLocalFavorite == _this.autoCloudCollectOnLocalFavorite)&&(identical(other.leftHandModeEnabled, _this.leftHandModeEnabled) || other.leftHandModeEnabled == _this.leftHandModeEnabled)&&(identical(other.clickCoverToStartReading, _this.clickCoverToStartReading) || other.clickCoverToStartReading == _this.clickCoverToStartReading)&&(identical(other.comicInfoInlineReadButton, _this.comicInfoInlineReadButton) || other.comicInfoInlineReadButton == _this.comicInfoInlineReadButton)&&(identical(other.comicInfoRailLiquidGlass, _this.comicInfoRailLiquidGlass) || other.comicInfoRailLiquidGlass == _this.comicInfoRailLiquidGlass)&&(identical(other.startWithWorkspace, _this.startWithWorkspace) || other.startWithWorkspace == _this.startWithWorkspace)&&(identical(other.workspaceDesktopNarrowHostsMobile, _this.workspaceDesktopNarrowHostsMobile) || other.workspaceDesktopNarrowHostsMobile == _this.workspaceDesktopNarrowHostsMobile)&&(identical(other.workspaceMobileHostsDesktop, _this.workspaceMobileHostsDesktop) || other.workspaceMobileHostsDesktop == _this.workspaceMobileHostsDesktop)&&(identical(other.workspaceDesktopHostsMobile, _this.workspaceDesktopHostsMobile) || other.workspaceDesktopHostsMobile == _this.workspaceDesktopHostsMobile)&&(identical(other.workspaceSleepCoveredUi, _this.workspaceSleepCoveredUi) || other.workspaceSleepCoveredUi == _this.workspaceSleepCoveredUi)&&(identical(other.transparentDesktopTitleBar, _this.transparentDesktopTitleBar) || other.transparentDesktopTitleBar == _this.transparentDesktopTitleBar)&&(identical(other.transparentTitleBarFused, _this.transparentTitleBarFused) || other.transparentTitleBarFused == _this.transparentTitleBarFused)&&const DeepCollectionEquality().equals(other.searchHistory, _this.searchHistory)&&(identical(other.searchHistoryGroupBySource, _this.searchHistoryGroupBySource) || other.searchHistoryGroupBySource == _this.searchHistoryGroupBySource)&&(identical(other.proxySetting, _this.proxySetting) || other.proxySetting == _this.proxySetting)&&(identical(other.dohSetting, _this.dohSetting) || other.dohSetting == _this.dohSetting)&&(identical(other.blockPrivateNetwork, _this.blockPrivateNetwork) || other.blockPrivateNetwork == _this.blockPrivateNetwork)&&(identical(other.searchBookmarkProbePages, _this.searchBookmarkProbePages) || other.searchBookmarkProbePages == _this.searchBookmarkProbePages)&&(identical(other.windowWidth, _this.windowWidth) || other.windowWidth == _this.windowWidth)&&(identical(other.windowHeight, _this.windowHeight) || other.windowHeight == _this.windowHeight)&&(identical(other.windowX, _this.windowX) || other.windowX == _this.windowX)&&(identical(other.windowY, _this.windowY) || other.windowY == _this.windowY)&&(identical(other.readSetting, _this.readSetting) || other.readSetting == _this.readSetting)&&(identical(other.customExportPath, _this.customExportPath) || other.customExportPath == _this.customExportPath)&&(identical(other.serverUrl, _this.serverUrl) || other.serverUrl == _this.serverUrl)&&(identical(other.downloadTargetMode, _this.downloadTargetMode) || other.downloadTargetMode == _this.downloadTargetMode)&&(identical(other.exportIncludeCover, _this.exportIncludeCover) || other.exportIncludeCover == _this.exportIncludeCover)&&(identical(other.appLockSetting, _this.appLockSetting) || other.appLockSetting == _this.appLockSetting)&&(identical(other.compatibleVersion, _this.compatibleVersion) || other.compatibleVersion == _this.compatibleVersion)&&(identical(other.cacheSetting, _this.cacheSetting) || other.cacheSetting == _this.cacheSetting)&&(identical(other.chineseConvertMode, _this.chineseConvertMode) || other.chineseConvertMode == _this.chineseConvertMode)&&(identical(other.bookshelfSetting, _this.bookshelfSetting) || other.bookshelfSetting == _this.bookshelfSetting)&&(identical(other.favoriteArtistSetting, _this.favoriteArtistSetting) || other.favoriteArtistSetting == _this.favoriteArtistSetting)&&(identical(other.favoriteTagSetting, _this.favoriteTagSetting) || other.favoriteTagSetting == _this.favoriteTagSetting)&&(identical(other.comicCardSetting, _this.comicCardSetting) || other.comicCardSetting == _this.comicCardSetting)&&(identical(other.toastSetting, _this.toastSetting) || other.toastSetting == _this.toastSetting)&&(identical(other.switchToastSetting, _this.switchToastSetting) || other.switchToastSetting == _this.switchToastSetting)&&(identical(other.notifySetting, _this.notifySetting) || other.notifySetting == _this.notifySetting)&&(identical(other.fileManagerSetting, _this.fileManagerSetting) || other.fileManagerSetting == _this.fileManagerSetting)&&(identical(other.discoverSetting, _this.discoverSetting) || other.discoverSetting == _this.discoverSetting)&&(identical(other.operationBindingSetting, _this.operationBindingSetting) || other.operationBindingSetting == _this.operationBindingSetting)&&(identical(other.eInkSetting, _this.eInkSetting) || other.eInkSetting == _this.eInkSetting)&&(identical(other.navigationSetting, _this.navigationSetting) || other.navigationSetting == _this.navigationSetting)&&(identical(other.contextMenuSetting, _this.contextMenuSetting) || other.contextMenuSetting == _this.contextMenuSetting)&&(identical(other.comicDetailSetting, _this.comicDetailSetting) || other.comicDetailSetting == _this.comicDetailSetting));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as GlobalSettingState;
  return Object.hashAll([runtimeType,_this.dynamicColor,_this.themeMode,_this.isAMOLED,_this.motionLevel,_this.expressiveShapeStyle,_this.seedColor,_this.tweakcnThemeJson,_this.tweakcnThemeEnabled,_this.themeInitState,_this.locale,_this.localeFollowsSystem,_this.welcomePageNum,_this.showPluginHome,_this.showPluginCloudFavorite,_this.useLegacyNavigationBar,_this.showSearchBookmark,_this.showSearchSubscription,_this.showScrollbar,_this.alwaysShowScrollbar,const DeepCollectionEquality().hash(_this.settingUpdatedAt),_this.syncSetting,const DeepCollectionEquality().hash(_this.maskedKeywords),const DeepCollectionEquality().hash(_this.maskedCommentKeywords),_this.socks5ProxyEnabled,_this.socks5Proxy,_this.needCleanCache,_this.comicChoice,_this.disableBika,_this.showRestrictedSources,_this.enableMemoryDebug,_this.blockRustHttpRequests,_this.logAddress,_this.showLayoutOverflowStripes,_this.forceEnableImpeller,_this.androidKeepAliveEnabled,_this.iosBackgroundKeepAliveEnabled,_this.backPressExitEnabled,_this.updateAccelerate,_this.skipUpdateCheck,_this.keepDownloadHistory,_this.retryDownloadUntilSuccess,_this.downloadConcurrency,_this.downloadTaskConcurrency,_this.downloadDelayMs,_this.downloadAutoRetryCount,_this.autoFollowOnCollect,_this.autoFavoriteOnDownload,_this.writeDownloadMetadataFile,_this.promptDownloadOptions,_this.autoCloudCollectOnLocalFavorite,_this.leftHandModeEnabled,_this.clickCoverToStartReading,_this.comicInfoInlineReadButton,_this.comicInfoRailLiquidGlass,_this.startWithWorkspace,_this.workspaceDesktopNarrowHostsMobile,_this.workspaceMobileHostsDesktop,_this.workspaceDesktopHostsMobile,_this.workspaceSleepCoveredUi,_this.transparentDesktopTitleBar,_this.transparentTitleBarFused,const DeepCollectionEquality().hash(_this.searchHistory),_this.searchHistoryGroupBySource,_this.proxySetting,_this.dohSetting,_this.blockPrivateNetwork,_this.searchBookmarkProbePages,_this.windowWidth,_this.windowHeight,_this.windowX,_this.windowY,_this.readSetting,_this.customExportPath,_this.serverUrl,_this.downloadTargetMode,_this.exportIncludeCover,_this.appLockSetting,_this.compatibleVersion,_this.cacheSetting,_this.chineseConvertMode,_this.bookshelfSetting,_this.favoriteArtistSetting,_this.favoriteTagSetting,_this.comicCardSetting,_this.toastSetting,_this.switchToastSetting,_this.notifySetting,_this.fileManagerSetting,_this.discoverSetting,_this.operationBindingSetting,_this.eInkSetting,_this.navigationSetting,_this.contextMenuSetting,_this.comicDetailSetting]);
}

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
  final _this = this as GlobalSettingState;
  return 'GlobalSettingState(dynamicColor: ${_this.dynamicColor}, themeMode: ${_this.themeMode}, isAMOLED: ${_this.isAMOLED}, motionLevel: ${_this.motionLevel}, expressiveShapeStyle: ${_this.expressiveShapeStyle}, seedColor: ${_this.seedColor}, tweakcnThemeJson: ${_this.tweakcnThemeJson}, tweakcnThemeEnabled: ${_this.tweakcnThemeEnabled}, themeInitState: ${_this.themeInitState}, locale: ${_this.locale}, localeFollowsSystem: ${_this.localeFollowsSystem}, welcomePageNum: ${_this.welcomePageNum}, showPluginHome: ${_this.showPluginHome}, showPluginCloudFavorite: ${_this.showPluginCloudFavorite}, useLegacyNavigationBar: ${_this.useLegacyNavigationBar}, showSearchBookmark: ${_this.showSearchBookmark}, showSearchSubscription: ${_this.showSearchSubscription}, showScrollbar: ${_this.showScrollbar}, alwaysShowScrollbar: ${_this.alwaysShowScrollbar}, settingUpdatedAt: ${_this.settingUpdatedAt}, syncSetting: ${_this.syncSetting}, maskedKeywords: ${_this.maskedKeywords}, maskedCommentKeywords: ${_this.maskedCommentKeywords}, socks5ProxyEnabled: ${_this.socks5ProxyEnabled}, socks5Proxy: ${_this.socks5Proxy}, needCleanCache: ${_this.needCleanCache}, comicChoice: ${_this.comicChoice}, disableBika: ${_this.disableBika}, showRestrictedSources: ${_this.showRestrictedSources}, enableMemoryDebug: ${_this.enableMemoryDebug}, blockRustHttpRequests: ${_this.blockRustHttpRequests}, logAddress: ${_this.logAddress}, showLayoutOverflowStripes: ${_this.showLayoutOverflowStripes}, forceEnableImpeller: ${_this.forceEnableImpeller}, androidKeepAliveEnabled: ${_this.androidKeepAliveEnabled}, iosBackgroundKeepAliveEnabled: ${_this.iosBackgroundKeepAliveEnabled}, backPressExitEnabled: ${_this.backPressExitEnabled}, updateAccelerate: ${_this.updateAccelerate}, skipUpdateCheck: ${_this.skipUpdateCheck}, keepDownloadHistory: ${_this.keepDownloadHistory}, retryDownloadUntilSuccess: ${_this.retryDownloadUntilSuccess}, downloadConcurrency: ${_this.downloadConcurrency}, downloadTaskConcurrency: ${_this.downloadTaskConcurrency}, downloadDelayMs: ${_this.downloadDelayMs}, downloadAutoRetryCount: ${_this.downloadAutoRetryCount}, autoFollowOnCollect: ${_this.autoFollowOnCollect}, autoFavoriteOnDownload: ${_this.autoFavoriteOnDownload}, writeDownloadMetadataFile: ${_this.writeDownloadMetadataFile}, promptDownloadOptions: ${_this.promptDownloadOptions}, autoCloudCollectOnLocalFavorite: ${_this.autoCloudCollectOnLocalFavorite}, leftHandModeEnabled: ${_this.leftHandModeEnabled}, clickCoverToStartReading: ${_this.clickCoverToStartReading}, comicInfoInlineReadButton: ${_this.comicInfoInlineReadButton}, comicInfoRailLiquidGlass: ${_this.comicInfoRailLiquidGlass}, startWithWorkspace: ${_this.startWithWorkspace}, workspaceDesktopNarrowHostsMobile: ${_this.workspaceDesktopNarrowHostsMobile}, workspaceMobileHostsDesktop: ${_this.workspaceMobileHostsDesktop}, workspaceDesktopHostsMobile: ${_this.workspaceDesktopHostsMobile}, workspaceSleepCoveredUi: ${_this.workspaceSleepCoveredUi}, transparentDesktopTitleBar: ${_this.transparentDesktopTitleBar}, transparentTitleBarFused: ${_this.transparentTitleBarFused}, searchHistory: ${_this.searchHistory}, searchHistoryGroupBySource: ${_this.searchHistoryGroupBySource}, proxySetting: ${_this.proxySetting}, dohSetting: ${_this.dohSetting}, blockPrivateNetwork: ${_this.blockPrivateNetwork}, searchBookmarkProbePages: ${_this.searchBookmarkProbePages}, windowWidth: ${_this.windowWidth}, windowHeight: ${_this.windowHeight}, windowX: ${_this.windowX}, windowY: ${_this.windowY}, readSetting: ${_this.readSetting}, customExportPath: ${_this.customExportPath}, serverUrl: ${_this.serverUrl}, downloadTargetMode: ${_this.downloadTargetMode}, exportIncludeCover: ${_this.exportIncludeCover}, appLockSetting: ${_this.appLockSetting}, compatibleVersion: ${_this.compatibleVersion}, cacheSetting: ${_this.cacheSetting}, chineseConvertMode: ${_this.chineseConvertMode}, bookshelfSetting: ${_this.bookshelfSetting}, favoriteArtistSetting: ${_this.favoriteArtistSetting}, favoriteTagSetting: ${_this.favoriteTagSetting}, comicCardSetting: ${_this.comicCardSetting}, toastSetting: ${_this.toastSetting}, switchToastSetting: ${_this.switchToastSetting}, notifySetting: ${_this.notifySetting}, fileManagerSetting: ${_this.fileManagerSetting}, discoverSetting: ${_this.discoverSetting}, operationBindingSetting: ${_this.operationBindingSetting}, eInkSetting: ${_this.eInkSetting}, navigationSetting: ${_this.navigationSetting}, contextMenuSetting: ${_this.contextMenuSetting}, comicDetailSetting: ${_this.comicDetailSetting})';
}


}

/// @nodoc
abstract mixin class $GlobalSettingStateCopyWith<$Res>  {
  factory $GlobalSettingStateCopyWith(GlobalSettingState value, $Res Function(GlobalSettingState) _then) = _$GlobalSettingStateCopyWithImpl;
@useResult
$Res call({
 bool dynamicColor, ThemeMode themeMode, bool isAMOLED, MotionLevel motionLevel, ExpressiveShapeStyle expressiveShapeStyle,@ColorConverter() Color seedColor, String tweakcnThemeJson, bool tweakcnThemeEnabled, int themeInitState,@LocaleConverter() Locale locale, bool localeFollowsSystem, int welcomePageNum, bool showPluginHome, bool showPluginCloudFavorite, bool useLegacyNavigationBar, bool showSearchBookmark, bool showSearchSubscription, bool? showScrollbar, bool alwaysShowScrollbar, Map<String, int> settingUpdatedAt, SyncSettingState syncSetting, List<String> maskedKeywords, List<String> maskedCommentKeywords, bool socks5ProxyEnabled, String socks5Proxy, bool needCleanCache, int comicChoice, bool disableBika, bool showRestrictedSources, bool enableMemoryDebug, bool blockRustHttpRequests, String logAddress, bool showLayoutOverflowStripes, bool forceEnableImpeller, bool androidKeepAliveEnabled, bool iosBackgroundKeepAliveEnabled, bool backPressExitEnabled, bool updateAccelerate, bool skipUpdateCheck, bool keepDownloadHistory, bool retryDownloadUntilSuccess, int downloadConcurrency, int downloadTaskConcurrency, int downloadDelayMs, int downloadAutoRetryCount, bool autoFollowOnCollect, bool autoFavoriteOnDownload, bool writeDownloadMetadataFile, bool promptDownloadOptions, bool autoCloudCollectOnLocalFavorite, bool leftHandModeEnabled, bool clickCoverToStartReading, bool comicInfoInlineReadButton, bool comicInfoRailLiquidGlass, bool startWithWorkspace, bool workspaceDesktopNarrowHostsMobile, bool workspaceMobileHostsDesktop, bool workspaceDesktopHostsMobile, bool workspaceSleepCoveredUi, bool transparentDesktopTitleBar, bool transparentTitleBarFused,@JsonKey(fromJson: searchHistoryFromJson) List<SearchHistoryEntry> searchHistory, bool searchHistoryGroupBySource, ProxySettingState proxySetting, DohSettingState dohSetting, bool blockPrivateNetwork, int searchBookmarkProbePages, double windowWidth, double windowHeight, double windowX, double windowY, ReadSettingState readSetting, String customExportPath, String serverUrl, DownloadTargetMode downloadTargetMode, bool exportIncludeCover, AppLockSettingState appLockSetting, String compatibleVersion, CacheSettingState cacheSetting, ChineseConvertMode chineseConvertMode, BookshelfSettingState bookshelfSetting, FavoriteArtistSettingState favoriteArtistSetting, FavoriteTagSettingState favoriteTagSetting, ComicCardSettingState comicCardSetting, ToastSettingState toastSetting, SwitchToastSettingState switchToastSetting, NotifySettingState notifySetting, FileManagerSettingState fileManagerSetting, DiscoverSettingState discoverSetting, OperationBindingSettingState operationBindingSetting, EInkSettingState eInkSetting, NavigationSettingState navigationSetting, ContextMenuSettingState contextMenuSetting, ComicDetailSettingState comicDetailSetting
});


$SyncSettingStateCopyWith<$Res> get syncSetting;$ProxySettingStateCopyWith<$Res> get proxySetting;$DohSettingStateCopyWith<$Res> get dohSetting;$ReadSettingStateCopyWith<$Res> get readSetting;$AppLockSettingStateCopyWith<$Res> get appLockSetting;$CacheSettingStateCopyWith<$Res> get cacheSetting;$BookshelfSettingStateCopyWith<$Res> get bookshelfSetting;$FavoriteArtistSettingStateCopyWith<$Res> get favoriteArtistSetting;$FavoriteTagSettingStateCopyWith<$Res> get favoriteTagSetting;$ComicCardSettingStateCopyWith<$Res> get comicCardSetting;$ToastSettingStateCopyWith<$Res> get toastSetting;$SwitchToastSettingStateCopyWith<$Res> get switchToastSetting;$NotifySettingStateCopyWith<$Res> get notifySetting;$FileManagerSettingStateCopyWith<$Res> get fileManagerSetting;$DiscoverSettingStateCopyWith<$Res> get discoverSetting;$OperationBindingSettingStateCopyWith<$Res> get operationBindingSetting;$EInkSettingStateCopyWith<$Res> get eInkSetting;$NavigationSettingStateCopyWith<$Res> get navigationSetting;$ContextMenuSettingStateCopyWith<$Res> get contextMenuSetting;$ComicDetailSettingStateCopyWith<$Res> get comicDetailSetting;

}
/// @nodoc
class _$GlobalSettingStateCopyWithImpl<$Res>
    implements $GlobalSettingStateCopyWith<$Res> {
  _$GlobalSettingStateCopyWithImpl(this._self, this._then);

  final GlobalSettingState _self;
  final $Res Function(GlobalSettingState) _then;

/// Create a copy of GlobalSettingState
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? dynamicColor = null,Object? themeMode = null,Object? isAMOLED = null,Object? motionLevel = null,Object? expressiveShapeStyle = null,Object? seedColor = null,Object? tweakcnThemeJson = null,Object? tweakcnThemeEnabled = null,Object? themeInitState = null,Object? locale = null,Object? localeFollowsSystem = null,Object? welcomePageNum = null,Object? showPluginHome = null,Object? showPluginCloudFavorite = null,Object? useLegacyNavigationBar = null,Object? showSearchBookmark = null,Object? showSearchSubscription = null,Object? showScrollbar = freezed,Object? alwaysShowScrollbar = null,Object? settingUpdatedAt = null,Object? syncSetting = null,Object? maskedKeywords = null,Object? maskedCommentKeywords = null,Object? socks5ProxyEnabled = null,Object? socks5Proxy = null,Object? needCleanCache = null,Object? comicChoice = null,Object? disableBika = null,Object? showRestrictedSources = null,Object? enableMemoryDebug = null,Object? blockRustHttpRequests = null,Object? logAddress = null,Object? showLayoutOverflowStripes = null,Object? forceEnableImpeller = null,Object? androidKeepAliveEnabled = null,Object? iosBackgroundKeepAliveEnabled = null,Object? backPressExitEnabled = null,Object? updateAccelerate = null,Object? skipUpdateCheck = null,Object? keepDownloadHistory = null,Object? retryDownloadUntilSuccess = null,Object? downloadConcurrency = null,Object? downloadTaskConcurrency = null,Object? downloadDelayMs = null,Object? downloadAutoRetryCount = null,Object? autoFollowOnCollect = null,Object? autoFavoriteOnDownload = null,Object? writeDownloadMetadataFile = null,Object? promptDownloadOptions = null,Object? autoCloudCollectOnLocalFavorite = null,Object? leftHandModeEnabled = null,Object? clickCoverToStartReading = null,Object? comicInfoInlineReadButton = null,Object? comicInfoRailLiquidGlass = null,Object? startWithWorkspace = null,Object? workspaceDesktopNarrowHostsMobile = null,Object? workspaceMobileHostsDesktop = null,Object? workspaceDesktopHostsMobile = null,Object? workspaceSleepCoveredUi = null,Object? transparentDesktopTitleBar = null,Object? transparentTitleBarFused = null,Object? searchHistory = null,Object? searchHistoryGroupBySource = null,Object? proxySetting = null,Object? dohSetting = null,Object? blockPrivateNetwork = null,Object? searchBookmarkProbePages = null,Object? windowWidth = null,Object? windowHeight = null,Object? windowX = null,Object? windowY = null,Object? readSetting = null,Object? customExportPath = null,Object? serverUrl = null,Object? downloadTargetMode = null,Object? exportIncludeCover = null,Object? appLockSetting = null,Object? compatibleVersion = null,Object? cacheSetting = null,Object? chineseConvertMode = null,Object? bookshelfSetting = null,Object? favoriteArtistSetting = null,Object? favoriteTagSetting = null,Object? comicCardSetting = null,Object? toastSetting = null,Object? switchToastSetting = null,Object? notifySetting = null,Object? fileManagerSetting = null,Object? discoverSetting = null,Object? operationBindingSetting = null,Object? eInkSetting = null,Object? navigationSetting = null,Object? contextMenuSetting = null,Object? comicDetailSetting = null,}) {
  return _then(GlobalSettingState(
dynamicColor: null == dynamicColor ? _self.dynamicColor : dynamicColor // ignore: cast_nullable_to_non_nullable
as bool,themeMode: null == themeMode ? _self.themeMode : themeMode // ignore: cast_nullable_to_non_nullable
as ThemeMode,isAMOLED: null == isAMOLED ? _self.isAMOLED : isAMOLED // ignore: cast_nullable_to_non_nullable
as bool,motionLevel: null == motionLevel ? _self.motionLevel : motionLevel // ignore: cast_nullable_to_non_nullable
as MotionLevel,expressiveShapeStyle: null == expressiveShapeStyle ? _self.expressiveShapeStyle : expressiveShapeStyle // ignore: cast_nullable_to_non_nullable
as ExpressiveShapeStyle,seedColor: null == seedColor ? _self.seedColor : seedColor // ignore: cast_nullable_to_non_nullable
as Color,tweakcnThemeJson: null == tweakcnThemeJson ? _self.tweakcnThemeJson : tweakcnThemeJson // ignore: cast_nullable_to_non_nullable
as String,tweakcnThemeEnabled: null == tweakcnThemeEnabled ? _self.tweakcnThemeEnabled : tweakcnThemeEnabled // ignore: cast_nullable_to_non_nullable
as bool,themeInitState: null == themeInitState ? _self.themeInitState : themeInitState // ignore: cast_nullable_to_non_nullable
as int,locale: null == locale ? _self.locale : locale // ignore: cast_nullable_to_non_nullable
as Locale,localeFollowsSystem: null == localeFollowsSystem ? _self.localeFollowsSystem : localeFollowsSystem // ignore: cast_nullable_to_non_nullable
as bool,welcomePageNum: null == welcomePageNum ? _self.welcomePageNum : welcomePageNum // ignore: cast_nullable_to_non_nullable
as int,showPluginHome: null == showPluginHome ? _self.showPluginHome : showPluginHome // ignore: cast_nullable_to_non_nullable
as bool,showPluginCloudFavorite: null == showPluginCloudFavorite ? _self.showPluginCloudFavorite : showPluginCloudFavorite // ignore: cast_nullable_to_non_nullable
as bool,useLegacyNavigationBar: null == useLegacyNavigationBar ? _self.useLegacyNavigationBar : useLegacyNavigationBar // ignore: cast_nullable_to_non_nullable
as bool,showSearchBookmark: null == showSearchBookmark ? _self.showSearchBookmark : showSearchBookmark // ignore: cast_nullable_to_non_nullable
as bool,showSearchSubscription: null == showSearchSubscription ? _self.showSearchSubscription : showSearchSubscription // ignore: cast_nullable_to_non_nullable
as bool,showScrollbar: freezed == showScrollbar ? _self.showScrollbar : showScrollbar // ignore: cast_nullable_to_non_nullable
as bool?,alwaysShowScrollbar: null == alwaysShowScrollbar ? _self.alwaysShowScrollbar : alwaysShowScrollbar // ignore: cast_nullable_to_non_nullable
as bool,settingUpdatedAt: null == settingUpdatedAt ? _self.settingUpdatedAt : settingUpdatedAt // ignore: cast_nullable_to_non_nullable
as Map<String, int>,syncSetting: null == syncSetting ? _self.syncSetting : syncSetting // ignore: cast_nullable_to_non_nullable
as SyncSettingState,maskedKeywords: null == maskedKeywords ? _self.maskedKeywords : maskedKeywords // ignore: cast_nullable_to_non_nullable
as List<String>,maskedCommentKeywords: null == maskedCommentKeywords ? _self.maskedCommentKeywords : maskedCommentKeywords // ignore: cast_nullable_to_non_nullable
as List<String>,socks5ProxyEnabled: null == socks5ProxyEnabled ? _self.socks5ProxyEnabled : socks5ProxyEnabled // ignore: cast_nullable_to_non_nullable
as bool,socks5Proxy: null == socks5Proxy ? _self.socks5Proxy : socks5Proxy // ignore: cast_nullable_to_non_nullable
as String,needCleanCache: null == needCleanCache ? _self.needCleanCache : needCleanCache // ignore: cast_nullable_to_non_nullable
as bool,comicChoice: null == comicChoice ? _self.comicChoice : comicChoice // ignore: cast_nullable_to_non_nullable
as int,disableBika: null == disableBika ? _self.disableBika : disableBika // ignore: cast_nullable_to_non_nullable
as bool,showRestrictedSources: null == showRestrictedSources ? _self.showRestrictedSources : showRestrictedSources // ignore: cast_nullable_to_non_nullable
as bool,enableMemoryDebug: null == enableMemoryDebug ? _self.enableMemoryDebug : enableMemoryDebug // ignore: cast_nullable_to_non_nullable
as bool,blockRustHttpRequests: null == blockRustHttpRequests ? _self.blockRustHttpRequests : blockRustHttpRequests // ignore: cast_nullable_to_non_nullable
as bool,logAddress: null == logAddress ? _self.logAddress : logAddress // ignore: cast_nullable_to_non_nullable
as String,showLayoutOverflowStripes: null == showLayoutOverflowStripes ? _self.showLayoutOverflowStripes : showLayoutOverflowStripes // ignore: cast_nullable_to_non_nullable
as bool,forceEnableImpeller: null == forceEnableImpeller ? _self.forceEnableImpeller : forceEnableImpeller // ignore: cast_nullable_to_non_nullable
as bool,androidKeepAliveEnabled: null == androidKeepAliveEnabled ? _self.androidKeepAliveEnabled : androidKeepAliveEnabled // ignore: cast_nullable_to_non_nullable
as bool,iosBackgroundKeepAliveEnabled: null == iosBackgroundKeepAliveEnabled ? _self.iosBackgroundKeepAliveEnabled : iosBackgroundKeepAliveEnabled // ignore: cast_nullable_to_non_nullable
as bool,backPressExitEnabled: null == backPressExitEnabled ? _self.backPressExitEnabled : backPressExitEnabled // ignore: cast_nullable_to_non_nullable
as bool,updateAccelerate: null == updateAccelerate ? _self.updateAccelerate : updateAccelerate // ignore: cast_nullable_to_non_nullable
as bool,skipUpdateCheck: null == skipUpdateCheck ? _self.skipUpdateCheck : skipUpdateCheck // ignore: cast_nullable_to_non_nullable
as bool,keepDownloadHistory: null == keepDownloadHistory ? _self.keepDownloadHistory : keepDownloadHistory // ignore: cast_nullable_to_non_nullable
as bool,retryDownloadUntilSuccess: null == retryDownloadUntilSuccess ? _self.retryDownloadUntilSuccess : retryDownloadUntilSuccess // ignore: cast_nullable_to_non_nullable
as bool,downloadConcurrency: null == downloadConcurrency ? _self.downloadConcurrency : downloadConcurrency // ignore: cast_nullable_to_non_nullable
as int,downloadTaskConcurrency: null == downloadTaskConcurrency ? _self.downloadTaskConcurrency : downloadTaskConcurrency // ignore: cast_nullable_to_non_nullable
as int,downloadDelayMs: null == downloadDelayMs ? _self.downloadDelayMs : downloadDelayMs // ignore: cast_nullable_to_non_nullable
as int,downloadAutoRetryCount: null == downloadAutoRetryCount ? _self.downloadAutoRetryCount : downloadAutoRetryCount // ignore: cast_nullable_to_non_nullable
as int,autoFollowOnCollect: null == autoFollowOnCollect ? _self.autoFollowOnCollect : autoFollowOnCollect // ignore: cast_nullable_to_non_nullable
as bool,autoFavoriteOnDownload: null == autoFavoriteOnDownload ? _self.autoFavoriteOnDownload : autoFavoriteOnDownload // ignore: cast_nullable_to_non_nullable
as bool,writeDownloadMetadataFile: null == writeDownloadMetadataFile ? _self.writeDownloadMetadataFile : writeDownloadMetadataFile // ignore: cast_nullable_to_non_nullable
as bool,promptDownloadOptions: null == promptDownloadOptions ? _self.promptDownloadOptions : promptDownloadOptions // ignore: cast_nullable_to_non_nullable
as bool,autoCloudCollectOnLocalFavorite: null == autoCloudCollectOnLocalFavorite ? _self.autoCloudCollectOnLocalFavorite : autoCloudCollectOnLocalFavorite // ignore: cast_nullable_to_non_nullable
as bool,leftHandModeEnabled: null == leftHandModeEnabled ? _self.leftHandModeEnabled : leftHandModeEnabled // ignore: cast_nullable_to_non_nullable
as bool,clickCoverToStartReading: null == clickCoverToStartReading ? _self.clickCoverToStartReading : clickCoverToStartReading // ignore: cast_nullable_to_non_nullable
as bool,comicInfoInlineReadButton: null == comicInfoInlineReadButton ? _self.comicInfoInlineReadButton : comicInfoInlineReadButton // ignore: cast_nullable_to_non_nullable
as bool,comicInfoRailLiquidGlass: null == comicInfoRailLiquidGlass ? _self.comicInfoRailLiquidGlass : comicInfoRailLiquidGlass // ignore: cast_nullable_to_non_nullable
as bool,startWithWorkspace: null == startWithWorkspace ? _self.startWithWorkspace : startWithWorkspace // ignore: cast_nullable_to_non_nullable
as bool,workspaceDesktopNarrowHostsMobile: null == workspaceDesktopNarrowHostsMobile ? _self.workspaceDesktopNarrowHostsMobile : workspaceDesktopNarrowHostsMobile // ignore: cast_nullable_to_non_nullable
as bool,workspaceMobileHostsDesktop: null == workspaceMobileHostsDesktop ? _self.workspaceMobileHostsDesktop : workspaceMobileHostsDesktop // ignore: cast_nullable_to_non_nullable
as bool,workspaceDesktopHostsMobile: null == workspaceDesktopHostsMobile ? _self.workspaceDesktopHostsMobile : workspaceDesktopHostsMobile // ignore: cast_nullable_to_non_nullable
as bool,workspaceSleepCoveredUi: null == workspaceSleepCoveredUi ? _self.workspaceSleepCoveredUi : workspaceSleepCoveredUi // ignore: cast_nullable_to_non_nullable
as bool,transparentDesktopTitleBar: null == transparentDesktopTitleBar ? _self.transparentDesktopTitleBar : transparentDesktopTitleBar // ignore: cast_nullable_to_non_nullable
as bool,transparentTitleBarFused: null == transparentTitleBarFused ? _self.transparentTitleBarFused : transparentTitleBarFused // ignore: cast_nullable_to_non_nullable
as bool,searchHistory: null == searchHistory ? _self.searchHistory : searchHistory // ignore: cast_nullable_to_non_nullable
as List<SearchHistoryEntry>,searchHistoryGroupBySource: null == searchHistoryGroupBySource ? _self.searchHistoryGroupBySource : searchHistoryGroupBySource // ignore: cast_nullable_to_non_nullable
as bool,proxySetting: null == proxySetting ? _self.proxySetting : proxySetting // ignore: cast_nullable_to_non_nullable
as ProxySettingState,dohSetting: null == dohSetting ? _self.dohSetting : dohSetting // ignore: cast_nullable_to_non_nullable
as DohSettingState,blockPrivateNetwork: null == blockPrivateNetwork ? _self.blockPrivateNetwork : blockPrivateNetwork // ignore: cast_nullable_to_non_nullable
as bool,searchBookmarkProbePages: null == searchBookmarkProbePages ? _self.searchBookmarkProbePages : searchBookmarkProbePages // ignore: cast_nullable_to_non_nullable
as int,windowWidth: null == windowWidth ? _self.windowWidth : windowWidth // ignore: cast_nullable_to_non_nullable
as double,windowHeight: null == windowHeight ? _self.windowHeight : windowHeight // ignore: cast_nullable_to_non_nullable
as double,windowX: null == windowX ? _self.windowX : windowX // ignore: cast_nullable_to_non_nullable
as double,windowY: null == windowY ? _self.windowY : windowY // ignore: cast_nullable_to_non_nullable
as double,readSetting: null == readSetting ? _self.readSetting : readSetting // ignore: cast_nullable_to_non_nullable
as ReadSettingState,customExportPath: null == customExportPath ? _self.customExportPath : customExportPath // ignore: cast_nullable_to_non_nullable
as String,serverUrl: null == serverUrl ? _self.serverUrl : serverUrl // ignore: cast_nullable_to_non_nullable
as String,downloadTargetMode: null == downloadTargetMode ? _self.downloadTargetMode : downloadTargetMode // ignore: cast_nullable_to_non_nullable
as DownloadTargetMode,exportIncludeCover: null == exportIncludeCover ? _self.exportIncludeCover : exportIncludeCover // ignore: cast_nullable_to_non_nullable
as bool,appLockSetting: null == appLockSetting ? _self.appLockSetting : appLockSetting // ignore: cast_nullable_to_non_nullable
as AppLockSettingState,compatibleVersion: null == compatibleVersion ? _self.compatibleVersion : compatibleVersion // ignore: cast_nullable_to_non_nullable
as String,cacheSetting: null == cacheSetting ? _self.cacheSetting : cacheSetting // ignore: cast_nullable_to_non_nullable
as CacheSettingState,chineseConvertMode: null == chineseConvertMode ? _self.chineseConvertMode : chineseConvertMode // ignore: cast_nullable_to_non_nullable
as ChineseConvertMode,bookshelfSetting: null == bookshelfSetting ? _self.bookshelfSetting : bookshelfSetting // ignore: cast_nullable_to_non_nullable
as BookshelfSettingState,favoriteArtistSetting: null == favoriteArtistSetting ? _self.favoriteArtistSetting : favoriteArtistSetting // ignore: cast_nullable_to_non_nullable
as FavoriteArtistSettingState,favoriteTagSetting: null == favoriteTagSetting ? _self.favoriteTagSetting : favoriteTagSetting // ignore: cast_nullable_to_non_nullable
as FavoriteTagSettingState,comicCardSetting: null == comicCardSetting ? _self.comicCardSetting : comicCardSetting // ignore: cast_nullable_to_non_nullable
as ComicCardSettingState,toastSetting: null == toastSetting ? _self.toastSetting : toastSetting // ignore: cast_nullable_to_non_nullable
as ToastSettingState,switchToastSetting: null == switchToastSetting ? _self.switchToastSetting : switchToastSetting // ignore: cast_nullable_to_non_nullable
as SwitchToastSettingState,notifySetting: null == notifySetting ? _self.notifySetting : notifySetting // ignore: cast_nullable_to_non_nullable
as NotifySettingState,fileManagerSetting: null == fileManagerSetting ? _self.fileManagerSetting : fileManagerSetting // ignore: cast_nullable_to_non_nullable
as FileManagerSettingState,discoverSetting: null == discoverSetting ? _self.discoverSetting : discoverSetting // ignore: cast_nullable_to_non_nullable
as DiscoverSettingState,operationBindingSetting: null == operationBindingSetting ? _self.operationBindingSetting : operationBindingSetting // ignore: cast_nullable_to_non_nullable
as OperationBindingSettingState,eInkSetting: null == eInkSetting ? _self.eInkSetting : eInkSetting // ignore: cast_nullable_to_non_nullable
as EInkSettingState,navigationSetting: null == navigationSetting ? _self.navigationSetting : navigationSetting // ignore: cast_nullable_to_non_nullable
as NavigationSettingState,contextMenuSetting: null == contextMenuSetting ? _self.contextMenuSetting : contextMenuSetting // ignore: cast_nullable_to_non_nullable
as ContextMenuSettingState,comicDetailSetting: null == comicDetailSetting ? _self.comicDetailSetting : comicDetailSetting // ignore: cast_nullable_to_non_nullable
as ComicDetailSettingState,
  ));
}
/// Create a copy of GlobalSettingState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$SyncSettingStateCopyWith<$Res> get syncSetting {
  
  return $SyncSettingStateCopyWith<$Res>(_self.syncSetting, (value) {
    return _then(_self.copyWith(syncSetting: value));
  });
}/// Create a copy of GlobalSettingState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$ProxySettingStateCopyWith<$Res> get proxySetting {
  
  return $ProxySettingStateCopyWith<$Res>(_self.proxySetting, (value) {
    return _then(_self.copyWith(proxySetting: value));
  });
}/// Create a copy of GlobalSettingState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$DohSettingStateCopyWith<$Res> get dohSetting {
  
  return $DohSettingStateCopyWith<$Res>(_self.dohSetting, (value) {
    return _then(_self.copyWith(dohSetting: value));
  });
}/// Create a copy of GlobalSettingState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$ReadSettingStateCopyWith<$Res> get readSetting {
  
  return $ReadSettingStateCopyWith<$Res>(_self.readSetting, (value) {
    return _then(_self.copyWith(readSetting: value));
  });
}/// Create a copy of GlobalSettingState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$AppLockSettingStateCopyWith<$Res> get appLockSetting {
  
  return $AppLockSettingStateCopyWith<$Res>(_self.appLockSetting, (value) {
    return _then(_self.copyWith(appLockSetting: value));
  });
}/// Create a copy of GlobalSettingState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$CacheSettingStateCopyWith<$Res> get cacheSetting {
  
  return $CacheSettingStateCopyWith<$Res>(_self.cacheSetting, (value) {
    return _then(_self.copyWith(cacheSetting: value));
  });
}/// Create a copy of GlobalSettingState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$BookshelfSettingStateCopyWith<$Res> get bookshelfSetting {
  
  return $BookshelfSettingStateCopyWith<$Res>(_self.bookshelfSetting, (value) {
    return _then(_self.copyWith(bookshelfSetting: value));
  });
}/// Create a copy of GlobalSettingState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$FavoriteArtistSettingStateCopyWith<$Res> get favoriteArtistSetting {
  
  return $FavoriteArtistSettingStateCopyWith<$Res>(_self.favoriteArtistSetting, (value) {
    return _then(_self.copyWith(favoriteArtistSetting: value));
  });
}/// Create a copy of GlobalSettingState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$FavoriteTagSettingStateCopyWith<$Res> get favoriteTagSetting {
  
  return $FavoriteTagSettingStateCopyWith<$Res>(_self.favoriteTagSetting, (value) {
    return _then(_self.copyWith(favoriteTagSetting: value));
  });
}/// Create a copy of GlobalSettingState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$ComicCardSettingStateCopyWith<$Res> get comicCardSetting {
  
  return $ComicCardSettingStateCopyWith<$Res>(_self.comicCardSetting, (value) {
    return _then(_self.copyWith(comicCardSetting: value));
  });
}/// Create a copy of GlobalSettingState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$ToastSettingStateCopyWith<$Res> get toastSetting {
  
  return $ToastSettingStateCopyWith<$Res>(_self.toastSetting, (value) {
    return _then(_self.copyWith(toastSetting: value));
  });
}/// Create a copy of GlobalSettingState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$SwitchToastSettingStateCopyWith<$Res> get switchToastSetting {
  
  return $SwitchToastSettingStateCopyWith<$Res>(_self.switchToastSetting, (value) {
    return _then(_self.copyWith(switchToastSetting: value));
  });
}/// Create a copy of GlobalSettingState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$NotifySettingStateCopyWith<$Res> get notifySetting {
  
  return $NotifySettingStateCopyWith<$Res>(_self.notifySetting, (value) {
    return _then(_self.copyWith(notifySetting: value));
  });
}/// Create a copy of GlobalSettingState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$FileManagerSettingStateCopyWith<$Res> get fileManagerSetting {
  
  return $FileManagerSettingStateCopyWith<$Res>(_self.fileManagerSetting, (value) {
    return _then(_self.copyWith(fileManagerSetting: value));
  });
}/// Create a copy of GlobalSettingState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$DiscoverSettingStateCopyWith<$Res> get discoverSetting {
  
  return $DiscoverSettingStateCopyWith<$Res>(_self.discoverSetting, (value) {
    return _then(_self.copyWith(discoverSetting: value));
  });
}/// Create a copy of GlobalSettingState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$OperationBindingSettingStateCopyWith<$Res> get operationBindingSetting {
  
  return $OperationBindingSettingStateCopyWith<$Res>(_self.operationBindingSetting, (value) {
    return _then(_self.copyWith(operationBindingSetting: value));
  });
}/// Create a copy of GlobalSettingState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$EInkSettingStateCopyWith<$Res> get eInkSetting {
  
  return $EInkSettingStateCopyWith<$Res>(_self.eInkSetting, (value) {
    return _then(_self.copyWith(eInkSetting: value));
  });
}/// Create a copy of GlobalSettingState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$NavigationSettingStateCopyWith<$Res> get navigationSetting {
  
  return $NavigationSettingStateCopyWith<$Res>(_self.navigationSetting, (value) {
    return _then(_self.copyWith(navigationSetting: value));
  });
}/// Create a copy of GlobalSettingState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$ContextMenuSettingStateCopyWith<$Res> get contextMenuSetting {
  
  return $ContextMenuSettingStateCopyWith<$Res>(_self.contextMenuSetting, (value) {
    return _then(_self.copyWith(contextMenuSetting: value));
  });
}/// Create a copy of GlobalSettingState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$ComicDetailSettingStateCopyWith<$Res> get comicDetailSetting {
  
  return $ComicDetailSettingStateCopyWith<$Res>(_self.comicDetailSetting, (value) {
    return _then(_self.copyWith(comicDetailSetting: value));
  });
}
}


/// Adds pattern-matching-related methods to [GlobalSettingState].
extension GlobalSettingStatePatterns on GlobalSettingState {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _GlobalSettingState value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _GlobalSettingState() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _GlobalSettingState value)  $default,){
final _that = this;
switch (_that) {
case _GlobalSettingState():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _GlobalSettingState value)?  $default,){
final _that = this;
switch (_that) {
case _GlobalSettingState() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( bool dynamicColor,  ThemeMode themeMode,  bool isAMOLED,  MotionLevel motionLevel,  ExpressiveShapeStyle expressiveShapeStyle, @ColorConverter()  Color seedColor,  String tweakcnThemeJson,  bool tweakcnThemeEnabled,  int themeInitState, @LocaleConverter()  Locale locale,  bool localeFollowsSystem,  int welcomePageNum,  bool showPluginHome,  bool showPluginCloudFavorite,  bool useLegacyNavigationBar,  bool showSearchBookmark,  bool showSearchSubscription,  bool? showScrollbar,  bool alwaysShowScrollbar,  Map<String, int> settingUpdatedAt,  SyncSettingState syncSetting,  List<String> maskedKeywords,  List<String> maskedCommentKeywords,  bool socks5ProxyEnabled,  String socks5Proxy,  bool needCleanCache,  int comicChoice,  bool disableBika,  bool showRestrictedSources,  bool enableMemoryDebug,  bool blockRustHttpRequests,  String logAddress,  bool showLayoutOverflowStripes,  bool forceEnableImpeller,  bool androidKeepAliveEnabled,  bool iosBackgroundKeepAliveEnabled,  bool backPressExitEnabled,  bool updateAccelerate,  bool skipUpdateCheck,  bool keepDownloadHistory,  bool retryDownloadUntilSuccess,  int downloadConcurrency,  int downloadTaskConcurrency,  int downloadDelayMs,  int downloadAutoRetryCount,  bool autoFollowOnCollect,  bool autoFavoriteOnDownload,  bool writeDownloadMetadataFile,  bool promptDownloadOptions,  bool autoCloudCollectOnLocalFavorite,  bool leftHandModeEnabled,  bool clickCoverToStartReading,  bool comicInfoInlineReadButton,  bool comicInfoRailLiquidGlass,  bool startWithWorkspace,  bool workspaceDesktopNarrowHostsMobile,  bool workspaceMobileHostsDesktop,  bool workspaceDesktopHostsMobile,  bool workspaceSleepCoveredUi,  bool transparentDesktopTitleBar,  bool transparentTitleBarFused, @JsonKey(fromJson: searchHistoryFromJson)  List<SearchHistoryEntry> searchHistory,  bool searchHistoryGroupBySource,  ProxySettingState proxySetting,  DohSettingState dohSetting,  bool blockPrivateNetwork,  int searchBookmarkProbePages,  double windowWidth,  double windowHeight,  double windowX,  double windowY,  ReadSettingState readSetting,  String customExportPath,  String serverUrl,  DownloadTargetMode downloadTargetMode,  bool exportIncludeCover,  AppLockSettingState appLockSetting,  String compatibleVersion,  CacheSettingState cacheSetting,  ChineseConvertMode chineseConvertMode,  BookshelfSettingState bookshelfSetting,  FavoriteArtistSettingState favoriteArtistSetting,  FavoriteTagSettingState favoriteTagSetting,  ComicCardSettingState comicCardSetting,  ToastSettingState toastSetting,  SwitchToastSettingState switchToastSetting,  NotifySettingState notifySetting,  FileManagerSettingState fileManagerSetting,  DiscoverSettingState discoverSetting,  OperationBindingSettingState operationBindingSetting,  EInkSettingState eInkSetting,  NavigationSettingState navigationSetting,  ContextMenuSettingState contextMenuSetting,  ComicDetailSettingState comicDetailSetting)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _GlobalSettingState() when $default != null:
return $default(_that.dynamicColor,_that.themeMode,_that.isAMOLED,_that.motionLevel,_that.expressiveShapeStyle,_that.seedColor,_that.tweakcnThemeJson,_that.tweakcnThemeEnabled,_that.themeInitState,_that.locale,_that.localeFollowsSystem,_that.welcomePageNum,_that.showPluginHome,_that.showPluginCloudFavorite,_that.useLegacyNavigationBar,_that.showSearchBookmark,_that.showSearchSubscription,_that.showScrollbar,_that.alwaysShowScrollbar,_that.settingUpdatedAt,_that.syncSetting,_that.maskedKeywords,_that.maskedCommentKeywords,_that.socks5ProxyEnabled,_that.socks5Proxy,_that.needCleanCache,_that.comicChoice,_that.disableBika,_that.showRestrictedSources,_that.enableMemoryDebug,_that.blockRustHttpRequests,_that.logAddress,_that.showLayoutOverflowStripes,_that.forceEnableImpeller,_that.androidKeepAliveEnabled,_that.iosBackgroundKeepAliveEnabled,_that.backPressExitEnabled,_that.updateAccelerate,_that.skipUpdateCheck,_that.keepDownloadHistory,_that.retryDownloadUntilSuccess,_that.downloadConcurrency,_that.downloadTaskConcurrency,_that.downloadDelayMs,_that.downloadAutoRetryCount,_that.autoFollowOnCollect,_that.autoFavoriteOnDownload,_that.writeDownloadMetadataFile,_that.promptDownloadOptions,_that.autoCloudCollectOnLocalFavorite,_that.leftHandModeEnabled,_that.clickCoverToStartReading,_that.comicInfoInlineReadButton,_that.comicInfoRailLiquidGlass,_that.startWithWorkspace,_that.workspaceDesktopNarrowHostsMobile,_that.workspaceMobileHostsDesktop,_that.workspaceDesktopHostsMobile,_that.workspaceSleepCoveredUi,_that.transparentDesktopTitleBar,_that.transparentTitleBarFused,_that.searchHistory,_that.searchHistoryGroupBySource,_that.proxySetting,_that.dohSetting,_that.blockPrivateNetwork,_that.searchBookmarkProbePages,_that.windowWidth,_that.windowHeight,_that.windowX,_that.windowY,_that.readSetting,_that.customExportPath,_that.serverUrl,_that.downloadTargetMode,_that.exportIncludeCover,_that.appLockSetting,_that.compatibleVersion,_that.cacheSetting,_that.chineseConvertMode,_that.bookshelfSetting,_that.favoriteArtistSetting,_that.favoriteTagSetting,_that.comicCardSetting,_that.toastSetting,_that.switchToastSetting,_that.notifySetting,_that.fileManagerSetting,_that.discoverSetting,_that.operationBindingSetting,_that.eInkSetting,_that.navigationSetting,_that.contextMenuSetting,_that.comicDetailSetting);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( bool dynamicColor,  ThemeMode themeMode,  bool isAMOLED,  MotionLevel motionLevel,  ExpressiveShapeStyle expressiveShapeStyle, @ColorConverter()  Color seedColor,  String tweakcnThemeJson,  bool tweakcnThemeEnabled,  int themeInitState, @LocaleConverter()  Locale locale,  bool localeFollowsSystem,  int welcomePageNum,  bool showPluginHome,  bool showPluginCloudFavorite,  bool useLegacyNavigationBar,  bool showSearchBookmark,  bool showSearchSubscription,  bool? showScrollbar,  bool alwaysShowScrollbar,  Map<String, int> settingUpdatedAt,  SyncSettingState syncSetting,  List<String> maskedKeywords,  List<String> maskedCommentKeywords,  bool socks5ProxyEnabled,  String socks5Proxy,  bool needCleanCache,  int comicChoice,  bool disableBika,  bool showRestrictedSources,  bool enableMemoryDebug,  bool blockRustHttpRequests,  String logAddress,  bool showLayoutOverflowStripes,  bool forceEnableImpeller,  bool androidKeepAliveEnabled,  bool iosBackgroundKeepAliveEnabled,  bool backPressExitEnabled,  bool updateAccelerate,  bool skipUpdateCheck,  bool keepDownloadHistory,  bool retryDownloadUntilSuccess,  int downloadConcurrency,  int downloadTaskConcurrency,  int downloadDelayMs,  int downloadAutoRetryCount,  bool autoFollowOnCollect,  bool autoFavoriteOnDownload,  bool writeDownloadMetadataFile,  bool promptDownloadOptions,  bool autoCloudCollectOnLocalFavorite,  bool leftHandModeEnabled,  bool clickCoverToStartReading,  bool comicInfoInlineReadButton,  bool comicInfoRailLiquidGlass,  bool startWithWorkspace,  bool workspaceDesktopNarrowHostsMobile,  bool workspaceMobileHostsDesktop,  bool workspaceDesktopHostsMobile,  bool workspaceSleepCoveredUi,  bool transparentDesktopTitleBar,  bool transparentTitleBarFused, @JsonKey(fromJson: searchHistoryFromJson)  List<SearchHistoryEntry> searchHistory,  bool searchHistoryGroupBySource,  ProxySettingState proxySetting,  DohSettingState dohSetting,  bool blockPrivateNetwork,  int searchBookmarkProbePages,  double windowWidth,  double windowHeight,  double windowX,  double windowY,  ReadSettingState readSetting,  String customExportPath,  String serverUrl,  DownloadTargetMode downloadTargetMode,  bool exportIncludeCover,  AppLockSettingState appLockSetting,  String compatibleVersion,  CacheSettingState cacheSetting,  ChineseConvertMode chineseConvertMode,  BookshelfSettingState bookshelfSetting,  FavoriteArtistSettingState favoriteArtistSetting,  FavoriteTagSettingState favoriteTagSetting,  ComicCardSettingState comicCardSetting,  ToastSettingState toastSetting,  SwitchToastSettingState switchToastSetting,  NotifySettingState notifySetting,  FileManagerSettingState fileManagerSetting,  DiscoverSettingState discoverSetting,  OperationBindingSettingState operationBindingSetting,  EInkSettingState eInkSetting,  NavigationSettingState navigationSetting,  ContextMenuSettingState contextMenuSetting,  ComicDetailSettingState comicDetailSetting)  $default,) {final _that = this;
switch (_that) {
case _GlobalSettingState():
return $default(_that.dynamicColor,_that.themeMode,_that.isAMOLED,_that.motionLevel,_that.expressiveShapeStyle,_that.seedColor,_that.tweakcnThemeJson,_that.tweakcnThemeEnabled,_that.themeInitState,_that.locale,_that.localeFollowsSystem,_that.welcomePageNum,_that.showPluginHome,_that.showPluginCloudFavorite,_that.useLegacyNavigationBar,_that.showSearchBookmark,_that.showSearchSubscription,_that.showScrollbar,_that.alwaysShowScrollbar,_that.settingUpdatedAt,_that.syncSetting,_that.maskedKeywords,_that.maskedCommentKeywords,_that.socks5ProxyEnabled,_that.socks5Proxy,_that.needCleanCache,_that.comicChoice,_that.disableBika,_that.showRestrictedSources,_that.enableMemoryDebug,_that.blockRustHttpRequests,_that.logAddress,_that.showLayoutOverflowStripes,_that.forceEnableImpeller,_that.androidKeepAliveEnabled,_that.iosBackgroundKeepAliveEnabled,_that.backPressExitEnabled,_that.updateAccelerate,_that.skipUpdateCheck,_that.keepDownloadHistory,_that.retryDownloadUntilSuccess,_that.downloadConcurrency,_that.downloadTaskConcurrency,_that.downloadDelayMs,_that.downloadAutoRetryCount,_that.autoFollowOnCollect,_that.autoFavoriteOnDownload,_that.writeDownloadMetadataFile,_that.promptDownloadOptions,_that.autoCloudCollectOnLocalFavorite,_that.leftHandModeEnabled,_that.clickCoverToStartReading,_that.comicInfoInlineReadButton,_that.comicInfoRailLiquidGlass,_that.startWithWorkspace,_that.workspaceDesktopNarrowHostsMobile,_that.workspaceMobileHostsDesktop,_that.workspaceDesktopHostsMobile,_that.workspaceSleepCoveredUi,_that.transparentDesktopTitleBar,_that.transparentTitleBarFused,_that.searchHistory,_that.searchHistoryGroupBySource,_that.proxySetting,_that.dohSetting,_that.blockPrivateNetwork,_that.searchBookmarkProbePages,_that.windowWidth,_that.windowHeight,_that.windowX,_that.windowY,_that.readSetting,_that.customExportPath,_that.serverUrl,_that.downloadTargetMode,_that.exportIncludeCover,_that.appLockSetting,_that.compatibleVersion,_that.cacheSetting,_that.chineseConvertMode,_that.bookshelfSetting,_that.favoriteArtistSetting,_that.favoriteTagSetting,_that.comicCardSetting,_that.toastSetting,_that.switchToastSetting,_that.notifySetting,_that.fileManagerSetting,_that.discoverSetting,_that.operationBindingSetting,_that.eInkSetting,_that.navigationSetting,_that.contextMenuSetting,_that.comicDetailSetting);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( bool dynamicColor,  ThemeMode themeMode,  bool isAMOLED,  MotionLevel motionLevel,  ExpressiveShapeStyle expressiveShapeStyle, @ColorConverter()  Color seedColor,  String tweakcnThemeJson,  bool tweakcnThemeEnabled,  int themeInitState, @LocaleConverter()  Locale locale,  bool localeFollowsSystem,  int welcomePageNum,  bool showPluginHome,  bool showPluginCloudFavorite,  bool useLegacyNavigationBar,  bool showSearchBookmark,  bool showSearchSubscription,  bool? showScrollbar,  bool alwaysShowScrollbar,  Map<String, int> settingUpdatedAt,  SyncSettingState syncSetting,  List<String> maskedKeywords,  List<String> maskedCommentKeywords,  bool socks5ProxyEnabled,  String socks5Proxy,  bool needCleanCache,  int comicChoice,  bool disableBika,  bool showRestrictedSources,  bool enableMemoryDebug,  bool blockRustHttpRequests,  String logAddress,  bool showLayoutOverflowStripes,  bool forceEnableImpeller,  bool androidKeepAliveEnabled,  bool iosBackgroundKeepAliveEnabled,  bool backPressExitEnabled,  bool updateAccelerate,  bool skipUpdateCheck,  bool keepDownloadHistory,  bool retryDownloadUntilSuccess,  int downloadConcurrency,  int downloadTaskConcurrency,  int downloadDelayMs,  int downloadAutoRetryCount,  bool autoFollowOnCollect,  bool autoFavoriteOnDownload,  bool writeDownloadMetadataFile,  bool promptDownloadOptions,  bool autoCloudCollectOnLocalFavorite,  bool leftHandModeEnabled,  bool clickCoverToStartReading,  bool comicInfoInlineReadButton,  bool comicInfoRailLiquidGlass,  bool startWithWorkspace,  bool workspaceDesktopNarrowHostsMobile,  bool workspaceMobileHostsDesktop,  bool workspaceDesktopHostsMobile,  bool workspaceSleepCoveredUi,  bool transparentDesktopTitleBar,  bool transparentTitleBarFused, @JsonKey(fromJson: searchHistoryFromJson)  List<SearchHistoryEntry> searchHistory,  bool searchHistoryGroupBySource,  ProxySettingState proxySetting,  DohSettingState dohSetting,  bool blockPrivateNetwork,  int searchBookmarkProbePages,  double windowWidth,  double windowHeight,  double windowX,  double windowY,  ReadSettingState readSetting,  String customExportPath,  String serverUrl,  DownloadTargetMode downloadTargetMode,  bool exportIncludeCover,  AppLockSettingState appLockSetting,  String compatibleVersion,  CacheSettingState cacheSetting,  ChineseConvertMode chineseConvertMode,  BookshelfSettingState bookshelfSetting,  FavoriteArtistSettingState favoriteArtistSetting,  FavoriteTagSettingState favoriteTagSetting,  ComicCardSettingState comicCardSetting,  ToastSettingState toastSetting,  SwitchToastSettingState switchToastSetting,  NotifySettingState notifySetting,  FileManagerSettingState fileManagerSetting,  DiscoverSettingState discoverSetting,  OperationBindingSettingState operationBindingSetting,  EInkSettingState eInkSetting,  NavigationSettingState navigationSetting,  ContextMenuSettingState contextMenuSetting,  ComicDetailSettingState comicDetailSetting)?  $default,) {final _that = this;
switch (_that) {
case _GlobalSettingState() when $default != null:
return $default(_that.dynamicColor,_that.themeMode,_that.isAMOLED,_that.motionLevel,_that.expressiveShapeStyle,_that.seedColor,_that.tweakcnThemeJson,_that.tweakcnThemeEnabled,_that.themeInitState,_that.locale,_that.localeFollowsSystem,_that.welcomePageNum,_that.showPluginHome,_that.showPluginCloudFavorite,_that.useLegacyNavigationBar,_that.showSearchBookmark,_that.showSearchSubscription,_that.showScrollbar,_that.alwaysShowScrollbar,_that.settingUpdatedAt,_that.syncSetting,_that.maskedKeywords,_that.maskedCommentKeywords,_that.socks5ProxyEnabled,_that.socks5Proxy,_that.needCleanCache,_that.comicChoice,_that.disableBika,_that.showRestrictedSources,_that.enableMemoryDebug,_that.blockRustHttpRequests,_that.logAddress,_that.showLayoutOverflowStripes,_that.forceEnableImpeller,_that.androidKeepAliveEnabled,_that.iosBackgroundKeepAliveEnabled,_that.backPressExitEnabled,_that.updateAccelerate,_that.skipUpdateCheck,_that.keepDownloadHistory,_that.retryDownloadUntilSuccess,_that.downloadConcurrency,_that.downloadTaskConcurrency,_that.downloadDelayMs,_that.downloadAutoRetryCount,_that.autoFollowOnCollect,_that.autoFavoriteOnDownload,_that.writeDownloadMetadataFile,_that.promptDownloadOptions,_that.autoCloudCollectOnLocalFavorite,_that.leftHandModeEnabled,_that.clickCoverToStartReading,_that.comicInfoInlineReadButton,_that.comicInfoRailLiquidGlass,_that.startWithWorkspace,_that.workspaceDesktopNarrowHostsMobile,_that.workspaceMobileHostsDesktop,_that.workspaceDesktopHostsMobile,_that.workspaceSleepCoveredUi,_that.transparentDesktopTitleBar,_that.transparentTitleBarFused,_that.searchHistory,_that.searchHistoryGroupBySource,_that.proxySetting,_that.dohSetting,_that.blockPrivateNetwork,_that.searchBookmarkProbePages,_that.windowWidth,_that.windowHeight,_that.windowX,_that.windowY,_that.readSetting,_that.customExportPath,_that.serverUrl,_that.downloadTargetMode,_that.exportIncludeCover,_that.appLockSetting,_that.compatibleVersion,_that.cacheSetting,_that.chineseConvertMode,_that.bookshelfSetting,_that.favoriteArtistSetting,_that.favoriteTagSetting,_that.comicCardSetting,_that.toastSetting,_that.switchToastSetting,_that.notifySetting,_that.fileManagerSetting,_that.discoverSetting,_that.operationBindingSetting,_that.eInkSetting,_that.navigationSetting,_that.contextMenuSetting,_that.comicDetailSetting);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _GlobalSettingState with DiagnosticableTreeMixin implements GlobalSettingState {
  const _GlobalSettingState({this.dynamicColor = false, this.themeMode = ThemeMode.system, this.isAMOLED = true, this.motionLevel = MotionLevel.standard, this.expressiveShapeStyle = ExpressiveShapeStyle.expressive, @ColorConverter() this.seedColor = const Color(0xFF9C4B5E), this.tweakcnThemeJson = '', this.tweakcnThemeEnabled = false, this.themeInitState = 0, @LocaleConverter() this.locale = const Locale('zh', 'CN'), this.localeFollowsSystem = true, this.welcomePageNum = 0, this.showPluginHome = true, this.showPluginCloudFavorite = true, this.useLegacyNavigationBar = false, this.showSearchBookmark = true, this.showSearchSubscription = true, this.showScrollbar, this.alwaysShowScrollbar = false,  Map<String, int> settingUpdatedAt = const <String, int>{}, this.syncSetting = const SyncSettingState(),  List<String> maskedKeywords = const [],  List<String> maskedCommentKeywords = const [], this.socks5ProxyEnabled = true, this.socks5Proxy = '', this.needCleanCache = false, this.comicChoice = 1, this.disableBika = false, this.showRestrictedSources = false, this.enableMemoryDebug = false, this.blockRustHttpRequests = false, this.logAddress = '', this.showLayoutOverflowStripes = true, this.forceEnableImpeller = false, this.androidKeepAliveEnabled = false, this.iosBackgroundKeepAliveEnabled = false, this.backPressExitEnabled = false, this.updateAccelerate = true, this.skipUpdateCheck = true, this.keepDownloadHistory = true, this.retryDownloadUntilSuccess = true, this.downloadConcurrency = 3, this.downloadTaskConcurrency = 2, this.downloadDelayMs = 150, this.downloadAutoRetryCount = 3, this.autoFollowOnCollect = false, this.autoFavoriteOnDownload = false, this.writeDownloadMetadataFile = false, this.promptDownloadOptions = false, this.autoCloudCollectOnLocalFavorite = false, this.leftHandModeEnabled = false, this.clickCoverToStartReading = false, this.comicInfoInlineReadButton = true, this.comicInfoRailLiquidGlass = true, this.startWithWorkspace = false, this.workspaceDesktopNarrowHostsMobile = true, this.workspaceMobileHostsDesktop = false, this.workspaceDesktopHostsMobile = false, this.workspaceSleepCoveredUi = true, this.transparentDesktopTitleBar = false, this.transparentTitleBarFused = false, @JsonKey(fromJson: searchHistoryFromJson)  List<SearchHistoryEntry> searchHistory = const [], this.searchHistoryGroupBySource = false, this.proxySetting = const ProxySettingState(), this.dohSetting = const DohSettingState(), this.blockPrivateNetwork = false, this.searchBookmarkProbePages = 3, this.windowWidth = 1280.0, this.windowHeight = 720.0, this.windowX = 0, this.windowY = 0, this.readSetting = const ReadSettingState(), this.customExportPath = '', this.serverUrl = '', this.downloadTargetMode = DownloadTargetMode.local, this.exportIncludeCover = false, this.appLockSetting = const AppLockSettingState(), this.compatibleVersion = "", this.cacheSetting = const CacheSettingState(), this.chineseConvertMode = ChineseConvertMode.off, this.bookshelfSetting = const BookshelfSettingState(), this.favoriteArtistSetting = const FavoriteArtistSettingState(), this.favoriteTagSetting = const FavoriteTagSettingState(), this.comicCardSetting = const ComicCardSettingState(), this.toastSetting = const ToastSettingState(), this.switchToastSetting = const SwitchToastSettingState(), this.notifySetting = const NotifySettingState(), this.fileManagerSetting = const FileManagerSettingState(), this.discoverSetting = const DiscoverSettingState(), this.operationBindingSetting = const OperationBindingSettingState(), this.eInkSetting = const EInkSettingState(), this.navigationSetting = const NavigationSettingState(), this.contextMenuSetting = const ContextMenuSettingState(), this.comicDetailSetting = const ComicDetailSettingState()}): _settingUpdatedAt = settingUpdatedAt,_maskedKeywords = maskedKeywords,_maskedCommentKeywords = maskedCommentKeywords,_searchHistory = searchHistory;
  factory _GlobalSettingState.fromJson(Map<String, dynamic> json) => _$GlobalSettingStateFromJson(json);

@override@JsonKey() final  bool dynamicColor;
@override@JsonKey() final  ThemeMode themeMode;
@override@JsonKey() final  bool isAMOLED;
@override@JsonKey() final  MotionLevel motionLevel;
@override@JsonKey() final  ExpressiveShapeStyle expressiveShapeStyle;
@override@JsonKey()@ColorConverter() final  Color seedColor;
@override@JsonKey() final  String tweakcnThemeJson;
@override@JsonKey() final  bool tweakcnThemeEnabled;
@override@JsonKey() final  int themeInitState;
@override@JsonKey()@LocaleConverter() final  Locale locale;
@override@JsonKey() final  bool localeFollowsSystem;
@override@JsonKey() final  int welcomePageNum;
@override@JsonKey() final  bool showPluginHome;
@override@JsonKey() final  bool showPluginCloudFavorite;
@override@JsonKey() final  bool useLegacyNavigationBar;
@override@JsonKey() final  bool showSearchBookmark;
@override@JsonKey() final  bool showSearchSubscription;
@override final  bool? showScrollbar;
@override@JsonKey() final  bool alwaysShowScrollbar;
/// 每个设置项的最近修改时间（UTC 毫秒时间戳），键为设置 JSON 路径，
/// 例如 `themeMode`、`readSetting.readMode`。只记录改动过的项，未记录
/// 的项在同步时回退到旧版块级时间。
 final  Map<String, int> _settingUpdatedAt;
/// 每个设置项的最近修改时间（UTC 毫秒时间戳），键为设置 JSON 路径，
/// 例如 `themeMode`、`readSetting.readMode`。只记录改动过的项，未记录
/// 的项在同步时回退到旧版块级时间。
@override@JsonKey() Map<String, int> get settingUpdatedAt {
  if (_settingUpdatedAt is EqualUnmodifiableMapView) return _settingUpdatedAt;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_settingUpdatedAt);
}

@override@JsonKey() final  SyncSettingState syncSetting;
 final  List<String> _maskedKeywords;
@override@JsonKey() List<String> get maskedKeywords {
  if (_maskedKeywords is EqualUnmodifiableListView) return _maskedKeywords;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_maskedKeywords);
}

 final  List<String> _maskedCommentKeywords;
@override@JsonKey() List<String> get maskedCommentKeywords {
  if (_maskedCommentKeywords is EqualUnmodifiableListView) return _maskedCommentKeywords;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_maskedCommentKeywords);
}

@override@JsonKey() final  bool socks5ProxyEnabled;
@override@JsonKey() final  String socks5Proxy;
@override@JsonKey() final  bool needCleanCache;
@override@JsonKey() final  int comicChoice;
@override@JsonKey() final  bool disableBika;
@override@JsonKey() final  bool showRestrictedSources;
@override@JsonKey() final  bool enableMemoryDebug;
@override@JsonKey() final  bool blockRustHttpRequests;
@override@JsonKey() final  String logAddress;
@override@JsonKey() final  bool showLayoutOverflowStripes;
@override@JsonKey() final  bool forceEnableImpeller;
@override@JsonKey() final  bool androidKeepAliveEnabled;
@override@JsonKey() final  bool iosBackgroundKeepAliveEnabled;
@override@JsonKey() final  bool backPressExitEnabled;
@override@JsonKey() final  bool updateAccelerate;
@override@JsonKey() final  bool skipUpdateCheck;
@override@JsonKey() final  bool keepDownloadHistory;
@override@JsonKey() final  bool retryDownloadUntilSuccess;
@override@JsonKey() final  int downloadConcurrency;
@override@JsonKey() final  int downloadTaskConcurrency;
@override@JsonKey() final  int downloadDelayMs;
@override@JsonKey() final  int downloadAutoRetryCount;
@override@JsonKey() final  bool autoFollowOnCollect;
@override@JsonKey() final  bool autoFavoriteOnDownload;
@override@JsonKey() final  bool writeDownloadMetadataFile;
@override@JsonKey() final  bool promptDownloadOptions;
@override@JsonKey() final  bool autoCloudCollectOnLocalFavorite;
@override@JsonKey() final  bool leftHandModeEnabled;
@override@JsonKey() final  bool clickCoverToStartReading;
@override@JsonKey() final  bool comicInfoInlineReadButton;
@override@JsonKey() final  bool comicInfoRailLiquidGlass;
@override@JsonKey() final  bool startWithWorkspace;
@override@JsonKey() final  bool workspaceDesktopNarrowHostsMobile;
@override@JsonKey() final  bool workspaceMobileHostsDesktop;
@override@JsonKey() final  bool workspaceDesktopHostsMobile;
@override@JsonKey() final  bool workspaceSleepCoveredUi;
@override@JsonKey() final  bool transparentDesktopTitleBar;
@override@JsonKey() final  bool transparentTitleBarFused;
 final  List<SearchHistoryEntry> _searchHistory;
@override@JsonKey(fromJson: searchHistoryFromJson) List<SearchHistoryEntry> get searchHistory {
  if (_searchHistory is EqualUnmodifiableListView) return _searchHistory;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_searchHistory);
}

@override@JsonKey() final  bool searchHistoryGroupBySource;
@override@JsonKey() final  ProxySettingState proxySetting;
@override@JsonKey() final  DohSettingState dohSetting;
@override@JsonKey() final  bool blockPrivateNetwork;
@override@JsonKey() final  int searchBookmarkProbePages;
@override@JsonKey() final  double windowWidth;
@override@JsonKey() final  double windowHeight;
@override@JsonKey() final  double windowX;
@override@JsonKey() final  double windowY;
@override@JsonKey() final  ReadSettingState readSetting;
@override@JsonKey() final  String customExportPath;
/// 远程下载服务（`breeze-server`）地址；空表示未配置，此时只能本地下载。
@override@JsonKey() final  String serverUrl;
/// 下载落盘目标；[DownloadTargetMode.server] 需要 [serverUrl] 非空。
@override@JsonKey() final  DownloadTargetMode downloadTargetMode;
@override@JsonKey() final  bool exportIncludeCover;
@override@JsonKey() final  AppLockSettingState appLockSetting;
@override@JsonKey() final  String compatibleVersion;
@override@JsonKey() final  CacheSettingState cacheSetting;
@override@JsonKey() final  ChineseConvertMode chineseConvertMode;
@override@JsonKey() final  BookshelfSettingState bookshelfSetting;
@override@JsonKey() final  FavoriteArtistSettingState favoriteArtistSetting;
@override@JsonKey() final  FavoriteTagSettingState favoriteTagSetting;
@override@JsonKey() final  ComicCardSettingState comicCardSetting;
@override@JsonKey() final  ToastSettingState toastSetting;
@override@JsonKey() final  SwitchToastSettingState switchToastSetting;
@override@JsonKey() final  NotifySettingState notifySetting;
@override@JsonKey() final  FileManagerSettingState fileManagerSetting;
@override@JsonKey() final  DiscoverSettingState discoverSetting;
@override@JsonKey() final  OperationBindingSettingState operationBindingSetting;
@override@JsonKey() final  EInkSettingState eInkSetting;
@override@JsonKey() final  NavigationSettingState navigationSetting;
@override@JsonKey() final  ContextMenuSettingState contextMenuSetting;
@override@JsonKey() final  ComicDetailSettingState comicDetailSetting;

/// Create a copy of GlobalSettingState
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$GlobalSettingStateCopyWith<_GlobalSettingState> get copyWith => __$GlobalSettingStateCopyWithImpl<_GlobalSettingState>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$GlobalSettingStateToJson(this, );
}
@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    properties
    ..add(DiagnosticsProperty('type', 'GlobalSettingState'))
    ..add(DiagnosticsProperty('dynamicColor', dynamicColor))..add(DiagnosticsProperty('themeMode', themeMode))..add(DiagnosticsProperty('isAMOLED', isAMOLED))..add(DiagnosticsProperty('motionLevel', motionLevel))..add(DiagnosticsProperty('expressiveShapeStyle', expressiveShapeStyle))..add(DiagnosticsProperty('seedColor', seedColor))..add(DiagnosticsProperty('tweakcnThemeJson', tweakcnThemeJson))..add(DiagnosticsProperty('tweakcnThemeEnabled', tweakcnThemeEnabled))..add(DiagnosticsProperty('themeInitState', themeInitState))..add(DiagnosticsProperty('locale', locale))..add(DiagnosticsProperty('localeFollowsSystem', localeFollowsSystem))..add(DiagnosticsProperty('welcomePageNum', welcomePageNum))..add(DiagnosticsProperty('showPluginHome', showPluginHome))..add(DiagnosticsProperty('showPluginCloudFavorite', showPluginCloudFavorite))..add(DiagnosticsProperty('useLegacyNavigationBar', useLegacyNavigationBar))..add(DiagnosticsProperty('showSearchBookmark', showSearchBookmark))..add(DiagnosticsProperty('showSearchSubscription', showSearchSubscription))..add(DiagnosticsProperty('showScrollbar', showScrollbar))..add(DiagnosticsProperty('alwaysShowScrollbar', alwaysShowScrollbar))..add(DiagnosticsProperty('settingUpdatedAt', settingUpdatedAt))..add(DiagnosticsProperty('syncSetting', syncSetting))..add(DiagnosticsProperty('maskedKeywords', maskedKeywords))..add(DiagnosticsProperty('maskedCommentKeywords', maskedCommentKeywords))..add(DiagnosticsProperty('socks5ProxyEnabled', socks5ProxyEnabled))..add(DiagnosticsProperty('socks5Proxy', socks5Proxy))..add(DiagnosticsProperty('needCleanCache', needCleanCache))..add(DiagnosticsProperty('comicChoice', comicChoice))..add(DiagnosticsProperty('disableBika', disableBika))..add(DiagnosticsProperty('showRestrictedSources', showRestrictedSources))..add(DiagnosticsProperty('enableMemoryDebug', enableMemoryDebug))..add(DiagnosticsProperty('blockRustHttpRequests', blockRustHttpRequests))..add(DiagnosticsProperty('logAddress', logAddress))..add(DiagnosticsProperty('showLayoutOverflowStripes', showLayoutOverflowStripes))..add(DiagnosticsProperty('forceEnableImpeller', forceEnableImpeller))..add(DiagnosticsProperty('androidKeepAliveEnabled', androidKeepAliveEnabled))..add(DiagnosticsProperty('iosBackgroundKeepAliveEnabled', iosBackgroundKeepAliveEnabled))..add(DiagnosticsProperty('backPressExitEnabled', backPressExitEnabled))..add(DiagnosticsProperty('updateAccelerate', updateAccelerate))..add(DiagnosticsProperty('skipUpdateCheck', skipUpdateCheck))..add(DiagnosticsProperty('keepDownloadHistory', keepDownloadHistory))..add(DiagnosticsProperty('retryDownloadUntilSuccess', retryDownloadUntilSuccess))..add(DiagnosticsProperty('downloadConcurrency', downloadConcurrency))..add(DiagnosticsProperty('downloadTaskConcurrency', downloadTaskConcurrency))..add(DiagnosticsProperty('downloadDelayMs', downloadDelayMs))..add(DiagnosticsProperty('downloadAutoRetryCount', downloadAutoRetryCount))..add(DiagnosticsProperty('autoFollowOnCollect', autoFollowOnCollect))..add(DiagnosticsProperty('autoFavoriteOnDownload', autoFavoriteOnDownload))..add(DiagnosticsProperty('writeDownloadMetadataFile', writeDownloadMetadataFile))..add(DiagnosticsProperty('promptDownloadOptions', promptDownloadOptions))..add(DiagnosticsProperty('autoCloudCollectOnLocalFavorite', autoCloudCollectOnLocalFavorite))..add(DiagnosticsProperty('leftHandModeEnabled', leftHandModeEnabled))..add(DiagnosticsProperty('clickCoverToStartReading', clickCoverToStartReading))..add(DiagnosticsProperty('comicInfoInlineReadButton', comicInfoInlineReadButton))..add(DiagnosticsProperty('comicInfoRailLiquidGlass', comicInfoRailLiquidGlass))..add(DiagnosticsProperty('startWithWorkspace', startWithWorkspace))..add(DiagnosticsProperty('workspaceDesktopNarrowHostsMobile', workspaceDesktopNarrowHostsMobile))..add(DiagnosticsProperty('workspaceMobileHostsDesktop', workspaceMobileHostsDesktop))..add(DiagnosticsProperty('workspaceDesktopHostsMobile', workspaceDesktopHostsMobile))..add(DiagnosticsProperty('workspaceSleepCoveredUi', workspaceSleepCoveredUi))..add(DiagnosticsProperty('transparentDesktopTitleBar', transparentDesktopTitleBar))..add(DiagnosticsProperty('transparentTitleBarFused', transparentTitleBarFused))..add(DiagnosticsProperty('searchHistory', searchHistory))..add(DiagnosticsProperty('searchHistoryGroupBySource', searchHistoryGroupBySource))..add(DiagnosticsProperty('proxySetting', proxySetting))..add(DiagnosticsProperty('dohSetting', dohSetting))..add(DiagnosticsProperty('blockPrivateNetwork', blockPrivateNetwork))..add(DiagnosticsProperty('searchBookmarkProbePages', searchBookmarkProbePages))..add(DiagnosticsProperty('windowWidth', windowWidth))..add(DiagnosticsProperty('windowHeight', windowHeight))..add(DiagnosticsProperty('windowX', windowX))..add(DiagnosticsProperty('windowY', windowY))..add(DiagnosticsProperty('readSetting', readSetting))..add(DiagnosticsProperty('customExportPath', customExportPath))..add(DiagnosticsProperty('serverUrl', serverUrl))..add(DiagnosticsProperty('downloadTargetMode', downloadTargetMode))..add(DiagnosticsProperty('exportIncludeCover', exportIncludeCover))..add(DiagnosticsProperty('appLockSetting', appLockSetting))..add(DiagnosticsProperty('compatibleVersion', compatibleVersion))..add(DiagnosticsProperty('cacheSetting', cacheSetting))..add(DiagnosticsProperty('chineseConvertMode', chineseConvertMode))..add(DiagnosticsProperty('bookshelfSetting', bookshelfSetting))..add(DiagnosticsProperty('favoriteArtistSetting', favoriteArtistSetting))..add(DiagnosticsProperty('favoriteTagSetting', favoriteTagSetting))..add(DiagnosticsProperty('comicCardSetting', comicCardSetting))..add(DiagnosticsProperty('toastSetting', toastSetting))..add(DiagnosticsProperty('switchToastSetting', switchToastSetting))..add(DiagnosticsProperty('notifySetting', notifySetting))..add(DiagnosticsProperty('fileManagerSetting', fileManagerSetting))..add(DiagnosticsProperty('discoverSetting', discoverSetting))..add(DiagnosticsProperty('operationBindingSetting', operationBindingSetting))..add(DiagnosticsProperty('eInkSetting', eInkSetting))..add(DiagnosticsProperty('navigationSetting', navigationSetting))..add(DiagnosticsProperty('contextMenuSetting', contextMenuSetting))..add(DiagnosticsProperty('comicDetailSetting', comicDetailSetting));
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _GlobalSettingState&&(identical(other.dynamicColor, dynamicColor) || other.dynamicColor == dynamicColor)&&(identical(other.themeMode, themeMode) || other.themeMode == themeMode)&&(identical(other.isAMOLED, isAMOLED) || other.isAMOLED == isAMOLED)&&(identical(other.motionLevel, motionLevel) || other.motionLevel == motionLevel)&&(identical(other.expressiveShapeStyle, expressiveShapeStyle) || other.expressiveShapeStyle == expressiveShapeStyle)&&(identical(other.seedColor, seedColor) || other.seedColor == seedColor)&&(identical(other.tweakcnThemeJson, tweakcnThemeJson) || other.tweakcnThemeJson == tweakcnThemeJson)&&(identical(other.tweakcnThemeEnabled, tweakcnThemeEnabled) || other.tweakcnThemeEnabled == tweakcnThemeEnabled)&&(identical(other.themeInitState, themeInitState) || other.themeInitState == themeInitState)&&(identical(other.locale, locale) || other.locale == locale)&&(identical(other.localeFollowsSystem, localeFollowsSystem) || other.localeFollowsSystem == localeFollowsSystem)&&(identical(other.welcomePageNum, welcomePageNum) || other.welcomePageNum == welcomePageNum)&&(identical(other.showPluginHome, showPluginHome) || other.showPluginHome == showPluginHome)&&(identical(other.showPluginCloudFavorite, showPluginCloudFavorite) || other.showPluginCloudFavorite == showPluginCloudFavorite)&&(identical(other.useLegacyNavigationBar, useLegacyNavigationBar) || other.useLegacyNavigationBar == useLegacyNavigationBar)&&(identical(other.showSearchBookmark, showSearchBookmark) || other.showSearchBookmark == showSearchBookmark)&&(identical(other.showSearchSubscription, showSearchSubscription) || other.showSearchSubscription == showSearchSubscription)&&(identical(other.showScrollbar, showScrollbar) || other.showScrollbar == showScrollbar)&&(identical(other.alwaysShowScrollbar, alwaysShowScrollbar) || other.alwaysShowScrollbar == alwaysShowScrollbar)&&const DeepCollectionEquality().equals(other.settingUpdatedAt, _settingUpdatedAt)&&(identical(other.syncSetting, syncSetting) || other.syncSetting == syncSetting)&&const DeepCollectionEquality().equals(other.maskedKeywords, _maskedKeywords)&&const DeepCollectionEquality().equals(other.maskedCommentKeywords, _maskedCommentKeywords)&&(identical(other.socks5ProxyEnabled, socks5ProxyEnabled) || other.socks5ProxyEnabled == socks5ProxyEnabled)&&(identical(other.socks5Proxy, socks5Proxy) || other.socks5Proxy == socks5Proxy)&&(identical(other.needCleanCache, needCleanCache) || other.needCleanCache == needCleanCache)&&(identical(other.comicChoice, comicChoice) || other.comicChoice == comicChoice)&&(identical(other.disableBika, disableBika) || other.disableBika == disableBika)&&(identical(other.showRestrictedSources, showRestrictedSources) || other.showRestrictedSources == showRestrictedSources)&&(identical(other.enableMemoryDebug, enableMemoryDebug) || other.enableMemoryDebug == enableMemoryDebug)&&(identical(other.blockRustHttpRequests, blockRustHttpRequests) || other.blockRustHttpRequests == blockRustHttpRequests)&&(identical(other.logAddress, logAddress) || other.logAddress == logAddress)&&(identical(other.showLayoutOverflowStripes, showLayoutOverflowStripes) || other.showLayoutOverflowStripes == showLayoutOverflowStripes)&&(identical(other.forceEnableImpeller, forceEnableImpeller) || other.forceEnableImpeller == forceEnableImpeller)&&(identical(other.androidKeepAliveEnabled, androidKeepAliveEnabled) || other.androidKeepAliveEnabled == androidKeepAliveEnabled)&&(identical(other.iosBackgroundKeepAliveEnabled, iosBackgroundKeepAliveEnabled) || other.iosBackgroundKeepAliveEnabled == iosBackgroundKeepAliveEnabled)&&(identical(other.backPressExitEnabled, backPressExitEnabled) || other.backPressExitEnabled == backPressExitEnabled)&&(identical(other.updateAccelerate, updateAccelerate) || other.updateAccelerate == updateAccelerate)&&(identical(other.skipUpdateCheck, skipUpdateCheck) || other.skipUpdateCheck == skipUpdateCheck)&&(identical(other.keepDownloadHistory, keepDownloadHistory) || other.keepDownloadHistory == keepDownloadHistory)&&(identical(other.retryDownloadUntilSuccess, retryDownloadUntilSuccess) || other.retryDownloadUntilSuccess == retryDownloadUntilSuccess)&&(identical(other.downloadConcurrency, downloadConcurrency) || other.downloadConcurrency == downloadConcurrency)&&(identical(other.downloadTaskConcurrency, downloadTaskConcurrency) || other.downloadTaskConcurrency == downloadTaskConcurrency)&&(identical(other.downloadDelayMs, downloadDelayMs) || other.downloadDelayMs == downloadDelayMs)&&(identical(other.downloadAutoRetryCount, downloadAutoRetryCount) || other.downloadAutoRetryCount == downloadAutoRetryCount)&&(identical(other.autoFollowOnCollect, autoFollowOnCollect) || other.autoFollowOnCollect == autoFollowOnCollect)&&(identical(other.autoFavoriteOnDownload, autoFavoriteOnDownload) || other.autoFavoriteOnDownload == autoFavoriteOnDownload)&&(identical(other.writeDownloadMetadataFile, writeDownloadMetadataFile) || other.writeDownloadMetadataFile == writeDownloadMetadataFile)&&(identical(other.promptDownloadOptions, promptDownloadOptions) || other.promptDownloadOptions == promptDownloadOptions)&&(identical(other.autoCloudCollectOnLocalFavorite, autoCloudCollectOnLocalFavorite) || other.autoCloudCollectOnLocalFavorite == autoCloudCollectOnLocalFavorite)&&(identical(other.leftHandModeEnabled, leftHandModeEnabled) || other.leftHandModeEnabled == leftHandModeEnabled)&&(identical(other.clickCoverToStartReading, clickCoverToStartReading) || other.clickCoverToStartReading == clickCoverToStartReading)&&(identical(other.comicInfoInlineReadButton, comicInfoInlineReadButton) || other.comicInfoInlineReadButton == comicInfoInlineReadButton)&&(identical(other.comicInfoRailLiquidGlass, comicInfoRailLiquidGlass) || other.comicInfoRailLiquidGlass == comicInfoRailLiquidGlass)&&(identical(other.startWithWorkspace, startWithWorkspace) || other.startWithWorkspace == startWithWorkspace)&&(identical(other.workspaceDesktopNarrowHostsMobile, workspaceDesktopNarrowHostsMobile) || other.workspaceDesktopNarrowHostsMobile == workspaceDesktopNarrowHostsMobile)&&(identical(other.workspaceMobileHostsDesktop, workspaceMobileHostsDesktop) || other.workspaceMobileHostsDesktop == workspaceMobileHostsDesktop)&&(identical(other.workspaceDesktopHostsMobile, workspaceDesktopHostsMobile) || other.workspaceDesktopHostsMobile == workspaceDesktopHostsMobile)&&(identical(other.workspaceSleepCoveredUi, workspaceSleepCoveredUi) || other.workspaceSleepCoveredUi == workspaceSleepCoveredUi)&&(identical(other.transparentDesktopTitleBar, transparentDesktopTitleBar) || other.transparentDesktopTitleBar == transparentDesktopTitleBar)&&(identical(other.transparentTitleBarFused, transparentTitleBarFused) || other.transparentTitleBarFused == transparentTitleBarFused)&&const DeepCollectionEquality().equals(other.searchHistory, _searchHistory)&&(identical(other.searchHistoryGroupBySource, searchHistoryGroupBySource) || other.searchHistoryGroupBySource == searchHistoryGroupBySource)&&(identical(other.proxySetting, proxySetting) || other.proxySetting == proxySetting)&&(identical(other.dohSetting, dohSetting) || other.dohSetting == dohSetting)&&(identical(other.blockPrivateNetwork, blockPrivateNetwork) || other.blockPrivateNetwork == blockPrivateNetwork)&&(identical(other.searchBookmarkProbePages, searchBookmarkProbePages) || other.searchBookmarkProbePages == searchBookmarkProbePages)&&(identical(other.windowWidth, windowWidth) || other.windowWidth == windowWidth)&&(identical(other.windowHeight, windowHeight) || other.windowHeight == windowHeight)&&(identical(other.windowX, windowX) || other.windowX == windowX)&&(identical(other.windowY, windowY) || other.windowY == windowY)&&(identical(other.readSetting, readSetting) || other.readSetting == readSetting)&&(identical(other.customExportPath, customExportPath) || other.customExportPath == customExportPath)&&(identical(other.serverUrl, serverUrl) || other.serverUrl == serverUrl)&&(identical(other.downloadTargetMode, downloadTargetMode) || other.downloadTargetMode == downloadTargetMode)&&(identical(other.exportIncludeCover, exportIncludeCover) || other.exportIncludeCover == exportIncludeCover)&&(identical(other.appLockSetting, appLockSetting) || other.appLockSetting == appLockSetting)&&(identical(other.compatibleVersion, compatibleVersion) || other.compatibleVersion == compatibleVersion)&&(identical(other.cacheSetting, cacheSetting) || other.cacheSetting == cacheSetting)&&(identical(other.chineseConvertMode, chineseConvertMode) || other.chineseConvertMode == chineseConvertMode)&&(identical(other.bookshelfSetting, bookshelfSetting) || other.bookshelfSetting == bookshelfSetting)&&(identical(other.favoriteArtistSetting, favoriteArtistSetting) || other.favoriteArtistSetting == favoriteArtistSetting)&&(identical(other.favoriteTagSetting, favoriteTagSetting) || other.favoriteTagSetting == favoriteTagSetting)&&(identical(other.comicCardSetting, comicCardSetting) || other.comicCardSetting == comicCardSetting)&&(identical(other.toastSetting, toastSetting) || other.toastSetting == toastSetting)&&(identical(other.switchToastSetting, switchToastSetting) || other.switchToastSetting == switchToastSetting)&&(identical(other.notifySetting, notifySetting) || other.notifySetting == notifySetting)&&(identical(other.fileManagerSetting, fileManagerSetting) || other.fileManagerSetting == fileManagerSetting)&&(identical(other.discoverSetting, discoverSetting) || other.discoverSetting == discoverSetting)&&(identical(other.operationBindingSetting, operationBindingSetting) || other.operationBindingSetting == operationBindingSetting)&&(identical(other.eInkSetting, eInkSetting) || other.eInkSetting == eInkSetting)&&(identical(other.navigationSetting, navigationSetting) || other.navigationSetting == navigationSetting)&&(identical(other.contextMenuSetting, contextMenuSetting) || other.contextMenuSetting == contextMenuSetting)&&(identical(other.comicDetailSetting, comicDetailSetting) || other.comicDetailSetting == comicDetailSetting));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hashAll([runtimeType,dynamicColor,themeMode,isAMOLED,motionLevel,expressiveShapeStyle,seedColor,tweakcnThemeJson,tweakcnThemeEnabled,themeInitState,locale,localeFollowsSystem,welcomePageNum,showPluginHome,showPluginCloudFavorite,useLegacyNavigationBar,showSearchBookmark,showSearchSubscription,showScrollbar,alwaysShowScrollbar,const DeepCollectionEquality().hash(_settingUpdatedAt),syncSetting,const DeepCollectionEquality().hash(_maskedKeywords),const DeepCollectionEquality().hash(_maskedCommentKeywords),socks5ProxyEnabled,socks5Proxy,needCleanCache,comicChoice,disableBika,showRestrictedSources,enableMemoryDebug,blockRustHttpRequests,logAddress,showLayoutOverflowStripes,forceEnableImpeller,androidKeepAliveEnabled,iosBackgroundKeepAliveEnabled,backPressExitEnabled,updateAccelerate,skipUpdateCheck,keepDownloadHistory,retryDownloadUntilSuccess,downloadConcurrency,downloadTaskConcurrency,downloadDelayMs,downloadAutoRetryCount,autoFollowOnCollect,autoFavoriteOnDownload,writeDownloadMetadataFile,promptDownloadOptions,autoCloudCollectOnLocalFavorite,leftHandModeEnabled,clickCoverToStartReading,comicInfoInlineReadButton,comicInfoRailLiquidGlass,startWithWorkspace,workspaceDesktopNarrowHostsMobile,workspaceMobileHostsDesktop,workspaceDesktopHostsMobile,workspaceSleepCoveredUi,transparentDesktopTitleBar,transparentTitleBarFused,const DeepCollectionEquality().hash(_searchHistory),searchHistoryGroupBySource,proxySetting,dohSetting,blockPrivateNetwork,searchBookmarkProbePages,windowWidth,windowHeight,windowX,windowY,readSetting,customExportPath,serverUrl,downloadTargetMode,exportIncludeCover,appLockSetting,compatibleVersion,cacheSetting,chineseConvertMode,bookshelfSetting,favoriteArtistSetting,favoriteTagSetting,comicCardSetting,toastSetting,switchToastSetting,notifySetting,fileManagerSetting,discoverSetting,operationBindingSetting,eInkSetting,navigationSetting,contextMenuSetting,comicDetailSetting]);
}

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
    return 'GlobalSettingState(dynamicColor: $dynamicColor, themeMode: $themeMode, isAMOLED: $isAMOLED, motionLevel: $motionLevel, expressiveShapeStyle: $expressiveShapeStyle, seedColor: $seedColor, tweakcnThemeJson: $tweakcnThemeJson, tweakcnThemeEnabled: $tweakcnThemeEnabled, themeInitState: $themeInitState, locale: $locale, localeFollowsSystem: $localeFollowsSystem, welcomePageNum: $welcomePageNum, showPluginHome: $showPluginHome, showPluginCloudFavorite: $showPluginCloudFavorite, useLegacyNavigationBar: $useLegacyNavigationBar, showSearchBookmark: $showSearchBookmark, showSearchSubscription: $showSearchSubscription, showScrollbar: $showScrollbar, alwaysShowScrollbar: $alwaysShowScrollbar, settingUpdatedAt: $settingUpdatedAt, syncSetting: $syncSetting, maskedKeywords: $maskedKeywords, maskedCommentKeywords: $maskedCommentKeywords, socks5ProxyEnabled: $socks5ProxyEnabled, socks5Proxy: $socks5Proxy, needCleanCache: $needCleanCache, comicChoice: $comicChoice, disableBika: $disableBika, showRestrictedSources: $showRestrictedSources, enableMemoryDebug: $enableMemoryDebug, blockRustHttpRequests: $blockRustHttpRequests, logAddress: $logAddress, showLayoutOverflowStripes: $showLayoutOverflowStripes, forceEnableImpeller: $forceEnableImpeller, androidKeepAliveEnabled: $androidKeepAliveEnabled, iosBackgroundKeepAliveEnabled: $iosBackgroundKeepAliveEnabled, backPressExitEnabled: $backPressExitEnabled, updateAccelerate: $updateAccelerate, skipUpdateCheck: $skipUpdateCheck, keepDownloadHistory: $keepDownloadHistory, retryDownloadUntilSuccess: $retryDownloadUntilSuccess, downloadConcurrency: $downloadConcurrency, downloadTaskConcurrency: $downloadTaskConcurrency, downloadDelayMs: $downloadDelayMs, downloadAutoRetryCount: $downloadAutoRetryCount, autoFollowOnCollect: $autoFollowOnCollect, autoFavoriteOnDownload: $autoFavoriteOnDownload, writeDownloadMetadataFile: $writeDownloadMetadataFile, promptDownloadOptions: $promptDownloadOptions, autoCloudCollectOnLocalFavorite: $autoCloudCollectOnLocalFavorite, leftHandModeEnabled: $leftHandModeEnabled, clickCoverToStartReading: $clickCoverToStartReading, comicInfoInlineReadButton: $comicInfoInlineReadButton, comicInfoRailLiquidGlass: $comicInfoRailLiquidGlass, startWithWorkspace: $startWithWorkspace, workspaceDesktopNarrowHostsMobile: $workspaceDesktopNarrowHostsMobile, workspaceMobileHostsDesktop: $workspaceMobileHostsDesktop, workspaceDesktopHostsMobile: $workspaceDesktopHostsMobile, workspaceSleepCoveredUi: $workspaceSleepCoveredUi, transparentDesktopTitleBar: $transparentDesktopTitleBar, transparentTitleBarFused: $transparentTitleBarFused, searchHistory: $searchHistory, searchHistoryGroupBySource: $searchHistoryGroupBySource, proxySetting: $proxySetting, dohSetting: $dohSetting, blockPrivateNetwork: $blockPrivateNetwork, searchBookmarkProbePages: $searchBookmarkProbePages, windowWidth: $windowWidth, windowHeight: $windowHeight, windowX: $windowX, windowY: $windowY, readSetting: $readSetting, customExportPath: $customExportPath, serverUrl: $serverUrl, downloadTargetMode: $downloadTargetMode, exportIncludeCover: $exportIncludeCover, appLockSetting: $appLockSetting, compatibleVersion: $compatibleVersion, cacheSetting: $cacheSetting, chineseConvertMode: $chineseConvertMode, bookshelfSetting: $bookshelfSetting, favoriteArtistSetting: $favoriteArtistSetting, favoriteTagSetting: $favoriteTagSetting, comicCardSetting: $comicCardSetting, toastSetting: $toastSetting, switchToastSetting: $switchToastSetting, notifySetting: $notifySetting, fileManagerSetting: $fileManagerSetting, discoverSetting: $discoverSetting, operationBindingSetting: $operationBindingSetting, eInkSetting: $eInkSetting, navigationSetting: $navigationSetting, contextMenuSetting: $contextMenuSetting, comicDetailSetting: $comicDetailSetting)';
}


}

/// @nodoc
abstract mixin class _$GlobalSettingStateCopyWith<$Res> implements $GlobalSettingStateCopyWith<$Res> {
  factory _$GlobalSettingStateCopyWith(_GlobalSettingState value, $Res Function(_GlobalSettingState) _then) = __$GlobalSettingStateCopyWithImpl;
@override @useResult
$Res call({
 bool dynamicColor, ThemeMode themeMode, bool isAMOLED, MotionLevel motionLevel, ExpressiveShapeStyle expressiveShapeStyle,@ColorConverter() Color seedColor, String tweakcnThemeJson, bool tweakcnThemeEnabled, int themeInitState,@LocaleConverter() Locale locale, bool localeFollowsSystem, int welcomePageNum, bool showPluginHome, bool showPluginCloudFavorite, bool useLegacyNavigationBar, bool showSearchBookmark, bool showSearchSubscription, bool? showScrollbar, bool alwaysShowScrollbar, Map<String, int> settingUpdatedAt, SyncSettingState syncSetting, List<String> maskedKeywords, List<String> maskedCommentKeywords, bool socks5ProxyEnabled, String socks5Proxy, bool needCleanCache, int comicChoice, bool disableBika, bool showRestrictedSources, bool enableMemoryDebug, bool blockRustHttpRequests, String logAddress, bool showLayoutOverflowStripes, bool forceEnableImpeller, bool androidKeepAliveEnabled, bool iosBackgroundKeepAliveEnabled, bool backPressExitEnabled, bool updateAccelerate, bool skipUpdateCheck, bool keepDownloadHistory, bool retryDownloadUntilSuccess, int downloadConcurrency, int downloadTaskConcurrency, int downloadDelayMs, int downloadAutoRetryCount, bool autoFollowOnCollect, bool autoFavoriteOnDownload, bool writeDownloadMetadataFile, bool promptDownloadOptions, bool autoCloudCollectOnLocalFavorite, bool leftHandModeEnabled, bool clickCoverToStartReading, bool comicInfoInlineReadButton, bool comicInfoRailLiquidGlass, bool startWithWorkspace, bool workspaceDesktopNarrowHostsMobile, bool workspaceMobileHostsDesktop, bool workspaceDesktopHostsMobile, bool workspaceSleepCoveredUi, bool transparentDesktopTitleBar, bool transparentTitleBarFused,@JsonKey(fromJson: searchHistoryFromJson) List<SearchHistoryEntry> searchHistory, bool searchHistoryGroupBySource, ProxySettingState proxySetting, DohSettingState dohSetting, bool blockPrivateNetwork, int searchBookmarkProbePages, double windowWidth, double windowHeight, double windowX, double windowY, ReadSettingState readSetting, String customExportPath, String serverUrl, DownloadTargetMode downloadTargetMode, bool exportIncludeCover, AppLockSettingState appLockSetting, String compatibleVersion, CacheSettingState cacheSetting, ChineseConvertMode chineseConvertMode, BookshelfSettingState bookshelfSetting, FavoriteArtistSettingState favoriteArtistSetting, FavoriteTagSettingState favoriteTagSetting, ComicCardSettingState comicCardSetting, ToastSettingState toastSetting, SwitchToastSettingState switchToastSetting, NotifySettingState notifySetting, FileManagerSettingState fileManagerSetting, DiscoverSettingState discoverSetting, OperationBindingSettingState operationBindingSetting, EInkSettingState eInkSetting, NavigationSettingState navigationSetting, ContextMenuSettingState contextMenuSetting, ComicDetailSettingState comicDetailSetting
});


@override $SyncSettingStateCopyWith<$Res> get syncSetting;@override $ProxySettingStateCopyWith<$Res> get proxySetting;@override $DohSettingStateCopyWith<$Res> get dohSetting;@override $ReadSettingStateCopyWith<$Res> get readSetting;@override $AppLockSettingStateCopyWith<$Res> get appLockSetting;@override $CacheSettingStateCopyWith<$Res> get cacheSetting;@override $BookshelfSettingStateCopyWith<$Res> get bookshelfSetting;@override $FavoriteArtistSettingStateCopyWith<$Res> get favoriteArtistSetting;@override $FavoriteTagSettingStateCopyWith<$Res> get favoriteTagSetting;@override $ComicCardSettingStateCopyWith<$Res> get comicCardSetting;@override $ToastSettingStateCopyWith<$Res> get toastSetting;@override $SwitchToastSettingStateCopyWith<$Res> get switchToastSetting;@override $NotifySettingStateCopyWith<$Res> get notifySetting;@override $FileManagerSettingStateCopyWith<$Res> get fileManagerSetting;@override $DiscoverSettingStateCopyWith<$Res> get discoverSetting;@override $OperationBindingSettingStateCopyWith<$Res> get operationBindingSetting;@override $EInkSettingStateCopyWith<$Res> get eInkSetting;@override $NavigationSettingStateCopyWith<$Res> get navigationSetting;@override $ContextMenuSettingStateCopyWith<$Res> get contextMenuSetting;@override $ComicDetailSettingStateCopyWith<$Res> get comicDetailSetting;

}
/// @nodoc
class __$GlobalSettingStateCopyWithImpl<$Res>
    implements _$GlobalSettingStateCopyWith<$Res> {
  __$GlobalSettingStateCopyWithImpl(this._self, this._then);

  final _GlobalSettingState _self;
  final $Res Function(_GlobalSettingState) _then;

/// Create a copy of GlobalSettingState
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? dynamicColor = null,Object? themeMode = null,Object? isAMOLED = null,Object? motionLevel = null,Object? expressiveShapeStyle = null,Object? seedColor = null,Object? tweakcnThemeJson = null,Object? tweakcnThemeEnabled = null,Object? themeInitState = null,Object? locale = null,Object? localeFollowsSystem = null,Object? welcomePageNum = null,Object? showPluginHome = null,Object? showPluginCloudFavorite = null,Object? useLegacyNavigationBar = null,Object? showSearchBookmark = null,Object? showSearchSubscription = null,Object? showScrollbar = freezed,Object? alwaysShowScrollbar = null,Object? settingUpdatedAt = null,Object? syncSetting = null,Object? maskedKeywords = null,Object? maskedCommentKeywords = null,Object? socks5ProxyEnabled = null,Object? socks5Proxy = null,Object? needCleanCache = null,Object? comicChoice = null,Object? disableBika = null,Object? showRestrictedSources = null,Object? enableMemoryDebug = null,Object? blockRustHttpRequests = null,Object? logAddress = null,Object? showLayoutOverflowStripes = null,Object? forceEnableImpeller = null,Object? androidKeepAliveEnabled = null,Object? iosBackgroundKeepAliveEnabled = null,Object? backPressExitEnabled = null,Object? updateAccelerate = null,Object? skipUpdateCheck = null,Object? keepDownloadHistory = null,Object? retryDownloadUntilSuccess = null,Object? downloadConcurrency = null,Object? downloadTaskConcurrency = null,Object? downloadDelayMs = null,Object? downloadAutoRetryCount = null,Object? autoFollowOnCollect = null,Object? autoFavoriteOnDownload = null,Object? writeDownloadMetadataFile = null,Object? promptDownloadOptions = null,Object? autoCloudCollectOnLocalFavorite = null,Object? leftHandModeEnabled = null,Object? clickCoverToStartReading = null,Object? comicInfoInlineReadButton = null,Object? comicInfoRailLiquidGlass = null,Object? startWithWorkspace = null,Object? workspaceDesktopNarrowHostsMobile = null,Object? workspaceMobileHostsDesktop = null,Object? workspaceDesktopHostsMobile = null,Object? workspaceSleepCoveredUi = null,Object? transparentDesktopTitleBar = null,Object? transparentTitleBarFused = null,Object? searchHistory = null,Object? searchHistoryGroupBySource = null,Object? proxySetting = null,Object? dohSetting = null,Object? blockPrivateNetwork = null,Object? searchBookmarkProbePages = null,Object? windowWidth = null,Object? windowHeight = null,Object? windowX = null,Object? windowY = null,Object? readSetting = null,Object? customExportPath = null,Object? serverUrl = null,Object? downloadTargetMode = null,Object? exportIncludeCover = null,Object? appLockSetting = null,Object? compatibleVersion = null,Object? cacheSetting = null,Object? chineseConvertMode = null,Object? bookshelfSetting = null,Object? favoriteArtistSetting = null,Object? favoriteTagSetting = null,Object? comicCardSetting = null,Object? toastSetting = null,Object? switchToastSetting = null,Object? notifySetting = null,Object? fileManagerSetting = null,Object? discoverSetting = null,Object? operationBindingSetting = null,Object? eInkSetting = null,Object? navigationSetting = null,Object? contextMenuSetting = null,Object? comicDetailSetting = null,}) {
  return _then(_GlobalSettingState(
dynamicColor: null == dynamicColor ? _self.dynamicColor : dynamicColor // ignore: cast_nullable_to_non_nullable
as bool,themeMode: null == themeMode ? _self.themeMode : themeMode // ignore: cast_nullable_to_non_nullable
as ThemeMode,isAMOLED: null == isAMOLED ? _self.isAMOLED : isAMOLED // ignore: cast_nullable_to_non_nullable
as bool,motionLevel: null == motionLevel ? _self.motionLevel : motionLevel // ignore: cast_nullable_to_non_nullable
as MotionLevel,expressiveShapeStyle: null == expressiveShapeStyle ? _self.expressiveShapeStyle : expressiveShapeStyle // ignore: cast_nullable_to_non_nullable
as ExpressiveShapeStyle,seedColor: null == seedColor ? _self.seedColor : seedColor // ignore: cast_nullable_to_non_nullable
as Color,tweakcnThemeJson: null == tweakcnThemeJson ? _self.tweakcnThemeJson : tweakcnThemeJson // ignore: cast_nullable_to_non_nullable
as String,tweakcnThemeEnabled: null == tweakcnThemeEnabled ? _self.tweakcnThemeEnabled : tweakcnThemeEnabled // ignore: cast_nullable_to_non_nullable
as bool,themeInitState: null == themeInitState ? _self.themeInitState : themeInitState // ignore: cast_nullable_to_non_nullable
as int,locale: null == locale ? _self.locale : locale // ignore: cast_nullable_to_non_nullable
as Locale,localeFollowsSystem: null == localeFollowsSystem ? _self.localeFollowsSystem : localeFollowsSystem // ignore: cast_nullable_to_non_nullable
as bool,welcomePageNum: null == welcomePageNum ? _self.welcomePageNum : welcomePageNum // ignore: cast_nullable_to_non_nullable
as int,showPluginHome: null == showPluginHome ? _self.showPluginHome : showPluginHome // ignore: cast_nullable_to_non_nullable
as bool,showPluginCloudFavorite: null == showPluginCloudFavorite ? _self.showPluginCloudFavorite : showPluginCloudFavorite // ignore: cast_nullable_to_non_nullable
as bool,useLegacyNavigationBar: null == useLegacyNavigationBar ? _self.useLegacyNavigationBar : useLegacyNavigationBar // ignore: cast_nullable_to_non_nullable
as bool,showSearchBookmark: null == showSearchBookmark ? _self.showSearchBookmark : showSearchBookmark // ignore: cast_nullable_to_non_nullable
as bool,showSearchSubscription: null == showSearchSubscription ? _self.showSearchSubscription : showSearchSubscription // ignore: cast_nullable_to_non_nullable
as bool,showScrollbar: freezed == showScrollbar ? _self.showScrollbar : showScrollbar // ignore: cast_nullable_to_non_nullable
as bool?,alwaysShowScrollbar: null == alwaysShowScrollbar ? _self.alwaysShowScrollbar : alwaysShowScrollbar // ignore: cast_nullable_to_non_nullable
as bool,settingUpdatedAt: null == settingUpdatedAt ? _self._settingUpdatedAt : settingUpdatedAt // ignore: cast_nullable_to_non_nullable
as Map<String, int>,syncSetting: null == syncSetting ? _self.syncSetting : syncSetting // ignore: cast_nullable_to_non_nullable
as SyncSettingState,maskedKeywords: null == maskedKeywords ? _self._maskedKeywords : maskedKeywords // ignore: cast_nullable_to_non_nullable
as List<String>,maskedCommentKeywords: null == maskedCommentKeywords ? _self._maskedCommentKeywords : maskedCommentKeywords // ignore: cast_nullable_to_non_nullable
as List<String>,socks5ProxyEnabled: null == socks5ProxyEnabled ? _self.socks5ProxyEnabled : socks5ProxyEnabled // ignore: cast_nullable_to_non_nullable
as bool,socks5Proxy: null == socks5Proxy ? _self.socks5Proxy : socks5Proxy // ignore: cast_nullable_to_non_nullable
as String,needCleanCache: null == needCleanCache ? _self.needCleanCache : needCleanCache // ignore: cast_nullable_to_non_nullable
as bool,comicChoice: null == comicChoice ? _self.comicChoice : comicChoice // ignore: cast_nullable_to_non_nullable
as int,disableBika: null == disableBika ? _self.disableBika : disableBika // ignore: cast_nullable_to_non_nullable
as bool,showRestrictedSources: null == showRestrictedSources ? _self.showRestrictedSources : showRestrictedSources // ignore: cast_nullable_to_non_nullable
as bool,enableMemoryDebug: null == enableMemoryDebug ? _self.enableMemoryDebug : enableMemoryDebug // ignore: cast_nullable_to_non_nullable
as bool,blockRustHttpRequests: null == blockRustHttpRequests ? _self.blockRustHttpRequests : blockRustHttpRequests // ignore: cast_nullable_to_non_nullable
as bool,logAddress: null == logAddress ? _self.logAddress : logAddress // ignore: cast_nullable_to_non_nullable
as String,showLayoutOverflowStripes: null == showLayoutOverflowStripes ? _self.showLayoutOverflowStripes : showLayoutOverflowStripes // ignore: cast_nullable_to_non_nullable
as bool,forceEnableImpeller: null == forceEnableImpeller ? _self.forceEnableImpeller : forceEnableImpeller // ignore: cast_nullable_to_non_nullable
as bool,androidKeepAliveEnabled: null == androidKeepAliveEnabled ? _self.androidKeepAliveEnabled : androidKeepAliveEnabled // ignore: cast_nullable_to_non_nullable
as bool,iosBackgroundKeepAliveEnabled: null == iosBackgroundKeepAliveEnabled ? _self.iosBackgroundKeepAliveEnabled : iosBackgroundKeepAliveEnabled // ignore: cast_nullable_to_non_nullable
as bool,backPressExitEnabled: null == backPressExitEnabled ? _self.backPressExitEnabled : backPressExitEnabled // ignore: cast_nullable_to_non_nullable
as bool,updateAccelerate: null == updateAccelerate ? _self.updateAccelerate : updateAccelerate // ignore: cast_nullable_to_non_nullable
as bool,skipUpdateCheck: null == skipUpdateCheck ? _self.skipUpdateCheck : skipUpdateCheck // ignore: cast_nullable_to_non_nullable
as bool,keepDownloadHistory: null == keepDownloadHistory ? _self.keepDownloadHistory : keepDownloadHistory // ignore: cast_nullable_to_non_nullable
as bool,retryDownloadUntilSuccess: null == retryDownloadUntilSuccess ? _self.retryDownloadUntilSuccess : retryDownloadUntilSuccess // ignore: cast_nullable_to_non_nullable
as bool,downloadConcurrency: null == downloadConcurrency ? _self.downloadConcurrency : downloadConcurrency // ignore: cast_nullable_to_non_nullable
as int,downloadTaskConcurrency: null == downloadTaskConcurrency ? _self.downloadTaskConcurrency : downloadTaskConcurrency // ignore: cast_nullable_to_non_nullable
as int,downloadDelayMs: null == downloadDelayMs ? _self.downloadDelayMs : downloadDelayMs // ignore: cast_nullable_to_non_nullable
as int,downloadAutoRetryCount: null == downloadAutoRetryCount ? _self.downloadAutoRetryCount : downloadAutoRetryCount // ignore: cast_nullable_to_non_nullable
as int,autoFollowOnCollect: null == autoFollowOnCollect ? _self.autoFollowOnCollect : autoFollowOnCollect // ignore: cast_nullable_to_non_nullable
as bool,autoFavoriteOnDownload: null == autoFavoriteOnDownload ? _self.autoFavoriteOnDownload : autoFavoriteOnDownload // ignore: cast_nullable_to_non_nullable
as bool,writeDownloadMetadataFile: null == writeDownloadMetadataFile ? _self.writeDownloadMetadataFile : writeDownloadMetadataFile // ignore: cast_nullable_to_non_nullable
as bool,promptDownloadOptions: null == promptDownloadOptions ? _self.promptDownloadOptions : promptDownloadOptions // ignore: cast_nullable_to_non_nullable
as bool,autoCloudCollectOnLocalFavorite: null == autoCloudCollectOnLocalFavorite ? _self.autoCloudCollectOnLocalFavorite : autoCloudCollectOnLocalFavorite // ignore: cast_nullable_to_non_nullable
as bool,leftHandModeEnabled: null == leftHandModeEnabled ? _self.leftHandModeEnabled : leftHandModeEnabled // ignore: cast_nullable_to_non_nullable
as bool,clickCoverToStartReading: null == clickCoverToStartReading ? _self.clickCoverToStartReading : clickCoverToStartReading // ignore: cast_nullable_to_non_nullable
as bool,comicInfoInlineReadButton: null == comicInfoInlineReadButton ? _self.comicInfoInlineReadButton : comicInfoInlineReadButton // ignore: cast_nullable_to_non_nullable
as bool,comicInfoRailLiquidGlass: null == comicInfoRailLiquidGlass ? _self.comicInfoRailLiquidGlass : comicInfoRailLiquidGlass // ignore: cast_nullable_to_non_nullable
as bool,startWithWorkspace: null == startWithWorkspace ? _self.startWithWorkspace : startWithWorkspace // ignore: cast_nullable_to_non_nullable
as bool,workspaceDesktopNarrowHostsMobile: null == workspaceDesktopNarrowHostsMobile ? _self.workspaceDesktopNarrowHostsMobile : workspaceDesktopNarrowHostsMobile // ignore: cast_nullable_to_non_nullable
as bool,workspaceMobileHostsDesktop: null == workspaceMobileHostsDesktop ? _self.workspaceMobileHostsDesktop : workspaceMobileHostsDesktop // ignore: cast_nullable_to_non_nullable
as bool,workspaceDesktopHostsMobile: null == workspaceDesktopHostsMobile ? _self.workspaceDesktopHostsMobile : workspaceDesktopHostsMobile // ignore: cast_nullable_to_non_nullable
as bool,workspaceSleepCoveredUi: null == workspaceSleepCoveredUi ? _self.workspaceSleepCoveredUi : workspaceSleepCoveredUi // ignore: cast_nullable_to_non_nullable
as bool,transparentDesktopTitleBar: null == transparentDesktopTitleBar ? _self.transparentDesktopTitleBar : transparentDesktopTitleBar // ignore: cast_nullable_to_non_nullable
as bool,transparentTitleBarFused: null == transparentTitleBarFused ? _self.transparentTitleBarFused : transparentTitleBarFused // ignore: cast_nullable_to_non_nullable
as bool,searchHistory: null == searchHistory ? _self._searchHistory : searchHistory // ignore: cast_nullable_to_non_nullable
as List<SearchHistoryEntry>,searchHistoryGroupBySource: null == searchHistoryGroupBySource ? _self.searchHistoryGroupBySource : searchHistoryGroupBySource // ignore: cast_nullable_to_non_nullable
as bool,proxySetting: null == proxySetting ? _self.proxySetting : proxySetting // ignore: cast_nullable_to_non_nullable
as ProxySettingState,dohSetting: null == dohSetting ? _self.dohSetting : dohSetting // ignore: cast_nullable_to_non_nullable
as DohSettingState,blockPrivateNetwork: null == blockPrivateNetwork ? _self.blockPrivateNetwork : blockPrivateNetwork // ignore: cast_nullable_to_non_nullable
as bool,searchBookmarkProbePages: null == searchBookmarkProbePages ? _self.searchBookmarkProbePages : searchBookmarkProbePages // ignore: cast_nullable_to_non_nullable
as int,windowWidth: null == windowWidth ? _self.windowWidth : windowWidth // ignore: cast_nullable_to_non_nullable
as double,windowHeight: null == windowHeight ? _self.windowHeight : windowHeight // ignore: cast_nullable_to_non_nullable
as double,windowX: null == windowX ? _self.windowX : windowX // ignore: cast_nullable_to_non_nullable
as double,windowY: null == windowY ? _self.windowY : windowY // ignore: cast_nullable_to_non_nullable
as double,readSetting: null == readSetting ? _self.readSetting : readSetting // ignore: cast_nullable_to_non_nullable
as ReadSettingState,customExportPath: null == customExportPath ? _self.customExportPath : customExportPath // ignore: cast_nullable_to_non_nullable
as String,serverUrl: null == serverUrl ? _self.serverUrl : serverUrl // ignore: cast_nullable_to_non_nullable
as String,downloadTargetMode: null == downloadTargetMode ? _self.downloadTargetMode : downloadTargetMode // ignore: cast_nullable_to_non_nullable
as DownloadTargetMode,exportIncludeCover: null == exportIncludeCover ? _self.exportIncludeCover : exportIncludeCover // ignore: cast_nullable_to_non_nullable
as bool,appLockSetting: null == appLockSetting ? _self.appLockSetting : appLockSetting // ignore: cast_nullable_to_non_nullable
as AppLockSettingState,compatibleVersion: null == compatibleVersion ? _self.compatibleVersion : compatibleVersion // ignore: cast_nullable_to_non_nullable
as String,cacheSetting: null == cacheSetting ? _self.cacheSetting : cacheSetting // ignore: cast_nullable_to_non_nullable
as CacheSettingState,chineseConvertMode: null == chineseConvertMode ? _self.chineseConvertMode : chineseConvertMode // ignore: cast_nullable_to_non_nullable
as ChineseConvertMode,bookshelfSetting: null == bookshelfSetting ? _self.bookshelfSetting : bookshelfSetting // ignore: cast_nullable_to_non_nullable
as BookshelfSettingState,favoriteArtistSetting: null == favoriteArtistSetting ? _self.favoriteArtistSetting : favoriteArtistSetting // ignore: cast_nullable_to_non_nullable
as FavoriteArtistSettingState,favoriteTagSetting: null == favoriteTagSetting ? _self.favoriteTagSetting : favoriteTagSetting // ignore: cast_nullable_to_non_nullable
as FavoriteTagSettingState,comicCardSetting: null == comicCardSetting ? _self.comicCardSetting : comicCardSetting // ignore: cast_nullable_to_non_nullable
as ComicCardSettingState,toastSetting: null == toastSetting ? _self.toastSetting : toastSetting // ignore: cast_nullable_to_non_nullable
as ToastSettingState,switchToastSetting: null == switchToastSetting ? _self.switchToastSetting : switchToastSetting // ignore: cast_nullable_to_non_nullable
as SwitchToastSettingState,notifySetting: null == notifySetting ? _self.notifySetting : notifySetting // ignore: cast_nullable_to_non_nullable
as NotifySettingState,fileManagerSetting: null == fileManagerSetting ? _self.fileManagerSetting : fileManagerSetting // ignore: cast_nullable_to_non_nullable
as FileManagerSettingState,discoverSetting: null == discoverSetting ? _self.discoverSetting : discoverSetting // ignore: cast_nullable_to_non_nullable
as DiscoverSettingState,operationBindingSetting: null == operationBindingSetting ? _self.operationBindingSetting : operationBindingSetting // ignore: cast_nullable_to_non_nullable
as OperationBindingSettingState,eInkSetting: null == eInkSetting ? _self.eInkSetting : eInkSetting // ignore: cast_nullable_to_non_nullable
as EInkSettingState,navigationSetting: null == navigationSetting ? _self.navigationSetting : navigationSetting // ignore: cast_nullable_to_non_nullable
as NavigationSettingState,contextMenuSetting: null == contextMenuSetting ? _self.contextMenuSetting : contextMenuSetting // ignore: cast_nullable_to_non_nullable
as ContextMenuSettingState,comicDetailSetting: null == comicDetailSetting ? _self.comicDetailSetting : comicDetailSetting // ignore: cast_nullable_to_non_nullable
as ComicDetailSettingState,
  ));
}

/// Create a copy of GlobalSettingState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$SyncSettingStateCopyWith<$Res> get syncSetting {
  
  return $SyncSettingStateCopyWith<$Res>(_self.syncSetting, (value) {
    return _then(_self.copyWith(syncSetting: value));
  });
}/// Create a copy of GlobalSettingState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$ProxySettingStateCopyWith<$Res> get proxySetting {
  
  return $ProxySettingStateCopyWith<$Res>(_self.proxySetting, (value) {
    return _then(_self.copyWith(proxySetting: value));
  });
}/// Create a copy of GlobalSettingState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$DohSettingStateCopyWith<$Res> get dohSetting {
  
  return $DohSettingStateCopyWith<$Res>(_self.dohSetting, (value) {
    return _then(_self.copyWith(dohSetting: value));
  });
}/// Create a copy of GlobalSettingState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$ReadSettingStateCopyWith<$Res> get readSetting {
  
  return $ReadSettingStateCopyWith<$Res>(_self.readSetting, (value) {
    return _then(_self.copyWith(readSetting: value));
  });
}/// Create a copy of GlobalSettingState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$AppLockSettingStateCopyWith<$Res> get appLockSetting {
  
  return $AppLockSettingStateCopyWith<$Res>(_self.appLockSetting, (value) {
    return _then(_self.copyWith(appLockSetting: value));
  });
}/// Create a copy of GlobalSettingState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$CacheSettingStateCopyWith<$Res> get cacheSetting {
  
  return $CacheSettingStateCopyWith<$Res>(_self.cacheSetting, (value) {
    return _then(_self.copyWith(cacheSetting: value));
  });
}/// Create a copy of GlobalSettingState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$BookshelfSettingStateCopyWith<$Res> get bookshelfSetting {
  
  return $BookshelfSettingStateCopyWith<$Res>(_self.bookshelfSetting, (value) {
    return _then(_self.copyWith(bookshelfSetting: value));
  });
}/// Create a copy of GlobalSettingState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$FavoriteArtistSettingStateCopyWith<$Res> get favoriteArtistSetting {
  
  return $FavoriteArtistSettingStateCopyWith<$Res>(_self.favoriteArtistSetting, (value) {
    return _then(_self.copyWith(favoriteArtistSetting: value));
  });
}/// Create a copy of GlobalSettingState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$FavoriteTagSettingStateCopyWith<$Res> get favoriteTagSetting {
  
  return $FavoriteTagSettingStateCopyWith<$Res>(_self.favoriteTagSetting, (value) {
    return _then(_self.copyWith(favoriteTagSetting: value));
  });
}/// Create a copy of GlobalSettingState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$ComicCardSettingStateCopyWith<$Res> get comicCardSetting {
  
  return $ComicCardSettingStateCopyWith<$Res>(_self.comicCardSetting, (value) {
    return _then(_self.copyWith(comicCardSetting: value));
  });
}/// Create a copy of GlobalSettingState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$ToastSettingStateCopyWith<$Res> get toastSetting {
  
  return $ToastSettingStateCopyWith<$Res>(_self.toastSetting, (value) {
    return _then(_self.copyWith(toastSetting: value));
  });
}/// Create a copy of GlobalSettingState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$SwitchToastSettingStateCopyWith<$Res> get switchToastSetting {
  
  return $SwitchToastSettingStateCopyWith<$Res>(_self.switchToastSetting, (value) {
    return _then(_self.copyWith(switchToastSetting: value));
  });
}/// Create a copy of GlobalSettingState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$NotifySettingStateCopyWith<$Res> get notifySetting {
  
  return $NotifySettingStateCopyWith<$Res>(_self.notifySetting, (value) {
    return _then(_self.copyWith(notifySetting: value));
  });
}/// Create a copy of GlobalSettingState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$FileManagerSettingStateCopyWith<$Res> get fileManagerSetting {
  
  return $FileManagerSettingStateCopyWith<$Res>(_self.fileManagerSetting, (value) {
    return _then(_self.copyWith(fileManagerSetting: value));
  });
}/// Create a copy of GlobalSettingState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$DiscoverSettingStateCopyWith<$Res> get discoverSetting {
  
  return $DiscoverSettingStateCopyWith<$Res>(_self.discoverSetting, (value) {
    return _then(_self.copyWith(discoverSetting: value));
  });
}/// Create a copy of GlobalSettingState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$OperationBindingSettingStateCopyWith<$Res> get operationBindingSetting {
  
  return $OperationBindingSettingStateCopyWith<$Res>(_self.operationBindingSetting, (value) {
    return _then(_self.copyWith(operationBindingSetting: value));
  });
}/// Create a copy of GlobalSettingState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$EInkSettingStateCopyWith<$Res> get eInkSetting {
  
  return $EInkSettingStateCopyWith<$Res>(_self.eInkSetting, (value) {
    return _then(_self.copyWith(eInkSetting: value));
  });
}/// Create a copy of GlobalSettingState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$NavigationSettingStateCopyWith<$Res> get navigationSetting {
  
  return $NavigationSettingStateCopyWith<$Res>(_self.navigationSetting, (value) {
    return _then(_self.copyWith(navigationSetting: value));
  });
}/// Create a copy of GlobalSettingState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$ContextMenuSettingStateCopyWith<$Res> get contextMenuSetting {
  
  return $ContextMenuSettingStateCopyWith<$Res>(_self.contextMenuSetting, (value) {
    return _then(_self.copyWith(contextMenuSetting: value));
  });
}/// Create a copy of GlobalSettingState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$ComicDetailSettingStateCopyWith<$Res> get comicDetailSetting {
  
  return $ComicDetailSettingStateCopyWith<$Res>(_self.comicDetailSetting, (value) {
    return _then(_self.copyWith(comicDetailSetting: value));
  });
}
}


/// @nodoc
mixin _$CacheSettingState implements DiagnosticableTreeMixin {

 bool get autoCleanCache; int get cacheSizeLimit; bool get autoCleanOnStartup; bool get autoCleanReaderImageProcessing; int get readerImageProcessingMaxAgeDays; int get readerImageProcessingSizeLimit; bool get autoCleanComicPages; int get comicPagesMaxAgeDays; bool get autoCleanThumbnails; bool get autoCleanVideoPosters;
/// Create a copy of CacheSettingState
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CacheSettingStateCopyWith<CacheSettingState> get copyWith => _$CacheSettingStateCopyWithImpl<CacheSettingState>(this as CacheSettingState, _$identity);

  /// Serializes this CacheSettingState to a JSON map.
  Map<String, dynamic> toJson();

@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
  final _this = this as CacheSettingState;
  properties
    ..add(DiagnosticsProperty('type', 'CacheSettingState'))
    ..add(DiagnosticsProperty('autoCleanCache', _this.autoCleanCache))..add(DiagnosticsProperty('cacheSizeLimit', _this.cacheSizeLimit))..add(DiagnosticsProperty('autoCleanOnStartup', _this.autoCleanOnStartup))..add(DiagnosticsProperty('autoCleanReaderImageProcessing', _this.autoCleanReaderImageProcessing))..add(DiagnosticsProperty('readerImageProcessingMaxAgeDays', _this.readerImageProcessingMaxAgeDays))..add(DiagnosticsProperty('readerImageProcessingSizeLimit', _this.readerImageProcessingSizeLimit))..add(DiagnosticsProperty('autoCleanComicPages', _this.autoCleanComicPages))..add(DiagnosticsProperty('comicPagesMaxAgeDays', _this.comicPagesMaxAgeDays))..add(DiagnosticsProperty('autoCleanThumbnails', _this.autoCleanThumbnails))..add(DiagnosticsProperty('autoCleanVideoPosters', _this.autoCleanVideoPosters));
}

@override
bool operator ==(Object other) {
  final _this = this as CacheSettingState;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is CacheSettingState&&(identical(other.autoCleanCache, _this.autoCleanCache) || other.autoCleanCache == _this.autoCleanCache)&&(identical(other.cacheSizeLimit, _this.cacheSizeLimit) || other.cacheSizeLimit == _this.cacheSizeLimit)&&(identical(other.autoCleanOnStartup, _this.autoCleanOnStartup) || other.autoCleanOnStartup == _this.autoCleanOnStartup)&&(identical(other.autoCleanReaderImageProcessing, _this.autoCleanReaderImageProcessing) || other.autoCleanReaderImageProcessing == _this.autoCleanReaderImageProcessing)&&(identical(other.readerImageProcessingMaxAgeDays, _this.readerImageProcessingMaxAgeDays) || other.readerImageProcessingMaxAgeDays == _this.readerImageProcessingMaxAgeDays)&&(identical(other.readerImageProcessingSizeLimit, _this.readerImageProcessingSizeLimit) || other.readerImageProcessingSizeLimit == _this.readerImageProcessingSizeLimit)&&(identical(other.autoCleanComicPages, _this.autoCleanComicPages) || other.autoCleanComicPages == _this.autoCleanComicPages)&&(identical(other.comicPagesMaxAgeDays, _this.comicPagesMaxAgeDays) || other.comicPagesMaxAgeDays == _this.comicPagesMaxAgeDays)&&(identical(other.autoCleanThumbnails, _this.autoCleanThumbnails) || other.autoCleanThumbnails == _this.autoCleanThumbnails)&&(identical(other.autoCleanVideoPosters, _this.autoCleanVideoPosters) || other.autoCleanVideoPosters == _this.autoCleanVideoPosters));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as CacheSettingState;
  return Object.hash(runtimeType,_this.autoCleanCache,_this.cacheSizeLimit,_this.autoCleanOnStartup,_this.autoCleanReaderImageProcessing,_this.readerImageProcessingMaxAgeDays,_this.readerImageProcessingSizeLimit,_this.autoCleanComicPages,_this.comicPagesMaxAgeDays,_this.autoCleanThumbnails,_this.autoCleanVideoPosters);
}

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
  final _this = this as CacheSettingState;
  return 'CacheSettingState(autoCleanCache: ${_this.autoCleanCache}, cacheSizeLimit: ${_this.cacheSizeLimit}, autoCleanOnStartup: ${_this.autoCleanOnStartup}, autoCleanReaderImageProcessing: ${_this.autoCleanReaderImageProcessing}, readerImageProcessingMaxAgeDays: ${_this.readerImageProcessingMaxAgeDays}, readerImageProcessingSizeLimit: ${_this.readerImageProcessingSizeLimit}, autoCleanComicPages: ${_this.autoCleanComicPages}, comicPagesMaxAgeDays: ${_this.comicPagesMaxAgeDays}, autoCleanThumbnails: ${_this.autoCleanThumbnails}, autoCleanVideoPosters: ${_this.autoCleanVideoPosters})';
}


}

/// @nodoc
abstract mixin class $CacheSettingStateCopyWith<$Res>  {
  factory $CacheSettingStateCopyWith(CacheSettingState value, $Res Function(CacheSettingState) _then) = _$CacheSettingStateCopyWithImpl;
@useResult
$Res call({
 bool autoCleanCache, int cacheSizeLimit, bool autoCleanOnStartup, bool autoCleanReaderImageProcessing, int readerImageProcessingMaxAgeDays, int readerImageProcessingSizeLimit, bool autoCleanComicPages, int comicPagesMaxAgeDays, bool autoCleanThumbnails, bool autoCleanVideoPosters
});




}
/// @nodoc
class _$CacheSettingStateCopyWithImpl<$Res>
    implements $CacheSettingStateCopyWith<$Res> {
  _$CacheSettingStateCopyWithImpl(this._self, this._then);

  final CacheSettingState _self;
  final $Res Function(CacheSettingState) _then;

/// Create a copy of CacheSettingState
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? autoCleanCache = null,Object? cacheSizeLimit = null,Object? autoCleanOnStartup = null,Object? autoCleanReaderImageProcessing = null,Object? readerImageProcessingMaxAgeDays = null,Object? readerImageProcessingSizeLimit = null,Object? autoCleanComicPages = null,Object? comicPagesMaxAgeDays = null,Object? autoCleanThumbnails = null,Object? autoCleanVideoPosters = null,}) {
  return _then(CacheSettingState(
autoCleanCache: null == autoCleanCache ? _self.autoCleanCache : autoCleanCache // ignore: cast_nullable_to_non_nullable
as bool,cacheSizeLimit: null == cacheSizeLimit ? _self.cacheSizeLimit : cacheSizeLimit // ignore: cast_nullable_to_non_nullable
as int,autoCleanOnStartup: null == autoCleanOnStartup ? _self.autoCleanOnStartup : autoCleanOnStartup // ignore: cast_nullable_to_non_nullable
as bool,autoCleanReaderImageProcessing: null == autoCleanReaderImageProcessing ? _self.autoCleanReaderImageProcessing : autoCleanReaderImageProcessing // ignore: cast_nullable_to_non_nullable
as bool,readerImageProcessingMaxAgeDays: null == readerImageProcessingMaxAgeDays ? _self.readerImageProcessingMaxAgeDays : readerImageProcessingMaxAgeDays // ignore: cast_nullable_to_non_nullable
as int,readerImageProcessingSizeLimit: null == readerImageProcessingSizeLimit ? _self.readerImageProcessingSizeLimit : readerImageProcessingSizeLimit // ignore: cast_nullable_to_non_nullable
as int,autoCleanComicPages: null == autoCleanComicPages ? _self.autoCleanComicPages : autoCleanComicPages // ignore: cast_nullable_to_non_nullable
as bool,comicPagesMaxAgeDays: null == comicPagesMaxAgeDays ? _self.comicPagesMaxAgeDays : comicPagesMaxAgeDays // ignore: cast_nullable_to_non_nullable
as int,autoCleanThumbnails: null == autoCleanThumbnails ? _self.autoCleanThumbnails : autoCleanThumbnails // ignore: cast_nullable_to_non_nullable
as bool,autoCleanVideoPosters: null == autoCleanVideoPosters ? _self.autoCleanVideoPosters : autoCleanVideoPosters // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}


/// Adds pattern-matching-related methods to [CacheSettingState].
extension CacheSettingStatePatterns on CacheSettingState {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _CacheSettingState value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _CacheSettingState() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _CacheSettingState value)  $default,){
final _that = this;
switch (_that) {
case _CacheSettingState():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _CacheSettingState value)?  $default,){
final _that = this;
switch (_that) {
case _CacheSettingState() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( bool autoCleanCache,  int cacheSizeLimit,  bool autoCleanOnStartup,  bool autoCleanReaderImageProcessing,  int readerImageProcessingMaxAgeDays,  int readerImageProcessingSizeLimit,  bool autoCleanComicPages,  int comicPagesMaxAgeDays,  bool autoCleanThumbnails,  bool autoCleanVideoPosters)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _CacheSettingState() when $default != null:
return $default(_that.autoCleanCache,_that.cacheSizeLimit,_that.autoCleanOnStartup,_that.autoCleanReaderImageProcessing,_that.readerImageProcessingMaxAgeDays,_that.readerImageProcessingSizeLimit,_that.autoCleanComicPages,_that.comicPagesMaxAgeDays,_that.autoCleanThumbnails,_that.autoCleanVideoPosters);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( bool autoCleanCache,  int cacheSizeLimit,  bool autoCleanOnStartup,  bool autoCleanReaderImageProcessing,  int readerImageProcessingMaxAgeDays,  int readerImageProcessingSizeLimit,  bool autoCleanComicPages,  int comicPagesMaxAgeDays,  bool autoCleanThumbnails,  bool autoCleanVideoPosters)  $default,) {final _that = this;
switch (_that) {
case _CacheSettingState():
return $default(_that.autoCleanCache,_that.cacheSizeLimit,_that.autoCleanOnStartup,_that.autoCleanReaderImageProcessing,_that.readerImageProcessingMaxAgeDays,_that.readerImageProcessingSizeLimit,_that.autoCleanComicPages,_that.comicPagesMaxAgeDays,_that.autoCleanThumbnails,_that.autoCleanVideoPosters);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( bool autoCleanCache,  int cacheSizeLimit,  bool autoCleanOnStartup,  bool autoCleanReaderImageProcessing,  int readerImageProcessingMaxAgeDays,  int readerImageProcessingSizeLimit,  bool autoCleanComicPages,  int comicPagesMaxAgeDays,  bool autoCleanThumbnails,  bool autoCleanVideoPosters)?  $default,) {final _that = this;
switch (_that) {
case _CacheSettingState() when $default != null:
return $default(_that.autoCleanCache,_that.cacheSizeLimit,_that.autoCleanOnStartup,_that.autoCleanReaderImageProcessing,_that.readerImageProcessingMaxAgeDays,_that.readerImageProcessingSizeLimit,_that.autoCleanComicPages,_that.comicPagesMaxAgeDays,_that.autoCleanThumbnails,_that.autoCleanVideoPosters);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _CacheSettingState with DiagnosticableTreeMixin implements CacheSettingState {
  const _CacheSettingState({this.autoCleanCache = true, this.cacheSizeLimit = 1073741824, this.autoCleanOnStartup = true, this.autoCleanReaderImageProcessing = true, this.readerImageProcessingMaxAgeDays = 7, this.readerImageProcessingSizeLimit = 2147483648, this.autoCleanComicPages = true, this.comicPagesMaxAgeDays = 30, this.autoCleanThumbnails = false, this.autoCleanVideoPosters = true});
  factory _CacheSettingState.fromJson(Map<String, dynamic> json) => _$CacheSettingStateFromJson(json);

@override@JsonKey() final  bool autoCleanCache;
@override@JsonKey() final  int cacheSizeLimit;
@override@JsonKey() final  bool autoCleanOnStartup;
@override@JsonKey() final  bool autoCleanReaderImageProcessing;
@override@JsonKey() final  int readerImageProcessingMaxAgeDays;
@override@JsonKey() final  int readerImageProcessingSizeLimit;
@override@JsonKey() final  bool autoCleanComicPages;
@override@JsonKey() final  int comicPagesMaxAgeDays;
@override@JsonKey() final  bool autoCleanThumbnails;
@override@JsonKey() final  bool autoCleanVideoPosters;

/// Create a copy of CacheSettingState
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$CacheSettingStateCopyWith<_CacheSettingState> get copyWith => __$CacheSettingStateCopyWithImpl<_CacheSettingState>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$CacheSettingStateToJson(this, );
}
@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    properties
    ..add(DiagnosticsProperty('type', 'CacheSettingState'))
    ..add(DiagnosticsProperty('autoCleanCache', autoCleanCache))..add(DiagnosticsProperty('cacheSizeLimit', cacheSizeLimit))..add(DiagnosticsProperty('autoCleanOnStartup', autoCleanOnStartup))..add(DiagnosticsProperty('autoCleanReaderImageProcessing', autoCleanReaderImageProcessing))..add(DiagnosticsProperty('readerImageProcessingMaxAgeDays', readerImageProcessingMaxAgeDays))..add(DiagnosticsProperty('readerImageProcessingSizeLimit', readerImageProcessingSizeLimit))..add(DiagnosticsProperty('autoCleanComicPages', autoCleanComicPages))..add(DiagnosticsProperty('comicPagesMaxAgeDays', comicPagesMaxAgeDays))..add(DiagnosticsProperty('autoCleanThumbnails', autoCleanThumbnails))..add(DiagnosticsProperty('autoCleanVideoPosters', autoCleanVideoPosters));
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _CacheSettingState&&(identical(other.autoCleanCache, autoCleanCache) || other.autoCleanCache == autoCleanCache)&&(identical(other.cacheSizeLimit, cacheSizeLimit) || other.cacheSizeLimit == cacheSizeLimit)&&(identical(other.autoCleanOnStartup, autoCleanOnStartup) || other.autoCleanOnStartup == autoCleanOnStartup)&&(identical(other.autoCleanReaderImageProcessing, autoCleanReaderImageProcessing) || other.autoCleanReaderImageProcessing == autoCleanReaderImageProcessing)&&(identical(other.readerImageProcessingMaxAgeDays, readerImageProcessingMaxAgeDays) || other.readerImageProcessingMaxAgeDays == readerImageProcessingMaxAgeDays)&&(identical(other.readerImageProcessingSizeLimit, readerImageProcessingSizeLimit) || other.readerImageProcessingSizeLimit == readerImageProcessingSizeLimit)&&(identical(other.autoCleanComicPages, autoCleanComicPages) || other.autoCleanComicPages == autoCleanComicPages)&&(identical(other.comicPagesMaxAgeDays, comicPagesMaxAgeDays) || other.comicPagesMaxAgeDays == comicPagesMaxAgeDays)&&(identical(other.autoCleanThumbnails, autoCleanThumbnails) || other.autoCleanThumbnails == autoCleanThumbnails)&&(identical(other.autoCleanVideoPosters, autoCleanVideoPosters) || other.autoCleanVideoPosters == autoCleanVideoPosters));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,autoCleanCache,cacheSizeLimit,autoCleanOnStartup,autoCleanReaderImageProcessing,readerImageProcessingMaxAgeDays,readerImageProcessingSizeLimit,autoCleanComicPages,comicPagesMaxAgeDays,autoCleanThumbnails,autoCleanVideoPosters);
}

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
    return 'CacheSettingState(autoCleanCache: $autoCleanCache, cacheSizeLimit: $cacheSizeLimit, autoCleanOnStartup: $autoCleanOnStartup, autoCleanReaderImageProcessing: $autoCleanReaderImageProcessing, readerImageProcessingMaxAgeDays: $readerImageProcessingMaxAgeDays, readerImageProcessingSizeLimit: $readerImageProcessingSizeLimit, autoCleanComicPages: $autoCleanComicPages, comicPagesMaxAgeDays: $comicPagesMaxAgeDays, autoCleanThumbnails: $autoCleanThumbnails, autoCleanVideoPosters: $autoCleanVideoPosters)';
}


}

/// @nodoc
abstract mixin class _$CacheSettingStateCopyWith<$Res> implements $CacheSettingStateCopyWith<$Res> {
  factory _$CacheSettingStateCopyWith(_CacheSettingState value, $Res Function(_CacheSettingState) _then) = __$CacheSettingStateCopyWithImpl;
@override @useResult
$Res call({
 bool autoCleanCache, int cacheSizeLimit, bool autoCleanOnStartup, bool autoCleanReaderImageProcessing, int readerImageProcessingMaxAgeDays, int readerImageProcessingSizeLimit, bool autoCleanComicPages, int comicPagesMaxAgeDays, bool autoCleanThumbnails, bool autoCleanVideoPosters
});




}
/// @nodoc
class __$CacheSettingStateCopyWithImpl<$Res>
    implements _$CacheSettingStateCopyWith<$Res> {
  __$CacheSettingStateCopyWithImpl(this._self, this._then);

  final _CacheSettingState _self;
  final $Res Function(_CacheSettingState) _then;

/// Create a copy of CacheSettingState
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? autoCleanCache = null,Object? cacheSizeLimit = null,Object? autoCleanOnStartup = null,Object? autoCleanReaderImageProcessing = null,Object? readerImageProcessingMaxAgeDays = null,Object? readerImageProcessingSizeLimit = null,Object? autoCleanComicPages = null,Object? comicPagesMaxAgeDays = null,Object? autoCleanThumbnails = null,Object? autoCleanVideoPosters = null,}) {
  return _then(_CacheSettingState(
autoCleanCache: null == autoCleanCache ? _self.autoCleanCache : autoCleanCache // ignore: cast_nullable_to_non_nullable
as bool,cacheSizeLimit: null == cacheSizeLimit ? _self.cacheSizeLimit : cacheSizeLimit // ignore: cast_nullable_to_non_nullable
as int,autoCleanOnStartup: null == autoCleanOnStartup ? _self.autoCleanOnStartup : autoCleanOnStartup // ignore: cast_nullable_to_non_nullable
as bool,autoCleanReaderImageProcessing: null == autoCleanReaderImageProcessing ? _self.autoCleanReaderImageProcessing : autoCleanReaderImageProcessing // ignore: cast_nullable_to_non_nullable
as bool,readerImageProcessingMaxAgeDays: null == readerImageProcessingMaxAgeDays ? _self.readerImageProcessingMaxAgeDays : readerImageProcessingMaxAgeDays // ignore: cast_nullable_to_non_nullable
as int,readerImageProcessingSizeLimit: null == readerImageProcessingSizeLimit ? _self.readerImageProcessingSizeLimit : readerImageProcessingSizeLimit // ignore: cast_nullable_to_non_nullable
as int,autoCleanComicPages: null == autoCleanComicPages ? _self.autoCleanComicPages : autoCleanComicPages // ignore: cast_nullable_to_non_nullable
as bool,comicPagesMaxAgeDays: null == comicPagesMaxAgeDays ? _self.comicPagesMaxAgeDays : comicPagesMaxAgeDays // ignore: cast_nullable_to_non_nullable
as int,autoCleanThumbnails: null == autoCleanThumbnails ? _self.autoCleanThumbnails : autoCleanThumbnails // ignore: cast_nullable_to_non_nullable
as bool,autoCleanVideoPosters: null == autoCleanVideoPosters ? _self.autoCleanVideoPosters : autoCleanVideoPosters // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}


/// @nodoc
mixin _$AppLockSettingState implements DiagnosticableTreeMixin {

 bool get enabled; String get gesturePasswordHash; String get resetPinHash;
/// Create a copy of AppLockSettingState
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$AppLockSettingStateCopyWith<AppLockSettingState> get copyWith => _$AppLockSettingStateCopyWithImpl<AppLockSettingState>(this as AppLockSettingState, _$identity);

  /// Serializes this AppLockSettingState to a JSON map.
  Map<String, dynamic> toJson();

@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
  final _this = this as AppLockSettingState;
  properties
    ..add(DiagnosticsProperty('type', 'AppLockSettingState'))
    ..add(DiagnosticsProperty('enabled', _this.enabled))..add(DiagnosticsProperty('gesturePasswordHash', _this.gesturePasswordHash))..add(DiagnosticsProperty('resetPinHash', _this.resetPinHash));
}

@override
bool operator ==(Object other) {
  final _this = this as AppLockSettingState;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is AppLockSettingState&&(identical(other.enabled, _this.enabled) || other.enabled == _this.enabled)&&(identical(other.gesturePasswordHash, _this.gesturePasswordHash) || other.gesturePasswordHash == _this.gesturePasswordHash)&&(identical(other.resetPinHash, _this.resetPinHash) || other.resetPinHash == _this.resetPinHash));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as AppLockSettingState;
  return Object.hash(runtimeType,_this.enabled,_this.gesturePasswordHash,_this.resetPinHash);
}

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
  final _this = this as AppLockSettingState;
  return 'AppLockSettingState(enabled: ${_this.enabled}, gesturePasswordHash: ${_this.gesturePasswordHash}, resetPinHash: ${_this.resetPinHash})';
}


}

/// @nodoc
abstract mixin class $AppLockSettingStateCopyWith<$Res>  {
  factory $AppLockSettingStateCopyWith(AppLockSettingState value, $Res Function(AppLockSettingState) _then) = _$AppLockSettingStateCopyWithImpl;
@useResult
$Res call({
 bool enabled, String gesturePasswordHash, String resetPinHash
});




}
/// @nodoc
class _$AppLockSettingStateCopyWithImpl<$Res>
    implements $AppLockSettingStateCopyWith<$Res> {
  _$AppLockSettingStateCopyWithImpl(this._self, this._then);

  final AppLockSettingState _self;
  final $Res Function(AppLockSettingState) _then;

/// Create a copy of AppLockSettingState
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? enabled = null,Object? gesturePasswordHash = null,Object? resetPinHash = null,}) {
  return _then(AppLockSettingState(
enabled: null == enabled ? _self.enabled : enabled // ignore: cast_nullable_to_non_nullable
as bool,gesturePasswordHash: null == gesturePasswordHash ? _self.gesturePasswordHash : gesturePasswordHash // ignore: cast_nullable_to_non_nullable
as String,resetPinHash: null == resetPinHash ? _self.resetPinHash : resetPinHash // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

}


/// Adds pattern-matching-related methods to [AppLockSettingState].
extension AppLockSettingStatePatterns on AppLockSettingState {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _AppLockSettingState value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _AppLockSettingState() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _AppLockSettingState value)  $default,){
final _that = this;
switch (_that) {
case _AppLockSettingState():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _AppLockSettingState value)?  $default,){
final _that = this;
switch (_that) {
case _AppLockSettingState() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( bool enabled,  String gesturePasswordHash,  String resetPinHash)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _AppLockSettingState() when $default != null:
return $default(_that.enabled,_that.gesturePasswordHash,_that.resetPinHash);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( bool enabled,  String gesturePasswordHash,  String resetPinHash)  $default,) {final _that = this;
switch (_that) {
case _AppLockSettingState():
return $default(_that.enabled,_that.gesturePasswordHash,_that.resetPinHash);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( bool enabled,  String gesturePasswordHash,  String resetPinHash)?  $default,) {final _that = this;
switch (_that) {
case _AppLockSettingState() when $default != null:
return $default(_that.enabled,_that.gesturePasswordHash,_that.resetPinHash);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _AppLockSettingState extends AppLockSettingState with DiagnosticableTreeMixin {
  const _AppLockSettingState({this.enabled = false, this.gesturePasswordHash = '', this.resetPinHash = ''}): super._();
  factory _AppLockSettingState.fromJson(Map<String, dynamic> json) => _$AppLockSettingStateFromJson(json);

@override@JsonKey() final  bool enabled;
@override@JsonKey() final  String gesturePasswordHash;
@override@JsonKey() final  String resetPinHash;

/// Create a copy of AppLockSettingState
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$AppLockSettingStateCopyWith<_AppLockSettingState> get copyWith => __$AppLockSettingStateCopyWithImpl<_AppLockSettingState>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$AppLockSettingStateToJson(this, );
}
@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    properties
    ..add(DiagnosticsProperty('type', 'AppLockSettingState'))
    ..add(DiagnosticsProperty('enabled', enabled))..add(DiagnosticsProperty('gesturePasswordHash', gesturePasswordHash))..add(DiagnosticsProperty('resetPinHash', resetPinHash));
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _AppLockSettingState&&(identical(other.enabled, enabled) || other.enabled == enabled)&&(identical(other.gesturePasswordHash, gesturePasswordHash) || other.gesturePasswordHash == gesturePasswordHash)&&(identical(other.resetPinHash, resetPinHash) || other.resetPinHash == resetPinHash));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,enabled,gesturePasswordHash,resetPinHash);
}

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
    return 'AppLockSettingState(enabled: $enabled, gesturePasswordHash: $gesturePasswordHash, resetPinHash: $resetPinHash)';
}


}

/// @nodoc
abstract mixin class _$AppLockSettingStateCopyWith<$Res> implements $AppLockSettingStateCopyWith<$Res> {
  factory _$AppLockSettingStateCopyWith(_AppLockSettingState value, $Res Function(_AppLockSettingState) _then) = __$AppLockSettingStateCopyWithImpl;
@override @useResult
$Res call({
 bool enabled, String gesturePasswordHash, String resetPinHash
});




}
/// @nodoc
class __$AppLockSettingStateCopyWithImpl<$Res>
    implements _$AppLockSettingStateCopyWith<$Res> {
  __$AppLockSettingStateCopyWithImpl(this._self, this._then);

  final _AppLockSettingState _self;
  final $Res Function(_AppLockSettingState) _then;

/// Create a copy of AppLockSettingState
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? enabled = null,Object? gesturePasswordHash = null,Object? resetPinHash = null,}) {
  return _then(_AppLockSettingState(
enabled: null == enabled ? _self.enabled : enabled // ignore: cast_nullable_to_non_nullable
as bool,gesturePasswordHash: null == gesturePasswordHash ? _self.gesturePasswordHash : gesturePasswordHash // ignore: cast_nullable_to_non_nullable
as String,resetPinHash: null == resetPinHash ? _self.resetPinHash : resetPinHash // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}


/// @nodoc
mixin _$ProxySettingState implements DiagnosticableTreeMixin {

 bool get enabled; ProxyType get type; String get address;
/// Create a copy of ProxySettingState
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ProxySettingStateCopyWith<ProxySettingState> get copyWith => _$ProxySettingStateCopyWithImpl<ProxySettingState>(this as ProxySettingState, _$identity);

  /// Serializes this ProxySettingState to a JSON map.
  Map<String, dynamic> toJson();

@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
  final _this = this as ProxySettingState;
  properties
    ..add(DiagnosticsProperty('type', 'ProxySettingState'))
    ..add(DiagnosticsProperty('enabled', _this.enabled))..add(DiagnosticsProperty('type', _this.type))..add(DiagnosticsProperty('address', _this.address));
}

@override
bool operator ==(Object other) {
  final _this = this as ProxySettingState;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ProxySettingState&&(identical(other.enabled, _this.enabled) || other.enabled == _this.enabled)&&(identical(other.type, _this.type) || other.type == _this.type)&&(identical(other.address, _this.address) || other.address == _this.address));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as ProxySettingState;
  return Object.hash(runtimeType,_this.enabled,_this.type,_this.address);
}

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
  final _this = this as ProxySettingState;
  return 'ProxySettingState(enabled: ${_this.enabled}, type: ${_this.type}, address: ${_this.address})';
}


}

/// @nodoc
abstract mixin class $ProxySettingStateCopyWith<$Res>  {
  factory $ProxySettingStateCopyWith(ProxySettingState value, $Res Function(ProxySettingState) _then) = _$ProxySettingStateCopyWithImpl;
@useResult
$Res call({
 bool enabled, ProxyType type, String address
});




}
/// @nodoc
class _$ProxySettingStateCopyWithImpl<$Res>
    implements $ProxySettingStateCopyWith<$Res> {
  _$ProxySettingStateCopyWithImpl(this._self, this._then);

  final ProxySettingState _self;
  final $Res Function(ProxySettingState) _then;

/// Create a copy of ProxySettingState
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? enabled = null,Object? type = null,Object? address = null,}) {
  return _then(ProxySettingState(
enabled: null == enabled ? _self.enabled : enabled // ignore: cast_nullable_to_non_nullable
as bool,type: null == type ? _self.type : type // ignore: cast_nullable_to_non_nullable
as ProxyType,address: null == address ? _self.address : address // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

}


/// Adds pattern-matching-related methods to [ProxySettingState].
extension ProxySettingStatePatterns on ProxySettingState {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ProxySettingState value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ProxySettingState() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ProxySettingState value)  $default,){
final _that = this;
switch (_that) {
case _ProxySettingState():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ProxySettingState value)?  $default,){
final _that = this;
switch (_that) {
case _ProxySettingState() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( bool enabled,  ProxyType type,  String address)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ProxySettingState() when $default != null:
return $default(_that.enabled,_that.type,_that.address);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( bool enabled,  ProxyType type,  String address)  $default,) {final _that = this;
switch (_that) {
case _ProxySettingState():
return $default(_that.enabled,_that.type,_that.address);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( bool enabled,  ProxyType type,  String address)?  $default,) {final _that = this;
switch (_that) {
case _ProxySettingState() when $default != null:
return $default(_that.enabled,_that.type,_that.address);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _ProxySettingState with DiagnosticableTreeMixin implements ProxySettingState {
  const _ProxySettingState({this.enabled = false, this.type = ProxyType.http, this.address = ''});
  factory _ProxySettingState.fromJson(Map<String, dynamic> json) => _$ProxySettingStateFromJson(json);

@override@JsonKey() final  bool enabled;
@override@JsonKey() final  ProxyType type;
@override@JsonKey() final  String address;

/// Create a copy of ProxySettingState
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ProxySettingStateCopyWith<_ProxySettingState> get copyWith => __$ProxySettingStateCopyWithImpl<_ProxySettingState>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$ProxySettingStateToJson(this, );
}
@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    properties
    ..add(DiagnosticsProperty('type', 'ProxySettingState'))
    ..add(DiagnosticsProperty('enabled', enabled))..add(DiagnosticsProperty('type', type))..add(DiagnosticsProperty('address', address));
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _ProxySettingState&&(identical(other.enabled, enabled) || other.enabled == enabled)&&(identical(other.type, type) || other.type == type)&&(identical(other.address, address) || other.address == address));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,enabled,type,address);
}

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
    return 'ProxySettingState(enabled: $enabled, type: $type, address: $address)';
}


}

/// @nodoc
abstract mixin class _$ProxySettingStateCopyWith<$Res> implements $ProxySettingStateCopyWith<$Res> {
  factory _$ProxySettingStateCopyWith(_ProxySettingState value, $Res Function(_ProxySettingState) _then) = __$ProxySettingStateCopyWithImpl;
@override @useResult
$Res call({
 bool enabled, ProxyType type, String address
});




}
/// @nodoc
class __$ProxySettingStateCopyWithImpl<$Res>
    implements _$ProxySettingStateCopyWith<$Res> {
  __$ProxySettingStateCopyWithImpl(this._self, this._then);

  final _ProxySettingState _self;
  final $Res Function(_ProxySettingState) _then;

/// Create a copy of ProxySettingState
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? enabled = null,Object? type = null,Object? address = null,}) {
  return _then(_ProxySettingState(
enabled: null == enabled ? _self.enabled : enabled // ignore: cast_nullable_to_non_nullable
as bool,type: null == type ? _self.type : type // ignore: cast_nullable_to_non_nullable
as ProxyType,address: null == address ? _self.address : address // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}


/// @nodoc
mixin _$DohSettingState implements DiagnosticableTreeMixin {

 bool get enabled; List<String> get providers;
/// Create a copy of DohSettingState
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$DohSettingStateCopyWith<DohSettingState> get copyWith => _$DohSettingStateCopyWithImpl<DohSettingState>(this as DohSettingState, _$identity);

  /// Serializes this DohSettingState to a JSON map.
  Map<String, dynamic> toJson();

@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
  final _this = this as DohSettingState;
  properties
    ..add(DiagnosticsProperty('type', 'DohSettingState'))
    ..add(DiagnosticsProperty('enabled', _this.enabled))..add(DiagnosticsProperty('providers', _this.providers));
}

@override
bool operator ==(Object other) {
  final _this = this as DohSettingState;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is DohSettingState&&(identical(other.enabled, _this.enabled) || other.enabled == _this.enabled)&&const DeepCollectionEquality().equals(other.providers, _this.providers));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as DohSettingState;
  return Object.hash(runtimeType,_this.enabled,const DeepCollectionEquality().hash(_this.providers));
}

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
  final _this = this as DohSettingState;
  return 'DohSettingState(enabled: ${_this.enabled}, providers: ${_this.providers})';
}


}

/// @nodoc
abstract mixin class $DohSettingStateCopyWith<$Res>  {
  factory $DohSettingStateCopyWith(DohSettingState value, $Res Function(DohSettingState) _then) = _$DohSettingStateCopyWithImpl;
@useResult
$Res call({
 bool enabled, List<String> providers
});




}
/// @nodoc
class _$DohSettingStateCopyWithImpl<$Res>
    implements $DohSettingStateCopyWith<$Res> {
  _$DohSettingStateCopyWithImpl(this._self, this._then);

  final DohSettingState _self;
  final $Res Function(DohSettingState) _then;

/// Create a copy of DohSettingState
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? enabled = null,Object? providers = null,}) {
  return _then(DohSettingState(
enabled: null == enabled ? _self.enabled : enabled // ignore: cast_nullable_to_non_nullable
as bool,providers: null == providers ? _self.providers : providers // ignore: cast_nullable_to_non_nullable
as List<String>,
  ));
}

}


/// Adds pattern-matching-related methods to [DohSettingState].
extension DohSettingStatePatterns on DohSettingState {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _DohSettingState value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _DohSettingState() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _DohSettingState value)  $default,){
final _that = this;
switch (_that) {
case _DohSettingState():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _DohSettingState value)?  $default,){
final _that = this;
switch (_that) {
case _DohSettingState() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( bool enabled,  List<String> providers)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _DohSettingState() when $default != null:
return $default(_that.enabled,_that.providers);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( bool enabled,  List<String> providers)  $default,) {final _that = this;
switch (_that) {
case _DohSettingState():
return $default(_that.enabled,_that.providers);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( bool enabled,  List<String> providers)?  $default,) {final _that = this;
switch (_that) {
case _DohSettingState() when $default != null:
return $default(_that.enabled,_that.providers);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _DohSettingState with DiagnosticableTreeMixin implements DohSettingState {
  const _DohSettingState({this.enabled = false,  List<String> providers = defaultDohProviders}): _providers = providers;
  factory _DohSettingState.fromJson(Map<String, dynamic> json) => _$DohSettingStateFromJson(json);

@override@JsonKey() final  bool enabled;
 final  List<String> _providers;
@override@JsonKey() List<String> get providers {
  if (_providers is EqualUnmodifiableListView) return _providers;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_providers);
}


/// Create a copy of DohSettingState
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$DohSettingStateCopyWith<_DohSettingState> get copyWith => __$DohSettingStateCopyWithImpl<_DohSettingState>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$DohSettingStateToJson(this, );
}
@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    properties
    ..add(DiagnosticsProperty('type', 'DohSettingState'))
    ..add(DiagnosticsProperty('enabled', enabled))..add(DiagnosticsProperty('providers', providers));
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _DohSettingState&&(identical(other.enabled, enabled) || other.enabled == enabled)&&const DeepCollectionEquality().equals(other.providers, _providers));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,enabled,const DeepCollectionEquality().hash(_providers));
}

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
    return 'DohSettingState(enabled: $enabled, providers: $providers)';
}


}

/// @nodoc
abstract mixin class _$DohSettingStateCopyWith<$Res> implements $DohSettingStateCopyWith<$Res> {
  factory _$DohSettingStateCopyWith(_DohSettingState value, $Res Function(_DohSettingState) _then) = __$DohSettingStateCopyWithImpl;
@override @useResult
$Res call({
 bool enabled, List<String> providers
});




}
/// @nodoc
class __$DohSettingStateCopyWithImpl<$Res>
    implements _$DohSettingStateCopyWith<$Res> {
  __$DohSettingStateCopyWithImpl(this._self, this._then);

  final _DohSettingState _self;
  final $Res Function(_DohSettingState) _then;

/// Create a copy of DohSettingState
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? enabled = null,Object? providers = null,}) {
  return _then(_DohSettingState(
enabled: null == enabled ? _self.enabled : enabled // ignore: cast_nullable_to_non_nullable
as bool,providers: null == providers ? _self._providers : providers // ignore: cast_nullable_to_non_nullable
as List<String>,
  ));
}


}


/// @nodoc
mixin _$WebDavSettingState implements DiagnosticableTreeMixin {

 String get host; String get username; String get password;
/// Create a copy of WebDavSettingState
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$WebDavSettingStateCopyWith<WebDavSettingState> get copyWith => _$WebDavSettingStateCopyWithImpl<WebDavSettingState>(this as WebDavSettingState, _$identity);

  /// Serializes this WebDavSettingState to a JSON map.
  Map<String, dynamic> toJson();

@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
  final _this = this as WebDavSettingState;
  properties
    ..add(DiagnosticsProperty('type', 'WebDavSettingState'))
    ..add(DiagnosticsProperty('host', _this.host))..add(DiagnosticsProperty('username', _this.username))..add(DiagnosticsProperty('password', _this.password));
}

@override
bool operator ==(Object other) {
  final _this = this as WebDavSettingState;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is WebDavSettingState&&(identical(other.host, _this.host) || other.host == _this.host)&&(identical(other.username, _this.username) || other.username == _this.username)&&(identical(other.password, _this.password) || other.password == _this.password));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as WebDavSettingState;
  return Object.hash(runtimeType,_this.host,_this.username,_this.password);
}

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
  final _this = this as WebDavSettingState;
  return 'WebDavSettingState(host: ${_this.host}, username: ${_this.username}, password: ${_this.password})';
}


}

/// @nodoc
abstract mixin class $WebDavSettingStateCopyWith<$Res>  {
  factory $WebDavSettingStateCopyWith(WebDavSettingState value, $Res Function(WebDavSettingState) _then) = _$WebDavSettingStateCopyWithImpl;
@useResult
$Res call({
 String host, String username, String password
});




}
/// @nodoc
class _$WebDavSettingStateCopyWithImpl<$Res>
    implements $WebDavSettingStateCopyWith<$Res> {
  _$WebDavSettingStateCopyWithImpl(this._self, this._then);

  final WebDavSettingState _self;
  final $Res Function(WebDavSettingState) _then;

/// Create a copy of WebDavSettingState
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? host = null,Object? username = null,Object? password = null,}) {
  return _then(WebDavSettingState(
host: null == host ? _self.host : host // ignore: cast_nullable_to_non_nullable
as String,username: null == username ? _self.username : username // ignore: cast_nullable_to_non_nullable
as String,password: null == password ? _self.password : password // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

}


/// Adds pattern-matching-related methods to [WebDavSettingState].
extension WebDavSettingStatePatterns on WebDavSettingState {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _WebDavSettingState value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _WebDavSettingState() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _WebDavSettingState value)  $default,){
final _that = this;
switch (_that) {
case _WebDavSettingState():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _WebDavSettingState value)?  $default,){
final _that = this;
switch (_that) {
case _WebDavSettingState() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String host,  String username,  String password)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _WebDavSettingState() when $default != null:
return $default(_that.host,_that.username,_that.password);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String host,  String username,  String password)  $default,) {final _that = this;
switch (_that) {
case _WebDavSettingState():
return $default(_that.host,_that.username,_that.password);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String host,  String username,  String password)?  $default,) {final _that = this;
switch (_that) {
case _WebDavSettingState() when $default != null:
return $default(_that.host,_that.username,_that.password);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _WebDavSettingState with DiagnosticableTreeMixin implements WebDavSettingState {
  const _WebDavSettingState({this.host = '', this.username = '', this.password = ''});
  factory _WebDavSettingState.fromJson(Map<String, dynamic> json) => _$WebDavSettingStateFromJson(json);

@override@JsonKey() final  String host;
@override@JsonKey() final  String username;
@override@JsonKey() final  String password;

/// Create a copy of WebDavSettingState
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$WebDavSettingStateCopyWith<_WebDavSettingState> get copyWith => __$WebDavSettingStateCopyWithImpl<_WebDavSettingState>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$WebDavSettingStateToJson(this, );
}
@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    properties
    ..add(DiagnosticsProperty('type', 'WebDavSettingState'))
    ..add(DiagnosticsProperty('host', host))..add(DiagnosticsProperty('username', username))..add(DiagnosticsProperty('password', password));
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _WebDavSettingState&&(identical(other.host, host) || other.host == host)&&(identical(other.username, username) || other.username == username)&&(identical(other.password, password) || other.password == password));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,host,username,password);
}

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
    return 'WebDavSettingState(host: $host, username: $username, password: $password)';
}


}

/// @nodoc
abstract mixin class _$WebDavSettingStateCopyWith<$Res> implements $WebDavSettingStateCopyWith<$Res> {
  factory _$WebDavSettingStateCopyWith(_WebDavSettingState value, $Res Function(_WebDavSettingState) _then) = __$WebDavSettingStateCopyWithImpl;
@override @useResult
$Res call({
 String host, String username, String password
});




}
/// @nodoc
class __$WebDavSettingStateCopyWithImpl<$Res>
    implements _$WebDavSettingStateCopyWith<$Res> {
  __$WebDavSettingStateCopyWithImpl(this._self, this._then);

  final _WebDavSettingState _self;
  final $Res Function(_WebDavSettingState) _then;

/// Create a copy of WebDavSettingState
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? host = null,Object? username = null,Object? password = null,}) {
  return _then(_WebDavSettingState(
host: null == host ? _self.host : host // ignore: cast_nullable_to_non_nullable
as String,username: null == username ? _self.username : username // ignore: cast_nullable_to_non_nullable
as String,password: null == password ? _self.password : password // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}


/// @nodoc
mixin _$S3SettingState implements DiagnosticableTreeMixin {

 String get endpoint; String get accessKey; String get secretKey; String get bucket; String get region; bool get useSSL; int get port; bool get pathStyle;
/// Create a copy of S3SettingState
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$S3SettingStateCopyWith<S3SettingState> get copyWith => _$S3SettingStateCopyWithImpl<S3SettingState>(this as S3SettingState, _$identity);

  /// Serializes this S3SettingState to a JSON map.
  Map<String, dynamic> toJson();

@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
  final _this = this as S3SettingState;
  properties
    ..add(DiagnosticsProperty('type', 'S3SettingState'))
    ..add(DiagnosticsProperty('endpoint', _this.endpoint))..add(DiagnosticsProperty('accessKey', _this.accessKey))..add(DiagnosticsProperty('secretKey', _this.secretKey))..add(DiagnosticsProperty('bucket', _this.bucket))..add(DiagnosticsProperty('region', _this.region))..add(DiagnosticsProperty('useSSL', _this.useSSL))..add(DiagnosticsProperty('port', _this.port))..add(DiagnosticsProperty('pathStyle', _this.pathStyle));
}

@override
bool operator ==(Object other) {
  final _this = this as S3SettingState;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is S3SettingState&&(identical(other.endpoint, _this.endpoint) || other.endpoint == _this.endpoint)&&(identical(other.accessKey, _this.accessKey) || other.accessKey == _this.accessKey)&&(identical(other.secretKey, _this.secretKey) || other.secretKey == _this.secretKey)&&(identical(other.bucket, _this.bucket) || other.bucket == _this.bucket)&&(identical(other.region, _this.region) || other.region == _this.region)&&(identical(other.useSSL, _this.useSSL) || other.useSSL == _this.useSSL)&&(identical(other.port, _this.port) || other.port == _this.port)&&(identical(other.pathStyle, _this.pathStyle) || other.pathStyle == _this.pathStyle));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as S3SettingState;
  return Object.hash(runtimeType,_this.endpoint,_this.accessKey,_this.secretKey,_this.bucket,_this.region,_this.useSSL,_this.port,_this.pathStyle);
}

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
  final _this = this as S3SettingState;
  return 'S3SettingState(endpoint: ${_this.endpoint}, accessKey: ${_this.accessKey}, secretKey: ${_this.secretKey}, bucket: ${_this.bucket}, region: ${_this.region}, useSSL: ${_this.useSSL}, port: ${_this.port}, pathStyle: ${_this.pathStyle})';
}


}

/// @nodoc
abstract mixin class $S3SettingStateCopyWith<$Res>  {
  factory $S3SettingStateCopyWith(S3SettingState value, $Res Function(S3SettingState) _then) = _$S3SettingStateCopyWithImpl;
@useResult
$Res call({
 String endpoint, String accessKey, String secretKey, String bucket, String region, bool useSSL, int port, bool pathStyle
});




}
/// @nodoc
class _$S3SettingStateCopyWithImpl<$Res>
    implements $S3SettingStateCopyWith<$Res> {
  _$S3SettingStateCopyWithImpl(this._self, this._then);

  final S3SettingState _self;
  final $Res Function(S3SettingState) _then;

/// Create a copy of S3SettingState
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? endpoint = null,Object? accessKey = null,Object? secretKey = null,Object? bucket = null,Object? region = null,Object? useSSL = null,Object? port = null,Object? pathStyle = null,}) {
  return _then(S3SettingState(
endpoint: null == endpoint ? _self.endpoint : endpoint // ignore: cast_nullable_to_non_nullable
as String,accessKey: null == accessKey ? _self.accessKey : accessKey // ignore: cast_nullable_to_non_nullable
as String,secretKey: null == secretKey ? _self.secretKey : secretKey // ignore: cast_nullable_to_non_nullable
as String,bucket: null == bucket ? _self.bucket : bucket // ignore: cast_nullable_to_non_nullable
as String,region: null == region ? _self.region : region // ignore: cast_nullable_to_non_nullable
as String,useSSL: null == useSSL ? _self.useSSL : useSSL // ignore: cast_nullable_to_non_nullable
as bool,port: null == port ? _self.port : port // ignore: cast_nullable_to_non_nullable
as int,pathStyle: null == pathStyle ? _self.pathStyle : pathStyle // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}


/// Adds pattern-matching-related methods to [S3SettingState].
extension S3SettingStatePatterns on S3SettingState {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _S3SettingState value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _S3SettingState() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _S3SettingState value)  $default,){
final _that = this;
switch (_that) {
case _S3SettingState():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _S3SettingState value)?  $default,){
final _that = this;
switch (_that) {
case _S3SettingState() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String endpoint,  String accessKey,  String secretKey,  String bucket,  String region,  bool useSSL,  int port,  bool pathStyle)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _S3SettingState() when $default != null:
return $default(_that.endpoint,_that.accessKey,_that.secretKey,_that.bucket,_that.region,_that.useSSL,_that.port,_that.pathStyle);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String endpoint,  String accessKey,  String secretKey,  String bucket,  String region,  bool useSSL,  int port,  bool pathStyle)  $default,) {final _that = this;
switch (_that) {
case _S3SettingState():
return $default(_that.endpoint,_that.accessKey,_that.secretKey,_that.bucket,_that.region,_that.useSSL,_that.port,_that.pathStyle);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String endpoint,  String accessKey,  String secretKey,  String bucket,  String region,  bool useSSL,  int port,  bool pathStyle)?  $default,) {final _that = this;
switch (_that) {
case _S3SettingState() when $default != null:
return $default(_that.endpoint,_that.accessKey,_that.secretKey,_that.bucket,_that.region,_that.useSSL,_that.port,_that.pathStyle);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _S3SettingState with DiagnosticableTreeMixin implements S3SettingState {
  const _S3SettingState({this.endpoint = '', this.accessKey = '', this.secretKey = '', this.bucket = '', this.region = '', this.useSSL = true, this.port = 0, this.pathStyle = false});
  factory _S3SettingState.fromJson(Map<String, dynamic> json) => _$S3SettingStateFromJson(json);

@override@JsonKey() final  String endpoint;
@override@JsonKey() final  String accessKey;
@override@JsonKey() final  String secretKey;
@override@JsonKey() final  String bucket;
@override@JsonKey() final  String region;
@override@JsonKey() final  bool useSSL;
@override@JsonKey() final  int port;
@override@JsonKey() final  bool pathStyle;

/// Create a copy of S3SettingState
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$S3SettingStateCopyWith<_S3SettingState> get copyWith => __$S3SettingStateCopyWithImpl<_S3SettingState>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$S3SettingStateToJson(this, );
}
@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    properties
    ..add(DiagnosticsProperty('type', 'S3SettingState'))
    ..add(DiagnosticsProperty('endpoint', endpoint))..add(DiagnosticsProperty('accessKey', accessKey))..add(DiagnosticsProperty('secretKey', secretKey))..add(DiagnosticsProperty('bucket', bucket))..add(DiagnosticsProperty('region', region))..add(DiagnosticsProperty('useSSL', useSSL))..add(DiagnosticsProperty('port', port))..add(DiagnosticsProperty('pathStyle', pathStyle));
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _S3SettingState&&(identical(other.endpoint, endpoint) || other.endpoint == endpoint)&&(identical(other.accessKey, accessKey) || other.accessKey == accessKey)&&(identical(other.secretKey, secretKey) || other.secretKey == secretKey)&&(identical(other.bucket, bucket) || other.bucket == bucket)&&(identical(other.region, region) || other.region == region)&&(identical(other.useSSL, useSSL) || other.useSSL == useSSL)&&(identical(other.port, port) || other.port == port)&&(identical(other.pathStyle, pathStyle) || other.pathStyle == pathStyle));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,endpoint,accessKey,secretKey,bucket,region,useSSL,port,pathStyle);
}

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
    return 'S3SettingState(endpoint: $endpoint, accessKey: $accessKey, secretKey: $secretKey, bucket: $bucket, region: $region, useSSL: $useSSL, port: $port, pathStyle: $pathStyle)';
}


}

/// @nodoc
abstract mixin class _$S3SettingStateCopyWith<$Res> implements $S3SettingStateCopyWith<$Res> {
  factory _$S3SettingStateCopyWith(_S3SettingState value, $Res Function(_S3SettingState) _then) = __$S3SettingStateCopyWithImpl;
@override @useResult
$Res call({
 String endpoint, String accessKey, String secretKey, String bucket, String region, bool useSSL, int port, bool pathStyle
});




}
/// @nodoc
class __$S3SettingStateCopyWithImpl<$Res>
    implements _$S3SettingStateCopyWith<$Res> {
  __$S3SettingStateCopyWithImpl(this._self, this._then);

  final _S3SettingState _self;
  final $Res Function(_S3SettingState) _then;

/// Create a copy of S3SettingState
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? endpoint = null,Object? accessKey = null,Object? secretKey = null,Object? bucket = null,Object? region = null,Object? useSSL = null,Object? port = null,Object? pathStyle = null,}) {
  return _then(_S3SettingState(
endpoint: null == endpoint ? _self.endpoint : endpoint // ignore: cast_nullable_to_non_nullable
as String,accessKey: null == accessKey ? _self.accessKey : accessKey // ignore: cast_nullable_to_non_nullable
as String,secretKey: null == secretKey ? _self.secretKey : secretKey // ignore: cast_nullable_to_non_nullable
as String,bucket: null == bucket ? _self.bucket : bucket // ignore: cast_nullable_to_non_nullable
as String,region: null == region ? _self.region : region // ignore: cast_nullable_to_non_nullable
as String,useSSL: null == useSSL ? _self.useSSL : useSSL // ignore: cast_nullable_to_non_nullable
as bool,port: null == port ? _self.port : port // ignore: cast_nullable_to_non_nullable
as int,pathStyle: null == pathStyle ? _self.pathStyle : pathStyle // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}


/// @nodoc
mixin _$SyncSettingState implements DiagnosticableTreeMixin {

 SyncServiceType get syncServiceType;/// 自定义同步加密密钥；空串使用内置默认密钥，兼容旧同步数据。
 String get encryptionKey; WebDavSettingState get webdavSetting; S3SettingState get s3Setting; bool get syncSettings; bool get syncPlugins; bool get autoSync;/// 自动同步间隔数值 + 单位，默认 5 分钟。
 int get syncInterval; SyncIntervalUnit get syncIntervalUnit; bool get syncNotify; int get settingsSyncTime;
/// Create a copy of SyncSettingState
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$SyncSettingStateCopyWith<SyncSettingState> get copyWith => _$SyncSettingStateCopyWithImpl<SyncSettingState>(this as SyncSettingState, _$identity);

  /// Serializes this SyncSettingState to a JSON map.
  Map<String, dynamic> toJson();

@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
  final _this = this as SyncSettingState;
  properties
    ..add(DiagnosticsProperty('type', 'SyncSettingState'))
    ..add(DiagnosticsProperty('syncServiceType', _this.syncServiceType))..add(DiagnosticsProperty('encryptionKey', _this.encryptionKey))..add(DiagnosticsProperty('webdavSetting', _this.webdavSetting))..add(DiagnosticsProperty('s3Setting', _this.s3Setting))..add(DiagnosticsProperty('syncSettings', _this.syncSettings))..add(DiagnosticsProperty('syncPlugins', _this.syncPlugins))..add(DiagnosticsProperty('autoSync', _this.autoSync))..add(DiagnosticsProperty('syncInterval', _this.syncInterval))..add(DiagnosticsProperty('syncIntervalUnit', _this.syncIntervalUnit))..add(DiagnosticsProperty('syncNotify', _this.syncNotify))..add(DiagnosticsProperty('settingsSyncTime', _this.settingsSyncTime));
}

@override
bool operator ==(Object other) {
  final _this = this as SyncSettingState;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is SyncSettingState&&(identical(other.syncServiceType, _this.syncServiceType) || other.syncServiceType == _this.syncServiceType)&&(identical(other.encryptionKey, _this.encryptionKey) || other.encryptionKey == _this.encryptionKey)&&(identical(other.webdavSetting, _this.webdavSetting) || other.webdavSetting == _this.webdavSetting)&&(identical(other.s3Setting, _this.s3Setting) || other.s3Setting == _this.s3Setting)&&(identical(other.syncSettings, _this.syncSettings) || other.syncSettings == _this.syncSettings)&&(identical(other.syncPlugins, _this.syncPlugins) || other.syncPlugins == _this.syncPlugins)&&(identical(other.autoSync, _this.autoSync) || other.autoSync == _this.autoSync)&&(identical(other.syncInterval, _this.syncInterval) || other.syncInterval == _this.syncInterval)&&(identical(other.syncIntervalUnit, _this.syncIntervalUnit) || other.syncIntervalUnit == _this.syncIntervalUnit)&&(identical(other.syncNotify, _this.syncNotify) || other.syncNotify == _this.syncNotify)&&(identical(other.settingsSyncTime, _this.settingsSyncTime) || other.settingsSyncTime == _this.settingsSyncTime));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as SyncSettingState;
  return Object.hash(runtimeType,_this.syncServiceType,_this.encryptionKey,_this.webdavSetting,_this.s3Setting,_this.syncSettings,_this.syncPlugins,_this.autoSync,_this.syncInterval,_this.syncIntervalUnit,_this.syncNotify,_this.settingsSyncTime);
}

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
  final _this = this as SyncSettingState;
  return 'SyncSettingState(syncServiceType: ${_this.syncServiceType}, encryptionKey: ${_this.encryptionKey}, webdavSetting: ${_this.webdavSetting}, s3Setting: ${_this.s3Setting}, syncSettings: ${_this.syncSettings}, syncPlugins: ${_this.syncPlugins}, autoSync: ${_this.autoSync}, syncInterval: ${_this.syncInterval}, syncIntervalUnit: ${_this.syncIntervalUnit}, syncNotify: ${_this.syncNotify}, settingsSyncTime: ${_this.settingsSyncTime})';
}


}

/// @nodoc
abstract mixin class $SyncSettingStateCopyWith<$Res>  {
  factory $SyncSettingStateCopyWith(SyncSettingState value, $Res Function(SyncSettingState) _then) = _$SyncSettingStateCopyWithImpl;
@useResult
$Res call({
 SyncServiceType syncServiceType, String encryptionKey, WebDavSettingState webdavSetting, S3SettingState s3Setting, bool syncSettings, bool syncPlugins, bool autoSync, int syncInterval, SyncIntervalUnit syncIntervalUnit, bool syncNotify, int settingsSyncTime
});


$WebDavSettingStateCopyWith<$Res> get webdavSetting;$S3SettingStateCopyWith<$Res> get s3Setting;

}
/// @nodoc
class _$SyncSettingStateCopyWithImpl<$Res>
    implements $SyncSettingStateCopyWith<$Res> {
  _$SyncSettingStateCopyWithImpl(this._self, this._then);

  final SyncSettingState _self;
  final $Res Function(SyncSettingState) _then;

/// Create a copy of SyncSettingState
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? syncServiceType = null,Object? encryptionKey = null,Object? webdavSetting = null,Object? s3Setting = null,Object? syncSettings = null,Object? syncPlugins = null,Object? autoSync = null,Object? syncInterval = null,Object? syncIntervalUnit = null,Object? syncNotify = null,Object? settingsSyncTime = null,}) {
  return _then(SyncSettingState(
syncServiceType: null == syncServiceType ? _self.syncServiceType : syncServiceType // ignore: cast_nullable_to_non_nullable
as SyncServiceType,encryptionKey: null == encryptionKey ? _self.encryptionKey : encryptionKey // ignore: cast_nullable_to_non_nullable
as String,webdavSetting: null == webdavSetting ? _self.webdavSetting : webdavSetting // ignore: cast_nullable_to_non_nullable
as WebDavSettingState,s3Setting: null == s3Setting ? _self.s3Setting : s3Setting // ignore: cast_nullable_to_non_nullable
as S3SettingState,syncSettings: null == syncSettings ? _self.syncSettings : syncSettings // ignore: cast_nullable_to_non_nullable
as bool,syncPlugins: null == syncPlugins ? _self.syncPlugins : syncPlugins // ignore: cast_nullable_to_non_nullable
as bool,autoSync: null == autoSync ? _self.autoSync : autoSync // ignore: cast_nullable_to_non_nullable
as bool,syncInterval: null == syncInterval ? _self.syncInterval : syncInterval // ignore: cast_nullable_to_non_nullable
as int,syncIntervalUnit: null == syncIntervalUnit ? _self.syncIntervalUnit : syncIntervalUnit // ignore: cast_nullable_to_non_nullable
as SyncIntervalUnit,syncNotify: null == syncNotify ? _self.syncNotify : syncNotify // ignore: cast_nullable_to_non_nullable
as bool,settingsSyncTime: null == settingsSyncTime ? _self.settingsSyncTime : settingsSyncTime // ignore: cast_nullable_to_non_nullable
as int,
  ));
}
/// Create a copy of SyncSettingState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$WebDavSettingStateCopyWith<$Res> get webdavSetting {
  
  return $WebDavSettingStateCopyWith<$Res>(_self.webdavSetting, (value) {
    return _then(_self.copyWith(webdavSetting: value));
  });
}/// Create a copy of SyncSettingState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$S3SettingStateCopyWith<$Res> get s3Setting {
  
  return $S3SettingStateCopyWith<$Res>(_self.s3Setting, (value) {
    return _then(_self.copyWith(s3Setting: value));
  });
}
}


/// Adds pattern-matching-related methods to [SyncSettingState].
extension SyncSettingStatePatterns on SyncSettingState {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _SyncSettingState value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _SyncSettingState() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _SyncSettingState value)  $default,){
final _that = this;
switch (_that) {
case _SyncSettingState():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _SyncSettingState value)?  $default,){
final _that = this;
switch (_that) {
case _SyncSettingState() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( SyncServiceType syncServiceType,  String encryptionKey,  WebDavSettingState webdavSetting,  S3SettingState s3Setting,  bool syncSettings,  bool syncPlugins,  bool autoSync,  int syncInterval,  SyncIntervalUnit syncIntervalUnit,  bool syncNotify,  int settingsSyncTime)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _SyncSettingState() when $default != null:
return $default(_that.syncServiceType,_that.encryptionKey,_that.webdavSetting,_that.s3Setting,_that.syncSettings,_that.syncPlugins,_that.autoSync,_that.syncInterval,_that.syncIntervalUnit,_that.syncNotify,_that.settingsSyncTime);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( SyncServiceType syncServiceType,  String encryptionKey,  WebDavSettingState webdavSetting,  S3SettingState s3Setting,  bool syncSettings,  bool syncPlugins,  bool autoSync,  int syncInterval,  SyncIntervalUnit syncIntervalUnit,  bool syncNotify,  int settingsSyncTime)  $default,) {final _that = this;
switch (_that) {
case _SyncSettingState():
return $default(_that.syncServiceType,_that.encryptionKey,_that.webdavSetting,_that.s3Setting,_that.syncSettings,_that.syncPlugins,_that.autoSync,_that.syncInterval,_that.syncIntervalUnit,_that.syncNotify,_that.settingsSyncTime);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( SyncServiceType syncServiceType,  String encryptionKey,  WebDavSettingState webdavSetting,  S3SettingState s3Setting,  bool syncSettings,  bool syncPlugins,  bool autoSync,  int syncInterval,  SyncIntervalUnit syncIntervalUnit,  bool syncNotify,  int settingsSyncTime)?  $default,) {final _that = this;
switch (_that) {
case _SyncSettingState() when $default != null:
return $default(_that.syncServiceType,_that.encryptionKey,_that.webdavSetting,_that.s3Setting,_that.syncSettings,_that.syncPlugins,_that.autoSync,_that.syncInterval,_that.syncIntervalUnit,_that.syncNotify,_that.settingsSyncTime);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _SyncSettingState with DiagnosticableTreeMixin implements SyncSettingState {
  const _SyncSettingState({this.syncServiceType = SyncServiceType.none, this.encryptionKey = '', this.webdavSetting = const WebDavSettingState(), this.s3Setting = const S3SettingState(), this.syncSettings = false, this.syncPlugins = false, this.autoSync = true, this.syncInterval = 5, this.syncIntervalUnit = SyncIntervalUnit.minute, this.syncNotify = true, this.settingsSyncTime = 0});
  factory _SyncSettingState.fromJson(Map<String, dynamic> json) => _$SyncSettingStateFromJson(json);

@override@JsonKey() final  SyncServiceType syncServiceType;
/// 自定义同步加密密钥；空串使用内置默认密钥，兼容旧同步数据。
@override@JsonKey() final  String encryptionKey;
@override@JsonKey() final  WebDavSettingState webdavSetting;
@override@JsonKey() final  S3SettingState s3Setting;
@override@JsonKey() final  bool syncSettings;
@override@JsonKey() final  bool syncPlugins;
@override@JsonKey() final  bool autoSync;
/// 自动同步间隔数值 + 单位，默认 5 分钟。
@override@JsonKey() final  int syncInterval;
@override@JsonKey() final  SyncIntervalUnit syncIntervalUnit;
@override@JsonKey() final  bool syncNotify;
@override@JsonKey() final  int settingsSyncTime;

/// Create a copy of SyncSettingState
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$SyncSettingStateCopyWith<_SyncSettingState> get copyWith => __$SyncSettingStateCopyWithImpl<_SyncSettingState>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$SyncSettingStateToJson(this, );
}
@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    properties
    ..add(DiagnosticsProperty('type', 'SyncSettingState'))
    ..add(DiagnosticsProperty('syncServiceType', syncServiceType))..add(DiagnosticsProperty('encryptionKey', encryptionKey))..add(DiagnosticsProperty('webdavSetting', webdavSetting))..add(DiagnosticsProperty('s3Setting', s3Setting))..add(DiagnosticsProperty('syncSettings', syncSettings))..add(DiagnosticsProperty('syncPlugins', syncPlugins))..add(DiagnosticsProperty('autoSync', autoSync))..add(DiagnosticsProperty('syncInterval', syncInterval))..add(DiagnosticsProperty('syncIntervalUnit', syncIntervalUnit))..add(DiagnosticsProperty('syncNotify', syncNotify))..add(DiagnosticsProperty('settingsSyncTime', settingsSyncTime));
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _SyncSettingState&&(identical(other.syncServiceType, syncServiceType) || other.syncServiceType == syncServiceType)&&(identical(other.encryptionKey, encryptionKey) || other.encryptionKey == encryptionKey)&&(identical(other.webdavSetting, webdavSetting) || other.webdavSetting == webdavSetting)&&(identical(other.s3Setting, s3Setting) || other.s3Setting == s3Setting)&&(identical(other.syncSettings, syncSettings) || other.syncSettings == syncSettings)&&(identical(other.syncPlugins, syncPlugins) || other.syncPlugins == syncPlugins)&&(identical(other.autoSync, autoSync) || other.autoSync == autoSync)&&(identical(other.syncInterval, syncInterval) || other.syncInterval == syncInterval)&&(identical(other.syncIntervalUnit, syncIntervalUnit) || other.syncIntervalUnit == syncIntervalUnit)&&(identical(other.syncNotify, syncNotify) || other.syncNotify == syncNotify)&&(identical(other.settingsSyncTime, settingsSyncTime) || other.settingsSyncTime == settingsSyncTime));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,syncServiceType,encryptionKey,webdavSetting,s3Setting,syncSettings,syncPlugins,autoSync,syncInterval,syncIntervalUnit,syncNotify,settingsSyncTime);
}

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
    return 'SyncSettingState(syncServiceType: $syncServiceType, encryptionKey: $encryptionKey, webdavSetting: $webdavSetting, s3Setting: $s3Setting, syncSettings: $syncSettings, syncPlugins: $syncPlugins, autoSync: $autoSync, syncInterval: $syncInterval, syncIntervalUnit: $syncIntervalUnit, syncNotify: $syncNotify, settingsSyncTime: $settingsSyncTime)';
}


}

/// @nodoc
abstract mixin class _$SyncSettingStateCopyWith<$Res> implements $SyncSettingStateCopyWith<$Res> {
  factory _$SyncSettingStateCopyWith(_SyncSettingState value, $Res Function(_SyncSettingState) _then) = __$SyncSettingStateCopyWithImpl;
@override @useResult
$Res call({
 SyncServiceType syncServiceType, String encryptionKey, WebDavSettingState webdavSetting, S3SettingState s3Setting, bool syncSettings, bool syncPlugins, bool autoSync, int syncInterval, SyncIntervalUnit syncIntervalUnit, bool syncNotify, int settingsSyncTime
});


@override $WebDavSettingStateCopyWith<$Res> get webdavSetting;@override $S3SettingStateCopyWith<$Res> get s3Setting;

}
/// @nodoc
class __$SyncSettingStateCopyWithImpl<$Res>
    implements _$SyncSettingStateCopyWith<$Res> {
  __$SyncSettingStateCopyWithImpl(this._self, this._then);

  final _SyncSettingState _self;
  final $Res Function(_SyncSettingState) _then;

/// Create a copy of SyncSettingState
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? syncServiceType = null,Object? encryptionKey = null,Object? webdavSetting = null,Object? s3Setting = null,Object? syncSettings = null,Object? syncPlugins = null,Object? autoSync = null,Object? syncInterval = null,Object? syncIntervalUnit = null,Object? syncNotify = null,Object? settingsSyncTime = null,}) {
  return _then(_SyncSettingState(
syncServiceType: null == syncServiceType ? _self.syncServiceType : syncServiceType // ignore: cast_nullable_to_non_nullable
as SyncServiceType,encryptionKey: null == encryptionKey ? _self.encryptionKey : encryptionKey // ignore: cast_nullable_to_non_nullable
as String,webdavSetting: null == webdavSetting ? _self.webdavSetting : webdavSetting // ignore: cast_nullable_to_non_nullable
as WebDavSettingState,s3Setting: null == s3Setting ? _self.s3Setting : s3Setting // ignore: cast_nullable_to_non_nullable
as S3SettingState,syncSettings: null == syncSettings ? _self.syncSettings : syncSettings // ignore: cast_nullable_to_non_nullable
as bool,syncPlugins: null == syncPlugins ? _self.syncPlugins : syncPlugins // ignore: cast_nullable_to_non_nullable
as bool,autoSync: null == autoSync ? _self.autoSync : autoSync // ignore: cast_nullable_to_non_nullable
as bool,syncInterval: null == syncInterval ? _self.syncInterval : syncInterval // ignore: cast_nullable_to_non_nullable
as int,syncIntervalUnit: null == syncIntervalUnit ? _self.syncIntervalUnit : syncIntervalUnit // ignore: cast_nullable_to_non_nullable
as SyncIntervalUnit,syncNotify: null == syncNotify ? _self.syncNotify : syncNotify // ignore: cast_nullable_to_non_nullable
as bool,settingsSyncTime: null == settingsSyncTime ? _self.settingsSyncTime : settingsSyncTime // ignore: cast_nullable_to_non_nullable
as int,
  ));
}

/// Create a copy of SyncSettingState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$WebDavSettingStateCopyWith<$Res> get webdavSetting {
  
  return $WebDavSettingStateCopyWith<$Res>(_self.webdavSetting, (value) {
    return _then(_self.copyWith(webdavSetting: value));
  });
}/// Create a copy of SyncSettingState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$S3SettingStateCopyWith<$Res> get s3Setting {
  
  return $S3SettingStateCopyWith<$Res>(_self.s3Setting, (value) {
    return _then(_self.copyWith(s3Setting: value));
  });
}
}


/// @nodoc
mixin _$ComicDetailSettingState implements DiagnosticableTreeMixin {

 bool get showLikeAction; bool get showCommentAction; bool get showLocalCollectAction; bool get showCloudCollectAction;
/// Create a copy of ComicDetailSettingState
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ComicDetailSettingStateCopyWith<ComicDetailSettingState> get copyWith => _$ComicDetailSettingStateCopyWithImpl<ComicDetailSettingState>(this as ComicDetailSettingState, _$identity);

  /// Serializes this ComicDetailSettingState to a JSON map.
  Map<String, dynamic> toJson();

@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
  final _this = this as ComicDetailSettingState;
  properties
    ..add(DiagnosticsProperty('type', 'ComicDetailSettingState'))
    ..add(DiagnosticsProperty('showLikeAction', _this.showLikeAction))..add(DiagnosticsProperty('showCommentAction', _this.showCommentAction))..add(DiagnosticsProperty('showLocalCollectAction', _this.showLocalCollectAction))..add(DiagnosticsProperty('showCloudCollectAction', _this.showCloudCollectAction));
}

@override
bool operator ==(Object other) {
  final _this = this as ComicDetailSettingState;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ComicDetailSettingState&&(identical(other.showLikeAction, _this.showLikeAction) || other.showLikeAction == _this.showLikeAction)&&(identical(other.showCommentAction, _this.showCommentAction) || other.showCommentAction == _this.showCommentAction)&&(identical(other.showLocalCollectAction, _this.showLocalCollectAction) || other.showLocalCollectAction == _this.showLocalCollectAction)&&(identical(other.showCloudCollectAction, _this.showCloudCollectAction) || other.showCloudCollectAction == _this.showCloudCollectAction));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as ComicDetailSettingState;
  return Object.hash(runtimeType,_this.showLikeAction,_this.showCommentAction,_this.showLocalCollectAction,_this.showCloudCollectAction);
}

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
  final _this = this as ComicDetailSettingState;
  return 'ComicDetailSettingState(showLikeAction: ${_this.showLikeAction}, showCommentAction: ${_this.showCommentAction}, showLocalCollectAction: ${_this.showLocalCollectAction}, showCloudCollectAction: ${_this.showCloudCollectAction})';
}


}

/// @nodoc
abstract mixin class $ComicDetailSettingStateCopyWith<$Res>  {
  factory $ComicDetailSettingStateCopyWith(ComicDetailSettingState value, $Res Function(ComicDetailSettingState) _then) = _$ComicDetailSettingStateCopyWithImpl;
@useResult
$Res call({
 bool showLikeAction, bool showCommentAction, bool showLocalCollectAction, bool showCloudCollectAction
});




}
/// @nodoc
class _$ComicDetailSettingStateCopyWithImpl<$Res>
    implements $ComicDetailSettingStateCopyWith<$Res> {
  _$ComicDetailSettingStateCopyWithImpl(this._self, this._then);

  final ComicDetailSettingState _self;
  final $Res Function(ComicDetailSettingState) _then;

/// Create a copy of ComicDetailSettingState
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? showLikeAction = null,Object? showCommentAction = null,Object? showLocalCollectAction = null,Object? showCloudCollectAction = null,}) {
  return _then(ComicDetailSettingState(
showLikeAction: null == showLikeAction ? _self.showLikeAction : showLikeAction // ignore: cast_nullable_to_non_nullable
as bool,showCommentAction: null == showCommentAction ? _self.showCommentAction : showCommentAction // ignore: cast_nullable_to_non_nullable
as bool,showLocalCollectAction: null == showLocalCollectAction ? _self.showLocalCollectAction : showLocalCollectAction // ignore: cast_nullable_to_non_nullable
as bool,showCloudCollectAction: null == showCloudCollectAction ? _self.showCloudCollectAction : showCloudCollectAction // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}


/// Adds pattern-matching-related methods to [ComicDetailSettingState].
extension ComicDetailSettingStatePatterns on ComicDetailSettingState {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ComicDetailSettingState value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ComicDetailSettingState() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ComicDetailSettingState value)  $default,){
final _that = this;
switch (_that) {
case _ComicDetailSettingState():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ComicDetailSettingState value)?  $default,){
final _that = this;
switch (_that) {
case _ComicDetailSettingState() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( bool showLikeAction,  bool showCommentAction,  bool showLocalCollectAction,  bool showCloudCollectAction)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ComicDetailSettingState() when $default != null:
return $default(_that.showLikeAction,_that.showCommentAction,_that.showLocalCollectAction,_that.showCloudCollectAction);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( bool showLikeAction,  bool showCommentAction,  bool showLocalCollectAction,  bool showCloudCollectAction)  $default,) {final _that = this;
switch (_that) {
case _ComicDetailSettingState():
return $default(_that.showLikeAction,_that.showCommentAction,_that.showLocalCollectAction,_that.showCloudCollectAction);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( bool showLikeAction,  bool showCommentAction,  bool showLocalCollectAction,  bool showCloudCollectAction)?  $default,) {final _that = this;
switch (_that) {
case _ComicDetailSettingState() when $default != null:
return $default(_that.showLikeAction,_that.showCommentAction,_that.showLocalCollectAction,_that.showCloudCollectAction);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _ComicDetailSettingState with DiagnosticableTreeMixin implements ComicDetailSettingState {
  const _ComicDetailSettingState({this.showLikeAction = true, this.showCommentAction = true, this.showLocalCollectAction = true, this.showCloudCollectAction = true});
  factory _ComicDetailSettingState.fromJson(Map<String, dynamic> json) => _$ComicDetailSettingStateFromJson(json);

@override@JsonKey() final  bool showLikeAction;
@override@JsonKey() final  bool showCommentAction;
@override@JsonKey() final  bool showLocalCollectAction;
@override@JsonKey() final  bool showCloudCollectAction;

/// Create a copy of ComicDetailSettingState
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ComicDetailSettingStateCopyWith<_ComicDetailSettingState> get copyWith => __$ComicDetailSettingStateCopyWithImpl<_ComicDetailSettingState>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$ComicDetailSettingStateToJson(this, );
}
@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    properties
    ..add(DiagnosticsProperty('type', 'ComicDetailSettingState'))
    ..add(DiagnosticsProperty('showLikeAction', showLikeAction))..add(DiagnosticsProperty('showCommentAction', showCommentAction))..add(DiagnosticsProperty('showLocalCollectAction', showLocalCollectAction))..add(DiagnosticsProperty('showCloudCollectAction', showCloudCollectAction));
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _ComicDetailSettingState&&(identical(other.showLikeAction, showLikeAction) || other.showLikeAction == showLikeAction)&&(identical(other.showCommentAction, showCommentAction) || other.showCommentAction == showCommentAction)&&(identical(other.showLocalCollectAction, showLocalCollectAction) || other.showLocalCollectAction == showLocalCollectAction)&&(identical(other.showCloudCollectAction, showCloudCollectAction) || other.showCloudCollectAction == showCloudCollectAction));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,showLikeAction,showCommentAction,showLocalCollectAction,showCloudCollectAction);
}

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
    return 'ComicDetailSettingState(showLikeAction: $showLikeAction, showCommentAction: $showCommentAction, showLocalCollectAction: $showLocalCollectAction, showCloudCollectAction: $showCloudCollectAction)';
}


}

/// @nodoc
abstract mixin class _$ComicDetailSettingStateCopyWith<$Res> implements $ComicDetailSettingStateCopyWith<$Res> {
  factory _$ComicDetailSettingStateCopyWith(_ComicDetailSettingState value, $Res Function(_ComicDetailSettingState) _then) = __$ComicDetailSettingStateCopyWithImpl;
@override @useResult
$Res call({
 bool showLikeAction, bool showCommentAction, bool showLocalCollectAction, bool showCloudCollectAction
});




}
/// @nodoc
class __$ComicDetailSettingStateCopyWithImpl<$Res>
    implements _$ComicDetailSettingStateCopyWith<$Res> {
  __$ComicDetailSettingStateCopyWithImpl(this._self, this._then);

  final _ComicDetailSettingState _self;
  final $Res Function(_ComicDetailSettingState) _then;

/// Create a copy of ComicDetailSettingState
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? showLikeAction = null,Object? showCommentAction = null,Object? showLocalCollectAction = null,Object? showCloudCollectAction = null,}) {
  return _then(_ComicDetailSettingState(
showLikeAction: null == showLikeAction ? _self.showLikeAction : showLikeAction // ignore: cast_nullable_to_non_nullable
as bool,showCommentAction: null == showCommentAction ? _self.showCommentAction : showCommentAction // ignore: cast_nullable_to_non_nullable
as bool,showLocalCollectAction: null == showLocalCollectAction ? _self.showLocalCollectAction : showLocalCollectAction // ignore: cast_nullable_to_non_nullable
as bool,showCloudCollectAction: null == showCloudCollectAction ? _self.showCloudCollectAction : showCloudCollectAction // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}


/// @nodoc
mixin _$ReadSettingState implements DiagnosticableTreeMixin {

 bool get noAnimation;/// 横翻键盘长按的应用级节奏；不依赖系统按键重复速度。
 double get keyboardPageTurnPagesPerSecond; int get keyboardPageTurnHoldDelayMs; bool get comicReadTopContainer; int get readMode; ReaderTapPageTurnMode get tapPageTurnMode; bool get tapPageTurnInWebtoon; bool get reverseHorizontalPageTurn;@JsonKey(unknownEnumValue: ReaderBackgroundMode.auto) ReaderBackgroundMode get readerBackgroundMode; int get readerAmbientDimPercent; bool get readFilterEnabled; int get readFilterOpacityPercent; bool get einkOptimization; int get einkDelayMs; bool get autoTrimPageMargins; bool get autoScroll; bool get autoScrollHidePauseButton; bool get autoScrollSmooth; int get autoScrollColumnIntervalMs; int get autoScrollPageIntervalMs; int get autoScrollColumnDistancePercent; int get preloadImageCount; int get preloadChapterCount; bool get readWhileDownloading; bool get landscapeReader; bool get showStatusBar; bool get autoDoublePageInLandscape; bool get doublePageMode; bool get doublePageSeamless; bool get doublePageLeadingBlank; bool get splitLandscapePages; int get landscapeSplitDirection; bool get sidePaddingEnabled; int get sidePaddingPercent; bool get showChapterTransitionCard; bool get pageTurnBoundarySwitchChapter; bool get volumeKeyPageTurn; int get volumeKeyPageTurnDistancePercent; bool get doubleTapZoom; bool get doubleTapOpenMenu; bool get zoomedContinuousScroll; bool get pageInfoShowPage; bool get pageInfoShowNetwork; bool get pageInfoShowBattery; bool get pageInfoShowTime; ReaderInfoVerticalPosition get pageInfoVerticalPosition; bool get pageInfoTopInStatusBar; ReaderInfoHorizontalPosition get pageInfoHorizontalPosition; int get pageInfoEdgePadding; int get pageInfoOpacityPercent; int get pageInfoFontSize; ReaderImageDecodeMode get imageDecodeMode; bool get showBottomProgressBar; bool get bottomProgressBarGlow; bool get hoverRevealEnabled; bool get hoverRevealTop; bool get hoverRevealBottom; int get hoverTriggerAreaTop; int get hoverTriggerAreaBottom; int get hoverHideDelayMs; bool get hoverShowVisualIndicator; bool get centerTapToggleBars; bool get topBarPinned; bool get bottomBarPinned; bool get showThumbnailStrip; bool get thumbnailStripOriginalAspectRatio; bool get transparentTopBar; int get topBarScrimOpacityPercent; bool get readingDirectionToggle; ReaderFitMode get readerFitMode; ReaderAutoRotation get readerAutoRotation; ReaderWidePageStretch get readerWidePageStretch; bool get swipePreviewEnabled;@JsonKey(unknownEnumValue: ReaderPageOrderMode.source) ReaderPageOrderMode get readerPageOrderMode; bool get slideshowEnabled;@JsonKey(unknownEnumValue: ReaderSlideshowEndAction.stop) ReaderSlideshowEndAction get slideshowEndAction; int get slideshowIntervalMs; int get slideshowColumnStepPercent; bool get slideshowShowProgress; bool get magnifierEnabled;@JsonKey(unknownEnumValue: ReaderMagnifierMode.auto) ReaderMagnifierMode get magnifierMode; int get magnifierZoomPercent; int get magnifierSizeLogical; bool get magnifierLocked;
/// Create a copy of ReadSettingState
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ReadSettingStateCopyWith<ReadSettingState> get copyWith => _$ReadSettingStateCopyWithImpl<ReadSettingState>(this as ReadSettingState, _$identity);

  /// Serializes this ReadSettingState to a JSON map.
  Map<String, dynamic> toJson();

@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
  final _this = this as ReadSettingState;
  properties
    ..add(DiagnosticsProperty('type', 'ReadSettingState'))
    ..add(DiagnosticsProperty('noAnimation', _this.noAnimation))..add(DiagnosticsProperty('keyboardPageTurnPagesPerSecond', _this.keyboardPageTurnPagesPerSecond))..add(DiagnosticsProperty('keyboardPageTurnHoldDelayMs', _this.keyboardPageTurnHoldDelayMs))..add(DiagnosticsProperty('comicReadTopContainer', _this.comicReadTopContainer))..add(DiagnosticsProperty('readMode', _this.readMode))..add(DiagnosticsProperty('tapPageTurnMode', _this.tapPageTurnMode))..add(DiagnosticsProperty('tapPageTurnInWebtoon', _this.tapPageTurnInWebtoon))..add(DiagnosticsProperty('reverseHorizontalPageTurn', _this.reverseHorizontalPageTurn))..add(DiagnosticsProperty('readerBackgroundMode', _this.readerBackgroundMode))..add(DiagnosticsProperty('readerAmbientDimPercent', _this.readerAmbientDimPercent))..add(DiagnosticsProperty('readFilterEnabled', _this.readFilterEnabled))..add(DiagnosticsProperty('readFilterOpacityPercent', _this.readFilterOpacityPercent))..add(DiagnosticsProperty('einkOptimization', _this.einkOptimization))..add(DiagnosticsProperty('einkDelayMs', _this.einkDelayMs))..add(DiagnosticsProperty('autoTrimPageMargins', _this.autoTrimPageMargins))..add(DiagnosticsProperty('autoScroll', _this.autoScroll))..add(DiagnosticsProperty('autoScrollHidePauseButton', _this.autoScrollHidePauseButton))..add(DiagnosticsProperty('autoScrollSmooth', _this.autoScrollSmooth))..add(DiagnosticsProperty('autoScrollColumnIntervalMs', _this.autoScrollColumnIntervalMs))..add(DiagnosticsProperty('autoScrollPageIntervalMs', _this.autoScrollPageIntervalMs))..add(DiagnosticsProperty('autoScrollColumnDistancePercent', _this.autoScrollColumnDistancePercent))..add(DiagnosticsProperty('preloadImageCount', _this.preloadImageCount))..add(DiagnosticsProperty('preloadChapterCount', _this.preloadChapterCount))..add(DiagnosticsProperty('readWhileDownloading', _this.readWhileDownloading))..add(DiagnosticsProperty('landscapeReader', _this.landscapeReader))..add(DiagnosticsProperty('showStatusBar', _this.showStatusBar))..add(DiagnosticsProperty('autoDoublePageInLandscape', _this.autoDoublePageInLandscape))..add(DiagnosticsProperty('doublePageMode', _this.doublePageMode))..add(DiagnosticsProperty('doublePageSeamless', _this.doublePageSeamless))..add(DiagnosticsProperty('doublePageLeadingBlank', _this.doublePageLeadingBlank))..add(DiagnosticsProperty('splitLandscapePages', _this.splitLandscapePages))..add(DiagnosticsProperty('landscapeSplitDirection', _this.landscapeSplitDirection))..add(DiagnosticsProperty('sidePaddingEnabled', _this.sidePaddingEnabled))..add(DiagnosticsProperty('sidePaddingPercent', _this.sidePaddingPercent))..add(DiagnosticsProperty('showChapterTransitionCard', _this.showChapterTransitionCard))..add(DiagnosticsProperty('pageTurnBoundarySwitchChapter', _this.pageTurnBoundarySwitchChapter))..add(DiagnosticsProperty('volumeKeyPageTurn', _this.volumeKeyPageTurn))..add(DiagnosticsProperty('volumeKeyPageTurnDistancePercent', _this.volumeKeyPageTurnDistancePercent))..add(DiagnosticsProperty('doubleTapZoom', _this.doubleTapZoom))..add(DiagnosticsProperty('doubleTapOpenMenu', _this.doubleTapOpenMenu))..add(DiagnosticsProperty('zoomedContinuousScroll', _this.zoomedContinuousScroll))..add(DiagnosticsProperty('pageInfoShowPage', _this.pageInfoShowPage))..add(DiagnosticsProperty('pageInfoShowNetwork', _this.pageInfoShowNetwork))..add(DiagnosticsProperty('pageInfoShowBattery', _this.pageInfoShowBattery))..add(DiagnosticsProperty('pageInfoShowTime', _this.pageInfoShowTime))..add(DiagnosticsProperty('pageInfoVerticalPosition', _this.pageInfoVerticalPosition))..add(DiagnosticsProperty('pageInfoTopInStatusBar', _this.pageInfoTopInStatusBar))..add(DiagnosticsProperty('pageInfoHorizontalPosition', _this.pageInfoHorizontalPosition))..add(DiagnosticsProperty('pageInfoEdgePadding', _this.pageInfoEdgePadding))..add(DiagnosticsProperty('pageInfoOpacityPercent', _this.pageInfoOpacityPercent))..add(DiagnosticsProperty('pageInfoFontSize', _this.pageInfoFontSize))..add(DiagnosticsProperty('imageDecodeMode', _this.imageDecodeMode))..add(DiagnosticsProperty('showBottomProgressBar', _this.showBottomProgressBar))..add(DiagnosticsProperty('bottomProgressBarGlow', _this.bottomProgressBarGlow))..add(DiagnosticsProperty('hoverRevealEnabled', _this.hoverRevealEnabled))..add(DiagnosticsProperty('hoverRevealTop', _this.hoverRevealTop))..add(DiagnosticsProperty('hoverRevealBottom', _this.hoverRevealBottom))..add(DiagnosticsProperty('hoverTriggerAreaTop', _this.hoverTriggerAreaTop))..add(DiagnosticsProperty('hoverTriggerAreaBottom', _this.hoverTriggerAreaBottom))..add(DiagnosticsProperty('hoverHideDelayMs', _this.hoverHideDelayMs))..add(DiagnosticsProperty('hoverShowVisualIndicator', _this.hoverShowVisualIndicator))..add(DiagnosticsProperty('centerTapToggleBars', _this.centerTapToggleBars))..add(DiagnosticsProperty('topBarPinned', _this.topBarPinned))..add(DiagnosticsProperty('bottomBarPinned', _this.bottomBarPinned))..add(DiagnosticsProperty('showThumbnailStrip', _this.showThumbnailStrip))..add(DiagnosticsProperty('thumbnailStripOriginalAspectRatio', _this.thumbnailStripOriginalAspectRatio))..add(DiagnosticsProperty('transparentTopBar', _this.transparentTopBar))..add(DiagnosticsProperty('topBarScrimOpacityPercent', _this.topBarScrimOpacityPercent))..add(DiagnosticsProperty('readingDirectionToggle', _this.readingDirectionToggle))..add(DiagnosticsProperty('readerFitMode', _this.readerFitMode))..add(DiagnosticsProperty('readerAutoRotation', _this.readerAutoRotation))..add(DiagnosticsProperty('readerWidePageStretch', _this.readerWidePageStretch))..add(DiagnosticsProperty('swipePreviewEnabled', _this.swipePreviewEnabled))..add(DiagnosticsProperty('readerPageOrderMode', _this.readerPageOrderMode))..add(DiagnosticsProperty('slideshowEnabled', _this.slideshowEnabled))..add(DiagnosticsProperty('slideshowEndAction', _this.slideshowEndAction))..add(DiagnosticsProperty('slideshowIntervalMs', _this.slideshowIntervalMs))..add(DiagnosticsProperty('slideshowColumnStepPercent', _this.slideshowColumnStepPercent))..add(DiagnosticsProperty('slideshowShowProgress', _this.slideshowShowProgress))..add(DiagnosticsProperty('magnifierEnabled', _this.magnifierEnabled))..add(DiagnosticsProperty('magnifierMode', _this.magnifierMode))..add(DiagnosticsProperty('magnifierZoomPercent', _this.magnifierZoomPercent))..add(DiagnosticsProperty('magnifierSizeLogical', _this.magnifierSizeLogical))..add(DiagnosticsProperty('magnifierLocked', _this.magnifierLocked));
}

@override
bool operator ==(Object other) {
  final _this = this as ReadSettingState;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ReadSettingState&&(identical(other.noAnimation, _this.noAnimation) || other.noAnimation == _this.noAnimation)&&(identical(other.keyboardPageTurnPagesPerSecond, _this.keyboardPageTurnPagesPerSecond) || other.keyboardPageTurnPagesPerSecond == _this.keyboardPageTurnPagesPerSecond)&&(identical(other.keyboardPageTurnHoldDelayMs, _this.keyboardPageTurnHoldDelayMs) || other.keyboardPageTurnHoldDelayMs == _this.keyboardPageTurnHoldDelayMs)&&(identical(other.comicReadTopContainer, _this.comicReadTopContainer) || other.comicReadTopContainer == _this.comicReadTopContainer)&&(identical(other.readMode, _this.readMode) || other.readMode == _this.readMode)&&(identical(other.tapPageTurnMode, _this.tapPageTurnMode) || other.tapPageTurnMode == _this.tapPageTurnMode)&&(identical(other.tapPageTurnInWebtoon, _this.tapPageTurnInWebtoon) || other.tapPageTurnInWebtoon == _this.tapPageTurnInWebtoon)&&(identical(other.reverseHorizontalPageTurn, _this.reverseHorizontalPageTurn) || other.reverseHorizontalPageTurn == _this.reverseHorizontalPageTurn)&&(identical(other.readerBackgroundMode, _this.readerBackgroundMode) || other.readerBackgroundMode == _this.readerBackgroundMode)&&(identical(other.readerAmbientDimPercent, _this.readerAmbientDimPercent) || other.readerAmbientDimPercent == _this.readerAmbientDimPercent)&&(identical(other.readFilterEnabled, _this.readFilterEnabled) || other.readFilterEnabled == _this.readFilterEnabled)&&(identical(other.readFilterOpacityPercent, _this.readFilterOpacityPercent) || other.readFilterOpacityPercent == _this.readFilterOpacityPercent)&&(identical(other.einkOptimization, _this.einkOptimization) || other.einkOptimization == _this.einkOptimization)&&(identical(other.einkDelayMs, _this.einkDelayMs) || other.einkDelayMs == _this.einkDelayMs)&&(identical(other.autoTrimPageMargins, _this.autoTrimPageMargins) || other.autoTrimPageMargins == _this.autoTrimPageMargins)&&(identical(other.autoScroll, _this.autoScroll) || other.autoScroll == _this.autoScroll)&&(identical(other.autoScrollHidePauseButton, _this.autoScrollHidePauseButton) || other.autoScrollHidePauseButton == _this.autoScrollHidePauseButton)&&(identical(other.autoScrollSmooth, _this.autoScrollSmooth) || other.autoScrollSmooth == _this.autoScrollSmooth)&&(identical(other.autoScrollColumnIntervalMs, _this.autoScrollColumnIntervalMs) || other.autoScrollColumnIntervalMs == _this.autoScrollColumnIntervalMs)&&(identical(other.autoScrollPageIntervalMs, _this.autoScrollPageIntervalMs) || other.autoScrollPageIntervalMs == _this.autoScrollPageIntervalMs)&&(identical(other.autoScrollColumnDistancePercent, _this.autoScrollColumnDistancePercent) || other.autoScrollColumnDistancePercent == _this.autoScrollColumnDistancePercent)&&(identical(other.preloadImageCount, _this.preloadImageCount) || other.preloadImageCount == _this.preloadImageCount)&&(identical(other.preloadChapterCount, _this.preloadChapterCount) || other.preloadChapterCount == _this.preloadChapterCount)&&(identical(other.readWhileDownloading, _this.readWhileDownloading) || other.readWhileDownloading == _this.readWhileDownloading)&&(identical(other.landscapeReader, _this.landscapeReader) || other.landscapeReader == _this.landscapeReader)&&(identical(other.showStatusBar, _this.showStatusBar) || other.showStatusBar == _this.showStatusBar)&&(identical(other.autoDoublePageInLandscape, _this.autoDoublePageInLandscape) || other.autoDoublePageInLandscape == _this.autoDoublePageInLandscape)&&(identical(other.doublePageMode, _this.doublePageMode) || other.doublePageMode == _this.doublePageMode)&&(identical(other.doublePageSeamless, _this.doublePageSeamless) || other.doublePageSeamless == _this.doublePageSeamless)&&(identical(other.doublePageLeadingBlank, _this.doublePageLeadingBlank) || other.doublePageLeadingBlank == _this.doublePageLeadingBlank)&&(identical(other.splitLandscapePages, _this.splitLandscapePages) || other.splitLandscapePages == _this.splitLandscapePages)&&(identical(other.landscapeSplitDirection, _this.landscapeSplitDirection) || other.landscapeSplitDirection == _this.landscapeSplitDirection)&&(identical(other.sidePaddingEnabled, _this.sidePaddingEnabled) || other.sidePaddingEnabled == _this.sidePaddingEnabled)&&(identical(other.sidePaddingPercent, _this.sidePaddingPercent) || other.sidePaddingPercent == _this.sidePaddingPercent)&&(identical(other.showChapterTransitionCard, _this.showChapterTransitionCard) || other.showChapterTransitionCard == _this.showChapterTransitionCard)&&(identical(other.pageTurnBoundarySwitchChapter, _this.pageTurnBoundarySwitchChapter) || other.pageTurnBoundarySwitchChapter == _this.pageTurnBoundarySwitchChapter)&&(identical(other.volumeKeyPageTurn, _this.volumeKeyPageTurn) || other.volumeKeyPageTurn == _this.volumeKeyPageTurn)&&(identical(other.volumeKeyPageTurnDistancePercent, _this.volumeKeyPageTurnDistancePercent) || other.volumeKeyPageTurnDistancePercent == _this.volumeKeyPageTurnDistancePercent)&&(identical(other.doubleTapZoom, _this.doubleTapZoom) || other.doubleTapZoom == _this.doubleTapZoom)&&(identical(other.doubleTapOpenMenu, _this.doubleTapOpenMenu) || other.doubleTapOpenMenu == _this.doubleTapOpenMenu)&&(identical(other.zoomedContinuousScroll, _this.zoomedContinuousScroll) || other.zoomedContinuousScroll == _this.zoomedContinuousScroll)&&(identical(other.pageInfoShowPage, _this.pageInfoShowPage) || other.pageInfoShowPage == _this.pageInfoShowPage)&&(identical(other.pageInfoShowNetwork, _this.pageInfoShowNetwork) || other.pageInfoShowNetwork == _this.pageInfoShowNetwork)&&(identical(other.pageInfoShowBattery, _this.pageInfoShowBattery) || other.pageInfoShowBattery == _this.pageInfoShowBattery)&&(identical(other.pageInfoShowTime, _this.pageInfoShowTime) || other.pageInfoShowTime == _this.pageInfoShowTime)&&(identical(other.pageInfoVerticalPosition, _this.pageInfoVerticalPosition) || other.pageInfoVerticalPosition == _this.pageInfoVerticalPosition)&&(identical(other.pageInfoTopInStatusBar, _this.pageInfoTopInStatusBar) || other.pageInfoTopInStatusBar == _this.pageInfoTopInStatusBar)&&(identical(other.pageInfoHorizontalPosition, _this.pageInfoHorizontalPosition) || other.pageInfoHorizontalPosition == _this.pageInfoHorizontalPosition)&&(identical(other.pageInfoEdgePadding, _this.pageInfoEdgePadding) || other.pageInfoEdgePadding == _this.pageInfoEdgePadding)&&(identical(other.pageInfoOpacityPercent, _this.pageInfoOpacityPercent) || other.pageInfoOpacityPercent == _this.pageInfoOpacityPercent)&&(identical(other.pageInfoFontSize, _this.pageInfoFontSize) || other.pageInfoFontSize == _this.pageInfoFontSize)&&(identical(other.imageDecodeMode, _this.imageDecodeMode) || other.imageDecodeMode == _this.imageDecodeMode)&&(identical(other.showBottomProgressBar, _this.showBottomProgressBar) || other.showBottomProgressBar == _this.showBottomProgressBar)&&(identical(other.bottomProgressBarGlow, _this.bottomProgressBarGlow) || other.bottomProgressBarGlow == _this.bottomProgressBarGlow)&&(identical(other.hoverRevealEnabled, _this.hoverRevealEnabled) || other.hoverRevealEnabled == _this.hoverRevealEnabled)&&(identical(other.hoverRevealTop, _this.hoverRevealTop) || other.hoverRevealTop == _this.hoverRevealTop)&&(identical(other.hoverRevealBottom, _this.hoverRevealBottom) || other.hoverRevealBottom == _this.hoverRevealBottom)&&(identical(other.hoverTriggerAreaTop, _this.hoverTriggerAreaTop) || other.hoverTriggerAreaTop == _this.hoverTriggerAreaTop)&&(identical(other.hoverTriggerAreaBottom, _this.hoverTriggerAreaBottom) || other.hoverTriggerAreaBottom == _this.hoverTriggerAreaBottom)&&(identical(other.hoverHideDelayMs, _this.hoverHideDelayMs) || other.hoverHideDelayMs == _this.hoverHideDelayMs)&&(identical(other.hoverShowVisualIndicator, _this.hoverShowVisualIndicator) || other.hoverShowVisualIndicator == _this.hoverShowVisualIndicator)&&(identical(other.centerTapToggleBars, _this.centerTapToggleBars) || other.centerTapToggleBars == _this.centerTapToggleBars)&&(identical(other.topBarPinned, _this.topBarPinned) || other.topBarPinned == _this.topBarPinned)&&(identical(other.bottomBarPinned, _this.bottomBarPinned) || other.bottomBarPinned == _this.bottomBarPinned)&&(identical(other.showThumbnailStrip, _this.showThumbnailStrip) || other.showThumbnailStrip == _this.showThumbnailStrip)&&(identical(other.thumbnailStripOriginalAspectRatio, _this.thumbnailStripOriginalAspectRatio) || other.thumbnailStripOriginalAspectRatio == _this.thumbnailStripOriginalAspectRatio)&&(identical(other.transparentTopBar, _this.transparentTopBar) || other.transparentTopBar == _this.transparentTopBar)&&(identical(other.topBarScrimOpacityPercent, _this.topBarScrimOpacityPercent) || other.topBarScrimOpacityPercent == _this.topBarScrimOpacityPercent)&&(identical(other.readingDirectionToggle, _this.readingDirectionToggle) || other.readingDirectionToggle == _this.readingDirectionToggle)&&(identical(other.readerFitMode, _this.readerFitMode) || other.readerFitMode == _this.readerFitMode)&&(identical(other.readerAutoRotation, _this.readerAutoRotation) || other.readerAutoRotation == _this.readerAutoRotation)&&(identical(other.readerWidePageStretch, _this.readerWidePageStretch) || other.readerWidePageStretch == _this.readerWidePageStretch)&&(identical(other.swipePreviewEnabled, _this.swipePreviewEnabled) || other.swipePreviewEnabled == _this.swipePreviewEnabled)&&(identical(other.readerPageOrderMode, _this.readerPageOrderMode) || other.readerPageOrderMode == _this.readerPageOrderMode)&&(identical(other.slideshowEnabled, _this.slideshowEnabled) || other.slideshowEnabled == _this.slideshowEnabled)&&(identical(other.slideshowEndAction, _this.slideshowEndAction) || other.slideshowEndAction == _this.slideshowEndAction)&&(identical(other.slideshowIntervalMs, _this.slideshowIntervalMs) || other.slideshowIntervalMs == _this.slideshowIntervalMs)&&(identical(other.slideshowColumnStepPercent, _this.slideshowColumnStepPercent) || other.slideshowColumnStepPercent == _this.slideshowColumnStepPercent)&&(identical(other.slideshowShowProgress, _this.slideshowShowProgress) || other.slideshowShowProgress == _this.slideshowShowProgress)&&(identical(other.magnifierEnabled, _this.magnifierEnabled) || other.magnifierEnabled == _this.magnifierEnabled)&&(identical(other.magnifierMode, _this.magnifierMode) || other.magnifierMode == _this.magnifierMode)&&(identical(other.magnifierZoomPercent, _this.magnifierZoomPercent) || other.magnifierZoomPercent == _this.magnifierZoomPercent)&&(identical(other.magnifierSizeLogical, _this.magnifierSizeLogical) || other.magnifierSizeLogical == _this.magnifierSizeLogical)&&(identical(other.magnifierLocked, _this.magnifierLocked) || other.magnifierLocked == _this.magnifierLocked));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as ReadSettingState;
  return Object.hashAll([runtimeType,_this.noAnimation,_this.keyboardPageTurnPagesPerSecond,_this.keyboardPageTurnHoldDelayMs,_this.comicReadTopContainer,_this.readMode,_this.tapPageTurnMode,_this.tapPageTurnInWebtoon,_this.reverseHorizontalPageTurn,_this.readerBackgroundMode,_this.readerAmbientDimPercent,_this.readFilterEnabled,_this.readFilterOpacityPercent,_this.einkOptimization,_this.einkDelayMs,_this.autoTrimPageMargins,_this.autoScroll,_this.autoScrollHidePauseButton,_this.autoScrollSmooth,_this.autoScrollColumnIntervalMs,_this.autoScrollPageIntervalMs,_this.autoScrollColumnDistancePercent,_this.preloadImageCount,_this.preloadChapterCount,_this.readWhileDownloading,_this.landscapeReader,_this.showStatusBar,_this.autoDoublePageInLandscape,_this.doublePageMode,_this.doublePageSeamless,_this.doublePageLeadingBlank,_this.splitLandscapePages,_this.landscapeSplitDirection,_this.sidePaddingEnabled,_this.sidePaddingPercent,_this.showChapterTransitionCard,_this.pageTurnBoundarySwitchChapter,_this.volumeKeyPageTurn,_this.volumeKeyPageTurnDistancePercent,_this.doubleTapZoom,_this.doubleTapOpenMenu,_this.zoomedContinuousScroll,_this.pageInfoShowPage,_this.pageInfoShowNetwork,_this.pageInfoShowBattery,_this.pageInfoShowTime,_this.pageInfoVerticalPosition,_this.pageInfoTopInStatusBar,_this.pageInfoHorizontalPosition,_this.pageInfoEdgePadding,_this.pageInfoOpacityPercent,_this.pageInfoFontSize,_this.imageDecodeMode,_this.showBottomProgressBar,_this.bottomProgressBarGlow,_this.hoverRevealEnabled,_this.hoverRevealTop,_this.hoverRevealBottom,_this.hoverTriggerAreaTop,_this.hoverTriggerAreaBottom,_this.hoverHideDelayMs,_this.hoverShowVisualIndicator,_this.centerTapToggleBars,_this.topBarPinned,_this.bottomBarPinned,_this.showThumbnailStrip,_this.thumbnailStripOriginalAspectRatio,_this.transparentTopBar,_this.topBarScrimOpacityPercent,_this.readingDirectionToggle,_this.readerFitMode,_this.readerAutoRotation,_this.readerWidePageStretch,_this.swipePreviewEnabled,_this.readerPageOrderMode,_this.slideshowEnabled,_this.slideshowEndAction,_this.slideshowIntervalMs,_this.slideshowColumnStepPercent,_this.slideshowShowProgress,_this.magnifierEnabled,_this.magnifierMode,_this.magnifierZoomPercent,_this.magnifierSizeLogical,_this.magnifierLocked]);
}

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
  final _this = this as ReadSettingState;
  return 'ReadSettingState(noAnimation: ${_this.noAnimation}, keyboardPageTurnPagesPerSecond: ${_this.keyboardPageTurnPagesPerSecond}, keyboardPageTurnHoldDelayMs: ${_this.keyboardPageTurnHoldDelayMs}, comicReadTopContainer: ${_this.comicReadTopContainer}, readMode: ${_this.readMode}, tapPageTurnMode: ${_this.tapPageTurnMode}, tapPageTurnInWebtoon: ${_this.tapPageTurnInWebtoon}, reverseHorizontalPageTurn: ${_this.reverseHorizontalPageTurn}, readerBackgroundMode: ${_this.readerBackgroundMode}, readerAmbientDimPercent: ${_this.readerAmbientDimPercent}, readFilterEnabled: ${_this.readFilterEnabled}, readFilterOpacityPercent: ${_this.readFilterOpacityPercent}, einkOptimization: ${_this.einkOptimization}, einkDelayMs: ${_this.einkDelayMs}, autoTrimPageMargins: ${_this.autoTrimPageMargins}, autoScroll: ${_this.autoScroll}, autoScrollHidePauseButton: ${_this.autoScrollHidePauseButton}, autoScrollSmooth: ${_this.autoScrollSmooth}, autoScrollColumnIntervalMs: ${_this.autoScrollColumnIntervalMs}, autoScrollPageIntervalMs: ${_this.autoScrollPageIntervalMs}, autoScrollColumnDistancePercent: ${_this.autoScrollColumnDistancePercent}, preloadImageCount: ${_this.preloadImageCount}, preloadChapterCount: ${_this.preloadChapterCount}, readWhileDownloading: ${_this.readWhileDownloading}, landscapeReader: ${_this.landscapeReader}, showStatusBar: ${_this.showStatusBar}, autoDoublePageInLandscape: ${_this.autoDoublePageInLandscape}, doublePageMode: ${_this.doublePageMode}, doublePageSeamless: ${_this.doublePageSeamless}, doublePageLeadingBlank: ${_this.doublePageLeadingBlank}, splitLandscapePages: ${_this.splitLandscapePages}, landscapeSplitDirection: ${_this.landscapeSplitDirection}, sidePaddingEnabled: ${_this.sidePaddingEnabled}, sidePaddingPercent: ${_this.sidePaddingPercent}, showChapterTransitionCard: ${_this.showChapterTransitionCard}, pageTurnBoundarySwitchChapter: ${_this.pageTurnBoundarySwitchChapter}, volumeKeyPageTurn: ${_this.volumeKeyPageTurn}, volumeKeyPageTurnDistancePercent: ${_this.volumeKeyPageTurnDistancePercent}, doubleTapZoom: ${_this.doubleTapZoom}, doubleTapOpenMenu: ${_this.doubleTapOpenMenu}, zoomedContinuousScroll: ${_this.zoomedContinuousScroll}, pageInfoShowPage: ${_this.pageInfoShowPage}, pageInfoShowNetwork: ${_this.pageInfoShowNetwork}, pageInfoShowBattery: ${_this.pageInfoShowBattery}, pageInfoShowTime: ${_this.pageInfoShowTime}, pageInfoVerticalPosition: ${_this.pageInfoVerticalPosition}, pageInfoTopInStatusBar: ${_this.pageInfoTopInStatusBar}, pageInfoHorizontalPosition: ${_this.pageInfoHorizontalPosition}, pageInfoEdgePadding: ${_this.pageInfoEdgePadding}, pageInfoOpacityPercent: ${_this.pageInfoOpacityPercent}, pageInfoFontSize: ${_this.pageInfoFontSize}, imageDecodeMode: ${_this.imageDecodeMode}, showBottomProgressBar: ${_this.showBottomProgressBar}, bottomProgressBarGlow: ${_this.bottomProgressBarGlow}, hoverRevealEnabled: ${_this.hoverRevealEnabled}, hoverRevealTop: ${_this.hoverRevealTop}, hoverRevealBottom: ${_this.hoverRevealBottom}, hoverTriggerAreaTop: ${_this.hoverTriggerAreaTop}, hoverTriggerAreaBottom: ${_this.hoverTriggerAreaBottom}, hoverHideDelayMs: ${_this.hoverHideDelayMs}, hoverShowVisualIndicator: ${_this.hoverShowVisualIndicator}, centerTapToggleBars: ${_this.centerTapToggleBars}, topBarPinned: ${_this.topBarPinned}, bottomBarPinned: ${_this.bottomBarPinned}, showThumbnailStrip: ${_this.showThumbnailStrip}, thumbnailStripOriginalAspectRatio: ${_this.thumbnailStripOriginalAspectRatio}, transparentTopBar: ${_this.transparentTopBar}, topBarScrimOpacityPercent: ${_this.topBarScrimOpacityPercent}, readingDirectionToggle: ${_this.readingDirectionToggle}, readerFitMode: ${_this.readerFitMode}, readerAutoRotation: ${_this.readerAutoRotation}, readerWidePageStretch: ${_this.readerWidePageStretch}, swipePreviewEnabled: ${_this.swipePreviewEnabled}, readerPageOrderMode: ${_this.readerPageOrderMode}, slideshowEnabled: ${_this.slideshowEnabled}, slideshowEndAction: ${_this.slideshowEndAction}, slideshowIntervalMs: ${_this.slideshowIntervalMs}, slideshowColumnStepPercent: ${_this.slideshowColumnStepPercent}, slideshowShowProgress: ${_this.slideshowShowProgress}, magnifierEnabled: ${_this.magnifierEnabled}, magnifierMode: ${_this.magnifierMode}, magnifierZoomPercent: ${_this.magnifierZoomPercent}, magnifierSizeLogical: ${_this.magnifierSizeLogical}, magnifierLocked: ${_this.magnifierLocked})';
}


}

/// @nodoc
abstract mixin class $ReadSettingStateCopyWith<$Res>  {
  factory $ReadSettingStateCopyWith(ReadSettingState value, $Res Function(ReadSettingState) _then) = _$ReadSettingStateCopyWithImpl;
@useResult
$Res call({
 bool noAnimation, double keyboardPageTurnPagesPerSecond, int keyboardPageTurnHoldDelayMs, bool comicReadTopContainer, int readMode, ReaderTapPageTurnMode tapPageTurnMode, bool tapPageTurnInWebtoon, bool reverseHorizontalPageTurn,@JsonKey(unknownEnumValue: ReaderBackgroundMode.auto) ReaderBackgroundMode readerBackgroundMode, int readerAmbientDimPercent, bool readFilterEnabled, int readFilterOpacityPercent, bool einkOptimization, int einkDelayMs, bool autoTrimPageMargins, bool autoScroll, bool autoScrollHidePauseButton, bool autoScrollSmooth, int autoScrollColumnIntervalMs, int autoScrollPageIntervalMs, int autoScrollColumnDistancePercent, int preloadImageCount, int preloadChapterCount, bool readWhileDownloading, bool landscapeReader, bool showStatusBar, bool autoDoublePageInLandscape, bool doublePageMode, bool doublePageSeamless, bool doublePageLeadingBlank, bool splitLandscapePages, int landscapeSplitDirection, bool sidePaddingEnabled, int sidePaddingPercent, bool showChapterTransitionCard, bool pageTurnBoundarySwitchChapter, bool volumeKeyPageTurn, int volumeKeyPageTurnDistancePercent, bool doubleTapZoom, bool doubleTapOpenMenu, bool zoomedContinuousScroll, bool pageInfoShowPage, bool pageInfoShowNetwork, bool pageInfoShowBattery, bool pageInfoShowTime, ReaderInfoVerticalPosition pageInfoVerticalPosition, bool pageInfoTopInStatusBar, ReaderInfoHorizontalPosition pageInfoHorizontalPosition, int pageInfoEdgePadding, int pageInfoOpacityPercent, int pageInfoFontSize, ReaderImageDecodeMode imageDecodeMode, bool showBottomProgressBar, bool bottomProgressBarGlow, bool hoverRevealEnabled, bool hoverRevealTop, bool hoverRevealBottom, int hoverTriggerAreaTop, int hoverTriggerAreaBottom, int hoverHideDelayMs, bool hoverShowVisualIndicator, bool centerTapToggleBars, bool topBarPinned, bool bottomBarPinned, bool showThumbnailStrip, bool thumbnailStripOriginalAspectRatio, bool transparentTopBar, int topBarScrimOpacityPercent, bool readingDirectionToggle, ReaderFitMode readerFitMode, ReaderAutoRotation readerAutoRotation, ReaderWidePageStretch readerWidePageStretch, bool swipePreviewEnabled,@JsonKey(unknownEnumValue: ReaderPageOrderMode.source) ReaderPageOrderMode readerPageOrderMode, bool slideshowEnabled,@JsonKey(unknownEnumValue: ReaderSlideshowEndAction.stop) ReaderSlideshowEndAction slideshowEndAction, int slideshowIntervalMs, int slideshowColumnStepPercent, bool slideshowShowProgress, bool magnifierEnabled,@JsonKey(unknownEnumValue: ReaderMagnifierMode.auto) ReaderMagnifierMode magnifierMode, int magnifierZoomPercent, int magnifierSizeLogical, bool magnifierLocked
});




}
/// @nodoc
class _$ReadSettingStateCopyWithImpl<$Res>
    implements $ReadSettingStateCopyWith<$Res> {
  _$ReadSettingStateCopyWithImpl(this._self, this._then);

  final ReadSettingState _self;
  final $Res Function(ReadSettingState) _then;

/// Create a copy of ReadSettingState
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? noAnimation = null,Object? keyboardPageTurnPagesPerSecond = null,Object? keyboardPageTurnHoldDelayMs = null,Object? comicReadTopContainer = null,Object? readMode = null,Object? tapPageTurnMode = null,Object? tapPageTurnInWebtoon = null,Object? reverseHorizontalPageTurn = null,Object? readerBackgroundMode = null,Object? readerAmbientDimPercent = null,Object? readFilterEnabled = null,Object? readFilterOpacityPercent = null,Object? einkOptimization = null,Object? einkDelayMs = null,Object? autoTrimPageMargins = null,Object? autoScroll = null,Object? autoScrollHidePauseButton = null,Object? autoScrollSmooth = null,Object? autoScrollColumnIntervalMs = null,Object? autoScrollPageIntervalMs = null,Object? autoScrollColumnDistancePercent = null,Object? preloadImageCount = null,Object? preloadChapterCount = null,Object? readWhileDownloading = null,Object? landscapeReader = null,Object? showStatusBar = null,Object? autoDoublePageInLandscape = null,Object? doublePageMode = null,Object? doublePageSeamless = null,Object? doublePageLeadingBlank = null,Object? splitLandscapePages = null,Object? landscapeSplitDirection = null,Object? sidePaddingEnabled = null,Object? sidePaddingPercent = null,Object? showChapterTransitionCard = null,Object? pageTurnBoundarySwitchChapter = null,Object? volumeKeyPageTurn = null,Object? volumeKeyPageTurnDistancePercent = null,Object? doubleTapZoom = null,Object? doubleTapOpenMenu = null,Object? zoomedContinuousScroll = null,Object? pageInfoShowPage = null,Object? pageInfoShowNetwork = null,Object? pageInfoShowBattery = null,Object? pageInfoShowTime = null,Object? pageInfoVerticalPosition = null,Object? pageInfoTopInStatusBar = null,Object? pageInfoHorizontalPosition = null,Object? pageInfoEdgePadding = null,Object? pageInfoOpacityPercent = null,Object? pageInfoFontSize = null,Object? imageDecodeMode = null,Object? showBottomProgressBar = null,Object? bottomProgressBarGlow = null,Object? hoverRevealEnabled = null,Object? hoverRevealTop = null,Object? hoverRevealBottom = null,Object? hoverTriggerAreaTop = null,Object? hoverTriggerAreaBottom = null,Object? hoverHideDelayMs = null,Object? hoverShowVisualIndicator = null,Object? centerTapToggleBars = null,Object? topBarPinned = null,Object? bottomBarPinned = null,Object? showThumbnailStrip = null,Object? thumbnailStripOriginalAspectRatio = null,Object? transparentTopBar = null,Object? topBarScrimOpacityPercent = null,Object? readingDirectionToggle = null,Object? readerFitMode = null,Object? readerAutoRotation = null,Object? readerWidePageStretch = null,Object? swipePreviewEnabled = null,Object? readerPageOrderMode = null,Object? slideshowEnabled = null,Object? slideshowEndAction = null,Object? slideshowIntervalMs = null,Object? slideshowColumnStepPercent = null,Object? slideshowShowProgress = null,Object? magnifierEnabled = null,Object? magnifierMode = null,Object? magnifierZoomPercent = null,Object? magnifierSizeLogical = null,Object? magnifierLocked = null,}) {
  return _then(ReadSettingState(
noAnimation: null == noAnimation ? _self.noAnimation : noAnimation // ignore: cast_nullable_to_non_nullable
as bool,keyboardPageTurnPagesPerSecond: null == keyboardPageTurnPagesPerSecond ? _self.keyboardPageTurnPagesPerSecond : keyboardPageTurnPagesPerSecond // ignore: cast_nullable_to_non_nullable
as double,keyboardPageTurnHoldDelayMs: null == keyboardPageTurnHoldDelayMs ? _self.keyboardPageTurnHoldDelayMs : keyboardPageTurnHoldDelayMs // ignore: cast_nullable_to_non_nullable
as int,comicReadTopContainer: null == comicReadTopContainer ? _self.comicReadTopContainer : comicReadTopContainer // ignore: cast_nullable_to_non_nullable
as bool,readMode: null == readMode ? _self.readMode : readMode // ignore: cast_nullable_to_non_nullable
as int,tapPageTurnMode: null == tapPageTurnMode ? _self.tapPageTurnMode : tapPageTurnMode // ignore: cast_nullable_to_non_nullable
as ReaderTapPageTurnMode,tapPageTurnInWebtoon: null == tapPageTurnInWebtoon ? _self.tapPageTurnInWebtoon : tapPageTurnInWebtoon // ignore: cast_nullable_to_non_nullable
as bool,reverseHorizontalPageTurn: null == reverseHorizontalPageTurn ? _self.reverseHorizontalPageTurn : reverseHorizontalPageTurn // ignore: cast_nullable_to_non_nullable
as bool,readerBackgroundMode: null == readerBackgroundMode ? _self.readerBackgroundMode : readerBackgroundMode // ignore: cast_nullable_to_non_nullable
as ReaderBackgroundMode,readerAmbientDimPercent: null == readerAmbientDimPercent ? _self.readerAmbientDimPercent : readerAmbientDimPercent // ignore: cast_nullable_to_non_nullable
as int,readFilterEnabled: null == readFilterEnabled ? _self.readFilterEnabled : readFilterEnabled // ignore: cast_nullable_to_non_nullable
as bool,readFilterOpacityPercent: null == readFilterOpacityPercent ? _self.readFilterOpacityPercent : readFilterOpacityPercent // ignore: cast_nullable_to_non_nullable
as int,einkOptimization: null == einkOptimization ? _self.einkOptimization : einkOptimization // ignore: cast_nullable_to_non_nullable
as bool,einkDelayMs: null == einkDelayMs ? _self.einkDelayMs : einkDelayMs // ignore: cast_nullable_to_non_nullable
as int,autoTrimPageMargins: null == autoTrimPageMargins ? _self.autoTrimPageMargins : autoTrimPageMargins // ignore: cast_nullable_to_non_nullable
as bool,autoScroll: null == autoScroll ? _self.autoScroll : autoScroll // ignore: cast_nullable_to_non_nullable
as bool,autoScrollHidePauseButton: null == autoScrollHidePauseButton ? _self.autoScrollHidePauseButton : autoScrollHidePauseButton // ignore: cast_nullable_to_non_nullable
as bool,autoScrollSmooth: null == autoScrollSmooth ? _self.autoScrollSmooth : autoScrollSmooth // ignore: cast_nullable_to_non_nullable
as bool,autoScrollColumnIntervalMs: null == autoScrollColumnIntervalMs ? _self.autoScrollColumnIntervalMs : autoScrollColumnIntervalMs // ignore: cast_nullable_to_non_nullable
as int,autoScrollPageIntervalMs: null == autoScrollPageIntervalMs ? _self.autoScrollPageIntervalMs : autoScrollPageIntervalMs // ignore: cast_nullable_to_non_nullable
as int,autoScrollColumnDistancePercent: null == autoScrollColumnDistancePercent ? _self.autoScrollColumnDistancePercent : autoScrollColumnDistancePercent // ignore: cast_nullable_to_non_nullable
as int,preloadImageCount: null == preloadImageCount ? _self.preloadImageCount : preloadImageCount // ignore: cast_nullable_to_non_nullable
as int,preloadChapterCount: null == preloadChapterCount ? _self.preloadChapterCount : preloadChapterCount // ignore: cast_nullable_to_non_nullable
as int,readWhileDownloading: null == readWhileDownloading ? _self.readWhileDownloading : readWhileDownloading // ignore: cast_nullable_to_non_nullable
as bool,landscapeReader: null == landscapeReader ? _self.landscapeReader : landscapeReader // ignore: cast_nullable_to_non_nullable
as bool,showStatusBar: null == showStatusBar ? _self.showStatusBar : showStatusBar // ignore: cast_nullable_to_non_nullable
as bool,autoDoublePageInLandscape: null == autoDoublePageInLandscape ? _self.autoDoublePageInLandscape : autoDoublePageInLandscape // ignore: cast_nullable_to_non_nullable
as bool,doublePageMode: null == doublePageMode ? _self.doublePageMode : doublePageMode // ignore: cast_nullable_to_non_nullable
as bool,doublePageSeamless: null == doublePageSeamless ? _self.doublePageSeamless : doublePageSeamless // ignore: cast_nullable_to_non_nullable
as bool,doublePageLeadingBlank: null == doublePageLeadingBlank ? _self.doublePageLeadingBlank : doublePageLeadingBlank // ignore: cast_nullable_to_non_nullable
as bool,splitLandscapePages: null == splitLandscapePages ? _self.splitLandscapePages : splitLandscapePages // ignore: cast_nullable_to_non_nullable
as bool,landscapeSplitDirection: null == landscapeSplitDirection ? _self.landscapeSplitDirection : landscapeSplitDirection // ignore: cast_nullable_to_non_nullable
as int,sidePaddingEnabled: null == sidePaddingEnabled ? _self.sidePaddingEnabled : sidePaddingEnabled // ignore: cast_nullable_to_non_nullable
as bool,sidePaddingPercent: null == sidePaddingPercent ? _self.sidePaddingPercent : sidePaddingPercent // ignore: cast_nullable_to_non_nullable
as int,showChapterTransitionCard: null == showChapterTransitionCard ? _self.showChapterTransitionCard : showChapterTransitionCard // ignore: cast_nullable_to_non_nullable
as bool,pageTurnBoundarySwitchChapter: null == pageTurnBoundarySwitchChapter ? _self.pageTurnBoundarySwitchChapter : pageTurnBoundarySwitchChapter // ignore: cast_nullable_to_non_nullable
as bool,volumeKeyPageTurn: null == volumeKeyPageTurn ? _self.volumeKeyPageTurn : volumeKeyPageTurn // ignore: cast_nullable_to_non_nullable
as bool,volumeKeyPageTurnDistancePercent: null == volumeKeyPageTurnDistancePercent ? _self.volumeKeyPageTurnDistancePercent : volumeKeyPageTurnDistancePercent // ignore: cast_nullable_to_non_nullable
as int,doubleTapZoom: null == doubleTapZoom ? _self.doubleTapZoom : doubleTapZoom // ignore: cast_nullable_to_non_nullable
as bool,doubleTapOpenMenu: null == doubleTapOpenMenu ? _self.doubleTapOpenMenu : doubleTapOpenMenu // ignore: cast_nullable_to_non_nullable
as bool,zoomedContinuousScroll: null == zoomedContinuousScroll ? _self.zoomedContinuousScroll : zoomedContinuousScroll // ignore: cast_nullable_to_non_nullable
as bool,pageInfoShowPage: null == pageInfoShowPage ? _self.pageInfoShowPage : pageInfoShowPage // ignore: cast_nullable_to_non_nullable
as bool,pageInfoShowNetwork: null == pageInfoShowNetwork ? _self.pageInfoShowNetwork : pageInfoShowNetwork // ignore: cast_nullable_to_non_nullable
as bool,pageInfoShowBattery: null == pageInfoShowBattery ? _self.pageInfoShowBattery : pageInfoShowBattery // ignore: cast_nullable_to_non_nullable
as bool,pageInfoShowTime: null == pageInfoShowTime ? _self.pageInfoShowTime : pageInfoShowTime // ignore: cast_nullable_to_non_nullable
as bool,pageInfoVerticalPosition: null == pageInfoVerticalPosition ? _self.pageInfoVerticalPosition : pageInfoVerticalPosition // ignore: cast_nullable_to_non_nullable
as ReaderInfoVerticalPosition,pageInfoTopInStatusBar: null == pageInfoTopInStatusBar ? _self.pageInfoTopInStatusBar : pageInfoTopInStatusBar // ignore: cast_nullable_to_non_nullable
as bool,pageInfoHorizontalPosition: null == pageInfoHorizontalPosition ? _self.pageInfoHorizontalPosition : pageInfoHorizontalPosition // ignore: cast_nullable_to_non_nullable
as ReaderInfoHorizontalPosition,pageInfoEdgePadding: null == pageInfoEdgePadding ? _self.pageInfoEdgePadding : pageInfoEdgePadding // ignore: cast_nullable_to_non_nullable
as int,pageInfoOpacityPercent: null == pageInfoOpacityPercent ? _self.pageInfoOpacityPercent : pageInfoOpacityPercent // ignore: cast_nullable_to_non_nullable
as int,pageInfoFontSize: null == pageInfoFontSize ? _self.pageInfoFontSize : pageInfoFontSize // ignore: cast_nullable_to_non_nullable
as int,imageDecodeMode: null == imageDecodeMode ? _self.imageDecodeMode : imageDecodeMode // ignore: cast_nullable_to_non_nullable
as ReaderImageDecodeMode,showBottomProgressBar: null == showBottomProgressBar ? _self.showBottomProgressBar : showBottomProgressBar // ignore: cast_nullable_to_non_nullable
as bool,bottomProgressBarGlow: null == bottomProgressBarGlow ? _self.bottomProgressBarGlow : bottomProgressBarGlow // ignore: cast_nullable_to_non_nullable
as bool,hoverRevealEnabled: null == hoverRevealEnabled ? _self.hoverRevealEnabled : hoverRevealEnabled // ignore: cast_nullable_to_non_nullable
as bool,hoverRevealTop: null == hoverRevealTop ? _self.hoverRevealTop : hoverRevealTop // ignore: cast_nullable_to_non_nullable
as bool,hoverRevealBottom: null == hoverRevealBottom ? _self.hoverRevealBottom : hoverRevealBottom // ignore: cast_nullable_to_non_nullable
as bool,hoverTriggerAreaTop: null == hoverTriggerAreaTop ? _self.hoverTriggerAreaTop : hoverTriggerAreaTop // ignore: cast_nullable_to_non_nullable
as int,hoverTriggerAreaBottom: null == hoverTriggerAreaBottom ? _self.hoverTriggerAreaBottom : hoverTriggerAreaBottom // ignore: cast_nullable_to_non_nullable
as int,hoverHideDelayMs: null == hoverHideDelayMs ? _self.hoverHideDelayMs : hoverHideDelayMs // ignore: cast_nullable_to_non_nullable
as int,hoverShowVisualIndicator: null == hoverShowVisualIndicator ? _self.hoverShowVisualIndicator : hoverShowVisualIndicator // ignore: cast_nullable_to_non_nullable
as bool,centerTapToggleBars: null == centerTapToggleBars ? _self.centerTapToggleBars : centerTapToggleBars // ignore: cast_nullable_to_non_nullable
as bool,topBarPinned: null == topBarPinned ? _self.topBarPinned : topBarPinned // ignore: cast_nullable_to_non_nullable
as bool,bottomBarPinned: null == bottomBarPinned ? _self.bottomBarPinned : bottomBarPinned // ignore: cast_nullable_to_non_nullable
as bool,showThumbnailStrip: null == showThumbnailStrip ? _self.showThumbnailStrip : showThumbnailStrip // ignore: cast_nullable_to_non_nullable
as bool,thumbnailStripOriginalAspectRatio: null == thumbnailStripOriginalAspectRatio ? _self.thumbnailStripOriginalAspectRatio : thumbnailStripOriginalAspectRatio // ignore: cast_nullable_to_non_nullable
as bool,transparentTopBar: null == transparentTopBar ? _self.transparentTopBar : transparentTopBar // ignore: cast_nullable_to_non_nullable
as bool,topBarScrimOpacityPercent: null == topBarScrimOpacityPercent ? _self.topBarScrimOpacityPercent : topBarScrimOpacityPercent // ignore: cast_nullable_to_non_nullable
as int,readingDirectionToggle: null == readingDirectionToggle ? _self.readingDirectionToggle : readingDirectionToggle // ignore: cast_nullable_to_non_nullable
as bool,readerFitMode: null == readerFitMode ? _self.readerFitMode : readerFitMode // ignore: cast_nullable_to_non_nullable
as ReaderFitMode,readerAutoRotation: null == readerAutoRotation ? _self.readerAutoRotation : readerAutoRotation // ignore: cast_nullable_to_non_nullable
as ReaderAutoRotation,readerWidePageStretch: null == readerWidePageStretch ? _self.readerWidePageStretch : readerWidePageStretch // ignore: cast_nullable_to_non_nullable
as ReaderWidePageStretch,swipePreviewEnabled: null == swipePreviewEnabled ? _self.swipePreviewEnabled : swipePreviewEnabled // ignore: cast_nullable_to_non_nullable
as bool,readerPageOrderMode: null == readerPageOrderMode ? _self.readerPageOrderMode : readerPageOrderMode // ignore: cast_nullable_to_non_nullable
as ReaderPageOrderMode,slideshowEnabled: null == slideshowEnabled ? _self.slideshowEnabled : slideshowEnabled // ignore: cast_nullable_to_non_nullable
as bool,slideshowEndAction: null == slideshowEndAction ? _self.slideshowEndAction : slideshowEndAction // ignore: cast_nullable_to_non_nullable
as ReaderSlideshowEndAction,slideshowIntervalMs: null == slideshowIntervalMs ? _self.slideshowIntervalMs : slideshowIntervalMs // ignore: cast_nullable_to_non_nullable
as int,slideshowColumnStepPercent: null == slideshowColumnStepPercent ? _self.slideshowColumnStepPercent : slideshowColumnStepPercent // ignore: cast_nullable_to_non_nullable
as int,slideshowShowProgress: null == slideshowShowProgress ? _self.slideshowShowProgress : slideshowShowProgress // ignore: cast_nullable_to_non_nullable
as bool,magnifierEnabled: null == magnifierEnabled ? _self.magnifierEnabled : magnifierEnabled // ignore: cast_nullable_to_non_nullable
as bool,magnifierMode: null == magnifierMode ? _self.magnifierMode : magnifierMode // ignore: cast_nullable_to_non_nullable
as ReaderMagnifierMode,magnifierZoomPercent: null == magnifierZoomPercent ? _self.magnifierZoomPercent : magnifierZoomPercent // ignore: cast_nullable_to_non_nullable
as int,magnifierSizeLogical: null == magnifierSizeLogical ? _self.magnifierSizeLogical : magnifierSizeLogical // ignore: cast_nullable_to_non_nullable
as int,magnifierLocked: null == magnifierLocked ? _self.magnifierLocked : magnifierLocked // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}


/// Adds pattern-matching-related methods to [ReadSettingState].
extension ReadSettingStatePatterns on ReadSettingState {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ReadSettingState value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ReadSettingState() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ReadSettingState value)  $default,){
final _that = this;
switch (_that) {
case _ReadSettingState():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ReadSettingState value)?  $default,){
final _that = this;
switch (_that) {
case _ReadSettingState() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( bool noAnimation,  double keyboardPageTurnPagesPerSecond,  int keyboardPageTurnHoldDelayMs,  bool comicReadTopContainer,  int readMode,  ReaderTapPageTurnMode tapPageTurnMode,  bool tapPageTurnInWebtoon,  bool reverseHorizontalPageTurn, @JsonKey(unknownEnumValue: ReaderBackgroundMode.auto)  ReaderBackgroundMode readerBackgroundMode,  int readerAmbientDimPercent,  bool readFilterEnabled,  int readFilterOpacityPercent,  bool einkOptimization,  int einkDelayMs,  bool autoTrimPageMargins,  bool autoScroll,  bool autoScrollHidePauseButton,  bool autoScrollSmooth,  int autoScrollColumnIntervalMs,  int autoScrollPageIntervalMs,  int autoScrollColumnDistancePercent,  int preloadImageCount,  int preloadChapterCount,  bool readWhileDownloading,  bool landscapeReader,  bool showStatusBar,  bool autoDoublePageInLandscape,  bool doublePageMode,  bool doublePageSeamless,  bool doublePageLeadingBlank,  bool splitLandscapePages,  int landscapeSplitDirection,  bool sidePaddingEnabled,  int sidePaddingPercent,  bool showChapterTransitionCard,  bool pageTurnBoundarySwitchChapter,  bool volumeKeyPageTurn,  int volumeKeyPageTurnDistancePercent,  bool doubleTapZoom,  bool doubleTapOpenMenu,  bool zoomedContinuousScroll,  bool pageInfoShowPage,  bool pageInfoShowNetwork,  bool pageInfoShowBattery,  bool pageInfoShowTime,  ReaderInfoVerticalPosition pageInfoVerticalPosition,  bool pageInfoTopInStatusBar,  ReaderInfoHorizontalPosition pageInfoHorizontalPosition,  int pageInfoEdgePadding,  int pageInfoOpacityPercent,  int pageInfoFontSize,  ReaderImageDecodeMode imageDecodeMode,  bool showBottomProgressBar,  bool bottomProgressBarGlow,  bool hoverRevealEnabled,  bool hoverRevealTop,  bool hoverRevealBottom,  int hoverTriggerAreaTop,  int hoverTriggerAreaBottom,  int hoverHideDelayMs,  bool hoverShowVisualIndicator,  bool centerTapToggleBars,  bool topBarPinned,  bool bottomBarPinned,  bool showThumbnailStrip,  bool thumbnailStripOriginalAspectRatio,  bool transparentTopBar,  int topBarScrimOpacityPercent,  bool readingDirectionToggle,  ReaderFitMode readerFitMode,  ReaderAutoRotation readerAutoRotation,  ReaderWidePageStretch readerWidePageStretch,  bool swipePreviewEnabled, @JsonKey(unknownEnumValue: ReaderPageOrderMode.source)  ReaderPageOrderMode readerPageOrderMode,  bool slideshowEnabled, @JsonKey(unknownEnumValue: ReaderSlideshowEndAction.stop)  ReaderSlideshowEndAction slideshowEndAction,  int slideshowIntervalMs,  int slideshowColumnStepPercent,  bool slideshowShowProgress,  bool magnifierEnabled, @JsonKey(unknownEnumValue: ReaderMagnifierMode.auto)  ReaderMagnifierMode magnifierMode,  int magnifierZoomPercent,  int magnifierSizeLogical,  bool magnifierLocked)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ReadSettingState() when $default != null:
return $default(_that.noAnimation,_that.keyboardPageTurnPagesPerSecond,_that.keyboardPageTurnHoldDelayMs,_that.comicReadTopContainer,_that.readMode,_that.tapPageTurnMode,_that.tapPageTurnInWebtoon,_that.reverseHorizontalPageTurn,_that.readerBackgroundMode,_that.readerAmbientDimPercent,_that.readFilterEnabled,_that.readFilterOpacityPercent,_that.einkOptimization,_that.einkDelayMs,_that.autoTrimPageMargins,_that.autoScroll,_that.autoScrollHidePauseButton,_that.autoScrollSmooth,_that.autoScrollColumnIntervalMs,_that.autoScrollPageIntervalMs,_that.autoScrollColumnDistancePercent,_that.preloadImageCount,_that.preloadChapterCount,_that.readWhileDownloading,_that.landscapeReader,_that.showStatusBar,_that.autoDoublePageInLandscape,_that.doublePageMode,_that.doublePageSeamless,_that.doublePageLeadingBlank,_that.splitLandscapePages,_that.landscapeSplitDirection,_that.sidePaddingEnabled,_that.sidePaddingPercent,_that.showChapterTransitionCard,_that.pageTurnBoundarySwitchChapter,_that.volumeKeyPageTurn,_that.volumeKeyPageTurnDistancePercent,_that.doubleTapZoom,_that.doubleTapOpenMenu,_that.zoomedContinuousScroll,_that.pageInfoShowPage,_that.pageInfoShowNetwork,_that.pageInfoShowBattery,_that.pageInfoShowTime,_that.pageInfoVerticalPosition,_that.pageInfoTopInStatusBar,_that.pageInfoHorizontalPosition,_that.pageInfoEdgePadding,_that.pageInfoOpacityPercent,_that.pageInfoFontSize,_that.imageDecodeMode,_that.showBottomProgressBar,_that.bottomProgressBarGlow,_that.hoverRevealEnabled,_that.hoverRevealTop,_that.hoverRevealBottom,_that.hoverTriggerAreaTop,_that.hoverTriggerAreaBottom,_that.hoverHideDelayMs,_that.hoverShowVisualIndicator,_that.centerTapToggleBars,_that.topBarPinned,_that.bottomBarPinned,_that.showThumbnailStrip,_that.thumbnailStripOriginalAspectRatio,_that.transparentTopBar,_that.topBarScrimOpacityPercent,_that.readingDirectionToggle,_that.readerFitMode,_that.readerAutoRotation,_that.readerWidePageStretch,_that.swipePreviewEnabled,_that.readerPageOrderMode,_that.slideshowEnabled,_that.slideshowEndAction,_that.slideshowIntervalMs,_that.slideshowColumnStepPercent,_that.slideshowShowProgress,_that.magnifierEnabled,_that.magnifierMode,_that.magnifierZoomPercent,_that.magnifierSizeLogical,_that.magnifierLocked);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( bool noAnimation,  double keyboardPageTurnPagesPerSecond,  int keyboardPageTurnHoldDelayMs,  bool comicReadTopContainer,  int readMode,  ReaderTapPageTurnMode tapPageTurnMode,  bool tapPageTurnInWebtoon,  bool reverseHorizontalPageTurn, @JsonKey(unknownEnumValue: ReaderBackgroundMode.auto)  ReaderBackgroundMode readerBackgroundMode,  int readerAmbientDimPercent,  bool readFilterEnabled,  int readFilterOpacityPercent,  bool einkOptimization,  int einkDelayMs,  bool autoTrimPageMargins,  bool autoScroll,  bool autoScrollHidePauseButton,  bool autoScrollSmooth,  int autoScrollColumnIntervalMs,  int autoScrollPageIntervalMs,  int autoScrollColumnDistancePercent,  int preloadImageCount,  int preloadChapterCount,  bool readWhileDownloading,  bool landscapeReader,  bool showStatusBar,  bool autoDoublePageInLandscape,  bool doublePageMode,  bool doublePageSeamless,  bool doublePageLeadingBlank,  bool splitLandscapePages,  int landscapeSplitDirection,  bool sidePaddingEnabled,  int sidePaddingPercent,  bool showChapterTransitionCard,  bool pageTurnBoundarySwitchChapter,  bool volumeKeyPageTurn,  int volumeKeyPageTurnDistancePercent,  bool doubleTapZoom,  bool doubleTapOpenMenu,  bool zoomedContinuousScroll,  bool pageInfoShowPage,  bool pageInfoShowNetwork,  bool pageInfoShowBattery,  bool pageInfoShowTime,  ReaderInfoVerticalPosition pageInfoVerticalPosition,  bool pageInfoTopInStatusBar,  ReaderInfoHorizontalPosition pageInfoHorizontalPosition,  int pageInfoEdgePadding,  int pageInfoOpacityPercent,  int pageInfoFontSize,  ReaderImageDecodeMode imageDecodeMode,  bool showBottomProgressBar,  bool bottomProgressBarGlow,  bool hoverRevealEnabled,  bool hoverRevealTop,  bool hoverRevealBottom,  int hoverTriggerAreaTop,  int hoverTriggerAreaBottom,  int hoverHideDelayMs,  bool hoverShowVisualIndicator,  bool centerTapToggleBars,  bool topBarPinned,  bool bottomBarPinned,  bool showThumbnailStrip,  bool thumbnailStripOriginalAspectRatio,  bool transparentTopBar,  int topBarScrimOpacityPercent,  bool readingDirectionToggle,  ReaderFitMode readerFitMode,  ReaderAutoRotation readerAutoRotation,  ReaderWidePageStretch readerWidePageStretch,  bool swipePreviewEnabled, @JsonKey(unknownEnumValue: ReaderPageOrderMode.source)  ReaderPageOrderMode readerPageOrderMode,  bool slideshowEnabled, @JsonKey(unknownEnumValue: ReaderSlideshowEndAction.stop)  ReaderSlideshowEndAction slideshowEndAction,  int slideshowIntervalMs,  int slideshowColumnStepPercent,  bool slideshowShowProgress,  bool magnifierEnabled, @JsonKey(unknownEnumValue: ReaderMagnifierMode.auto)  ReaderMagnifierMode magnifierMode,  int magnifierZoomPercent,  int magnifierSizeLogical,  bool magnifierLocked)  $default,) {final _that = this;
switch (_that) {
case _ReadSettingState():
return $default(_that.noAnimation,_that.keyboardPageTurnPagesPerSecond,_that.keyboardPageTurnHoldDelayMs,_that.comicReadTopContainer,_that.readMode,_that.tapPageTurnMode,_that.tapPageTurnInWebtoon,_that.reverseHorizontalPageTurn,_that.readerBackgroundMode,_that.readerAmbientDimPercent,_that.readFilterEnabled,_that.readFilterOpacityPercent,_that.einkOptimization,_that.einkDelayMs,_that.autoTrimPageMargins,_that.autoScroll,_that.autoScrollHidePauseButton,_that.autoScrollSmooth,_that.autoScrollColumnIntervalMs,_that.autoScrollPageIntervalMs,_that.autoScrollColumnDistancePercent,_that.preloadImageCount,_that.preloadChapterCount,_that.readWhileDownloading,_that.landscapeReader,_that.showStatusBar,_that.autoDoublePageInLandscape,_that.doublePageMode,_that.doublePageSeamless,_that.doublePageLeadingBlank,_that.splitLandscapePages,_that.landscapeSplitDirection,_that.sidePaddingEnabled,_that.sidePaddingPercent,_that.showChapterTransitionCard,_that.pageTurnBoundarySwitchChapter,_that.volumeKeyPageTurn,_that.volumeKeyPageTurnDistancePercent,_that.doubleTapZoom,_that.doubleTapOpenMenu,_that.zoomedContinuousScroll,_that.pageInfoShowPage,_that.pageInfoShowNetwork,_that.pageInfoShowBattery,_that.pageInfoShowTime,_that.pageInfoVerticalPosition,_that.pageInfoTopInStatusBar,_that.pageInfoHorizontalPosition,_that.pageInfoEdgePadding,_that.pageInfoOpacityPercent,_that.pageInfoFontSize,_that.imageDecodeMode,_that.showBottomProgressBar,_that.bottomProgressBarGlow,_that.hoverRevealEnabled,_that.hoverRevealTop,_that.hoverRevealBottom,_that.hoverTriggerAreaTop,_that.hoverTriggerAreaBottom,_that.hoverHideDelayMs,_that.hoverShowVisualIndicator,_that.centerTapToggleBars,_that.topBarPinned,_that.bottomBarPinned,_that.showThumbnailStrip,_that.thumbnailStripOriginalAspectRatio,_that.transparentTopBar,_that.topBarScrimOpacityPercent,_that.readingDirectionToggle,_that.readerFitMode,_that.readerAutoRotation,_that.readerWidePageStretch,_that.swipePreviewEnabled,_that.readerPageOrderMode,_that.slideshowEnabled,_that.slideshowEndAction,_that.slideshowIntervalMs,_that.slideshowColumnStepPercent,_that.slideshowShowProgress,_that.magnifierEnabled,_that.magnifierMode,_that.magnifierZoomPercent,_that.magnifierSizeLogical,_that.magnifierLocked);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( bool noAnimation,  double keyboardPageTurnPagesPerSecond,  int keyboardPageTurnHoldDelayMs,  bool comicReadTopContainer,  int readMode,  ReaderTapPageTurnMode tapPageTurnMode,  bool tapPageTurnInWebtoon,  bool reverseHorizontalPageTurn, @JsonKey(unknownEnumValue: ReaderBackgroundMode.auto)  ReaderBackgroundMode readerBackgroundMode,  int readerAmbientDimPercent,  bool readFilterEnabled,  int readFilterOpacityPercent,  bool einkOptimization,  int einkDelayMs,  bool autoTrimPageMargins,  bool autoScroll,  bool autoScrollHidePauseButton,  bool autoScrollSmooth,  int autoScrollColumnIntervalMs,  int autoScrollPageIntervalMs,  int autoScrollColumnDistancePercent,  int preloadImageCount,  int preloadChapterCount,  bool readWhileDownloading,  bool landscapeReader,  bool showStatusBar,  bool autoDoublePageInLandscape,  bool doublePageMode,  bool doublePageSeamless,  bool doublePageLeadingBlank,  bool splitLandscapePages,  int landscapeSplitDirection,  bool sidePaddingEnabled,  int sidePaddingPercent,  bool showChapterTransitionCard,  bool pageTurnBoundarySwitchChapter,  bool volumeKeyPageTurn,  int volumeKeyPageTurnDistancePercent,  bool doubleTapZoom,  bool doubleTapOpenMenu,  bool zoomedContinuousScroll,  bool pageInfoShowPage,  bool pageInfoShowNetwork,  bool pageInfoShowBattery,  bool pageInfoShowTime,  ReaderInfoVerticalPosition pageInfoVerticalPosition,  bool pageInfoTopInStatusBar,  ReaderInfoHorizontalPosition pageInfoHorizontalPosition,  int pageInfoEdgePadding,  int pageInfoOpacityPercent,  int pageInfoFontSize,  ReaderImageDecodeMode imageDecodeMode,  bool showBottomProgressBar,  bool bottomProgressBarGlow,  bool hoverRevealEnabled,  bool hoverRevealTop,  bool hoverRevealBottom,  int hoverTriggerAreaTop,  int hoverTriggerAreaBottom,  int hoverHideDelayMs,  bool hoverShowVisualIndicator,  bool centerTapToggleBars,  bool topBarPinned,  bool bottomBarPinned,  bool showThumbnailStrip,  bool thumbnailStripOriginalAspectRatio,  bool transparentTopBar,  int topBarScrimOpacityPercent,  bool readingDirectionToggle,  ReaderFitMode readerFitMode,  ReaderAutoRotation readerAutoRotation,  ReaderWidePageStretch readerWidePageStretch,  bool swipePreviewEnabled, @JsonKey(unknownEnumValue: ReaderPageOrderMode.source)  ReaderPageOrderMode readerPageOrderMode,  bool slideshowEnabled, @JsonKey(unknownEnumValue: ReaderSlideshowEndAction.stop)  ReaderSlideshowEndAction slideshowEndAction,  int slideshowIntervalMs,  int slideshowColumnStepPercent,  bool slideshowShowProgress,  bool magnifierEnabled, @JsonKey(unknownEnumValue: ReaderMagnifierMode.auto)  ReaderMagnifierMode magnifierMode,  int magnifierZoomPercent,  int magnifierSizeLogical,  bool magnifierLocked)?  $default,) {final _that = this;
switch (_that) {
case _ReadSettingState() when $default != null:
return $default(_that.noAnimation,_that.keyboardPageTurnPagesPerSecond,_that.keyboardPageTurnHoldDelayMs,_that.comicReadTopContainer,_that.readMode,_that.tapPageTurnMode,_that.tapPageTurnInWebtoon,_that.reverseHorizontalPageTurn,_that.readerBackgroundMode,_that.readerAmbientDimPercent,_that.readFilterEnabled,_that.readFilterOpacityPercent,_that.einkOptimization,_that.einkDelayMs,_that.autoTrimPageMargins,_that.autoScroll,_that.autoScrollHidePauseButton,_that.autoScrollSmooth,_that.autoScrollColumnIntervalMs,_that.autoScrollPageIntervalMs,_that.autoScrollColumnDistancePercent,_that.preloadImageCount,_that.preloadChapterCount,_that.readWhileDownloading,_that.landscapeReader,_that.showStatusBar,_that.autoDoublePageInLandscape,_that.doublePageMode,_that.doublePageSeamless,_that.doublePageLeadingBlank,_that.splitLandscapePages,_that.landscapeSplitDirection,_that.sidePaddingEnabled,_that.sidePaddingPercent,_that.showChapterTransitionCard,_that.pageTurnBoundarySwitchChapter,_that.volumeKeyPageTurn,_that.volumeKeyPageTurnDistancePercent,_that.doubleTapZoom,_that.doubleTapOpenMenu,_that.zoomedContinuousScroll,_that.pageInfoShowPage,_that.pageInfoShowNetwork,_that.pageInfoShowBattery,_that.pageInfoShowTime,_that.pageInfoVerticalPosition,_that.pageInfoTopInStatusBar,_that.pageInfoHorizontalPosition,_that.pageInfoEdgePadding,_that.pageInfoOpacityPercent,_that.pageInfoFontSize,_that.imageDecodeMode,_that.showBottomProgressBar,_that.bottomProgressBarGlow,_that.hoverRevealEnabled,_that.hoverRevealTop,_that.hoverRevealBottom,_that.hoverTriggerAreaTop,_that.hoverTriggerAreaBottom,_that.hoverHideDelayMs,_that.hoverShowVisualIndicator,_that.centerTapToggleBars,_that.topBarPinned,_that.bottomBarPinned,_that.showThumbnailStrip,_that.thumbnailStripOriginalAspectRatio,_that.transparentTopBar,_that.topBarScrimOpacityPercent,_that.readingDirectionToggle,_that.readerFitMode,_that.readerAutoRotation,_that.readerWidePageStretch,_that.swipePreviewEnabled,_that.readerPageOrderMode,_that.slideshowEnabled,_that.slideshowEndAction,_that.slideshowIntervalMs,_that.slideshowColumnStepPercent,_that.slideshowShowProgress,_that.magnifierEnabled,_that.magnifierMode,_that.magnifierZoomPercent,_that.magnifierSizeLogical,_that.magnifierLocked);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _ReadSettingState with DiagnosticableTreeMixin implements ReadSettingState {
  const _ReadSettingState({this.noAnimation = false, this.keyboardPageTurnPagesPerSecond = 4.0, this.keyboardPageTurnHoldDelayMs = 350, this.comicReadTopContainer = true, this.readMode = 0, this.tapPageTurnMode = ReaderTapPageTurnMode.rightHand, this.tapPageTurnInWebtoon = false, this.reverseHorizontalPageTurn = false, @JsonKey(unknownEnumValue: ReaderBackgroundMode.auto) this.readerBackgroundMode = ReaderBackgroundMode.auto, this.readerAmbientDimPercent = readerAmbientDimPercentDefault, this.readFilterEnabled = true, this.readFilterOpacityPercent = 50, this.einkOptimization = false, this.einkDelayMs = 120, this.autoTrimPageMargins = false, this.autoScroll = false, this.autoScrollHidePauseButton = false, this.autoScrollSmooth = false, this.autoScrollColumnIntervalMs = 1600, this.autoScrollPageIntervalMs = 3000, this.autoScrollColumnDistancePercent = 72, this.preloadImageCount = 3, this.preloadChapterCount = 1, this.readWhileDownloading = true, this.landscapeReader = false, this.showStatusBar = false, this.autoDoublePageInLandscape = false, this.doublePageMode = false, this.doublePageSeamless = false, this.doublePageLeadingBlank = false, this.splitLandscapePages = false, this.landscapeSplitDirection = 0, this.sidePaddingEnabled = false, this.sidePaddingPercent = 10, this.showChapterTransitionCard = true, this.pageTurnBoundarySwitchChapter = true, this.volumeKeyPageTurn = true, this.volumeKeyPageTurnDistancePercent = 72, this.doubleTapZoom = false, this.doubleTapOpenMenu = false, this.zoomedContinuousScroll = false, this.pageInfoShowPage = true, this.pageInfoShowNetwork = true, this.pageInfoShowBattery = false, this.pageInfoShowTime = true, this.pageInfoVerticalPosition = ReaderInfoVerticalPosition.bottom, this.pageInfoTopInStatusBar = false, this.pageInfoHorizontalPosition = ReaderInfoHorizontalPosition.left, this.pageInfoEdgePadding = 12, this.pageInfoOpacityPercent = 82, this.pageInfoFontSize = 12, this.imageDecodeMode = ReaderImageDecodeMode.smart, this.showBottomProgressBar = false, this.bottomProgressBarGlow = true, this.hoverRevealEnabled = true, this.hoverRevealTop = true, this.hoverRevealBottom = true, this.hoverTriggerAreaTop = 32, this.hoverTriggerAreaBottom = 32, this.hoverHideDelayMs = 500, this.hoverShowVisualIndicator = false, this.centerTapToggleBars = true, this.topBarPinned = false, this.bottomBarPinned = false, this.showThumbnailStrip = false, this.thumbnailStripOriginalAspectRatio = false, this.transparentTopBar = false, this.topBarScrimOpacityPercent = 85, this.readingDirectionToggle = true, this.readerFitMode = ReaderFitMode.fit, this.readerAutoRotation = ReaderAutoRotation.none, this.readerWidePageStretch = ReaderWidePageStretch.none, this.swipePreviewEnabled = true, @JsonKey(unknownEnumValue: ReaderPageOrderMode.source) this.readerPageOrderMode = ReaderPageOrderMode.source, this.slideshowEnabled = false, @JsonKey(unknownEnumValue: ReaderSlideshowEndAction.stop) this.slideshowEndAction = ReaderSlideshowEndAction.stop, this.slideshowIntervalMs = 4000, this.slideshowColumnStepPercent = 100, this.slideshowShowProgress = true, this.magnifierEnabled = false, @JsonKey(unknownEnumValue: ReaderMagnifierMode.auto) this.magnifierMode = ReaderMagnifierMode.auto, this.magnifierZoomPercent = 300, this.magnifierSizeLogical = 220, this.magnifierLocked = false});
  factory _ReadSettingState.fromJson(Map<String, dynamic> json) => _$ReadSettingStateFromJson(json);

@override@JsonKey() final  bool noAnimation;
/// 横翻键盘长按的应用级节奏；不依赖系统按键重复速度。
@override@JsonKey() final  double keyboardPageTurnPagesPerSecond;
@override@JsonKey() final  int keyboardPageTurnHoldDelayMs;
@override@JsonKey() final  bool comicReadTopContainer;
@override@JsonKey() final  int readMode;
@override@JsonKey() final  ReaderTapPageTurnMode tapPageTurnMode;
@override@JsonKey() final  bool tapPageTurnInWebtoon;
@override@JsonKey() final  bool reverseHorizontalPageTurn;
@override@JsonKey(unknownEnumValue: ReaderBackgroundMode.auto) final  ReaderBackgroundMode readerBackgroundMode;
@override@JsonKey() final  int readerAmbientDimPercent;
@override@JsonKey() final  bool readFilterEnabled;
@override@JsonKey() final  int readFilterOpacityPercent;
@override@JsonKey() final  bool einkOptimization;
@override@JsonKey() final  int einkDelayMs;
@override@JsonKey() final  bool autoTrimPageMargins;
@override@JsonKey() final  bool autoScroll;
@override@JsonKey() final  bool autoScrollHidePauseButton;
@override@JsonKey() final  bool autoScrollSmooth;
@override@JsonKey() final  int autoScrollColumnIntervalMs;
@override@JsonKey() final  int autoScrollPageIntervalMs;
@override@JsonKey() final  int autoScrollColumnDistancePercent;
@override@JsonKey() final  int preloadImageCount;
@override@JsonKey() final  int preloadChapterCount;
@override@JsonKey() final  bool readWhileDownloading;
@override@JsonKey() final  bool landscapeReader;
@override@JsonKey() final  bool showStatusBar;
@override@JsonKey() final  bool autoDoublePageInLandscape;
@override@JsonKey() final  bool doublePageMode;
@override@JsonKey() final  bool doublePageSeamless;
@override@JsonKey() final  bool doublePageLeadingBlank;
@override@JsonKey() final  bool splitLandscapePages;
@override@JsonKey() final  int landscapeSplitDirection;
@override@JsonKey() final  bool sidePaddingEnabled;
@override@JsonKey() final  int sidePaddingPercent;
@override@JsonKey() final  bool showChapterTransitionCard;
@override@JsonKey() final  bool pageTurnBoundarySwitchChapter;
@override@JsonKey() final  bool volumeKeyPageTurn;
@override@JsonKey() final  int volumeKeyPageTurnDistancePercent;
@override@JsonKey() final  bool doubleTapZoom;
@override@JsonKey() final  bool doubleTapOpenMenu;
@override@JsonKey() final  bool zoomedContinuousScroll;
@override@JsonKey() final  bool pageInfoShowPage;
@override@JsonKey() final  bool pageInfoShowNetwork;
@override@JsonKey() final  bool pageInfoShowBattery;
@override@JsonKey() final  bool pageInfoShowTime;
@override@JsonKey() final  ReaderInfoVerticalPosition pageInfoVerticalPosition;
@override@JsonKey() final  bool pageInfoTopInStatusBar;
@override@JsonKey() final  ReaderInfoHorizontalPosition pageInfoHorizontalPosition;
@override@JsonKey() final  int pageInfoEdgePadding;
@override@JsonKey() final  int pageInfoOpacityPercent;
@override@JsonKey() final  int pageInfoFontSize;
@override@JsonKey() final  ReaderImageDecodeMode imageDecodeMode;
@override@JsonKey() final  bool showBottomProgressBar;
@override@JsonKey() final  bool bottomProgressBarGlow;
@override@JsonKey() final  bool hoverRevealEnabled;
@override@JsonKey() final  bool hoverRevealTop;
@override@JsonKey() final  bool hoverRevealBottom;
@override@JsonKey() final  int hoverTriggerAreaTop;
@override@JsonKey() final  int hoverTriggerAreaBottom;
@override@JsonKey() final  int hoverHideDelayMs;
@override@JsonKey() final  bool hoverShowVisualIndicator;
@override@JsonKey() final  bool centerTapToggleBars;
@override@JsonKey() final  bool topBarPinned;
@override@JsonKey() final  bool bottomBarPinned;
@override@JsonKey() final  bool showThumbnailStrip;
@override@JsonKey() final  bool thumbnailStripOriginalAspectRatio;
@override@JsonKey() final  bool transparentTopBar;
@override@JsonKey() final  int topBarScrimOpacityPercent;
@override@JsonKey() final  bool readingDirectionToggle;
@override@JsonKey() final  ReaderFitMode readerFitMode;
@override@JsonKey() final  ReaderAutoRotation readerAutoRotation;
@override@JsonKey() final  ReaderWidePageStretch readerWidePageStretch;
@override@JsonKey() final  bool swipePreviewEnabled;
@override@JsonKey(unknownEnumValue: ReaderPageOrderMode.source) final  ReaderPageOrderMode readerPageOrderMode;
@override@JsonKey() final  bool slideshowEnabled;
@override@JsonKey(unknownEnumValue: ReaderSlideshowEndAction.stop) final  ReaderSlideshowEndAction slideshowEndAction;
@override@JsonKey() final  int slideshowIntervalMs;
@override@JsonKey() final  int slideshowColumnStepPercent;
@override@JsonKey() final  bool slideshowShowProgress;
@override@JsonKey() final  bool magnifierEnabled;
@override@JsonKey(unknownEnumValue: ReaderMagnifierMode.auto) final  ReaderMagnifierMode magnifierMode;
@override@JsonKey() final  int magnifierZoomPercent;
@override@JsonKey() final  int magnifierSizeLogical;
@override@JsonKey() final  bool magnifierLocked;

/// Create a copy of ReadSettingState
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ReadSettingStateCopyWith<_ReadSettingState> get copyWith => __$ReadSettingStateCopyWithImpl<_ReadSettingState>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$ReadSettingStateToJson(this, );
}
@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    properties
    ..add(DiagnosticsProperty('type', 'ReadSettingState'))
    ..add(DiagnosticsProperty('noAnimation', noAnimation))..add(DiagnosticsProperty('keyboardPageTurnPagesPerSecond', keyboardPageTurnPagesPerSecond))..add(DiagnosticsProperty('keyboardPageTurnHoldDelayMs', keyboardPageTurnHoldDelayMs))..add(DiagnosticsProperty('comicReadTopContainer', comicReadTopContainer))..add(DiagnosticsProperty('readMode', readMode))..add(DiagnosticsProperty('tapPageTurnMode', tapPageTurnMode))..add(DiagnosticsProperty('tapPageTurnInWebtoon', tapPageTurnInWebtoon))..add(DiagnosticsProperty('reverseHorizontalPageTurn', reverseHorizontalPageTurn))..add(DiagnosticsProperty('readerBackgroundMode', readerBackgroundMode))..add(DiagnosticsProperty('readerAmbientDimPercent', readerAmbientDimPercent))..add(DiagnosticsProperty('readFilterEnabled', readFilterEnabled))..add(DiagnosticsProperty('readFilterOpacityPercent', readFilterOpacityPercent))..add(DiagnosticsProperty('einkOptimization', einkOptimization))..add(DiagnosticsProperty('einkDelayMs', einkDelayMs))..add(DiagnosticsProperty('autoTrimPageMargins', autoTrimPageMargins))..add(DiagnosticsProperty('autoScroll', autoScroll))..add(DiagnosticsProperty('autoScrollHidePauseButton', autoScrollHidePauseButton))..add(DiagnosticsProperty('autoScrollSmooth', autoScrollSmooth))..add(DiagnosticsProperty('autoScrollColumnIntervalMs', autoScrollColumnIntervalMs))..add(DiagnosticsProperty('autoScrollPageIntervalMs', autoScrollPageIntervalMs))..add(DiagnosticsProperty('autoScrollColumnDistancePercent', autoScrollColumnDistancePercent))..add(DiagnosticsProperty('preloadImageCount', preloadImageCount))..add(DiagnosticsProperty('preloadChapterCount', preloadChapterCount))..add(DiagnosticsProperty('readWhileDownloading', readWhileDownloading))..add(DiagnosticsProperty('landscapeReader', landscapeReader))..add(DiagnosticsProperty('showStatusBar', showStatusBar))..add(DiagnosticsProperty('autoDoublePageInLandscape', autoDoublePageInLandscape))..add(DiagnosticsProperty('doublePageMode', doublePageMode))..add(DiagnosticsProperty('doublePageSeamless', doublePageSeamless))..add(DiagnosticsProperty('doublePageLeadingBlank', doublePageLeadingBlank))..add(DiagnosticsProperty('splitLandscapePages', splitLandscapePages))..add(DiagnosticsProperty('landscapeSplitDirection', landscapeSplitDirection))..add(DiagnosticsProperty('sidePaddingEnabled', sidePaddingEnabled))..add(DiagnosticsProperty('sidePaddingPercent', sidePaddingPercent))..add(DiagnosticsProperty('showChapterTransitionCard', showChapterTransitionCard))..add(DiagnosticsProperty('pageTurnBoundarySwitchChapter', pageTurnBoundarySwitchChapter))..add(DiagnosticsProperty('volumeKeyPageTurn', volumeKeyPageTurn))..add(DiagnosticsProperty('volumeKeyPageTurnDistancePercent', volumeKeyPageTurnDistancePercent))..add(DiagnosticsProperty('doubleTapZoom', doubleTapZoom))..add(DiagnosticsProperty('doubleTapOpenMenu', doubleTapOpenMenu))..add(DiagnosticsProperty('zoomedContinuousScroll', zoomedContinuousScroll))..add(DiagnosticsProperty('pageInfoShowPage', pageInfoShowPage))..add(DiagnosticsProperty('pageInfoShowNetwork', pageInfoShowNetwork))..add(DiagnosticsProperty('pageInfoShowBattery', pageInfoShowBattery))..add(DiagnosticsProperty('pageInfoShowTime', pageInfoShowTime))..add(DiagnosticsProperty('pageInfoVerticalPosition', pageInfoVerticalPosition))..add(DiagnosticsProperty('pageInfoTopInStatusBar', pageInfoTopInStatusBar))..add(DiagnosticsProperty('pageInfoHorizontalPosition', pageInfoHorizontalPosition))..add(DiagnosticsProperty('pageInfoEdgePadding', pageInfoEdgePadding))..add(DiagnosticsProperty('pageInfoOpacityPercent', pageInfoOpacityPercent))..add(DiagnosticsProperty('pageInfoFontSize', pageInfoFontSize))..add(DiagnosticsProperty('imageDecodeMode', imageDecodeMode))..add(DiagnosticsProperty('showBottomProgressBar', showBottomProgressBar))..add(DiagnosticsProperty('bottomProgressBarGlow', bottomProgressBarGlow))..add(DiagnosticsProperty('hoverRevealEnabled', hoverRevealEnabled))..add(DiagnosticsProperty('hoverRevealTop', hoverRevealTop))..add(DiagnosticsProperty('hoverRevealBottom', hoverRevealBottom))..add(DiagnosticsProperty('hoverTriggerAreaTop', hoverTriggerAreaTop))..add(DiagnosticsProperty('hoverTriggerAreaBottom', hoverTriggerAreaBottom))..add(DiagnosticsProperty('hoverHideDelayMs', hoverHideDelayMs))..add(DiagnosticsProperty('hoverShowVisualIndicator', hoverShowVisualIndicator))..add(DiagnosticsProperty('centerTapToggleBars', centerTapToggleBars))..add(DiagnosticsProperty('topBarPinned', topBarPinned))..add(DiagnosticsProperty('bottomBarPinned', bottomBarPinned))..add(DiagnosticsProperty('showThumbnailStrip', showThumbnailStrip))..add(DiagnosticsProperty('thumbnailStripOriginalAspectRatio', thumbnailStripOriginalAspectRatio))..add(DiagnosticsProperty('transparentTopBar', transparentTopBar))..add(DiagnosticsProperty('topBarScrimOpacityPercent', topBarScrimOpacityPercent))..add(DiagnosticsProperty('readingDirectionToggle', readingDirectionToggle))..add(DiagnosticsProperty('readerFitMode', readerFitMode))..add(DiagnosticsProperty('readerAutoRotation', readerAutoRotation))..add(DiagnosticsProperty('readerWidePageStretch', readerWidePageStretch))..add(DiagnosticsProperty('swipePreviewEnabled', swipePreviewEnabled))..add(DiagnosticsProperty('readerPageOrderMode', readerPageOrderMode))..add(DiagnosticsProperty('slideshowEnabled', slideshowEnabled))..add(DiagnosticsProperty('slideshowEndAction', slideshowEndAction))..add(DiagnosticsProperty('slideshowIntervalMs', slideshowIntervalMs))..add(DiagnosticsProperty('slideshowColumnStepPercent', slideshowColumnStepPercent))..add(DiagnosticsProperty('slideshowShowProgress', slideshowShowProgress))..add(DiagnosticsProperty('magnifierEnabled', magnifierEnabled))..add(DiagnosticsProperty('magnifierMode', magnifierMode))..add(DiagnosticsProperty('magnifierZoomPercent', magnifierZoomPercent))..add(DiagnosticsProperty('magnifierSizeLogical', magnifierSizeLogical))..add(DiagnosticsProperty('magnifierLocked', magnifierLocked));
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _ReadSettingState&&(identical(other.noAnimation, noAnimation) || other.noAnimation == noAnimation)&&(identical(other.keyboardPageTurnPagesPerSecond, keyboardPageTurnPagesPerSecond) || other.keyboardPageTurnPagesPerSecond == keyboardPageTurnPagesPerSecond)&&(identical(other.keyboardPageTurnHoldDelayMs, keyboardPageTurnHoldDelayMs) || other.keyboardPageTurnHoldDelayMs == keyboardPageTurnHoldDelayMs)&&(identical(other.comicReadTopContainer, comicReadTopContainer) || other.comicReadTopContainer == comicReadTopContainer)&&(identical(other.readMode, readMode) || other.readMode == readMode)&&(identical(other.tapPageTurnMode, tapPageTurnMode) || other.tapPageTurnMode == tapPageTurnMode)&&(identical(other.tapPageTurnInWebtoon, tapPageTurnInWebtoon) || other.tapPageTurnInWebtoon == tapPageTurnInWebtoon)&&(identical(other.reverseHorizontalPageTurn, reverseHorizontalPageTurn) || other.reverseHorizontalPageTurn == reverseHorizontalPageTurn)&&(identical(other.readerBackgroundMode, readerBackgroundMode) || other.readerBackgroundMode == readerBackgroundMode)&&(identical(other.readerAmbientDimPercent, readerAmbientDimPercent) || other.readerAmbientDimPercent == readerAmbientDimPercent)&&(identical(other.readFilterEnabled, readFilterEnabled) || other.readFilterEnabled == readFilterEnabled)&&(identical(other.readFilterOpacityPercent, readFilterOpacityPercent) || other.readFilterOpacityPercent == readFilterOpacityPercent)&&(identical(other.einkOptimization, einkOptimization) || other.einkOptimization == einkOptimization)&&(identical(other.einkDelayMs, einkDelayMs) || other.einkDelayMs == einkDelayMs)&&(identical(other.autoTrimPageMargins, autoTrimPageMargins) || other.autoTrimPageMargins == autoTrimPageMargins)&&(identical(other.autoScroll, autoScroll) || other.autoScroll == autoScroll)&&(identical(other.autoScrollHidePauseButton, autoScrollHidePauseButton) || other.autoScrollHidePauseButton == autoScrollHidePauseButton)&&(identical(other.autoScrollSmooth, autoScrollSmooth) || other.autoScrollSmooth == autoScrollSmooth)&&(identical(other.autoScrollColumnIntervalMs, autoScrollColumnIntervalMs) || other.autoScrollColumnIntervalMs == autoScrollColumnIntervalMs)&&(identical(other.autoScrollPageIntervalMs, autoScrollPageIntervalMs) || other.autoScrollPageIntervalMs == autoScrollPageIntervalMs)&&(identical(other.autoScrollColumnDistancePercent, autoScrollColumnDistancePercent) || other.autoScrollColumnDistancePercent == autoScrollColumnDistancePercent)&&(identical(other.preloadImageCount, preloadImageCount) || other.preloadImageCount == preloadImageCount)&&(identical(other.preloadChapterCount, preloadChapterCount) || other.preloadChapterCount == preloadChapterCount)&&(identical(other.readWhileDownloading, readWhileDownloading) || other.readWhileDownloading == readWhileDownloading)&&(identical(other.landscapeReader, landscapeReader) || other.landscapeReader == landscapeReader)&&(identical(other.showStatusBar, showStatusBar) || other.showStatusBar == showStatusBar)&&(identical(other.autoDoublePageInLandscape, autoDoublePageInLandscape) || other.autoDoublePageInLandscape == autoDoublePageInLandscape)&&(identical(other.doublePageMode, doublePageMode) || other.doublePageMode == doublePageMode)&&(identical(other.doublePageSeamless, doublePageSeamless) || other.doublePageSeamless == doublePageSeamless)&&(identical(other.doublePageLeadingBlank, doublePageLeadingBlank) || other.doublePageLeadingBlank == doublePageLeadingBlank)&&(identical(other.splitLandscapePages, splitLandscapePages) || other.splitLandscapePages == splitLandscapePages)&&(identical(other.landscapeSplitDirection, landscapeSplitDirection) || other.landscapeSplitDirection == landscapeSplitDirection)&&(identical(other.sidePaddingEnabled, sidePaddingEnabled) || other.sidePaddingEnabled == sidePaddingEnabled)&&(identical(other.sidePaddingPercent, sidePaddingPercent) || other.sidePaddingPercent == sidePaddingPercent)&&(identical(other.showChapterTransitionCard, showChapterTransitionCard) || other.showChapterTransitionCard == showChapterTransitionCard)&&(identical(other.pageTurnBoundarySwitchChapter, pageTurnBoundarySwitchChapter) || other.pageTurnBoundarySwitchChapter == pageTurnBoundarySwitchChapter)&&(identical(other.volumeKeyPageTurn, volumeKeyPageTurn) || other.volumeKeyPageTurn == volumeKeyPageTurn)&&(identical(other.volumeKeyPageTurnDistancePercent, volumeKeyPageTurnDistancePercent) || other.volumeKeyPageTurnDistancePercent == volumeKeyPageTurnDistancePercent)&&(identical(other.doubleTapZoom, doubleTapZoom) || other.doubleTapZoom == doubleTapZoom)&&(identical(other.doubleTapOpenMenu, doubleTapOpenMenu) || other.doubleTapOpenMenu == doubleTapOpenMenu)&&(identical(other.zoomedContinuousScroll, zoomedContinuousScroll) || other.zoomedContinuousScroll == zoomedContinuousScroll)&&(identical(other.pageInfoShowPage, pageInfoShowPage) || other.pageInfoShowPage == pageInfoShowPage)&&(identical(other.pageInfoShowNetwork, pageInfoShowNetwork) || other.pageInfoShowNetwork == pageInfoShowNetwork)&&(identical(other.pageInfoShowBattery, pageInfoShowBattery) || other.pageInfoShowBattery == pageInfoShowBattery)&&(identical(other.pageInfoShowTime, pageInfoShowTime) || other.pageInfoShowTime == pageInfoShowTime)&&(identical(other.pageInfoVerticalPosition, pageInfoVerticalPosition) || other.pageInfoVerticalPosition == pageInfoVerticalPosition)&&(identical(other.pageInfoTopInStatusBar, pageInfoTopInStatusBar) || other.pageInfoTopInStatusBar == pageInfoTopInStatusBar)&&(identical(other.pageInfoHorizontalPosition, pageInfoHorizontalPosition) || other.pageInfoHorizontalPosition == pageInfoHorizontalPosition)&&(identical(other.pageInfoEdgePadding, pageInfoEdgePadding) || other.pageInfoEdgePadding == pageInfoEdgePadding)&&(identical(other.pageInfoOpacityPercent, pageInfoOpacityPercent) || other.pageInfoOpacityPercent == pageInfoOpacityPercent)&&(identical(other.pageInfoFontSize, pageInfoFontSize) || other.pageInfoFontSize == pageInfoFontSize)&&(identical(other.imageDecodeMode, imageDecodeMode) || other.imageDecodeMode == imageDecodeMode)&&(identical(other.showBottomProgressBar, showBottomProgressBar) || other.showBottomProgressBar == showBottomProgressBar)&&(identical(other.bottomProgressBarGlow, bottomProgressBarGlow) || other.bottomProgressBarGlow == bottomProgressBarGlow)&&(identical(other.hoverRevealEnabled, hoverRevealEnabled) || other.hoverRevealEnabled == hoverRevealEnabled)&&(identical(other.hoverRevealTop, hoverRevealTop) || other.hoverRevealTop == hoverRevealTop)&&(identical(other.hoverRevealBottom, hoverRevealBottom) || other.hoverRevealBottom == hoverRevealBottom)&&(identical(other.hoverTriggerAreaTop, hoverTriggerAreaTop) || other.hoverTriggerAreaTop == hoverTriggerAreaTop)&&(identical(other.hoverTriggerAreaBottom, hoverTriggerAreaBottom) || other.hoverTriggerAreaBottom == hoverTriggerAreaBottom)&&(identical(other.hoverHideDelayMs, hoverHideDelayMs) || other.hoverHideDelayMs == hoverHideDelayMs)&&(identical(other.hoverShowVisualIndicator, hoverShowVisualIndicator) || other.hoverShowVisualIndicator == hoverShowVisualIndicator)&&(identical(other.centerTapToggleBars, centerTapToggleBars) || other.centerTapToggleBars == centerTapToggleBars)&&(identical(other.topBarPinned, topBarPinned) || other.topBarPinned == topBarPinned)&&(identical(other.bottomBarPinned, bottomBarPinned) || other.bottomBarPinned == bottomBarPinned)&&(identical(other.showThumbnailStrip, showThumbnailStrip) || other.showThumbnailStrip == showThumbnailStrip)&&(identical(other.thumbnailStripOriginalAspectRatio, thumbnailStripOriginalAspectRatio) || other.thumbnailStripOriginalAspectRatio == thumbnailStripOriginalAspectRatio)&&(identical(other.transparentTopBar, transparentTopBar) || other.transparentTopBar == transparentTopBar)&&(identical(other.topBarScrimOpacityPercent, topBarScrimOpacityPercent) || other.topBarScrimOpacityPercent == topBarScrimOpacityPercent)&&(identical(other.readingDirectionToggle, readingDirectionToggle) || other.readingDirectionToggle == readingDirectionToggle)&&(identical(other.readerFitMode, readerFitMode) || other.readerFitMode == readerFitMode)&&(identical(other.readerAutoRotation, readerAutoRotation) || other.readerAutoRotation == readerAutoRotation)&&(identical(other.readerWidePageStretch, readerWidePageStretch) || other.readerWidePageStretch == readerWidePageStretch)&&(identical(other.swipePreviewEnabled, swipePreviewEnabled) || other.swipePreviewEnabled == swipePreviewEnabled)&&(identical(other.readerPageOrderMode, readerPageOrderMode) || other.readerPageOrderMode == readerPageOrderMode)&&(identical(other.slideshowEnabled, slideshowEnabled) || other.slideshowEnabled == slideshowEnabled)&&(identical(other.slideshowEndAction, slideshowEndAction) || other.slideshowEndAction == slideshowEndAction)&&(identical(other.slideshowIntervalMs, slideshowIntervalMs) || other.slideshowIntervalMs == slideshowIntervalMs)&&(identical(other.slideshowColumnStepPercent, slideshowColumnStepPercent) || other.slideshowColumnStepPercent == slideshowColumnStepPercent)&&(identical(other.slideshowShowProgress, slideshowShowProgress) || other.slideshowShowProgress == slideshowShowProgress)&&(identical(other.magnifierEnabled, magnifierEnabled) || other.magnifierEnabled == magnifierEnabled)&&(identical(other.magnifierMode, magnifierMode) || other.magnifierMode == magnifierMode)&&(identical(other.magnifierZoomPercent, magnifierZoomPercent) || other.magnifierZoomPercent == magnifierZoomPercent)&&(identical(other.magnifierSizeLogical, magnifierSizeLogical) || other.magnifierSizeLogical == magnifierSizeLogical)&&(identical(other.magnifierLocked, magnifierLocked) || other.magnifierLocked == magnifierLocked));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hashAll([runtimeType,noAnimation,keyboardPageTurnPagesPerSecond,keyboardPageTurnHoldDelayMs,comicReadTopContainer,readMode,tapPageTurnMode,tapPageTurnInWebtoon,reverseHorizontalPageTurn,readerBackgroundMode,readerAmbientDimPercent,readFilterEnabled,readFilterOpacityPercent,einkOptimization,einkDelayMs,autoTrimPageMargins,autoScroll,autoScrollHidePauseButton,autoScrollSmooth,autoScrollColumnIntervalMs,autoScrollPageIntervalMs,autoScrollColumnDistancePercent,preloadImageCount,preloadChapterCount,readWhileDownloading,landscapeReader,showStatusBar,autoDoublePageInLandscape,doublePageMode,doublePageSeamless,doublePageLeadingBlank,splitLandscapePages,landscapeSplitDirection,sidePaddingEnabled,sidePaddingPercent,showChapterTransitionCard,pageTurnBoundarySwitchChapter,volumeKeyPageTurn,volumeKeyPageTurnDistancePercent,doubleTapZoom,doubleTapOpenMenu,zoomedContinuousScroll,pageInfoShowPage,pageInfoShowNetwork,pageInfoShowBattery,pageInfoShowTime,pageInfoVerticalPosition,pageInfoTopInStatusBar,pageInfoHorizontalPosition,pageInfoEdgePadding,pageInfoOpacityPercent,pageInfoFontSize,imageDecodeMode,showBottomProgressBar,bottomProgressBarGlow,hoverRevealEnabled,hoverRevealTop,hoverRevealBottom,hoverTriggerAreaTop,hoverTriggerAreaBottom,hoverHideDelayMs,hoverShowVisualIndicator,centerTapToggleBars,topBarPinned,bottomBarPinned,showThumbnailStrip,thumbnailStripOriginalAspectRatio,transparentTopBar,topBarScrimOpacityPercent,readingDirectionToggle,readerFitMode,readerAutoRotation,readerWidePageStretch,swipePreviewEnabled,readerPageOrderMode,slideshowEnabled,slideshowEndAction,slideshowIntervalMs,slideshowColumnStepPercent,slideshowShowProgress,magnifierEnabled,magnifierMode,magnifierZoomPercent,magnifierSizeLogical,magnifierLocked]);
}

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
    return 'ReadSettingState(noAnimation: $noAnimation, keyboardPageTurnPagesPerSecond: $keyboardPageTurnPagesPerSecond, keyboardPageTurnHoldDelayMs: $keyboardPageTurnHoldDelayMs, comicReadTopContainer: $comicReadTopContainer, readMode: $readMode, tapPageTurnMode: $tapPageTurnMode, tapPageTurnInWebtoon: $tapPageTurnInWebtoon, reverseHorizontalPageTurn: $reverseHorizontalPageTurn, readerBackgroundMode: $readerBackgroundMode, readerAmbientDimPercent: $readerAmbientDimPercent, readFilterEnabled: $readFilterEnabled, readFilterOpacityPercent: $readFilterOpacityPercent, einkOptimization: $einkOptimization, einkDelayMs: $einkDelayMs, autoTrimPageMargins: $autoTrimPageMargins, autoScroll: $autoScroll, autoScrollHidePauseButton: $autoScrollHidePauseButton, autoScrollSmooth: $autoScrollSmooth, autoScrollColumnIntervalMs: $autoScrollColumnIntervalMs, autoScrollPageIntervalMs: $autoScrollPageIntervalMs, autoScrollColumnDistancePercent: $autoScrollColumnDistancePercent, preloadImageCount: $preloadImageCount, preloadChapterCount: $preloadChapterCount, readWhileDownloading: $readWhileDownloading, landscapeReader: $landscapeReader, showStatusBar: $showStatusBar, autoDoublePageInLandscape: $autoDoublePageInLandscape, doublePageMode: $doublePageMode, doublePageSeamless: $doublePageSeamless, doublePageLeadingBlank: $doublePageLeadingBlank, splitLandscapePages: $splitLandscapePages, landscapeSplitDirection: $landscapeSplitDirection, sidePaddingEnabled: $sidePaddingEnabled, sidePaddingPercent: $sidePaddingPercent, showChapterTransitionCard: $showChapterTransitionCard, pageTurnBoundarySwitchChapter: $pageTurnBoundarySwitchChapter, volumeKeyPageTurn: $volumeKeyPageTurn, volumeKeyPageTurnDistancePercent: $volumeKeyPageTurnDistancePercent, doubleTapZoom: $doubleTapZoom, doubleTapOpenMenu: $doubleTapOpenMenu, zoomedContinuousScroll: $zoomedContinuousScroll, pageInfoShowPage: $pageInfoShowPage, pageInfoShowNetwork: $pageInfoShowNetwork, pageInfoShowBattery: $pageInfoShowBattery, pageInfoShowTime: $pageInfoShowTime, pageInfoVerticalPosition: $pageInfoVerticalPosition, pageInfoTopInStatusBar: $pageInfoTopInStatusBar, pageInfoHorizontalPosition: $pageInfoHorizontalPosition, pageInfoEdgePadding: $pageInfoEdgePadding, pageInfoOpacityPercent: $pageInfoOpacityPercent, pageInfoFontSize: $pageInfoFontSize, imageDecodeMode: $imageDecodeMode, showBottomProgressBar: $showBottomProgressBar, bottomProgressBarGlow: $bottomProgressBarGlow, hoverRevealEnabled: $hoverRevealEnabled, hoverRevealTop: $hoverRevealTop, hoverRevealBottom: $hoverRevealBottom, hoverTriggerAreaTop: $hoverTriggerAreaTop, hoverTriggerAreaBottom: $hoverTriggerAreaBottom, hoverHideDelayMs: $hoverHideDelayMs, hoverShowVisualIndicator: $hoverShowVisualIndicator, centerTapToggleBars: $centerTapToggleBars, topBarPinned: $topBarPinned, bottomBarPinned: $bottomBarPinned, showThumbnailStrip: $showThumbnailStrip, thumbnailStripOriginalAspectRatio: $thumbnailStripOriginalAspectRatio, transparentTopBar: $transparentTopBar, topBarScrimOpacityPercent: $topBarScrimOpacityPercent, readingDirectionToggle: $readingDirectionToggle, readerFitMode: $readerFitMode, readerAutoRotation: $readerAutoRotation, readerWidePageStretch: $readerWidePageStretch, swipePreviewEnabled: $swipePreviewEnabled, readerPageOrderMode: $readerPageOrderMode, slideshowEnabled: $slideshowEnabled, slideshowEndAction: $slideshowEndAction, slideshowIntervalMs: $slideshowIntervalMs, slideshowColumnStepPercent: $slideshowColumnStepPercent, slideshowShowProgress: $slideshowShowProgress, magnifierEnabled: $magnifierEnabled, magnifierMode: $magnifierMode, magnifierZoomPercent: $magnifierZoomPercent, magnifierSizeLogical: $magnifierSizeLogical, magnifierLocked: $magnifierLocked)';
}


}

/// @nodoc
abstract mixin class _$ReadSettingStateCopyWith<$Res> implements $ReadSettingStateCopyWith<$Res> {
  factory _$ReadSettingStateCopyWith(_ReadSettingState value, $Res Function(_ReadSettingState) _then) = __$ReadSettingStateCopyWithImpl;
@override @useResult
$Res call({
 bool noAnimation, double keyboardPageTurnPagesPerSecond, int keyboardPageTurnHoldDelayMs, bool comicReadTopContainer, int readMode, ReaderTapPageTurnMode tapPageTurnMode, bool tapPageTurnInWebtoon, bool reverseHorizontalPageTurn,@JsonKey(unknownEnumValue: ReaderBackgroundMode.auto) ReaderBackgroundMode readerBackgroundMode, int readerAmbientDimPercent, bool readFilterEnabled, int readFilterOpacityPercent, bool einkOptimization, int einkDelayMs, bool autoTrimPageMargins, bool autoScroll, bool autoScrollHidePauseButton, bool autoScrollSmooth, int autoScrollColumnIntervalMs, int autoScrollPageIntervalMs, int autoScrollColumnDistancePercent, int preloadImageCount, int preloadChapterCount, bool readWhileDownloading, bool landscapeReader, bool showStatusBar, bool autoDoublePageInLandscape, bool doublePageMode, bool doublePageSeamless, bool doublePageLeadingBlank, bool splitLandscapePages, int landscapeSplitDirection, bool sidePaddingEnabled, int sidePaddingPercent, bool showChapterTransitionCard, bool pageTurnBoundarySwitchChapter, bool volumeKeyPageTurn, int volumeKeyPageTurnDistancePercent, bool doubleTapZoom, bool doubleTapOpenMenu, bool zoomedContinuousScroll, bool pageInfoShowPage, bool pageInfoShowNetwork, bool pageInfoShowBattery, bool pageInfoShowTime, ReaderInfoVerticalPosition pageInfoVerticalPosition, bool pageInfoTopInStatusBar, ReaderInfoHorizontalPosition pageInfoHorizontalPosition, int pageInfoEdgePadding, int pageInfoOpacityPercent, int pageInfoFontSize, ReaderImageDecodeMode imageDecodeMode, bool showBottomProgressBar, bool bottomProgressBarGlow, bool hoverRevealEnabled, bool hoverRevealTop, bool hoverRevealBottom, int hoverTriggerAreaTop, int hoverTriggerAreaBottom, int hoverHideDelayMs, bool hoverShowVisualIndicator, bool centerTapToggleBars, bool topBarPinned, bool bottomBarPinned, bool showThumbnailStrip, bool thumbnailStripOriginalAspectRatio, bool transparentTopBar, int topBarScrimOpacityPercent, bool readingDirectionToggle, ReaderFitMode readerFitMode, ReaderAutoRotation readerAutoRotation, ReaderWidePageStretch readerWidePageStretch, bool swipePreviewEnabled,@JsonKey(unknownEnumValue: ReaderPageOrderMode.source) ReaderPageOrderMode readerPageOrderMode, bool slideshowEnabled,@JsonKey(unknownEnumValue: ReaderSlideshowEndAction.stop) ReaderSlideshowEndAction slideshowEndAction, int slideshowIntervalMs, int slideshowColumnStepPercent, bool slideshowShowProgress, bool magnifierEnabled,@JsonKey(unknownEnumValue: ReaderMagnifierMode.auto) ReaderMagnifierMode magnifierMode, int magnifierZoomPercent, int magnifierSizeLogical, bool magnifierLocked
});




}
/// @nodoc
class __$ReadSettingStateCopyWithImpl<$Res>
    implements _$ReadSettingStateCopyWith<$Res> {
  __$ReadSettingStateCopyWithImpl(this._self, this._then);

  final _ReadSettingState _self;
  final $Res Function(_ReadSettingState) _then;

/// Create a copy of ReadSettingState
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? noAnimation = null,Object? keyboardPageTurnPagesPerSecond = null,Object? keyboardPageTurnHoldDelayMs = null,Object? comicReadTopContainer = null,Object? readMode = null,Object? tapPageTurnMode = null,Object? tapPageTurnInWebtoon = null,Object? reverseHorizontalPageTurn = null,Object? readerBackgroundMode = null,Object? readerAmbientDimPercent = null,Object? readFilterEnabled = null,Object? readFilterOpacityPercent = null,Object? einkOptimization = null,Object? einkDelayMs = null,Object? autoTrimPageMargins = null,Object? autoScroll = null,Object? autoScrollHidePauseButton = null,Object? autoScrollSmooth = null,Object? autoScrollColumnIntervalMs = null,Object? autoScrollPageIntervalMs = null,Object? autoScrollColumnDistancePercent = null,Object? preloadImageCount = null,Object? preloadChapterCount = null,Object? readWhileDownloading = null,Object? landscapeReader = null,Object? showStatusBar = null,Object? autoDoublePageInLandscape = null,Object? doublePageMode = null,Object? doublePageSeamless = null,Object? doublePageLeadingBlank = null,Object? splitLandscapePages = null,Object? landscapeSplitDirection = null,Object? sidePaddingEnabled = null,Object? sidePaddingPercent = null,Object? showChapterTransitionCard = null,Object? pageTurnBoundarySwitchChapter = null,Object? volumeKeyPageTurn = null,Object? volumeKeyPageTurnDistancePercent = null,Object? doubleTapZoom = null,Object? doubleTapOpenMenu = null,Object? zoomedContinuousScroll = null,Object? pageInfoShowPage = null,Object? pageInfoShowNetwork = null,Object? pageInfoShowBattery = null,Object? pageInfoShowTime = null,Object? pageInfoVerticalPosition = null,Object? pageInfoTopInStatusBar = null,Object? pageInfoHorizontalPosition = null,Object? pageInfoEdgePadding = null,Object? pageInfoOpacityPercent = null,Object? pageInfoFontSize = null,Object? imageDecodeMode = null,Object? showBottomProgressBar = null,Object? bottomProgressBarGlow = null,Object? hoverRevealEnabled = null,Object? hoverRevealTop = null,Object? hoverRevealBottom = null,Object? hoverTriggerAreaTop = null,Object? hoverTriggerAreaBottom = null,Object? hoverHideDelayMs = null,Object? hoverShowVisualIndicator = null,Object? centerTapToggleBars = null,Object? topBarPinned = null,Object? bottomBarPinned = null,Object? showThumbnailStrip = null,Object? thumbnailStripOriginalAspectRatio = null,Object? transparentTopBar = null,Object? topBarScrimOpacityPercent = null,Object? readingDirectionToggle = null,Object? readerFitMode = null,Object? readerAutoRotation = null,Object? readerWidePageStretch = null,Object? swipePreviewEnabled = null,Object? readerPageOrderMode = null,Object? slideshowEnabled = null,Object? slideshowEndAction = null,Object? slideshowIntervalMs = null,Object? slideshowColumnStepPercent = null,Object? slideshowShowProgress = null,Object? magnifierEnabled = null,Object? magnifierMode = null,Object? magnifierZoomPercent = null,Object? magnifierSizeLogical = null,Object? magnifierLocked = null,}) {
  return _then(_ReadSettingState(
noAnimation: null == noAnimation ? _self.noAnimation : noAnimation // ignore: cast_nullable_to_non_nullable
as bool,keyboardPageTurnPagesPerSecond: null == keyboardPageTurnPagesPerSecond ? _self.keyboardPageTurnPagesPerSecond : keyboardPageTurnPagesPerSecond // ignore: cast_nullable_to_non_nullable
as double,keyboardPageTurnHoldDelayMs: null == keyboardPageTurnHoldDelayMs ? _self.keyboardPageTurnHoldDelayMs : keyboardPageTurnHoldDelayMs // ignore: cast_nullable_to_non_nullable
as int,comicReadTopContainer: null == comicReadTopContainer ? _self.comicReadTopContainer : comicReadTopContainer // ignore: cast_nullable_to_non_nullable
as bool,readMode: null == readMode ? _self.readMode : readMode // ignore: cast_nullable_to_non_nullable
as int,tapPageTurnMode: null == tapPageTurnMode ? _self.tapPageTurnMode : tapPageTurnMode // ignore: cast_nullable_to_non_nullable
as ReaderTapPageTurnMode,tapPageTurnInWebtoon: null == tapPageTurnInWebtoon ? _self.tapPageTurnInWebtoon : tapPageTurnInWebtoon // ignore: cast_nullable_to_non_nullable
as bool,reverseHorizontalPageTurn: null == reverseHorizontalPageTurn ? _self.reverseHorizontalPageTurn : reverseHorizontalPageTurn // ignore: cast_nullable_to_non_nullable
as bool,readerBackgroundMode: null == readerBackgroundMode ? _self.readerBackgroundMode : readerBackgroundMode // ignore: cast_nullable_to_non_nullable
as ReaderBackgroundMode,readerAmbientDimPercent: null == readerAmbientDimPercent ? _self.readerAmbientDimPercent : readerAmbientDimPercent // ignore: cast_nullable_to_non_nullable
as int,readFilterEnabled: null == readFilterEnabled ? _self.readFilterEnabled : readFilterEnabled // ignore: cast_nullable_to_non_nullable
as bool,readFilterOpacityPercent: null == readFilterOpacityPercent ? _self.readFilterOpacityPercent : readFilterOpacityPercent // ignore: cast_nullable_to_non_nullable
as int,einkOptimization: null == einkOptimization ? _self.einkOptimization : einkOptimization // ignore: cast_nullable_to_non_nullable
as bool,einkDelayMs: null == einkDelayMs ? _self.einkDelayMs : einkDelayMs // ignore: cast_nullable_to_non_nullable
as int,autoTrimPageMargins: null == autoTrimPageMargins ? _self.autoTrimPageMargins : autoTrimPageMargins // ignore: cast_nullable_to_non_nullable
as bool,autoScroll: null == autoScroll ? _self.autoScroll : autoScroll // ignore: cast_nullable_to_non_nullable
as bool,autoScrollHidePauseButton: null == autoScrollHidePauseButton ? _self.autoScrollHidePauseButton : autoScrollHidePauseButton // ignore: cast_nullable_to_non_nullable
as bool,autoScrollSmooth: null == autoScrollSmooth ? _self.autoScrollSmooth : autoScrollSmooth // ignore: cast_nullable_to_non_nullable
as bool,autoScrollColumnIntervalMs: null == autoScrollColumnIntervalMs ? _self.autoScrollColumnIntervalMs : autoScrollColumnIntervalMs // ignore: cast_nullable_to_non_nullable
as int,autoScrollPageIntervalMs: null == autoScrollPageIntervalMs ? _self.autoScrollPageIntervalMs : autoScrollPageIntervalMs // ignore: cast_nullable_to_non_nullable
as int,autoScrollColumnDistancePercent: null == autoScrollColumnDistancePercent ? _self.autoScrollColumnDistancePercent : autoScrollColumnDistancePercent // ignore: cast_nullable_to_non_nullable
as int,preloadImageCount: null == preloadImageCount ? _self.preloadImageCount : preloadImageCount // ignore: cast_nullable_to_non_nullable
as int,preloadChapterCount: null == preloadChapterCount ? _self.preloadChapterCount : preloadChapterCount // ignore: cast_nullable_to_non_nullable
as int,readWhileDownloading: null == readWhileDownloading ? _self.readWhileDownloading : readWhileDownloading // ignore: cast_nullable_to_non_nullable
as bool,landscapeReader: null == landscapeReader ? _self.landscapeReader : landscapeReader // ignore: cast_nullable_to_non_nullable
as bool,showStatusBar: null == showStatusBar ? _self.showStatusBar : showStatusBar // ignore: cast_nullable_to_non_nullable
as bool,autoDoublePageInLandscape: null == autoDoublePageInLandscape ? _self.autoDoublePageInLandscape : autoDoublePageInLandscape // ignore: cast_nullable_to_non_nullable
as bool,doublePageMode: null == doublePageMode ? _self.doublePageMode : doublePageMode // ignore: cast_nullable_to_non_nullable
as bool,doublePageSeamless: null == doublePageSeamless ? _self.doublePageSeamless : doublePageSeamless // ignore: cast_nullable_to_non_nullable
as bool,doublePageLeadingBlank: null == doublePageLeadingBlank ? _self.doublePageLeadingBlank : doublePageLeadingBlank // ignore: cast_nullable_to_non_nullable
as bool,splitLandscapePages: null == splitLandscapePages ? _self.splitLandscapePages : splitLandscapePages // ignore: cast_nullable_to_non_nullable
as bool,landscapeSplitDirection: null == landscapeSplitDirection ? _self.landscapeSplitDirection : landscapeSplitDirection // ignore: cast_nullable_to_non_nullable
as int,sidePaddingEnabled: null == sidePaddingEnabled ? _self.sidePaddingEnabled : sidePaddingEnabled // ignore: cast_nullable_to_non_nullable
as bool,sidePaddingPercent: null == sidePaddingPercent ? _self.sidePaddingPercent : sidePaddingPercent // ignore: cast_nullable_to_non_nullable
as int,showChapterTransitionCard: null == showChapterTransitionCard ? _self.showChapterTransitionCard : showChapterTransitionCard // ignore: cast_nullable_to_non_nullable
as bool,pageTurnBoundarySwitchChapter: null == pageTurnBoundarySwitchChapter ? _self.pageTurnBoundarySwitchChapter : pageTurnBoundarySwitchChapter // ignore: cast_nullable_to_non_nullable
as bool,volumeKeyPageTurn: null == volumeKeyPageTurn ? _self.volumeKeyPageTurn : volumeKeyPageTurn // ignore: cast_nullable_to_non_nullable
as bool,volumeKeyPageTurnDistancePercent: null == volumeKeyPageTurnDistancePercent ? _self.volumeKeyPageTurnDistancePercent : volumeKeyPageTurnDistancePercent // ignore: cast_nullable_to_non_nullable
as int,doubleTapZoom: null == doubleTapZoom ? _self.doubleTapZoom : doubleTapZoom // ignore: cast_nullable_to_non_nullable
as bool,doubleTapOpenMenu: null == doubleTapOpenMenu ? _self.doubleTapOpenMenu : doubleTapOpenMenu // ignore: cast_nullable_to_non_nullable
as bool,zoomedContinuousScroll: null == zoomedContinuousScroll ? _self.zoomedContinuousScroll : zoomedContinuousScroll // ignore: cast_nullable_to_non_nullable
as bool,pageInfoShowPage: null == pageInfoShowPage ? _self.pageInfoShowPage : pageInfoShowPage // ignore: cast_nullable_to_non_nullable
as bool,pageInfoShowNetwork: null == pageInfoShowNetwork ? _self.pageInfoShowNetwork : pageInfoShowNetwork // ignore: cast_nullable_to_non_nullable
as bool,pageInfoShowBattery: null == pageInfoShowBattery ? _self.pageInfoShowBattery : pageInfoShowBattery // ignore: cast_nullable_to_non_nullable
as bool,pageInfoShowTime: null == pageInfoShowTime ? _self.pageInfoShowTime : pageInfoShowTime // ignore: cast_nullable_to_non_nullable
as bool,pageInfoVerticalPosition: null == pageInfoVerticalPosition ? _self.pageInfoVerticalPosition : pageInfoVerticalPosition // ignore: cast_nullable_to_non_nullable
as ReaderInfoVerticalPosition,pageInfoTopInStatusBar: null == pageInfoTopInStatusBar ? _self.pageInfoTopInStatusBar : pageInfoTopInStatusBar // ignore: cast_nullable_to_non_nullable
as bool,pageInfoHorizontalPosition: null == pageInfoHorizontalPosition ? _self.pageInfoHorizontalPosition : pageInfoHorizontalPosition // ignore: cast_nullable_to_non_nullable
as ReaderInfoHorizontalPosition,pageInfoEdgePadding: null == pageInfoEdgePadding ? _self.pageInfoEdgePadding : pageInfoEdgePadding // ignore: cast_nullable_to_non_nullable
as int,pageInfoOpacityPercent: null == pageInfoOpacityPercent ? _self.pageInfoOpacityPercent : pageInfoOpacityPercent // ignore: cast_nullable_to_non_nullable
as int,pageInfoFontSize: null == pageInfoFontSize ? _self.pageInfoFontSize : pageInfoFontSize // ignore: cast_nullable_to_non_nullable
as int,imageDecodeMode: null == imageDecodeMode ? _self.imageDecodeMode : imageDecodeMode // ignore: cast_nullable_to_non_nullable
as ReaderImageDecodeMode,showBottomProgressBar: null == showBottomProgressBar ? _self.showBottomProgressBar : showBottomProgressBar // ignore: cast_nullable_to_non_nullable
as bool,bottomProgressBarGlow: null == bottomProgressBarGlow ? _self.bottomProgressBarGlow : bottomProgressBarGlow // ignore: cast_nullable_to_non_nullable
as bool,hoverRevealEnabled: null == hoverRevealEnabled ? _self.hoverRevealEnabled : hoverRevealEnabled // ignore: cast_nullable_to_non_nullable
as bool,hoverRevealTop: null == hoverRevealTop ? _self.hoverRevealTop : hoverRevealTop // ignore: cast_nullable_to_non_nullable
as bool,hoverRevealBottom: null == hoverRevealBottom ? _self.hoverRevealBottom : hoverRevealBottom // ignore: cast_nullable_to_non_nullable
as bool,hoverTriggerAreaTop: null == hoverTriggerAreaTop ? _self.hoverTriggerAreaTop : hoverTriggerAreaTop // ignore: cast_nullable_to_non_nullable
as int,hoverTriggerAreaBottom: null == hoverTriggerAreaBottom ? _self.hoverTriggerAreaBottom : hoverTriggerAreaBottom // ignore: cast_nullable_to_non_nullable
as int,hoverHideDelayMs: null == hoverHideDelayMs ? _self.hoverHideDelayMs : hoverHideDelayMs // ignore: cast_nullable_to_non_nullable
as int,hoverShowVisualIndicator: null == hoverShowVisualIndicator ? _self.hoverShowVisualIndicator : hoverShowVisualIndicator // ignore: cast_nullable_to_non_nullable
as bool,centerTapToggleBars: null == centerTapToggleBars ? _self.centerTapToggleBars : centerTapToggleBars // ignore: cast_nullable_to_non_nullable
as bool,topBarPinned: null == topBarPinned ? _self.topBarPinned : topBarPinned // ignore: cast_nullable_to_non_nullable
as bool,bottomBarPinned: null == bottomBarPinned ? _self.bottomBarPinned : bottomBarPinned // ignore: cast_nullable_to_non_nullable
as bool,showThumbnailStrip: null == showThumbnailStrip ? _self.showThumbnailStrip : showThumbnailStrip // ignore: cast_nullable_to_non_nullable
as bool,thumbnailStripOriginalAspectRatio: null == thumbnailStripOriginalAspectRatio ? _self.thumbnailStripOriginalAspectRatio : thumbnailStripOriginalAspectRatio // ignore: cast_nullable_to_non_nullable
as bool,transparentTopBar: null == transparentTopBar ? _self.transparentTopBar : transparentTopBar // ignore: cast_nullable_to_non_nullable
as bool,topBarScrimOpacityPercent: null == topBarScrimOpacityPercent ? _self.topBarScrimOpacityPercent : topBarScrimOpacityPercent // ignore: cast_nullable_to_non_nullable
as int,readingDirectionToggle: null == readingDirectionToggle ? _self.readingDirectionToggle : readingDirectionToggle // ignore: cast_nullable_to_non_nullable
as bool,readerFitMode: null == readerFitMode ? _self.readerFitMode : readerFitMode // ignore: cast_nullable_to_non_nullable
as ReaderFitMode,readerAutoRotation: null == readerAutoRotation ? _self.readerAutoRotation : readerAutoRotation // ignore: cast_nullable_to_non_nullable
as ReaderAutoRotation,readerWidePageStretch: null == readerWidePageStretch ? _self.readerWidePageStretch : readerWidePageStretch // ignore: cast_nullable_to_non_nullable
as ReaderWidePageStretch,swipePreviewEnabled: null == swipePreviewEnabled ? _self.swipePreviewEnabled : swipePreviewEnabled // ignore: cast_nullable_to_non_nullable
as bool,readerPageOrderMode: null == readerPageOrderMode ? _self.readerPageOrderMode : readerPageOrderMode // ignore: cast_nullable_to_non_nullable
as ReaderPageOrderMode,slideshowEnabled: null == slideshowEnabled ? _self.slideshowEnabled : slideshowEnabled // ignore: cast_nullable_to_non_nullable
as bool,slideshowEndAction: null == slideshowEndAction ? _self.slideshowEndAction : slideshowEndAction // ignore: cast_nullable_to_non_nullable
as ReaderSlideshowEndAction,slideshowIntervalMs: null == slideshowIntervalMs ? _self.slideshowIntervalMs : slideshowIntervalMs // ignore: cast_nullable_to_non_nullable
as int,slideshowColumnStepPercent: null == slideshowColumnStepPercent ? _self.slideshowColumnStepPercent : slideshowColumnStepPercent // ignore: cast_nullable_to_non_nullable
as int,slideshowShowProgress: null == slideshowShowProgress ? _self.slideshowShowProgress : slideshowShowProgress // ignore: cast_nullable_to_non_nullable
as bool,magnifierEnabled: null == magnifierEnabled ? _self.magnifierEnabled : magnifierEnabled // ignore: cast_nullable_to_non_nullable
as bool,magnifierMode: null == magnifierMode ? _self.magnifierMode : magnifierMode // ignore: cast_nullable_to_non_nullable
as ReaderMagnifierMode,magnifierZoomPercent: null == magnifierZoomPercent ? _self.magnifierZoomPercent : magnifierZoomPercent // ignore: cast_nullable_to_non_nullable
as int,magnifierSizeLogical: null == magnifierSizeLogical ? _self.magnifierSizeLogical : magnifierSizeLogical // ignore: cast_nullable_to_non_nullable
as int,magnifierLocked: null == magnifierLocked ? _self.magnifierLocked : magnifierLocked // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}


/// @nodoc
mixin _$EInkSettingState implements DiagnosticableTreeMixin {

/// 墨水屏模式总开关。命中 e-ink 设备时首启自动打开，用户手动关掉后不再自动开启。
 bool get enabled;/// 设备检测是否已经处理过一次，避免每次启动都覆盖用户的选择。
 bool get detectionHandled;/// 页面跳转不做滑动/淡入动画，直接出图。
 bool get noRouteTransition;/// 滚动到边界不回弹。
 bool get noScrollBounce;/// 图片加载占位不转圈（转圈会驱动墨水屏持续局刷，残影很重）。
 bool get noLoadingSpinner; EinkRefreshMode get refreshMode;/// 每翻多少页自动整屏刷新一次；0 表示不自动刷新。
 int get autoRefreshEveryNTurns; bool get showRefreshButton;
/// Create a copy of EInkSettingState
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$EInkSettingStateCopyWith<EInkSettingState> get copyWith => _$EInkSettingStateCopyWithImpl<EInkSettingState>(this as EInkSettingState, _$identity);

  /// Serializes this EInkSettingState to a JSON map.
  Map<String, dynamic> toJson();

@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
  final _this = this as EInkSettingState;
  properties
    ..add(DiagnosticsProperty('type', 'EInkSettingState'))
    ..add(DiagnosticsProperty('enabled', _this.enabled))..add(DiagnosticsProperty('detectionHandled', _this.detectionHandled))..add(DiagnosticsProperty('noRouteTransition', _this.noRouteTransition))..add(DiagnosticsProperty('noScrollBounce', _this.noScrollBounce))..add(DiagnosticsProperty('noLoadingSpinner', _this.noLoadingSpinner))..add(DiagnosticsProperty('refreshMode', _this.refreshMode))..add(DiagnosticsProperty('autoRefreshEveryNTurns', _this.autoRefreshEveryNTurns))..add(DiagnosticsProperty('showRefreshButton', _this.showRefreshButton));
}

@override
bool operator ==(Object other) {
  final _this = this as EInkSettingState;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is EInkSettingState&&(identical(other.enabled, _this.enabled) || other.enabled == _this.enabled)&&(identical(other.detectionHandled, _this.detectionHandled) || other.detectionHandled == _this.detectionHandled)&&(identical(other.noRouteTransition, _this.noRouteTransition) || other.noRouteTransition == _this.noRouteTransition)&&(identical(other.noScrollBounce, _this.noScrollBounce) || other.noScrollBounce == _this.noScrollBounce)&&(identical(other.noLoadingSpinner, _this.noLoadingSpinner) || other.noLoadingSpinner == _this.noLoadingSpinner)&&(identical(other.refreshMode, _this.refreshMode) || other.refreshMode == _this.refreshMode)&&(identical(other.autoRefreshEveryNTurns, _this.autoRefreshEveryNTurns) || other.autoRefreshEveryNTurns == _this.autoRefreshEveryNTurns)&&(identical(other.showRefreshButton, _this.showRefreshButton) || other.showRefreshButton == _this.showRefreshButton));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as EInkSettingState;
  return Object.hash(runtimeType,_this.enabled,_this.detectionHandled,_this.noRouteTransition,_this.noScrollBounce,_this.noLoadingSpinner,_this.refreshMode,_this.autoRefreshEveryNTurns,_this.showRefreshButton);
}

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
  final _this = this as EInkSettingState;
  return 'EInkSettingState(enabled: ${_this.enabled}, detectionHandled: ${_this.detectionHandled}, noRouteTransition: ${_this.noRouteTransition}, noScrollBounce: ${_this.noScrollBounce}, noLoadingSpinner: ${_this.noLoadingSpinner}, refreshMode: ${_this.refreshMode}, autoRefreshEveryNTurns: ${_this.autoRefreshEveryNTurns}, showRefreshButton: ${_this.showRefreshButton})';
}


}

/// @nodoc
abstract mixin class $EInkSettingStateCopyWith<$Res>  {
  factory $EInkSettingStateCopyWith(EInkSettingState value, $Res Function(EInkSettingState) _then) = _$EInkSettingStateCopyWithImpl;
@useResult
$Res call({
 bool enabled, bool detectionHandled, bool noRouteTransition, bool noScrollBounce, bool noLoadingSpinner, EinkRefreshMode refreshMode, int autoRefreshEveryNTurns, bool showRefreshButton
});




}
/// @nodoc
class _$EInkSettingStateCopyWithImpl<$Res>
    implements $EInkSettingStateCopyWith<$Res> {
  _$EInkSettingStateCopyWithImpl(this._self, this._then);

  final EInkSettingState _self;
  final $Res Function(EInkSettingState) _then;

/// Create a copy of EInkSettingState
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? enabled = null,Object? detectionHandled = null,Object? noRouteTransition = null,Object? noScrollBounce = null,Object? noLoadingSpinner = null,Object? refreshMode = null,Object? autoRefreshEveryNTurns = null,Object? showRefreshButton = null,}) {
  return _then(EInkSettingState(
enabled: null == enabled ? _self.enabled : enabled // ignore: cast_nullable_to_non_nullable
as bool,detectionHandled: null == detectionHandled ? _self.detectionHandled : detectionHandled // ignore: cast_nullable_to_non_nullable
as bool,noRouteTransition: null == noRouteTransition ? _self.noRouteTransition : noRouteTransition // ignore: cast_nullable_to_non_nullable
as bool,noScrollBounce: null == noScrollBounce ? _self.noScrollBounce : noScrollBounce // ignore: cast_nullable_to_non_nullable
as bool,noLoadingSpinner: null == noLoadingSpinner ? _self.noLoadingSpinner : noLoadingSpinner // ignore: cast_nullable_to_non_nullable
as bool,refreshMode: null == refreshMode ? _self.refreshMode : refreshMode // ignore: cast_nullable_to_non_nullable
as EinkRefreshMode,autoRefreshEveryNTurns: null == autoRefreshEveryNTurns ? _self.autoRefreshEveryNTurns : autoRefreshEveryNTurns // ignore: cast_nullable_to_non_nullable
as int,showRefreshButton: null == showRefreshButton ? _self.showRefreshButton : showRefreshButton // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}


/// Adds pattern-matching-related methods to [EInkSettingState].
extension EInkSettingStatePatterns on EInkSettingState {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _EInkSettingState value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _EInkSettingState() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _EInkSettingState value)  $default,){
final _that = this;
switch (_that) {
case _EInkSettingState():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _EInkSettingState value)?  $default,){
final _that = this;
switch (_that) {
case _EInkSettingState() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( bool enabled,  bool detectionHandled,  bool noRouteTransition,  bool noScrollBounce,  bool noLoadingSpinner,  EinkRefreshMode refreshMode,  int autoRefreshEveryNTurns,  bool showRefreshButton)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _EInkSettingState() when $default != null:
return $default(_that.enabled,_that.detectionHandled,_that.noRouteTransition,_that.noScrollBounce,_that.noLoadingSpinner,_that.refreshMode,_that.autoRefreshEveryNTurns,_that.showRefreshButton);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( bool enabled,  bool detectionHandled,  bool noRouteTransition,  bool noScrollBounce,  bool noLoadingSpinner,  EinkRefreshMode refreshMode,  int autoRefreshEveryNTurns,  bool showRefreshButton)  $default,) {final _that = this;
switch (_that) {
case _EInkSettingState():
return $default(_that.enabled,_that.detectionHandled,_that.noRouteTransition,_that.noScrollBounce,_that.noLoadingSpinner,_that.refreshMode,_that.autoRefreshEveryNTurns,_that.showRefreshButton);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( bool enabled,  bool detectionHandled,  bool noRouteTransition,  bool noScrollBounce,  bool noLoadingSpinner,  EinkRefreshMode refreshMode,  int autoRefreshEveryNTurns,  bool showRefreshButton)?  $default,) {final _that = this;
switch (_that) {
case _EInkSettingState() when $default != null:
return $default(_that.enabled,_that.detectionHandled,_that.noRouteTransition,_that.noScrollBounce,_that.noLoadingSpinner,_that.refreshMode,_that.autoRefreshEveryNTurns,_that.showRefreshButton);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _EInkSettingState extends EInkSettingState with DiagnosticableTreeMixin {
  const _EInkSettingState({this.enabled = false, this.detectionHandled = false, this.noRouteTransition = true, this.noScrollBounce = true, this.noLoadingSpinner = true, this.refreshMode = EinkRefreshMode.fullFlash, this.autoRefreshEveryNTurns = 5, this.showRefreshButton = true}): super._();
  factory _EInkSettingState.fromJson(Map<String, dynamic> json) => _$EInkSettingStateFromJson(json);

/// 墨水屏模式总开关。命中 e-ink 设备时首启自动打开，用户手动关掉后不再自动开启。
@override@JsonKey() final  bool enabled;
/// 设备检测是否已经处理过一次，避免每次启动都覆盖用户的选择。
@override@JsonKey() final  bool detectionHandled;
/// 页面跳转不做滑动/淡入动画，直接出图。
@override@JsonKey() final  bool noRouteTransition;
/// 滚动到边界不回弹。
@override@JsonKey() final  bool noScrollBounce;
/// 图片加载占位不转圈（转圈会驱动墨水屏持续局刷，残影很重）。
@override@JsonKey() final  bool noLoadingSpinner;
@override@JsonKey() final  EinkRefreshMode refreshMode;
/// 每翻多少页自动整屏刷新一次；0 表示不自动刷新。
@override@JsonKey() final  int autoRefreshEveryNTurns;
@override@JsonKey() final  bool showRefreshButton;

/// Create a copy of EInkSettingState
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$EInkSettingStateCopyWith<_EInkSettingState> get copyWith => __$EInkSettingStateCopyWithImpl<_EInkSettingState>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$EInkSettingStateToJson(this, );
}
@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    properties
    ..add(DiagnosticsProperty('type', 'EInkSettingState'))
    ..add(DiagnosticsProperty('enabled', enabled))..add(DiagnosticsProperty('detectionHandled', detectionHandled))..add(DiagnosticsProperty('noRouteTransition', noRouteTransition))..add(DiagnosticsProperty('noScrollBounce', noScrollBounce))..add(DiagnosticsProperty('noLoadingSpinner', noLoadingSpinner))..add(DiagnosticsProperty('refreshMode', refreshMode))..add(DiagnosticsProperty('autoRefreshEveryNTurns', autoRefreshEveryNTurns))..add(DiagnosticsProperty('showRefreshButton', showRefreshButton));
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _EInkSettingState&&(identical(other.enabled, enabled) || other.enabled == enabled)&&(identical(other.detectionHandled, detectionHandled) || other.detectionHandled == detectionHandled)&&(identical(other.noRouteTransition, noRouteTransition) || other.noRouteTransition == noRouteTransition)&&(identical(other.noScrollBounce, noScrollBounce) || other.noScrollBounce == noScrollBounce)&&(identical(other.noLoadingSpinner, noLoadingSpinner) || other.noLoadingSpinner == noLoadingSpinner)&&(identical(other.refreshMode, refreshMode) || other.refreshMode == refreshMode)&&(identical(other.autoRefreshEveryNTurns, autoRefreshEveryNTurns) || other.autoRefreshEveryNTurns == autoRefreshEveryNTurns)&&(identical(other.showRefreshButton, showRefreshButton) || other.showRefreshButton == showRefreshButton));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,enabled,detectionHandled,noRouteTransition,noScrollBounce,noLoadingSpinner,refreshMode,autoRefreshEveryNTurns,showRefreshButton);
}

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
    return 'EInkSettingState(enabled: $enabled, detectionHandled: $detectionHandled, noRouteTransition: $noRouteTransition, noScrollBounce: $noScrollBounce, noLoadingSpinner: $noLoadingSpinner, refreshMode: $refreshMode, autoRefreshEveryNTurns: $autoRefreshEveryNTurns, showRefreshButton: $showRefreshButton)';
}


}

/// @nodoc
abstract mixin class _$EInkSettingStateCopyWith<$Res> implements $EInkSettingStateCopyWith<$Res> {
  factory _$EInkSettingStateCopyWith(_EInkSettingState value, $Res Function(_EInkSettingState) _then) = __$EInkSettingStateCopyWithImpl;
@override @useResult
$Res call({
 bool enabled, bool detectionHandled, bool noRouteTransition, bool noScrollBounce, bool noLoadingSpinner, EinkRefreshMode refreshMode, int autoRefreshEveryNTurns, bool showRefreshButton
});




}
/// @nodoc
class __$EInkSettingStateCopyWithImpl<$Res>
    implements _$EInkSettingStateCopyWith<$Res> {
  __$EInkSettingStateCopyWithImpl(this._self, this._then);

  final _EInkSettingState _self;
  final $Res Function(_EInkSettingState) _then;

/// Create a copy of EInkSettingState
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? enabled = null,Object? detectionHandled = null,Object? noRouteTransition = null,Object? noScrollBounce = null,Object? noLoadingSpinner = null,Object? refreshMode = null,Object? autoRefreshEveryNTurns = null,Object? showRefreshButton = null,}) {
  return _then(_EInkSettingState(
enabled: null == enabled ? _self.enabled : enabled // ignore: cast_nullable_to_non_nullable
as bool,detectionHandled: null == detectionHandled ? _self.detectionHandled : detectionHandled // ignore: cast_nullable_to_non_nullable
as bool,noRouteTransition: null == noRouteTransition ? _self.noRouteTransition : noRouteTransition // ignore: cast_nullable_to_non_nullable
as bool,noScrollBounce: null == noScrollBounce ? _self.noScrollBounce : noScrollBounce // ignore: cast_nullable_to_non_nullable
as bool,noLoadingSpinner: null == noLoadingSpinner ? _self.noLoadingSpinner : noLoadingSpinner // ignore: cast_nullable_to_non_nullable
as bool,refreshMode: null == refreshMode ? _self.refreshMode : refreshMode // ignore: cast_nullable_to_non_nullable
as EinkRefreshMode,autoRefreshEveryNTurns: null == autoRefreshEveryNTurns ? _self.autoRefreshEveryNTurns : autoRefreshEveryNTurns // ignore: cast_nullable_to_non_nullable
as int,showRefreshButton: null == showRefreshButton ? _self.showRefreshButton : showRefreshButton // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}


/// @nodoc
mixin _$BookshelfSettingState implements DiagnosticableTreeMixin {

 int get homePageIndex; bool get rememberFavoriteSort; String get favoriteSort; bool get rememberHistorySort; String get historySort; bool get rememberDownloadSort; String get downloadSort; bool get hideFavoriteFolders; bool get hideDownloadFolders; bool get hideFavoriteFolderComics; bool get hideDownloadFolderComics; bool get detailLayout; bool get showFavoriteBadge; bool get reverseChapters; bool get shelfCardContextMenu;
/// Create a copy of BookshelfSettingState
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$BookshelfSettingStateCopyWith<BookshelfSettingState> get copyWith => _$BookshelfSettingStateCopyWithImpl<BookshelfSettingState>(this as BookshelfSettingState, _$identity);

  /// Serializes this BookshelfSettingState to a JSON map.
  Map<String, dynamic> toJson();

@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
  final _this = this as BookshelfSettingState;
  properties
    ..add(DiagnosticsProperty('type', 'BookshelfSettingState'))
    ..add(DiagnosticsProperty('homePageIndex', _this.homePageIndex))..add(DiagnosticsProperty('rememberFavoriteSort', _this.rememberFavoriteSort))..add(DiagnosticsProperty('favoriteSort', _this.favoriteSort))..add(DiagnosticsProperty('rememberHistorySort', _this.rememberHistorySort))..add(DiagnosticsProperty('historySort', _this.historySort))..add(DiagnosticsProperty('rememberDownloadSort', _this.rememberDownloadSort))..add(DiagnosticsProperty('downloadSort', _this.downloadSort))..add(DiagnosticsProperty('hideFavoriteFolders', _this.hideFavoriteFolders))..add(DiagnosticsProperty('hideDownloadFolders', _this.hideDownloadFolders))..add(DiagnosticsProperty('hideFavoriteFolderComics', _this.hideFavoriteFolderComics))..add(DiagnosticsProperty('hideDownloadFolderComics', _this.hideDownloadFolderComics))..add(DiagnosticsProperty('detailLayout', _this.detailLayout))..add(DiagnosticsProperty('showFavoriteBadge', _this.showFavoriteBadge))..add(DiagnosticsProperty('reverseChapters', _this.reverseChapters))..add(DiagnosticsProperty('shelfCardContextMenu', _this.shelfCardContextMenu));
}

@override
bool operator ==(Object other) {
  final _this = this as BookshelfSettingState;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is BookshelfSettingState&&(identical(other.homePageIndex, _this.homePageIndex) || other.homePageIndex == _this.homePageIndex)&&(identical(other.rememberFavoriteSort, _this.rememberFavoriteSort) || other.rememberFavoriteSort == _this.rememberFavoriteSort)&&(identical(other.favoriteSort, _this.favoriteSort) || other.favoriteSort == _this.favoriteSort)&&(identical(other.rememberHistorySort, _this.rememberHistorySort) || other.rememberHistorySort == _this.rememberHistorySort)&&(identical(other.historySort, _this.historySort) || other.historySort == _this.historySort)&&(identical(other.rememberDownloadSort, _this.rememberDownloadSort) || other.rememberDownloadSort == _this.rememberDownloadSort)&&(identical(other.downloadSort, _this.downloadSort) || other.downloadSort == _this.downloadSort)&&(identical(other.hideFavoriteFolders, _this.hideFavoriteFolders) || other.hideFavoriteFolders == _this.hideFavoriteFolders)&&(identical(other.hideDownloadFolders, _this.hideDownloadFolders) || other.hideDownloadFolders == _this.hideDownloadFolders)&&(identical(other.hideFavoriteFolderComics, _this.hideFavoriteFolderComics) || other.hideFavoriteFolderComics == _this.hideFavoriteFolderComics)&&(identical(other.hideDownloadFolderComics, _this.hideDownloadFolderComics) || other.hideDownloadFolderComics == _this.hideDownloadFolderComics)&&(identical(other.detailLayout, _this.detailLayout) || other.detailLayout == _this.detailLayout)&&(identical(other.showFavoriteBadge, _this.showFavoriteBadge) || other.showFavoriteBadge == _this.showFavoriteBadge)&&(identical(other.reverseChapters, _this.reverseChapters) || other.reverseChapters == _this.reverseChapters)&&(identical(other.shelfCardContextMenu, _this.shelfCardContextMenu) || other.shelfCardContextMenu == _this.shelfCardContextMenu));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as BookshelfSettingState;
  return Object.hash(runtimeType,_this.homePageIndex,_this.rememberFavoriteSort,_this.favoriteSort,_this.rememberHistorySort,_this.historySort,_this.rememberDownloadSort,_this.downloadSort,_this.hideFavoriteFolders,_this.hideDownloadFolders,_this.hideFavoriteFolderComics,_this.hideDownloadFolderComics,_this.detailLayout,_this.showFavoriteBadge,_this.reverseChapters,_this.shelfCardContextMenu);
}

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
  final _this = this as BookshelfSettingState;
  return 'BookshelfSettingState(homePageIndex: ${_this.homePageIndex}, rememberFavoriteSort: ${_this.rememberFavoriteSort}, favoriteSort: ${_this.favoriteSort}, rememberHistorySort: ${_this.rememberHistorySort}, historySort: ${_this.historySort}, rememberDownloadSort: ${_this.rememberDownloadSort}, downloadSort: ${_this.downloadSort}, hideFavoriteFolders: ${_this.hideFavoriteFolders}, hideDownloadFolders: ${_this.hideDownloadFolders}, hideFavoriteFolderComics: ${_this.hideFavoriteFolderComics}, hideDownloadFolderComics: ${_this.hideDownloadFolderComics}, detailLayout: ${_this.detailLayout}, showFavoriteBadge: ${_this.showFavoriteBadge}, reverseChapters: ${_this.reverseChapters}, shelfCardContextMenu: ${_this.shelfCardContextMenu})';
}


}

/// @nodoc
abstract mixin class $BookshelfSettingStateCopyWith<$Res>  {
  factory $BookshelfSettingStateCopyWith(BookshelfSettingState value, $Res Function(BookshelfSettingState) _then) = _$BookshelfSettingStateCopyWithImpl;
@useResult
$Res call({
 int homePageIndex, bool rememberFavoriteSort, String favoriteSort, bool rememberHistorySort, String historySort, bool rememberDownloadSort, String downloadSort, bool hideFavoriteFolders, bool hideDownloadFolders, bool hideFavoriteFolderComics, bool hideDownloadFolderComics, bool detailLayout, bool showFavoriteBadge, bool reverseChapters, bool shelfCardContextMenu
});




}
/// @nodoc
class _$BookshelfSettingStateCopyWithImpl<$Res>
    implements $BookshelfSettingStateCopyWith<$Res> {
  _$BookshelfSettingStateCopyWithImpl(this._self, this._then);

  final BookshelfSettingState _self;
  final $Res Function(BookshelfSettingState) _then;

/// Create a copy of BookshelfSettingState
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? homePageIndex = null,Object? rememberFavoriteSort = null,Object? favoriteSort = null,Object? rememberHistorySort = null,Object? historySort = null,Object? rememberDownloadSort = null,Object? downloadSort = null,Object? hideFavoriteFolders = null,Object? hideDownloadFolders = null,Object? hideFavoriteFolderComics = null,Object? hideDownloadFolderComics = null,Object? detailLayout = null,Object? showFavoriteBadge = null,Object? reverseChapters = null,Object? shelfCardContextMenu = null,}) {
  return _then(BookshelfSettingState(
homePageIndex: null == homePageIndex ? _self.homePageIndex : homePageIndex // ignore: cast_nullable_to_non_nullable
as int,rememberFavoriteSort: null == rememberFavoriteSort ? _self.rememberFavoriteSort : rememberFavoriteSort // ignore: cast_nullable_to_non_nullable
as bool,favoriteSort: null == favoriteSort ? _self.favoriteSort : favoriteSort // ignore: cast_nullable_to_non_nullable
as String,rememberHistorySort: null == rememberHistorySort ? _self.rememberHistorySort : rememberHistorySort // ignore: cast_nullable_to_non_nullable
as bool,historySort: null == historySort ? _self.historySort : historySort // ignore: cast_nullable_to_non_nullable
as String,rememberDownloadSort: null == rememberDownloadSort ? _self.rememberDownloadSort : rememberDownloadSort // ignore: cast_nullable_to_non_nullable
as bool,downloadSort: null == downloadSort ? _self.downloadSort : downloadSort // ignore: cast_nullable_to_non_nullable
as String,hideFavoriteFolders: null == hideFavoriteFolders ? _self.hideFavoriteFolders : hideFavoriteFolders // ignore: cast_nullable_to_non_nullable
as bool,hideDownloadFolders: null == hideDownloadFolders ? _self.hideDownloadFolders : hideDownloadFolders // ignore: cast_nullable_to_non_nullable
as bool,hideFavoriteFolderComics: null == hideFavoriteFolderComics ? _self.hideFavoriteFolderComics : hideFavoriteFolderComics // ignore: cast_nullable_to_non_nullable
as bool,hideDownloadFolderComics: null == hideDownloadFolderComics ? _self.hideDownloadFolderComics : hideDownloadFolderComics // ignore: cast_nullable_to_non_nullable
as bool,detailLayout: null == detailLayout ? _self.detailLayout : detailLayout // ignore: cast_nullable_to_non_nullable
as bool,showFavoriteBadge: null == showFavoriteBadge ? _self.showFavoriteBadge : showFavoriteBadge // ignore: cast_nullable_to_non_nullable
as bool,reverseChapters: null == reverseChapters ? _self.reverseChapters : reverseChapters // ignore: cast_nullable_to_non_nullable
as bool,shelfCardContextMenu: null == shelfCardContextMenu ? _self.shelfCardContextMenu : shelfCardContextMenu // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}


/// Adds pattern-matching-related methods to [BookshelfSettingState].
extension BookshelfSettingStatePatterns on BookshelfSettingState {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _BookshelfSettingState value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _BookshelfSettingState() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _BookshelfSettingState value)  $default,){
final _that = this;
switch (_that) {
case _BookshelfSettingState():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _BookshelfSettingState value)?  $default,){
final _that = this;
switch (_that) {
case _BookshelfSettingState() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( int homePageIndex,  bool rememberFavoriteSort,  String favoriteSort,  bool rememberHistorySort,  String historySort,  bool rememberDownloadSort,  String downloadSort,  bool hideFavoriteFolders,  bool hideDownloadFolders,  bool hideFavoriteFolderComics,  bool hideDownloadFolderComics,  bool detailLayout,  bool showFavoriteBadge,  bool reverseChapters,  bool shelfCardContextMenu)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _BookshelfSettingState() when $default != null:
return $default(_that.homePageIndex,_that.rememberFavoriteSort,_that.favoriteSort,_that.rememberHistorySort,_that.historySort,_that.rememberDownloadSort,_that.downloadSort,_that.hideFavoriteFolders,_that.hideDownloadFolders,_that.hideFavoriteFolderComics,_that.hideDownloadFolderComics,_that.detailLayout,_that.showFavoriteBadge,_that.reverseChapters,_that.shelfCardContextMenu);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( int homePageIndex,  bool rememberFavoriteSort,  String favoriteSort,  bool rememberHistorySort,  String historySort,  bool rememberDownloadSort,  String downloadSort,  bool hideFavoriteFolders,  bool hideDownloadFolders,  bool hideFavoriteFolderComics,  bool hideDownloadFolderComics,  bool detailLayout,  bool showFavoriteBadge,  bool reverseChapters,  bool shelfCardContextMenu)  $default,) {final _that = this;
switch (_that) {
case _BookshelfSettingState():
return $default(_that.homePageIndex,_that.rememberFavoriteSort,_that.favoriteSort,_that.rememberHistorySort,_that.historySort,_that.rememberDownloadSort,_that.downloadSort,_that.hideFavoriteFolders,_that.hideDownloadFolders,_that.hideFavoriteFolderComics,_that.hideDownloadFolderComics,_that.detailLayout,_that.showFavoriteBadge,_that.reverseChapters,_that.shelfCardContextMenu);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( int homePageIndex,  bool rememberFavoriteSort,  String favoriteSort,  bool rememberHistorySort,  String historySort,  bool rememberDownloadSort,  String downloadSort,  bool hideFavoriteFolders,  bool hideDownloadFolders,  bool hideFavoriteFolderComics,  bool hideDownloadFolderComics,  bool detailLayout,  bool showFavoriteBadge,  bool reverseChapters,  bool shelfCardContextMenu)?  $default,) {final _that = this;
switch (_that) {
case _BookshelfSettingState() when $default != null:
return $default(_that.homePageIndex,_that.rememberFavoriteSort,_that.favoriteSort,_that.rememberHistorySort,_that.historySort,_that.rememberDownloadSort,_that.downloadSort,_that.hideFavoriteFolders,_that.hideDownloadFolders,_that.hideFavoriteFolderComics,_that.hideDownloadFolderComics,_that.detailLayout,_that.showFavoriteBadge,_that.reverseChapters,_that.shelfCardContextMenu);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _BookshelfSettingState with DiagnosticableTreeMixin implements BookshelfSettingState {
  const _BookshelfSettingState({this.homePageIndex = 0, this.rememberFavoriteSort = false, this.favoriteSort = 'dd', this.rememberHistorySort = false, this.historySort = 'dd', this.rememberDownloadSort = false, this.downloadSort = 'dd', this.hideFavoriteFolders = false, this.hideDownloadFolders = false, this.hideFavoriteFolderComics = false, this.hideDownloadFolderComics = false, this.detailLayout = false, this.showFavoriteBadge = true, this.reverseChapters = false, this.shelfCardContextMenu = true});
  factory _BookshelfSettingState.fromJson(Map<String, dynamic> json) => _$BookshelfSettingStateFromJson(json);

@override@JsonKey() final  int homePageIndex;
@override@JsonKey() final  bool rememberFavoriteSort;
@override@JsonKey() final  String favoriteSort;
@override@JsonKey() final  bool rememberHistorySort;
@override@JsonKey() final  String historySort;
@override@JsonKey() final  bool rememberDownloadSort;
@override@JsonKey() final  String downloadSort;
@override@JsonKey() final  bool hideFavoriteFolders;
@override@JsonKey() final  bool hideDownloadFolders;
@override@JsonKey() final  bool hideFavoriteFolderComics;
@override@JsonKey() final  bool hideDownloadFolderComics;
@override@JsonKey() final  bool detailLayout;
@override@JsonKey() final  bool showFavoriteBadge;
@override@JsonKey() final  bool reverseChapters;
@override@JsonKey() final  bool shelfCardContextMenu;

/// Create a copy of BookshelfSettingState
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$BookshelfSettingStateCopyWith<_BookshelfSettingState> get copyWith => __$BookshelfSettingStateCopyWithImpl<_BookshelfSettingState>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$BookshelfSettingStateToJson(this, );
}
@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    properties
    ..add(DiagnosticsProperty('type', 'BookshelfSettingState'))
    ..add(DiagnosticsProperty('homePageIndex', homePageIndex))..add(DiagnosticsProperty('rememberFavoriteSort', rememberFavoriteSort))..add(DiagnosticsProperty('favoriteSort', favoriteSort))..add(DiagnosticsProperty('rememberHistorySort', rememberHistorySort))..add(DiagnosticsProperty('historySort', historySort))..add(DiagnosticsProperty('rememberDownloadSort', rememberDownloadSort))..add(DiagnosticsProperty('downloadSort', downloadSort))..add(DiagnosticsProperty('hideFavoriteFolders', hideFavoriteFolders))..add(DiagnosticsProperty('hideDownloadFolders', hideDownloadFolders))..add(DiagnosticsProperty('hideFavoriteFolderComics', hideFavoriteFolderComics))..add(DiagnosticsProperty('hideDownloadFolderComics', hideDownloadFolderComics))..add(DiagnosticsProperty('detailLayout', detailLayout))..add(DiagnosticsProperty('showFavoriteBadge', showFavoriteBadge))..add(DiagnosticsProperty('reverseChapters', reverseChapters))..add(DiagnosticsProperty('shelfCardContextMenu', shelfCardContextMenu));
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _BookshelfSettingState&&(identical(other.homePageIndex, homePageIndex) || other.homePageIndex == homePageIndex)&&(identical(other.rememberFavoriteSort, rememberFavoriteSort) || other.rememberFavoriteSort == rememberFavoriteSort)&&(identical(other.favoriteSort, favoriteSort) || other.favoriteSort == favoriteSort)&&(identical(other.rememberHistorySort, rememberHistorySort) || other.rememberHistorySort == rememberHistorySort)&&(identical(other.historySort, historySort) || other.historySort == historySort)&&(identical(other.rememberDownloadSort, rememberDownloadSort) || other.rememberDownloadSort == rememberDownloadSort)&&(identical(other.downloadSort, downloadSort) || other.downloadSort == downloadSort)&&(identical(other.hideFavoriteFolders, hideFavoriteFolders) || other.hideFavoriteFolders == hideFavoriteFolders)&&(identical(other.hideDownloadFolders, hideDownloadFolders) || other.hideDownloadFolders == hideDownloadFolders)&&(identical(other.hideFavoriteFolderComics, hideFavoriteFolderComics) || other.hideFavoriteFolderComics == hideFavoriteFolderComics)&&(identical(other.hideDownloadFolderComics, hideDownloadFolderComics) || other.hideDownloadFolderComics == hideDownloadFolderComics)&&(identical(other.detailLayout, detailLayout) || other.detailLayout == detailLayout)&&(identical(other.showFavoriteBadge, showFavoriteBadge) || other.showFavoriteBadge == showFavoriteBadge)&&(identical(other.reverseChapters, reverseChapters) || other.reverseChapters == reverseChapters)&&(identical(other.shelfCardContextMenu, shelfCardContextMenu) || other.shelfCardContextMenu == shelfCardContextMenu));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,homePageIndex,rememberFavoriteSort,favoriteSort,rememberHistorySort,historySort,rememberDownloadSort,downloadSort,hideFavoriteFolders,hideDownloadFolders,hideFavoriteFolderComics,hideDownloadFolderComics,detailLayout,showFavoriteBadge,reverseChapters,shelfCardContextMenu);
}

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
    return 'BookshelfSettingState(homePageIndex: $homePageIndex, rememberFavoriteSort: $rememberFavoriteSort, favoriteSort: $favoriteSort, rememberHistorySort: $rememberHistorySort, historySort: $historySort, rememberDownloadSort: $rememberDownloadSort, downloadSort: $downloadSort, hideFavoriteFolders: $hideFavoriteFolders, hideDownloadFolders: $hideDownloadFolders, hideFavoriteFolderComics: $hideFavoriteFolderComics, hideDownloadFolderComics: $hideDownloadFolderComics, detailLayout: $detailLayout, showFavoriteBadge: $showFavoriteBadge, reverseChapters: $reverseChapters, shelfCardContextMenu: $shelfCardContextMenu)';
}


}

/// @nodoc
abstract mixin class _$BookshelfSettingStateCopyWith<$Res> implements $BookshelfSettingStateCopyWith<$Res> {
  factory _$BookshelfSettingStateCopyWith(_BookshelfSettingState value, $Res Function(_BookshelfSettingState) _then) = __$BookshelfSettingStateCopyWithImpl;
@override @useResult
$Res call({
 int homePageIndex, bool rememberFavoriteSort, String favoriteSort, bool rememberHistorySort, String historySort, bool rememberDownloadSort, String downloadSort, bool hideFavoriteFolders, bool hideDownloadFolders, bool hideFavoriteFolderComics, bool hideDownloadFolderComics, bool detailLayout, bool showFavoriteBadge, bool reverseChapters, bool shelfCardContextMenu
});




}
/// @nodoc
class __$BookshelfSettingStateCopyWithImpl<$Res>
    implements _$BookshelfSettingStateCopyWith<$Res> {
  __$BookshelfSettingStateCopyWithImpl(this._self, this._then);

  final _BookshelfSettingState _self;
  final $Res Function(_BookshelfSettingState) _then;

/// Create a copy of BookshelfSettingState
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? homePageIndex = null,Object? rememberFavoriteSort = null,Object? favoriteSort = null,Object? rememberHistorySort = null,Object? historySort = null,Object? rememberDownloadSort = null,Object? downloadSort = null,Object? hideFavoriteFolders = null,Object? hideDownloadFolders = null,Object? hideFavoriteFolderComics = null,Object? hideDownloadFolderComics = null,Object? detailLayout = null,Object? showFavoriteBadge = null,Object? reverseChapters = null,Object? shelfCardContextMenu = null,}) {
  return _then(_BookshelfSettingState(
homePageIndex: null == homePageIndex ? _self.homePageIndex : homePageIndex // ignore: cast_nullable_to_non_nullable
as int,rememberFavoriteSort: null == rememberFavoriteSort ? _self.rememberFavoriteSort : rememberFavoriteSort // ignore: cast_nullable_to_non_nullable
as bool,favoriteSort: null == favoriteSort ? _self.favoriteSort : favoriteSort // ignore: cast_nullable_to_non_nullable
as String,rememberHistorySort: null == rememberHistorySort ? _self.rememberHistorySort : rememberHistorySort // ignore: cast_nullable_to_non_nullable
as bool,historySort: null == historySort ? _self.historySort : historySort // ignore: cast_nullable_to_non_nullable
as String,rememberDownloadSort: null == rememberDownloadSort ? _self.rememberDownloadSort : rememberDownloadSort // ignore: cast_nullable_to_non_nullable
as bool,downloadSort: null == downloadSort ? _self.downloadSort : downloadSort // ignore: cast_nullable_to_non_nullable
as String,hideFavoriteFolders: null == hideFavoriteFolders ? _self.hideFavoriteFolders : hideFavoriteFolders // ignore: cast_nullable_to_non_nullable
as bool,hideDownloadFolders: null == hideDownloadFolders ? _self.hideDownloadFolders : hideDownloadFolders // ignore: cast_nullable_to_non_nullable
as bool,hideFavoriteFolderComics: null == hideFavoriteFolderComics ? _self.hideFavoriteFolderComics : hideFavoriteFolderComics // ignore: cast_nullable_to_non_nullable
as bool,hideDownloadFolderComics: null == hideDownloadFolderComics ? _self.hideDownloadFolderComics : hideDownloadFolderComics // ignore: cast_nullable_to_non_nullable
as bool,detailLayout: null == detailLayout ? _self.detailLayout : detailLayout // ignore: cast_nullable_to_non_nullable
as bool,showFavoriteBadge: null == showFavoriteBadge ? _self.showFavoriteBadge : showFavoriteBadge // ignore: cast_nullable_to_non_nullable
as bool,reverseChapters: null == reverseChapters ? _self.reverseChapters : reverseChapters // ignore: cast_nullable_to_non_nullable
as bool,shelfCardContextMenu: null == shelfCardContextMenu ? _self.shelfCardContextMenu : shelfCardContextMenu // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}


/// @nodoc
mixin _$ToastSettingState implements DiagnosticableTreeMixin {

 ToastPosition get position; int get edgePadding; int get durationMs; int get maxWidth; int get opacityPercent; int get maxVisible; int get animationDurationMs; bool get liquidGlass; bool get showProgressBar; bool get showIcon; bool get showCloseButton;
/// Create a copy of ToastSettingState
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ToastSettingStateCopyWith<ToastSettingState> get copyWith => _$ToastSettingStateCopyWithImpl<ToastSettingState>(this as ToastSettingState, _$identity);

  /// Serializes this ToastSettingState to a JSON map.
  Map<String, dynamic> toJson();

@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
  final _this = this as ToastSettingState;
  properties
    ..add(DiagnosticsProperty('type', 'ToastSettingState'))
    ..add(DiagnosticsProperty('position', _this.position))..add(DiagnosticsProperty('edgePadding', _this.edgePadding))..add(DiagnosticsProperty('durationMs', _this.durationMs))..add(DiagnosticsProperty('maxWidth', _this.maxWidth))..add(DiagnosticsProperty('opacityPercent', _this.opacityPercent))..add(DiagnosticsProperty('maxVisible', _this.maxVisible))..add(DiagnosticsProperty('animationDurationMs', _this.animationDurationMs))..add(DiagnosticsProperty('liquidGlass', _this.liquidGlass))..add(DiagnosticsProperty('showProgressBar', _this.showProgressBar))..add(DiagnosticsProperty('showIcon', _this.showIcon))..add(DiagnosticsProperty('showCloseButton', _this.showCloseButton));
}

@override
bool operator ==(Object other) {
  final _this = this as ToastSettingState;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ToastSettingState&&(identical(other.position, _this.position) || other.position == _this.position)&&(identical(other.edgePadding, _this.edgePadding) || other.edgePadding == _this.edgePadding)&&(identical(other.durationMs, _this.durationMs) || other.durationMs == _this.durationMs)&&(identical(other.maxWidth, _this.maxWidth) || other.maxWidth == _this.maxWidth)&&(identical(other.opacityPercent, _this.opacityPercent) || other.opacityPercent == _this.opacityPercent)&&(identical(other.maxVisible, _this.maxVisible) || other.maxVisible == _this.maxVisible)&&(identical(other.animationDurationMs, _this.animationDurationMs) || other.animationDurationMs == _this.animationDurationMs)&&(identical(other.liquidGlass, _this.liquidGlass) || other.liquidGlass == _this.liquidGlass)&&(identical(other.showProgressBar, _this.showProgressBar) || other.showProgressBar == _this.showProgressBar)&&(identical(other.showIcon, _this.showIcon) || other.showIcon == _this.showIcon)&&(identical(other.showCloseButton, _this.showCloseButton) || other.showCloseButton == _this.showCloseButton));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as ToastSettingState;
  return Object.hash(runtimeType,_this.position,_this.edgePadding,_this.durationMs,_this.maxWidth,_this.opacityPercent,_this.maxVisible,_this.animationDurationMs,_this.liquidGlass,_this.showProgressBar,_this.showIcon,_this.showCloseButton);
}

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
  final _this = this as ToastSettingState;
  return 'ToastSettingState(position: ${_this.position}, edgePadding: ${_this.edgePadding}, durationMs: ${_this.durationMs}, maxWidth: ${_this.maxWidth}, opacityPercent: ${_this.opacityPercent}, maxVisible: ${_this.maxVisible}, animationDurationMs: ${_this.animationDurationMs}, liquidGlass: ${_this.liquidGlass}, showProgressBar: ${_this.showProgressBar}, showIcon: ${_this.showIcon}, showCloseButton: ${_this.showCloseButton})';
}


}

/// @nodoc
abstract mixin class $ToastSettingStateCopyWith<$Res>  {
  factory $ToastSettingStateCopyWith(ToastSettingState value, $Res Function(ToastSettingState) _then) = _$ToastSettingStateCopyWithImpl;
@useResult
$Res call({
 ToastPosition position, int edgePadding, int durationMs, int maxWidth, int opacityPercent, int maxVisible, int animationDurationMs, bool liquidGlass, bool showProgressBar, bool showIcon, bool showCloseButton
});




}
/// @nodoc
class _$ToastSettingStateCopyWithImpl<$Res>
    implements $ToastSettingStateCopyWith<$Res> {
  _$ToastSettingStateCopyWithImpl(this._self, this._then);

  final ToastSettingState _self;
  final $Res Function(ToastSettingState) _then;

/// Create a copy of ToastSettingState
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? position = null,Object? edgePadding = null,Object? durationMs = null,Object? maxWidth = null,Object? opacityPercent = null,Object? maxVisible = null,Object? animationDurationMs = null,Object? liquidGlass = null,Object? showProgressBar = null,Object? showIcon = null,Object? showCloseButton = null,}) {
  return _then(ToastSettingState(
position: null == position ? _self.position : position // ignore: cast_nullable_to_non_nullable
as ToastPosition,edgePadding: null == edgePadding ? _self.edgePadding : edgePadding // ignore: cast_nullable_to_non_nullable
as int,durationMs: null == durationMs ? _self.durationMs : durationMs // ignore: cast_nullable_to_non_nullable
as int,maxWidth: null == maxWidth ? _self.maxWidth : maxWidth // ignore: cast_nullable_to_non_nullable
as int,opacityPercent: null == opacityPercent ? _self.opacityPercent : opacityPercent // ignore: cast_nullable_to_non_nullable
as int,maxVisible: null == maxVisible ? _self.maxVisible : maxVisible // ignore: cast_nullable_to_non_nullable
as int,animationDurationMs: null == animationDurationMs ? _self.animationDurationMs : animationDurationMs // ignore: cast_nullable_to_non_nullable
as int,liquidGlass: null == liquidGlass ? _self.liquidGlass : liquidGlass // ignore: cast_nullable_to_non_nullable
as bool,showProgressBar: null == showProgressBar ? _self.showProgressBar : showProgressBar // ignore: cast_nullable_to_non_nullable
as bool,showIcon: null == showIcon ? _self.showIcon : showIcon // ignore: cast_nullable_to_non_nullable
as bool,showCloseButton: null == showCloseButton ? _self.showCloseButton : showCloseButton // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}


/// Adds pattern-matching-related methods to [ToastSettingState].
extension ToastSettingStatePatterns on ToastSettingState {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ToastSettingState value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ToastSettingState() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ToastSettingState value)  $default,){
final _that = this;
switch (_that) {
case _ToastSettingState():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ToastSettingState value)?  $default,){
final _that = this;
switch (_that) {
case _ToastSettingState() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( ToastPosition position,  int edgePadding,  int durationMs,  int maxWidth,  int opacityPercent,  int maxVisible,  int animationDurationMs,  bool liquidGlass,  bool showProgressBar,  bool showIcon,  bool showCloseButton)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ToastSettingState() when $default != null:
return $default(_that.position,_that.edgePadding,_that.durationMs,_that.maxWidth,_that.opacityPercent,_that.maxVisible,_that.animationDurationMs,_that.liquidGlass,_that.showProgressBar,_that.showIcon,_that.showCloseButton);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( ToastPosition position,  int edgePadding,  int durationMs,  int maxWidth,  int opacityPercent,  int maxVisible,  int animationDurationMs,  bool liquidGlass,  bool showProgressBar,  bool showIcon,  bool showCloseButton)  $default,) {final _that = this;
switch (_that) {
case _ToastSettingState():
return $default(_that.position,_that.edgePadding,_that.durationMs,_that.maxWidth,_that.opacityPercent,_that.maxVisible,_that.animationDurationMs,_that.liquidGlass,_that.showProgressBar,_that.showIcon,_that.showCloseButton);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( ToastPosition position,  int edgePadding,  int durationMs,  int maxWidth,  int opacityPercent,  int maxVisible,  int animationDurationMs,  bool liquidGlass,  bool showProgressBar,  bool showIcon,  bool showCloseButton)?  $default,) {final _that = this;
switch (_that) {
case _ToastSettingState() when $default != null:
return $default(_that.position,_that.edgePadding,_that.durationMs,_that.maxWidth,_that.opacityPercent,_that.maxVisible,_that.animationDurationMs,_that.liquidGlass,_that.showProgressBar,_that.showIcon,_that.showCloseButton);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _ToastSettingState with DiagnosticableTreeMixin implements ToastSettingState {
  const _ToastSettingState({this.position = ToastPosition.topRight, this.edgePadding = 12, this.durationMs = 3000, this.maxWidth = 400, this.opacityPercent = 100, this.maxVisible = 3, this.animationDurationMs = 220, this.liquidGlass = false, this.showProgressBar = true, this.showIcon = true, this.showCloseButton = true});
  factory _ToastSettingState.fromJson(Map<String, dynamic> json) => _$ToastSettingStateFromJson(json);

@override@JsonKey() final  ToastPosition position;
@override@JsonKey() final  int edgePadding;
@override@JsonKey() final  int durationMs;
@override@JsonKey() final  int maxWidth;
@override@JsonKey() final  int opacityPercent;
@override@JsonKey() final  int maxVisible;
@override@JsonKey() final  int animationDurationMs;
@override@JsonKey() final  bool liquidGlass;
@override@JsonKey() final  bool showProgressBar;
@override@JsonKey() final  bool showIcon;
@override@JsonKey() final  bool showCloseButton;

/// Create a copy of ToastSettingState
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ToastSettingStateCopyWith<_ToastSettingState> get copyWith => __$ToastSettingStateCopyWithImpl<_ToastSettingState>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$ToastSettingStateToJson(this, );
}
@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    properties
    ..add(DiagnosticsProperty('type', 'ToastSettingState'))
    ..add(DiagnosticsProperty('position', position))..add(DiagnosticsProperty('edgePadding', edgePadding))..add(DiagnosticsProperty('durationMs', durationMs))..add(DiagnosticsProperty('maxWidth', maxWidth))..add(DiagnosticsProperty('opacityPercent', opacityPercent))..add(DiagnosticsProperty('maxVisible', maxVisible))..add(DiagnosticsProperty('animationDurationMs', animationDurationMs))..add(DiagnosticsProperty('liquidGlass', liquidGlass))..add(DiagnosticsProperty('showProgressBar', showProgressBar))..add(DiagnosticsProperty('showIcon', showIcon))..add(DiagnosticsProperty('showCloseButton', showCloseButton));
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _ToastSettingState&&(identical(other.position, position) || other.position == position)&&(identical(other.edgePadding, edgePadding) || other.edgePadding == edgePadding)&&(identical(other.durationMs, durationMs) || other.durationMs == durationMs)&&(identical(other.maxWidth, maxWidth) || other.maxWidth == maxWidth)&&(identical(other.opacityPercent, opacityPercent) || other.opacityPercent == opacityPercent)&&(identical(other.maxVisible, maxVisible) || other.maxVisible == maxVisible)&&(identical(other.animationDurationMs, animationDurationMs) || other.animationDurationMs == animationDurationMs)&&(identical(other.liquidGlass, liquidGlass) || other.liquidGlass == liquidGlass)&&(identical(other.showProgressBar, showProgressBar) || other.showProgressBar == showProgressBar)&&(identical(other.showIcon, showIcon) || other.showIcon == showIcon)&&(identical(other.showCloseButton, showCloseButton) || other.showCloseButton == showCloseButton));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,position,edgePadding,durationMs,maxWidth,opacityPercent,maxVisible,animationDurationMs,liquidGlass,showProgressBar,showIcon,showCloseButton);
}

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
    return 'ToastSettingState(position: $position, edgePadding: $edgePadding, durationMs: $durationMs, maxWidth: $maxWidth, opacityPercent: $opacityPercent, maxVisible: $maxVisible, animationDurationMs: $animationDurationMs, liquidGlass: $liquidGlass, showProgressBar: $showProgressBar, showIcon: $showIcon, showCloseButton: $showCloseButton)';
}


}

/// @nodoc
abstract mixin class _$ToastSettingStateCopyWith<$Res> implements $ToastSettingStateCopyWith<$Res> {
  factory _$ToastSettingStateCopyWith(_ToastSettingState value, $Res Function(_ToastSettingState) _then) = __$ToastSettingStateCopyWithImpl;
@override @useResult
$Res call({
 ToastPosition position, int edgePadding, int durationMs, int maxWidth, int opacityPercent, int maxVisible, int animationDurationMs, bool liquidGlass, bool showProgressBar, bool showIcon, bool showCloseButton
});




}
/// @nodoc
class __$ToastSettingStateCopyWithImpl<$Res>
    implements _$ToastSettingStateCopyWith<$Res> {
  __$ToastSettingStateCopyWithImpl(this._self, this._then);

  final _ToastSettingState _self;
  final $Res Function(_ToastSettingState) _then;

/// Create a copy of ToastSettingState
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? position = null,Object? edgePadding = null,Object? durationMs = null,Object? maxWidth = null,Object? opacityPercent = null,Object? maxVisible = null,Object? animationDurationMs = null,Object? liquidGlass = null,Object? showProgressBar = null,Object? showIcon = null,Object? showCloseButton = null,}) {
  return _then(_ToastSettingState(
position: null == position ? _self.position : position // ignore: cast_nullable_to_non_nullable
as ToastPosition,edgePadding: null == edgePadding ? _self.edgePadding : edgePadding // ignore: cast_nullable_to_non_nullable
as int,durationMs: null == durationMs ? _self.durationMs : durationMs // ignore: cast_nullable_to_non_nullable
as int,maxWidth: null == maxWidth ? _self.maxWidth : maxWidth // ignore: cast_nullable_to_non_nullable
as int,opacityPercent: null == opacityPercent ? _self.opacityPercent : opacityPercent // ignore: cast_nullable_to_non_nullable
as int,maxVisible: null == maxVisible ? _self.maxVisible : maxVisible // ignore: cast_nullable_to_non_nullable
as int,animationDurationMs: null == animationDurationMs ? _self.animationDurationMs : animationDurationMs // ignore: cast_nullable_to_non_nullable
as int,liquidGlass: null == liquidGlass ? _self.liquidGlass : liquidGlass // ignore: cast_nullable_to_non_nullable
as bool,showProgressBar: null == showProgressBar ? _self.showProgressBar : showProgressBar // ignore: cast_nullable_to_non_nullable
as bool,showIcon: null == showIcon ? _self.showIcon : showIcon // ignore: cast_nullable_to_non_nullable
as bool,showCloseButton: null == showCloseButton ? _self.showCloseButton : showCloseButton // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}


/// @nodoc
mixin _$SwitchToastSettingState implements DiagnosticableTreeMixin {

/// 切换书籍（含首次进入一本书）时显示提示。上游同款：默认关。
 bool get enableBook;/// 切换章节（含翻页末尾自动跨章）时显示提示。默认开。
 bool get enableChapter;/// 翻页时显示提示。
 bool get enablePage;/// 翻到最后一页 / 在最后一页继续向前翻页时显示提示（上游 `enableBoundaryToast`）。
 bool get enableBoundaryToast;/// 模板变量为 `{{book.*}}` / `{{page.*}}`，语义与上游
/// `renderReaderSwitchToastTemplate` 逐条对照（见
/// `lib/util/toast/switch_toast_template.dart`）。
 String get bookTitleTemplate; String get bookDescriptionTemplate; String get pageTitleTemplate;/// 上游默认是「分辨率 + 文件大小」，但 Rossi 的页表（`Doc`）没有这两项，
/// 换成页文件名 —— 刻意偏离，见 `docs/ROADMAP.md`。
 String get pageDescriptionTemplate;/// 边界提示文案（对齐上游 `enableBoundaryToast` 的语义，Rossi 侧不带模板变量）。
 String get lastPageMessage;
/// Create a copy of SwitchToastSettingState
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$SwitchToastSettingStateCopyWith<SwitchToastSettingState> get copyWith => _$SwitchToastSettingStateCopyWithImpl<SwitchToastSettingState>(this as SwitchToastSettingState, _$identity);

  /// Serializes this SwitchToastSettingState to a JSON map.
  Map<String, dynamic> toJson();

@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
  final _this = this as SwitchToastSettingState;
  properties
    ..add(DiagnosticsProperty('type', 'SwitchToastSettingState'))
    ..add(DiagnosticsProperty('enableBook', _this.enableBook))..add(DiagnosticsProperty('enableChapter', _this.enableChapter))..add(DiagnosticsProperty('enablePage', _this.enablePage))..add(DiagnosticsProperty('enableBoundaryToast', _this.enableBoundaryToast))..add(DiagnosticsProperty('bookTitleTemplate', _this.bookTitleTemplate))..add(DiagnosticsProperty('bookDescriptionTemplate', _this.bookDescriptionTemplate))..add(DiagnosticsProperty('pageTitleTemplate', _this.pageTitleTemplate))..add(DiagnosticsProperty('pageDescriptionTemplate', _this.pageDescriptionTemplate))..add(DiagnosticsProperty('lastPageMessage', _this.lastPageMessage));
}

@override
bool operator ==(Object other) {
  final _this = this as SwitchToastSettingState;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is SwitchToastSettingState&&(identical(other.enableBook, _this.enableBook) || other.enableBook == _this.enableBook)&&(identical(other.enableChapter, _this.enableChapter) || other.enableChapter == _this.enableChapter)&&(identical(other.enablePage, _this.enablePage) || other.enablePage == _this.enablePage)&&(identical(other.enableBoundaryToast, _this.enableBoundaryToast) || other.enableBoundaryToast == _this.enableBoundaryToast)&&(identical(other.bookTitleTemplate, _this.bookTitleTemplate) || other.bookTitleTemplate == _this.bookTitleTemplate)&&(identical(other.bookDescriptionTemplate, _this.bookDescriptionTemplate) || other.bookDescriptionTemplate == _this.bookDescriptionTemplate)&&(identical(other.pageTitleTemplate, _this.pageTitleTemplate) || other.pageTitleTemplate == _this.pageTitleTemplate)&&(identical(other.pageDescriptionTemplate, _this.pageDescriptionTemplate) || other.pageDescriptionTemplate == _this.pageDescriptionTemplate)&&(identical(other.lastPageMessage, _this.lastPageMessage) || other.lastPageMessage == _this.lastPageMessage));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as SwitchToastSettingState;
  return Object.hash(runtimeType,_this.enableBook,_this.enableChapter,_this.enablePage,_this.enableBoundaryToast,_this.bookTitleTemplate,_this.bookDescriptionTemplate,_this.pageTitleTemplate,_this.pageDescriptionTemplate,_this.lastPageMessage);
}

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
  final _this = this as SwitchToastSettingState;
  return 'SwitchToastSettingState(enableBook: ${_this.enableBook}, enableChapter: ${_this.enableChapter}, enablePage: ${_this.enablePage}, enableBoundaryToast: ${_this.enableBoundaryToast}, bookTitleTemplate: ${_this.bookTitleTemplate}, bookDescriptionTemplate: ${_this.bookDescriptionTemplate}, pageTitleTemplate: ${_this.pageTitleTemplate}, pageDescriptionTemplate: ${_this.pageDescriptionTemplate}, lastPageMessage: ${_this.lastPageMessage})';
}


}

/// @nodoc
abstract mixin class $SwitchToastSettingStateCopyWith<$Res>  {
  factory $SwitchToastSettingStateCopyWith(SwitchToastSettingState value, $Res Function(SwitchToastSettingState) _then) = _$SwitchToastSettingStateCopyWithImpl;
@useResult
$Res call({
 bool enableBook, bool enableChapter, bool enablePage, bool enableBoundaryToast, String bookTitleTemplate, String bookDescriptionTemplate, String pageTitleTemplate, String pageDescriptionTemplate, String lastPageMessage
});




}
/// @nodoc
class _$SwitchToastSettingStateCopyWithImpl<$Res>
    implements $SwitchToastSettingStateCopyWith<$Res> {
  _$SwitchToastSettingStateCopyWithImpl(this._self, this._then);

  final SwitchToastSettingState _self;
  final $Res Function(SwitchToastSettingState) _then;

/// Create a copy of SwitchToastSettingState
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? enableBook = null,Object? enableChapter = null,Object? enablePage = null,Object? enableBoundaryToast = null,Object? bookTitleTemplate = null,Object? bookDescriptionTemplate = null,Object? pageTitleTemplate = null,Object? pageDescriptionTemplate = null,Object? lastPageMessage = null,}) {
  return _then(SwitchToastSettingState(
enableBook: null == enableBook ? _self.enableBook : enableBook // ignore: cast_nullable_to_non_nullable
as bool,enableChapter: null == enableChapter ? _self.enableChapter : enableChapter // ignore: cast_nullable_to_non_nullable
as bool,enablePage: null == enablePage ? _self.enablePage : enablePage // ignore: cast_nullable_to_non_nullable
as bool,enableBoundaryToast: null == enableBoundaryToast ? _self.enableBoundaryToast : enableBoundaryToast // ignore: cast_nullable_to_non_nullable
as bool,bookTitleTemplate: null == bookTitleTemplate ? _self.bookTitleTemplate : bookTitleTemplate // ignore: cast_nullable_to_non_nullable
as String,bookDescriptionTemplate: null == bookDescriptionTemplate ? _self.bookDescriptionTemplate : bookDescriptionTemplate // ignore: cast_nullable_to_non_nullable
as String,pageTitleTemplate: null == pageTitleTemplate ? _self.pageTitleTemplate : pageTitleTemplate // ignore: cast_nullable_to_non_nullable
as String,pageDescriptionTemplate: null == pageDescriptionTemplate ? _self.pageDescriptionTemplate : pageDescriptionTemplate // ignore: cast_nullable_to_non_nullable
as String,lastPageMessage: null == lastPageMessage ? _self.lastPageMessage : lastPageMessage // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

}


/// Adds pattern-matching-related methods to [SwitchToastSettingState].
extension SwitchToastSettingStatePatterns on SwitchToastSettingState {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _SwitchToastSettingState value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _SwitchToastSettingState() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _SwitchToastSettingState value)  $default,){
final _that = this;
switch (_that) {
case _SwitchToastSettingState():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _SwitchToastSettingState value)?  $default,){
final _that = this;
switch (_that) {
case _SwitchToastSettingState() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( bool enableBook,  bool enableChapter,  bool enablePage,  bool enableBoundaryToast,  String bookTitleTemplate,  String bookDescriptionTemplate,  String pageTitleTemplate,  String pageDescriptionTemplate,  String lastPageMessage)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _SwitchToastSettingState() when $default != null:
return $default(_that.enableBook,_that.enableChapter,_that.enablePage,_that.enableBoundaryToast,_that.bookTitleTemplate,_that.bookDescriptionTemplate,_that.pageTitleTemplate,_that.pageDescriptionTemplate,_that.lastPageMessage);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( bool enableBook,  bool enableChapter,  bool enablePage,  bool enableBoundaryToast,  String bookTitleTemplate,  String bookDescriptionTemplate,  String pageTitleTemplate,  String pageDescriptionTemplate,  String lastPageMessage)  $default,) {final _that = this;
switch (_that) {
case _SwitchToastSettingState():
return $default(_that.enableBook,_that.enableChapter,_that.enablePage,_that.enableBoundaryToast,_that.bookTitleTemplate,_that.bookDescriptionTemplate,_that.pageTitleTemplate,_that.pageDescriptionTemplate,_that.lastPageMessage);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( bool enableBook,  bool enableChapter,  bool enablePage,  bool enableBoundaryToast,  String bookTitleTemplate,  String bookDescriptionTemplate,  String pageTitleTemplate,  String pageDescriptionTemplate,  String lastPageMessage)?  $default,) {final _that = this;
switch (_that) {
case _SwitchToastSettingState() when $default != null:
return $default(_that.enableBook,_that.enableChapter,_that.enablePage,_that.enableBoundaryToast,_that.bookTitleTemplate,_that.bookDescriptionTemplate,_that.pageTitleTemplate,_that.pageDescriptionTemplate,_that.lastPageMessage);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _SwitchToastSettingState with DiagnosticableTreeMixin implements SwitchToastSettingState {
  const _SwitchToastSettingState({this.enableBook = false, this.enableChapter = true, this.enablePage = false, this.enableBoundaryToast = false, this.bookTitleTemplate = '已切换到 {{book.displayName}}（第 {{book.currentPageDisplay}} / {{book.totalPages}} 页）', this.bookDescriptionTemplate = '路径：{{book.path}}', this.pageTitleTemplate = '第 {{page.indexDisplay}} / {{book.totalPages}} 页', this.pageDescriptionTemplate = '{{page.name}}', this.lastPageMessage = '已经是最后一页'});
  factory _SwitchToastSettingState.fromJson(Map<String, dynamic> json) => _$SwitchToastSettingStateFromJson(json);

/// 切换书籍（含首次进入一本书）时显示提示。上游同款：默认关。
@override@JsonKey() final  bool enableBook;
/// 切换章节（含翻页末尾自动跨章）时显示提示。默认开。
@override@JsonKey() final  bool enableChapter;
/// 翻页时显示提示。
@override@JsonKey() final  bool enablePage;
/// 翻到最后一页 / 在最后一页继续向前翻页时显示提示（上游 `enableBoundaryToast`）。
@override@JsonKey() final  bool enableBoundaryToast;
/// 模板变量为 `{{book.*}}` / `{{page.*}}`，语义与上游
/// `renderReaderSwitchToastTemplate` 逐条对照（见
/// `lib/util/toast/switch_toast_template.dart`）。
@override@JsonKey() final  String bookTitleTemplate;
@override@JsonKey() final  String bookDescriptionTemplate;
@override@JsonKey() final  String pageTitleTemplate;
/// 上游默认是「分辨率 + 文件大小」，但 Rossi 的页表（`Doc`）没有这两项，
/// 换成页文件名 —— 刻意偏离，见 `docs/ROADMAP.md`。
@override@JsonKey() final  String pageDescriptionTemplate;
/// 边界提示文案（对齐上游 `enableBoundaryToast` 的语义，Rossi 侧不带模板变量）。
@override@JsonKey() final  String lastPageMessage;

/// Create a copy of SwitchToastSettingState
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$SwitchToastSettingStateCopyWith<_SwitchToastSettingState> get copyWith => __$SwitchToastSettingStateCopyWithImpl<_SwitchToastSettingState>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$SwitchToastSettingStateToJson(this, );
}
@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    properties
    ..add(DiagnosticsProperty('type', 'SwitchToastSettingState'))
    ..add(DiagnosticsProperty('enableBook', enableBook))..add(DiagnosticsProperty('enableChapter', enableChapter))..add(DiagnosticsProperty('enablePage', enablePage))..add(DiagnosticsProperty('enableBoundaryToast', enableBoundaryToast))..add(DiagnosticsProperty('bookTitleTemplate', bookTitleTemplate))..add(DiagnosticsProperty('bookDescriptionTemplate', bookDescriptionTemplate))..add(DiagnosticsProperty('pageTitleTemplate', pageTitleTemplate))..add(DiagnosticsProperty('pageDescriptionTemplate', pageDescriptionTemplate))..add(DiagnosticsProperty('lastPageMessage', lastPageMessage));
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _SwitchToastSettingState&&(identical(other.enableBook, enableBook) || other.enableBook == enableBook)&&(identical(other.enableChapter, enableChapter) || other.enableChapter == enableChapter)&&(identical(other.enablePage, enablePage) || other.enablePage == enablePage)&&(identical(other.enableBoundaryToast, enableBoundaryToast) || other.enableBoundaryToast == enableBoundaryToast)&&(identical(other.bookTitleTemplate, bookTitleTemplate) || other.bookTitleTemplate == bookTitleTemplate)&&(identical(other.bookDescriptionTemplate, bookDescriptionTemplate) || other.bookDescriptionTemplate == bookDescriptionTemplate)&&(identical(other.pageTitleTemplate, pageTitleTemplate) || other.pageTitleTemplate == pageTitleTemplate)&&(identical(other.pageDescriptionTemplate, pageDescriptionTemplate) || other.pageDescriptionTemplate == pageDescriptionTemplate)&&(identical(other.lastPageMessage, lastPageMessage) || other.lastPageMessage == lastPageMessage));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,enableBook,enableChapter,enablePage,enableBoundaryToast,bookTitleTemplate,bookDescriptionTemplate,pageTitleTemplate,pageDescriptionTemplate,lastPageMessage);
}

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
    return 'SwitchToastSettingState(enableBook: $enableBook, enableChapter: $enableChapter, enablePage: $enablePage, enableBoundaryToast: $enableBoundaryToast, bookTitleTemplate: $bookTitleTemplate, bookDescriptionTemplate: $bookDescriptionTemplate, pageTitleTemplate: $pageTitleTemplate, pageDescriptionTemplate: $pageDescriptionTemplate, lastPageMessage: $lastPageMessage)';
}


}

/// @nodoc
abstract mixin class _$SwitchToastSettingStateCopyWith<$Res> implements $SwitchToastSettingStateCopyWith<$Res> {
  factory _$SwitchToastSettingStateCopyWith(_SwitchToastSettingState value, $Res Function(_SwitchToastSettingState) _then) = __$SwitchToastSettingStateCopyWithImpl;
@override @useResult
$Res call({
 bool enableBook, bool enableChapter, bool enablePage, bool enableBoundaryToast, String bookTitleTemplate, String bookDescriptionTemplate, String pageTitleTemplate, String pageDescriptionTemplate, String lastPageMessage
});




}
/// @nodoc
class __$SwitchToastSettingStateCopyWithImpl<$Res>
    implements _$SwitchToastSettingStateCopyWith<$Res> {
  __$SwitchToastSettingStateCopyWithImpl(this._self, this._then);

  final _SwitchToastSettingState _self;
  final $Res Function(_SwitchToastSettingState) _then;

/// Create a copy of SwitchToastSettingState
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? enableBook = null,Object? enableChapter = null,Object? enablePage = null,Object? enableBoundaryToast = null,Object? bookTitleTemplate = null,Object? bookDescriptionTemplate = null,Object? pageTitleTemplate = null,Object? pageDescriptionTemplate = null,Object? lastPageMessage = null,}) {
  return _then(_SwitchToastSettingState(
enableBook: null == enableBook ? _self.enableBook : enableBook // ignore: cast_nullable_to_non_nullable
as bool,enableChapter: null == enableChapter ? _self.enableChapter : enableChapter // ignore: cast_nullable_to_non_nullable
as bool,enablePage: null == enablePage ? _self.enablePage : enablePage // ignore: cast_nullable_to_non_nullable
as bool,enableBoundaryToast: null == enableBoundaryToast ? _self.enableBoundaryToast : enableBoundaryToast // ignore: cast_nullable_to_non_nullable
as bool,bookTitleTemplate: null == bookTitleTemplate ? _self.bookTitleTemplate : bookTitleTemplate // ignore: cast_nullable_to_non_nullable
as String,bookDescriptionTemplate: null == bookDescriptionTemplate ? _self.bookDescriptionTemplate : bookDescriptionTemplate // ignore: cast_nullable_to_non_nullable
as String,pageTitleTemplate: null == pageTitleTemplate ? _self.pageTitleTemplate : pageTitleTemplate // ignore: cast_nullable_to_non_nullable
as String,pageDescriptionTemplate: null == pageDescriptionTemplate ? _self.pageDescriptionTemplate : pageDescriptionTemplate // ignore: cast_nullable_to_non_nullable
as String,lastPageMessage: null == lastPageMessage ? _self.lastPageMessage : lastPageMessage // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}


/// @nodoc
mixin _$NotifySettingState implements DiagnosticableTreeMixin {

/// 「自动提示」总开关。关掉它只静音**后台自己冒出来**的那一类
/// （同步结果、下载完成、追更、插件脚本报信……）。
///
/// **不静音操作反馈**：点了收藏却一声不响，用户读到的是「按钮坏了」，
/// 不是「安静」。这条口径的来由写在 ADR-0020。
 bool get enabled;/// 逐事项**覆盖**。缺席 = 用该事项自己的默认（`NotifyTopic.defaultEnabled`）。
///
/// 默认值不住在这里：否则「恢复默认」和「回落判断」会分成两个真源，互相打脸。
 Map<String, bool> get topics;
/// Create a copy of NotifySettingState
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$NotifySettingStateCopyWith<NotifySettingState> get copyWith => _$NotifySettingStateCopyWithImpl<NotifySettingState>(this as NotifySettingState, _$identity);

  /// Serializes this NotifySettingState to a JSON map.
  Map<String, dynamic> toJson();

@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
  final _this = this as NotifySettingState;
  properties
    ..add(DiagnosticsProperty('type', 'NotifySettingState'))
    ..add(DiagnosticsProperty('enabled', _this.enabled))..add(DiagnosticsProperty('topics', _this.topics));
}

@override
bool operator ==(Object other) {
  final _this = this as NotifySettingState;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is NotifySettingState&&(identical(other.enabled, _this.enabled) || other.enabled == _this.enabled)&&const DeepCollectionEquality().equals(other.topics, _this.topics));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as NotifySettingState;
  return Object.hash(runtimeType,_this.enabled,const DeepCollectionEquality().hash(_this.topics));
}

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
  final _this = this as NotifySettingState;
  return 'NotifySettingState(enabled: ${_this.enabled}, topics: ${_this.topics})';
}


}

/// @nodoc
abstract mixin class $NotifySettingStateCopyWith<$Res>  {
  factory $NotifySettingStateCopyWith(NotifySettingState value, $Res Function(NotifySettingState) _then) = _$NotifySettingStateCopyWithImpl;
@useResult
$Res call({
 bool enabled, Map<String, bool> topics
});




}
/// @nodoc
class _$NotifySettingStateCopyWithImpl<$Res>
    implements $NotifySettingStateCopyWith<$Res> {
  _$NotifySettingStateCopyWithImpl(this._self, this._then);

  final NotifySettingState _self;
  final $Res Function(NotifySettingState) _then;

/// Create a copy of NotifySettingState
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? enabled = null,Object? topics = null,}) {
  return _then(NotifySettingState(
enabled: null == enabled ? _self.enabled : enabled // ignore: cast_nullable_to_non_nullable
as bool,topics: null == topics ? _self.topics : topics // ignore: cast_nullable_to_non_nullable
as Map<String, bool>,
  ));
}

}


/// Adds pattern-matching-related methods to [NotifySettingState].
extension NotifySettingStatePatterns on NotifySettingState {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _NotifySettingState value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _NotifySettingState() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _NotifySettingState value)  $default,){
final _that = this;
switch (_that) {
case _NotifySettingState():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _NotifySettingState value)?  $default,){
final _that = this;
switch (_that) {
case _NotifySettingState() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( bool enabled,  Map<String, bool> topics)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _NotifySettingState() when $default != null:
return $default(_that.enabled,_that.topics);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( bool enabled,  Map<String, bool> topics)  $default,) {final _that = this;
switch (_that) {
case _NotifySettingState():
return $default(_that.enabled,_that.topics);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( bool enabled,  Map<String, bool> topics)?  $default,) {final _that = this;
switch (_that) {
case _NotifySettingState() when $default != null:
return $default(_that.enabled,_that.topics);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _NotifySettingState with DiagnosticableTreeMixin implements NotifySettingState {
  const _NotifySettingState({this.enabled = true,  Map<String, bool> topics = const <String, bool>{}}): _topics = topics;
  factory _NotifySettingState.fromJson(Map<String, dynamic> json) => _$NotifySettingStateFromJson(json);

/// 「自动提示」总开关。关掉它只静音**后台自己冒出来**的那一类
/// （同步结果、下载完成、追更、插件脚本报信……）。
///
/// **不静音操作反馈**：点了收藏却一声不响，用户读到的是「按钮坏了」，
/// 不是「安静」。这条口径的来由写在 ADR-0020。
@override@JsonKey() final  bool enabled;
/// 逐事项**覆盖**。缺席 = 用该事项自己的默认（`NotifyTopic.defaultEnabled`）。
///
/// 默认值不住在这里：否则「恢复默认」和「回落判断」会分成两个真源，互相打脸。
 final  Map<String, bool> _topics;
/// 逐事项**覆盖**。缺席 = 用该事项自己的默认（`NotifyTopic.defaultEnabled`）。
///
/// 默认值不住在这里：否则「恢复默认」和「回落判断」会分成两个真源，互相打脸。
@override@JsonKey() Map<String, bool> get topics {
  if (_topics is EqualUnmodifiableMapView) return _topics;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_topics);
}


/// Create a copy of NotifySettingState
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$NotifySettingStateCopyWith<_NotifySettingState> get copyWith => __$NotifySettingStateCopyWithImpl<_NotifySettingState>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$NotifySettingStateToJson(this, );
}
@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    properties
    ..add(DiagnosticsProperty('type', 'NotifySettingState'))
    ..add(DiagnosticsProperty('enabled', enabled))..add(DiagnosticsProperty('topics', topics));
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _NotifySettingState&&(identical(other.enabled, enabled) || other.enabled == enabled)&&const DeepCollectionEquality().equals(other.topics, _topics));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,enabled,const DeepCollectionEquality().hash(_topics));
}

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
    return 'NotifySettingState(enabled: $enabled, topics: $topics)';
}


}

/// @nodoc
abstract mixin class _$NotifySettingStateCopyWith<$Res> implements $NotifySettingStateCopyWith<$Res> {
  factory _$NotifySettingStateCopyWith(_NotifySettingState value, $Res Function(_NotifySettingState) _then) = __$NotifySettingStateCopyWithImpl;
@override @useResult
$Res call({
 bool enabled, Map<String, bool> topics
});




}
/// @nodoc
class __$NotifySettingStateCopyWithImpl<$Res>
    implements _$NotifySettingStateCopyWith<$Res> {
  __$NotifySettingStateCopyWithImpl(this._self, this._then);

  final _NotifySettingState _self;
  final $Res Function(_NotifySettingState) _then;

/// Create a copy of NotifySettingState
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? enabled = null,Object? topics = null,}) {
  return _then(_NotifySettingState(
enabled: null == enabled ? _self.enabled : enabled // ignore: cast_nullable_to_non_nullable
as bool,topics: null == topics ? _self._topics : topics // ignore: cast_nullable_to_non_nullable
as Map<String, bool>,
  ));
}


}


/// @nodoc
mixin _$FavoriteArtistSettingState implements DiagnosticableTreeMixin {

 bool get highlightEnabled; List<String> get artists; FavoriteArtistCircleMode get circleMode;
/// Create a copy of FavoriteArtistSettingState
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FavoriteArtistSettingStateCopyWith<FavoriteArtistSettingState> get copyWith => _$FavoriteArtistSettingStateCopyWithImpl<FavoriteArtistSettingState>(this as FavoriteArtistSettingState, _$identity);

  /// Serializes this FavoriteArtistSettingState to a JSON map.
  Map<String, dynamic> toJson();

@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
  final _this = this as FavoriteArtistSettingState;
  properties
    ..add(DiagnosticsProperty('type', 'FavoriteArtistSettingState'))
    ..add(DiagnosticsProperty('highlightEnabled', _this.highlightEnabled))..add(DiagnosticsProperty('artists', _this.artists))..add(DiagnosticsProperty('circleMode', _this.circleMode));
}

@override
bool operator ==(Object other) {
  final _this = this as FavoriteArtistSettingState;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is FavoriteArtistSettingState&&(identical(other.highlightEnabled, _this.highlightEnabled) || other.highlightEnabled == _this.highlightEnabled)&&const DeepCollectionEquality().equals(other.artists, _this.artists)&&(identical(other.circleMode, _this.circleMode) || other.circleMode == _this.circleMode));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as FavoriteArtistSettingState;
  return Object.hash(runtimeType,_this.highlightEnabled,const DeepCollectionEquality().hash(_this.artists),_this.circleMode);
}

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
  final _this = this as FavoriteArtistSettingState;
  return 'FavoriteArtistSettingState(highlightEnabled: ${_this.highlightEnabled}, artists: ${_this.artists}, circleMode: ${_this.circleMode})';
}


}

/// @nodoc
abstract mixin class $FavoriteArtistSettingStateCopyWith<$Res>  {
  factory $FavoriteArtistSettingStateCopyWith(FavoriteArtistSettingState value, $Res Function(FavoriteArtistSettingState) _then) = _$FavoriteArtistSettingStateCopyWithImpl;
@useResult
$Res call({
 bool highlightEnabled, List<String> artists, FavoriteArtistCircleMode circleMode
});




}
/// @nodoc
class _$FavoriteArtistSettingStateCopyWithImpl<$Res>
    implements $FavoriteArtistSettingStateCopyWith<$Res> {
  _$FavoriteArtistSettingStateCopyWithImpl(this._self, this._then);

  final FavoriteArtistSettingState _self;
  final $Res Function(FavoriteArtistSettingState) _then;

/// Create a copy of FavoriteArtistSettingState
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? highlightEnabled = null,Object? artists = null,Object? circleMode = null,}) {
  return _then(FavoriteArtistSettingState(
highlightEnabled: null == highlightEnabled ? _self.highlightEnabled : highlightEnabled // ignore: cast_nullable_to_non_nullable
as bool,artists: null == artists ? _self.artists : artists // ignore: cast_nullable_to_non_nullable
as List<String>,circleMode: null == circleMode ? _self.circleMode : circleMode // ignore: cast_nullable_to_non_nullable
as FavoriteArtistCircleMode,
  ));
}

}


/// Adds pattern-matching-related methods to [FavoriteArtistSettingState].
extension FavoriteArtistSettingStatePatterns on FavoriteArtistSettingState {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _FavoriteArtistSettingState value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _FavoriteArtistSettingState() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _FavoriteArtistSettingState value)  $default,){
final _that = this;
switch (_that) {
case _FavoriteArtistSettingState():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _FavoriteArtistSettingState value)?  $default,){
final _that = this;
switch (_that) {
case _FavoriteArtistSettingState() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( bool highlightEnabled,  List<String> artists,  FavoriteArtistCircleMode circleMode)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _FavoriteArtistSettingState() when $default != null:
return $default(_that.highlightEnabled,_that.artists,_that.circleMode);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( bool highlightEnabled,  List<String> artists,  FavoriteArtistCircleMode circleMode)  $default,) {final _that = this;
switch (_that) {
case _FavoriteArtistSettingState():
return $default(_that.highlightEnabled,_that.artists,_that.circleMode);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( bool highlightEnabled,  List<String> artists,  FavoriteArtistCircleMode circleMode)?  $default,) {final _that = this;
switch (_that) {
case _FavoriteArtistSettingState() when $default != null:
return $default(_that.highlightEnabled,_that.artists,_that.circleMode);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _FavoriteArtistSettingState with DiagnosticableTreeMixin implements FavoriteArtistSettingState {
  const _FavoriteArtistSettingState({this.highlightEnabled = true,  List<String> artists = const [], this.circleMode = FavoriteArtistCircleMode.fallbackOnly}): _artists = artists;
  factory _FavoriteArtistSettingState.fromJson(Map<String, dynamic> json) => _$FavoriteArtistSettingStateFromJson(json);

@override@JsonKey() final  bool highlightEnabled;
 final  List<String> _artists;
@override@JsonKey() List<String> get artists {
  if (_artists is EqualUnmodifiableListView) return _artists;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_artists);
}

@override@JsonKey() final  FavoriteArtistCircleMode circleMode;

/// Create a copy of FavoriteArtistSettingState
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$FavoriteArtistSettingStateCopyWith<_FavoriteArtistSettingState> get copyWith => __$FavoriteArtistSettingStateCopyWithImpl<_FavoriteArtistSettingState>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$FavoriteArtistSettingStateToJson(this, );
}
@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    properties
    ..add(DiagnosticsProperty('type', 'FavoriteArtistSettingState'))
    ..add(DiagnosticsProperty('highlightEnabled', highlightEnabled))..add(DiagnosticsProperty('artists', artists))..add(DiagnosticsProperty('circleMode', circleMode));
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _FavoriteArtistSettingState&&(identical(other.highlightEnabled, highlightEnabled) || other.highlightEnabled == highlightEnabled)&&const DeepCollectionEquality().equals(other.artists, _artists)&&(identical(other.circleMode, circleMode) || other.circleMode == circleMode));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,highlightEnabled,const DeepCollectionEquality().hash(_artists),circleMode);
}

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
    return 'FavoriteArtistSettingState(highlightEnabled: $highlightEnabled, artists: $artists, circleMode: $circleMode)';
}


}

/// @nodoc
abstract mixin class _$FavoriteArtistSettingStateCopyWith<$Res> implements $FavoriteArtistSettingStateCopyWith<$Res> {
  factory _$FavoriteArtistSettingStateCopyWith(_FavoriteArtistSettingState value, $Res Function(_FavoriteArtistSettingState) _then) = __$FavoriteArtistSettingStateCopyWithImpl;
@override @useResult
$Res call({
 bool highlightEnabled, List<String> artists, FavoriteArtistCircleMode circleMode
});




}
/// @nodoc
class __$FavoriteArtistSettingStateCopyWithImpl<$Res>
    implements _$FavoriteArtistSettingStateCopyWith<$Res> {
  __$FavoriteArtistSettingStateCopyWithImpl(this._self, this._then);

  final _FavoriteArtistSettingState _self;
  final $Res Function(_FavoriteArtistSettingState) _then;

/// Create a copy of FavoriteArtistSettingState
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? highlightEnabled = null,Object? artists = null,Object? circleMode = null,}) {
  return _then(_FavoriteArtistSettingState(
highlightEnabled: null == highlightEnabled ? _self.highlightEnabled : highlightEnabled // ignore: cast_nullable_to_non_nullable
as bool,artists: null == artists ? _self._artists : artists // ignore: cast_nullable_to_non_nullable
as List<String>,circleMode: null == circleMode ? _self.circleMode : circleMode // ignore: cast_nullable_to_non_nullable
as FavoriteArtistCircleMode,
  ));
}


}


/// @nodoc
mixin _$FavoriteTag implements DiagnosticableTreeMixin {

 String get name; List<String> get aliases;
/// Create a copy of FavoriteTag
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FavoriteTagCopyWith<FavoriteTag> get copyWith => _$FavoriteTagCopyWithImpl<FavoriteTag>(this as FavoriteTag, _$identity);

  /// Serializes this FavoriteTag to a JSON map.
  Map<String, dynamic> toJson();

@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
  final _this = this as FavoriteTag;
  properties
    ..add(DiagnosticsProperty('type', 'FavoriteTag'))
    ..add(DiagnosticsProperty('name', _this.name))..add(DiagnosticsProperty('aliases', _this.aliases));
}

@override
bool operator ==(Object other) {
  final _this = this as FavoriteTag;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is FavoriteTag&&(identical(other.name, _this.name) || other.name == _this.name)&&const DeepCollectionEquality().equals(other.aliases, _this.aliases));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as FavoriteTag;
  return Object.hash(runtimeType,_this.name,const DeepCollectionEquality().hash(_this.aliases));
}

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
  final _this = this as FavoriteTag;
  return 'FavoriteTag(name: ${_this.name}, aliases: ${_this.aliases})';
}


}

/// @nodoc
abstract mixin class $FavoriteTagCopyWith<$Res>  {
  factory $FavoriteTagCopyWith(FavoriteTag value, $Res Function(FavoriteTag) _then) = _$FavoriteTagCopyWithImpl;
@useResult
$Res call({
 String name, List<String> aliases
});




}
/// @nodoc
class _$FavoriteTagCopyWithImpl<$Res>
    implements $FavoriteTagCopyWith<$Res> {
  _$FavoriteTagCopyWithImpl(this._self, this._then);

  final FavoriteTag _self;
  final $Res Function(FavoriteTag) _then;

/// Create a copy of FavoriteTag
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? name = null,Object? aliases = null,}) {
  return _then(FavoriteTag(
name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,aliases: null == aliases ? _self.aliases : aliases // ignore: cast_nullable_to_non_nullable
as List<String>,
  ));
}

}


/// Adds pattern-matching-related methods to [FavoriteTag].
extension FavoriteTagPatterns on FavoriteTag {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _FavoriteTag value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _FavoriteTag() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _FavoriteTag value)  $default,){
final _that = this;
switch (_that) {
case _FavoriteTag():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _FavoriteTag value)?  $default,){
final _that = this;
switch (_that) {
case _FavoriteTag() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String name,  List<String> aliases)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _FavoriteTag() when $default != null:
return $default(_that.name,_that.aliases);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String name,  List<String> aliases)  $default,) {final _that = this;
switch (_that) {
case _FavoriteTag():
return $default(_that.name,_that.aliases);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String name,  List<String> aliases)?  $default,) {final _that = this;
switch (_that) {
case _FavoriteTag() when $default != null:
return $default(_that.name,_that.aliases);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _FavoriteTag with DiagnosticableTreeMixin implements FavoriteTag {
  const _FavoriteTag({this.name = '',  List<String> aliases = const []}): _aliases = aliases;
  factory _FavoriteTag.fromJson(Map<String, dynamic> json) => _$FavoriteTagFromJson(json);

@override@JsonKey() final  String name;
 final  List<String> _aliases;
@override@JsonKey() List<String> get aliases {
  if (_aliases is EqualUnmodifiableListView) return _aliases;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_aliases);
}


/// Create a copy of FavoriteTag
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$FavoriteTagCopyWith<_FavoriteTag> get copyWith => __$FavoriteTagCopyWithImpl<_FavoriteTag>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$FavoriteTagToJson(this, );
}
@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    properties
    ..add(DiagnosticsProperty('type', 'FavoriteTag'))
    ..add(DiagnosticsProperty('name', name))..add(DiagnosticsProperty('aliases', aliases));
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _FavoriteTag&&(identical(other.name, name) || other.name == name)&&const DeepCollectionEquality().equals(other.aliases, _aliases));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,name,const DeepCollectionEquality().hash(_aliases));
}

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
    return 'FavoriteTag(name: $name, aliases: $aliases)';
}


}

/// @nodoc
abstract mixin class _$FavoriteTagCopyWith<$Res> implements $FavoriteTagCopyWith<$Res> {
  factory _$FavoriteTagCopyWith(_FavoriteTag value, $Res Function(_FavoriteTag) _then) = __$FavoriteTagCopyWithImpl;
@override @useResult
$Res call({
 String name, List<String> aliases
});




}
/// @nodoc
class __$FavoriteTagCopyWithImpl<$Res>
    implements _$FavoriteTagCopyWith<$Res> {
  __$FavoriteTagCopyWithImpl(this._self, this._then);

  final _FavoriteTag _self;
  final $Res Function(_FavoriteTag) _then;

/// Create a copy of FavoriteTag
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? name = null,Object? aliases = null,}) {
  return _then(_FavoriteTag(
name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,aliases: null == aliases ? _self._aliases : aliases // ignore: cast_nullable_to_non_nullable
as List<String>,
  ));
}


}


/// @nodoc
mixin _$FavoriteTagSettingState implements DiagnosticableTreeMixin {

 bool get highlightEnabled; List<FavoriteTag> get tags;
/// Create a copy of FavoriteTagSettingState
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FavoriteTagSettingStateCopyWith<FavoriteTagSettingState> get copyWith => _$FavoriteTagSettingStateCopyWithImpl<FavoriteTagSettingState>(this as FavoriteTagSettingState, _$identity);

  /// Serializes this FavoriteTagSettingState to a JSON map.
  Map<String, dynamic> toJson();

@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
  final _this = this as FavoriteTagSettingState;
  properties
    ..add(DiagnosticsProperty('type', 'FavoriteTagSettingState'))
    ..add(DiagnosticsProperty('highlightEnabled', _this.highlightEnabled))..add(DiagnosticsProperty('tags', _this.tags));
}

@override
bool operator ==(Object other) {
  final _this = this as FavoriteTagSettingState;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is FavoriteTagSettingState&&(identical(other.highlightEnabled, _this.highlightEnabled) || other.highlightEnabled == _this.highlightEnabled)&&const DeepCollectionEquality().equals(other.tags, _this.tags));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as FavoriteTagSettingState;
  return Object.hash(runtimeType,_this.highlightEnabled,const DeepCollectionEquality().hash(_this.tags));
}

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
  final _this = this as FavoriteTagSettingState;
  return 'FavoriteTagSettingState(highlightEnabled: ${_this.highlightEnabled}, tags: ${_this.tags})';
}


}

/// @nodoc
abstract mixin class $FavoriteTagSettingStateCopyWith<$Res>  {
  factory $FavoriteTagSettingStateCopyWith(FavoriteTagSettingState value, $Res Function(FavoriteTagSettingState) _then) = _$FavoriteTagSettingStateCopyWithImpl;
@useResult
$Res call({
 bool highlightEnabled, List<FavoriteTag> tags
});




}
/// @nodoc
class _$FavoriteTagSettingStateCopyWithImpl<$Res>
    implements $FavoriteTagSettingStateCopyWith<$Res> {
  _$FavoriteTagSettingStateCopyWithImpl(this._self, this._then);

  final FavoriteTagSettingState _self;
  final $Res Function(FavoriteTagSettingState) _then;

/// Create a copy of FavoriteTagSettingState
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? highlightEnabled = null,Object? tags = null,}) {
  return _then(FavoriteTagSettingState(
highlightEnabled: null == highlightEnabled ? _self.highlightEnabled : highlightEnabled // ignore: cast_nullable_to_non_nullable
as bool,tags: null == tags ? _self.tags : tags // ignore: cast_nullable_to_non_nullable
as List<FavoriteTag>,
  ));
}

}


/// Adds pattern-matching-related methods to [FavoriteTagSettingState].
extension FavoriteTagSettingStatePatterns on FavoriteTagSettingState {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _FavoriteTagSettingState value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _FavoriteTagSettingState() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _FavoriteTagSettingState value)  $default,){
final _that = this;
switch (_that) {
case _FavoriteTagSettingState():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _FavoriteTagSettingState value)?  $default,){
final _that = this;
switch (_that) {
case _FavoriteTagSettingState() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( bool highlightEnabled,  List<FavoriteTag> tags)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _FavoriteTagSettingState() when $default != null:
return $default(_that.highlightEnabled,_that.tags);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( bool highlightEnabled,  List<FavoriteTag> tags)  $default,) {final _that = this;
switch (_that) {
case _FavoriteTagSettingState():
return $default(_that.highlightEnabled,_that.tags);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( bool highlightEnabled,  List<FavoriteTag> tags)?  $default,) {final _that = this;
switch (_that) {
case _FavoriteTagSettingState() when $default != null:
return $default(_that.highlightEnabled,_that.tags);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _FavoriteTagSettingState with DiagnosticableTreeMixin implements FavoriteTagSettingState {
  const _FavoriteTagSettingState({this.highlightEnabled = true,  List<FavoriteTag> tags = const []}): _tags = tags;
  factory _FavoriteTagSettingState.fromJson(Map<String, dynamic> json) => _$FavoriteTagSettingStateFromJson(json);

@override@JsonKey() final  bool highlightEnabled;
 final  List<FavoriteTag> _tags;
@override@JsonKey() List<FavoriteTag> get tags {
  if (_tags is EqualUnmodifiableListView) return _tags;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_tags);
}


/// Create a copy of FavoriteTagSettingState
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$FavoriteTagSettingStateCopyWith<_FavoriteTagSettingState> get copyWith => __$FavoriteTagSettingStateCopyWithImpl<_FavoriteTagSettingState>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$FavoriteTagSettingStateToJson(this, );
}
@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    properties
    ..add(DiagnosticsProperty('type', 'FavoriteTagSettingState'))
    ..add(DiagnosticsProperty('highlightEnabled', highlightEnabled))..add(DiagnosticsProperty('tags', tags));
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _FavoriteTagSettingState&&(identical(other.highlightEnabled, highlightEnabled) || other.highlightEnabled == highlightEnabled)&&const DeepCollectionEquality().equals(other.tags, _tags));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,highlightEnabled,const DeepCollectionEquality().hash(_tags));
}

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
    return 'FavoriteTagSettingState(highlightEnabled: $highlightEnabled, tags: $tags)';
}


}

/// @nodoc
abstract mixin class _$FavoriteTagSettingStateCopyWith<$Res> implements $FavoriteTagSettingStateCopyWith<$Res> {
  factory _$FavoriteTagSettingStateCopyWith(_FavoriteTagSettingState value, $Res Function(_FavoriteTagSettingState) _then) = __$FavoriteTagSettingStateCopyWithImpl;
@override @useResult
$Res call({
 bool highlightEnabled, List<FavoriteTag> tags
});




}
/// @nodoc
class __$FavoriteTagSettingStateCopyWithImpl<$Res>
    implements _$FavoriteTagSettingStateCopyWith<$Res> {
  __$FavoriteTagSettingStateCopyWithImpl(this._self, this._then);

  final _FavoriteTagSettingState _self;
  final $Res Function(_FavoriteTagSettingState) _then;

/// Create a copy of FavoriteTagSettingState
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? highlightEnabled = null,Object? tags = null,}) {
  return _then(_FavoriteTagSettingState(
highlightEnabled: null == highlightEnabled ? _self.highlightEnabled : highlightEnabled // ignore: cast_nullable_to_non_nullable
as bool,tags: null == tags ? _self._tags : tags // ignore: cast_nullable_to_non_nullable
as List<FavoriteTag>,
  ));
}


}


/// @nodoc
mixin _$FileManagerSettingState implements DiagnosticableTreeMixin {

 bool get homeEnabled; String get homePath; bool get openHomeOnStart; bool get rememberViewState; bool get restoreTabs; bool get openFolderInNewTab; bool get fileOperations; List<String> get tagDictionaries; String get tagDisplayMode; bool get searchSubfoldersDefault; bool get wrapGridTitle; bool get showRootsBar;@JsonKey(unknownEnumValue: BreadcrumbStyle.restrained) BreadcrumbStyle get breadcrumbStyle;@JsonKey(unknownEnumValue: FileManagerTabStartupPolicy.triggering) FileManagerTabStartupPolicy get newTabPolicy; String get newTabViewMode; String get newTabLayoutMode; bool get newTabPenetration; bool get newTabShowHidden; bool get newTabShowChildNames; String get actionSurfaceJson;
/// Create a copy of FileManagerSettingState
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FileManagerSettingStateCopyWith<FileManagerSettingState> get copyWith => _$FileManagerSettingStateCopyWithImpl<FileManagerSettingState>(this as FileManagerSettingState, _$identity);

  /// Serializes this FileManagerSettingState to a JSON map.
  Map<String, dynamic> toJson();

@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
  final _this = this as FileManagerSettingState;
  properties
    ..add(DiagnosticsProperty('type', 'FileManagerSettingState'))
    ..add(DiagnosticsProperty('homeEnabled', _this.homeEnabled))..add(DiagnosticsProperty('homePath', _this.homePath))..add(DiagnosticsProperty('openHomeOnStart', _this.openHomeOnStart))..add(DiagnosticsProperty('rememberViewState', _this.rememberViewState))..add(DiagnosticsProperty('restoreTabs', _this.restoreTabs))..add(DiagnosticsProperty('openFolderInNewTab', _this.openFolderInNewTab))..add(DiagnosticsProperty('fileOperations', _this.fileOperations))..add(DiagnosticsProperty('tagDictionaries', _this.tagDictionaries))..add(DiagnosticsProperty('tagDisplayMode', _this.tagDisplayMode))..add(DiagnosticsProperty('searchSubfoldersDefault', _this.searchSubfoldersDefault))..add(DiagnosticsProperty('wrapGridTitle', _this.wrapGridTitle))..add(DiagnosticsProperty('showRootsBar', _this.showRootsBar))..add(DiagnosticsProperty('breadcrumbStyle', _this.breadcrumbStyle))..add(DiagnosticsProperty('newTabPolicy', _this.newTabPolicy))..add(DiagnosticsProperty('newTabViewMode', _this.newTabViewMode))..add(DiagnosticsProperty('newTabLayoutMode', _this.newTabLayoutMode))..add(DiagnosticsProperty('newTabPenetration', _this.newTabPenetration))..add(DiagnosticsProperty('newTabShowHidden', _this.newTabShowHidden))..add(DiagnosticsProperty('newTabShowChildNames', _this.newTabShowChildNames))..add(DiagnosticsProperty('actionSurfaceJson', _this.actionSurfaceJson));
}

@override
bool operator ==(Object other) {
  final _this = this as FileManagerSettingState;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is FileManagerSettingState&&(identical(other.homeEnabled, _this.homeEnabled) || other.homeEnabled == _this.homeEnabled)&&(identical(other.homePath, _this.homePath) || other.homePath == _this.homePath)&&(identical(other.openHomeOnStart, _this.openHomeOnStart) || other.openHomeOnStart == _this.openHomeOnStart)&&(identical(other.rememberViewState, _this.rememberViewState) || other.rememberViewState == _this.rememberViewState)&&(identical(other.restoreTabs, _this.restoreTabs) || other.restoreTabs == _this.restoreTabs)&&(identical(other.openFolderInNewTab, _this.openFolderInNewTab) || other.openFolderInNewTab == _this.openFolderInNewTab)&&(identical(other.fileOperations, _this.fileOperations) || other.fileOperations == _this.fileOperations)&&const DeepCollectionEquality().equals(other.tagDictionaries, _this.tagDictionaries)&&(identical(other.tagDisplayMode, _this.tagDisplayMode) || other.tagDisplayMode == _this.tagDisplayMode)&&(identical(other.searchSubfoldersDefault, _this.searchSubfoldersDefault) || other.searchSubfoldersDefault == _this.searchSubfoldersDefault)&&(identical(other.wrapGridTitle, _this.wrapGridTitle) || other.wrapGridTitle == _this.wrapGridTitle)&&(identical(other.showRootsBar, _this.showRootsBar) || other.showRootsBar == _this.showRootsBar)&&(identical(other.breadcrumbStyle, _this.breadcrumbStyle) || other.breadcrumbStyle == _this.breadcrumbStyle)&&(identical(other.newTabPolicy, _this.newTabPolicy) || other.newTabPolicy == _this.newTabPolicy)&&(identical(other.newTabViewMode, _this.newTabViewMode) || other.newTabViewMode == _this.newTabViewMode)&&(identical(other.newTabLayoutMode, _this.newTabLayoutMode) || other.newTabLayoutMode == _this.newTabLayoutMode)&&(identical(other.newTabPenetration, _this.newTabPenetration) || other.newTabPenetration == _this.newTabPenetration)&&(identical(other.newTabShowHidden, _this.newTabShowHidden) || other.newTabShowHidden == _this.newTabShowHidden)&&(identical(other.newTabShowChildNames, _this.newTabShowChildNames) || other.newTabShowChildNames == _this.newTabShowChildNames)&&(identical(other.actionSurfaceJson, _this.actionSurfaceJson) || other.actionSurfaceJson == _this.actionSurfaceJson));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as FileManagerSettingState;
  return Object.hashAll([runtimeType,_this.homeEnabled,_this.homePath,_this.openHomeOnStart,_this.rememberViewState,_this.restoreTabs,_this.openFolderInNewTab,_this.fileOperations,const DeepCollectionEquality().hash(_this.tagDictionaries),_this.tagDisplayMode,_this.searchSubfoldersDefault,_this.wrapGridTitle,_this.showRootsBar,_this.breadcrumbStyle,_this.newTabPolicy,_this.newTabViewMode,_this.newTabLayoutMode,_this.newTabPenetration,_this.newTabShowHidden,_this.newTabShowChildNames,_this.actionSurfaceJson]);
}

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
  final _this = this as FileManagerSettingState;
  return 'FileManagerSettingState(homeEnabled: ${_this.homeEnabled}, homePath: ${_this.homePath}, openHomeOnStart: ${_this.openHomeOnStart}, rememberViewState: ${_this.rememberViewState}, restoreTabs: ${_this.restoreTabs}, openFolderInNewTab: ${_this.openFolderInNewTab}, fileOperations: ${_this.fileOperations}, tagDictionaries: ${_this.tagDictionaries}, tagDisplayMode: ${_this.tagDisplayMode}, searchSubfoldersDefault: ${_this.searchSubfoldersDefault}, wrapGridTitle: ${_this.wrapGridTitle}, showRootsBar: ${_this.showRootsBar}, breadcrumbStyle: ${_this.breadcrumbStyle}, newTabPolicy: ${_this.newTabPolicy}, newTabViewMode: ${_this.newTabViewMode}, newTabLayoutMode: ${_this.newTabLayoutMode}, newTabPenetration: ${_this.newTabPenetration}, newTabShowHidden: ${_this.newTabShowHidden}, newTabShowChildNames: ${_this.newTabShowChildNames}, actionSurfaceJson: ${_this.actionSurfaceJson})';
}


}

/// @nodoc
abstract mixin class $FileManagerSettingStateCopyWith<$Res>  {
  factory $FileManagerSettingStateCopyWith(FileManagerSettingState value, $Res Function(FileManagerSettingState) _then) = _$FileManagerSettingStateCopyWithImpl;
@useResult
$Res call({
 bool homeEnabled, String homePath, bool openHomeOnStart, bool rememberViewState, bool restoreTabs, bool openFolderInNewTab, bool fileOperations, List<String> tagDictionaries, String tagDisplayMode, bool searchSubfoldersDefault, bool wrapGridTitle, bool showRootsBar,@JsonKey(unknownEnumValue: BreadcrumbStyle.restrained) BreadcrumbStyle breadcrumbStyle,@JsonKey(unknownEnumValue: FileManagerTabStartupPolicy.triggering) FileManagerTabStartupPolicy newTabPolicy, String newTabViewMode, String newTabLayoutMode, bool newTabPenetration, bool newTabShowHidden, bool newTabShowChildNames, String actionSurfaceJson
});




}
/// @nodoc
class _$FileManagerSettingStateCopyWithImpl<$Res>
    implements $FileManagerSettingStateCopyWith<$Res> {
  _$FileManagerSettingStateCopyWithImpl(this._self, this._then);

  final FileManagerSettingState _self;
  final $Res Function(FileManagerSettingState) _then;

/// Create a copy of FileManagerSettingState
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? homeEnabled = null,Object? homePath = null,Object? openHomeOnStart = null,Object? rememberViewState = null,Object? restoreTabs = null,Object? openFolderInNewTab = null,Object? fileOperations = null,Object? tagDictionaries = null,Object? tagDisplayMode = null,Object? searchSubfoldersDefault = null,Object? wrapGridTitle = null,Object? showRootsBar = null,Object? breadcrumbStyle = null,Object? newTabPolicy = null,Object? newTabViewMode = null,Object? newTabLayoutMode = null,Object? newTabPenetration = null,Object? newTabShowHidden = null,Object? newTabShowChildNames = null,Object? actionSurfaceJson = null,}) {
  return _then(FileManagerSettingState(
homeEnabled: null == homeEnabled ? _self.homeEnabled : homeEnabled // ignore: cast_nullable_to_non_nullable
as bool,homePath: null == homePath ? _self.homePath : homePath // ignore: cast_nullable_to_non_nullable
as String,openHomeOnStart: null == openHomeOnStart ? _self.openHomeOnStart : openHomeOnStart // ignore: cast_nullable_to_non_nullable
as bool,rememberViewState: null == rememberViewState ? _self.rememberViewState : rememberViewState // ignore: cast_nullable_to_non_nullable
as bool,restoreTabs: null == restoreTabs ? _self.restoreTabs : restoreTabs // ignore: cast_nullable_to_non_nullable
as bool,openFolderInNewTab: null == openFolderInNewTab ? _self.openFolderInNewTab : openFolderInNewTab // ignore: cast_nullable_to_non_nullable
as bool,fileOperations: null == fileOperations ? _self.fileOperations : fileOperations // ignore: cast_nullable_to_non_nullable
as bool,tagDictionaries: null == tagDictionaries ? _self.tagDictionaries : tagDictionaries // ignore: cast_nullable_to_non_nullable
as List<String>,tagDisplayMode: null == tagDisplayMode ? _self.tagDisplayMode : tagDisplayMode // ignore: cast_nullable_to_non_nullable
as String,searchSubfoldersDefault: null == searchSubfoldersDefault ? _self.searchSubfoldersDefault : searchSubfoldersDefault // ignore: cast_nullable_to_non_nullable
as bool,wrapGridTitle: null == wrapGridTitle ? _self.wrapGridTitle : wrapGridTitle // ignore: cast_nullable_to_non_nullable
as bool,showRootsBar: null == showRootsBar ? _self.showRootsBar : showRootsBar // ignore: cast_nullable_to_non_nullable
as bool,breadcrumbStyle: null == breadcrumbStyle ? _self.breadcrumbStyle : breadcrumbStyle // ignore: cast_nullable_to_non_nullable
as BreadcrumbStyle,newTabPolicy: null == newTabPolicy ? _self.newTabPolicy : newTabPolicy // ignore: cast_nullable_to_non_nullable
as FileManagerTabStartupPolicy,newTabViewMode: null == newTabViewMode ? _self.newTabViewMode : newTabViewMode // ignore: cast_nullable_to_non_nullable
as String,newTabLayoutMode: null == newTabLayoutMode ? _self.newTabLayoutMode : newTabLayoutMode // ignore: cast_nullable_to_non_nullable
as String,newTabPenetration: null == newTabPenetration ? _self.newTabPenetration : newTabPenetration // ignore: cast_nullable_to_non_nullable
as bool,newTabShowHidden: null == newTabShowHidden ? _self.newTabShowHidden : newTabShowHidden // ignore: cast_nullable_to_non_nullable
as bool,newTabShowChildNames: null == newTabShowChildNames ? _self.newTabShowChildNames : newTabShowChildNames // ignore: cast_nullable_to_non_nullable
as bool,actionSurfaceJson: null == actionSurfaceJson ? _self.actionSurfaceJson : actionSurfaceJson // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

}


/// Adds pattern-matching-related methods to [FileManagerSettingState].
extension FileManagerSettingStatePatterns on FileManagerSettingState {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _FileManagerSettingState value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _FileManagerSettingState() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _FileManagerSettingState value)  $default,){
final _that = this;
switch (_that) {
case _FileManagerSettingState():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _FileManagerSettingState value)?  $default,){
final _that = this;
switch (_that) {
case _FileManagerSettingState() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( bool homeEnabled,  String homePath,  bool openHomeOnStart,  bool rememberViewState,  bool restoreTabs,  bool openFolderInNewTab,  bool fileOperations,  List<String> tagDictionaries,  String tagDisplayMode,  bool searchSubfoldersDefault,  bool wrapGridTitle,  bool showRootsBar, @JsonKey(unknownEnumValue: BreadcrumbStyle.restrained)  BreadcrumbStyle breadcrumbStyle, @JsonKey(unknownEnumValue: FileManagerTabStartupPolicy.triggering)  FileManagerTabStartupPolicy newTabPolicy,  String newTabViewMode,  String newTabLayoutMode,  bool newTabPenetration,  bool newTabShowHidden,  bool newTabShowChildNames,  String actionSurfaceJson)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _FileManagerSettingState() when $default != null:
return $default(_that.homeEnabled,_that.homePath,_that.openHomeOnStart,_that.rememberViewState,_that.restoreTabs,_that.openFolderInNewTab,_that.fileOperations,_that.tagDictionaries,_that.tagDisplayMode,_that.searchSubfoldersDefault,_that.wrapGridTitle,_that.showRootsBar,_that.breadcrumbStyle,_that.newTabPolicy,_that.newTabViewMode,_that.newTabLayoutMode,_that.newTabPenetration,_that.newTabShowHidden,_that.newTabShowChildNames,_that.actionSurfaceJson);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( bool homeEnabled,  String homePath,  bool openHomeOnStart,  bool rememberViewState,  bool restoreTabs,  bool openFolderInNewTab,  bool fileOperations,  List<String> tagDictionaries,  String tagDisplayMode,  bool searchSubfoldersDefault,  bool wrapGridTitle,  bool showRootsBar, @JsonKey(unknownEnumValue: BreadcrumbStyle.restrained)  BreadcrumbStyle breadcrumbStyle, @JsonKey(unknownEnumValue: FileManagerTabStartupPolicy.triggering)  FileManagerTabStartupPolicy newTabPolicy,  String newTabViewMode,  String newTabLayoutMode,  bool newTabPenetration,  bool newTabShowHidden,  bool newTabShowChildNames,  String actionSurfaceJson)  $default,) {final _that = this;
switch (_that) {
case _FileManagerSettingState():
return $default(_that.homeEnabled,_that.homePath,_that.openHomeOnStart,_that.rememberViewState,_that.restoreTabs,_that.openFolderInNewTab,_that.fileOperations,_that.tagDictionaries,_that.tagDisplayMode,_that.searchSubfoldersDefault,_that.wrapGridTitle,_that.showRootsBar,_that.breadcrumbStyle,_that.newTabPolicy,_that.newTabViewMode,_that.newTabLayoutMode,_that.newTabPenetration,_that.newTabShowHidden,_that.newTabShowChildNames,_that.actionSurfaceJson);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( bool homeEnabled,  String homePath,  bool openHomeOnStart,  bool rememberViewState,  bool restoreTabs,  bool openFolderInNewTab,  bool fileOperations,  List<String> tagDictionaries,  String tagDisplayMode,  bool searchSubfoldersDefault,  bool wrapGridTitle,  bool showRootsBar, @JsonKey(unknownEnumValue: BreadcrumbStyle.restrained)  BreadcrumbStyle breadcrumbStyle, @JsonKey(unknownEnumValue: FileManagerTabStartupPolicy.triggering)  FileManagerTabStartupPolicy newTabPolicy,  String newTabViewMode,  String newTabLayoutMode,  bool newTabPenetration,  bool newTabShowHidden,  bool newTabShowChildNames,  String actionSurfaceJson)?  $default,) {final _that = this;
switch (_that) {
case _FileManagerSettingState() when $default != null:
return $default(_that.homeEnabled,_that.homePath,_that.openHomeOnStart,_that.rememberViewState,_that.restoreTabs,_that.openFolderInNewTab,_that.fileOperations,_that.tagDictionaries,_that.tagDisplayMode,_that.searchSubfoldersDefault,_that.wrapGridTitle,_that.showRootsBar,_that.breadcrumbStyle,_that.newTabPolicy,_that.newTabViewMode,_that.newTabLayoutMode,_that.newTabPenetration,_that.newTabShowHidden,_that.newTabShowChildNames,_that.actionSurfaceJson);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _FileManagerSettingState with DiagnosticableTreeMixin implements FileManagerSettingState {
  const _FileManagerSettingState({this.homeEnabled = true, this.homePath = '', this.openHomeOnStart = false, this.rememberViewState = true, this.restoreTabs = true, this.openFolderInNewTab = false, this.fileOperations = true,  List<String> tagDictionaries = const <String>[], this.tagDisplayMode = 'label', this.searchSubfoldersDefault = false, this.wrapGridTitle = false, this.showRootsBar = true, @JsonKey(unknownEnumValue: BreadcrumbStyle.restrained) this.breadcrumbStyle = BreadcrumbStyle.restrained, @JsonKey(unknownEnumValue: FileManagerTabStartupPolicy.triggering) this.newTabPolicy = FileManagerTabStartupPolicy.triggering, this.newTabViewMode = 'compact', this.newTabLayoutMode = 'content', this.newTabPenetration = false, this.newTabShowHidden = false, this.newTabShowChildNames = true, this.actionSurfaceJson = ''}): _tagDictionaries = tagDictionaries;
  factory _FileManagerSettingState.fromJson(Map<String, dynamic> json) => _$FileManagerSettingStateFromJson(json);

@override@JsonKey() final  bool homeEnabled;
@override@JsonKey() final  String homePath;
@override@JsonKey() final  bool openHomeOnStart;
@override@JsonKey() final  bool rememberViewState;
@override@JsonKey() final  bool restoreTabs;
@override@JsonKey() final  bool openFolderInNewTab;
@override@JsonKey() final  bool fileOperations;
 final  List<String> _tagDictionaries;
@override@JsonKey() List<String> get tagDictionaries {
  if (_tagDictionaries is EqualUnmodifiableListView) return _tagDictionaries;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_tagDictionaries);
}

@override@JsonKey() final  String tagDisplayMode;
@override@JsonKey() final  bool searchSubfoldersDefault;
@override@JsonKey() final  bool wrapGridTitle;
@override@JsonKey() final  bool showRootsBar;
@override@JsonKey(unknownEnumValue: BreadcrumbStyle.restrained) final  BreadcrumbStyle breadcrumbStyle;
@override@JsonKey(unknownEnumValue: FileManagerTabStartupPolicy.triggering) final  FileManagerTabStartupPolicy newTabPolicy;
@override@JsonKey() final  String newTabViewMode;
@override@JsonKey() final  String newTabLayoutMode;
@override@JsonKey() final  bool newTabPenetration;
@override@JsonKey() final  bool newTabShowHidden;
@override@JsonKey() final  bool newTabShowChildNames;
@override@JsonKey() final  String actionSurfaceJson;

/// Create a copy of FileManagerSettingState
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$FileManagerSettingStateCopyWith<_FileManagerSettingState> get copyWith => __$FileManagerSettingStateCopyWithImpl<_FileManagerSettingState>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$FileManagerSettingStateToJson(this, );
}
@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    properties
    ..add(DiagnosticsProperty('type', 'FileManagerSettingState'))
    ..add(DiagnosticsProperty('homeEnabled', homeEnabled))..add(DiagnosticsProperty('homePath', homePath))..add(DiagnosticsProperty('openHomeOnStart', openHomeOnStart))..add(DiagnosticsProperty('rememberViewState', rememberViewState))..add(DiagnosticsProperty('restoreTabs', restoreTabs))..add(DiagnosticsProperty('openFolderInNewTab', openFolderInNewTab))..add(DiagnosticsProperty('fileOperations', fileOperations))..add(DiagnosticsProperty('tagDictionaries', tagDictionaries))..add(DiagnosticsProperty('tagDisplayMode', tagDisplayMode))..add(DiagnosticsProperty('searchSubfoldersDefault', searchSubfoldersDefault))..add(DiagnosticsProperty('wrapGridTitle', wrapGridTitle))..add(DiagnosticsProperty('showRootsBar', showRootsBar))..add(DiagnosticsProperty('breadcrumbStyle', breadcrumbStyle))..add(DiagnosticsProperty('newTabPolicy', newTabPolicy))..add(DiagnosticsProperty('newTabViewMode', newTabViewMode))..add(DiagnosticsProperty('newTabLayoutMode', newTabLayoutMode))..add(DiagnosticsProperty('newTabPenetration', newTabPenetration))..add(DiagnosticsProperty('newTabShowHidden', newTabShowHidden))..add(DiagnosticsProperty('newTabShowChildNames', newTabShowChildNames))..add(DiagnosticsProperty('actionSurfaceJson', actionSurfaceJson));
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _FileManagerSettingState&&(identical(other.homeEnabled, homeEnabled) || other.homeEnabled == homeEnabled)&&(identical(other.homePath, homePath) || other.homePath == homePath)&&(identical(other.openHomeOnStart, openHomeOnStart) || other.openHomeOnStart == openHomeOnStart)&&(identical(other.rememberViewState, rememberViewState) || other.rememberViewState == rememberViewState)&&(identical(other.restoreTabs, restoreTabs) || other.restoreTabs == restoreTabs)&&(identical(other.openFolderInNewTab, openFolderInNewTab) || other.openFolderInNewTab == openFolderInNewTab)&&(identical(other.fileOperations, fileOperations) || other.fileOperations == fileOperations)&&const DeepCollectionEquality().equals(other.tagDictionaries, _tagDictionaries)&&(identical(other.tagDisplayMode, tagDisplayMode) || other.tagDisplayMode == tagDisplayMode)&&(identical(other.searchSubfoldersDefault, searchSubfoldersDefault) || other.searchSubfoldersDefault == searchSubfoldersDefault)&&(identical(other.wrapGridTitle, wrapGridTitle) || other.wrapGridTitle == wrapGridTitle)&&(identical(other.showRootsBar, showRootsBar) || other.showRootsBar == showRootsBar)&&(identical(other.breadcrumbStyle, breadcrumbStyle) || other.breadcrumbStyle == breadcrumbStyle)&&(identical(other.newTabPolicy, newTabPolicy) || other.newTabPolicy == newTabPolicy)&&(identical(other.newTabViewMode, newTabViewMode) || other.newTabViewMode == newTabViewMode)&&(identical(other.newTabLayoutMode, newTabLayoutMode) || other.newTabLayoutMode == newTabLayoutMode)&&(identical(other.newTabPenetration, newTabPenetration) || other.newTabPenetration == newTabPenetration)&&(identical(other.newTabShowHidden, newTabShowHidden) || other.newTabShowHidden == newTabShowHidden)&&(identical(other.newTabShowChildNames, newTabShowChildNames) || other.newTabShowChildNames == newTabShowChildNames)&&(identical(other.actionSurfaceJson, actionSurfaceJson) || other.actionSurfaceJson == actionSurfaceJson));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hashAll([runtimeType,homeEnabled,homePath,openHomeOnStart,rememberViewState,restoreTabs,openFolderInNewTab,fileOperations,const DeepCollectionEquality().hash(_tagDictionaries),tagDisplayMode,searchSubfoldersDefault,wrapGridTitle,showRootsBar,breadcrumbStyle,newTabPolicy,newTabViewMode,newTabLayoutMode,newTabPenetration,newTabShowHidden,newTabShowChildNames,actionSurfaceJson]);
}

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
    return 'FileManagerSettingState(homeEnabled: $homeEnabled, homePath: $homePath, openHomeOnStart: $openHomeOnStart, rememberViewState: $rememberViewState, restoreTabs: $restoreTabs, openFolderInNewTab: $openFolderInNewTab, fileOperations: $fileOperations, tagDictionaries: $tagDictionaries, tagDisplayMode: $tagDisplayMode, searchSubfoldersDefault: $searchSubfoldersDefault, wrapGridTitle: $wrapGridTitle, showRootsBar: $showRootsBar, breadcrumbStyle: $breadcrumbStyle, newTabPolicy: $newTabPolicy, newTabViewMode: $newTabViewMode, newTabLayoutMode: $newTabLayoutMode, newTabPenetration: $newTabPenetration, newTabShowHidden: $newTabShowHidden, newTabShowChildNames: $newTabShowChildNames, actionSurfaceJson: $actionSurfaceJson)';
}


}

/// @nodoc
abstract mixin class _$FileManagerSettingStateCopyWith<$Res> implements $FileManagerSettingStateCopyWith<$Res> {
  factory _$FileManagerSettingStateCopyWith(_FileManagerSettingState value, $Res Function(_FileManagerSettingState) _then) = __$FileManagerSettingStateCopyWithImpl;
@override @useResult
$Res call({
 bool homeEnabled, String homePath, bool openHomeOnStart, bool rememberViewState, bool restoreTabs, bool openFolderInNewTab, bool fileOperations, List<String> tagDictionaries, String tagDisplayMode, bool searchSubfoldersDefault, bool wrapGridTitle, bool showRootsBar,@JsonKey(unknownEnumValue: BreadcrumbStyle.restrained) BreadcrumbStyle breadcrumbStyle,@JsonKey(unknownEnumValue: FileManagerTabStartupPolicy.triggering) FileManagerTabStartupPolicy newTabPolicy, String newTabViewMode, String newTabLayoutMode, bool newTabPenetration, bool newTabShowHidden, bool newTabShowChildNames, String actionSurfaceJson
});




}
/// @nodoc
class __$FileManagerSettingStateCopyWithImpl<$Res>
    implements _$FileManagerSettingStateCopyWith<$Res> {
  __$FileManagerSettingStateCopyWithImpl(this._self, this._then);

  final _FileManagerSettingState _self;
  final $Res Function(_FileManagerSettingState) _then;

/// Create a copy of FileManagerSettingState
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? homeEnabled = null,Object? homePath = null,Object? openHomeOnStart = null,Object? rememberViewState = null,Object? restoreTabs = null,Object? openFolderInNewTab = null,Object? fileOperations = null,Object? tagDictionaries = null,Object? tagDisplayMode = null,Object? searchSubfoldersDefault = null,Object? wrapGridTitle = null,Object? showRootsBar = null,Object? breadcrumbStyle = null,Object? newTabPolicy = null,Object? newTabViewMode = null,Object? newTabLayoutMode = null,Object? newTabPenetration = null,Object? newTabShowHidden = null,Object? newTabShowChildNames = null,Object? actionSurfaceJson = null,}) {
  return _then(_FileManagerSettingState(
homeEnabled: null == homeEnabled ? _self.homeEnabled : homeEnabled // ignore: cast_nullable_to_non_nullable
as bool,homePath: null == homePath ? _self.homePath : homePath // ignore: cast_nullable_to_non_nullable
as String,openHomeOnStart: null == openHomeOnStart ? _self.openHomeOnStart : openHomeOnStart // ignore: cast_nullable_to_non_nullable
as bool,rememberViewState: null == rememberViewState ? _self.rememberViewState : rememberViewState // ignore: cast_nullable_to_non_nullable
as bool,restoreTabs: null == restoreTabs ? _self.restoreTabs : restoreTabs // ignore: cast_nullable_to_non_nullable
as bool,openFolderInNewTab: null == openFolderInNewTab ? _self.openFolderInNewTab : openFolderInNewTab // ignore: cast_nullable_to_non_nullable
as bool,fileOperations: null == fileOperations ? _self.fileOperations : fileOperations // ignore: cast_nullable_to_non_nullable
as bool,tagDictionaries: null == tagDictionaries ? _self._tagDictionaries : tagDictionaries // ignore: cast_nullable_to_non_nullable
as List<String>,tagDisplayMode: null == tagDisplayMode ? _self.tagDisplayMode : tagDisplayMode // ignore: cast_nullable_to_non_nullable
as String,searchSubfoldersDefault: null == searchSubfoldersDefault ? _self.searchSubfoldersDefault : searchSubfoldersDefault // ignore: cast_nullable_to_non_nullable
as bool,wrapGridTitle: null == wrapGridTitle ? _self.wrapGridTitle : wrapGridTitle // ignore: cast_nullable_to_non_nullable
as bool,showRootsBar: null == showRootsBar ? _self.showRootsBar : showRootsBar // ignore: cast_nullable_to_non_nullable
as bool,breadcrumbStyle: null == breadcrumbStyle ? _self.breadcrumbStyle : breadcrumbStyle // ignore: cast_nullable_to_non_nullable
as BreadcrumbStyle,newTabPolicy: null == newTabPolicy ? _self.newTabPolicy : newTabPolicy // ignore: cast_nullable_to_non_nullable
as FileManagerTabStartupPolicy,newTabViewMode: null == newTabViewMode ? _self.newTabViewMode : newTabViewMode // ignore: cast_nullable_to_non_nullable
as String,newTabLayoutMode: null == newTabLayoutMode ? _self.newTabLayoutMode : newTabLayoutMode // ignore: cast_nullable_to_non_nullable
as String,newTabPenetration: null == newTabPenetration ? _self.newTabPenetration : newTabPenetration // ignore: cast_nullable_to_non_nullable
as bool,newTabShowHidden: null == newTabShowHidden ? _self.newTabShowHidden : newTabShowHidden // ignore: cast_nullable_to_non_nullable
as bool,newTabShowChildNames: null == newTabShowChildNames ? _self.newTabShowChildNames : newTabShowChildNames // ignore: cast_nullable_to_non_nullable
as bool,actionSurfaceJson: null == actionSurfaceJson ? _self.actionSurfaceJson : actionSurfaceJson // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}


/// @nodoc
mixin _$DiscoverSettingState implements DiagnosticableTreeMixin {

 bool get tabIconEnabled; bool get tabPluginShortEnabled; DiscoverTabBarSide get tabSide;/// 竖向轨的厚度（像素）。拖动轨内侧那条边即改这个值。
 double get tabRailWidth;/// 双击标签直接关闭。默认开：用户明确要这条路径；开关挂在发现页标签条
/// 的「显示选项」菜单里，随时可关（关掉后旁路观察器直接不注册，零开销）。
 bool get tabDoubleClickClose;/// 封面标签模式：常规标签以打开的漫画封面展示，特殊页面以特殊图标加第一张可用封面展示，
/// 标签信息叠在封面之上作为信息层。
 bool get tabCoverMode;
/// Create a copy of DiscoverSettingState
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$DiscoverSettingStateCopyWith<DiscoverSettingState> get copyWith => _$DiscoverSettingStateCopyWithImpl<DiscoverSettingState>(this as DiscoverSettingState, _$identity);

  /// Serializes this DiscoverSettingState to a JSON map.
  Map<String, dynamic> toJson();

@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
  final _this = this as DiscoverSettingState;
  properties
    ..add(DiagnosticsProperty('type', 'DiscoverSettingState'))
    ..add(DiagnosticsProperty('tabIconEnabled', _this.tabIconEnabled))..add(DiagnosticsProperty('tabPluginShortEnabled', _this.tabPluginShortEnabled))..add(DiagnosticsProperty('tabSide', _this.tabSide))..add(DiagnosticsProperty('tabRailWidth', _this.tabRailWidth))..add(DiagnosticsProperty('tabDoubleClickClose', _this.tabDoubleClickClose))..add(DiagnosticsProperty('tabCoverMode', _this.tabCoverMode));
}

@override
bool operator ==(Object other) {
  final _this = this as DiscoverSettingState;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is DiscoverSettingState&&(identical(other.tabIconEnabled, _this.tabIconEnabled) || other.tabIconEnabled == _this.tabIconEnabled)&&(identical(other.tabPluginShortEnabled, _this.tabPluginShortEnabled) || other.tabPluginShortEnabled == _this.tabPluginShortEnabled)&&(identical(other.tabSide, _this.tabSide) || other.tabSide == _this.tabSide)&&(identical(other.tabRailWidth, _this.tabRailWidth) || other.tabRailWidth == _this.tabRailWidth)&&(identical(other.tabDoubleClickClose, _this.tabDoubleClickClose) || other.tabDoubleClickClose == _this.tabDoubleClickClose)&&(identical(other.tabCoverMode, _this.tabCoverMode) || other.tabCoverMode == _this.tabCoverMode));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as DiscoverSettingState;
  return Object.hash(runtimeType,_this.tabIconEnabled,_this.tabPluginShortEnabled,_this.tabSide,_this.tabRailWidth,_this.tabDoubleClickClose,_this.tabCoverMode);
}

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
  final _this = this as DiscoverSettingState;
  return 'DiscoverSettingState(tabIconEnabled: ${_this.tabIconEnabled}, tabPluginShortEnabled: ${_this.tabPluginShortEnabled}, tabSide: ${_this.tabSide}, tabRailWidth: ${_this.tabRailWidth}, tabDoubleClickClose: ${_this.tabDoubleClickClose}, tabCoverMode: ${_this.tabCoverMode})';
}


}

/// @nodoc
abstract mixin class $DiscoverSettingStateCopyWith<$Res>  {
  factory $DiscoverSettingStateCopyWith(DiscoverSettingState value, $Res Function(DiscoverSettingState) _then) = _$DiscoverSettingStateCopyWithImpl;
@useResult
$Res call({
 bool tabIconEnabled, bool tabPluginShortEnabled, DiscoverTabBarSide tabSide, double tabRailWidth, bool tabDoubleClickClose, bool tabCoverMode
});




}
/// @nodoc
class _$DiscoverSettingStateCopyWithImpl<$Res>
    implements $DiscoverSettingStateCopyWith<$Res> {
  _$DiscoverSettingStateCopyWithImpl(this._self, this._then);

  final DiscoverSettingState _self;
  final $Res Function(DiscoverSettingState) _then;

/// Create a copy of DiscoverSettingState
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? tabIconEnabled = null,Object? tabPluginShortEnabled = null,Object? tabSide = null,Object? tabRailWidth = null,Object? tabDoubleClickClose = null,Object? tabCoverMode = null,}) {
  return _then(DiscoverSettingState(
tabIconEnabled: null == tabIconEnabled ? _self.tabIconEnabled : tabIconEnabled // ignore: cast_nullable_to_non_nullable
as bool,tabPluginShortEnabled: null == tabPluginShortEnabled ? _self.tabPluginShortEnabled : tabPluginShortEnabled // ignore: cast_nullable_to_non_nullable
as bool,tabSide: null == tabSide ? _self.tabSide : tabSide // ignore: cast_nullable_to_non_nullable
as DiscoverTabBarSide,tabRailWidth: null == tabRailWidth ? _self.tabRailWidth : tabRailWidth // ignore: cast_nullable_to_non_nullable
as double,tabDoubleClickClose: null == tabDoubleClickClose ? _self.tabDoubleClickClose : tabDoubleClickClose // ignore: cast_nullable_to_non_nullable
as bool,tabCoverMode: null == tabCoverMode ? _self.tabCoverMode : tabCoverMode // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}


/// Adds pattern-matching-related methods to [DiscoverSettingState].
extension DiscoverSettingStatePatterns on DiscoverSettingState {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _DiscoverSettingState value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _DiscoverSettingState() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _DiscoverSettingState value)  $default,){
final _that = this;
switch (_that) {
case _DiscoverSettingState():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _DiscoverSettingState value)?  $default,){
final _that = this;
switch (_that) {
case _DiscoverSettingState() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( bool tabIconEnabled,  bool tabPluginShortEnabled,  DiscoverTabBarSide tabSide,  double tabRailWidth,  bool tabDoubleClickClose,  bool tabCoverMode)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _DiscoverSettingState() when $default != null:
return $default(_that.tabIconEnabled,_that.tabPluginShortEnabled,_that.tabSide,_that.tabRailWidth,_that.tabDoubleClickClose,_that.tabCoverMode);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( bool tabIconEnabled,  bool tabPluginShortEnabled,  DiscoverTabBarSide tabSide,  double tabRailWidth,  bool tabDoubleClickClose,  bool tabCoverMode)  $default,) {final _that = this;
switch (_that) {
case _DiscoverSettingState():
return $default(_that.tabIconEnabled,_that.tabPluginShortEnabled,_that.tabSide,_that.tabRailWidth,_that.tabDoubleClickClose,_that.tabCoverMode);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( bool tabIconEnabled,  bool tabPluginShortEnabled,  DiscoverTabBarSide tabSide,  double tabRailWidth,  bool tabDoubleClickClose,  bool tabCoverMode)?  $default,) {final _that = this;
switch (_that) {
case _DiscoverSettingState() when $default != null:
return $default(_that.tabIconEnabled,_that.tabPluginShortEnabled,_that.tabSide,_that.tabRailWidth,_that.tabDoubleClickClose,_that.tabCoverMode);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _DiscoverSettingState with DiagnosticableTreeMixin implements DiscoverSettingState {
  const _DiscoverSettingState({this.tabIconEnabled = true, this.tabPluginShortEnabled = true, this.tabSide = DiscoverTabBarSide.top, this.tabRailWidth = 132.0, this.tabDoubleClickClose = true, this.tabCoverMode = false});
  factory _DiscoverSettingState.fromJson(Map<String, dynamic> json) => _$DiscoverSettingStateFromJson(json);

@override@JsonKey() final  bool tabIconEnabled;
@override@JsonKey() final  bool tabPluginShortEnabled;
@override@JsonKey() final  DiscoverTabBarSide tabSide;
/// 竖向轨的厚度（像素）。拖动轨内侧那条边即改这个值。
@override@JsonKey() final  double tabRailWidth;
/// 双击标签直接关闭。默认开：用户明确要这条路径；开关挂在发现页标签条
/// 的「显示选项」菜单里，随时可关（关掉后旁路观察器直接不注册，零开销）。
@override@JsonKey() final  bool tabDoubleClickClose;
/// 封面标签模式：常规标签以打开的漫画封面展示，特殊页面以特殊图标加第一张可用封面展示，
/// 标签信息叠在封面之上作为信息层。
@override@JsonKey() final  bool tabCoverMode;

/// Create a copy of DiscoverSettingState
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$DiscoverSettingStateCopyWith<_DiscoverSettingState> get copyWith => __$DiscoverSettingStateCopyWithImpl<_DiscoverSettingState>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$DiscoverSettingStateToJson(this, );
}
@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    properties
    ..add(DiagnosticsProperty('type', 'DiscoverSettingState'))
    ..add(DiagnosticsProperty('tabIconEnabled', tabIconEnabled))..add(DiagnosticsProperty('tabPluginShortEnabled', tabPluginShortEnabled))..add(DiagnosticsProperty('tabSide', tabSide))..add(DiagnosticsProperty('tabRailWidth', tabRailWidth))..add(DiagnosticsProperty('tabDoubleClickClose', tabDoubleClickClose))..add(DiagnosticsProperty('tabCoverMode', tabCoverMode));
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _DiscoverSettingState&&(identical(other.tabIconEnabled, tabIconEnabled) || other.tabIconEnabled == tabIconEnabled)&&(identical(other.tabPluginShortEnabled, tabPluginShortEnabled) || other.tabPluginShortEnabled == tabPluginShortEnabled)&&(identical(other.tabSide, tabSide) || other.tabSide == tabSide)&&(identical(other.tabRailWidth, tabRailWidth) || other.tabRailWidth == tabRailWidth)&&(identical(other.tabDoubleClickClose, tabDoubleClickClose) || other.tabDoubleClickClose == tabDoubleClickClose)&&(identical(other.tabCoverMode, tabCoverMode) || other.tabCoverMode == tabCoverMode));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,tabIconEnabled,tabPluginShortEnabled,tabSide,tabRailWidth,tabDoubleClickClose,tabCoverMode);
}

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
    return 'DiscoverSettingState(tabIconEnabled: $tabIconEnabled, tabPluginShortEnabled: $tabPluginShortEnabled, tabSide: $tabSide, tabRailWidth: $tabRailWidth, tabDoubleClickClose: $tabDoubleClickClose, tabCoverMode: $tabCoverMode)';
}


}

/// @nodoc
abstract mixin class _$DiscoverSettingStateCopyWith<$Res> implements $DiscoverSettingStateCopyWith<$Res> {
  factory _$DiscoverSettingStateCopyWith(_DiscoverSettingState value, $Res Function(_DiscoverSettingState) _then) = __$DiscoverSettingStateCopyWithImpl;
@override @useResult
$Res call({
 bool tabIconEnabled, bool tabPluginShortEnabled, DiscoverTabBarSide tabSide, double tabRailWidth, bool tabDoubleClickClose, bool tabCoverMode
});




}
/// @nodoc
class __$DiscoverSettingStateCopyWithImpl<$Res>
    implements _$DiscoverSettingStateCopyWith<$Res> {
  __$DiscoverSettingStateCopyWithImpl(this._self, this._then);

  final _DiscoverSettingState _self;
  final $Res Function(_DiscoverSettingState) _then;

/// Create a copy of DiscoverSettingState
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? tabIconEnabled = null,Object? tabPluginShortEnabled = null,Object? tabSide = null,Object? tabRailWidth = null,Object? tabDoubleClickClose = null,Object? tabCoverMode = null,}) {
  return _then(_DiscoverSettingState(
tabIconEnabled: null == tabIconEnabled ? _self.tabIconEnabled : tabIconEnabled // ignore: cast_nullable_to_non_nullable
as bool,tabPluginShortEnabled: null == tabPluginShortEnabled ? _self.tabPluginShortEnabled : tabPluginShortEnabled // ignore: cast_nullable_to_non_nullable
as bool,tabSide: null == tabSide ? _self.tabSide : tabSide // ignore: cast_nullable_to_non_nullable
as DiscoverTabBarSide,tabRailWidth: null == tabRailWidth ? _self.tabRailWidth : tabRailWidth // ignore: cast_nullable_to_non_nullable
as double,tabDoubleClickClose: null == tabDoubleClickClose ? _self.tabDoubleClickClose : tabDoubleClickClose // ignore: cast_nullable_to_non_nullable
as bool,tabCoverMode: null == tabCoverMode ? _self.tabCoverMode : tabCoverMode // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}


/// @nodoc
mixin _$OperationBindingSettingState implements DiagnosticableTreeMixin {

/// 总开关：开=按键/点击经绑定表解析；关=走改造前的硬编码判断。
 bool get bindingsRuntime; String get bindingsJson;/// 升级前的原始绑定文档，失败不覆盖；用于手动恢复与排查。
 String get bindingsMigrationBackupJson;/// 轮盘的**形状**（核心 `RadialConfig` 的 JSON：几个轮盘 / 几层 / 半径 /
/// 生效项，外加轮盘自己的总开关）。
///
/// 为什么不并进 [bindingsJson]：两者是两件事 —— 这份只有形状，槽位「干什么」
/// 仍然是绑定表里那些 `device: radial` 的行。于是轮盘与键盘、点击同权，
/// 共用同一个解析器与同一套冲突判定，不需要为它写第二遍判断。
/// 空串 = 还没播种（首次启动用核心的出厂值填上）。
 String get radialJson;/// 滚轮方向词按**手推的方向**算，而不是按内容走的方向。
///
/// `null` = 跟随平台：macOS 的 `scrollDelta.dy` 已经带过系统「自然滚动」那一次反转，
/// 默认再翻一次才等于用户心里的「下滚」；其它平台不翻。用户在这颗开关上表过态就永远
/// 听他的。**它不进 bindingsJson** —— 手方向是一台设备的属性，不该跟着绑定包导入导出。
 bool? get invertWheelDirection;
/// Create a copy of OperationBindingSettingState
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$OperationBindingSettingStateCopyWith<OperationBindingSettingState> get copyWith => _$OperationBindingSettingStateCopyWithImpl<OperationBindingSettingState>(this as OperationBindingSettingState, _$identity);

  /// Serializes this OperationBindingSettingState to a JSON map.
  Map<String, dynamic> toJson();

@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
  final _this = this as OperationBindingSettingState;
  properties
    ..add(DiagnosticsProperty('type', 'OperationBindingSettingState'))
    ..add(DiagnosticsProperty('bindingsRuntime', _this.bindingsRuntime))..add(DiagnosticsProperty('bindingsJson', _this.bindingsJson))..add(DiagnosticsProperty('bindingsMigrationBackupJson', _this.bindingsMigrationBackupJson))..add(DiagnosticsProperty('radialJson', _this.radialJson))..add(DiagnosticsProperty('invertWheelDirection', _this.invertWheelDirection));
}

@override
bool operator ==(Object other) {
  final _this = this as OperationBindingSettingState;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is OperationBindingSettingState&&(identical(other.bindingsRuntime, _this.bindingsRuntime) || other.bindingsRuntime == _this.bindingsRuntime)&&(identical(other.bindingsJson, _this.bindingsJson) || other.bindingsJson == _this.bindingsJson)&&(identical(other.bindingsMigrationBackupJson, _this.bindingsMigrationBackupJson) || other.bindingsMigrationBackupJson == _this.bindingsMigrationBackupJson)&&(identical(other.radialJson, _this.radialJson) || other.radialJson == _this.radialJson)&&(identical(other.invertWheelDirection, _this.invertWheelDirection) || other.invertWheelDirection == _this.invertWheelDirection));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as OperationBindingSettingState;
  return Object.hash(runtimeType,_this.bindingsRuntime,_this.bindingsJson,_this.bindingsMigrationBackupJson,_this.radialJson,_this.invertWheelDirection);
}

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
  final _this = this as OperationBindingSettingState;
  return 'OperationBindingSettingState(bindingsRuntime: ${_this.bindingsRuntime}, bindingsJson: ${_this.bindingsJson}, bindingsMigrationBackupJson: ${_this.bindingsMigrationBackupJson}, radialJson: ${_this.radialJson}, invertWheelDirection: ${_this.invertWheelDirection})';
}


}

/// @nodoc
abstract mixin class $OperationBindingSettingStateCopyWith<$Res>  {
  factory $OperationBindingSettingStateCopyWith(OperationBindingSettingState value, $Res Function(OperationBindingSettingState) _then) = _$OperationBindingSettingStateCopyWithImpl;
@useResult
$Res call({
 bool bindingsRuntime, String bindingsJson, String bindingsMigrationBackupJson, String radialJson, bool? invertWheelDirection
});




}
/// @nodoc
class _$OperationBindingSettingStateCopyWithImpl<$Res>
    implements $OperationBindingSettingStateCopyWith<$Res> {
  _$OperationBindingSettingStateCopyWithImpl(this._self, this._then);

  final OperationBindingSettingState _self;
  final $Res Function(OperationBindingSettingState) _then;

/// Create a copy of OperationBindingSettingState
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? bindingsRuntime = null,Object? bindingsJson = null,Object? bindingsMigrationBackupJson = null,Object? radialJson = null,Object? invertWheelDirection = freezed,}) {
  return _then(OperationBindingSettingState(
bindingsRuntime: null == bindingsRuntime ? _self.bindingsRuntime : bindingsRuntime // ignore: cast_nullable_to_non_nullable
as bool,bindingsJson: null == bindingsJson ? _self.bindingsJson : bindingsJson // ignore: cast_nullable_to_non_nullable
as String,bindingsMigrationBackupJson: null == bindingsMigrationBackupJson ? _self.bindingsMigrationBackupJson : bindingsMigrationBackupJson // ignore: cast_nullable_to_non_nullable
as String,radialJson: null == radialJson ? _self.radialJson : radialJson // ignore: cast_nullable_to_non_nullable
as String,invertWheelDirection: freezed == invertWheelDirection ? _self.invertWheelDirection : invertWheelDirection // ignore: cast_nullable_to_non_nullable
as bool?,
  ));
}

}


/// Adds pattern-matching-related methods to [OperationBindingSettingState].
extension OperationBindingSettingStatePatterns on OperationBindingSettingState {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _OperationBindingSettingState value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _OperationBindingSettingState() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _OperationBindingSettingState value)  $default,){
final _that = this;
switch (_that) {
case _OperationBindingSettingState():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _OperationBindingSettingState value)?  $default,){
final _that = this;
switch (_that) {
case _OperationBindingSettingState() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( bool bindingsRuntime,  String bindingsJson,  String bindingsMigrationBackupJson,  String radialJson,  bool? invertWheelDirection)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _OperationBindingSettingState() when $default != null:
return $default(_that.bindingsRuntime,_that.bindingsJson,_that.bindingsMigrationBackupJson,_that.radialJson,_that.invertWheelDirection);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( bool bindingsRuntime,  String bindingsJson,  String bindingsMigrationBackupJson,  String radialJson,  bool? invertWheelDirection)  $default,) {final _that = this;
switch (_that) {
case _OperationBindingSettingState():
return $default(_that.bindingsRuntime,_that.bindingsJson,_that.bindingsMigrationBackupJson,_that.radialJson,_that.invertWheelDirection);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( bool bindingsRuntime,  String bindingsJson,  String bindingsMigrationBackupJson,  String radialJson,  bool? invertWheelDirection)?  $default,) {final _that = this;
switch (_that) {
case _OperationBindingSettingState() when $default != null:
return $default(_that.bindingsRuntime,_that.bindingsJson,_that.bindingsMigrationBackupJson,_that.radialJson,_that.invertWheelDirection);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _OperationBindingSettingState with DiagnosticableTreeMixin implements OperationBindingSettingState {
  const _OperationBindingSettingState({this.bindingsRuntime = true, this.bindingsJson = '', this.bindingsMigrationBackupJson = '', this.radialJson = '', this.invertWheelDirection});
  factory _OperationBindingSettingState.fromJson(Map<String, dynamic> json) => _$OperationBindingSettingStateFromJson(json);

/// 总开关：开=按键/点击经绑定表解析；关=走改造前的硬编码判断。
@override@JsonKey() final  bool bindingsRuntime;
@override@JsonKey() final  String bindingsJson;
/// 升级前的原始绑定文档，失败不覆盖；用于手动恢复与排查。
@override@JsonKey() final  String bindingsMigrationBackupJson;
/// 轮盘的**形状**（核心 `RadialConfig` 的 JSON：几个轮盘 / 几层 / 半径 /
/// 生效项，外加轮盘自己的总开关）。
///
/// 为什么不并进 [bindingsJson]：两者是两件事 —— 这份只有形状，槽位「干什么」
/// 仍然是绑定表里那些 `device: radial` 的行。于是轮盘与键盘、点击同权，
/// 共用同一个解析器与同一套冲突判定，不需要为它写第二遍判断。
/// 空串 = 还没播种（首次启动用核心的出厂值填上）。
@override@JsonKey() final  String radialJson;
/// 滚轮方向词按**手推的方向**算，而不是按内容走的方向。
///
/// `null` = 跟随平台：macOS 的 `scrollDelta.dy` 已经带过系统「自然滚动」那一次反转，
/// 默认再翻一次才等于用户心里的「下滚」；其它平台不翻。用户在这颗开关上表过态就永远
/// 听他的。**它不进 bindingsJson** —— 手方向是一台设备的属性，不该跟着绑定包导入导出。
@override final  bool? invertWheelDirection;

/// Create a copy of OperationBindingSettingState
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$OperationBindingSettingStateCopyWith<_OperationBindingSettingState> get copyWith => __$OperationBindingSettingStateCopyWithImpl<_OperationBindingSettingState>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$OperationBindingSettingStateToJson(this, );
}
@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    properties
    ..add(DiagnosticsProperty('type', 'OperationBindingSettingState'))
    ..add(DiagnosticsProperty('bindingsRuntime', bindingsRuntime))..add(DiagnosticsProperty('bindingsJson', bindingsJson))..add(DiagnosticsProperty('bindingsMigrationBackupJson', bindingsMigrationBackupJson))..add(DiagnosticsProperty('radialJson', radialJson))..add(DiagnosticsProperty('invertWheelDirection', invertWheelDirection));
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _OperationBindingSettingState&&(identical(other.bindingsRuntime, bindingsRuntime) || other.bindingsRuntime == bindingsRuntime)&&(identical(other.bindingsJson, bindingsJson) || other.bindingsJson == bindingsJson)&&(identical(other.bindingsMigrationBackupJson, bindingsMigrationBackupJson) || other.bindingsMigrationBackupJson == bindingsMigrationBackupJson)&&(identical(other.radialJson, radialJson) || other.radialJson == radialJson)&&(identical(other.invertWheelDirection, invertWheelDirection) || other.invertWheelDirection == invertWheelDirection));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,bindingsRuntime,bindingsJson,bindingsMigrationBackupJson,radialJson,invertWheelDirection);
}

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
    return 'OperationBindingSettingState(bindingsRuntime: $bindingsRuntime, bindingsJson: $bindingsJson, bindingsMigrationBackupJson: $bindingsMigrationBackupJson, radialJson: $radialJson, invertWheelDirection: $invertWheelDirection)';
}


}

/// @nodoc
abstract mixin class _$OperationBindingSettingStateCopyWith<$Res> implements $OperationBindingSettingStateCopyWith<$Res> {
  factory _$OperationBindingSettingStateCopyWith(_OperationBindingSettingState value, $Res Function(_OperationBindingSettingState) _then) = __$OperationBindingSettingStateCopyWithImpl;
@override @useResult
$Res call({
 bool bindingsRuntime, String bindingsJson, String bindingsMigrationBackupJson, String radialJson, bool? invertWheelDirection
});




}
/// @nodoc
class __$OperationBindingSettingStateCopyWithImpl<$Res>
    implements _$OperationBindingSettingStateCopyWith<$Res> {
  __$OperationBindingSettingStateCopyWithImpl(this._self, this._then);

  final _OperationBindingSettingState _self;
  final $Res Function(_OperationBindingSettingState) _then;

/// Create a copy of OperationBindingSettingState
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? bindingsRuntime = null,Object? bindingsJson = null,Object? bindingsMigrationBackupJson = null,Object? radialJson = null,Object? invertWheelDirection = freezed,}) {
  return _then(_OperationBindingSettingState(
bindingsRuntime: null == bindingsRuntime ? _self.bindingsRuntime : bindingsRuntime // ignore: cast_nullable_to_non_nullable
as bool,bindingsJson: null == bindingsJson ? _self.bindingsJson : bindingsJson // ignore: cast_nullable_to_non_nullable
as String,bindingsMigrationBackupJson: null == bindingsMigrationBackupJson ? _self.bindingsMigrationBackupJson : bindingsMigrationBackupJson // ignore: cast_nullable_to_non_nullable
as String,radialJson: null == radialJson ? _self.radialJson : radialJson // ignore: cast_nullable_to_non_nullable
as String,invertWheelDirection: freezed == invertWheelDirection ? _self.invertWheelDirection : invertWheelDirection // ignore: cast_nullable_to_non_nullable
as bool?,
  ));
}


}


/// @nodoc
mixin _$ComicCardSettingState implements DiagnosticableTreeMixin {

 bool get downloadBadgeEnabled; bool get translationBadgeEnabled;/// 封面正中间的「直接阅读」按钮。关掉后点封面仍然只进详情页。
 bool get readButtonEnabled;/// 封面左上角的「收藏 tag」角标。
 bool get favoriteTagBadgeEnabled;/// 封面右上角的「已下载但未读」标识（只在下载书架显示：有下载记录、没有任何阅读记录）。
 bool get unreadIndicatorEnabled;/// 这颗标识画成什么样子（圆点 / 圆片 / 文字胶囊）。
 ComicUnreadIndicatorStyle get unreadIndicatorStyle;
/// Create a copy of ComicCardSettingState
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ComicCardSettingStateCopyWith<ComicCardSettingState> get copyWith => _$ComicCardSettingStateCopyWithImpl<ComicCardSettingState>(this as ComicCardSettingState, _$identity);

  /// Serializes this ComicCardSettingState to a JSON map.
  Map<String, dynamic> toJson();

@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
  final _this = this as ComicCardSettingState;
  properties
    ..add(DiagnosticsProperty('type', 'ComicCardSettingState'))
    ..add(DiagnosticsProperty('downloadBadgeEnabled', _this.downloadBadgeEnabled))..add(DiagnosticsProperty('translationBadgeEnabled', _this.translationBadgeEnabled))..add(DiagnosticsProperty('readButtonEnabled', _this.readButtonEnabled))..add(DiagnosticsProperty('favoriteTagBadgeEnabled', _this.favoriteTagBadgeEnabled))..add(DiagnosticsProperty('unreadIndicatorEnabled', _this.unreadIndicatorEnabled))..add(DiagnosticsProperty('unreadIndicatorStyle', _this.unreadIndicatorStyle));
}

@override
bool operator ==(Object other) {
  final _this = this as ComicCardSettingState;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ComicCardSettingState&&(identical(other.downloadBadgeEnabled, _this.downloadBadgeEnabled) || other.downloadBadgeEnabled == _this.downloadBadgeEnabled)&&(identical(other.translationBadgeEnabled, _this.translationBadgeEnabled) || other.translationBadgeEnabled == _this.translationBadgeEnabled)&&(identical(other.readButtonEnabled, _this.readButtonEnabled) || other.readButtonEnabled == _this.readButtonEnabled)&&(identical(other.favoriteTagBadgeEnabled, _this.favoriteTagBadgeEnabled) || other.favoriteTagBadgeEnabled == _this.favoriteTagBadgeEnabled)&&(identical(other.unreadIndicatorEnabled, _this.unreadIndicatorEnabled) || other.unreadIndicatorEnabled == _this.unreadIndicatorEnabled)&&(identical(other.unreadIndicatorStyle, _this.unreadIndicatorStyle) || other.unreadIndicatorStyle == _this.unreadIndicatorStyle));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as ComicCardSettingState;
  return Object.hash(runtimeType,_this.downloadBadgeEnabled,_this.translationBadgeEnabled,_this.readButtonEnabled,_this.favoriteTagBadgeEnabled,_this.unreadIndicatorEnabled,_this.unreadIndicatorStyle);
}

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
  final _this = this as ComicCardSettingState;
  return 'ComicCardSettingState(downloadBadgeEnabled: ${_this.downloadBadgeEnabled}, translationBadgeEnabled: ${_this.translationBadgeEnabled}, readButtonEnabled: ${_this.readButtonEnabled}, favoriteTagBadgeEnabled: ${_this.favoriteTagBadgeEnabled}, unreadIndicatorEnabled: ${_this.unreadIndicatorEnabled}, unreadIndicatorStyle: ${_this.unreadIndicatorStyle})';
}


}

/// @nodoc
abstract mixin class $ComicCardSettingStateCopyWith<$Res>  {
  factory $ComicCardSettingStateCopyWith(ComicCardSettingState value, $Res Function(ComicCardSettingState) _then) = _$ComicCardSettingStateCopyWithImpl;
@useResult
$Res call({
 bool downloadBadgeEnabled, bool translationBadgeEnabled, bool readButtonEnabled, bool favoriteTagBadgeEnabled, bool unreadIndicatorEnabled, ComicUnreadIndicatorStyle unreadIndicatorStyle
});




}
/// @nodoc
class _$ComicCardSettingStateCopyWithImpl<$Res>
    implements $ComicCardSettingStateCopyWith<$Res> {
  _$ComicCardSettingStateCopyWithImpl(this._self, this._then);

  final ComicCardSettingState _self;
  final $Res Function(ComicCardSettingState) _then;

/// Create a copy of ComicCardSettingState
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? downloadBadgeEnabled = null,Object? translationBadgeEnabled = null,Object? readButtonEnabled = null,Object? favoriteTagBadgeEnabled = null,Object? unreadIndicatorEnabled = null,Object? unreadIndicatorStyle = null,}) {
  return _then(ComicCardSettingState(
downloadBadgeEnabled: null == downloadBadgeEnabled ? _self.downloadBadgeEnabled : downloadBadgeEnabled // ignore: cast_nullable_to_non_nullable
as bool,translationBadgeEnabled: null == translationBadgeEnabled ? _self.translationBadgeEnabled : translationBadgeEnabled // ignore: cast_nullable_to_non_nullable
as bool,readButtonEnabled: null == readButtonEnabled ? _self.readButtonEnabled : readButtonEnabled // ignore: cast_nullable_to_non_nullable
as bool,favoriteTagBadgeEnabled: null == favoriteTagBadgeEnabled ? _self.favoriteTagBadgeEnabled : favoriteTagBadgeEnabled // ignore: cast_nullable_to_non_nullable
as bool,unreadIndicatorEnabled: null == unreadIndicatorEnabled ? _self.unreadIndicatorEnabled : unreadIndicatorEnabled // ignore: cast_nullable_to_non_nullable
as bool,unreadIndicatorStyle: null == unreadIndicatorStyle ? _self.unreadIndicatorStyle : unreadIndicatorStyle // ignore: cast_nullable_to_non_nullable
as ComicUnreadIndicatorStyle,
  ));
}

}


/// Adds pattern-matching-related methods to [ComicCardSettingState].
extension ComicCardSettingStatePatterns on ComicCardSettingState {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ComicCardSettingState value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ComicCardSettingState() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ComicCardSettingState value)  $default,){
final _that = this;
switch (_that) {
case _ComicCardSettingState():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ComicCardSettingState value)?  $default,){
final _that = this;
switch (_that) {
case _ComicCardSettingState() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( bool downloadBadgeEnabled,  bool translationBadgeEnabled,  bool readButtonEnabled,  bool favoriteTagBadgeEnabled,  bool unreadIndicatorEnabled,  ComicUnreadIndicatorStyle unreadIndicatorStyle)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ComicCardSettingState() when $default != null:
return $default(_that.downloadBadgeEnabled,_that.translationBadgeEnabled,_that.readButtonEnabled,_that.favoriteTagBadgeEnabled,_that.unreadIndicatorEnabled,_that.unreadIndicatorStyle);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( bool downloadBadgeEnabled,  bool translationBadgeEnabled,  bool readButtonEnabled,  bool favoriteTagBadgeEnabled,  bool unreadIndicatorEnabled,  ComicUnreadIndicatorStyle unreadIndicatorStyle)  $default,) {final _that = this;
switch (_that) {
case _ComicCardSettingState():
return $default(_that.downloadBadgeEnabled,_that.translationBadgeEnabled,_that.readButtonEnabled,_that.favoriteTagBadgeEnabled,_that.unreadIndicatorEnabled,_that.unreadIndicatorStyle);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( bool downloadBadgeEnabled,  bool translationBadgeEnabled,  bool readButtonEnabled,  bool favoriteTagBadgeEnabled,  bool unreadIndicatorEnabled,  ComicUnreadIndicatorStyle unreadIndicatorStyle)?  $default,) {final _that = this;
switch (_that) {
case _ComicCardSettingState() when $default != null:
return $default(_that.downloadBadgeEnabled,_that.translationBadgeEnabled,_that.readButtonEnabled,_that.favoriteTagBadgeEnabled,_that.unreadIndicatorEnabled,_that.unreadIndicatorStyle);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _ComicCardSettingState with DiagnosticableTreeMixin implements ComicCardSettingState {
  const _ComicCardSettingState({this.downloadBadgeEnabled = true, this.translationBadgeEnabled = true, this.readButtonEnabled = true, this.favoriteTagBadgeEnabled = true, this.unreadIndicatorEnabled = true, this.unreadIndicatorStyle = ComicUnreadIndicatorStyle.label});
  factory _ComicCardSettingState.fromJson(Map<String, dynamic> json) => _$ComicCardSettingStateFromJson(json);

@override@JsonKey() final  bool downloadBadgeEnabled;
@override@JsonKey() final  bool translationBadgeEnabled;
/// 封面正中间的「直接阅读」按钮。关掉后点封面仍然只进详情页。
@override@JsonKey() final  bool readButtonEnabled;
/// 封面左上角的「收藏 tag」角标。
@override@JsonKey() final  bool favoriteTagBadgeEnabled;
/// 封面右上角的「已下载但未读」标识（只在下载书架显示：有下载记录、没有任何阅读记录）。
@override@JsonKey() final  bool unreadIndicatorEnabled;
/// 这颗标识画成什么样子（圆点 / 圆片 / 文字胶囊）。
@override@JsonKey() final  ComicUnreadIndicatorStyle unreadIndicatorStyle;

/// Create a copy of ComicCardSettingState
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ComicCardSettingStateCopyWith<_ComicCardSettingState> get copyWith => __$ComicCardSettingStateCopyWithImpl<_ComicCardSettingState>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$ComicCardSettingStateToJson(this, );
}
@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    properties
    ..add(DiagnosticsProperty('type', 'ComicCardSettingState'))
    ..add(DiagnosticsProperty('downloadBadgeEnabled', downloadBadgeEnabled))..add(DiagnosticsProperty('translationBadgeEnabled', translationBadgeEnabled))..add(DiagnosticsProperty('readButtonEnabled', readButtonEnabled))..add(DiagnosticsProperty('favoriteTagBadgeEnabled', favoriteTagBadgeEnabled))..add(DiagnosticsProperty('unreadIndicatorEnabled', unreadIndicatorEnabled))..add(DiagnosticsProperty('unreadIndicatorStyle', unreadIndicatorStyle));
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _ComicCardSettingState&&(identical(other.downloadBadgeEnabled, downloadBadgeEnabled) || other.downloadBadgeEnabled == downloadBadgeEnabled)&&(identical(other.translationBadgeEnabled, translationBadgeEnabled) || other.translationBadgeEnabled == translationBadgeEnabled)&&(identical(other.readButtonEnabled, readButtonEnabled) || other.readButtonEnabled == readButtonEnabled)&&(identical(other.favoriteTagBadgeEnabled, favoriteTagBadgeEnabled) || other.favoriteTagBadgeEnabled == favoriteTagBadgeEnabled)&&(identical(other.unreadIndicatorEnabled, unreadIndicatorEnabled) || other.unreadIndicatorEnabled == unreadIndicatorEnabled)&&(identical(other.unreadIndicatorStyle, unreadIndicatorStyle) || other.unreadIndicatorStyle == unreadIndicatorStyle));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,downloadBadgeEnabled,translationBadgeEnabled,readButtonEnabled,favoriteTagBadgeEnabled,unreadIndicatorEnabled,unreadIndicatorStyle);
}

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
    return 'ComicCardSettingState(downloadBadgeEnabled: $downloadBadgeEnabled, translationBadgeEnabled: $translationBadgeEnabled, readButtonEnabled: $readButtonEnabled, favoriteTagBadgeEnabled: $favoriteTagBadgeEnabled, unreadIndicatorEnabled: $unreadIndicatorEnabled, unreadIndicatorStyle: $unreadIndicatorStyle)';
}


}

/// @nodoc
abstract mixin class _$ComicCardSettingStateCopyWith<$Res> implements $ComicCardSettingStateCopyWith<$Res> {
  factory _$ComicCardSettingStateCopyWith(_ComicCardSettingState value, $Res Function(_ComicCardSettingState) _then) = __$ComicCardSettingStateCopyWithImpl;
@override @useResult
$Res call({
 bool downloadBadgeEnabled, bool translationBadgeEnabled, bool readButtonEnabled, bool favoriteTagBadgeEnabled, bool unreadIndicatorEnabled, ComicUnreadIndicatorStyle unreadIndicatorStyle
});




}
/// @nodoc
class __$ComicCardSettingStateCopyWithImpl<$Res>
    implements _$ComicCardSettingStateCopyWith<$Res> {
  __$ComicCardSettingStateCopyWithImpl(this._self, this._then);

  final _ComicCardSettingState _self;
  final $Res Function(_ComicCardSettingState) _then;

/// Create a copy of ComicCardSettingState
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? downloadBadgeEnabled = null,Object? translationBadgeEnabled = null,Object? readButtonEnabled = null,Object? favoriteTagBadgeEnabled = null,Object? unreadIndicatorEnabled = null,Object? unreadIndicatorStyle = null,}) {
  return _then(_ComicCardSettingState(
downloadBadgeEnabled: null == downloadBadgeEnabled ? _self.downloadBadgeEnabled : downloadBadgeEnabled // ignore: cast_nullable_to_non_nullable
as bool,translationBadgeEnabled: null == translationBadgeEnabled ? _self.translationBadgeEnabled : translationBadgeEnabled // ignore: cast_nullable_to_non_nullable
as bool,readButtonEnabled: null == readButtonEnabled ? _self.readButtonEnabled : readButtonEnabled // ignore: cast_nullable_to_non_nullable
as bool,favoriteTagBadgeEnabled: null == favoriteTagBadgeEnabled ? _self.favoriteTagBadgeEnabled : favoriteTagBadgeEnabled // ignore: cast_nullable_to_non_nullable
as bool,unreadIndicatorEnabled: null == unreadIndicatorEnabled ? _self.unreadIndicatorEnabled : unreadIndicatorEnabled // ignore: cast_nullable_to_non_nullable
as bool,unreadIndicatorStyle: null == unreadIndicatorStyle ? _self.unreadIndicatorStyle : unreadIndicatorStyle // ignore: cast_nullable_to_non_nullable
as ComicUnreadIndicatorStyle,
  ));
}


}


/// @nodoc
mixin _$NavigationSettingState implements DiagnosticableTreeMixin {

 bool get sidebarEnabled; bool get sidebarExpanded; bool get dockEnabled; bool get autoNarrowMobileLayout; double get narrowNavigationWidth; List<String> get desktopPageIds; List<String> get mobilePageIds; List<String>? get desktopActionIds; List<String>? get mobileActionIds;/// 长按 Dock 上任一目的地打开「自定义导航」。
 bool get dockLongPressCustomize;/// 长按判定的阈值（毫秒）。体感 500ms 常常是「想切页却弹了设置」，
/// 出厂放到 2400 —— 长按进自定义是**明确的次要意图**，宁可要人按得
/// 久一点；范围与步长见设置页那颗滑块。
 int get dockLongPressMilliseconds;
/// Create a copy of NavigationSettingState
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$NavigationSettingStateCopyWith<NavigationSettingState> get copyWith => _$NavigationSettingStateCopyWithImpl<NavigationSettingState>(this as NavigationSettingState, _$identity);

  /// Serializes this NavigationSettingState to a JSON map.
  Map<String, dynamic> toJson();

@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
  final _this = this as NavigationSettingState;
  properties
    ..add(DiagnosticsProperty('type', 'NavigationSettingState'))
    ..add(DiagnosticsProperty('sidebarEnabled', _this.sidebarEnabled))..add(DiagnosticsProperty('sidebarExpanded', _this.sidebarExpanded))..add(DiagnosticsProperty('dockEnabled', _this.dockEnabled))..add(DiagnosticsProperty('autoNarrowMobileLayout', _this.autoNarrowMobileLayout))..add(DiagnosticsProperty('narrowNavigationWidth', _this.narrowNavigationWidth))..add(DiagnosticsProperty('desktopPageIds', _this.desktopPageIds))..add(DiagnosticsProperty('mobilePageIds', _this.mobilePageIds))..add(DiagnosticsProperty('desktopActionIds', _this.desktopActionIds))..add(DiagnosticsProperty('mobileActionIds', _this.mobileActionIds))..add(DiagnosticsProperty('dockLongPressCustomize', _this.dockLongPressCustomize))..add(DiagnosticsProperty('dockLongPressMilliseconds', _this.dockLongPressMilliseconds));
}

@override
bool operator ==(Object other) {
  final _this = this as NavigationSettingState;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is NavigationSettingState&&(identical(other.sidebarEnabled, _this.sidebarEnabled) || other.sidebarEnabled == _this.sidebarEnabled)&&(identical(other.sidebarExpanded, _this.sidebarExpanded) || other.sidebarExpanded == _this.sidebarExpanded)&&(identical(other.dockEnabled, _this.dockEnabled) || other.dockEnabled == _this.dockEnabled)&&(identical(other.autoNarrowMobileLayout, _this.autoNarrowMobileLayout) || other.autoNarrowMobileLayout == _this.autoNarrowMobileLayout)&&(identical(other.narrowNavigationWidth, _this.narrowNavigationWidth) || other.narrowNavigationWidth == _this.narrowNavigationWidth)&&const DeepCollectionEquality().equals(other.desktopPageIds, _this.desktopPageIds)&&const DeepCollectionEquality().equals(other.mobilePageIds, _this.mobilePageIds)&&const DeepCollectionEquality().equals(other.desktopActionIds, _this.desktopActionIds)&&const DeepCollectionEquality().equals(other.mobileActionIds, _this.mobileActionIds)&&(identical(other.dockLongPressCustomize, _this.dockLongPressCustomize) || other.dockLongPressCustomize == _this.dockLongPressCustomize)&&(identical(other.dockLongPressMilliseconds, _this.dockLongPressMilliseconds) || other.dockLongPressMilliseconds == _this.dockLongPressMilliseconds));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as NavigationSettingState;
  return Object.hash(runtimeType,_this.sidebarEnabled,_this.sidebarExpanded,_this.dockEnabled,_this.autoNarrowMobileLayout,_this.narrowNavigationWidth,const DeepCollectionEquality().hash(_this.desktopPageIds),const DeepCollectionEquality().hash(_this.mobilePageIds),const DeepCollectionEquality().hash(_this.desktopActionIds),const DeepCollectionEquality().hash(_this.mobileActionIds),_this.dockLongPressCustomize,_this.dockLongPressMilliseconds);
}

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
  final _this = this as NavigationSettingState;
  return 'NavigationSettingState(sidebarEnabled: ${_this.sidebarEnabled}, sidebarExpanded: ${_this.sidebarExpanded}, dockEnabled: ${_this.dockEnabled}, autoNarrowMobileLayout: ${_this.autoNarrowMobileLayout}, narrowNavigationWidth: ${_this.narrowNavigationWidth}, desktopPageIds: ${_this.desktopPageIds}, mobilePageIds: ${_this.mobilePageIds}, desktopActionIds: ${_this.desktopActionIds}, mobileActionIds: ${_this.mobileActionIds}, dockLongPressCustomize: ${_this.dockLongPressCustomize}, dockLongPressMilliseconds: ${_this.dockLongPressMilliseconds})';
}


}

/// @nodoc
abstract mixin class $NavigationSettingStateCopyWith<$Res>  {
  factory $NavigationSettingStateCopyWith(NavigationSettingState value, $Res Function(NavigationSettingState) _then) = _$NavigationSettingStateCopyWithImpl;
@useResult
$Res call({
 bool sidebarEnabled, bool sidebarExpanded, bool dockEnabled, bool autoNarrowMobileLayout, double narrowNavigationWidth, List<String> desktopPageIds, List<String> mobilePageIds, List<String>? desktopActionIds, List<String>? mobileActionIds, bool dockLongPressCustomize, int dockLongPressMilliseconds
});




}
/// @nodoc
class _$NavigationSettingStateCopyWithImpl<$Res>
    implements $NavigationSettingStateCopyWith<$Res> {
  _$NavigationSettingStateCopyWithImpl(this._self, this._then);

  final NavigationSettingState _self;
  final $Res Function(NavigationSettingState) _then;

/// Create a copy of NavigationSettingState
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? sidebarEnabled = null,Object? sidebarExpanded = null,Object? dockEnabled = null,Object? autoNarrowMobileLayout = null,Object? narrowNavigationWidth = null,Object? desktopPageIds = null,Object? mobilePageIds = null,Object? desktopActionIds = freezed,Object? mobileActionIds = freezed,Object? dockLongPressCustomize = null,Object? dockLongPressMilliseconds = null,}) {
  return _then(NavigationSettingState(
sidebarEnabled: null == sidebarEnabled ? _self.sidebarEnabled : sidebarEnabled // ignore: cast_nullable_to_non_nullable
as bool,sidebarExpanded: null == sidebarExpanded ? _self.sidebarExpanded : sidebarExpanded // ignore: cast_nullable_to_non_nullable
as bool,dockEnabled: null == dockEnabled ? _self.dockEnabled : dockEnabled // ignore: cast_nullable_to_non_nullable
as bool,autoNarrowMobileLayout: null == autoNarrowMobileLayout ? _self.autoNarrowMobileLayout : autoNarrowMobileLayout // ignore: cast_nullable_to_non_nullable
as bool,narrowNavigationWidth: null == narrowNavigationWidth ? _self.narrowNavigationWidth : narrowNavigationWidth // ignore: cast_nullable_to_non_nullable
as double,desktopPageIds: null == desktopPageIds ? _self.desktopPageIds : desktopPageIds // ignore: cast_nullable_to_non_nullable
as List<String>,mobilePageIds: null == mobilePageIds ? _self.mobilePageIds : mobilePageIds // ignore: cast_nullable_to_non_nullable
as List<String>,desktopActionIds: freezed == desktopActionIds ? _self.desktopActionIds : desktopActionIds // ignore: cast_nullable_to_non_nullable
as List<String>?,mobileActionIds: freezed == mobileActionIds ? _self.mobileActionIds : mobileActionIds // ignore: cast_nullable_to_non_nullable
as List<String>?,dockLongPressCustomize: null == dockLongPressCustomize ? _self.dockLongPressCustomize : dockLongPressCustomize // ignore: cast_nullable_to_non_nullable
as bool,dockLongPressMilliseconds: null == dockLongPressMilliseconds ? _self.dockLongPressMilliseconds : dockLongPressMilliseconds // ignore: cast_nullable_to_non_nullable
as int,
  ));
}

}


/// Adds pattern-matching-related methods to [NavigationSettingState].
extension NavigationSettingStatePatterns on NavigationSettingState {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _NavigationSettingState value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _NavigationSettingState() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _NavigationSettingState value)  $default,){
final _that = this;
switch (_that) {
case _NavigationSettingState():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _NavigationSettingState value)?  $default,){
final _that = this;
switch (_that) {
case _NavigationSettingState() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( bool sidebarEnabled,  bool sidebarExpanded,  bool dockEnabled,  bool autoNarrowMobileLayout,  double narrowNavigationWidth,  List<String> desktopPageIds,  List<String> mobilePageIds,  List<String>? desktopActionIds,  List<String>? mobileActionIds,  bool dockLongPressCustomize,  int dockLongPressMilliseconds)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _NavigationSettingState() when $default != null:
return $default(_that.sidebarEnabled,_that.sidebarExpanded,_that.dockEnabled,_that.autoNarrowMobileLayout,_that.narrowNavigationWidth,_that.desktopPageIds,_that.mobilePageIds,_that.desktopActionIds,_that.mobileActionIds,_that.dockLongPressCustomize,_that.dockLongPressMilliseconds);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( bool sidebarEnabled,  bool sidebarExpanded,  bool dockEnabled,  bool autoNarrowMobileLayout,  double narrowNavigationWidth,  List<String> desktopPageIds,  List<String> mobilePageIds,  List<String>? desktopActionIds,  List<String>? mobileActionIds,  bool dockLongPressCustomize,  int dockLongPressMilliseconds)  $default,) {final _that = this;
switch (_that) {
case _NavigationSettingState():
return $default(_that.sidebarEnabled,_that.sidebarExpanded,_that.dockEnabled,_that.autoNarrowMobileLayout,_that.narrowNavigationWidth,_that.desktopPageIds,_that.mobilePageIds,_that.desktopActionIds,_that.mobileActionIds,_that.dockLongPressCustomize,_that.dockLongPressMilliseconds);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( bool sidebarEnabled,  bool sidebarExpanded,  bool dockEnabled,  bool autoNarrowMobileLayout,  double narrowNavigationWidth,  List<String> desktopPageIds,  List<String> mobilePageIds,  List<String>? desktopActionIds,  List<String>? mobileActionIds,  bool dockLongPressCustomize,  int dockLongPressMilliseconds)?  $default,) {final _that = this;
switch (_that) {
case _NavigationSettingState() when $default != null:
return $default(_that.sidebarEnabled,_that.sidebarExpanded,_that.dockEnabled,_that.autoNarrowMobileLayout,_that.narrowNavigationWidth,_that.desktopPageIds,_that.mobilePageIds,_that.desktopActionIds,_that.mobileActionIds,_that.dockLongPressCustomize,_that.dockLongPressMilliseconds);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _NavigationSettingState with DiagnosticableTreeMixin implements NavigationSettingState {
  const _NavigationSettingState({this.sidebarEnabled = true, this.sidebarExpanded = false, this.dockEnabled = true, this.autoNarrowMobileLayout = true, this.narrowNavigationWidth = kDefaultNarrowNavigationWidth,  List<String> desktopPageIds = const [],  List<String> mobilePageIds = const [],  List<String>? desktopActionIds,  List<String>? mobileActionIds, this.dockLongPressCustomize = true, this.dockLongPressMilliseconds = 2400}): _desktopPageIds = desktopPageIds,_mobilePageIds = mobilePageIds,_desktopActionIds = desktopActionIds,_mobileActionIds = mobileActionIds;
  factory _NavigationSettingState.fromJson(Map<String, dynamic> json) => _$NavigationSettingStateFromJson(json);

@override@JsonKey() final  bool sidebarEnabled;
@override@JsonKey() final  bool sidebarExpanded;
@override@JsonKey() final  bool dockEnabled;
@override@JsonKey() final  bool autoNarrowMobileLayout;
@override@JsonKey() final  double narrowNavigationWidth;
 final  List<String> _desktopPageIds;
@override@JsonKey() List<String> get desktopPageIds {
  if (_desktopPageIds is EqualUnmodifiableListView) return _desktopPageIds;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_desktopPageIds);
}

 final  List<String> _mobilePageIds;
@override@JsonKey() List<String> get mobilePageIds {
  if (_mobilePageIds is EqualUnmodifiableListView) return _mobilePageIds;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_mobilePageIds);
}

 final  List<String>? _desktopActionIds;
@override List<String>? get desktopActionIds {
  final value = _desktopActionIds;
  if (value == null) return null;
  if (_desktopActionIds is EqualUnmodifiableListView) return _desktopActionIds;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(value);
}

 final  List<String>? _mobileActionIds;
@override List<String>? get mobileActionIds {
  final value = _mobileActionIds;
  if (value == null) return null;
  if (_mobileActionIds is EqualUnmodifiableListView) return _mobileActionIds;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(value);
}

/// 长按 Dock 上任一目的地打开「自定义导航」。
@override@JsonKey() final  bool dockLongPressCustomize;
/// 长按判定的阈值（毫秒）。体感 500ms 常常是「想切页却弹了设置」，
/// 出厂放到 2400 —— 长按进自定义是**明确的次要意图**，宁可要人按得
/// 久一点；范围与步长见设置页那颗滑块。
@override@JsonKey() final  int dockLongPressMilliseconds;

/// Create a copy of NavigationSettingState
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$NavigationSettingStateCopyWith<_NavigationSettingState> get copyWith => __$NavigationSettingStateCopyWithImpl<_NavigationSettingState>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$NavigationSettingStateToJson(this, );
}
@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    properties
    ..add(DiagnosticsProperty('type', 'NavigationSettingState'))
    ..add(DiagnosticsProperty('sidebarEnabled', sidebarEnabled))..add(DiagnosticsProperty('sidebarExpanded', sidebarExpanded))..add(DiagnosticsProperty('dockEnabled', dockEnabled))..add(DiagnosticsProperty('autoNarrowMobileLayout', autoNarrowMobileLayout))..add(DiagnosticsProperty('narrowNavigationWidth', narrowNavigationWidth))..add(DiagnosticsProperty('desktopPageIds', desktopPageIds))..add(DiagnosticsProperty('mobilePageIds', mobilePageIds))..add(DiagnosticsProperty('desktopActionIds', desktopActionIds))..add(DiagnosticsProperty('mobileActionIds', mobileActionIds))..add(DiagnosticsProperty('dockLongPressCustomize', dockLongPressCustomize))..add(DiagnosticsProperty('dockLongPressMilliseconds', dockLongPressMilliseconds));
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _NavigationSettingState&&(identical(other.sidebarEnabled, sidebarEnabled) || other.sidebarEnabled == sidebarEnabled)&&(identical(other.sidebarExpanded, sidebarExpanded) || other.sidebarExpanded == sidebarExpanded)&&(identical(other.dockEnabled, dockEnabled) || other.dockEnabled == dockEnabled)&&(identical(other.autoNarrowMobileLayout, autoNarrowMobileLayout) || other.autoNarrowMobileLayout == autoNarrowMobileLayout)&&(identical(other.narrowNavigationWidth, narrowNavigationWidth) || other.narrowNavigationWidth == narrowNavigationWidth)&&const DeepCollectionEquality().equals(other.desktopPageIds, _desktopPageIds)&&const DeepCollectionEquality().equals(other.mobilePageIds, _mobilePageIds)&&const DeepCollectionEquality().equals(other.desktopActionIds, _desktopActionIds)&&const DeepCollectionEquality().equals(other.mobileActionIds, _mobileActionIds)&&(identical(other.dockLongPressCustomize, dockLongPressCustomize) || other.dockLongPressCustomize == dockLongPressCustomize)&&(identical(other.dockLongPressMilliseconds, dockLongPressMilliseconds) || other.dockLongPressMilliseconds == dockLongPressMilliseconds));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,sidebarEnabled,sidebarExpanded,dockEnabled,autoNarrowMobileLayout,narrowNavigationWidth,const DeepCollectionEquality().hash(_desktopPageIds),const DeepCollectionEquality().hash(_mobilePageIds),const DeepCollectionEquality().hash(_desktopActionIds),const DeepCollectionEquality().hash(_mobileActionIds),dockLongPressCustomize,dockLongPressMilliseconds);
}

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
    return 'NavigationSettingState(sidebarEnabled: $sidebarEnabled, sidebarExpanded: $sidebarExpanded, dockEnabled: $dockEnabled, autoNarrowMobileLayout: $autoNarrowMobileLayout, narrowNavigationWidth: $narrowNavigationWidth, desktopPageIds: $desktopPageIds, mobilePageIds: $mobilePageIds, desktopActionIds: $desktopActionIds, mobileActionIds: $mobileActionIds, dockLongPressCustomize: $dockLongPressCustomize, dockLongPressMilliseconds: $dockLongPressMilliseconds)';
}


}

/// @nodoc
abstract mixin class _$NavigationSettingStateCopyWith<$Res> implements $NavigationSettingStateCopyWith<$Res> {
  factory _$NavigationSettingStateCopyWith(_NavigationSettingState value, $Res Function(_NavigationSettingState) _then) = __$NavigationSettingStateCopyWithImpl;
@override @useResult
$Res call({
 bool sidebarEnabled, bool sidebarExpanded, bool dockEnabled, bool autoNarrowMobileLayout, double narrowNavigationWidth, List<String> desktopPageIds, List<String> mobilePageIds, List<String>? desktopActionIds, List<String>? mobileActionIds, bool dockLongPressCustomize, int dockLongPressMilliseconds
});




}
/// @nodoc
class __$NavigationSettingStateCopyWithImpl<$Res>
    implements _$NavigationSettingStateCopyWith<$Res> {
  __$NavigationSettingStateCopyWithImpl(this._self, this._then);

  final _NavigationSettingState _self;
  final $Res Function(_NavigationSettingState) _then;

/// Create a copy of NavigationSettingState
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? sidebarEnabled = null,Object? sidebarExpanded = null,Object? dockEnabled = null,Object? autoNarrowMobileLayout = null,Object? narrowNavigationWidth = null,Object? desktopPageIds = null,Object? mobilePageIds = null,Object? desktopActionIds = freezed,Object? mobileActionIds = freezed,Object? dockLongPressCustomize = null,Object? dockLongPressMilliseconds = null,}) {
  return _then(_NavigationSettingState(
sidebarEnabled: null == sidebarEnabled ? _self.sidebarEnabled : sidebarEnabled // ignore: cast_nullable_to_non_nullable
as bool,sidebarExpanded: null == sidebarExpanded ? _self.sidebarExpanded : sidebarExpanded // ignore: cast_nullable_to_non_nullable
as bool,dockEnabled: null == dockEnabled ? _self.dockEnabled : dockEnabled // ignore: cast_nullable_to_non_nullable
as bool,autoNarrowMobileLayout: null == autoNarrowMobileLayout ? _self.autoNarrowMobileLayout : autoNarrowMobileLayout // ignore: cast_nullable_to_non_nullable
as bool,narrowNavigationWidth: null == narrowNavigationWidth ? _self.narrowNavigationWidth : narrowNavigationWidth // ignore: cast_nullable_to_non_nullable
as double,desktopPageIds: null == desktopPageIds ? _self._desktopPageIds : desktopPageIds // ignore: cast_nullable_to_non_nullable
as List<String>,mobilePageIds: null == mobilePageIds ? _self._mobilePageIds : mobilePageIds // ignore: cast_nullable_to_non_nullable
as List<String>,desktopActionIds: freezed == desktopActionIds ? _self._desktopActionIds : desktopActionIds // ignore: cast_nullable_to_non_nullable
as List<String>?,mobileActionIds: freezed == mobileActionIds ? _self._mobileActionIds : mobileActionIds // ignore: cast_nullable_to_non_nullable
as List<String>?,dockLongPressCustomize: null == dockLongPressCustomize ? _self.dockLongPressCustomize : dockLongPressCustomize // ignore: cast_nullable_to_non_nullable
as bool,dockLongPressMilliseconds: null == dockLongPressMilliseconds ? _self.dockLongPressMilliseconds : dockLongPressMilliseconds // ignore: cast_nullable_to_non_nullable
as int,
  ));
}


}


/// @nodoc
mixin _$ContextMenuSettingState implements DiagnosticableTreeMixin {

/// scope id → 该菜单的用户偏好。只装改过的 scope。
 Map<String, ContextMenuScopeLayout> get scopes;/// 顶部图标条总开关。默认开 —— 没有 pin 到顶部的项时本来就不会出现。
 bool get topStripEnabled;/// 菜单底部是否显示「自定义此菜单…」。关掉后只能从设置页调整。
 bool get customizeEntryVisible;
/// Create a copy of ContextMenuSettingState
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ContextMenuSettingStateCopyWith<ContextMenuSettingState> get copyWith => _$ContextMenuSettingStateCopyWithImpl<ContextMenuSettingState>(this as ContextMenuSettingState, _$identity);

  /// Serializes this ContextMenuSettingState to a JSON map.
  Map<String, dynamic> toJson();

@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
  final _this = this as ContextMenuSettingState;
  properties
    ..add(DiagnosticsProperty('type', 'ContextMenuSettingState'))
    ..add(DiagnosticsProperty('scopes', _this.scopes))..add(DiagnosticsProperty('topStripEnabled', _this.topStripEnabled))..add(DiagnosticsProperty('customizeEntryVisible', _this.customizeEntryVisible));
}

@override
bool operator ==(Object other) {
  final _this = this as ContextMenuSettingState;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ContextMenuSettingState&&const DeepCollectionEquality().equals(other.scopes, _this.scopes)&&(identical(other.topStripEnabled, _this.topStripEnabled) || other.topStripEnabled == _this.topStripEnabled)&&(identical(other.customizeEntryVisible, _this.customizeEntryVisible) || other.customizeEntryVisible == _this.customizeEntryVisible));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as ContextMenuSettingState;
  return Object.hash(runtimeType,const DeepCollectionEquality().hash(_this.scopes),_this.topStripEnabled,_this.customizeEntryVisible);
}

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
  final _this = this as ContextMenuSettingState;
  return 'ContextMenuSettingState(scopes: ${_this.scopes}, topStripEnabled: ${_this.topStripEnabled}, customizeEntryVisible: ${_this.customizeEntryVisible})';
}


}

/// @nodoc
abstract mixin class $ContextMenuSettingStateCopyWith<$Res>  {
  factory $ContextMenuSettingStateCopyWith(ContextMenuSettingState value, $Res Function(ContextMenuSettingState) _then) = _$ContextMenuSettingStateCopyWithImpl;
@useResult
$Res call({
 Map<String, ContextMenuScopeLayout> scopes, bool topStripEnabled, bool customizeEntryVisible
});




}
/// @nodoc
class _$ContextMenuSettingStateCopyWithImpl<$Res>
    implements $ContextMenuSettingStateCopyWith<$Res> {
  _$ContextMenuSettingStateCopyWithImpl(this._self, this._then);

  final ContextMenuSettingState _self;
  final $Res Function(ContextMenuSettingState) _then;

/// Create a copy of ContextMenuSettingState
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? scopes = null,Object? topStripEnabled = null,Object? customizeEntryVisible = null,}) {
  return _then(ContextMenuSettingState(
scopes: null == scopes ? _self.scopes : scopes // ignore: cast_nullable_to_non_nullable
as Map<String, ContextMenuScopeLayout>,topStripEnabled: null == topStripEnabled ? _self.topStripEnabled : topStripEnabled // ignore: cast_nullable_to_non_nullable
as bool,customizeEntryVisible: null == customizeEntryVisible ? _self.customizeEntryVisible : customizeEntryVisible // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}


/// Adds pattern-matching-related methods to [ContextMenuSettingState].
extension ContextMenuSettingStatePatterns on ContextMenuSettingState {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ContextMenuSettingState value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ContextMenuSettingState() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ContextMenuSettingState value)  $default,){
final _that = this;
switch (_that) {
case _ContextMenuSettingState():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ContextMenuSettingState value)?  $default,){
final _that = this;
switch (_that) {
case _ContextMenuSettingState() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( Map<String, ContextMenuScopeLayout> scopes,  bool topStripEnabled,  bool customizeEntryVisible)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ContextMenuSettingState() when $default != null:
return $default(_that.scopes,_that.topStripEnabled,_that.customizeEntryVisible);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( Map<String, ContextMenuScopeLayout> scopes,  bool topStripEnabled,  bool customizeEntryVisible)  $default,) {final _that = this;
switch (_that) {
case _ContextMenuSettingState():
return $default(_that.scopes,_that.topStripEnabled,_that.customizeEntryVisible);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( Map<String, ContextMenuScopeLayout> scopes,  bool topStripEnabled,  bool customizeEntryVisible)?  $default,) {final _that = this;
switch (_that) {
case _ContextMenuSettingState() when $default != null:
return $default(_that.scopes,_that.topStripEnabled,_that.customizeEntryVisible);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _ContextMenuSettingState with DiagnosticableTreeMixin implements ContextMenuSettingState {
  const _ContextMenuSettingState({ Map<String, ContextMenuScopeLayout> scopes = const <String, ContextMenuScopeLayout>{}, this.topStripEnabled = true, this.customizeEntryVisible = true}): _scopes = scopes;
  factory _ContextMenuSettingState.fromJson(Map<String, dynamic> json) => _$ContextMenuSettingStateFromJson(json);

/// scope id → 该菜单的用户偏好。只装改过的 scope。
 final  Map<String, ContextMenuScopeLayout> _scopes;
/// scope id → 该菜单的用户偏好。只装改过的 scope。
@override@JsonKey() Map<String, ContextMenuScopeLayout> get scopes {
  if (_scopes is EqualUnmodifiableMapView) return _scopes;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_scopes);
}

/// 顶部图标条总开关。默认开 —— 没有 pin 到顶部的项时本来就不会出现。
@override@JsonKey() final  bool topStripEnabled;
/// 菜单底部是否显示「自定义此菜单…」。关掉后只能从设置页调整。
@override@JsonKey() final  bool customizeEntryVisible;

/// Create a copy of ContextMenuSettingState
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ContextMenuSettingStateCopyWith<_ContextMenuSettingState> get copyWith => __$ContextMenuSettingStateCopyWithImpl<_ContextMenuSettingState>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$ContextMenuSettingStateToJson(this, );
}
@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    properties
    ..add(DiagnosticsProperty('type', 'ContextMenuSettingState'))
    ..add(DiagnosticsProperty('scopes', scopes))..add(DiagnosticsProperty('topStripEnabled', topStripEnabled))..add(DiagnosticsProperty('customizeEntryVisible', customizeEntryVisible));
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _ContextMenuSettingState&&const DeepCollectionEquality().equals(other.scopes, _scopes)&&(identical(other.topStripEnabled, topStripEnabled) || other.topStripEnabled == topStripEnabled)&&(identical(other.customizeEntryVisible, customizeEntryVisible) || other.customizeEntryVisible == customizeEntryVisible));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,const DeepCollectionEquality().hash(_scopes),topStripEnabled,customizeEntryVisible);
}

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
    return 'ContextMenuSettingState(scopes: $scopes, topStripEnabled: $topStripEnabled, customizeEntryVisible: $customizeEntryVisible)';
}


}

/// @nodoc
abstract mixin class _$ContextMenuSettingStateCopyWith<$Res> implements $ContextMenuSettingStateCopyWith<$Res> {
  factory _$ContextMenuSettingStateCopyWith(_ContextMenuSettingState value, $Res Function(_ContextMenuSettingState) _then) = __$ContextMenuSettingStateCopyWithImpl;
@override @useResult
$Res call({
 Map<String, ContextMenuScopeLayout> scopes, bool topStripEnabled, bool customizeEntryVisible
});




}
/// @nodoc
class __$ContextMenuSettingStateCopyWithImpl<$Res>
    implements _$ContextMenuSettingStateCopyWith<$Res> {
  __$ContextMenuSettingStateCopyWithImpl(this._self, this._then);

  final _ContextMenuSettingState _self;
  final $Res Function(_ContextMenuSettingState) _then;

/// Create a copy of ContextMenuSettingState
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? scopes = null,Object? topStripEnabled = null,Object? customizeEntryVisible = null,}) {
  return _then(_ContextMenuSettingState(
scopes: null == scopes ? _self._scopes : scopes // ignore: cast_nullable_to_non_nullable
as Map<String, ContextMenuScopeLayout>,topStripEnabled: null == topStripEnabled ? _self.topStripEnabled : topStripEnabled // ignore: cast_nullable_to_non_nullable
as bool,customizeEntryVisible: null == customizeEntryVisible ? _self.customizeEntryVisible : customizeEntryVisible // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

// dart format on
