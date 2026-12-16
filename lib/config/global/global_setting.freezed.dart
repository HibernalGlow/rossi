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

 bool get dynamicColor; ThemeMode get themeMode; bool get isAMOLED;@ColorConverter() Color get seedColor; int get themeInitState;@LocaleConverter() Locale get locale; bool get localeFollowsSystem; int get welcomePageNum; bool get showPluginHome; bool get showPluginCloudFavorite; bool get useLegacyNavigationBar; bool get showSearchBookmark; bool get showSearchSubscription; bool? get showScrollbar; bool get alwaysShowScrollbar;/// 每个设置项的最近修改时间（UTC 毫秒时间戳），键为设置 JSON 路径，
/// 例如 `themeMode`、`readSetting.readMode`。只记录改动过的项，未记录
/// 的项在同步时回退到旧版块级时间。
 Map<String, int> get settingUpdatedAt; SyncSettingState get syncSetting; List<String> get maskedKeywords; List<String> get maskedCommentKeywords; bool get socks5ProxyEnabled; String get socks5Proxy; bool get needCleanCache; int get comicChoice; bool get disableBika; bool get enableMemoryDebug; bool get blockRustHttpRequests; String get logAddress; bool get forceEnableImpeller; bool get androidKeepAliveEnabled; bool get iosBackgroundKeepAliveEnabled; bool get backPressExitEnabled; bool get updateAccelerate; bool get retryDownloadUntilSuccess; bool get keepDownloadHistory; bool get autoFollowOnCollect; bool get autoCloudCollectOnLocalFavorite; bool get leftHandModeEnabled; bool get clickCoverToStartReading; List<String> get searchHistory; ProxySettingState get proxySetting; DohSettingState get dohSetting; bool get blockPrivateNetwork; int get searchBookmarkProbePages; double get windowWidth; double get windowHeight; double get windowX; double get windowY; ReadSettingState get readSetting; String get customExportPath;/// 远程下载服务（`breeze-server`）地址；空表示未配置，此时只能本地下载。
 String get serverUrl;/// 下载落盘目标；[DownloadTargetMode.server] 需要 [serverUrl] 非空。
 DownloadTargetMode get downloadTargetMode; AppLockSettingState get appLockSetting; String get compatibleVersion; CacheSettingState get cacheSetting; ChineseConvertMode get chineseConvertMode; BookshelfSettingState get bookshelfSetting; EInkSettingState get eInkSetting; ComicDetailSettingState get comicDetailSetting;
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
    ..add(DiagnosticsProperty('dynamicColor', _this.dynamicColor))..add(DiagnosticsProperty('themeMode', _this.themeMode))..add(DiagnosticsProperty('isAMOLED', _this.isAMOLED))..add(DiagnosticsProperty('seedColor', _this.seedColor))..add(DiagnosticsProperty('themeInitState', _this.themeInitState))..add(DiagnosticsProperty('locale', _this.locale))..add(DiagnosticsProperty('localeFollowsSystem', _this.localeFollowsSystem))..add(DiagnosticsProperty('welcomePageNum', _this.welcomePageNum))..add(DiagnosticsProperty('showPluginHome', _this.showPluginHome))..add(DiagnosticsProperty('showPluginCloudFavorite', _this.showPluginCloudFavorite))..add(DiagnosticsProperty('useLegacyNavigationBar', _this.useLegacyNavigationBar))..add(DiagnosticsProperty('showSearchBookmark', _this.showSearchBookmark))..add(DiagnosticsProperty('showSearchSubscription', _this.showSearchSubscription))..add(DiagnosticsProperty('showScrollbar', _this.showScrollbar))..add(DiagnosticsProperty('alwaysShowScrollbar', _this.alwaysShowScrollbar))..add(DiagnosticsProperty('settingUpdatedAt', _this.settingUpdatedAt))..add(DiagnosticsProperty('syncSetting', _this.syncSetting))..add(DiagnosticsProperty('maskedKeywords', _this.maskedKeywords))..add(DiagnosticsProperty('maskedCommentKeywords', _this.maskedCommentKeywords))..add(DiagnosticsProperty('socks5ProxyEnabled', _this.socks5ProxyEnabled))..add(DiagnosticsProperty('socks5Proxy', _this.socks5Proxy))..add(DiagnosticsProperty('needCleanCache', _this.needCleanCache))..add(DiagnosticsProperty('comicChoice', _this.comicChoice))..add(DiagnosticsProperty('disableBika', _this.disableBika))..add(DiagnosticsProperty('enableMemoryDebug', _this.enableMemoryDebug))..add(DiagnosticsProperty('blockRustHttpRequests', _this.blockRustHttpRequests))..add(DiagnosticsProperty('logAddress', _this.logAddress))..add(DiagnosticsProperty('forceEnableImpeller', _this.forceEnableImpeller))..add(DiagnosticsProperty('androidKeepAliveEnabled', _this.androidKeepAliveEnabled))..add(DiagnosticsProperty('iosBackgroundKeepAliveEnabled', _this.iosBackgroundKeepAliveEnabled))..add(DiagnosticsProperty('backPressExitEnabled', _this.backPressExitEnabled))..add(DiagnosticsProperty('updateAccelerate', _this.updateAccelerate))..add(DiagnosticsProperty('retryDownloadUntilSuccess', _this.retryDownloadUntilSuccess))..add(DiagnosticsProperty('keepDownloadHistory', _this.keepDownloadHistory))..add(DiagnosticsProperty('autoFollowOnCollect', _this.autoFollowOnCollect))..add(DiagnosticsProperty('autoCloudCollectOnLocalFavorite', _this.autoCloudCollectOnLocalFavorite))..add(DiagnosticsProperty('leftHandModeEnabled', _this.leftHandModeEnabled))..add(DiagnosticsProperty('clickCoverToStartReading', _this.clickCoverToStartReading))..add(DiagnosticsProperty('searchHistory', _this.searchHistory))..add(DiagnosticsProperty('proxySetting', _this.proxySetting))..add(DiagnosticsProperty('dohSetting', _this.dohSetting))..add(DiagnosticsProperty('blockPrivateNetwork', _this.blockPrivateNetwork))..add(DiagnosticsProperty('searchBookmarkProbePages', _this.searchBookmarkProbePages))..add(DiagnosticsProperty('windowWidth', _this.windowWidth))..add(DiagnosticsProperty('windowHeight', _this.windowHeight))..add(DiagnosticsProperty('windowX', _this.windowX))..add(DiagnosticsProperty('windowY', _this.windowY))..add(DiagnosticsProperty('readSetting', _this.readSetting))..add(DiagnosticsProperty('customExportPath', _this.customExportPath))..add(DiagnosticsProperty('serverUrl', _this.serverUrl))..add(DiagnosticsProperty('downloadTargetMode', _this.downloadTargetMode))..add(DiagnosticsProperty('appLockSetting', _this.appLockSetting))..add(DiagnosticsProperty('compatibleVersion', _this.compatibleVersion))..add(DiagnosticsProperty('cacheSetting', _this.cacheSetting))..add(DiagnosticsProperty('chineseConvertMode', _this.chineseConvertMode))..add(DiagnosticsProperty('bookshelfSetting', _this.bookshelfSetting))..add(DiagnosticsProperty('eInkSetting', _this.eInkSetting))..add(DiagnosticsProperty('comicDetailSetting', _this.comicDetailSetting));
}

@override
bool operator ==(Object other) {
  final _this = this as GlobalSettingState;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is GlobalSettingState&&(identical(other.dynamicColor, _this.dynamicColor) || other.dynamicColor == _this.dynamicColor)&&(identical(other.themeMode, _this.themeMode) || other.themeMode == _this.themeMode)&&(identical(other.isAMOLED, _this.isAMOLED) || other.isAMOLED == _this.isAMOLED)&&(identical(other.seedColor, _this.seedColor) || other.seedColor == _this.seedColor)&&(identical(other.themeInitState, _this.themeInitState) || other.themeInitState == _this.themeInitState)&&(identical(other.locale, _this.locale) || other.locale == _this.locale)&&(identical(other.localeFollowsSystem, _this.localeFollowsSystem) || other.localeFollowsSystem == _this.localeFollowsSystem)&&(identical(other.welcomePageNum, _this.welcomePageNum) || other.welcomePageNum == _this.welcomePageNum)&&(identical(other.showPluginHome, _this.showPluginHome) || other.showPluginHome == _this.showPluginHome)&&(identical(other.showPluginCloudFavorite, _this.showPluginCloudFavorite) || other.showPluginCloudFavorite == _this.showPluginCloudFavorite)&&(identical(other.useLegacyNavigationBar, _this.useLegacyNavigationBar) || other.useLegacyNavigationBar == _this.useLegacyNavigationBar)&&(identical(other.showSearchBookmark, _this.showSearchBookmark) || other.showSearchBookmark == _this.showSearchBookmark)&&(identical(other.showSearchSubscription, _this.showSearchSubscription) || other.showSearchSubscription == _this.showSearchSubscription)&&(identical(other.showScrollbar, _this.showScrollbar) || other.showScrollbar == _this.showScrollbar)&&(identical(other.alwaysShowScrollbar, _this.alwaysShowScrollbar) || other.alwaysShowScrollbar == _this.alwaysShowScrollbar)&&const DeepCollectionEquality().equals(other.settingUpdatedAt, _this.settingUpdatedAt)&&(identical(other.syncSetting, _this.syncSetting) || other.syncSetting == _this.syncSetting)&&const DeepCollectionEquality().equals(other.maskedKeywords, _this.maskedKeywords)&&const DeepCollectionEquality().equals(other.maskedCommentKeywords, _this.maskedCommentKeywords)&&(identical(other.socks5ProxyEnabled, _this.socks5ProxyEnabled) || other.socks5ProxyEnabled == _this.socks5ProxyEnabled)&&(identical(other.socks5Proxy, _this.socks5Proxy) || other.socks5Proxy == _this.socks5Proxy)&&(identical(other.needCleanCache, _this.needCleanCache) || other.needCleanCache == _this.needCleanCache)&&(identical(other.comicChoice, _this.comicChoice) || other.comicChoice == _this.comicChoice)&&(identical(other.disableBika, _this.disableBika) || other.disableBika == _this.disableBika)&&(identical(other.enableMemoryDebug, _this.enableMemoryDebug) || other.enableMemoryDebug == _this.enableMemoryDebug)&&(identical(other.blockRustHttpRequests, _this.blockRustHttpRequests) || other.blockRustHttpRequests == _this.blockRustHttpRequests)&&(identical(other.logAddress, _this.logAddress) || other.logAddress == _this.logAddress)&&(identical(other.forceEnableImpeller, _this.forceEnableImpeller) || other.forceEnableImpeller == _this.forceEnableImpeller)&&(identical(other.androidKeepAliveEnabled, _this.androidKeepAliveEnabled) || other.androidKeepAliveEnabled == _this.androidKeepAliveEnabled)&&(identical(other.iosBackgroundKeepAliveEnabled, _this.iosBackgroundKeepAliveEnabled) || other.iosBackgroundKeepAliveEnabled == _this.iosBackgroundKeepAliveEnabled)&&(identical(other.backPressExitEnabled, _this.backPressExitEnabled) || other.backPressExitEnabled == _this.backPressExitEnabled)&&(identical(other.updateAccelerate, _this.updateAccelerate) || other.updateAccelerate == _this.updateAccelerate)&&(identical(other.retryDownloadUntilSuccess, _this.retryDownloadUntilSuccess) || other.retryDownloadUntilSuccess == _this.retryDownloadUntilSuccess)&&(identical(other.keepDownloadHistory, _this.keepDownloadHistory) || other.keepDownloadHistory == _this.keepDownloadHistory)&&(identical(other.autoFollowOnCollect, _this.autoFollowOnCollect) || other.autoFollowOnCollect == _this.autoFollowOnCollect)&&(identical(other.autoCloudCollectOnLocalFavorite, _this.autoCloudCollectOnLocalFavorite) || other.autoCloudCollectOnLocalFavorite == _this.autoCloudCollectOnLocalFavorite)&&(identical(other.leftHandModeEnabled, _this.leftHandModeEnabled) || other.leftHandModeEnabled == _this.leftHandModeEnabled)&&(identical(other.clickCoverToStartReading, _this.clickCoverToStartReading) || other.clickCoverToStartReading == _this.clickCoverToStartReading)&&const DeepCollectionEquality().equals(other.searchHistory, _this.searchHistory)&&(identical(other.proxySetting, _this.proxySetting) || other.proxySetting == _this.proxySetting)&&(identical(other.dohSetting, _this.dohSetting) || other.dohSetting == _this.dohSetting)&&(identical(other.blockPrivateNetwork, _this.blockPrivateNetwork) || other.blockPrivateNetwork == _this.blockPrivateNetwork)&&(identical(other.searchBookmarkProbePages, _this.searchBookmarkProbePages) || other.searchBookmarkProbePages == _this.searchBookmarkProbePages)&&(identical(other.windowWidth, _this.windowWidth) || other.windowWidth == _this.windowWidth)&&(identical(other.windowHeight, _this.windowHeight) || other.windowHeight == _this.windowHeight)&&(identical(other.windowX, _this.windowX) || other.windowX == _this.windowX)&&(identical(other.windowY, _this.windowY) || other.windowY == _this.windowY)&&(identical(other.readSetting, _this.readSetting) || other.readSetting == _this.readSetting)&&(identical(other.customExportPath, _this.customExportPath) || other.customExportPath == _this.customExportPath)&&(identical(other.serverUrl, _this.serverUrl) || other.serverUrl == _this.serverUrl)&&(identical(other.downloadTargetMode, _this.downloadTargetMode) || other.downloadTargetMode == _this.downloadTargetMode)&&(identical(other.appLockSetting, _this.appLockSetting) || other.appLockSetting == _this.appLockSetting)&&(identical(other.compatibleVersion, _this.compatibleVersion) || other.compatibleVersion == _this.compatibleVersion)&&(identical(other.cacheSetting, _this.cacheSetting) || other.cacheSetting == _this.cacheSetting)&&(identical(other.chineseConvertMode, _this.chineseConvertMode) || other.chineseConvertMode == _this.chineseConvertMode)&&(identical(other.bookshelfSetting, _this.bookshelfSetting) || other.bookshelfSetting == _this.bookshelfSetting)&&(identical(other.eInkSetting, _this.eInkSetting) || other.eInkSetting == _this.eInkSetting)&&(identical(other.comicDetailSetting, _this.comicDetailSetting) || other.comicDetailSetting == _this.comicDetailSetting));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as GlobalSettingState;
  return Object.hashAll([runtimeType,_this.dynamicColor,_this.themeMode,_this.isAMOLED,_this.seedColor,_this.themeInitState,_this.locale,_this.localeFollowsSystem,_this.welcomePageNum,_this.showPluginHome,_this.showPluginCloudFavorite,_this.useLegacyNavigationBar,_this.showSearchBookmark,_this.showSearchSubscription,_this.showScrollbar,_this.alwaysShowScrollbar,const DeepCollectionEquality().hash(_this.settingUpdatedAt),_this.syncSetting,const DeepCollectionEquality().hash(_this.maskedKeywords),const DeepCollectionEquality().hash(_this.maskedCommentKeywords),_this.socks5ProxyEnabled,_this.socks5Proxy,_this.needCleanCache,_this.comicChoice,_this.disableBika,_this.enableMemoryDebug,_this.blockRustHttpRequests,_this.logAddress,_this.forceEnableImpeller,_this.androidKeepAliveEnabled,_this.iosBackgroundKeepAliveEnabled,_this.backPressExitEnabled,_this.updateAccelerate,_this.retryDownloadUntilSuccess,_this.keepDownloadHistory,_this.autoFollowOnCollect,_this.autoCloudCollectOnLocalFavorite,_this.leftHandModeEnabled,_this.clickCoverToStartReading,const DeepCollectionEquality().hash(_this.searchHistory),_this.proxySetting,_this.dohSetting,_this.blockPrivateNetwork,_this.searchBookmarkProbePages,_this.windowWidth,_this.windowHeight,_this.windowX,_this.windowY,_this.readSetting,_this.customExportPath,_this.serverUrl,_this.downloadTargetMode,_this.appLockSetting,_this.compatibleVersion,_this.cacheSetting,_this.chineseConvertMode,_this.bookshelfSetting,_this.eInkSetting,_this.comicDetailSetting]);
}

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
  final _this = this as GlobalSettingState;
  return 'GlobalSettingState(dynamicColor: ${_this.dynamicColor}, themeMode: ${_this.themeMode}, isAMOLED: ${_this.isAMOLED}, seedColor: ${_this.seedColor}, themeInitState: ${_this.themeInitState}, locale: ${_this.locale}, localeFollowsSystem: ${_this.localeFollowsSystem}, welcomePageNum: ${_this.welcomePageNum}, showPluginHome: ${_this.showPluginHome}, showPluginCloudFavorite: ${_this.showPluginCloudFavorite}, useLegacyNavigationBar: ${_this.useLegacyNavigationBar}, showSearchBookmark: ${_this.showSearchBookmark}, showSearchSubscription: ${_this.showSearchSubscription}, showScrollbar: ${_this.showScrollbar}, alwaysShowScrollbar: ${_this.alwaysShowScrollbar}, settingUpdatedAt: ${_this.settingUpdatedAt}, syncSetting: ${_this.syncSetting}, maskedKeywords: ${_this.maskedKeywords}, maskedCommentKeywords: ${_this.maskedCommentKeywords}, socks5ProxyEnabled: ${_this.socks5ProxyEnabled}, socks5Proxy: ${_this.socks5Proxy}, needCleanCache: ${_this.needCleanCache}, comicChoice: ${_this.comicChoice}, disableBika: ${_this.disableBika}, enableMemoryDebug: ${_this.enableMemoryDebug}, blockRustHttpRequests: ${_this.blockRustHttpRequests}, logAddress: ${_this.logAddress}, forceEnableImpeller: ${_this.forceEnableImpeller}, androidKeepAliveEnabled: ${_this.androidKeepAliveEnabled}, iosBackgroundKeepAliveEnabled: ${_this.iosBackgroundKeepAliveEnabled}, backPressExitEnabled: ${_this.backPressExitEnabled}, updateAccelerate: ${_this.updateAccelerate}, retryDownloadUntilSuccess: ${_this.retryDownloadUntilSuccess}, keepDownloadHistory: ${_this.keepDownloadHistory}, autoFollowOnCollect: ${_this.autoFollowOnCollect}, autoCloudCollectOnLocalFavorite: ${_this.autoCloudCollectOnLocalFavorite}, leftHandModeEnabled: ${_this.leftHandModeEnabled}, clickCoverToStartReading: ${_this.clickCoverToStartReading}, searchHistory: ${_this.searchHistory}, proxySetting: ${_this.proxySetting}, dohSetting: ${_this.dohSetting}, blockPrivateNetwork: ${_this.blockPrivateNetwork}, searchBookmarkProbePages: ${_this.searchBookmarkProbePages}, windowWidth: ${_this.windowWidth}, windowHeight: ${_this.windowHeight}, windowX: ${_this.windowX}, windowY: ${_this.windowY}, readSetting: ${_this.readSetting}, customExportPath: ${_this.customExportPath}, serverUrl: ${_this.serverUrl}, downloadTargetMode: ${_this.downloadTargetMode}, appLockSetting: ${_this.appLockSetting}, compatibleVersion: ${_this.compatibleVersion}, cacheSetting: ${_this.cacheSetting}, chineseConvertMode: ${_this.chineseConvertMode}, bookshelfSetting: ${_this.bookshelfSetting}, eInkSetting: ${_this.eInkSetting}, comicDetailSetting: ${_this.comicDetailSetting})';
}


}

