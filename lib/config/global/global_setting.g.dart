// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'global_setting.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_GlobalSettingState _$GlobalSettingStateFromJson(
  Map<String, dynamic> json,
) => _GlobalSettingState(
  dynamicColor: json['dynamicColor'] as bool? ?? false,
  themeMode:
      $enumDecodeNullable(_$ThemeModeEnumMap, json['themeMode']) ??
      ThemeMode.system,
  isAMOLED: json['isAMOLED'] as bool? ?? true,
  motionLevel:
      $enumDecodeNullable(_$MotionLevelEnumMap, json['motionLevel']) ??
      MotionLevel.standard,
  expressiveShapeStyle:
      $enumDecodeNullable(
        _$ExpressiveShapeStyleEnumMap,
        json['expressiveShapeStyle'],
      ) ??
      ExpressiveShapeStyle.expressive,
  seedColor: json['seedColor'] == null
      ? const Color(0xFF9C4B5E)
      : const ColorConverter().fromJson((json['seedColor'] as num).toInt()),
  tweakcnThemeJson: json['tweakcnThemeJson'] as String? ?? '',
  tweakcnThemeEnabled: json['tweakcnThemeEnabled'] as bool? ?? false,
  themeInitState: (json['themeInitState'] as num?)?.toInt() ?? 0,
  locale: json['locale'] == null
      ? const Locale('zh', 'CN')
      : const LocaleConverter().fromJson(json['locale'] as String),
  localeFollowsSystem: json['localeFollowsSystem'] as bool? ?? true,
  welcomePageNum: (json['welcomePageNum'] as num?)?.toInt() ?? 0,
  showPluginHome: json['showPluginHome'] as bool? ?? true,
  showPluginCloudFavorite: json['showPluginCloudFavorite'] as bool? ?? true,
  useLegacyNavigationBar: json['useLegacyNavigationBar'] as bool? ?? false,
  showSearchBookmark: json['showSearchBookmark'] as bool? ?? true,
  showSearchSubscription: json['showSearchSubscription'] as bool? ?? true,
  showScrollbar: json['showScrollbar'] as bool?,
  alwaysShowScrollbar: json['alwaysShowScrollbar'] as bool? ?? false,
  settingUpdatedAt:
      (json['settingUpdatedAt'] as Map<String, dynamic>?)?.map(
        (k, e) => MapEntry(k, (e as num).toInt()),
      ) ??
      const <String, int>{},
  syncSetting: json['syncSetting'] == null
      ? const SyncSettingState()
      : SyncSettingState.fromJson(json['syncSetting'] as Map<String, dynamic>),
  maskedKeywords:
      (json['maskedKeywords'] as List<dynamic>?)
          ?.map((e) => e as String)
          .toList() ??
      const [],
  maskedCommentKeywords:
      (json['maskedCommentKeywords'] as List<dynamic>?)
          ?.map((e) => e as String)
          .toList() ??
      const [],
  socks5ProxyEnabled: json['socks5ProxyEnabled'] as bool? ?? true,
  socks5Proxy: json['socks5Proxy'] as String? ?? '',
  needCleanCache: json['needCleanCache'] as bool? ?? false,
  comicChoice: (json['comicChoice'] as num?)?.toInt() ?? 1,
  disableBika: json['disableBika'] as bool? ?? false,
  showRestrictedSources: json['showRestrictedSources'] as bool? ?? false,
  enableMemoryDebug: json['enableMemoryDebug'] as bool? ?? false,
  blockRustHttpRequests: json['blockRustHttpRequests'] as bool? ?? false,
  logAddress: json['logAddress'] as String? ?? '',
  showLayoutOverflowStripes: json['showLayoutOverflowStripes'] as bool? ?? true,
  forceEnableImpeller: json['forceEnableImpeller'] as bool? ?? false,
  androidKeepAliveEnabled: json['androidKeepAliveEnabled'] as bool? ?? false,
  iosBackgroundKeepAliveEnabled:
      json['iosBackgroundKeepAliveEnabled'] as bool? ?? false,
  backPressExitEnabled: json['backPressExitEnabled'] as bool? ?? false,
  updateAccelerate: json['updateAccelerate'] as bool? ?? true,
  skipUpdateCheck: json['skipUpdateCheck'] as bool? ?? true,
  keepDownloadHistory: json['keepDownloadHistory'] as bool? ?? true,
  retryDownloadUntilSuccess: json['retryDownloadUntilSuccess'] as bool? ?? true,
  downloadConcurrency: (json['downloadConcurrency'] as num?)?.toInt() ?? 3,
  downloadTaskConcurrency:
      (json['downloadTaskConcurrency'] as num?)?.toInt() ?? 2,
  downloadDelayMs: (json['downloadDelayMs'] as num?)?.toInt() ?? 150,
  downloadAutoRetryCount:
      (json['downloadAutoRetryCount'] as num?)?.toInt() ?? 3,
  autoFollowOnCollect: json['autoFollowOnCollect'] as bool? ?? false,
  autoFavoriteOnDownload: json['autoFavoriteOnDownload'] as bool? ?? false,
  writeDownloadMetadataFile:
      json['writeDownloadMetadataFile'] as bool? ?? false,
  promptDownloadOptions: json['promptDownloadOptions'] as bool? ?? false,
  autoCloudCollectOnLocalFavorite:
      json['autoCloudCollectOnLocalFavorite'] as bool? ?? false,
  leftHandModeEnabled: json['leftHandModeEnabled'] as bool? ?? false,
  clickCoverToStartReading: json['clickCoverToStartReading'] as bool? ?? false,
  comicInfoInlineReadButton: json['comicInfoInlineReadButton'] as bool? ?? true,
  comicInfoRailLiquidGlass: json['comicInfoRailLiquidGlass'] as bool? ?? true,
  startWithWorkspace: json['startWithWorkspace'] as bool? ?? false,
  workspaceDesktopNarrowHostsMobile:
      json['workspaceDesktopNarrowHostsMobile'] as bool? ?? true,
  workspaceMobileHostsDesktop:
      json['workspaceMobileHostsDesktop'] as bool? ?? false,
  workspaceDesktopHostsMobile:
      json['workspaceDesktopHostsMobile'] as bool? ?? false,
  workspaceSleepCoveredUi: json['workspaceSleepCoveredUi'] as bool? ?? true,
  transparentDesktopTitleBar:
      json['transparentDesktopTitleBar'] as bool? ?? false,
  transparentTitleBarFused: json['transparentTitleBarFused'] as bool? ?? false,
  searchHistory: json['searchHistory'] == null
      ? const []
      : searchHistoryFromJson(json['searchHistory']),
  searchHistoryGroupBySource:
      json['searchHistoryGroupBySource'] as bool? ?? false,
  proxySetting: json['proxySetting'] == null
      ? const ProxySettingState()
      : ProxySettingState.fromJson(
          json['proxySetting'] as Map<String, dynamic>,
        ),
  dohSetting: json['dohSetting'] == null
      ? const DohSettingState()
      : DohSettingState.fromJson(json['dohSetting'] as Map<String, dynamic>),
  blockPrivateNetwork: json['blockPrivateNetwork'] as bool? ?? false,
  searchBookmarkProbePages:
      (json['searchBookmarkProbePages'] as num?)?.toInt() ?? 3,
  windowWidth: (json['windowWidth'] as num?)?.toDouble() ?? 1280.0,
  windowHeight: (json['windowHeight'] as num?)?.toDouble() ?? 720.0,
  windowX: (json['windowX'] as num?)?.toDouble() ?? 0,
  windowY: (json['windowY'] as num?)?.toDouble() ?? 0,
  readSetting: json['readSetting'] == null
      ? const ReadSettingState()
      : ReadSettingState.fromJson(json['readSetting'] as Map<String, dynamic>),
  customExportPath: json['customExportPath'] as String? ?? '',
  serverUrl: json['serverUrl'] as String? ?? '',
  downloadTargetMode:
      $enumDecodeNullable(
        _$DownloadTargetModeEnumMap,
        json['downloadTargetMode'],
      ) ??
      DownloadTargetMode.local,
  exportIncludeCover: json['exportIncludeCover'] as bool? ?? false,
  appLockSetting: json['appLockSetting'] == null
      ? const AppLockSettingState()
      : AppLockSettingState.fromJson(
          json['appLockSetting'] as Map<String, dynamic>,
        ),
  compatibleVersion: json['compatibleVersion'] as String? ?? "",
  cacheSetting: json['cacheSetting'] == null
      ? const CacheSettingState()
      : CacheSettingState.fromJson(
          json['cacheSetting'] as Map<String, dynamic>,
        ),
  chineseConvertMode:
      $enumDecodeNullable(
        _$ChineseConvertModeEnumMap,
        json['chineseConvertMode'],
      ) ??
      ChineseConvertMode.off,
  bookshelfSetting: json['bookshelfSetting'] == null
      ? const BookshelfSettingState()
      : BookshelfSettingState.fromJson(
          json['bookshelfSetting'] as Map<String, dynamic>,
        ),
  favoriteArtistSetting: json['favoriteArtistSetting'] == null
      ? const FavoriteArtistSettingState()
      : FavoriteArtistSettingState.fromJson(
          json['favoriteArtistSetting'] as Map<String, dynamic>,
        ),
  favoriteTagSetting: json['favoriteTagSetting'] == null
      ? const FavoriteTagSettingState()
      : FavoriteTagSettingState.fromJson(
          json['favoriteTagSetting'] as Map<String, dynamic>,
        ),
  comicCardSetting: json['comicCardSetting'] == null
      ? const ComicCardSettingState()
      : ComicCardSettingState.fromJson(
          json['comicCardSetting'] as Map<String, dynamic>,
        ),
  toastSetting: json['toastSetting'] == null
      ? const ToastSettingState()
      : ToastSettingState.fromJson(
          json['toastSetting'] as Map<String, dynamic>,
        ),
  switchToastSetting: json['switchToastSetting'] == null
      ? const SwitchToastSettingState()
      : SwitchToastSettingState.fromJson(
          json['switchToastSetting'] as Map<String, dynamic>,
        ),
  notifySetting: json['notifySetting'] == null
      ? const NotifySettingState()
      : NotifySettingState.fromJson(
          json['notifySetting'] as Map<String, dynamic>,
        ),
  fileManagerSetting: json['fileManagerSetting'] == null
      ? const FileManagerSettingState()
      : FileManagerSettingState.fromJson(
          json['fileManagerSetting'] as Map<String, dynamic>,
        ),
  discoverSetting: json['discoverSetting'] == null
      ? const DiscoverSettingState()
      : DiscoverSettingState.fromJson(
          json['discoverSetting'] as Map<String, dynamic>,
        ),
  operationBindingSetting: json['operationBindingSetting'] == null
      ? const OperationBindingSettingState()
      : OperationBindingSettingState.fromJson(
          json['operationBindingSetting'] as Map<String, dynamic>,
        ),
  eInkSetting: json['eInkSetting'] == null
      ? const EInkSettingState()
      : EInkSettingState.fromJson(json['eInkSetting'] as Map<String, dynamic>),
  navigationSetting: json['navigationSetting'] == null
      ? const NavigationSettingState()
      : NavigationSettingState.fromJson(
          json['navigationSetting'] as Map<String, dynamic>,
        ),
  contextMenuSetting: json['contextMenuSetting'] == null
      ? const ContextMenuSettingState()
      : ContextMenuSettingState.fromJson(
          json['contextMenuSetting'] as Map<String, dynamic>,
        ),
  comicDetailSetting: json['comicDetailSetting'] == null
      ? const ComicDetailSettingState()
      : ComicDetailSettingState.fromJson(
          json['comicDetailSetting'] as Map<String, dynamic>,
        ),
);

