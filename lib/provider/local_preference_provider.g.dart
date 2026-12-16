// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'local_preference_provider.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_LocalBookshelfPreference _$LocalBookshelfPreferenceFromJson(
  Map<String, dynamic> json,
) => _LocalBookshelfPreference(
  gridColumns: json['gridColumns'] == null
      ? 0
      : _readGridColumns(json['gridColumns']),
);

Map<String, dynamic> _$LocalBookshelfPreferenceToJson(
  _LocalBookshelfPreference instance,
) => <String, dynamic>{'gridColumns': instance.gridColumns};

_LocalWebtoonPreference _$LocalWebtoonPreferenceFromJson(
  Map<String, dynamic> json,
) => _LocalWebtoonPreference(
  limitEnabled: json['limitEnabled'] as bool? ?? false,
  speedPercent: json['speedPercent'] == null
      ? defaultWebtoonScrollSpeedPercent
      : _readSpeedPercent(json['speedPercent']),
);

Map<String, dynamic> _$LocalWebtoonPreferenceToJson(
  _LocalWebtoonPreference instance,
) => <String, dynamic>{
  'limitEnabled': instance.limitEnabled,
  'speedPercent': instance.speedPercent,
};

_LocalPluginHomePreference _$LocalPluginHomePreferenceFromJson(
  Map<String, dynamic> json,
) => _LocalPluginHomePreference(
  homePluginId: json['homePluginId'] == null
      ? ''
      : _readText(json['homePluginId']),
  cloudFavoritePluginId: json['cloudFavoritePluginId'] == null
      ? ''
      : _readText(json['cloudFavoritePluginId']),
);

Map<String, dynamic> _$LocalPluginHomePreferenceToJson(
  _LocalPluginHomePreference instance,
) => <String, dynamic>{
  'homePluginId': instance.homePluginId,
  'cloudFavoritePluginId': instance.cloudFavoritePluginId,
};

_LocalRealSrPreference _$LocalRealSrPreferenceFromJson(
  Map<String, dynamic> json,
) => _LocalRealSrPreference(
  autoUpscale: json['autoUpscale'] as bool? ?? false,
  resolutionThreshold: json['resolutionThreshold'] == null
      ? RealSrResolutionThreshold.p720
      : _readResolutionThreshold(json['resolutionThreshold']),
  concurrency: json['concurrency'] == null
      ? 0
      : _readConcurrency(json['concurrency']),
  tileSize: json['tileSize'] == null
      ? defaultRealSrTileSize
      : _readTileSize(json['tileSize']),
  noiseLevel: json['noiseLevel'] == null
      ? RealSrNoiseLevel.conservative
      : _readNoiseLevel(json['noiseLevel']),
  coreMlFamilyId: json['coreMlFamilyId'] == null
      ? ''
      : _readText(json['coreMlFamilyId']),
  coreMlVariantFileName: json['coreMlVariantFileName'] == null
      ? ''
      : _readText(json['coreMlVariantFileName']),
  androidNcnnMode: json['androidNcnnMode'] == null
      ? AndroidNcnnModelConfig.defaultMode
      : _readAndroidNcnnMode(json['androidNcnnMode']),
  androidNcnnNoise: json['androidNcnnNoise'] == null
      ? AndroidNcnnModelConfig.defaultNoise
      : _readAndroidNcnnNoise(json['androidNcnnNoise']),
  desktopNcnnMode: json['desktopNcnnMode'] == null
      ? AndroidNcnnModelConfig.defaultMode
      : _readAndroidNcnnMode(json['desktopNcnnMode']),
  desktopNcnnNoise: json['desktopNcnnNoise'] == null
      ? AndroidNcnnModelConfig.defaultNoise
      : _readAndroidNcnnNoise(json['desktopNcnnNoise']),
  ohosUseCpu: json['ohosUseCpu'] as bool? ?? false,
);