/// @nodoc
abstract mixin class $GlobalSettingStateCopyWith<$Res>  {
  factory $GlobalSettingStateCopyWith(GlobalSettingState value, $Res Function(GlobalSettingState) _then) = _$GlobalSettingStateCopyWithImpl;
@useResult
$Res call({
 bool dynamicColor, ThemeMode themeMode, bool isAMOLED,@ColorConverter() Color seedColor, int themeInitState,@LocaleConverter() Locale locale, bool localeFollowsSystem, int welcomePageNum, bool showPluginHome, bool showPluginCloudFavorite, bool useLegacyNavigationBar, bool showSearchBookmark, bool showSearchSubscription, bool? showScrollbar, bool alwaysShowScrollbar, Map<String, int> settingUpdatedAt, SyncSettingState syncSetting, List<String> maskedKeywords, List<String> maskedCommentKeywords, bool socks5ProxyEnabled, String socks5Proxy, bool needCleanCache, int comicChoice, bool disableBika, bool enableMemoryDebug, bool blockRustHttpRequests, String logAddress, bool forceEnableImpeller, bool androidKeepAliveEnabled, bool iosBackgroundKeepAliveEnabled, bool backPressExitEnabled, bool updateAccelerate, bool retryDownloadUntilSuccess, bool keepDownloadHistory, bool autoFollowOnCollect, bool autoCloudCollectOnLocalFavorite, bool leftHandModeEnabled, bool clickCoverToStartReading, List<String> searchHistory, ProxySettingState proxySetting, DohSettingState dohSetting, bool blockPrivateNetwork, int searchBookmarkProbePages, double windowWidth, double windowHeight, double windowX, double windowY, ReadSettingState readSetting, String customExportPath, String serverUrl, DownloadTargetMode downloadTargetMode, AppLockSettingState appLockSetting, String compatibleVersion, CacheSettingState cacheSetting, ChineseConvertMode chineseConvertMode, BookshelfSettingState bookshelfSetting, EInkSettingState eInkSetting, ComicDetailSettingState comicDetailSetting
});


$SyncSettingStateCopyWith<$Res> get syncSetting;$ProxySettingStateCopyWith<$Res> get proxySetting;$DohSettingStateCopyWith<$Res> get dohSetting;$ReadSettingStateCopyWith<$Res> get readSetting;$AppLockSettingStateCopyWith<$Res> get appLockSetting;$CacheSettingStateCopyWith<$Res> get cacheSetting;$BookshelfSettingStateCopyWith<$Res> get bookshelfSetting;$EInkSettingStateCopyWith<$Res> get eInkSetting;$ComicDetailSettingStateCopyWith<$Res> get comicDetailSetting;

}
/// @nodoc
class _$GlobalSettingStateCopyWithImpl<$Res>
    implements $GlobalSettingStateCopyWith<$Res> {
  _$GlobalSettingStateCopyWithImpl(this._self, this._then);

  final GlobalSettingState _self;
  final $Res Function(GlobalSettingState) _then;

/// Create a copy of GlobalSettingState
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? dynamicColor = null,Object? themeMode = null,Object? isAMOLED = null,Object? seedColor = null,Object? themeInitState = null,Object? locale = null,Object? localeFollowsSystem = null,Object? welcomePageNum = null,Object? showPluginHome = null,Object? showPluginCloudFavorite = null,Object? useLegacyNavigationBar = null,Object? showSearchBookmark = null,Object? showSearchSubscription = null,Object? showScrollbar = freezed,Object? alwaysShowScrollbar = null,Object? settingUpdatedAt = null,Object? syncSetting = null,Object? maskedKeywords = null,Object? maskedCommentKeywords = null,Object? socks5ProxyEnabled = null,Object? socks5Proxy = null,Object? needCleanCache = null,Object? comicChoice = null,Object? disableBika = null,Object? enableMemoryDebug = null,Object? blockRustHttpRequests = null,Object? logAddress = null,Object? forceEnableImpeller = null,Object? androidKeepAliveEnabled = null,Object? iosBackgroundKeepAliveEnabled = null,Object? backPressExitEnabled = null,Object? updateAccelerate = null,Object? retryDownloadUntilSuccess = null,Object? keepDownloadHistory = null,Object? autoFollowOnCollect = null,Object? autoCloudCollectOnLocalFavorite = null,Object? leftHandModeEnabled = null,Object? clickCoverToStartReading = null,Object? searchHistory = null,Object? proxySetting = null,Object? dohSetting = null,Object? blockPrivateNetwork = null,Object? searchBookmarkProbePages = null,Object? windowWidth = null,Object? windowHeight = null,Object? windowX = null,Object? windowY = null,Object? readSetting = null,Object? customExportPath = null,Object? serverUrl = null,Object? downloadTargetMode = null,Object? appLockSetting = null,Object? compatibleVersion = null,Object? cacheSetting = null,Object? chineseConvertMode = null,Object? bookshelfSetting = null,Object? eInkSetting = null,Object? comicDetailSetting = null,}) {
  return _then(GlobalSettingState(
dynamicColor: null == dynamicColor ? _self.dynamicColor : dynamicColor // ignore: cast_nullable_to_non_nullable
as bool,themeMode: null == themeMode ? _self.themeMode : themeMode // ignore: cast_nullable_to_non_nullable
as ThemeMode,isAMOLED: null == isAMOLED ? _self.isAMOLED : isAMOLED // ignore: cast_nullable_to_non_nullable
as bool,seedColor: null == seedColor ? _self.seedColor : seedColor // ignore: cast_nullable_to_non_nullable
as Color,themeInitState: null == themeInitState ? _self.themeInitState : themeInitState // ignore: cast_nullable_to_non_nullable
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
as bool,enableMemoryDebug: null == enableMemoryDebug ? _self.enableMemoryDebug : enableMemoryDebug // ignore: cast_nullable_to_non_nullable
as bool,blockRustHttpRequests: null == blockRustHttpRequests ? _self.blockRustHttpRequests : blockRustHttpRequests // ignore: cast_nullable_to_non_nullable
as bool,logAddress: null == logAddress ? _self.logAddress : logAddress // ignore: cast_nullable_to_non_nullable
as String,forceEnableImpeller: null == forceEnableImpeller ? _self.forceEnableImpeller : forceEnableImpeller // ignore: cast_nullable_to_non_nullable
as bool,androidKeepAliveEnabled: null == androidKeepAliveEnabled ? _self.androidKeepAliveEnabled : androidKeepAliveEnabled // ignore: cast_nullable_to_non_nullable
as bool,iosBackgroundKeepAliveEnabled: null == iosBackgroundKeepAliveEnabled ? _self.iosBackgroundKeepAliveEnabled : iosBackgroundKeepAliveEnabled // ignore: cast_nullable_to_non_nullable
as bool,backPressExitEnabled: null == backPressExitEnabled ? _self.backPressExitEnabled : backPressExitEnabled // ignore: cast_nullable_to_non_nullable
as bool,updateAccelerate: null == updateAccelerate ? _self.updateAccelerate : updateAccelerate // ignore: cast_nullable_to_non_nullable
as bool,retryDownloadUntilSuccess: null == retryDownloadUntilSuccess ? _self.retryDownloadUntilSuccess : retryDownloadUntilSuccess // ignore: cast_nullable_to_non_nullable
as bool,keepDownloadHistory: null == keepDownloadHistory ? _self.keepDownloadHistory : keepDownloadHistory // ignore: cast_nullable_to_non_nullable
as bool,autoFollowOnCollect: null == autoFollowOnCollect ? _self.autoFollowOnCollect : autoFollowOnCollect // ignore: cast_nullable_to_non_nullable
as bool,autoCloudCollectOnLocalFavorite: null == autoCloudCollectOnLocalFavorite ? _self.autoCloudCollectOnLocalFavorite : autoCloudCollectOnLocalFavorite // ignore: cast_nullable_to_non_nullable
as bool,leftHandModeEnabled: null == leftHandModeEnabled ? _self.leftHandModeEnabled : leftHandModeEnabled // ignore: cast_nullable_to_non_nullable
as bool,clickCoverToStartReading: null == clickCoverToStartReading ? _self.clickCoverToStartReading : clickCoverToStartReading // ignore: cast_nullable_to_non_nullable
as bool,searchHistory: null == searchHistory ? _self.searchHistory : searchHistory // ignore: cast_nullable_to_non_nullable
as List<String>,proxySetting: null == proxySetting ? _self.proxySetting : proxySetting // ignore: cast_nullable_to_non_nullable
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
as DownloadTargetMode,appLockSetting: null == appLockSetting ? _self.appLockSetting : appLockSetting // ignore: cast_nullable_to_non_nullable
as AppLockSettingState,compatibleVersion: null == compatibleVersion ? _self.compatibleVersion : compatibleVersion // ignore: cast_nullable_to_non_nullable
as String,cacheSetting: null == cacheSetting ? _self.cacheSetting : cacheSetting // ignore: cast_nullable_to_non_nullable
as CacheSettingState,chineseConvertMode: null == chineseConvertMode ? _self.chineseConvertMode : chineseConvertMode // ignore: cast_nullable_to_non_nullable
as ChineseConvertMode,bookshelfSetting: null == bookshelfSetting ? _self.bookshelfSetting : bookshelfSetting // ignore: cast_nullable_to_non_nullable
as BookshelfSettingState,eInkSetting: null == eInkSetting ? _self.eInkSetting : eInkSetting // ignore: cast_nullable_to_non_nullable
as EInkSettingState,comicDetailSetting: null == comicDetailSetting ? _self.comicDetailSetting : comicDetailSetting // ignore: cast_nullable_to_non_nullable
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
$EInkSettingStateCopyWith<$Res> get eInkSetting {
  
  return $EInkSettingStateCopyWith<$Res>(_self.eInkSetting, (value) {
    return _then(_self.copyWith(eInkSetting: value));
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( bool dynamicColor,  ThemeMode themeMode,  bool isAMOLED, @ColorConverter()  Color seedColor,  int themeInitState, @LocaleConverter()  Locale locale,  bool localeFollowsSystem,  int welcomePageNum,  bool showPluginHome,  bool showPluginCloudFavorite,  bool useLegacyNavigationBar,  bool showSearchBookmark,  bool showSearchSubscription,  bool? showScrollbar,  bool alwaysShowScrollbar,  Map<String, int> settingUpdatedAt,  SyncSettingState syncSetting,  List<String> maskedKeywords,  List<String> maskedCommentKeywords,  bool socks5ProxyEnabled,  String socks5Proxy,  bool needCleanCache,  int comicChoice,  bool disableBika,  bool enableMemoryDebug,  bool blockRustHttpRequests,  String logAddress,  bool forceEnableImpeller,  bool androidKeepAliveEnabled,  bool iosBackgroundKeepAliveEnabled,  bool backPressExitEnabled,  bool updateAccelerate,  bool retryDownloadUntilSuccess,  bool keepDownloadHistory,  bool autoFollowOnCollect,  bool autoCloudCollectOnLocalFavorite,  bool leftHandModeEnabled,  bool clickCoverToStartReading,  List<String> searchHistory,  ProxySettingState proxySetting,  DohSettingState dohSetting,  bool blockPrivateNetwork,  int searchBookmarkProbePages,  double windowWidth,  double windowHeight,  double windowX,  double windowY,  ReadSettingState readSetting,  String customExportPath,  String serverUrl,  DownloadTargetMode downloadTargetMode,  AppLockSettingState appLockSetting,  String compatibleVersion,  CacheSettingState cacheSetting,  ChineseConvertMode chineseConvertMode,  BookshelfSettingState bookshelfSetting,  EInkSettingState eInkSetting,  ComicDetailSettingState comicDetailSetting)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _GlobalSettingState() when $default != null:
return $default(_that.dynamicColor,_that.themeMode,_that.isAMOLED,_that.seedColor,_that.themeInitState,_that.locale,_that.localeFollowsSystem,_that.welcomePageNum,_that.showPluginHome,_that.showPluginCloudFavorite,_that.useLegacyNavigationBar,_that.showSearchBookmark,_that.showSearchSubscription,_that.showScrollbar,_that.alwaysShowScrollbar,_that.settingUpdatedAt,_that.syncSetting,_that.maskedKeywords,_that.maskedCommentKeywords,_that.socks5ProxyEnabled,_that.socks5Proxy,_that.needCleanCache,_that.comicChoice,_that.disableBika,_that.enableMemoryDebug,_that.blockRustHttpRequests,_that.logAddress,_that.forceEnableImpeller,_that.androidKeepAliveEnabled,_that.iosBackgroundKeepAliveEnabled,_that.backPressExitEnabled,_that.updateAccelerate,_that.retryDownloadUntilSuccess,_that.keepDownloadHistory,_that.autoFollowOnCollect,_that.autoCloudCollectOnLocalFavorite,_that.leftHandModeEnabled,_that.clickCoverToStartReading,_that.searchHistory,_that.proxySetting,_that.dohSetting,_that.blockPrivateNetwork,_that.searchBookmarkProbePages,_that.windowWidth,_that.windowHeight,_that.windowX,_that.windowY,_that.readSetting,_that.customExportPath,_that.serverUrl,_that.downloadTargetMode,_that.appLockSetting,_that.compatibleVersion,_that.cacheSetting,_that.chineseConvertMode,_that.bookshelfSetting,_that.eInkSetting,_that.comicDetailSetting);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( bool dynamicColor,  ThemeMode themeMode,  bool isAMOLED, @ColorConverter()  Color seedColor,  int themeInitState, @LocaleConverter()  Locale locale,  bool localeFollowsSystem,  int welcomePageNum,  bool showPluginHome,  bool showPluginCloudFavorite,  bool useLegacyNavigationBar,  bool showSearchBookmark,  bool showSearchSubscription,  bool? showScrollbar,  bool alwaysShowScrollbar,  Map<String, int> settingUpdatedAt,  SyncSettingState syncSetting,  List<String> maskedKeywords,  List<String> maskedCommentKeywords,  bool socks5ProxyEnabled,  String socks5Proxy,  bool needCleanCache,  int comicChoice,  bool disableBika,  bool enableMemoryDebug,  bool blockRustHttpRequests,  String logAddress,  bool forceEnableImpeller,  bool androidKeepAliveEnabled,  bool iosBackgroundKeepAliveEnabled,  bool backPressExitEnabled,  bool updateAccelerate,  bool retryDownloadUntilSuccess,  bool keepDownloadHistory,  bool autoFollowOnCollect,  bool autoCloudCollectOnLocalFavorite,  bool leftHandModeEnabled,  bool clickCoverToStartReading,  List<String> searchHistory,  ProxySettingState proxySetting,  DohSettingState dohSetting,  bool blockPrivateNetwork,  int searchBookmarkProbePages,  double windowWidth,  double windowHeight,  double windowX,  double windowY,  ReadSettingState readSetting,  String customExportPath,  String serverUrl,  DownloadTargetMode downloadTargetMode,  AppLockSettingState appLockSetting,  String compatibleVersion,  CacheSettingState cacheSetting,  ChineseConvertMode chineseConvertMode,  BookshelfSettingState bookshelfSetting,  EInkSettingState eInkSetting,  ComicDetailSettingState comicDetailSetting)  $default,) {final _that = this;
switch (_that) {
case _GlobalSettingState():
return $default(_that.dynamicColor,_that.themeMode,_that.isAMOLED,_that.seedColor,_that.themeInitState,_that.locale,_that.localeFollowsSystem,_that.welcomePageNum,_that.showPluginHome,_that.showPluginCloudFavorite,_that.useLegacyNavigationBar,_that.showSearchBookmark,_that.showSearchSubscription,_that.showScrollbar,_that.alwaysShowScrollbar,_that.settingUpdatedAt,_that.syncSetting,_that.maskedKeywords,_that.maskedCommentKeywords,_that.socks5ProxyEnabled,_that.socks5Proxy,_that.needCleanCache,_that.comicChoice,_that.disableBika,_that.enableMemoryDebug,_that.blockRustHttpRequests,_that.logAddress,_that.forceEnableImpeller,_that.androidKeepAliveEnabled,_that.iosBackgroundKeepAliveEnabled,_that.backPressExitEnabled,_that.updateAccelerate,_that.retryDownloadUntilSuccess,_that.keepDownloadHistory,_that.autoFollowOnCollect,_that.autoCloudCollectOnLocalFavorite,_that.leftHandModeEnabled,_that.clickCoverToStartReading,_that.searchHistory,_that.proxySetting,_that.dohSetting,_that.blockPrivateNetwork,_that.searchBookmarkProbePages,_that.windowWidth,_that.windowHeight,_that.windowX,_that.windowY,_that.readSetting,_that.customExportPath,_that.serverUrl,_that.downloadTargetMode,_that.appLockSetting,_that.compatibleVersion,_that.cacheSetting,_that.chineseConvertMode,_that.bookshelfSetting,_that.eInkSetting,_that.comicDetailSetting);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( bool dynamicColor,  ThemeMode themeMode,  bool isAMOLED, @ColorConverter()  Color seedColor,  int themeInitState, @LocaleConverter()  Locale locale,  bool localeFollowsSystem,  int welcomePageNum,  bool showPluginHome,  bool showPluginCloudFavorite,  bool useLegacyNavigationBar,  bool showSearchBookmark,  bool showSearchSubscription,  bool? showScrollbar,  bool alwaysShowScrollbar,  Map<String, int> settingUpdatedAt,  SyncSettingState syncSetting,  List<String> maskedKeywords,  List<String> maskedCommentKeywords,  bool socks5ProxyEnabled,  String socks5Proxy,  bool needCleanCache,  int comicChoice,  bool disableBika,  bool enableMemoryDebug,  bool blockRustHttpRequests,  String logAddress,  bool forceEnableImpeller,  bool androidKeepAliveEnabled,  bool iosBackgroundKeepAliveEnabled,  bool backPressExitEnabled,  bool updateAccelerate,  bool retryDownloadUntilSuccess,  bool keepDownloadHistory,  bool autoFollowOnCollect,  bool autoCloudCollectOnLocalFavorite,  bool leftHandModeEnabled,  bool clickCoverToStartReading,  List<String> searchHistory,  ProxySettingState proxySetting,  DohSettingState dohSetting,  bool blockPrivateNetwork,  int searchBookmarkProbePages,  double windowWidth,  double windowHeight,  double windowX,  double windowY,  ReadSettingState readSetting,  String customExportPath,  String serverUrl,  DownloadTargetMode downloadTargetMode,  AppLockSettingState appLockSetting,  String compatibleVersion,  CacheSettingState cacheSetting,  ChineseConvertMode chineseConvertMode,  BookshelfSettingState bookshelfSetting,  EInkSettingState eInkSetting,  ComicDetailSettingState comicDetailSetting)?  $default,) {final _that = this;
switch (_that) {
case _GlobalSettingState() when $default != null:
return $default(_that.dynamicColor,_that.themeMode,_that.isAMOLED,_that.seedColor,_that.themeInitState,_that.locale,_that.localeFollowsSystem,_that.welcomePageNum,_that.showPluginHome,_that.showPluginCloudFavorite,_that.useLegacyNavigationBar,_that.showSearchBookmark,_that.showSearchSubscription,_that.showScrollbar,_that.alwaysShowScrollbar,_that.settingUpdatedAt,_that.syncSetting,_that.maskedKeywords,_that.maskedCommentKeywords,_that.socks5ProxyEnabled,_that.socks5Proxy,_that.needCleanCache,_that.comicChoice,_that.disableBika,_that.enableMemoryDebug,_that.blockRustHttpRequests,_that.logAddress,_that.forceEnableImpeller,_that.androidKeepAliveEnabled,_that.iosBackgroundKeepAliveEnabled,_that.backPressExitEnabled,_that.updateAccelerate,_that.retryDownloadUntilSuccess,_that.keepDownloadHistory,_that.autoFollowOnCollect,_that.autoCloudCollectOnLocalFavorite,_that.leftHandModeEnabled,_that.clickCoverToStartReading,_that.searchHistory,_that.proxySetting,_that.dohSetting,_that.blockPrivateNetwork,_that.searchBookmarkProbePages,_that.windowWidth,_that.windowHeight,_that.windowX,_that.windowY,_that.readSetting,_that.customExportPath,_that.serverUrl,_that.downloadTargetMode,_that.appLockSetting,_that.compatibleVersion,_that.cacheSetting,_that.chineseConvertMode,_that.bookshelfSetting,_that.eInkSetting,_that.comicDetailSetting);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _GlobalSettingState with DiagnosticableTreeMixin implements GlobalSettingState {
  const _GlobalSettingState({this.dynamicColor = false, this.themeMode = ThemeMode.system, this.isAMOLED = true, @ColorConverter() this.seedColor = const Color(0xFF2B8CEE), this.themeInitState = 0, @LocaleConverter() this.locale = const Locale('zh', 'CN'), this.localeFollowsSystem = true, this.welcomePageNum = 0, this.showPluginHome = true, this.showPluginCloudFavorite = true, this.useLegacyNavigationBar = false, this.showSearchBookmark = true, this.showSearchSubscription = true, this.showScrollbar, this.alwaysShowScrollbar = false,  Map<String, int> settingUpdatedAt = const <String, int>{}, this.syncSetting = const SyncSettingState(),  List<String> maskedKeywords = const [],  List<String> maskedCommentKeywords = const [], this.socks5ProxyEnabled = true, this.socks5Proxy = '', this.needCleanCache = false, this.comicChoice = 1, this.disableBika = false, this.enableMemoryDebug = false, this.blockRustHttpRequests = false, this.logAddress = '', this.forceEnableImpeller = false, this.androidKeepAliveEnabled = false, this.iosBackgroundKeepAliveEnabled = false, this.backPressExitEnabled = false, this.updateAccelerate = true, this.retryDownloadUntilSuccess = true, this.keepDownloadHistory = true, this.autoFollowOnCollect = false, this.autoCloudCollectOnLocalFavorite = false, this.leftHandModeEnabled = false, this.clickCoverToStartReading = false,  List<String> searchHistory = const [], this.proxySetting = const ProxySettingState(), this.dohSetting = const DohSettingState(), this.blockPrivateNetwork = false, this.searchBookmarkProbePages = 3, this.windowWidth = 1280.0, this.windowHeight = 720.0, this.windowX = 0, this.windowY = 0, this.readSetting = const ReadSettingState(), this.customExportPath = '', this.serverUrl = '', this.downloadTargetMode = DownloadTargetMode.local, this.appLockSetting = const AppLockSettingState(), this.compatibleVersion = "", this.cacheSetting = const CacheSettingState(), this.chineseConvertMode = ChineseConvertMode.off, this.bookshelfSetting = const BookshelfSettingState(), this.eInkSetting = const EInkSettingState(), this.comicDetailSetting = const ComicDetailSettingState()}): _settingUpdatedAt = settingUpdatedAt,_maskedKeywords = maskedKeywords,_maskedCommentKeywords = maskedCommentKeywords,_searchHistory = searchHistory;
  factory _GlobalSettingState.fromJson(Map<String, dynamic> json) => _$GlobalSettingStateFromJson(json);

@override@JsonKey() final  bool dynamicColor;
@override@JsonKey() final  ThemeMode themeMode;
@override@JsonKey() final  bool isAMOLED;
@override@JsonKey()@ColorConverter() final  Color seedColor;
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
@override@JsonKey() final  bool enableMemoryDebug;
@override@JsonKey() final  bool blockRustHttpRequests;
@override@JsonKey() final  String logAddress;
@override@JsonKey() final  bool forceEnableImpeller;
@override@JsonKey() final  bool androidKeepAliveEnabled;
@override@JsonKey() final  bool iosBackgroundKeepAliveEnabled;
@override@JsonKey() final  bool backPressExitEnabled;
@override@JsonKey() final  bool updateAccelerate;
@override@JsonKey() final  bool retryDownloadUntilSuccess;
@override@JsonKey() final  bool keepDownloadHistory;
@override@JsonKey() final  bool autoFollowOnCollect;
@override@JsonKey() final  bool autoCloudCollectOnLocalFavorite;
@override@JsonKey() final  bool leftHandModeEnabled;
@override@JsonKey() final  bool clickCoverToStartReading;
 final  List<String> _searchHistory;
@override@JsonKey() List<String> get searchHistory {
  if (_searchHistory is EqualUnmodifiableListView) return _searchHistory;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_searchHistory);
}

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
@override@JsonKey() final  AppLockSettingState appLockSetting;
@override@JsonKey() final  String compatibleVersion;
@override@JsonKey() final  CacheSettingState cacheSetting;
@override@JsonKey() final  ChineseConvertMode chineseConvertMode;
@override@JsonKey() final  BookshelfSettingState bookshelfSetting;
@override@JsonKey() final  EInkSettingState eInkSetting;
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
    ..add(DiagnosticsProperty('dynamicColor', dynamicColor))..add(DiagnosticsProperty('themeMode', themeMode))..add(DiagnosticsProperty('isAMOLED', isAMOLED))..add(DiagnosticsProperty('seedColor', seedColor))..add(DiagnosticsProperty('themeInitState', themeInitState))..add(DiagnosticsProperty('locale', locale))..add(DiagnosticsProperty('localeFollowsSystem', localeFollowsSystem))..add(DiagnosticsProperty('welcomePageNum', welcomePageNum))..add(DiagnosticsProperty('showPluginHome', showPluginHome))..add(DiagnosticsProperty('showPluginCloudFavorite', showPluginCloudFavorite))..add(DiagnosticsProperty('useLegacyNavigationBar', useLegacyNavigationBar))..add(DiagnosticsProperty('showSearchBookmark', showSearchBookmark))..add(DiagnosticsProperty('showSearchSubscription', showSearchSubscription))..add(DiagnosticsProperty('showScrollbar', showScrollbar))..add(DiagnosticsProperty('alwaysShowScrollbar', alwaysShowScrollbar))..add(DiagnosticsProperty('settingUpdatedAt', settingUpdatedAt))..add(DiagnosticsProperty('syncSetting', syncSetting))..add(DiagnosticsProperty('maskedKeywords', maskedKeywords))..add(DiagnosticsProperty('maskedCommentKeywords', maskedCommentKeywords))..add(DiagnosticsProperty('socks5ProxyEnabled', socks5ProxyEnabled))..add(DiagnosticsProperty('socks5Proxy', socks5Proxy))..add(DiagnosticsProperty('needCleanCache', needCleanCache))..add(DiagnosticsProperty('comicChoice', comicChoice))..add(DiagnosticsProperty('disableBika', disableBika))..add(DiagnosticsProperty('enableMemoryDebug', enableMemoryDebug))..add(DiagnosticsProperty('blockRustHttpRequests', blockRustHttpRequests))..add(DiagnosticsProperty('logAddress', logAddress))..add(DiagnosticsProperty('forceEnableImpeller', forceEnableImpeller))..add(DiagnosticsProperty('androidKeepAliveEnabled', androidKeepAliveEnabled))..add(DiagnosticsProperty('iosBackgroundKeepAliveEnabled', iosBackgroundKeepAliveEnabled))..add(DiagnosticsProperty('backPressExitEnabled', backPressExitEnabled))..add(DiagnosticsProperty('updateAccelerate', updateAccelerate))..add(DiagnosticsProperty('retryDownloadUntilSuccess', retryDownloadUntilSuccess))..add(DiagnosticsProperty('keepDownloadHistory', keepDownloadHistory))..add(DiagnosticsProperty('autoFollowOnCollect', autoFollowOnCollect))..add(DiagnosticsProperty('autoCloudCollectOnLocalFavorite', autoCloudCollectOnLocalFavorite))..add(DiagnosticsProperty('leftHandModeEnabled', leftHandModeEnabled))..add(DiagnosticsProperty('clickCoverToStartReading', clickCoverToStartReading))..add(DiagnosticsProperty('searchHistory', searchHistory))..add(DiagnosticsProperty('proxySetting', proxySetting))..add(DiagnosticsProperty('dohSetting', dohSetting))..add(DiagnosticsProperty('blockPrivateNetwork', blockPrivateNetwork))..add(DiagnosticsProperty('searchBookmarkProbePages', searchBookmarkProbePages))..add(DiagnosticsProperty('windowWidth', windowWidth))..add(DiagnosticsProperty('windowHeight', windowHeight))..add(DiagnosticsProperty('windowX', windowX))..add(DiagnosticsProperty('windowY', windowY))..add(DiagnosticsProperty('readSetting', readSetting))..add(DiagnosticsProperty('customExportPath', customExportPath))..add(DiagnosticsProperty('serverUrl', serverUrl))..add(DiagnosticsProperty('downloadTargetMode', downloadTargetMode))..add(DiagnosticsProperty('appLockSetting', appLockSetting))..add(DiagnosticsProperty('compatibleVersion', compatibleVersion))..add(DiagnosticsProperty('cacheSetting', cacheSetting))..add(DiagnosticsProperty('chineseConvertMode', chineseConvertMode))..add(DiagnosticsProperty('bookshelfSetting', bookshelfSetting))..add(DiagnosticsProperty('eInkSetting', eInkSetting))..add(DiagnosticsProperty('comicDetailSetting', comicDetailSetting));
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _GlobalSettingState&&(identical(other.dynamicColor, dynamicColor) || other.dynamicColor == dynamicColor)&&(identical(other.themeMode, themeMode) || other.themeMode == themeMode)&&(identical(other.isAMOLED, isAMOLED) || other.isAMOLED == isAMOLED)&&(identical(other.seedColor, seedColor) || other.seedColor == seedColor)&&(identical(other.themeInitState, themeInitState) || other.themeInitState == themeInitState)&&(identical(other.locale, locale) || other.locale == locale)&&(identical(other.localeFollowsSystem, localeFollowsSystem) || other.localeFollowsSystem == localeFollowsSystem)&&(identical(other.welcomePageNum, welcomePageNum) || other.welcomePageNum == welcomePageNum)&&(identical(other.showPluginHome, showPluginHome) || other.showPluginHome == showPluginHome)&&(identical(other.showPluginCloudFavorite, showPluginCloudFavorite) || other.showPluginCloudFavorite == showPluginCloudFavorite)&&(identical(other.useLegacyNavigationBar, useLegacyNavigationBar) || other.useLegacyNavigationBar == useLegacyNavigationBar)&&(identical(other.showSearchBookmark, showSearchBookmark) || other.showSearchBookmark == showSearchBookmark)&&(identical(other.showSearchSubscription, showSearchSubscription) || other.showSearchSubscription == showSearchSubscription)&&(identical(other.showScrollbar, showScrollbar) || other.showScrollbar == showScrollbar)&&(identical(other.alwaysShowScrollbar, alwaysShowScrollbar) || other.alwaysShowScrollbar == alwaysShowScrollbar)&&const DeepCollectionEquality().equals(other.settingUpdatedAt, _settingUpdatedAt)&&(identical(other.syncSetting, syncSetting) || other.syncSetting == syncSetting)&&const DeepCollectionEquality().equals(other.maskedKeywords, _maskedKeywords)&&const DeepCollectionEquality().equals(other.maskedCommentKeywords, _maskedCommentKeywords)&&(identical(other.socks5ProxyEnabled, socks5ProxyEnabled) || other.socks5ProxyEnabled == socks5ProxyEnabled)&&(identical(other.socks5Proxy, socks5Proxy) || other.socks5Proxy == socks5Proxy)&&(identical(other.needCleanCache, needCleanCache) || other.needCleanCache == needCleanCache)&&(identical(other.comicChoice, comicChoice) || other.comicChoice == comicChoice)&&(identical(other.disableBika, disableBika) || other.disableBika == disableBika)&&(identical(other.enableMemoryDebug, enableMemoryDebug) || other.enableMemoryDebug == enableMemoryDebug)&&(identical(other.blockRustHttpRequests, blockRustHttpRequests) || other.blockRustHttpRequests == blockRustHttpRequests)&&(identical(other.logAddress, logAddress) || other.logAddress == logAddress)&&(identical(other.forceEnableImpeller, forceEnableImpeller) || other.forceEnableImpeller == forceEnableImpeller)&&(identical(other.androidKeepAliveEnabled, androidKeepAliveEnabled) || other.androidKeepAliveEnabled == androidKeepAliveEnabled)&&(identical(other.iosBackgroundKeepAliveEnabled, iosBackgroundKeepAliveEnabled) || other.iosBackgroundKeepAliveEnabled == iosBackgroundKeepAliveEnabled)&&(identical(other.backPressExitEnabled, backPressExitEnabled) || other.backPressExitEnabled == backPressExitEnabled)&&(identical(other.updateAccelerate, updateAccelerate) || other.updateAccelerate == updateAccelerate)&&(identical(other.retryDownloadUntilSuccess, retryDownloadUntilSuccess) || other.retryDownloadUntilSuccess == retryDownloadUntilSuccess)&&(identical(other.keepDownloadHistory, keepDownloadHistory) || other.keepDownloadHistory == keepDownloadHistory)&&(identical(other.autoFollowOnCollect, autoFollowOnCollect) || other.autoFollowOnCollect == autoFollowOnCollect)&&(identical(other.autoCloudCollectOnLocalFavorite, autoCloudCollectOnLocalFavorite) || other.autoCloudCollectOnLocalFavorite == autoCloudCollectOnLocalFavorite)&&(identical(other.leftHandModeEnabled, leftHandModeEnabled) || other.leftHandModeEnabled == leftHandModeEnabled)&&(identical(other.clickCoverToStartReading, clickCoverToStartReading) || other.clickCoverToStartReading == clickCoverToStartReading)&&const DeepCollectionEquality().equals(other.searchHistory, _searchHistory)&&(identical(other.proxySetting, proxySetting) || other.proxySetting == proxySetting)&&(identical(other.dohSetting, dohSetting) || other.dohSetting == dohSetting)&&(identical(other.blockPrivateNetwork, blockPrivateNetwork) || other.blockPrivateNetwork == blockPrivateNetwork)&&(identical(other.searchBookmarkProbePages, searchBookmarkProbePages) || other.searchBookmarkProbePages == searchBookmarkProbePages)&&(identical(other.windowWidth, windowWidth) || other.windowWidth == windowWidth)&&(identical(other.windowHeight, windowHeight) || other.windowHeight == windowHeight)&&(identical(other.windowX, windowX) || other.windowX == windowX)&&(identical(other.windowY, windowY) || other.windowY == windowY)&&(identical(other.readSetting, readSetting) || other.readSetting == readSetting)&&(identical(other.customExportPath, customExportPath) || other.customExportPath == customExportPath)&&(identical(other.serverUrl, serverUrl) || other.serverUrl == serverUrl)&&(identical(other.downloadTargetMode, downloadTargetMode) || other.downloadTargetMode == downloadTargetMode)&&(identical(other.appLockSetting, appLockSetting) || other.appLockSetting == appLockSetting)&&(identical(other.compatibleVersion, compatibleVersion) || other.compatibleVersion == compatibleVersion)&&(identical(other.cacheSetting, cacheSetting) || other.cacheSetting == cacheSetting)&&(identical(other.chineseConvertMode, chineseConvertMode) || other.chineseConvertMode == chineseConvertMode)&&(identical(other.bookshelfSetting, bookshelfSetting) || other.bookshelfSetting == bookshelfSetting)&&(identical(other.eInkSetting, eInkSetting) || other.eInkSetting == eInkSetting)&&(identical(other.comicDetailSetting, comicDetailSetting) || other.comicDetailSetting == comicDetailSetting));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hashAll([runtimeType,dynamicColor,themeMode,isAMOLED,seedColor,themeInitState,locale,localeFollowsSystem,welcomePageNum,showPluginHome,showPluginCloudFavorite,useLegacyNavigationBar,showSearchBookmark,showSearchSubscription,showScrollbar,alwaysShowScrollbar,const DeepCollectionEquality().hash(_settingUpdatedAt),syncSetting,const DeepCollectionEquality().hash(_maskedKeywords),const DeepCollectionEquality().hash(_maskedCommentKeywords),socks5ProxyEnabled,socks5Proxy,needCleanCache,comicChoice,disableBika,enableMemoryDebug,blockRustHttpRequests,logAddress,forceEnableImpeller,androidKeepAliveEnabled,iosBackgroundKeepAliveEnabled,backPressExitEnabled,updateAccelerate,retryDownloadUntilSuccess,keepDownloadHistory,autoFollowOnCollect,autoCloudCollectOnLocalFavorite,leftHandModeEnabled,clickCoverToStartReading,const DeepCollectionEquality().hash(_searchHistory),proxySetting,dohSetting,blockPrivateNetwork,searchBookmarkProbePages,windowWidth,windowHeight,windowX,windowY,readSetting,customExportPath,serverUrl,downloadTargetMode,appLockSetting,compatibleVersion,cacheSetting,chineseConvertMode,bookshelfSetting,eInkSetting,comicDetailSetting]);
}

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
    return 'GlobalSettingState(dynamicColor: $dynamicColor, themeMode: $themeMode, isAMOLED: $isAMOLED, seedColor: $seedColor, themeInitState: $themeInitState, locale: $locale, localeFollowsSystem: $localeFollowsSystem, welcomePageNum: $welcomePageNum, showPluginHome: $showPluginHome, showPluginCloudFavorite: $showPluginCloudFavorite, useLegacyNavigationBar: $useLegacyNavigationBar, showSearchBookmark: $showSearchBookmark, showSearchSubscription: $showSearchSubscription, showScrollbar: $showScrollbar, alwaysShowScrollbar: $alwaysShowScrollbar, settingUpdatedAt: $settingUpdatedAt, syncSetting: $syncSetting, maskedKeywords: $maskedKeywords, maskedCommentKeywords: $maskedCommentKeywords, socks5ProxyEnabled: $socks5ProxyEnabled, socks5Proxy: $socks5Proxy, needCleanCache: $needCleanCache, comicChoice: $comicChoice, disableBika: $disableBika, enableMemoryDebug: $enableMemoryDebug, blockRustHttpRequests: $blockRustHttpRequests, logAddress: $logAddress, forceEnableImpeller: $forceEnableImpeller, androidKeepAliveEnabled: $androidKeepAliveEnabled, iosBackgroundKeepAliveEnabled: $iosBackgroundKeepAliveEnabled, backPressExitEnabled: $backPressExitEnabled, updateAccelerate: $updateAccelerate, retryDownloadUntilSuccess: $retryDownloadUntilSuccess, keepDownloadHistory: $keepDownloadHistory, autoFollowOnCollect: $autoFollowOnCollect, autoCloudCollectOnLocalFavorite: $autoCloudCollectOnLocalFavorite, leftHandModeEnabled: $leftHandModeEnabled, clickCoverToStartReading: $clickCoverToStartReading, searchHistory: $searchHistory, proxySetting: $proxySetting, dohSetting: $dohSetting, blockPrivateNetwork: $blockPrivateNetwork, searchBookmarkProbePages: $searchBookmarkProbePages, windowWidth: $windowWidth, windowHeight: $windowHeight, windowX: $windowX, windowY: $windowY, readSetting: $readSetting, customExportPath: $customExportPath, serverUrl: $serverUrl, downloadTargetMode: $downloadTargetMode, appLockSetting: $appLockSetting, compatibleVersion: $compatibleVersion, cacheSetting: $cacheSetting, chineseConvertMode: $chineseConvertMode, bookshelfSetting: $bookshelfSetting, eInkSetting: $eInkSetting, comicDetailSetting: $comicDetailSetting)';
}


}

/// @nodoc
abstract mixin class _$GlobalSettingStateCopyWith<$Res> implements $GlobalSettingStateCopyWith<$Res> {
  factory _$GlobalSettingStateCopyWith(_GlobalSettingState value, $Res Function(_GlobalSettingState) _then) = __$GlobalSettingStateCopyWithImpl;
@override @useResult
$Res call({
 bool dynamicColor, ThemeMode themeMode, bool isAMOLED,@ColorConverter() Color seedColor, int themeInitState,@LocaleConverter() Locale locale, bool localeFollowsSystem, int welcomePageNum, bool showPluginHome, bool showPluginCloudFavorite, bool useLegacyNavigationBar, bool showSearchBookmark, bool showSearchSubscription, bool? showScrollbar, bool alwaysShowScrollbar, Map<String, int> settingUpdatedAt, SyncSettingState syncSetting, List<String> maskedKeywords, List<String> maskedCommentKeywords, bool socks5ProxyEnabled, String socks5Proxy, bool needCleanCache, int comicChoice, bool disableBika, bool enableMemoryDebug, bool blockRustHttpRequests, String logAddress, bool forceEnableImpeller, bool androidKeepAliveEnabled, bool iosBackgroundKeepAliveEnabled, bool backPressExitEnabled, bool updateAccelerate, bool retryDownloadUntilSuccess, bool keepDownloadHistory, bool autoFollowOnCollect, bool autoCloudCollectOnLocalFavorite, bool leftHandModeEnabled, bool clickCoverToStartReading, List<String> searchHistory, ProxySettingState proxySetting, DohSettingState dohSetting, bool blockPrivateNetwork, int searchBookmarkProbePages, double windowWidth, double windowHeight, double windowX, double windowY, ReadSettingState readSetting, String customExportPath, String serverUrl, DownloadTargetMode downloadTargetMode, AppLockSettingState appLockSetting, String compatibleVersion, CacheSettingState cacheSetting, ChineseConvertMode chineseConvertMode, BookshelfSettingState bookshelfSetting, EInkSettingState eInkSetting, ComicDetailSettingState comicDetailSetting
});


@override $SyncSettingStateCopyWith<$Res> get syncSetting;@override $ProxySettingStateCopyWith<$Res> get proxySetting;@override $DohSettingStateCopyWith<$Res> get dohSetting;@override $ReadSettingStateCopyWith<$Res> get readSetting;@override $AppLockSettingStateCopyWith<$Res> get appLockSetting;@override $CacheSettingStateCopyWith<$Res> get cacheSetting;@override $BookshelfSettingStateCopyWith<$Res> get bookshelfSetting;@override $EInkSettingStateCopyWith<$Res> get eInkSetting;@override $ComicDetailSettingStateCopyWith<$Res> get comicDetailSetting;

}
/// @nodoc
class __$GlobalSettingStateCopyWithImpl<$Res>
    implements _$GlobalSettingStateCopyWith<$Res> {
  __$GlobalSettingStateCopyWithImpl(this._self, this._then);

  final _GlobalSettingState _self;
  final $Res Function(_GlobalSettingState) _then;

/// Create a copy of GlobalSettingState
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? dynamicColor = null,Object? themeMode = null,Object? isAMOLED = null,Object? seedColor = null,Object? themeInitState = null,Object? locale = null,Object? localeFollowsSystem = null,Object? welcomePageNum = null,Object? showPluginHome = null,Object? showPluginCloudFavorite = null,Object? useLegacyNavigationBar = null,Object? showSearchBookmark = null,Object? showSearchSubscription = null,Object? showScrollbar = freezed,Object? alwaysShowScrollbar = null,Object? settingUpdatedAt = null,Object? syncSetting = null,Object? maskedKeywords = null,Object? maskedCommentKeywords = null,Object? socks5ProxyEnabled = null,Object? socks5Proxy = null,Object? needCleanCache = null,Object? comicChoice = null,Object? disableBika = null,Object? enableMemoryDebug = null,Object? blockRustHttpRequests = null,Object? logAddress = null,Object? forceEnableImpeller = null,Object? androidKeepAliveEnabled = null,Object? iosBackgroundKeepAliveEnabled = null,Object? backPressExitEnabled = null,Object? updateAccelerate = null,Object? retryDownloadUntilSuccess = null,Object? keepDownloadHistory = null,Object? autoFollowOnCollect = null,Object? autoCloudCollectOnLocalFavorite = null,Object? leftHandModeEnabled = null,Object? clickCoverToStartReading = null,Object? searchHistory = null,Object? proxySetting = null,Object? dohSetting = null,Object? blockPrivateNetwork = null,Object? searchBookmarkProbePages = null,Object? windowWidth = null,Object? windowHeight = null,Object? windowX = null,Object? windowY = null,Object? readSetting = null,Object? customExportPath = null,Object? serverUrl = null,Object? downloadTargetMode = null,Object? appLockSetting = null,Object? compatibleVersion = null,Object? cacheSetting = null,Object? chineseConvertMode = null,Object? bookshelfSetting = null,Object? eInkSetting = null,Object? comicDetailSetting = null,}) {
  return _then(_GlobalSettingState(
dynamicColor: null == dynamicColor ? _self.dynamicColor : dynamicColor // ignore: cast_nullable_to_non_nullable
as bool,themeMode: null == themeMode ? _self.themeMode : themeMode // ignore: cast_nullable_to_non_nullable
as ThemeMode,isAMOLED: null == isAMOLED ? _self.isAMOLED : isAMOLED // ignore: cast_nullable_to_non_nullable
as bool,seedColor: null == seedColor ? _self.seedColor : seedColor // ignore: cast_nullable_to_non_nullable
as Color,themeInitState: null == themeInitState ? _self.themeInitState : themeInitState // ignore: cast_nullable_to_non_nullable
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
as bool,enableMemoryDebug: null == enableMemoryDebug ? _self.enableMemoryDebug : enableMemoryDebug // ignore: cast_nullable_to_non_nullable
as bool,blockRustHttpRequests: null == blockRustHttpRequests ? _self.blockRustHttpRequests : blockRustHttpRequests // ignore: cast_nullable_to_non_nullable
as bool,logAddress: null == logAddress ? _self.logAddress : logAddress // ignore: cast_nullable_to_non_nullable
as String,forceEnableImpeller: null == forceEnableImpeller ? _self.forceEnableImpeller : forceEnableImpeller // ignore: cast_nullable_to_non_nullable
as bool,androidKeepAliveEnabled: null == androidKeepAliveEnabled ? _self.androidKeepAliveEnabled : androidKeepAliveEnabled // ignore: cast_nullable_to_non_nullable
as bool,iosBackgroundKeepAliveEnabled: null == iosBackgroundKeepAliveEnabled ? _self.iosBackgroundKeepAliveEnabled : iosBackgroundKeepAliveEnabled // ignore: cast_nullable_to_non_nullable
as bool,backPressExitEnabled: null == backPressExitEnabled ? _self.backPressExitEnabled : backPressExitEnabled // ignore: cast_nullable_to_non_nullable
as bool,updateAccelerate: null == updateAccelerate ? _self.updateAccelerate : updateAccelerate // ignore: cast_nullable_to_non_nullable
as bool,retryDownloadUntilSuccess: null == retryDownloadUntilSuccess ? _self.retryDownloadUntilSuccess : retryDownloadUntilSuccess // ignore: cast_nullable_to_non_nullable
as bool,keepDownloadHistory: null == keepDownloadHistory ? _self.keepDownloadHistory : keepDownloadHistory // ignore: cast_nullable_to_non_nullable
as bool,autoFollowOnCollect: null == autoFollowOnCollect ? _self.autoFollowOnCollect : autoFollowOnCollect // ignore: cast_nullable_to_non_nullable
as bool,autoCloudCollectOnLocalFavorite: null == autoCloudCollectOnLocalFavorite ? _self.autoCloudCollectOnLocalFavorite : autoCloudCollectOnLocalFavorite // ignore: cast_nullable_to_non_nullable
as bool,leftHandModeEnabled: null == leftHandModeEnabled ? _self.leftHandModeEnabled : leftHandModeEnabled // ignore: cast_nullable_to_non_nullable
as bool,clickCoverToStartReading: null == clickCoverToStartReading ? _self.clickCoverToStartReading : clickCoverToStartReading // ignore: cast_nullable_to_non_nullable
as bool,searchHistory: null == searchHistory ? _self._searchHistory : searchHistory // ignore: cast_nullable_to_non_nullable
as List<String>,proxySetting: null == proxySetting ? _self.proxySetting : proxySetting // ignore: cast_nullable_to_non_nullable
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
as DownloadTargetMode,appLockSetting: null == appLockSetting ? _self.appLockSetting : appLockSetting // ignore: cast_nullable_to_non_nullable
as AppLockSettingState,compatibleVersion: null == compatibleVersion ? _self.compatibleVersion : compatibleVersion // ignore: cast_nullable_to_non_nullable
as String,cacheSetting: null == cacheSetting ? _self.cacheSetting : cacheSetting // ignore: cast_nullable_to_non_nullable
as CacheSettingState,chineseConvertMode: null == chineseConvertMode ? _self.chineseConvertMode : chineseConvertMode // ignore: cast_nullable_to_non_nullable
as ChineseConvertMode,bookshelfSetting: null == bookshelfSetting ? _self.bookshelfSetting : bookshelfSetting // ignore: cast_nullable_to_non_nullable
as BookshelfSettingState,eInkSetting: null == eInkSetting ? _self.eInkSetting : eInkSetting // ignore: cast_nullable_to_non_nullable
as EInkSettingState,comicDetailSetting: null == comicDetailSetting ? _self.comicDetailSetting : comicDetailSetting // ignore: cast_nullable_to_non_nullable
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
$EInkSettingStateCopyWith<$Res> get eInkSetting {
  
  return $EInkSettingStateCopyWith<$Res>(_self.eInkSetting, (value) {
    return _then(_self.copyWith(eInkSetting: value));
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

 bool get autoCleanCache; int get cacheSizeLimit;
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
    ..add(DiagnosticsProperty('autoCleanCache', _this.autoCleanCache))..add(DiagnosticsProperty('cacheSizeLimit', _this.cacheSizeLimit));
}

@override
bool operator ==(Object other) {
  final _this = this as CacheSettingState;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is CacheSettingState&&(identical(other.autoCleanCache, _this.autoCleanCache) || other.autoCleanCache == _this.autoCleanCache)&&(identical(other.cacheSizeLimit, _this.cacheSizeLimit) || other.cacheSizeLimit == _this.cacheSizeLimit));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as CacheSettingState;
  return Object.hash(runtimeType,_this.autoCleanCache,_this.cacheSizeLimit);
}

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
  final _this = this as CacheSettingState;
  return 'CacheSettingState(autoCleanCache: ${_this.autoCleanCache}, cacheSizeLimit: ${_this.cacheSizeLimit})';
}


}

/// @nodoc
abstract mixin class $CacheSettingStateCopyWith<$Res>  {
  factory $CacheSettingStateCopyWith(CacheSettingState value, $Res Function(CacheSettingState) _then) = _$CacheSettingStateCopyWithImpl;
@useResult
$Res call({
 bool autoCleanCache, int cacheSizeLimit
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
@pragma('vm:prefer-inline') @override $Res call({Object? autoCleanCache = null,Object? cacheSizeLimit = null,}) {
  return _then(CacheSettingState(
autoCleanCache: null == autoCleanCache ? _self.autoCleanCache : autoCleanCache // ignore: cast_nullable_to_non_nullable
as bool,cacheSizeLimit: null == cacheSizeLimit ? _self.cacheSizeLimit : cacheSizeLimit // ignore: cast_nullable_to_non_nullable
as int,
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( bool autoCleanCache,  int cacheSizeLimit)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _CacheSettingState() when $default != null:
return $default(_that.autoCleanCache,_that.cacheSizeLimit);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( bool autoCleanCache,  int cacheSizeLimit)  $default,) {final _that = this;
switch (_that) {
case _CacheSettingState():
return $default(_that.autoCleanCache,_that.cacheSizeLimit);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( bool autoCleanCache,  int cacheSizeLimit)?  $default,) {final _that = this;
switch (_that) {
case _CacheSettingState() when $default != null:
return $default(_that.autoCleanCache,_that.cacheSizeLimit);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _CacheSettingState with DiagnosticableTreeMixin implements CacheSettingState {
  const _CacheSettingState({this.autoCleanCache = true, this.cacheSizeLimit = 1073741824});
  factory _CacheSettingState.fromJson(Map<String, dynamic> json) => _$CacheSettingStateFromJson(json);

@override@JsonKey() final  bool autoCleanCache;
@override@JsonKey() final  int cacheSizeLimit;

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
    ..add(DiagnosticsProperty('autoCleanCache', autoCleanCache))..add(DiagnosticsProperty('cacheSizeLimit', cacheSizeLimit));
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _CacheSettingState&&(identical(other.autoCleanCache, autoCleanCache) || other.autoCleanCache == autoCleanCache)&&(identical(other.cacheSizeLimit, cacheSizeLimit) || other.cacheSizeLimit == cacheSizeLimit));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,autoCleanCache,cacheSizeLimit);
}

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
    return 'CacheSettingState(autoCleanCache: $autoCleanCache, cacheSizeLimit: $cacheSizeLimit)';
}


}

/// @nodoc
abstract mixin class _$CacheSettingStateCopyWith<$Res> implements $CacheSettingStateCopyWith<$Res> {
  factory _$CacheSettingStateCopyWith(_CacheSettingState value, $Res Function(_CacheSettingState) _then) = __$CacheSettingStateCopyWithImpl;
@override @useResult
$Res call({
 bool autoCleanCache, int cacheSizeLimit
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
@override @pragma('vm:prefer-inline') $Res call({Object? autoCleanCache = null,Object? cacheSizeLimit = null,}) {
  return _then(_CacheSettingState(
autoCleanCache: null == autoCleanCache ? _self.autoCleanCache : autoCleanCache // ignore: cast_nullable_to_non_nullable
as bool,cacheSizeLimit: null == cacheSizeLimit ? _self.cacheSizeLimit : cacheSizeLimit // ignore: cast_nullable_to_non_nullable
as int,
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
mixin _$ReadSettingState implements DiagnosticableTreeMixin {

 bool get noAnimation; bool get comicReadTopContainer; int get readMode; ReaderTapPageTurnMode get tapPageTurnMode; bool get tapPageTurnInWebtoon; bool get reverseHorizontalPageTurn; ReaderBackgroundMode get readerBackgroundMode; bool get readFilterEnabled; int get readFilterOpacityPercent; bool get einkOptimization; int get einkDelayMs; bool get autoScroll; bool get autoScrollHidePauseButton; bool get autoScrollSmooth; int get autoScrollColumnIntervalMs; int get autoScrollPageIntervalMs; int get autoScrollColumnDistancePercent; int get preloadImageCount; int get preloadChapterCount; bool get landscapeReader; bool get showStatusBar; bool get autoDoublePageInLandscape; bool get doublePageMode; bool get doublePageSeamless; bool get doublePageLeadingBlank; bool get sidePaddingEnabled; int get sidePaddingPercent; bool get showChapterTransitionCard; bool get volumeKeyPageTurn; int get volumeKeyPageTurnDistancePercent; bool get doubleTapZoom; bool get doubleTapOpenMenu; bool get zoomedContinuousScroll; bool get pageInfoShowPage; bool get pageInfoShowNetwork; bool get pageInfoShowBattery; bool get pageInfoShowTime; ReaderInfoVerticalPosition get pageInfoVerticalPosition; bool get pageInfoTopInStatusBar; ReaderInfoHorizontalPosition get pageInfoHorizontalPosition; int get pageInfoEdgePadding; int get pageInfoOpacityPercent; int get pageInfoFontSize; ReaderImageDecodeMode get imageDecodeMode;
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
    ..add(DiagnosticsProperty('noAnimation', _this.noAnimation))..add(DiagnosticsProperty('comicReadTopContainer', _this.comicReadTopContainer))..add(DiagnosticsProperty('readMode', _this.readMode))..add(DiagnosticsProperty('tapPageTurnMode', _this.tapPageTurnMode))..add(DiagnosticsProperty('tapPageTurnInWebtoon', _this.tapPageTurnInWebtoon))..add(DiagnosticsProperty('reverseHorizontalPageTurn', _this.reverseHorizontalPageTurn))..add(DiagnosticsProperty('readerBackgroundMode', _this.readerBackgroundMode))..add(DiagnosticsProperty('readFilterEnabled', _this.readFilterEnabled))..add(DiagnosticsProperty('readFilterOpacityPercent', _this.readFilterOpacityPercent))..add(DiagnosticsProperty('einkOptimization', _this.einkOptimization))..add(DiagnosticsProperty('einkDelayMs', _this.einkDelayMs))..add(DiagnosticsProperty('autoScroll', _this.autoScroll))..add(DiagnosticsProperty('autoScrollHidePauseButton', _this.autoScrollHidePauseButton))..add(DiagnosticsProperty('autoScrollSmooth', _this.autoScrollSmooth))..add(DiagnosticsProperty('autoScrollColumnIntervalMs', _this.autoScrollColumnIntervalMs))..add(DiagnosticsProperty('autoScrollPageIntervalMs', _this.autoScrollPageIntervalMs))..add(DiagnosticsProperty('autoScrollColumnDistancePercent', _this.autoScrollColumnDistancePercent))..add(DiagnosticsProperty('preloadImageCount', _this.preloadImageCount))..add(DiagnosticsProperty('preloadChapterCount', _this.preloadChapterCount))..add(DiagnosticsProperty('landscapeReader', _this.landscapeReader))..add(DiagnosticsProperty('showStatusBar', _this.showStatusBar))..add(DiagnosticsProperty('autoDoublePageInLandscape', _this.autoDoublePageInLandscape))..add(DiagnosticsProperty('doublePageMode', _this.doublePageMode))..add(DiagnosticsProperty('doublePageSeamless', _this.doublePageSeamless))..add(DiagnosticsProperty('doublePageLeadingBlank', _this.doublePageLeadingBlank))..add(DiagnosticsProperty('sidePaddingEnabled', _this.sidePaddingEnabled))..add(DiagnosticsProperty('sidePaddingPercent', _this.sidePaddingPercent))..add(DiagnosticsProperty('showChapterTransitionCard', _this.showChapterTransitionCard))..add(DiagnosticsProperty('volumeKeyPageTurn', _this.volumeKeyPageTurn))..add(DiagnosticsProperty('volumeKeyPageTurnDistancePercent', _this.volumeKeyPageTurnDistancePercent))..add(DiagnosticsProperty('doubleTapZoom', _this.doubleTapZoom))..add(DiagnosticsProperty('doubleTapOpenMenu', _this.doubleTapOpenMenu))..add(DiagnosticsProperty('zoomedContinuousScroll', _this.zoomedContinuousScroll))..add(DiagnosticsProperty('pageInfoShowPage', _this.pageInfoShowPage))..add(DiagnosticsProperty('pageInfoShowNetwork', _this.pageInfoShowNetwork))..add(DiagnosticsProperty('pageInfoShowBattery', _this.pageInfoShowBattery))..add(DiagnosticsProperty('pageInfoShowTime', _this.pageInfoShowTime))..add(DiagnosticsProperty('pageInfoVerticalPosition', _this.pageInfoVerticalPosition))..add(DiagnosticsProperty('pageInfoTopInStatusBar', _this.pageInfoTopInStatusBar))..add(DiagnosticsProperty('pageInfoHorizontalPosition', _this.pageInfoHorizontalPosition))..add(DiagnosticsProperty('pageInfoEdgePadding', _this.pageInfoEdgePadding))..add(DiagnosticsProperty('pageInfoOpacityPercent', _this.pageInfoOpacityPercent))..add(DiagnosticsProperty('pageInfoFontSize', _this.pageInfoFontSize))..add(DiagnosticsProperty('imageDecodeMode', _this.imageDecodeMode));
}

@override
bool operator ==(Object other) {
  final _this = this as ReadSettingState;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ReadSettingState&&(identical(other.noAnimation, _this.noAnimation) || other.noAnimation == _this.noAnimation)&&(identical(other.comicReadTopContainer, _this.comicReadTopContainer) || other.comicReadTopContainer == _this.comicReadTopContainer)&&(identical(other.readMode, _this.readMode) || other.readMode == _this.readMode)&&(identical(other.tapPageTurnMode, _this.tapPageTurnMode) || other.tapPageTurnMode == _this.tapPageTurnMode)&&(identical(other.tapPageTurnInWebtoon, _this.tapPageTurnInWebtoon) || other.tapPageTurnInWebtoon == _this.tapPageTurnInWebtoon)&&(identical(other.reverseHorizontalPageTurn, _this.reverseHorizontalPageTurn) || other.reverseHorizontalPageTurn == _this.reverseHorizontalPageTurn)&&(identical(other.readerBackgroundMode, _this.readerBackgroundMode) || other.readerBackgroundMode == _this.readerBackgroundMode)&&(identical(other.readFilterEnabled, _this.readFilterEnabled) || other.readFilterEnabled == _this.readFilterEnabled)&&(identical(other.readFilterOpacityPercent, _this.readFilterOpacityPercent) || other.readFilterOpacityPercent == _this.readFilterOpacityPercent)&&(identical(other.einkOptimization, _this.einkOptimization) || other.einkOptimization == _this.einkOptimization)&&(identical(other.einkDelayMs, _this.einkDelayMs) || other.einkDelayMs == _this.einkDelayMs)&&(identical(other.autoScroll, _this.autoScroll) || other.autoScroll == _this.autoScroll)&&(identical(other.autoScrollHidePauseButton, _this.autoScrollHidePauseButton) || other.autoScrollHidePauseButton == _this.autoScrollHidePauseButton)&&(identical(other.autoScrollSmooth, _this.autoScrollSmooth) || other.autoScrollSmooth == _this.autoScrollSmooth)&&(identical(other.autoScrollColumnIntervalMs, _this.autoScrollColumnIntervalMs) || other.autoScrollColumnIntervalMs == _this.autoScrollColumnIntervalMs)&&(identical(other.autoScrollPageIntervalMs, _this.autoScrollPageIntervalMs) || other.autoScrollPageIntervalMs == _this.autoScrollPageIntervalMs)&&(identical(other.autoScrollColumnDistancePercent, _this.autoScrollColumnDistancePercent) || other.autoScrollColumnDistancePercent == _this.autoScrollColumnDistancePercent)&&(identical(other.preloadImageCount, _this.preloadImageCount) || other.preloadImageCount == _this.preloadImageCount)&&(identical(other.preloadChapterCount, _this.preloadChapterCount) || other.preloadChapterCount == _this.preloadChapterCount)&&(identical(other.landscapeReader, _this.landscapeReader) || other.landscapeReader == _this.landscapeReader)&&(identical(other.showStatusBar, _this.showStatusBar) || other.showStatusBar == _this.showStatusBar)&&(identical(other.autoDoublePageInLandscape, _this.autoDoublePageInLandscape) || other.autoDoublePageInLandscape == _this.autoDoublePageInLandscape)&&(identical(other.doublePageMode, _this.doublePageMode) || other.doublePageMode == _this.doublePageMode)&&(identical(other.doublePageSeamless, _this.doublePageSeamless) || other.doublePageSeamless == _this.doublePageSeamless)&&(identical(other.doublePageLeadingBlank, _this.doublePageLeadingBlank) || other.doublePageLeadingBlank == _this.doublePageLeadingBlank)&&(identical(other.sidePaddingEnabled, _this.sidePaddingEnabled) || other.sidePaddingEnabled == _this.sidePaddingEnabled)&&(identical(other.sidePaddingPercent, _this.sidePaddingPercent) || other.sidePaddingPercent == _this.sidePaddingPercent)&&(identical(other.showChapterTransitionCard, _this.showChapterTransitionCard) || other.showChapterTransitionCard == _this.showChapterTransitionCard)&&(identical(other.volumeKeyPageTurn, _this.volumeKeyPageTurn) || other.volumeKeyPageTurn == _this.volumeKeyPageTurn)&&(identical(other.volumeKeyPageTurnDistancePercent, _this.volumeKeyPageTurnDistancePercent) || other.volumeKeyPageTurnDistancePercent == _this.volumeKeyPageTurnDistancePercent)&&(identical(other.doubleTapZoom, _this.doubleTapZoom) || other.doubleTapZoom == _this.doubleTapZoom)&&(identical(other.doubleTapOpenMenu, _this.doubleTapOpenMenu) || other.doubleTapOpenMenu == _this.doubleTapOpenMenu)&&(identical(other.zoomedContinuousScroll, _this.zoomedContinuousScroll) || other.zoomedContinuousScroll == _this.zoomedContinuousScroll)&&(identical(other.pageInfoShowPage, _this.pageInfoShowPage) || other.pageInfoShowPage == _this.pageInfoShowPage)&&(identical(other.pageInfoShowNetwork, _this.pageInfoShowNetwork) || other.pageInfoShowNetwork == _this.pageInfoShowNetwork)&&(identical(other.pageInfoShowBattery, _this.pageInfoShowBattery) || other.pageInfoShowBattery == _this.pageInfoShowBattery)&&(identical(other.pageInfoShowTime, _this.pageInfoShowTime) || other.pageInfoShowTime == _this.pageInfoShowTime)&&(identical(other.pageInfoVerticalPosition, _this.pageInfoVerticalPosition) || other.pageInfoVerticalPosition == _this.pageInfoVerticalPosition)&&(identical(other.pageInfoTopInStatusBar, _this.pageInfoTopInStatusBar) || other.pageInfoTopInStatusBar == _this.pageInfoTopInStatusBar)&&(identical(other.pageInfoHorizontalPosition, _this.pageInfoHorizontalPosition) || other.pageInfoHorizontalPosition == _this.pageInfoHorizontalPosition)&&(identical(other.pageInfoEdgePadding, _this.pageInfoEdgePadding) || other.pageInfoEdgePadding == _this.pageInfoEdgePadding)&&(identical(other.pageInfoOpacityPercent, _this.pageInfoOpacityPercent) || other.pageInfoOpacityPercent == _this.pageInfoOpacityPercent)&&(identical(other.pageInfoFontSize, _this.pageInfoFontSize) || other.pageInfoFontSize == _this.pageInfoFontSize)&&(identical(other.imageDecodeMode, _this.imageDecodeMode) || other.imageDecodeMode == _this.imageDecodeMode));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as ReadSettingState;
  return Object.hashAll([runtimeType,_this.noAnimation,_this.comicReadTopContainer,_this.readMode,_this.tapPageTurnMode,_this.tapPageTurnInWebtoon,_this.reverseHorizontalPageTurn,_this.readerBackgroundMode,_this.readFilterEnabled,_this.readFilterOpacityPercent,_this.einkOptimization,_this.einkDelayMs,_this.autoScroll,_this.autoScrollHidePauseButton,_this.autoScrollSmooth,_this.autoScrollColumnIntervalMs,_this.autoScrollPageIntervalMs,_this.autoScrollColumnDistancePercent,_this.preloadImageCount,_this.preloadChapterCount,_this.landscapeReader,_this.showStatusBar,_this.autoDoublePageInLandscape,_this.doublePageMode,_this.doublePageSeamless,_this.doublePageLeadingBlank,_this.sidePaddingEnabled,_this.sidePaddingPercent,_this.showChapterTransitionCard,_this.volumeKeyPageTurn,_this.volumeKeyPageTurnDistancePercent,_this.doubleTapZoom,_this.doubleTapOpenMenu,_this.zoomedContinuousScroll,_this.pageInfoShowPage,_this.pageInfoShowNetwork,_this.pageInfoShowBattery,_this.pageInfoShowTime,_this.pageInfoVerticalPosition,_this.pageInfoTopInStatusBar,_this.pageInfoHorizontalPosition,_this.pageInfoEdgePadding,_this.pageInfoOpacityPercent,_this.pageInfoFontSize,_this.imageDecodeMode]);
}

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
  final _this = this as ReadSettingState;
  return 'ReadSettingState(noAnimation: ${_this.noAnimation}, comicReadTopContainer: ${_this.comicReadTopContainer}, readMode: ${_this.readMode}, tapPageTurnMode: ${_this.tapPageTurnMode}, tapPageTurnInWebtoon: ${_this.tapPageTurnInWebtoon}, reverseHorizontalPageTurn: ${_this.reverseHorizontalPageTurn}, readerBackgroundMode: ${_this.readerBackgroundMode}, readFilterEnabled: ${_this.readFilterEnabled}, readFilterOpacityPercent: ${_this.readFilterOpacityPercent}, einkOptimization: ${_this.einkOptimization}, einkDelayMs: ${_this.einkDelayMs}, autoScroll: ${_this.autoScroll}, autoScrollHidePauseButton: ${_this.autoScrollHidePauseButton}, autoScrollSmooth: ${_this.autoScrollSmooth}, autoScrollColumnIntervalMs: ${_this.autoScrollColumnIntervalMs}, autoScrollPageIntervalMs: ${_this.autoScrollPageIntervalMs}, autoScrollColumnDistancePercent: ${_this.autoScrollColumnDistancePercent}, preloadImageCount: ${_this.preloadImageCount}, preloadChapterCount: ${_this.preloadChapterCount}, landscapeReader: ${_this.landscapeReader}, showStatusBar: ${_this.showStatusBar}, autoDoublePageInLandscape: ${_this.autoDoublePageInLandscape}, doublePageMode: ${_this.doublePageMode}, doublePageSeamless: ${_this.doublePageSeamless}, doublePageLeadingBlank: ${_this.doublePageLeadingBlank}, sidePaddingEnabled: ${_this.sidePaddingEnabled}, sidePaddingPercent: ${_this.sidePaddingPercent}, showChapterTransitionCard: ${_this.showChapterTransitionCard}, volumeKeyPageTurn: ${_this.volumeKeyPageTurn}, volumeKeyPageTurnDistancePercent: ${_this.volumeKeyPageTurnDistancePercent}, doubleTapZoom: ${_this.doubleTapZoom}, doubleTapOpenMenu: ${_this.doubleTapOpenMenu}, zoomedContinuousScroll: ${_this.zoomedContinuousScroll}, pageInfoShowPage: ${_this.pageInfoShowPage}, pageInfoShowNetwork: ${_this.pageInfoShowNetwork}, pageInfoShowBattery: ${_this.pageInfoShowBattery}, pageInfoShowTime: ${_this.pageInfoShowTime}, pageInfoVerticalPosition: ${_this.pageInfoVerticalPosition}, pageInfoTopInStatusBar: ${_this.pageInfoTopInStatusBar}, pageInfoHorizontalPosition: ${_this.pageInfoHorizontalPosition}, pageInfoEdgePadding: ${_this.pageInfoEdgePadding}, pageInfoOpacityPercent: ${_this.pageInfoOpacityPercent}, pageInfoFontSize: ${_this.pageInfoFontSize}, imageDecodeMode: ${_this.imageDecodeMode})';
}


}

/// @nodoc
abstract mixin class $ReadSettingStateCopyWith<$Res>  {
  factory $ReadSettingStateCopyWith(ReadSettingState value, $Res Function(ReadSettingState) _then) = _$ReadSettingStateCopyWithImpl;
@useResult
$Res call({
 bool noAnimation, bool comicReadTopContainer, int readMode, ReaderTapPageTurnMode tapPageTurnMode, bool tapPageTurnInWebtoon, bool reverseHorizontalPageTurn, ReaderBackgroundMode readerBackgroundMode, bool readFilterEnabled, int readFilterOpacityPercent, bool einkOptimization, int einkDelayMs, bool autoScroll, bool autoScrollHidePauseButton, bool autoScrollSmooth, int autoScrollColumnIntervalMs, int autoScrollPageIntervalMs, int autoScrollColumnDistancePercent, int preloadImageCount, int preloadChapterCount, bool landscapeReader, bool showStatusBar, bool autoDoublePageInLandscape, bool doublePageMode, bool doublePageSeamless, bool doublePageLeadingBlank, bool sidePaddingEnabled, int sidePaddingPercent, bool showChapterTransitionCard, bool volumeKeyPageTurn, int volumeKeyPageTurnDistancePercent, bool doubleTapZoom, bool doubleTapOpenMenu, bool zoomedContinuousScroll, bool pageInfoShowPage, bool pageInfoShowNetwork, bool pageInfoShowBattery, bool pageInfoShowTime, ReaderInfoVerticalPosition pageInfoVerticalPosition, bool pageInfoTopInStatusBar, ReaderInfoHorizontalPosition pageInfoHorizontalPosition, int pageInfoEdgePadding, int pageInfoOpacityPercent, int pageInfoFontSize, ReaderImageDecodeMode imageDecodeMode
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
@pragma('vm:prefer-inline') @override $Res call({Object? noAnimation = null,Object? comicReadTopContainer = null,Object? readMode = null,Object? tapPageTurnMode = null,Object? tapPageTurnInWebtoon = null,Object? reverseHorizontalPageTurn = null,Object? readerBackgroundMode = null,Object? readFilterEnabled = null,Object? readFilterOpacityPercent = null,Object? einkOptimization = null,Object? einkDelayMs = null,Object? autoScroll = null,Object? autoScrollHidePauseButton = null,Object? autoScrollSmooth = null,Object? autoScrollColumnIntervalMs = null,Object? autoScrollPageIntervalMs = null,Object? autoScrollColumnDistancePercent = null,Object? preloadImageCount = null,Object? preloadChapterCount = null,Object? landscapeReader = null,Object? showStatusBar = null,Object? autoDoublePageInLandscape = null,Object? doublePageMode = null,Object? doublePageSeamless = null,Object? doublePageLeadingBlank = null,Object? sidePaddingEnabled = null,Object? sidePaddingPercent = null,Object? showChapterTransitionCard = null,Object? volumeKeyPageTurn = null,Object? volumeKeyPageTurnDistancePercent = null,Object? doubleTapZoom = null,Object? doubleTapOpenMenu = null,Object? zoomedContinuousScroll = null,Object? pageInfoShowPage = null,Object? pageInfoShowNetwork = null,Object? pageInfoShowBattery = null,Object? pageInfoShowTime = null,Object? pageInfoVerticalPosition = null,Object? pageInfoTopInStatusBar = null,Object? pageInfoHorizontalPosition = null,Object? pageInfoEdgePadding = null,Object? pageInfoOpacityPercent = null,Object? pageInfoFontSize = null,Object? imageDecodeMode = null,}) {
  return _then(ReadSettingState(
noAnimation: null == noAnimation ? _self.noAnimation : noAnimation // ignore: cast_nullable_to_non_nullable
as bool,comicReadTopContainer: null == comicReadTopContainer ? _self.comicReadTopContainer : comicReadTopContainer // ignore: cast_nullable_to_non_nullable
as bool,readMode: null == readMode ? _self.readMode : readMode // ignore: cast_nullable_to_non_nullable
as int,tapPageTurnMode: null == tapPageTurnMode ? _self.tapPageTurnMode : tapPageTurnMode // ignore: cast_nullable_to_non_nullable
as ReaderTapPageTurnMode,tapPageTurnInWebtoon: null == tapPageTurnInWebtoon ? _self.tapPageTurnInWebtoon : tapPageTurnInWebtoon // ignore: cast_nullable_to_non_nullable
as bool,reverseHorizontalPageTurn: null == reverseHorizontalPageTurn ? _self.reverseHorizontalPageTurn : reverseHorizontalPageTurn // ignore: cast_nullable_to_non_nullable
as bool,readerBackgroundMode: null == readerBackgroundMode ? _self.readerBackgroundMode : readerBackgroundMode // ignore: cast_nullable_to_non_nullable
as ReaderBackgroundMode,readFilterEnabled: null == readFilterEnabled ? _self.readFilterEnabled : readFilterEnabled // ignore: cast_nullable_to_non_nullable
as bool,readFilterOpacityPercent: null == readFilterOpacityPercent ? _self.readFilterOpacityPercent : readFilterOpacityPercent // ignore: cast_nullable_to_non_nullable
as int,einkOptimization: null == einkOptimization ? _self.einkOptimization : einkOptimization // ignore: cast_nullable_to_non_nullable
as bool,einkDelayMs: null == einkDelayMs ? _self.einkDelayMs : einkDelayMs // ignore: cast_nullable_to_non_nullable
as int,autoScroll: null == autoScroll ? _self.autoScroll : autoScroll // ignore: cast_nullable_to_non_nullable
as bool,autoScrollHidePauseButton: null == autoScrollHidePauseButton ? _self.autoScrollHidePauseButton : autoScrollHidePauseButton // ignore: cast_nullable_to_non_nullable
as bool,autoScrollSmooth: null == autoScrollSmooth ? _self.autoScrollSmooth : autoScrollSmooth // ignore: cast_nullable_to_non_nullable
as bool,autoScrollColumnIntervalMs: null == autoScrollColumnIntervalMs ? _self.autoScrollColumnIntervalMs : autoScrollColumnIntervalMs // ignore: cast_nullable_to_non_nullable
as int,autoScrollPageIntervalMs: null == autoScrollPageIntervalMs ? _self.autoScrollPageIntervalMs : autoScrollPageIntervalMs // ignore: cast_nullable_to_non_nullable
as int,autoScrollColumnDistancePercent: null == autoScrollColumnDistancePercent ? _self.autoScrollColumnDistancePercent : autoScrollColumnDistancePercent // ignore: cast_nullable_to_non_nullable
as int,preloadImageCount: null == preloadImageCount ? _self.preloadImageCount : preloadImageCount // ignore: cast_nullable_to_non_nullable
as int,preloadChapterCount: null == preloadChapterCount ? _self.preloadChapterCount : preloadChapterCount // ignore: cast_nullable_to_non_nullable
as int,landscapeReader: null == landscapeReader ? _self.landscapeReader : landscapeReader // ignore: cast_nullable_to_non_nullable
as bool,showStatusBar: null == showStatusBar ? _self.showStatusBar : showStatusBar // ignore: cast_nullable_to_non_nullable
as bool,autoDoublePageInLandscape: null == autoDoublePageInLandscape ? _self.autoDoublePageInLandscape : autoDoublePageInLandscape // ignore: cast_nullable_to_non_nullable
as bool,doublePageMode: null == doublePageMode ? _self.doublePageMode : doublePageMode // ignore: cast_nullable_to_non_nullable
as bool,doublePageSeamless: null == doublePageSeamless ? _self.doublePageSeamless : doublePageSeamless // ignore: cast_nullable_to_non_nullable
as bool,doublePageLeadingBlank: null == doublePageLeadingBlank ? _self.doublePageLeadingBlank : doublePageLeadingBlank // ignore: cast_nullable_to_non_nullable
as bool,sidePaddingEnabled: null == sidePaddingEnabled ? _self.sidePaddingEnabled : sidePaddingEnabled // ignore: cast_nullable_to_non_nullable
as bool,sidePaddingPercent: null == sidePaddingPercent ? _self.sidePaddingPercent : sidePaddingPercent // ignore: cast_nullable_to_non_nullable
as int,showChapterTransitionCard: null == showChapterTransitionCard ? _self.showChapterTransitionCard : showChapterTransitionCard // ignore: cast_nullable_to_non_nullable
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
as ReaderImageDecodeMode,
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( bool noAnimation,  bool comicReadTopContainer,  int readMode,  ReaderTapPageTurnMode tapPageTurnMode,  bool tapPageTurnInWebtoon,  bool reverseHorizontalPageTurn,  ReaderBackgroundMode readerBackgroundMode,  bool readFilterEnabled,  int readFilterOpacityPercent,  bool einkOptimization,  int einkDelayMs,  bool autoScroll,  bool autoScrollHidePauseButton,  bool autoScrollSmooth,  int autoScrollColumnIntervalMs,  int autoScrollPageIntervalMs,  int autoScrollColumnDistancePercent,  int preloadImageCount,  int preloadChapterCount,  bool landscapeReader,  bool showStatusBar,  bool autoDoublePageInLandscape,  bool doublePageMode,  bool doublePageSeamless,  bool doublePageLeadingBlank,  bool sidePaddingEnabled,  int sidePaddingPercent,  bool showChapterTransitionCard,  bool volumeKeyPageTurn,  int volumeKeyPageTurnDistancePercent,  bool doubleTapZoom,  bool doubleTapOpenMenu,  bool zoomedContinuousScroll,  bool pageInfoShowPage,  bool pageInfoShowNetwork,  bool pageInfoShowBattery,  bool pageInfoShowTime,  ReaderInfoVerticalPosition pageInfoVerticalPosition,  bool pageInfoTopInStatusBar,  ReaderInfoHorizontalPosition pageInfoHorizontalPosition,  int pageInfoEdgePadding,  int pageInfoOpacityPercent,  int pageInfoFontSize,  ReaderImageDecodeMode imageDecodeMode)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ReadSettingState() when $default != null:
return $default(_that.noAnimation,_that.comicReadTopContainer,_that.readMode,_that.tapPageTurnMode,_that.tapPageTurnInWebtoon,_that.reverseHorizontalPageTurn,_that.readerBackgroundMode,_that.readFilterEnabled,_that.readFilterOpacityPercent,_that.einkOptimization,_that.einkDelayMs,_that.autoScroll,_that.autoScrollHidePauseButton,_that.autoScrollSmooth,_that.autoScrollColumnIntervalMs,_that.autoScrollPageIntervalMs,_that.autoScrollColumnDistancePercent,_that.preloadImageCount,_that.preloadChapterCount,_that.landscapeReader,_that.showStatusBar,_that.autoDoublePageInLandscape,_that.doublePageMode,_that.doublePageSeamless,_that.doublePageLeadingBlank,_that.sidePaddingEnabled,_that.sidePaddingPercent,_that.showChapterTransitionCard,_that.volumeKeyPageTurn,_that.volumeKeyPageTurnDistancePercent,_that.doubleTapZoom,_that.doubleTapOpenMenu,_that.zoomedContinuousScroll,_that.pageInfoShowPage,_that.pageInfoShowNetwork,_that.pageInfoShowBattery,_that.pageInfoShowTime,_that.pageInfoVerticalPosition,_that.pageInfoTopInStatusBar,_that.pageInfoHorizontalPosition,_that.pageInfoEdgePadding,_that.pageInfoOpacityPercent,_that.pageInfoFontSize,_that.imageDecodeMode);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( bool noAnimation,  bool comicReadTopContainer,  int readMode,  ReaderTapPageTurnMode tapPageTurnMode,  bool tapPageTurnInWebtoon,  bool reverseHorizontalPageTurn,  ReaderBackgroundMode readerBackgroundMode,  bool readFilterEnabled,  int readFilterOpacityPercent,  bool einkOptimization,  int einkDelayMs,  bool autoScroll,  bool autoScrollHidePauseButton,  bool autoScrollSmooth,  int autoScrollColumnIntervalMs,  int autoScrollPageIntervalMs,  int autoScrollColumnDistancePercent,  int preloadImageCount,  int preloadChapterCount,  bool landscapeReader,  bool showStatusBar,  bool autoDoublePageInLandscape,  bool doublePageMode,  bool doublePageSeamless,  bool doublePageLeadingBlank,  bool sidePaddingEnabled,  int sidePaddingPercent,  bool showChapterTransitionCard,  bool volumeKeyPageTurn,  int volumeKeyPageTurnDistancePercent,  bool doubleTapZoom,  bool doubleTapOpenMenu,  bool zoomedContinuousScroll,  bool pageInfoShowPage,  bool pageInfoShowNetwork,  bool pageInfoShowBattery,  bool pageInfoShowTime,  ReaderInfoVerticalPosition pageInfoVerticalPosition,  bool pageInfoTopInStatusBar,  ReaderInfoHorizontalPosition pageInfoHorizontalPosition,  int pageInfoEdgePadding,  int pageInfoOpacityPercent,  int pageInfoFontSize,  ReaderImageDecodeMode imageDecodeMode)  $default,) {final _that = this;
switch (_that) {
case _ReadSettingState():
return $default(_that.noAnimation,_that.comicReadTopContainer,_that.readMode,_that.tapPageTurnMode,_that.tapPageTurnInWebtoon,_that.reverseHorizontalPageTurn,_that.readerBackgroundMode,_that.readFilterEnabled,_that.readFilterOpacityPercent,_that.einkOptimization,_that.einkDelayMs,_that.autoScroll,_that.autoScrollHidePauseButton,_that.autoScrollSmooth,_that.autoScrollColumnIntervalMs,_that.autoScrollPageIntervalMs,_that.autoScrollColumnDistancePercent,_that.preloadImageCount,_that.preloadChapterCount,_that.landscapeReader,_that.showStatusBar,_that.autoDoublePageInLandscape,_that.doublePageMode,_that.doublePageSeamless,_that.doublePageLeadingBlank,_that.sidePaddingEnabled,_that.sidePaddingPercent,_that.showChapterTransitionCard,_that.volumeKeyPageTurn,_that.volumeKeyPageTurnDistancePercent,_that.doubleTapZoom,_that.doubleTapOpenMenu,_that.zoomedContinuousScroll,_that.pageInfoShowPage,_that.pageInfoShowNetwork,_that.pageInfoShowBattery,_that.pageInfoShowTime,_that.pageInfoVerticalPosition,_that.pageInfoTopInStatusBar,_that.pageInfoHorizontalPosition,_that.pageInfoEdgePadding,_that.pageInfoOpacityPercent,_that.pageInfoFontSize,_that.imageDecodeMode);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( bool noAnimation,  bool comicReadTopContainer,  int readMode,  ReaderTapPageTurnMode tapPageTurnMode,  bool tapPageTurnInWebtoon,  bool reverseHorizontalPageTurn,  ReaderBackgroundMode readerBackgroundMode,  bool readFilterEnabled,  int readFilterOpacityPercent,  bool einkOptimization,  int einkDelayMs,  bool autoScroll,  bool autoScrollHidePauseButton,  bool autoScrollSmooth,  int autoScrollColumnIntervalMs,  int autoScrollPageIntervalMs,  int autoScrollColumnDistancePercent,  int preloadImageCount,  int preloadChapterCount,  bool landscapeReader,  bool showStatusBar,  bool autoDoublePageInLandscape,  bool doublePageMode,  bool doublePageSeamless,  bool doublePageLeadingBlank,  bool sidePaddingEnabled,  int sidePaddingPercent,  bool showChapterTransitionCard,  bool volumeKeyPageTurn,  int volumeKeyPageTurnDistancePercent,  bool doubleTapZoom,  bool doubleTapOpenMenu,  bool zoomedContinuousScroll,  bool pageInfoShowPage,  bool pageInfoShowNetwork,  bool pageInfoShowBattery,  bool pageInfoShowTime,  ReaderInfoVerticalPosition pageInfoVerticalPosition,  bool pageInfoTopInStatusBar,  ReaderInfoHorizontalPosition pageInfoHorizontalPosition,  int pageInfoEdgePadding,  int pageInfoOpacityPercent,  int pageInfoFontSize,  ReaderImageDecodeMode imageDecodeMode)?  $default,) {final _that = this;
switch (_that) {
case _ReadSettingState() when $default != null:
return $default(_that.noAnimation,_that.comicReadTopContainer,_that.readMode,_that.tapPageTurnMode,_that.tapPageTurnInWebtoon,_that.reverseHorizontalPageTurn,_that.readerBackgroundMode,_that.readFilterEnabled,_that.readFilterOpacityPercent,_that.einkOptimization,_that.einkDelayMs,_that.autoScroll,_that.autoScrollHidePauseButton,_that.autoScrollSmooth,_that.autoScrollColumnIntervalMs,_that.autoScrollPageIntervalMs,_that.autoScrollColumnDistancePercent,_that.preloadImageCount,_that.preloadChapterCount,_that.landscapeReader,_that.showStatusBar,_that.autoDoublePageInLandscape,_that.doublePageMode,_that.doublePageSeamless,_that.doublePageLeadingBlank,_that.sidePaddingEnabled,_that.sidePaddingPercent,_that.showChapterTransitionCard,_that.volumeKeyPageTurn,_that.volumeKeyPageTurnDistancePercent,_that.doubleTapZoom,_that.doubleTapOpenMenu,_that.zoomedContinuousScroll,_that.pageInfoShowPage,_that.pageInfoShowNetwork,_that.pageInfoShowBattery,_that.pageInfoShowTime,_that.pageInfoVerticalPosition,_that.pageInfoTopInStatusBar,_that.pageInfoHorizontalPosition,_that.pageInfoEdgePadding,_that.pageInfoOpacityPercent,_that.pageInfoFontSize,_that.imageDecodeMode);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _ReadSettingState with DiagnosticableTreeMixin implements ReadSettingState {
  const _ReadSettingState({this.noAnimation = false, this.comicReadTopContainer = true, this.readMode = 0, this.tapPageTurnMode = ReaderTapPageTurnMode.rightHand, this.tapPageTurnInWebtoon = false, this.reverseHorizontalPageTurn = false, this.readerBackgroundMode = ReaderBackgroundMode.auto, this.readFilterEnabled = true, this.readFilterOpacityPercent = 50, this.einkOptimization = false, this.einkDelayMs = 120, this.autoScroll = false, this.autoScrollHidePauseButton = false, this.autoScrollSmooth = false, this.autoScrollColumnIntervalMs = 1600, this.autoScrollPageIntervalMs = 3000, this.autoScrollColumnDistancePercent = 72, this.preloadImageCount = 3, this.preloadChapterCount = 1, this.landscapeReader = false, this.showStatusBar = false, this.autoDoublePageInLandscape = false, this.doublePageMode = false, this.doublePageSeamless = false, this.doublePageLeadingBlank = false, this.sidePaddingEnabled = false, this.sidePaddingPercent = 10, this.showChapterTransitionCard = true, this.volumeKeyPageTurn = true, this.volumeKeyPageTurnDistancePercent = 72, this.doubleTapZoom = false, this.doubleTapOpenMenu = false, this.zoomedContinuousScroll = false, this.pageInfoShowPage = true, this.pageInfoShowNetwork = true, this.pageInfoShowBattery = false, this.pageInfoShowTime = true, this.pageInfoVerticalPosition = ReaderInfoVerticalPosition.bottom, this.pageInfoTopInStatusBar = false, this.pageInfoHorizontalPosition = ReaderInfoHorizontalPosition.left, this.pageInfoEdgePadding = 12, this.pageInfoOpacityPercent = 82, this.pageInfoFontSize = 12, this.imageDecodeMode = ReaderImageDecodeMode.smart});
  factory _ReadSettingState.fromJson(Map<String, dynamic> json) => _$ReadSettingStateFromJson(json);

@override@JsonKey() final  bool noAnimation;
@override@JsonKey() final  bool comicReadTopContainer;
@override@JsonKey() final  int readMode;
@override@JsonKey() final  ReaderTapPageTurnMode tapPageTurnMode;
@override@JsonKey() final  bool tapPageTurnInWebtoon;
@override@JsonKey() final  bool reverseHorizontalPageTurn;
@override@JsonKey() final  ReaderBackgroundMode readerBackgroundMode;
@override@JsonKey() final  bool readFilterEnabled;
@override@JsonKey() final  int readFilterOpacityPercent;
@override@JsonKey() final  bool einkOptimization;
@override@JsonKey() final  int einkDelayMs;
@override@JsonKey() final  bool autoScroll;
@override@JsonKey() final  bool autoScrollHidePauseButton;
@override@JsonKey() final  bool autoScrollSmooth;
@override@JsonKey() final  int autoScrollColumnIntervalMs;
@override@JsonKey() final  int autoScrollPageIntervalMs;
@override@JsonKey() final  int autoScrollColumnDistancePercent;
@override@JsonKey() final  int preloadImageCount;
@override@JsonKey() final  int preloadChapterCount;
@override@JsonKey() final  bool landscapeReader;
@override@JsonKey() final  bool showStatusBar;
@override@JsonKey() final  bool autoDoublePageInLandscape;
@override@JsonKey() final  bool doublePageMode;
@override@JsonKey() final  bool doublePageSeamless;
@override@JsonKey() final  bool doublePageLeadingBlank;
@override@JsonKey() final  bool sidePaddingEnabled;
@override@JsonKey() final  int sidePaddingPercent;
@override@JsonKey() final  bool showChapterTransitionCard;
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
    ..add(DiagnosticsProperty('noAnimation', noAnimation))..add(DiagnosticsProperty('comicReadTopContainer', comicReadTopContainer))..add(DiagnosticsProperty('readMode', readMode))..add(DiagnosticsProperty('tapPageTurnMode', tapPageTurnMode))..add(DiagnosticsProperty('tapPageTurnInWebtoon', tapPageTurnInWebtoon))..add(DiagnosticsProperty('reverseHorizontalPageTurn', reverseHorizontalPageTurn))..add(DiagnosticsProperty('readerBackgroundMode', readerBackgroundMode))..add(DiagnosticsProperty('readFilterEnabled', readFilterEnabled))..add(DiagnosticsProperty('readFilterOpacityPercent', readFilterOpacityPercent))..add(DiagnosticsProperty('einkOptimization', einkOptimization))..add(DiagnosticsProperty('einkDelayMs', einkDelayMs))..add(DiagnosticsProperty('autoScroll', autoScroll))..add(DiagnosticsProperty('autoScrollHidePauseButton', autoScrollHidePauseButton))..add(DiagnosticsProperty('autoScrollSmooth', autoScrollSmooth))..add(DiagnosticsProperty('autoScrollColumnIntervalMs', autoScrollColumnIntervalMs))..add(DiagnosticsProperty('autoScrollPageIntervalMs', autoScrollPageIntervalMs))..add(DiagnosticsProperty('autoScrollColumnDistancePercent', autoScrollColumnDistancePercent))..add(DiagnosticsProperty('preloadImageCount', preloadImageCount))..add(DiagnosticsProperty('preloadChapterCount', preloadChapterCount))..add(DiagnosticsProperty('landscapeReader', landscapeReader))..add(DiagnosticsProperty('showStatusBar', showStatusBar))..add(DiagnosticsProperty('autoDoublePageInLandscape', autoDoublePageInLandscape))..add(DiagnosticsProperty('doublePageMode', doublePageMode))..add(DiagnosticsProperty('doublePageSeamless', doublePageSeamless))..add(DiagnosticsProperty('doublePageLeadingBlank', doublePageLeadingBlank))..add(DiagnosticsProperty('sidePaddingEnabled', sidePaddingEnabled))..add(DiagnosticsProperty('sidePaddingPercent', sidePaddingPercent))..add(DiagnosticsProperty('showChapterTransitionCard', showChapterTransitionCard))..add(DiagnosticsProperty('volumeKeyPageTurn', volumeKeyPageTurn))..add(DiagnosticsProperty('volumeKeyPageTurnDistancePercent', volumeKeyPageTurnDistancePercent))..add(DiagnosticsProperty('doubleTapZoom', doubleTapZoom))..add(DiagnosticsProperty('doubleTapOpenMenu', doubleTapOpenMenu))..add(DiagnosticsProperty('zoomedContinuousScroll', zoomedContinuousScroll))..add(DiagnosticsProperty('pageInfoShowPage', pageInfoShowPage))..add(DiagnosticsProperty('pageInfoShowNetwork', pageInfoShowNetwork))..add(DiagnosticsProperty('pageInfoShowBattery', pageInfoShowBattery))..add(DiagnosticsProperty('pageInfoShowTime', pageInfoShowTime))..add(DiagnosticsProperty('pageInfoVerticalPosition', pageInfoVerticalPosition))..add(DiagnosticsProperty('pageInfoTopInStatusBar', pageInfoTopInStatusBar))..add(DiagnosticsProperty('pageInfoHorizontalPosition', pageInfoHorizontalPosition))..add(DiagnosticsProperty('pageInfoEdgePadding', pageInfoEdgePadding))..add(DiagnosticsProperty('pageInfoOpacityPercent', pageInfoOpacityPercent))..add(DiagnosticsProperty('pageInfoFontSize', pageInfoFontSize))..add(DiagnosticsProperty('imageDecodeMode', imageDecodeMode));
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _ReadSettingState&&(identical(other.noAnimation, noAnimation) || other.noAnimation == noAnimation)&&(identical(other.comicReadTopContainer, comicReadTopContainer) || other.comicReadTopContainer == comicReadTopContainer)&&(identical(other.readMode, readMode) || other.readMode == readMode)&&(identical(other.tapPageTurnMode, tapPageTurnMode) || other.tapPageTurnMode == tapPageTurnMode)&&(identical(other.tapPageTurnInWebtoon, tapPageTurnInWebtoon) || other.tapPageTurnInWebtoon == tapPageTurnInWebtoon)&&(identical(other.reverseHorizontalPageTurn, reverseHorizontalPageTurn) || other.reverseHorizontalPageTurn == reverseHorizontalPageTurn)&&(identical(other.readerBackgroundMode, readerBackgroundMode) || other.readerBackgroundMode == readerBackgroundMode)&&(identical(other.readFilterEnabled, readFilterEnabled) || other.readFilterEnabled == readFilterEnabled)&&(identical(other.readFilterOpacityPercent, readFilterOpacityPercent) || other.readFilterOpacityPercent == readFilterOpacityPercent)&&(identical(other.einkOptimization, einkOptimization) || other.einkOptimization == einkOptimization)&&(identical(other.einkDelayMs, einkDelayMs) || other.einkDelayMs == einkDelayMs)&&(identical(other.autoScroll, autoScroll) || other.autoScroll == autoScroll)&&(identical(other.autoScrollHidePauseButton, autoScrollHidePauseButton) || other.autoScrollHidePauseButton == autoScrollHidePauseButton)&&(identical(other.autoScrollSmooth, autoScrollSmooth) || other.autoScrollSmooth == autoScrollSmooth)&&(identical(other.autoScrollColumnIntervalMs, autoScrollColumnIntervalMs) || other.autoScrollColumnIntervalMs == autoScrollColumnIntervalMs)&&(identical(other.autoScrollPageIntervalMs, autoScrollPageIntervalMs) || other.autoScrollPageIntervalMs == autoScrollPageIntervalMs)&&(identical(other.autoScrollColumnDistancePercent, autoScrollColumnDistancePercent) || other.autoScrollColumnDistancePercent == autoScrollColumnDistancePercent)&&(identical(other.preloadImageCount, preloadImageCount) || other.preloadImageCount == preloadImageCount)&&(identical(other.preloadChapterCount, preloadChapterCount) || other.preloadChapterCount == preloadChapterCount)&&(identical(other.landscapeReader, landscapeReader) || other.landscapeReader == landscapeReader)&&(identical(other.showStatusBar, showStatusBar) || other.showStatusBar == showStatusBar)&&(identical(other.autoDoublePageInLandscape, autoDoublePageInLandscape) || other.autoDoublePageInLandscape == autoDoublePageInLandscape)&&(identical(other.doublePageMode, doublePageMode) || other.doublePageMode == doublePageMode)&&(identical(other.doublePageSeamless, doublePageSeamless) || other.doublePageSeamless == doublePageSeamless)&&(identical(other.doublePageLeadingBlank, doublePageLeadingBlank) || other.doublePageLeadingBlank == doublePageLeadingBlank)&&(identical(other.sidePaddingEnabled, sidePaddingEnabled) || other.sidePaddingEnabled == sidePaddingEnabled)&&(identical(other.sidePaddingPercent, sidePaddingPercent) || other.sidePaddingPercent == sidePaddingPercent)&&(identical(other.showChapterTransitionCard, showChapterTransitionCard) || other.showChapterTransitionCard == showChapterTransitionCard)&&(identical(other.volumeKeyPageTurn, volumeKeyPageTurn) || other.volumeKeyPageTurn == volumeKeyPageTurn)&&(identical(other.volumeKeyPageTurnDistancePercent, volumeKeyPageTurnDistancePercent) || other.volumeKeyPageTurnDistancePercent == volumeKeyPageTurnDistancePercent)&&(identical(other.doubleTapZoom, doubleTapZoom) || other.doubleTapZoom == doubleTapZoom)&&(identical(other.doubleTapOpenMenu, doubleTapOpenMenu) || other.doubleTapOpenMenu == doubleTapOpenMenu)&&(identical(other.zoomedContinuousScroll, zoomedContinuousScroll) || other.zoomedContinuousScroll == zoomedContinuousScroll)&&(identical(other.pageInfoShowPage, pageInfoShowPage) || other.pageInfoShowPage == pageInfoShowPage)&&(identical(other.pageInfoShowNetwork, pageInfoShowNetwork) || other.pageInfoShowNetwork == pageInfoShowNetwork)&&(identical(other.pageInfoShowBattery, pageInfoShowBattery) || other.pageInfoShowBattery == pageInfoShowBattery)&&(identical(other.pageInfoShowTime, pageInfoShowTime) || other.pageInfoShowTime == pageInfoShowTime)&&(identical(other.pageInfoVerticalPosition, pageInfoVerticalPosition) || other.pageInfoVerticalPosition == pageInfoVerticalPosition)&&(identical(other.pageInfoTopInStatusBar, pageInfoTopInStatusBar) || other.pageInfoTopInStatusBar == pageInfoTopInStatusBar)&&(identical(other.pageInfoHorizontalPosition, pageInfoHorizontalPosition) || other.pageInfoHorizontalPosition == pageInfoHorizontalPosition)&&(identical(other.pageInfoEdgePadding, pageInfoEdgePadding) || other.pageInfoEdgePadding == pageInfoEdgePadding)&&(identical(other.pageInfoOpacityPercent, pageInfoOpacityPercent) || other.pageInfoOpacityPercent == pageInfoOpacityPercent)&&(identical(other.pageInfoFontSize, pageInfoFontSize) || other.pageInfoFontSize == pageInfoFontSize)&&(identical(other.imageDecodeMode, imageDecodeMode) || other.imageDecodeMode == imageDecodeMode));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hashAll([runtimeType,noAnimation,comicReadTopContainer,readMode,tapPageTurnMode,tapPageTurnInWebtoon,reverseHorizontalPageTurn,readerBackgroundMode,readFilterEnabled,readFilterOpacityPercent,einkOptimization,einkDelayMs,autoScroll,autoScrollHidePauseButton,autoScrollSmooth,autoScrollColumnIntervalMs,autoScrollPageIntervalMs,autoScrollColumnDistancePercent,preloadImageCount,preloadChapterCount,landscapeReader,showStatusBar,autoDoublePageInLandscape,doublePageMode,doublePageSeamless,doublePageLeadingBlank,sidePaddingEnabled,sidePaddingPercent,showChapterTransitionCard,volumeKeyPageTurn,volumeKeyPageTurnDistancePercent,doubleTapZoom,doubleTapOpenMenu,zoomedContinuousScroll,pageInfoShowPage,pageInfoShowNetwork,pageInfoShowBattery,pageInfoShowTime,pageInfoVerticalPosition,pageInfoTopInStatusBar,pageInfoHorizontalPosition,pageInfoEdgePadding,pageInfoOpacityPercent,pageInfoFontSize,imageDecodeMode]);
}

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
    return 'ReadSettingState(noAnimation: $noAnimation, comicReadTopContainer: $comicReadTopContainer, readMode: $readMode, tapPageTurnMode: $tapPageTurnMode, tapPageTurnInWebtoon: $tapPageTurnInWebtoon, reverseHorizontalPageTurn: $reverseHorizontalPageTurn, readerBackgroundMode: $readerBackgroundMode, readFilterEnabled: $readFilterEnabled, readFilterOpacityPercent: $readFilterOpacityPercent, einkOptimization: $einkOptimization, einkDelayMs: $einkDelayMs, autoScroll: $autoScroll, autoScrollHidePauseButton: $autoScrollHidePauseButton, autoScrollSmooth: $autoScrollSmooth, autoScrollColumnIntervalMs: $autoScrollColumnIntervalMs, autoScrollPageIntervalMs: $autoScrollPageIntervalMs, autoScrollColumnDistancePercent: $autoScrollColumnDistancePercent, preloadImageCount: $preloadImageCount, preloadChapterCount: $preloadChapterCount, landscapeReader: $landscapeReader, showStatusBar: $showStatusBar, autoDoublePageInLandscape: $autoDoublePageInLandscape, doublePageMode: $doublePageMode, doublePageSeamless: $doublePageSeamless, doublePageLeadingBlank: $doublePageLeadingBlank, sidePaddingEnabled: $sidePaddingEnabled, sidePaddingPercent: $sidePaddingPercent, showChapterTransitionCard: $showChapterTransitionCard, volumeKeyPageTurn: $volumeKeyPageTurn, volumeKeyPageTurnDistancePercent: $volumeKeyPageTurnDistancePercent, doubleTapZoom: $doubleTapZoom, doubleTapOpenMenu: $doubleTapOpenMenu, zoomedContinuousScroll: $zoomedContinuousScroll, pageInfoShowPage: $pageInfoShowPage, pageInfoShowNetwork: $pageInfoShowNetwork, pageInfoShowBattery: $pageInfoShowBattery, pageInfoShowTime: $pageInfoShowTime, pageInfoVerticalPosition: $pageInfoVerticalPosition, pageInfoTopInStatusBar: $pageInfoTopInStatusBar, pageInfoHorizontalPosition: $pageInfoHorizontalPosition, pageInfoEdgePadding: $pageInfoEdgePadding, pageInfoOpacityPercent: $pageInfoOpacityPercent, pageInfoFontSize: $pageInfoFontSize, imageDecodeMode: $imageDecodeMode)';
}


}

/// @nodoc
abstract mixin class _$ReadSettingStateCopyWith<$Res> implements $ReadSettingStateCopyWith<$Res> {
  factory _$ReadSettingStateCopyWith(_ReadSettingState value, $Res Function(_ReadSettingState) _then) = __$ReadSettingStateCopyWithImpl;
@override @useResult
$Res call({
 bool noAnimation, bool comicReadTopContainer, int readMode, ReaderTapPageTurnMode tapPageTurnMode, bool tapPageTurnInWebtoon, bool reverseHorizontalPageTurn, ReaderBackgroundMode readerBackgroundMode, bool readFilterEnabled, int readFilterOpacityPercent, bool einkOptimization, int einkDelayMs, bool autoScroll, bool autoScrollHidePauseButton, bool autoScrollSmooth, int autoScrollColumnIntervalMs, int autoScrollPageIntervalMs, int autoScrollColumnDistancePercent, int preloadImageCount, int preloadChapterCount, bool landscapeReader, bool showStatusBar, bool autoDoublePageInLandscape, bool doublePageMode, bool doublePageSeamless, bool doublePageLeadingBlank, bool sidePaddingEnabled, int sidePaddingPercent, bool showChapterTransitionCard, bool volumeKeyPageTurn, int volumeKeyPageTurnDistancePercent, bool doubleTapZoom, bool doubleTapOpenMenu, bool zoomedContinuousScroll, bool pageInfoShowPage, bool pageInfoShowNetwork, bool pageInfoShowBattery, bool pageInfoShowTime, ReaderInfoVerticalPosition pageInfoVerticalPosition, bool pageInfoTopInStatusBar, ReaderInfoHorizontalPosition pageInfoHorizontalPosition, int pageInfoEdgePadding, int pageInfoOpacityPercent, int pageInfoFontSize, ReaderImageDecodeMode imageDecodeMode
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
@override @pragma('vm:prefer-inline') $Res call({Object? noAnimation = null,Object? comicReadTopContainer = null,Object? readMode = null,Object? tapPageTurnMode = null,Object? tapPageTurnInWebtoon = null,Object? reverseHorizontalPageTurn = null,Object? readerBackgroundMode = null,Object? readFilterEnabled = null,Object? readFilterOpacityPercent = null,Object? einkOptimization = null,Object? einkDelayMs = null,Object? autoScroll = null,Object? autoScrollHidePauseButton = null,Object? autoScrollSmooth = null,Object? autoScrollColumnIntervalMs = null,Object? autoScrollPageIntervalMs = null,Object? autoScrollColumnDistancePercent = null,Object? preloadImageCount = null,Object? preloadChapterCount = null,Object? landscapeReader = null,Object? showStatusBar = null,Object? autoDoublePageInLandscape = null,Object? doublePageMode = null,Object? doublePageSeamless = null,Object? doublePageLeadingBlank = null,Object? sidePaddingEnabled = null,Object? sidePaddingPercent = null,Object? showChapterTransitionCard = null,Object? volumeKeyPageTurn = null,Object? volumeKeyPageTurnDistancePercent = null,Object? doubleTapZoom = null,Object? doubleTapOpenMenu = null,Object? zoomedContinuousScroll = null,Object? pageInfoShowPage = null,Object? pageInfoShowNetwork = null,Object? pageInfoShowBattery = null,Object? pageInfoShowTime = null,Object? pageInfoVerticalPosition = null,Object? pageInfoTopInStatusBar = null,Object? pageInfoHorizontalPosition = null,Object? pageInfoEdgePadding = null,Object? pageInfoOpacityPercent = null,Object? pageInfoFontSize = null,Object? imageDecodeMode = null,}) {
  return _then(_ReadSettingState(
noAnimation: null == noAnimation ? _self.noAnimation : noAnimation // ignore: cast_nullable_to_non_nullable
as bool,comicReadTopContainer: null == comicReadTopContainer ? _self.comicReadTopContainer : comicReadTopContainer // ignore: cast_nullable_to_non_nullable
as bool,readMode: null == readMode ? _self.readMode : readMode // ignore: cast_nullable_to_non_nullable
as int,tapPageTurnMode: null == tapPageTurnMode ? _self.tapPageTurnMode : tapPageTurnMode // ignore: cast_nullable_to_non_nullable
as ReaderTapPageTurnMode,tapPageTurnInWebtoon: null == tapPageTurnInWebtoon ? _self.tapPageTurnInWebtoon : tapPageTurnInWebtoon // ignore: cast_nullable_to_non_nullable
as bool,reverseHorizontalPageTurn: null == reverseHorizontalPageTurn ? _self.reverseHorizontalPageTurn : reverseHorizontalPageTurn // ignore: cast_nullable_to_non_nullable
as bool,readerBackgroundMode: null == readerBackgroundMode ? _self.readerBackgroundMode : readerBackgroundMode // ignore: cast_nullable_to_non_nullable
as ReaderBackgroundMode,readFilterEnabled: null == readFilterEnabled ? _self.readFilterEnabled : readFilterEnabled // ignore: cast_nullable_to_non_nullable
as bool,readFilterOpacityPercent: null == readFilterOpacityPercent ? _self.readFilterOpacityPercent : readFilterOpacityPercent // ignore: cast_nullable_to_non_nullable
as int,einkOptimization: null == einkOptimization ? _self.einkOptimization : einkOptimization // ignore: cast_nullable_to_non_nullable
as bool,einkDelayMs: null == einkDelayMs ? _self.einkDelayMs : einkDelayMs // ignore: cast_nullable_to_non_nullable
as int,autoScroll: null == autoScroll ? _self.autoScroll : autoScroll // ignore: cast_nullable_to_non_nullable
as bool,autoScrollHidePauseButton: null == autoScrollHidePauseButton ? _self.autoScrollHidePauseButton : autoScrollHidePauseButton // ignore: cast_nullable_to_non_nullable
as bool,autoScrollSmooth: null == autoScrollSmooth ? _self.autoScrollSmooth : autoScrollSmooth // ignore: cast_nullable_to_non_nullable
as bool,autoScrollColumnIntervalMs: null == autoScrollColumnIntervalMs ? _self.autoScrollColumnIntervalMs : autoScrollColumnIntervalMs // ignore: cast_nullable_to_non_nullable
as int,autoScrollPageIntervalMs: null == autoScrollPageIntervalMs ? _self.autoScrollPageIntervalMs : autoScrollPageIntervalMs // ignore: cast_nullable_to_non_nullable
as int,autoScrollColumnDistancePercent: null == autoScrollColumnDistancePercent ? _self.autoScrollColumnDistancePercent : autoScrollColumnDistancePercent // ignore: cast_nullable_to_non_nullable
as int,preloadImageCount: null == preloadImageCount ? _self.preloadImageCount : preloadImageCount // ignore: cast_nullable_to_non_nullable
as int,preloadChapterCount: null == preloadChapterCount ? _self.preloadChapterCount : preloadChapterCount // ignore: cast_nullable_to_non_nullable
as int,landscapeReader: null == landscapeReader ? _self.landscapeReader : landscapeReader // ignore: cast_nullable_to_non_nullable
as bool,showStatusBar: null == showStatusBar ? _self.showStatusBar : showStatusBar // ignore: cast_nullable_to_non_nullable
as bool,autoDoublePageInLandscape: null == autoDoublePageInLandscape ? _self.autoDoublePageInLandscape : autoDoublePageInLandscape // ignore: cast_nullable_to_non_nullable
as bool,doublePageMode: null == doublePageMode ? _self.doublePageMode : doublePageMode // ignore: cast_nullable_to_non_nullable
as bool,doublePageSeamless: null == doublePageSeamless ? _self.doublePageSeamless : doublePageSeamless // ignore: cast_nullable_to_non_nullable
as bool,doublePageLeadingBlank: null == doublePageLeadingBlank ? _self.doublePageLeadingBlank : doublePageLeadingBlank // ignore: cast_nullable_to_non_nullable
as bool,sidePaddingEnabled: null == sidePaddingEnabled ? _self.sidePaddingEnabled : sidePaddingEnabled // ignore: cast_nullable_to_non_nullable
as bool,sidePaddingPercent: null == sidePaddingPercent ? _self.sidePaddingPercent : sidePaddingPercent // ignore: cast_nullable_to_non_nullable
as int,showChapterTransitionCard: null == showChapterTransitionCard ? _self.showChapterTransitionCard : showChapterTransitionCard // ignore: cast_nullable_to_non_nullable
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
as ReaderImageDecodeMode,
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

 int get homePageIndex; bool get rememberFavoriteSort; String get favoriteSort; bool get rememberHistorySort; String get historySort; bool get rememberDownloadSort; String get downloadSort; bool get hideFavoriteFolders; bool get hideDownloadFolders; bool get hideFavoriteFolderComics; bool get hideDownloadFolderComics; bool get detailLayout; bool get showFavoriteBadge; bool get reverseChapters;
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
    ..add(DiagnosticsProperty('homePageIndex', _this.homePageIndex))..add(DiagnosticsProperty('rememberFavoriteSort', _this.rememberFavoriteSort))..add(DiagnosticsProperty('favoriteSort', _this.favoriteSort))..add(DiagnosticsProperty('rememberHistorySort', _this.rememberHistorySort))..add(DiagnosticsProperty('historySort', _this.historySort))..add(DiagnosticsProperty('rememberDownloadSort', _this.rememberDownloadSort))..add(DiagnosticsProperty('downloadSort', _this.downloadSort))..add(DiagnosticsProperty('hideFavoriteFolders', _this.hideFavoriteFolders))..add(DiagnosticsProperty('hideDownloadFolders', _this.hideDownloadFolders))..add(DiagnosticsProperty('hideFavoriteFolderComics', _this.hideFavoriteFolderComics))..add(DiagnosticsProperty('hideDownloadFolderComics', _this.hideDownloadFolderComics))..add(DiagnosticsProperty('detailLayout', _this.detailLayout))..add(DiagnosticsProperty('showFavoriteBadge', _this.showFavoriteBadge))..add(DiagnosticsProperty('reverseChapters', _this.reverseChapters));
}

@override
bool operator ==(Object other) {
  final _this = this as BookshelfSettingState;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is BookshelfSettingState&&(identical(other.homePageIndex, _this.homePageIndex) || other.homePageIndex == _this.homePageIndex)&&(identical(other.rememberFavoriteSort, _this.rememberFavoriteSort) || other.rememberFavoriteSort == _this.rememberFavoriteSort)&&(identical(other.favoriteSort, _this.favoriteSort) || other.favoriteSort == _this.favoriteSort)&&(identical(other.rememberHistorySort, _this.rememberHistorySort) || other.rememberHistorySort == _this.rememberHistorySort)&&(identical(other.historySort, _this.historySort) || other.historySort == _this.historySort)&&(identical(other.rememberDownloadSort, _this.rememberDownloadSort) || other.rememberDownloadSort == _this.rememberDownloadSort)&&(identical(other.downloadSort, _this.downloadSort) || other.downloadSort == _this.downloadSort)&&(identical(other.hideFavoriteFolders, _this.hideFavoriteFolders) || other.hideFavoriteFolders == _this.hideFavoriteFolders)&&(identical(other.hideDownloadFolders, _this.hideDownloadFolders) || other.hideDownloadFolders == _this.hideDownloadFolders)&&(identical(other.hideFavoriteFolderComics, _this.hideFavoriteFolderComics) || other.hideFavoriteFolderComics == _this.hideFavoriteFolderComics)&&(identical(other.hideDownloadFolderComics, _this.hideDownloadFolderComics) || other.hideDownloadFolderComics == _this.hideDownloadFolderComics)&&(identical(other.detailLayout, _this.detailLayout) || other.detailLayout == _this.detailLayout)&&(identical(other.showFavoriteBadge, _this.showFavoriteBadge) || other.showFavoriteBadge == _this.showFavoriteBadge)&&(identical(other.reverseChapters, _this.reverseChapters) || other.reverseChapters == _this.reverseChapters));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as BookshelfSettingState;
  return Object.hash(runtimeType,_this.homePageIndex,_this.rememberFavoriteSort,_this.favoriteSort,_this.rememberHistorySort,_this.historySort,_this.rememberDownloadSort,_this.downloadSort,_this.hideFavoriteFolders,_this.hideDownloadFolders,_this.hideFavoriteFolderComics,_this.hideDownloadFolderComics,_this.detailLayout,_this.showFavoriteBadge,_this.reverseChapters);
}

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
  final _this = this as BookshelfSettingState;
  return 'BookshelfSettingState(homePageIndex: ${_this.homePageIndex}, rememberFavoriteSort: ${_this.rememberFavoriteSort}, favoriteSort: ${_this.favoriteSort}, rememberHistorySort: ${_this.rememberHistorySort}, historySort: ${_this.historySort}, rememberDownloadSort: ${_this.rememberDownloadSort}, downloadSort: ${_this.downloadSort}, hideFavoriteFolders: ${_this.hideFavoriteFolders}, hideDownloadFolders: ${_this.hideDownloadFolders}, hideFavoriteFolderComics: ${_this.hideFavoriteFolderComics}, hideDownloadFolderComics: ${_this.hideDownloadFolderComics}, detailLayout: ${_this.detailLayout}, showFavoriteBadge: ${_this.showFavoriteBadge}, reverseChapters: ${_this.reverseChapters})';
}


}

/// @nodoc
abstract mixin class $BookshelfSettingStateCopyWith<$Res>  {
  factory $BookshelfSettingStateCopyWith(BookshelfSettingState value, $Res Function(BookshelfSettingState) _then) = _$BookshelfSettingStateCopyWithImpl;
@useResult
$Res call({
 int homePageIndex, bool rememberFavoriteSort, String favoriteSort, bool rememberHistorySort, String historySort, bool rememberDownloadSort, String downloadSort, bool hideFavoriteFolders, bool hideDownloadFolders, bool hideFavoriteFolderComics, bool hideDownloadFolderComics, bool detailLayout, bool showFavoriteBadge, bool reverseChapters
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
@pragma('vm:prefer-inline') @override $Res call({Object? homePageIndex = null,Object? rememberFavoriteSort = null,Object? favoriteSort = null,Object? rememberHistorySort = null,Object? historySort = null,Object? rememberDownloadSort = null,Object? downloadSort = null,Object? hideFavoriteFolders = null,Object? hideDownloadFolders = null,Object? hideFavoriteFolderComics = null,Object? hideDownloadFolderComics = null,Object? detailLayout = null,Object? showFavoriteBadge = null,Object? reverseChapters = null,}) {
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( int homePageIndex,  bool rememberFavoriteSort,  String favoriteSort,  bool rememberHistorySort,  String historySort,  bool rememberDownloadSort,  String downloadSort,  bool hideFavoriteFolders,  bool hideDownloadFolders,  bool hideFavoriteFolderComics,  bool hideDownloadFolderComics,  bool detailLayout,  bool showFavoriteBadge,  bool reverseChapters)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _BookshelfSettingState() when $default != null:
return $default(_that.homePageIndex,_that.rememberFavoriteSort,_that.favoriteSort,_that.rememberHistorySort,_that.historySort,_that.rememberDownloadSort,_that.downloadSort,_that.hideFavoriteFolders,_that.hideDownloadFolders,_that.hideFavoriteFolderComics,_that.hideDownloadFolderComics,_that.detailLayout,_that.showFavoriteBadge,_that.reverseChapters);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( int homePageIndex,  bool rememberFavoriteSort,  String favoriteSort,  bool rememberHistorySort,  String historySort,  bool rememberDownloadSort,  String downloadSort,  bool hideFavoriteFolders,  bool hideDownloadFolders,  bool hideFavoriteFolderComics,  bool hideDownloadFolderComics,  bool detailLayout,  bool showFavoriteBadge,  bool reverseChapters)  $default,) {final _that = this;
switch (_that) {
case _BookshelfSettingState():
return $default(_that.homePageIndex,_that.rememberFavoriteSort,_that.favoriteSort,_that.rememberHistorySort,_that.historySort,_that.rememberDownloadSort,_that.downloadSort,_that.hideFavoriteFolders,_that.hideDownloadFolders,_that.hideFavoriteFolderComics,_that.hideDownloadFolderComics,_that.detailLayout,_that.showFavoriteBadge,_that.reverseChapters);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( int homePageIndex,  bool rememberFavoriteSort,  String favoriteSort,  bool rememberHistorySort,  String historySort,  bool rememberDownloadSort,  String downloadSort,  bool hideFavoriteFolders,  bool hideDownloadFolders,  bool hideFavoriteFolderComics,  bool hideDownloadFolderComics,  bool detailLayout,  bool showFavoriteBadge,  bool reverseChapters)?  $default,) {final _that = this;
switch (_that) {
case _BookshelfSettingState() when $default != null:
return $default(_that.homePageIndex,_that.rememberFavoriteSort,_that.favoriteSort,_that.rememberHistorySort,_that.historySort,_that.rememberDownloadSort,_that.downloadSort,_that.hideFavoriteFolders,_that.hideDownloadFolders,_that.hideFavoriteFolderComics,_that.hideDownloadFolderComics,_that.detailLayout,_that.showFavoriteBadge,_that.reverseChapters);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _BookshelfSettingState with DiagnosticableTreeMixin implements BookshelfSettingState {
  const _BookshelfSettingState({this.homePageIndex = 0, this.rememberFavoriteSort = false, this.favoriteSort = 'dd', this.rememberHistorySort = false, this.historySort = 'dd', this.rememberDownloadSort = false, this.downloadSort = 'dd', this.hideFavoriteFolders = false, this.hideDownloadFolders = false, this.hideFavoriteFolderComics = false, this.hideDownloadFolderComics = false, this.detailLayout = false, this.showFavoriteBadge = true, this.reverseChapters = false});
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
    ..add(DiagnosticsProperty('homePageIndex', homePageIndex))..add(DiagnosticsProperty('rememberFavoriteSort', rememberFavoriteSort))..add(DiagnosticsProperty('favoriteSort', favoriteSort))..add(DiagnosticsProperty('rememberHistorySort', rememberHistorySort))..add(DiagnosticsProperty('historySort', historySort))..add(DiagnosticsProperty('rememberDownloadSort', rememberDownloadSort))..add(DiagnosticsProperty('downloadSort', downloadSort))..add(DiagnosticsProperty('hideFavoriteFolders', hideFavoriteFolders))..add(DiagnosticsProperty('hideDownloadFolders', hideDownloadFolders))..add(DiagnosticsProperty('hideFavoriteFolderComics', hideFavoriteFolderComics))..add(DiagnosticsProperty('hideDownloadFolderComics', hideDownloadFolderComics))..add(DiagnosticsProperty('detailLayout', detailLayout))..add(DiagnosticsProperty('showFavoriteBadge', showFavoriteBadge))..add(DiagnosticsProperty('reverseChapters', reverseChapters));
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _BookshelfSettingState&&(identical(other.homePageIndex, homePageIndex) || other.homePageIndex == homePageIndex)&&(identical(other.rememberFavoriteSort, rememberFavoriteSort) || other.rememberFavoriteSort == rememberFavoriteSort)&&(identical(other.favoriteSort, favoriteSort) || other.favoriteSort == favoriteSort)&&(identical(other.rememberHistorySort, rememberHistorySort) || other.rememberHistorySort == rememberHistorySort)&&(identical(other.historySort, historySort) || other.historySort == historySort)&&(identical(other.rememberDownloadSort, rememberDownloadSort) || other.rememberDownloadSort == rememberDownloadSort)&&(identical(other.downloadSort, downloadSort) || other.downloadSort == downloadSort)&&(identical(other.hideFavoriteFolders, hideFavoriteFolders) || other.hideFavoriteFolders == hideFavoriteFolders)&&(identical(other.hideDownloadFolders, hideDownloadFolders) || other.hideDownloadFolders == hideDownloadFolders)&&(identical(other.hideFavoriteFolderComics, hideFavoriteFolderComics) || other.hideFavoriteFolderComics == hideFavoriteFolderComics)&&(identical(other.hideDownloadFolderComics, hideDownloadFolderComics) || other.hideDownloadFolderComics == hideDownloadFolderComics)&&(identical(other.detailLayout, detailLayout) || other.detailLayout == detailLayout)&&(identical(other.showFavoriteBadge, showFavoriteBadge) || other.showFavoriteBadge == showFavoriteBadge)&&(identical(other.reverseChapters, reverseChapters) || other.reverseChapters == reverseChapters));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,homePageIndex,rememberFavoriteSort,favoriteSort,rememberHistorySort,historySort,rememberDownloadSort,downloadSort,hideFavoriteFolders,hideDownloadFolders,hideFavoriteFolderComics,hideDownloadFolderComics,detailLayout,showFavoriteBadge,reverseChapters);
}

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
    return 'BookshelfSettingState(homePageIndex: $homePageIndex, rememberFavoriteSort: $rememberFavoriteSort, favoriteSort: $favoriteSort, rememberHistorySort: $rememberHistorySort, historySort: $historySort, rememberDownloadSort: $rememberDownloadSort, downloadSort: $downloadSort, hideFavoriteFolders: $hideFavoriteFolders, hideDownloadFolders: $hideDownloadFolders, hideFavoriteFolderComics: $hideFavoriteFolderComics, hideDownloadFolderComics: $hideDownloadFolderComics, detailLayout: $detailLayout, showFavoriteBadge: $showFavoriteBadge, reverseChapters: $reverseChapters)';
}


}

/// @nodoc
abstract mixin class _$BookshelfSettingStateCopyWith<$Res> implements $BookshelfSettingStateCopyWith<$Res> {
  factory _$BookshelfSettingStateCopyWith(_BookshelfSettingState value, $Res Function(_BookshelfSettingState) _then) = __$BookshelfSettingStateCopyWithImpl;
@override @useResult
$Res call({
 int homePageIndex, bool rememberFavoriteSort, String favoriteSort, bool rememberHistorySort, String historySort, bool rememberDownloadSort, String downloadSort, bool hideFavoriteFolders, bool hideDownloadFolders, bool hideFavoriteFolderComics, bool hideDownloadFolderComics, bool detailLayout, bool showFavoriteBadge, bool reverseChapters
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
@override @pragma('vm:prefer-inline') $Res call({Object? homePageIndex = null,Object? rememberFavoriteSort = null,Object? favoriteSort = null,Object? rememberHistorySort = null,Object? historySort = null,Object? rememberDownloadSort = null,Object? downloadSort = null,Object? hideFavoriteFolders = null,Object? hideDownloadFolders = null,Object? hideFavoriteFolderComics = null,Object? hideDownloadFolderComics = null,Object? detailLayout = null,Object? showFavoriteBadge = null,Object? reverseChapters = null,}) {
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
as bool,
  ));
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

// dart format on