Map<String, dynamic> _$GlobalSettingStateToJson(
  _GlobalSettingState instance,
) => <String, dynamic>{
  'dynamicColor': instance.dynamicColor,
  'themeMode': _$ThemeModeEnumMap[instance.themeMode]!,
  'isAMOLED': instance.isAMOLED,
  'motionLevel': _$MotionLevelEnumMap[instance.motionLevel]!,
  'expressiveShapeStyle':
      _$ExpressiveShapeStyleEnumMap[instance.expressiveShapeStyle]!,
  'seedColor': const ColorConverter().toJson(instance.seedColor),
  'tweakcnThemeJson': instance.tweakcnThemeJson,
  'tweakcnThemeEnabled': instance.tweakcnThemeEnabled,
  'themeInitState': instance.themeInitState,
  'locale': const LocaleConverter().toJson(instance.locale),
  'localeFollowsSystem': instance.localeFollowsSystem,
  'welcomePageNum': instance.welcomePageNum,
  'showPluginHome': instance.showPluginHome,
  'showPluginCloudFavorite': instance.showPluginCloudFavorite,
  'useLegacyNavigationBar': instance.useLegacyNavigationBar,
  'showSearchBookmark': instance.showSearchBookmark,
  'showSearchSubscription': instance.showSearchSubscription,
  'showScrollbar': instance.showScrollbar,
  'alwaysShowScrollbar': instance.alwaysShowScrollbar,
  'settingUpdatedAt': instance.settingUpdatedAt,
  'syncSetting': instance.syncSetting.toJson(),
  'maskedKeywords': instance.maskedKeywords,
  'maskedCommentKeywords': instance.maskedCommentKeywords,
  'socks5ProxyEnabled': instance.socks5ProxyEnabled,
  'socks5Proxy': instance.socks5Proxy,
  'needCleanCache': instance.needCleanCache,
  'comicChoice': instance.comicChoice,
  'disableBika': instance.disableBika,
  'showRestrictedSources': instance.showRestrictedSources,
  'enableMemoryDebug': instance.enableMemoryDebug,
  'blockRustHttpRequests': instance.blockRustHttpRequests,
  'logAddress': instance.logAddress,
  'showLayoutOverflowStripes': instance.showLayoutOverflowStripes,
  'forceEnableImpeller': instance.forceEnableImpeller,
  'androidKeepAliveEnabled': instance.androidKeepAliveEnabled,
  'iosBackgroundKeepAliveEnabled': instance.iosBackgroundKeepAliveEnabled,
  'backPressExitEnabled': instance.backPressExitEnabled,
  'updateAccelerate': instance.updateAccelerate,
  'skipUpdateCheck': instance.skipUpdateCheck,
  'keepDownloadHistory': instance.keepDownloadHistory,
  'retryDownloadUntilSuccess': instance.retryDownloadUntilSuccess,
  'downloadConcurrency': instance.downloadConcurrency,
  'downloadTaskConcurrency': instance.downloadTaskConcurrency,
  'downloadDelayMs': instance.downloadDelayMs,
  'downloadAutoRetryCount': instance.downloadAutoRetryCount,
  'autoFollowOnCollect': instance.autoFollowOnCollect,
  'autoFavoriteOnDownload': instance.autoFavoriteOnDownload,
  'writeDownloadMetadataFile': instance.writeDownloadMetadataFile,
  'promptDownloadOptions': instance.promptDownloadOptions,
  'autoCloudCollectOnLocalFavorite': instance.autoCloudCollectOnLocalFavorite,
  'leftHandModeEnabled': instance.leftHandModeEnabled,
  'clickCoverToStartReading': instance.clickCoverToStartReading,
  'comicInfoInlineReadButton': instance.comicInfoInlineReadButton,
  'comicInfoRailLiquidGlass': instance.comicInfoRailLiquidGlass,
  'startWithWorkspace': instance.startWithWorkspace,
  'workspaceDesktopNarrowHostsMobile':
      instance.workspaceDesktopNarrowHostsMobile,
  'workspaceMobileHostsDesktop': instance.workspaceMobileHostsDesktop,
  'workspaceDesktopHostsMobile': instance.workspaceDesktopHostsMobile,
  'workspaceSleepCoveredUi': instance.workspaceSleepCoveredUi,
  'transparentDesktopTitleBar': instance.transparentDesktopTitleBar,
  'transparentTitleBarFused': instance.transparentTitleBarFused,
  'searchHistory': instance.searchHistory.map((e) => e.toJson()).toList(),
  'searchHistoryGroupBySource': instance.searchHistoryGroupBySource,
  'proxySetting': instance.proxySetting.toJson(),
  'dohSetting': instance.dohSetting.toJson(),
  'blockPrivateNetwork': instance.blockPrivateNetwork,
  'searchBookmarkProbePages': instance.searchBookmarkProbePages,
  'windowWidth': instance.windowWidth,
  'windowHeight': instance.windowHeight,
  'windowX': instance.windowX,
  'windowY': instance.windowY,
  'readSetting': instance.readSetting.toJson(),
  'customExportPath': instance.customExportPath,
  'serverUrl': instance.serverUrl,
  'downloadTargetMode':
      _$DownloadTargetModeEnumMap[instance.downloadTargetMode]!,
  'exportIncludeCover': instance.exportIncludeCover,
  'appLockSetting': instance.appLockSetting.toJson(),
  'compatibleVersion': instance.compatibleVersion,
  'cacheSetting': instance.cacheSetting.toJson(),
  'chineseConvertMode':
      _$ChineseConvertModeEnumMap[instance.chineseConvertMode]!,
  'bookshelfSetting': instance.bookshelfSetting.toJson(),
  'favoriteArtistSetting': instance.favoriteArtistSetting.toJson(),
  'favoriteTagSetting': instance.favoriteTagSetting.toJson(),
  'comicCardSetting': instance.comicCardSetting.toJson(),
  'toastSetting': instance.toastSetting.toJson(),
  'switchToastSetting': instance.switchToastSetting.toJson(),
  'notifySetting': instance.notifySetting.toJson(),
  'fileManagerSetting': instance.fileManagerSetting.toJson(),
  'discoverSetting': instance.discoverSetting.toJson(),
  'operationBindingSetting': instance.operationBindingSetting.toJson(),
  'eInkSetting': instance.eInkSetting.toJson(),
  'navigationSetting': instance.navigationSetting.toJson(),
  'contextMenuSetting': instance.contextMenuSetting.toJson(),
  'comicDetailSetting': instance.comicDetailSetting.toJson(),
};