Map<String, dynamic> _$LocalRealSrPreferenceToJson(
  _LocalRealSrPreference instance,
) => <String, dynamic>{
  'autoUpscale': instance.autoUpscale,
  'resolutionThreshold':
      _$RealSrResolutionThresholdEnumMap[instance.resolutionThreshold]!,
  'concurrency': instance.concurrency,
  'tileSize': instance.tileSize,
  'noiseLevel': _$RealSrNoiseLevelEnumMap[instance.noiseLevel]!,
  'coreMlFamilyId': instance.coreMlFamilyId,
  'coreMlVariantFileName': instance.coreMlVariantFileName,
  'androidNcnnMode': _$AndroidNcnnModeEnumMap[instance.androidNcnnMode]!,
  'androidNcnnNoise': _$AndroidNcnnNoiseEnumMap[instance.androidNcnnNoise]!,
  'desktopNcnnMode': _$AndroidNcnnModeEnumMap[instance.desktopNcnnMode]!,
  'desktopNcnnNoise': _$AndroidNcnnNoiseEnumMap[instance.desktopNcnnNoise]!,
  'ohosUseCpu': instance.ohosUseCpu,
};

const _$RealSrResolutionThresholdEnumMap = {
  RealSrResolutionThreshold.p540: 'p540',
  RealSrResolutionThreshold.p720: 'p720',
  RealSrResolutionThreshold.p1080: 'p1080',
  RealSrResolutionThreshold.p1440: 'p1440',
  RealSrResolutionThreshold.p2160: 'p2160',
};

const _$RealSrNoiseLevelEnumMap = {
  RealSrNoiseLevel.conservative: 'conservative',
  RealSrNoiseLevel.noDenoise: 'noDenoise',
  RealSrNoiseLevel.denoise1x: 'denoise1x',
  RealSrNoiseLevel.denoise2x: 'denoise2x',
  RealSrNoiseLevel.denoise3x: 'denoise3x',
};

const _$AndroidNcnnModeEnumMap = {
  AndroidNcnnMode.efficiency: 'efficiency',
  AndroidNcnnMode.quality: 'quality',
};

const _$AndroidNcnnNoiseEnumMap = {
  AndroidNcnnNoise.noiseConservative: 'noiseConservative',
  AndroidNcnnNoise.noise0: 'noise0',
  AndroidNcnnNoise.noise1: 'noise1',
  AndroidNcnnNoise.noise2: 'noise2',
  AndroidNcnnNoise.noise3: 'noise3',
};

_LocalUpdatePreference _$LocalUpdatePreferenceFromJson(
  Map<String, dynamic> json,
) => _LocalUpdatePreference(
  snoozeUntilMs: json['snoozeUntilMs'] == null
      ? 0
      : _readSnoozeUntilMs(json['snoozeUntilMs']),
  changelogSeenVersion: json['changelogSeenVersion'] == null
      ? ''
      : _readText(json['changelogSeenVersion']),
);

Map<String, dynamic> _$LocalUpdatePreferenceToJson(
  _LocalUpdatePreference instance,
) => <String, dynamic>{
  'snoozeUntilMs': instance.snoozeUntilMs,
  'changelogSeenVersion': instance.changelogSeenVersion,
};

_LocalDesktopWindowPreference _$LocalDesktopWindowPreferenceFromJson(
  Map<String, dynamic> json,
) => _LocalDesktopWindowPreference(
  maximized: json['maximized'] as bool? ?? false,
  closeBehavior: json['closeBehavior'] == null
      ? DesktopCloseBehavior.ask
      : _readDesktopCloseBehavior(json['closeBehavior']),
);

Map<String, dynamic> _$LocalDesktopWindowPreferenceToJson(
  _LocalDesktopWindowPreference instance,
) => <String, dynamic>{
  'maximized': instance.maximized,
  'closeBehavior': _$DesktopCloseBehaviorEnumMap[instance.closeBehavior]!,
};

const _$DesktopCloseBehaviorEnumMap = {
  DesktopCloseBehavior.ask: 'ask',
  DesktopCloseBehavior.hide: 'hide',
  DesktopCloseBehavior.close: 'close',
};

_LocalFontPreference _$LocalFontPreferenceFromJson(Map<String, dynamic> json) =>
    _LocalFontPreference(
      profilePaths: json['profilePaths'] == null
          ? const <int, String>{}
          : _readFontPaths(json['profilePaths']),
    );

Map<String, dynamic> _$LocalFontPreferenceToJson(
  _LocalFontPreference instance,
) => <String, dynamic>{'profilePaths': _writeFontPaths(instance.profilePaths)};