const _$ThemeModeEnumMap = {
  ThemeMode.system: 'system',
  ThemeMode.light: 'light',
  ThemeMode.dark: 'dark',
};

const _$MotionLevelEnumMap = {
  MotionLevel.full: 'full',
  MotionLevel.standard: 'standard',
  MotionLevel.reduced: 'reduced',
  MotionLevel.off: 'off',
};

const _$ExpressiveShapeStyleEnumMap = {
  ExpressiveShapeStyle.expressive: 'expressive',
  ExpressiveShapeStyle.balanced: 'balanced',
  ExpressiveShapeStyle.minimal: 'minimal',
};

const _$DownloadTargetModeEnumMap = {
  DownloadTargetMode.local: 'local',
  DownloadTargetMode.server: 'server',
};

const _$ChineseConvertModeEnumMap = {
  ChineseConvertMode.off: 'off',
  ChineseConvertMode.simplified: 'simplified',
  ChineseConvertMode.traditional: 'traditional',
};

_CacheSettingState _$CacheSettingStateFromJson(
  Map<String, dynamic> json,
) => _CacheSettingState(
  autoCleanCache: json['autoCleanCache'] as bool? ?? true,
  cacheSizeLimit: (json['cacheSizeLimit'] as num?)?.toInt() ?? 1073741824,
  autoCleanOnStartup: json['autoCleanOnStartup'] as bool? ?? true,
  autoCleanReaderImageProcessing:
      json['autoCleanReaderImageProcessing'] as bool? ?? true,
  readerImageProcessingMaxAgeDays:
      (json['readerImageProcessingMaxAgeDays'] as num?)?.toInt() ?? 7,
  readerImageProcessingSizeLimit:
      (json['readerImageProcessingSizeLimit'] as num?)?.toInt() ?? 2147483648,
  autoCleanComicPages: json['autoCleanComicPages'] as bool? ?? true,
  comicPagesMaxAgeDays: (json['comicPagesMaxAgeDays'] as num?)?.toInt() ?? 30,
  autoCleanThumbnails: json['autoCleanThumbnails'] as bool? ?? false,
  autoCleanVideoPosters: json['autoCleanVideoPosters'] as bool? ?? true,
);

Map<String, dynamic> _$CacheSettingStateToJson(
  _CacheSettingState instance,
) => <String, dynamic>{
  'autoCleanCache': instance.autoCleanCache,
  'cacheSizeLimit': instance.cacheSizeLimit,
  'autoCleanOnStartup': instance.autoCleanOnStartup,
  'autoCleanReaderImageProcessing': instance.autoCleanReaderImageProcessing,
  'readerImageProcessingMaxAgeDays': instance.readerImageProcessingMaxAgeDays,
  'readerImageProcessingSizeLimit': instance.readerImageProcessingSizeLimit,
  'autoCleanComicPages': instance.autoCleanComicPages,
  'comicPagesMaxAgeDays': instance.comicPagesMaxAgeDays,
  'autoCleanThumbnails': instance.autoCleanThumbnails,
  'autoCleanVideoPosters': instance.autoCleanVideoPosters,
};

_AppLockSettingState _$AppLockSettingStateFromJson(Map<String, dynamic> json) =>
    _AppLockSettingState(
      enabled: json['enabled'] as bool? ?? false,
      gesturePasswordHash: json['gesturePasswordHash'] as String? ?? '',
      resetPinHash: json['resetPinHash'] as String? ?? '',
    );

Map<String, dynamic> _$AppLockSettingStateToJson(
  _AppLockSettingState instance,
) => <String, dynamic>{
  'enabled': instance.enabled,
  'gesturePasswordHash': instance.gesturePasswordHash,
  'resetPinHash': instance.resetPinHash,
};

_ProxySettingState _$ProxySettingStateFromJson(
  Map<String, dynamic> json,
) => _ProxySettingState(
  enabled: json['enabled'] as bool? ?? false,
  type: $enumDecodeNullable(_$ProxyTypeEnumMap, json['type']) ?? ProxyType.http,
  address: json['address'] as String? ?? '',
);

Map<String, dynamic> _$ProxySettingStateToJson(_ProxySettingState instance) =>
    <String, dynamic>{
      'enabled': instance.enabled,
      'type': _$ProxyTypeEnumMap[instance.type]!,
      'address': instance.address,
    };

const _$ProxyTypeEnumMap = {ProxyType.http: 'http', ProxyType.socks5: 'socks5'};

_DohSettingState _$DohSettingStateFromJson(Map<String, dynamic> json) =>
    _DohSettingState(
      enabled: json['enabled'] as bool? ?? false,
      providers:
          (json['providers'] as List<dynamic>?)
              ?.map((e) => e as String)
              .toList() ??
          defaultDohProviders,
    );

Map<String, dynamic> _$DohSettingStateToJson(_DohSettingState instance) =>
    <String, dynamic>{
      'enabled': instance.enabled,
      'providers': instance.providers,
    };

_WebDavSettingState _$WebDavSettingStateFromJson(Map<String, dynamic> json) =>
    _WebDavSettingState(
      host: json['host'] as String? ?? '',
      username: json['username'] as String? ?? '',
      password: json['password'] as String? ?? '',
    );

Map<String, dynamic> _$WebDavSettingStateToJson(_WebDavSettingState instance) =>
    <String, dynamic>{
      'host': instance.host,
      'username': instance.username,
      'password': instance.password,
    };

_S3SettingState _$S3SettingStateFromJson(Map<String, dynamic> json) =>
    _S3SettingState(
      endpoint: json['endpoint'] as String? ?? '',
      accessKey: json['accessKey'] as String? ?? '',
      secretKey: json['secretKey'] as String? ?? '',
      bucket: json['bucket'] as String? ?? '',
      region: json['region'] as String? ?? '',
      useSSL: json['useSSL'] as bool? ?? true,
      port: (json['port'] as num?)?.toInt() ?? 0,
      pathStyle: json['pathStyle'] as bool? ?? false,
    );

Map<String, dynamic> _$S3SettingStateToJson(_S3SettingState instance) =>
    <String, dynamic>{
      'endpoint': instance.endpoint,
      'accessKey': instance.accessKey,
      'secretKey': instance.secretKey,
      'bucket': instance.bucket,
      'region': instance.region,
      'useSSL': instance.useSSL,
      'port': instance.port,
      'pathStyle': instance.pathStyle,
    };

_SyncSettingState _$SyncSettingStateFromJson(Map<String, dynamic> json) =>
    _SyncSettingState(
      syncServiceType:
          $enumDecodeNullable(
            _$SyncServiceTypeEnumMap,
            json['syncServiceType'],
          ) ??
          SyncServiceType.none,
      encryptionKey: json['encryptionKey'] as String? ?? '',
      webdavSetting: json['webdavSetting'] == null
          ? const WebDavSettingState()
          : WebDavSettingState.fromJson(
              json['webdavSetting'] as Map<String, dynamic>,
            ),
      s3Setting: json['s3Setting'] == null
          ? const S3SettingState()
          : S3SettingState.fromJson(json['s3Setting'] as Map<String, dynamic>),
      syncSettings: json['syncSettings'] as bool? ?? false,
      syncPlugins: json['syncPlugins'] as bool? ?? false,
      autoSync: json['autoSync'] as bool? ?? true,
      syncInterval: (json['syncInterval'] as num?)?.toInt() ?? 5,
      syncIntervalUnit:
          $enumDecodeNullable(
            _$SyncIntervalUnitEnumMap,
            json['syncIntervalUnit'],
          ) ??
          SyncIntervalUnit.minute,
      syncNotify: json['syncNotify'] as bool? ?? true,
      settingsSyncTime: (json['settingsSyncTime'] as num?)?.toInt() ?? 0,
    );

Map<String, dynamic> _$SyncSettingStateToJson(_SyncSettingState instance) =>
    <String, dynamic>{
      'syncServiceType': _$SyncServiceTypeEnumMap[instance.syncServiceType]!,
      'encryptionKey': instance.encryptionKey,
      'webdavSetting': instance.webdavSetting.toJson(),
      's3Setting': instance.s3Setting.toJson(),
      'syncSettings': instance.syncSettings,
      'syncPlugins': instance.syncPlugins,
      'autoSync': instance.autoSync,
      'syncInterval': instance.syncInterval,
      'syncIntervalUnit': _$SyncIntervalUnitEnumMap[instance.syncIntervalUnit]!,
      'syncNotify': instance.syncNotify,
      'settingsSyncTime': instance.settingsSyncTime,
    };

const _$SyncServiceTypeEnumMap = {
  SyncServiceType.none: 'none',
  SyncServiceType.webdav: 'webdav',
  SyncServiceType.s3: 's3',
};

const _$SyncIntervalUnitEnumMap = {
  SyncIntervalUnit.second: 'second',
  SyncIntervalUnit.minute: 'minute',
  SyncIntervalUnit.hour: 'hour',
};

_ComicDetailSettingState _$ComicDetailSettingStateFromJson(
  Map<String, dynamic> json,
) => _ComicDetailSettingState(
  showLikeAction: json['showLikeAction'] as bool? ?? true,
  showCommentAction: json['showCommentAction'] as bool? ?? true,
  showLocalCollectAction: json['showLocalCollectAction'] as bool? ?? true,
  showCloudCollectAction: json['showCloudCollectAction'] as bool? ?? true,
);

Map<String, dynamic> _$ComicDetailSettingStateToJson(
  _ComicDetailSettingState instance,
) => <String, dynamic>{
  'showLikeAction': instance.showLikeAction,
  'showCommentAction': instance.showCommentAction,
  'showLocalCollectAction': instance.showLocalCollectAction,
  'showCloudCollectAction': instance.showCloudCollectAction,
};

_ReadSettingState _$ReadSettingStateFromJson(
  Map<String, dynamic> json,
) => _ReadSettingState(
  noAnimation: json['noAnimation'] as bool? ?? false,
  keyboardPageTurnPagesPerSecond:
      (json['keyboardPageTurnPagesPerSecond'] as num?)?.toDouble() ?? 4.0,
  keyboardPageTurnHoldDelayMs:
      (json['keyboardPageTurnHoldDelayMs'] as num?)?.toInt() ?? 350,
  comicReadTopContainer: json['comicReadTopContainer'] as bool? ?? true,
  readMode: (json['readMode'] as num?)?.toInt() ?? 0,
  tapPageTurnMode:
      $enumDecodeNullable(
        _$ReaderTapPageTurnModeEnumMap,
        json['tapPageTurnMode'],
      ) ??
      ReaderTapPageTurnMode.rightHand,
  tapPageTurnInWebtoon: json['tapPageTurnInWebtoon'] as bool? ?? false,
  reverseHorizontalPageTurn:
      json['reverseHorizontalPageTurn'] as bool? ?? false,
  readerBackgroundMode:
      $enumDecodeNullable(
        _$ReaderBackgroundModeEnumMap,
        json['readerBackgroundMode'],
        unknownValue: ReaderBackgroundMode.auto,
      ) ??
      ReaderBackgroundMode.auto,
  readerAmbientDimPercent:
      (json['readerAmbientDimPercent'] as num?)?.toInt() ??
      readerAmbientDimPercentDefault,
  readFilterEnabled: json['readFilterEnabled'] as bool? ?? true,
  readFilterOpacityPercent:
      (json['readFilterOpacityPercent'] as num?)?.toInt() ?? 50,
  einkOptimization: json['einkOptimization'] as bool? ?? false,
  einkDelayMs: (json['einkDelayMs'] as num?)?.toInt() ?? 120,
  autoTrimPageMargins: json['autoTrimPageMargins'] as bool? ?? false,
  autoScroll: json['autoScroll'] as bool? ?? false,
  autoScrollHidePauseButton:
      json['autoScrollHidePauseButton'] as bool? ?? false,
  autoScrollSmooth: json['autoScrollSmooth'] as bool? ?? false,
  autoScrollColumnIntervalMs:
      (json['autoScrollColumnIntervalMs'] as num?)?.toInt() ?? 1600,
  autoScrollPageIntervalMs:
      (json['autoScrollPageIntervalMs'] as num?)?.toInt() ?? 3000,
  autoScrollColumnDistancePercent:
      (json['autoScrollColumnDistancePercent'] as num?)?.toInt() ?? 72,
  preloadImageCount: (json['preloadImageCount'] as num?)?.toInt() ?? 3,
  preloadChapterCount: (json['preloadChapterCount'] as num?)?.toInt() ?? 1,
  readWhileDownloading: json['readWhileDownloading'] as bool? ?? true,
  landscapeReader: json['landscapeReader'] as bool? ?? false,
  showStatusBar: json['showStatusBar'] as bool? ?? false,
  autoDoublePageInLandscape:
      json['autoDoublePageInLandscape'] as bool? ?? false,
  doublePageMode: json['doublePageMode'] as bool? ?? false,
  doublePageSeamless: json['doublePageSeamless'] as bool? ?? false,
  doublePageLeadingBlank: json['doublePageLeadingBlank'] as bool? ?? false,
  splitLandscapePages: json['splitLandscapePages'] as bool? ?? false,
  landscapeSplitDirection:
      (json['landscapeSplitDirection'] as num?)?.toInt() ?? 0,
  sidePaddingEnabled: json['sidePaddingEnabled'] as bool? ?? false,
  sidePaddingPercent: (json['sidePaddingPercent'] as num?)?.toInt() ?? 10,
  showChapterTransitionCard: json['showChapterTransitionCard'] as bool? ?? true,
  pageTurnBoundarySwitchChapter:
      json['pageTurnBoundarySwitchChapter'] as bool? ?? true,
  volumeKeyPageTurn: json['volumeKeyPageTurn'] as bool? ?? true,
  volumeKeyPageTurnDistancePercent:
      (json['volumeKeyPageTurnDistancePercent'] as num?)?.toInt() ?? 72,
  doubleTapZoom: json['doubleTapZoom'] as bool? ?? false,
  doubleTapOpenMenu: json['doubleTapOpenMenu'] as bool? ?? false,
  zoomedContinuousScroll: json['zoomedContinuousScroll'] as bool? ?? false,
  pageInfoShowPage: json['pageInfoShowPage'] as bool? ?? true,
  pageInfoShowNetwork: json['pageInfoShowNetwork'] as bool? ?? true,
  pageInfoShowBattery: json['pageInfoShowBattery'] as bool? ?? false,
  pageInfoShowTime: json['pageInfoShowTime'] as bool? ?? true,
  pageInfoVerticalPosition:
      $enumDecodeNullable(
        _$ReaderInfoVerticalPositionEnumMap,
        json['pageInfoVerticalPosition'],
      ) ??
      ReaderInfoVerticalPosition.bottom,
  pageInfoTopInStatusBar: json['pageInfoTopInStatusBar'] as bool? ?? false,
  pageInfoHorizontalPosition:
      $enumDecodeNullable(
        _$ReaderInfoHorizontalPositionEnumMap,
        json['pageInfoHorizontalPosition'],
      ) ??
      ReaderInfoHorizontalPosition.left,
  pageInfoEdgePadding: (json['pageInfoEdgePadding'] as num?)?.toInt() ?? 12,
  pageInfoOpacityPercent:
      (json['pageInfoOpacityPercent'] as num?)?.toInt() ?? 82,
  pageInfoFontSize: (json['pageInfoFontSize'] as num?)?.toInt() ?? 12,
  imageDecodeMode:
      $enumDecodeNullable(
        _$ReaderImageDecodeModeEnumMap,
        json['imageDecodeMode'],
      ) ??
      ReaderImageDecodeMode.smart,
  showBottomProgressBar: json['showBottomProgressBar'] as bool? ?? false,
  bottomProgressBarGlow: json['bottomProgressBarGlow'] as bool? ?? true,
  hoverRevealEnabled: json['hoverRevealEnabled'] as bool? ?? true,
  hoverRevealTop: json['hoverRevealTop'] as bool? ?? true,
  hoverRevealBottom: json['hoverRevealBottom'] as bool? ?? true,
  hoverTriggerAreaTop: (json['hoverTriggerAreaTop'] as num?)?.toInt() ?? 32,
  hoverTriggerAreaBottom:
      (json['hoverTriggerAreaBottom'] as num?)?.toInt() ?? 32,
  hoverHideDelayMs: (json['hoverHideDelayMs'] as num?)?.toInt() ?? 500,
  hoverShowVisualIndicator: json['hoverShowVisualIndicator'] as bool? ?? false,
  centerTapToggleBars: json['centerTapToggleBars'] as bool? ?? true,
  topBarPinned: json['topBarPinned'] as bool? ?? false,
  bottomBarPinned: json['bottomBarPinned'] as bool? ?? false,
  showThumbnailStrip: json['showThumbnailStrip'] as bool? ?? false,
  thumbnailStripOriginalAspectRatio:
      json['thumbnailStripOriginalAspectRatio'] as bool? ?? false,
  transparentTopBar: json['transparentTopBar'] as bool? ?? false,
  topBarScrimOpacityPercent:
      (json['topBarScrimOpacityPercent'] as num?)?.toInt() ?? 85,
  readingDirectionToggle: json['readingDirectionToggle'] as bool? ?? true,
  readerFitMode:
      $enumDecodeNullable(_$ReaderFitModeEnumMap, json['readerFitMode']) ??
      ReaderFitMode.fit,
  readerAutoRotation:
      $enumDecodeNullable(
        _$ReaderAutoRotationEnumMap,
        json['readerAutoRotation'],
      ) ??
      ReaderAutoRotation.none,
  readerWidePageStretch:
      $enumDecodeNullable(
        _$ReaderWidePageStretchEnumMap,
        json['readerWidePageStretch'],
      ) ??
      ReaderWidePageStretch.none,
  swipePreviewEnabled: json['swipePreviewEnabled'] as bool? ?? true,
  readerPageOrderMode:
      $enumDecodeNullable(
        _$ReaderPageOrderModeEnumMap,
        json['readerPageOrderMode'],
        unknownValue: ReaderPageOrderMode.source,
      ) ??
      ReaderPageOrderMode.source,
  slideshowEnabled: json['slideshowEnabled'] as bool? ?? false,
  slideshowEndAction:
      $enumDecodeNullable(
        _$ReaderSlideshowEndActionEnumMap,
        json['slideshowEndAction'],
        unknownValue: ReaderSlideshowEndAction.stop,
      ) ??
      ReaderSlideshowEndAction.stop,
  slideshowIntervalMs: (json['slideshowIntervalMs'] as num?)?.toInt() ?? 4000,
  slideshowColumnStepPercent:
      (json['slideshowColumnStepPercent'] as num?)?.toInt() ?? 100,
  slideshowShowProgress: json['slideshowShowProgress'] as bool? ?? true,
  magnifierEnabled: json['magnifierEnabled'] as bool? ?? false,
  magnifierMode:
      $enumDecodeNullable(
        _$ReaderMagnifierModeEnumMap,
        json['magnifierMode'],
        unknownValue: ReaderMagnifierMode.auto,
      ) ??
      ReaderMagnifierMode.auto,
  magnifierZoomPercent: (json['magnifierZoomPercent'] as num?)?.toInt() ?? 300,
  magnifierSizeLogical: (json['magnifierSizeLogical'] as num?)?.toInt() ?? 220,
  magnifierLocked: json['magnifierLocked'] as bool? ?? false,
);