_LocalSyncPreference _$LocalSyncPreferenceFromJson(Map<String, dynamic> json) =>
    _LocalSyncPreference(
      settingsBlockMetaJson: json['settingsBlockMetaJson'] == null
          ? ''
          : _readText(json['settingsBlockMetaJson']),
    );

Map<String, dynamic> _$LocalSyncPreferenceToJson(
  _LocalSyncPreference instance,
) => <String, dynamic>{'settingsBlockMetaJson': instance.settingsBlockMetaJson};

_LocalSearchSubscriptionPreference _$LocalSearchSubscriptionPreferenceFromJson(
  Map<String, dynamic> json,
) => _LocalSearchSubscriptionPreference(
  sortReminderCompleted: json['sortReminderCompleted'] as bool? ?? false,
);

Map<String, dynamic> _$LocalSearchSubscriptionPreferenceToJson(
  _LocalSearchSubscriptionPreference instance,
) => <String, dynamic>{'sortReminderCompleted': instance.sortReminderCompleted};

_LocalPreferenceState _$LocalPreferenceStateFromJson(
  Map<String, dynamic> json,
) => _LocalPreferenceState(
  bookshelf: json['bookshelf'] == null
      ? const LocalBookshelfPreference()
      : _readBookshelf(json['bookshelf']),
  webtoon: json['webtoon'] == null
      ? const LocalWebtoonPreference()
      : _readWebtoon(json['webtoon']),
  pluginHome: json['pluginHome'] == null
      ? const LocalPluginHomePreference()
      : _readPluginHome(json['pluginHome']),
  realSr: json['realSr'] == null
      ? const LocalRealSrPreference()
      : _readRealSr(json['realSr']),
  update: json['update'] == null
      ? const LocalUpdatePreference()
      : _readUpdate(json['update']),
  desktopWindow: json['desktopWindow'] == null
      ? const LocalDesktopWindowPreference()
      : _readDesktopWindow(json['desktopWindow']),
  font: json['font'] == null
      ? const LocalFontPreference()
      : _readFont(json['font']),
  sync: json['sync'] == null
      ? const LocalSyncPreference()
      : _readSync(json['sync']),
  searchSubscription: json['searchSubscription'] == null
      ? const LocalSearchSubscriptionPreference()
      : _readSearchSubscription(json['searchSubscription']),
);

Map<String, dynamic> _$LocalPreferenceStateToJson(
  _LocalPreferenceState instance,
) => <String, dynamic>{
  'bookshelf': instance.bookshelf.toJson(),
  'webtoon': instance.webtoon.toJson(),
  'pluginHome': instance.pluginHome.toJson(),
  'realSr': instance.realSr.toJson(),
  'update': instance.update.toJson(),
  'desktopWindow': instance.desktopWindow.toJson(),
  'font': instance.font.toJson(),
  'sync': instance.sync.toJson(),
  'searchSubscription': instance.searchSubscription.toJson(),
};

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// 本机偏好的 Riverpod Notifier，同步镜像 [LocalPreferenceStore] 状态。

@ProviderFor(LocalPreference)
final localPreferenceProvider = LocalPreferenceProvider._();

/// 本机偏好的 Riverpod Notifier，同步镜像 [LocalPreferenceStore] 状态。
final class LocalPreferenceProvider
    extends $NotifierProvider<LocalPreference, LocalPreferenceState> {
  /// 本机偏好的 Riverpod Notifier，同步镜像 [LocalPreferenceStore] 状态。
  LocalPreferenceProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'localPreferenceProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$localPreferenceHash();

  @$internal
  @override
  LocalPreference create() => LocalPreference();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(LocalPreferenceState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<LocalPreferenceState>(value),
    );
  }
}

String _$localPreferenceHash() => r'47d0038ff7022c6e8c60c7cb4c4dadf09590e730';

/// 本机偏好的 Riverpod Notifier，同步镜像 [LocalPreferenceStore] 状态。

abstract class _$LocalPreference extends $Notifier<LocalPreferenceState> {
  LocalPreferenceState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<LocalPreferenceState, LocalPreferenceState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<LocalPreferenceState, LocalPreferenceState>,
              LocalPreferenceState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