Map<String, dynamic> _$ReadSettingStateToJson(
  _ReadSettingState instance,
) => <String, dynamic>{
  'noAnimation': instance.noAnimation,
  'keyboardPageTurnPagesPerSecond': instance.keyboardPageTurnPagesPerSecond,
  'keyboardPageTurnHoldDelayMs': instance.keyboardPageTurnHoldDelayMs,
  'comicReadTopContainer': instance.comicReadTopContainer,
  'readMode': instance.readMode,
  'tapPageTurnMode': _$ReaderTapPageTurnModeEnumMap[instance.tapPageTurnMode]!,
  'tapPageTurnInWebtoon': instance.tapPageTurnInWebtoon,
  'reverseHorizontalPageTurn': instance.reverseHorizontalPageTurn,
  'readerBackgroundMode':
      _$ReaderBackgroundModeEnumMap[instance.readerBackgroundMode]!,
  'readerAmbientDimPercent': instance.readerAmbientDimPercent,
  'readFilterEnabled': instance.readFilterEnabled,
  'readFilterOpacityPercent': instance.readFilterOpacityPercent,
  'einkOptimization': instance.einkOptimization,
  'einkDelayMs': instance.einkDelayMs,
  'autoTrimPageMargins': instance.autoTrimPageMargins,
  'autoScroll': instance.autoScroll,
  'autoScrollHidePauseButton': instance.autoScrollHidePauseButton,
  'autoScrollSmooth': instance.autoScrollSmooth,
  'autoScrollColumnIntervalMs': instance.autoScrollColumnIntervalMs,
  'autoScrollPageIntervalMs': instance.autoScrollPageIntervalMs,
  'autoScrollColumnDistancePercent': instance.autoScrollColumnDistancePercent,
  'preloadImageCount': instance.preloadImageCount,
  'preloadChapterCount': instance.preloadChapterCount,
  'readWhileDownloading': instance.readWhileDownloading,
  'landscapeReader': instance.landscapeReader,
  'showStatusBar': instance.showStatusBar,
  'autoDoublePageInLandscape': instance.autoDoublePageInLandscape,
  'doublePageMode': instance.doublePageMode,
  'doublePageSeamless': instance.doublePageSeamless,
  'doublePageLeadingBlank': instance.doublePageLeadingBlank,
  'splitLandscapePages': instance.splitLandscapePages,
  'landscapeSplitDirection': instance.landscapeSplitDirection,
  'sidePaddingEnabled': instance.sidePaddingEnabled,
  'sidePaddingPercent': instance.sidePaddingPercent,
  'showChapterTransitionCard': instance.showChapterTransitionCard,
  'pageTurnBoundarySwitchChapter': instance.pageTurnBoundarySwitchChapter,
  'volumeKeyPageTurn': instance.volumeKeyPageTurn,
  'volumeKeyPageTurnDistancePercent': instance.volumeKeyPageTurnDistancePercent,
  'doubleTapZoom': instance.doubleTapZoom,
  'doubleTapOpenMenu': instance.doubleTapOpenMenu,
  'zoomedContinuousScroll': instance.zoomedContinuousScroll,
  'pageInfoShowPage': instance.pageInfoShowPage,
  'pageInfoShowNetwork': instance.pageInfoShowNetwork,
  'pageInfoShowBattery': instance.pageInfoShowBattery,
  'pageInfoShowTime': instance.pageInfoShowTime,
  'pageInfoVerticalPosition':
      _$ReaderInfoVerticalPositionEnumMap[instance.pageInfoVerticalPosition]!,
  'pageInfoTopInStatusBar': instance.pageInfoTopInStatusBar,
  'pageInfoHorizontalPosition':
      _$ReaderInfoHorizontalPositionEnumMap[instance
          .pageInfoHorizontalPosition]!,
  'pageInfoEdgePadding': instance.pageInfoEdgePadding,
  'pageInfoOpacityPercent': instance.pageInfoOpacityPercent,
  'pageInfoFontSize': instance.pageInfoFontSize,
  'imageDecodeMode': _$ReaderImageDecodeModeEnumMap[instance.imageDecodeMode]!,
  'showBottomProgressBar': instance.showBottomProgressBar,
  'bottomProgressBarGlow': instance.bottomProgressBarGlow,
  'hoverRevealEnabled': instance.hoverRevealEnabled,
  'hoverRevealTop': instance.hoverRevealTop,
  'hoverRevealBottom': instance.hoverRevealBottom,
  'hoverTriggerAreaTop': instance.hoverTriggerAreaTop,
  'hoverTriggerAreaBottom': instance.hoverTriggerAreaBottom,
  'hoverHideDelayMs': instance.hoverHideDelayMs,
  'hoverShowVisualIndicator': instance.hoverShowVisualIndicator,
  'centerTapToggleBars': instance.centerTapToggleBars,
  'topBarPinned': instance.topBarPinned,
  'bottomBarPinned': instance.bottomBarPinned,
  'showThumbnailStrip': instance.showThumbnailStrip,
  'thumbnailStripOriginalAspectRatio':
      instance.thumbnailStripOriginalAspectRatio,
  'transparentTopBar': instance.transparentTopBar,
  'topBarScrimOpacityPercent': instance.topBarScrimOpacityPercent,
  'readingDirectionToggle': instance.readingDirectionToggle,
  'readerFitMode': _$ReaderFitModeEnumMap[instance.readerFitMode]!,
  'readerAutoRotation':
      _$ReaderAutoRotationEnumMap[instance.readerAutoRotation]!,
  'readerWidePageStretch':
      _$ReaderWidePageStretchEnumMap[instance.readerWidePageStretch]!,
  'swipePreviewEnabled': instance.swipePreviewEnabled,
  'readerPageOrderMode':
      _$ReaderPageOrderModeEnumMap[instance.readerPageOrderMode]!,
  'slideshowEnabled': instance.slideshowEnabled,
  'slideshowEndAction':
      _$ReaderSlideshowEndActionEnumMap[instance.slideshowEndAction]!,
  'slideshowIntervalMs': instance.slideshowIntervalMs,
  'slideshowColumnStepPercent': instance.slideshowColumnStepPercent,
  'slideshowShowProgress': instance.slideshowShowProgress,
  'magnifierEnabled': instance.magnifierEnabled,
  'magnifierMode': _$ReaderMagnifierModeEnumMap[instance.magnifierMode]!,
  'magnifierZoomPercent': instance.magnifierZoomPercent,
  'magnifierSizeLogical': instance.magnifierSizeLogical,
  'magnifierLocked': instance.magnifierLocked,
};

const _$ReaderTapPageTurnModeEnumMap = {
  ReaderTapPageTurnMode.fullScreen: 'fullScreen',
  ReaderTapPageTurnMode.leftHand: 'leftHand',
  ReaderTapPageTurnMode.rightHand: 'rightHand',
};

const _$ReaderBackgroundModeEnumMap = {
  ReaderBackgroundMode.auto: 'auto',
  ReaderBackgroundMode.black: 'black',
  ReaderBackgroundMode.white: 'white',
  ReaderBackgroundMode.grey: 'grey',
  ReaderBackgroundMode.adaptive: 'adaptive',
  ReaderBackgroundMode.adaptiveEdge: 'adaptiveEdge',
};

const _$ReaderInfoVerticalPositionEnumMap = {
  ReaderInfoVerticalPosition.top: 'top',
  ReaderInfoVerticalPosition.bottom: 'bottom',
};

const _$ReaderInfoHorizontalPositionEnumMap = {
  ReaderInfoHorizontalPosition.left: 'left',
  ReaderInfoHorizontalPosition.center: 'center',
  ReaderInfoHorizontalPosition.right: 'right',
};

const _$ReaderImageDecodeModeEnumMap = {
  ReaderImageDecodeMode.smart: 'smart',
  ReaderImageDecodeMode.screenFit: 'screenFit',
  ReaderImageDecodeMode.original: 'original',
};

const _$ReaderFitModeEnumMap = {
  ReaderFitMode.fit: 'fit',
  ReaderFitMode.fill: 'fill',
  ReaderFitMode.fitWidth: 'fitWidth',
  ReaderFitMode.fitHeight: 'fitHeight',
  ReaderFitMode.original: 'original',
  ReaderFitMode.fitLeft: 'fitLeft',
  ReaderFitMode.fitRight: 'fitRight',
};

const _$ReaderAutoRotationEnumMap = {
  ReaderAutoRotation.none: 'none',
  ReaderAutoRotation.left: 'left',
  ReaderAutoRotation.right: 'right',
  ReaderAutoRotation.horizontalLeft: 'horizontalLeft',
  ReaderAutoRotation.horizontalRight: 'horizontalRight',
  ReaderAutoRotation.forcedLeft: 'forcedLeft',
  ReaderAutoRotation.forcedRight: 'forcedRight',
};

const _$ReaderWidePageStretchEnumMap = {
  ReaderWidePageStretch.none: 'none',
  ReaderWidePageStretch.uniformHeight: 'uniformHeight',
  ReaderWidePageStretch.uniformWidth: 'uniformWidth',
};

const _$ReaderPageOrderModeEnumMap = {
  ReaderPageOrderMode.source: 'source',
  ReaderPageOrderMode.reverse: 'reverse',
  ReaderPageOrderMode.natural: 'natural',
  ReaderPageOrderMode.custom: 'custom',
};

const _$ReaderSlideshowEndActionEnumMap = {
  ReaderSlideshowEndAction.stop: 'stop',
  ReaderSlideshowEndAction.loopChapter: 'loopChapter',
  ReaderSlideshowEndAction.nextChapter: 'nextChapter',
};

const _$ReaderMagnifierModeEnumMap = {
  ReaderMagnifierMode.auto: 'auto',
  ReaderMagnifierMode.hover: 'hover',
  ReaderMagnifierMode.touch: 'touch',
};

_EInkSettingState _$EInkSettingStateFromJson(Map<String, dynamic> json) =>
    _EInkSettingState(
      enabled: json['enabled'] as bool? ?? false,
      detectionHandled: json['detectionHandled'] as bool? ?? false,
      noRouteTransition: json['noRouteTransition'] as bool? ?? true,
      noScrollBounce: json['noScrollBounce'] as bool? ?? true,
      noLoadingSpinner: json['noLoadingSpinner'] as bool? ?? true,
      refreshMode:
          $enumDecodeNullable(_$EinkRefreshModeEnumMap, json['refreshMode']) ??
          EinkRefreshMode.fullFlash,
      autoRefreshEveryNTurns:
          (json['autoRefreshEveryNTurns'] as num?)?.toInt() ?? 5,
      showRefreshButton: json['showRefreshButton'] as bool? ?? true,
    );

Map<String, dynamic> _$EInkSettingStateToJson(_EInkSettingState instance) =>
    <String, dynamic>{
      'enabled': instance.enabled,
      'detectionHandled': instance.detectionHandled,
      'noRouteTransition': instance.noRouteTransition,
      'noScrollBounce': instance.noScrollBounce,
      'noLoadingSpinner': instance.noLoadingSpinner,
      'refreshMode': _$EinkRefreshModeEnumMap[instance.refreshMode]!,
      'autoRefreshEveryNTurns': instance.autoRefreshEveryNTurns,
      'showRefreshButton': instance.showRefreshButton,
    };

const _$EinkRefreshModeEnumMap = {
  EinkRefreshMode.none: 'none',
  EinkRefreshMode.whiteFlash: 'whiteFlash',
  EinkRefreshMode.fullFlash: 'fullFlash',
};

_BookshelfSettingState _$BookshelfSettingStateFromJson(
  Map<String, dynamic> json,
) => _BookshelfSettingState(
  homePageIndex: (json['homePageIndex'] as num?)?.toInt() ?? 0,
  rememberFavoriteSort: json['rememberFavoriteSort'] as bool? ?? false,
  favoriteSort: json['favoriteSort'] as String? ?? 'dd',
  rememberHistorySort: json['rememberHistorySort'] as bool? ?? false,
  historySort: json['historySort'] as String? ?? 'dd',
  rememberDownloadSort: json['rememberDownloadSort'] as bool? ?? false,
  downloadSort: json['downloadSort'] as String? ?? 'dd',
  hideFavoriteFolders: json['hideFavoriteFolders'] as bool? ?? false,
  hideDownloadFolders: json['hideDownloadFolders'] as bool? ?? false,
  hideFavoriteFolderComics: json['hideFavoriteFolderComics'] as bool? ?? false,
  hideDownloadFolderComics: json['hideDownloadFolderComics'] as bool? ?? false,
  detailLayout: json['detailLayout'] as bool? ?? false,
  showFavoriteBadge: json['showFavoriteBadge'] as bool? ?? true,
  reverseChapters: json['reverseChapters'] as bool? ?? false,
  shelfCardContextMenu: json['shelfCardContextMenu'] as bool? ?? true,
);

Map<String, dynamic> _$BookshelfSettingStateToJson(
  _BookshelfSettingState instance,
) => <String, dynamic>{
  'homePageIndex': instance.homePageIndex,
  'rememberFavoriteSort': instance.rememberFavoriteSort,
  'favoriteSort': instance.favoriteSort,
  'rememberHistorySort': instance.rememberHistorySort,
  'historySort': instance.historySort,
  'rememberDownloadSort': instance.rememberDownloadSort,
  'downloadSort': instance.downloadSort,
  'hideFavoriteFolders': instance.hideFavoriteFolders,
  'hideDownloadFolders': instance.hideDownloadFolders,
  'hideFavoriteFolderComics': instance.hideFavoriteFolderComics,
  'hideDownloadFolderComics': instance.hideDownloadFolderComics,
  'detailLayout': instance.detailLayout,
  'showFavoriteBadge': instance.showFavoriteBadge,
  'reverseChapters': instance.reverseChapters,
  'shelfCardContextMenu': instance.shelfCardContextMenu,
};

_ToastSettingState _$ToastSettingStateFromJson(Map<String, dynamic> json) =>
    _ToastSettingState(
      position:
          $enumDecodeNullable(_$ToastPositionEnumMap, json['position']) ??
          ToastPosition.topRight,
      edgePadding: (json['edgePadding'] as num?)?.toInt() ?? 12,
      durationMs: (json['durationMs'] as num?)?.toInt() ?? 3000,
      maxWidth: (json['maxWidth'] as num?)?.toInt() ?? 400,
      opacityPercent: (json['opacityPercent'] as num?)?.toInt() ?? 100,
      maxVisible: (json['maxVisible'] as num?)?.toInt() ?? 3,
      animationDurationMs:
          (json['animationDurationMs'] as num?)?.toInt() ?? 220,
      liquidGlass: json['liquidGlass'] as bool? ?? false,
      showProgressBar: json['showProgressBar'] as bool? ?? true,
      showIcon: json['showIcon'] as bool? ?? true,
      showCloseButton: json['showCloseButton'] as bool? ?? true,
    );

Map<String, dynamic> _$ToastSettingStateToJson(_ToastSettingState instance) =>
    <String, dynamic>{
      'position': _$ToastPositionEnumMap[instance.position]!,
      'edgePadding': instance.edgePadding,
      'durationMs': instance.durationMs,
      'maxWidth': instance.maxWidth,
      'opacityPercent': instance.opacityPercent,
      'maxVisible': instance.maxVisible,
      'animationDurationMs': instance.animationDurationMs,
      'liquidGlass': instance.liquidGlass,
      'showProgressBar': instance.showProgressBar,
      'showIcon': instance.showIcon,
      'showCloseButton': instance.showCloseButton,
    };

const _$ToastPositionEnumMap = {
  ToastPosition.topLeft: 'topLeft',
  ToastPosition.topCenter: 'topCenter',
  ToastPosition.topRight: 'topRight',
  ToastPosition.middleLeft: 'middleLeft',
  ToastPosition.center: 'center',
  ToastPosition.middleRight: 'middleRight',
  ToastPosition.bottomLeft: 'bottomLeft',
  ToastPosition.bottomCenter: 'bottomCenter',
  ToastPosition.bottomRight: 'bottomRight',
};

_SwitchToastSettingState _$SwitchToastSettingStateFromJson(
  Map<String, dynamic> json,
) => _SwitchToastSettingState(
  enableBook: json['enableBook'] as bool? ?? false,
  enableChapter: json['enableChapter'] as bool? ?? true,
  enablePage: json['enablePage'] as bool? ?? false,
  enableBoundaryToast: json['enableBoundaryToast'] as bool? ?? false,
  bookTitleTemplate: json['bookTitleTemplate'] as String? ?? '已切换到 {{book.displayName}}（第 {{book.currentPageDisplay}} / {{book.totalPages}} 页）',
  bookDescriptionTemplate:
      json['bookDescriptionTemplate'] as String? ?? '路径：{{book.path}}',
  pageTitleTemplate:
      json['pageTitleTemplate'] as String? ??
      '第 {{page.indexDisplay}} / {{book.totalPages}} 页',
  pageDescriptionTemplate:
      json['pageDescriptionTemplate'] as String? ?? '{{page.name}}',
  lastPageMessage: json['lastPageMessage'] as String? ?? '已经是最后一页',
);

Map<String, dynamic> _$SwitchToastSettingStateToJson(
  _SwitchToastSettingState instance,
) => <String, dynamic>{
  'enableBook': instance.enableBook,
  'enableChapter': instance.enableChapter,
  'enablePage': instance.enablePage,
  'enableBoundaryToast': instance.enableBoundaryToast,
  'bookTitleTemplate': instance.bookTitleTemplate,
  'bookDescriptionTemplate': instance.bookDescriptionTemplate,
  'pageTitleTemplate': instance.pageTitleTemplate,
  'pageDescriptionTemplate': instance.pageDescriptionTemplate,
  'lastPageMessage': instance.lastPageMessage,
};

_NotifySettingState _$NotifySettingStateFromJson(Map<String, dynamic> json) =>
    _NotifySettingState(
      enabled: json['enabled'] as bool? ?? true,
      topics:
          (json['topics'] as Map<String, dynamic>?)?.map(
            (k, e) => MapEntry(k, e as bool),
          ) ??
          const <String, bool>{},
    );

Map<String, dynamic> _$NotifySettingStateToJson(_NotifySettingState instance) =>
    <String, dynamic>{'enabled': instance.enabled, 'topics': instance.topics};

_FavoriteArtistSettingState _$FavoriteArtistSettingStateFromJson(
  Map<String, dynamic> json,
) => _FavoriteArtistSettingState(
  highlightEnabled: json['highlightEnabled'] as bool? ?? true,
  artists:
      (json['artists'] as List<dynamic>?)?.map((e) => e as String).toList() ??
      const [],
  circleMode:
      $enumDecodeNullable(
        _$FavoriteArtistCircleModeEnumMap,
        json['circleMode'],
      ) ??
      FavoriteArtistCircleMode.fallbackOnly,
);

Map<String, dynamic> _$FavoriteArtistSettingStateToJson(
  _FavoriteArtistSettingState instance,
) => <String, dynamic>{
  'highlightEnabled': instance.highlightEnabled,
  'artists': instance.artists,
  'circleMode': _$FavoriteArtistCircleModeEnumMap[instance.circleMode]!,
};

const _$FavoriteArtistCircleModeEnumMap = {
  FavoriteArtistCircleMode.off: 'off',
  FavoriteArtistCircleMode.fallbackOnly: 'fallbackOnly',
  FavoriteArtistCircleMode.independent: 'independent',
};

_FavoriteTag _$FavoriteTagFromJson(Map<String, dynamic> json) => _FavoriteTag(
  name: json['name'] as String? ?? '',
  aliases:
      (json['aliases'] as List<dynamic>?)?.map((e) => e as String).toList() ??
      const [],
);

Map<String, dynamic> _$FavoriteTagToJson(_FavoriteTag instance) =>
    <String, dynamic>{'name': instance.name, 'aliases': instance.aliases};

_FavoriteTagSettingState _$FavoriteTagSettingStateFromJson(
  Map<String, dynamic> json,
) => _FavoriteTagSettingState(
  highlightEnabled: json['highlightEnabled'] as bool? ?? true,
  tags:
      (json['tags'] as List<dynamic>?)
          ?.map((e) => FavoriteTag.fromJson(e as Map<String, dynamic>))
          .toList() ??
      const [],
);

Map<String, dynamic> _$FavoriteTagSettingStateToJson(
  _FavoriteTagSettingState instance,
) => <String, dynamic>{
  'highlightEnabled': instance.highlightEnabled,
  'tags': instance.tags.map((e) => e.toJson()).toList(),
};

_FileManagerSettingState _$FileManagerSettingStateFromJson(
  Map<String, dynamic> json,
) => _FileManagerSettingState(
  homeEnabled: json['homeEnabled'] as bool? ?? true,
  homePath: json['homePath'] as String? ?? '',
  openHomeOnStart: json['openHomeOnStart'] as bool? ?? false,
  rememberViewState: json['rememberViewState'] as bool? ?? true,
  restoreTabs: json['restoreTabs'] as bool? ?? true,
  openFolderInNewTab: json['openFolderInNewTab'] as bool? ?? false,
  fileOperations: json['fileOperations'] as bool? ?? true,
  tagDictionaries:
      (json['tagDictionaries'] as List<dynamic>?)
          ?.map((e) => e as String)
          .toList() ??
      const <String>[],
  tagDisplayMode: json['tagDisplayMode'] as String? ?? 'label',
  searchSubfoldersDefault: json['searchSubfoldersDefault'] as bool? ?? false,
  wrapGridTitle: json['wrapGridTitle'] as bool? ?? false,
  showRootsBar: json['showRootsBar'] as bool? ?? true,
  breadcrumbStyle:
      $enumDecodeNullable(
        _$BreadcrumbStyleEnumMap,
        json['breadcrumbStyle'],
        unknownValue: BreadcrumbStyle.restrained,
      ) ??
      BreadcrumbStyle.restrained,
  newTabPolicy:
      $enumDecodeNullable(
        _$FileManagerTabStartupPolicyEnumMap,
        json['newTabPolicy'],
        unknownValue: FileManagerTabStartupPolicy.triggering,
      ) ??
      FileManagerTabStartupPolicy.triggering,
  newTabViewMode: json['newTabViewMode'] as String? ?? 'compact',
  newTabLayoutMode: json['newTabLayoutMode'] as String? ?? 'content',
  newTabPenetration: json['newTabPenetration'] as bool? ?? false,
  newTabShowHidden: json['newTabShowHidden'] as bool? ?? false,
  newTabShowChildNames: json['newTabShowChildNames'] as bool? ?? true,
  actionSurfaceJson: json['actionSurfaceJson'] as String? ?? '',
);

Map<String, dynamic> _$FileManagerSettingStateToJson(
  _FileManagerSettingState instance,
) => <String, dynamic>{
  'homeEnabled': instance.homeEnabled,
  'homePath': instance.homePath,
  'openHomeOnStart': instance.openHomeOnStart,
  'rememberViewState': instance.rememberViewState,
  'restoreTabs': instance.restoreTabs,
  'openFolderInNewTab': instance.openFolderInNewTab,
  'fileOperations': instance.fileOperations,
  'tagDictionaries': instance.tagDictionaries,
  'tagDisplayMode': instance.tagDisplayMode,
  'searchSubfoldersDefault': instance.searchSubfoldersDefault,
  'wrapGridTitle': instance.wrapGridTitle,
  'showRootsBar': instance.showRootsBar,
  'breadcrumbStyle': _$BreadcrumbStyleEnumMap[instance.breadcrumbStyle]!,
  'newTabPolicy': _$FileManagerTabStartupPolicyEnumMap[instance.newTabPolicy]!,
  'newTabViewMode': instance.newTabViewMode,
  'newTabLayoutMode': instance.newTabLayoutMode,
  'newTabPenetration': instance.newTabPenetration,
  'newTabShowHidden': instance.newTabShowHidden,
  'newTabShowChildNames': instance.newTabShowChildNames,
  'actionSurfaceJson': instance.actionSurfaceJson,
};

const _$BreadcrumbStyleEnumMap = {
  BreadcrumbStyle.restrained: 'restrained',
  BreadcrumbStyle.expressive: 'expressive',
};

const _$FileManagerTabStartupPolicyEnumMap = {
  FileManagerTabStartupPolicy.defaults: 'defaults',
  FileManagerTabStartupPolicy.recent: 'recent',
  FileManagerTabStartupPolicy.triggering: 'triggering',
};

_DiscoverSettingState _$DiscoverSettingStateFromJson(
  Map<String, dynamic> json,
) => _DiscoverSettingState(
  tabIconEnabled: json['tabIconEnabled'] as bool? ?? true,
  tabPluginShortEnabled: json['tabPluginShortEnabled'] as bool? ?? true,
  tabSide:
      $enumDecodeNullable(_$DiscoverTabBarSideEnumMap, json['tabSide']) ??
      DiscoverTabBarSide.top,
  tabRailWidth: (json['tabRailWidth'] as num?)?.toDouble() ?? 132.0,
  tabDoubleClickClose: json['tabDoubleClickClose'] as bool? ?? true,
  tabCoverMode: json['tabCoverMode'] as bool? ?? false,
);

Map<String, dynamic> _$DiscoverSettingStateToJson(
  _DiscoverSettingState instance,
) => <String, dynamic>{
  'tabIconEnabled': instance.tabIconEnabled,
  'tabPluginShortEnabled': instance.tabPluginShortEnabled,
  'tabSide': _$DiscoverTabBarSideEnumMap[instance.tabSide]!,
  'tabRailWidth': instance.tabRailWidth,
  'tabDoubleClickClose': instance.tabDoubleClickClose,
  'tabCoverMode': instance.tabCoverMode,
};

const _$DiscoverTabBarSideEnumMap = {
  DiscoverTabBarSide.top: 'top',
  DiscoverTabBarSide.left: 'left',
  DiscoverTabBarSide.right: 'right',
};

_OperationBindingSettingState _$OperationBindingSettingStateFromJson(
  Map<String, dynamic> json,
) => _OperationBindingSettingState(
  bindingsRuntime: json['bindingsRuntime'] as bool? ?? true,
  bindingsJson: json['bindingsJson'] as String? ?? '',
  bindingsMigrationBackupJson:
      json['bindingsMigrationBackupJson'] as String? ?? '',
  radialJson: json['radialJson'] as String? ?? '',
  invertWheelDirection: json['invertWheelDirection'] as bool?,
);

Map<String, dynamic> _$OperationBindingSettingStateToJson(
  _OperationBindingSettingState instance,
) => <String, dynamic>{
  'bindingsRuntime': instance.bindingsRuntime,
  'bindingsJson': instance.bindingsJson,
  'bindingsMigrationBackupJson': instance.bindingsMigrationBackupJson,
  'radialJson': instance.radialJson,
  'invertWheelDirection': instance.invertWheelDirection,
};

_ComicCardSettingState _$ComicCardSettingStateFromJson(
  Map<String, dynamic> json,
) => _ComicCardSettingState(
  downloadBadgeEnabled: json['downloadBadgeEnabled'] as bool? ?? true,
  translationBadgeEnabled: json['translationBadgeEnabled'] as bool? ?? true,
  readButtonEnabled: json['readButtonEnabled'] as bool? ?? true,
  favoriteTagBadgeEnabled: json['favoriteTagBadgeEnabled'] as bool? ?? true,
  unreadIndicatorEnabled: json['unreadIndicatorEnabled'] as bool? ?? true,
  unreadIndicatorStyle:
      $enumDecodeNullable(
        _$ComicUnreadIndicatorStyleEnumMap,
        json['unreadIndicatorStyle'],
      ) ??
      ComicUnreadIndicatorStyle.label,
);

Map<String, dynamic> _$ComicCardSettingStateToJson(
  _ComicCardSettingState instance,
) => <String, dynamic>{
  'downloadBadgeEnabled': instance.downloadBadgeEnabled,
  'translationBadgeEnabled': instance.translationBadgeEnabled,
  'readButtonEnabled': instance.readButtonEnabled,
  'favoriteTagBadgeEnabled': instance.favoriteTagBadgeEnabled,
  'unreadIndicatorEnabled': instance.unreadIndicatorEnabled,
  'unreadIndicatorStyle':
      _$ComicUnreadIndicatorStyleEnumMap[instance.unreadIndicatorStyle]!,
};

const _$ComicUnreadIndicatorStyleEnumMap = {
  ComicUnreadIndicatorStyle.dot: 'dot',
  ComicUnreadIndicatorStyle.disc: 'disc',
  ComicUnreadIndicatorStyle.label: 'label',
};

_NavigationSettingState _$NavigationSettingStateFromJson(
  Map<String, dynamic> json,
) => _NavigationSettingState(
  sidebarEnabled: json['sidebarEnabled'] as bool? ?? true,
  sidebarExpanded: json['sidebarExpanded'] as bool? ?? false,
  dockEnabled: json['dockEnabled'] as bool? ?? true,
  autoNarrowMobileLayout: json['autoNarrowMobileLayout'] as bool? ?? true,
  narrowNavigationWidth:
      (json['narrowNavigationWidth'] as num?)?.toDouble() ??
      kDefaultNarrowNavigationWidth,
  desktopPageIds:
      (json['desktopPageIds'] as List<dynamic>?)
          ?.map((e) => e as String)
          .toList() ??
      const [],
  mobilePageIds:
      (json['mobilePageIds'] as List<dynamic>?)
          ?.map((e) => e as String)
          .toList() ??
      const [],
  desktopActionIds: (json['desktopActionIds'] as List<dynamic>?)
      ?.map((e) => e as String)
      .toList(),
  mobileActionIds: (json['mobileActionIds'] as List<dynamic>?)
      ?.map((e) => e as String)
      .toList(),
  dockLongPressCustomize: json['dockLongPressCustomize'] as bool? ?? true,
  dockLongPressMilliseconds:
      (json['dockLongPressMilliseconds'] as num?)?.toInt() ?? 2400,
);

Map<String, dynamic> _$NavigationSettingStateToJson(
  _NavigationSettingState instance,
) => <String, dynamic>{
  'sidebarEnabled': instance.sidebarEnabled,
  'sidebarExpanded': instance.sidebarExpanded,
  'dockEnabled': instance.dockEnabled,
  'autoNarrowMobileLayout': instance.autoNarrowMobileLayout,
  'narrowNavigationWidth': instance.narrowNavigationWidth,
  'desktopPageIds': instance.desktopPageIds,
  'mobilePageIds': instance.mobilePageIds,
  'desktopActionIds': instance.desktopActionIds,
  'mobileActionIds': instance.mobileActionIds,
  'dockLongPressCustomize': instance.dockLongPressCustomize,
  'dockLongPressMilliseconds': instance.dockLongPressMilliseconds,
};

_ContextMenuSettingState _$ContextMenuSettingStateFromJson(
  Map<String, dynamic> json,
) => _ContextMenuSettingState(
  scopes:
      (json['scopes'] as Map<String, dynamic>?)?.map(
        (k, e) => MapEntry(
          k,
          ContextMenuScopeLayout.fromJson(e as Map<String, dynamic>),
        ),
      ) ??
      const <String, ContextMenuScopeLayout>{},
  topStripEnabled: json['topStripEnabled'] as bool? ?? true,
  customizeEntryVisible: json['customizeEntryVisible'] as bool? ?? true,
);

Map<String, dynamic> _$ContextMenuSettingStateToJson(
  _ContextMenuSettingState instance,
) => <String, dynamic>{
  'scopes': instance.scopes.map((k, e) => MapEntry(k, e.toJson())),
  'topStripEnabled': instance.topStripEnabled,
  'customizeEntryVisible': instance.customizeEntryVisible,
};
