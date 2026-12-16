import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zephyr/page/setting/real_sr/service/android_ncnn_model_config.dart';
import 'package:zephyr/platform/desktop/window_logic.dart';
import 'package:zephyr/type/enum.dart';

part 'local_preference_provider.freezed.dart';
part 'local_preference_provider.g.dart';

/// 统一存放本机偏好的 `SharedPreferences` 键。
///
/// 所有「只在本机生效、不进 SQLite、不参与同步」的偏好都序列化进这一个
/// JSON 键，避免键名散落在各模块里。
const String localPreferenceStoreKey = 'local_preferences_v1';

/// 一次性迁移标记：置位后只认 [localPreferenceStoreKey]，不再回读旧散落键。
const String localPreferenceMigratedKey = 'local_preferences_migrated_v1';

/// 书架网格列数合法值：0 表示按屏宽自适应，2-5 为固定列数。
int normalizeBookshelfGridColumns(int value) =>
    value >= 2 && value <= 5 ? value : 0;

/// 条漫手动滑动限速百分比下限。
const int minWebtoonScrollSpeedPercent = 10;

/// 条漫手动滑动限速百分比上限。
const int maxWebtoonScrollSpeedPercent = 100;

/// 条漫手动滑动限速百分比默认值。
const int defaultWebtoonScrollSpeedPercent = 50;

/// 把百分比限制在 [minWebtoonScrollSpeedPercent] -
/// [maxWebtoonScrollSpeedPercent] 之间。
int normalizeWebtoonScrollSpeedPercent(int value) =>
    value.clamp(minWebtoonScrollSpeedPercent, maxWebtoonScrollSpeedPercent);

/// RealSR 块大小默认值，与 Rust 侧默认瓦片尺寸保持一致。
const int defaultRealSrTileSize = 256;

/// 手机书架网格列数。
@freezed
abstract class LocalBookshelfPreference with _$LocalBookshelfPreference {
  const LocalBookshelfPreference._();

  const factory LocalBookshelfPreference({
    /// 0 表示按屏宽自适应；2-5 为固定列数。
    @JsonKey(fromJson: _readGridColumns) @Default(0) int gridColumns,
  }) = _LocalBookshelfPreference;

  factory LocalBookshelfPreference.fromJson(Map<String, dynamic> json) =>
      _$LocalBookshelfPreferenceFromJson(json);

  /// 手机书架生效的固定列数；null 表示自适应。
  int? get customGridColumns =>
      gridColumns == 0 ? null : normalizeBookshelfGridColumns(gridColumns);
}

/// 条漫手动滑动限速（不随配置同步）。
@freezed
abstract class LocalWebtoonPreference with _$LocalWebtoonPreference {
  const LocalWebtoonPreference._();

  const factory LocalWebtoonPreference({
    @Default(false) bool limitEnabled,
    @JsonKey(fromJson: _readSpeedPercent)
    @Default(defaultWebtoonScrollSpeedPercent)
    int speedPercent,
  }) = _LocalWebtoonPreference;

  factory LocalWebtoonPreference.fromJson(Map<String, dynamic> json) =>
      _$LocalWebtoonPreferenceFromJson(json);
}

/// 插件首页 / 云端收藏页各自记住的插件。
@freezed
abstract class LocalPluginHomePreference with _$LocalPluginHomePreference {
  const LocalPluginHomePreference._();

  const factory LocalPluginHomePreference({
    /// 空串表示没有记忆。
    @JsonKey(fromJson: _readText) @Default('') String homePluginId,
    @JsonKey(fromJson: _readText) @Default('') String cloudFavoritePluginId,
  }) = _LocalPluginHomePreference;

  factory LocalPluginHomePreference.fromJson(Map<String, dynamic> json) =>
      _$LocalPluginHomePreferenceFromJson(json);

  /// 没有记忆时为 null。
  String? get homePluginIdOrNull => _nullIfEmpty(homePluginId);

  /// 没有记忆时为 null。
  String? get cloudFavoritePluginIdOrNull =>
      _nullIfEmpty(cloudFavoritePluginId);
}

/// RealSR / Real-CUGAN 超分设置。
@freezed
abstract class LocalRealSrPreference with _$LocalRealSrPreference {
  const LocalRealSrPreference._();

  const factory LocalRealSrPreference({
    @Default(false) bool autoUpscale,
    @JsonKey(fromJson: _readResolutionThreshold)
    @Default(RealSrResolutionThreshold.p720)
    RealSrResolutionThreshold resolutionThreshold,

    /// 并发数；0 表示沿用当前平台推荐值。
    @JsonKey(fromJson: _readConcurrency) @Default(0) int concurrency,
    @JsonKey(fromJson: _readTileSize)
    @Default(defaultRealSrTileSize)
    int tileSize,
    @JsonKey(fromJson: _readNoiseLevel)
    @Default(RealSrNoiseLevel.conservative)
    RealSrNoiseLevel noiseLevel,

    /// CoreML 模型族 id；空串表示默认族。
    @JsonKey(fromJson: _readText) @Default('') String coreMlFamilyId,

    /// CoreML 模型变体文件名；空串表示该族第一个变体。
    @JsonKey(fromJson: _readText) @Default('') String coreMlVariantFileName,
    @JsonKey(fromJson: _readAndroidNcnnMode)
    @Default(AndroidNcnnModelConfig.defaultMode)
    AndroidNcnnMode androidNcnnMode,
    @JsonKey(fromJson: _readAndroidNcnnNoise)
    @Default(AndroidNcnnModelConfig.defaultNoise)
    AndroidNcnnNoise androidNcnnNoise,
    @JsonKey(fromJson: _readAndroidNcnnMode)
    @Default(AndroidNcnnModelConfig.defaultMode)
    AndroidNcnnMode desktopNcnnMode,
    @JsonKey(fromJson: _readAndroidNcnnNoise)
    @Default(AndroidNcnnModelConfig.defaultNoise)
    AndroidNcnnNoise desktopNcnnNoise,
    @Default(false) bool ohosUseCpu,
  }) = _LocalRealSrPreference;

  factory LocalRealSrPreference.fromJson(Map<String, dynamic> json) =>
      _$LocalRealSrPreferenceFromJson(json);

  /// 没有自定义并发数时为 null（表示用平台推荐值）。
  int? get concurrencyOrNull => concurrency <= 0 ? null : concurrency;

  /// 没有指定模型族时为 null。
  String? get coreMlFamilyIdOrNull => _nullIfEmpty(coreMlFamilyId);

  /// 没有指定模型变体时为 null。
  String? get coreMlVariantFileNameOrNull =>
      _nullIfEmpty(coreMlVariantFileName);
}

/// 更新提醒相关状态。
@freezed
abstract class LocalUpdatePreference with _$LocalUpdatePreference {
  const LocalUpdatePreference._();

  const factory LocalUpdatePreference({
    /// 「一周内不再提醒」截止时间（毫秒时间戳）；0 表示没有静默期。
    @JsonKey(fromJson: _readSnoozeUntilMs) @Default(0) int snoozeUntilMs,

    /// 已查看过更新日志的版本号；空串表示没有。
    @JsonKey(fromJson: _readText) @Default('') String changelogSeenVersion,
  }) = _LocalUpdatePreference;

  factory LocalUpdatePreference.fromJson(Map<String, dynamic> json) =>
      _$LocalUpdatePreferenceFromJson(json);

  /// 没有静默期时为 null。
  int? get snoozeUntilMsOrNull => snoozeUntilMs > 0 ? snoozeUntilMs : null;

  /// 没有记录已读版本时为 null。
  String? get changelogSeenVersionOrNull => _nullIfEmpty(changelogSeenVersion);
}

/// 桌面端窗口状态。
@freezed
abstract class LocalDesktopWindowPreference
    with _$LocalDesktopWindowPreference {
  const factory LocalDesktopWindowPreference({
    @Default(false) bool maximized,
    @JsonKey(fromJson: _readDesktopCloseBehavior)
    @Default(DesktopCloseBehavior.ask)
    DesktopCloseBehavior closeBehavior,
  }) = _LocalDesktopWindowPreference;

  factory LocalDesktopWindowPreference.fromJson(Map<String, dynamic> json) =>
      _$LocalDesktopWindowPreferenceFromJson(json);
}

/// 自定义字重字体。
@freezed
abstract class LocalFontPreference with _$LocalFontPreference {
  const LocalFontPreference._();

  const factory LocalFontPreference({
    /// 字重（100-900）到字体文件路径。
    @JsonKey(fromJson: _readFontPaths, toJson: _writeFontPaths)
    @Default(<int, String>{})
    Map<int, String> profilePaths,
  }) = _LocalFontPreference;

  factory LocalFontPreference.fromJson(Map<String, dynamic> json) =>
      _$LocalFontPreferenceFromJson(json);

  /// 某个字重没配字体时返回 null。
  String? pathForWeight(int weight) => _nullIfEmpty(profilePaths[weight]);
}

/// 同步设置块元数据。
@freezed
abstract class LocalSyncPreference with _$LocalSyncPreference {
  const LocalSyncPreference._();

  const factory LocalSyncPreference({
    /// 同步设置块元数据 JSON，由同步服务自己解析；空串表示没有。
    @JsonKey(fromJson: _readText) @Default('') String settingsBlockMetaJson,
  }) = _LocalSyncPreference;

  factory LocalSyncPreference.fromJson(Map<String, dynamic> json) =>
      _$LocalSyncPreferenceFromJson(json);

  /// 没有元数据时为 null。
  String? get settingsBlockMetaJsonOrNull =>
      _nullIfEmpty(settingsBlockMetaJson);
}

/// 搜索订阅相关状态（只在本机生效，不随配置同步）。
@freezed
abstract class LocalSearchSubscriptionPreference
    with _$LocalSearchSubscriptionPreference {
  const LocalSearchSubscriptionPreference._();

  const factory LocalSearchSubscriptionPreference({
    /// 首次订阅时「排序要选按时间从新到旧」的 5 秒强制提醒是否已完成。
    /// 只有完整看完倒计时并确认才会置位，中途关闭对话框不置位。
    @Default(false) bool sortReminderCompleted,
  }) = _LocalSearchSubscriptionPreference;

  factory LocalSearchSubscriptionPreference.fromJson(
    Map<String, dynamic> json,
  ) => _$LocalSearchSubscriptionPreferenceFromJson(json);
}

/// 本机偏好快照。
///
/// 按领域分块，每块自己负责 JSON 形态；整体序列化成
/// [localPreferenceStoreKey] 一个键。
@freezed
abstract class LocalPreferenceState with _$LocalPreferenceState {
  const factory LocalPreferenceState({
    @JsonKey(fromJson: _readBookshelf)
    @Default(LocalBookshelfPreference())
    LocalBookshelfPreference bookshelf,
    @JsonKey(fromJson: _readWebtoon)
    @Default(LocalWebtoonPreference())
    LocalWebtoonPreference webtoon,
    @JsonKey(fromJson: _readPluginHome)
    @Default(LocalPluginHomePreference())
    LocalPluginHomePreference pluginHome,
    @JsonKey(fromJson: _readRealSr)
    @Default(LocalRealSrPreference())
    LocalRealSrPreference realSr,
    @JsonKey(fromJson: _readUpdate)
    @Default(LocalUpdatePreference())
    LocalUpdatePreference update,
    @JsonKey(fromJson: _readDesktopWindow)
    @Default(LocalDesktopWindowPreference())
    LocalDesktopWindowPreference desktopWindow,
    @JsonKey(fromJson: _readFont)
    @Default(LocalFontPreference())
    LocalFontPreference font,
    @JsonKey(fromJson: _readSync)
    @Default(LocalSyncPreference())
    LocalSyncPreference sync,
    @JsonKey(fromJson: _readSearchSubscription)
    @Default(LocalSearchSubscriptionPreference())
    LocalSearchSubscriptionPreference searchSubscription,
  }) = _LocalPreferenceState;

  factory LocalPreferenceState.fromJson(Map<String, dynamic> json) =>
      _$LocalPreferenceStateFromJson(json);
}

// ---------------------------------------------------------------------------
// JSON 读取：字段被写坏时退回默认值，不让一条脏数据拖垮整个本机偏好
// ---------------------------------------------------------------------------

String? _nullIfEmpty(String? value) {
  if (value == null) return null;
  final text = value.trim();
  return text.isEmpty ? null : text;
}

Map<String, dynamic> _readMap(Object? value) {
  if (value is Map) return Map<String, dynamic>.from(value);
  return <String, dynamic>{};
}

int? _readInt(Object? value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value.trim());
  return null;
}

String _readText(Object? value) {
  if (value is! String) return '';
  return value.trim();
}

T _readEnum<T extends Enum>(List<T> values, Object? raw, T fallback) {
  if (raw is! String) return fallback;
  final name = raw.trim();
  if (name.isEmpty) return fallback;
  for (final value in values) {
    if (value.name == name) return value;
  }
  return fallback;
}

int _readGridColumns(Object? value) =>
    normalizeBookshelfGridColumns(_readInt(value) ?? 0);

int _readSpeedPercent(Object? value) => normalizeWebtoonScrollSpeedPercent(
  _readInt(value) ?? defaultWebtoonScrollSpeedPercent,
);

int _readConcurrency(Object? value) {
  final concurrency = _readInt(value);
  return concurrency == null || concurrency <= 0 ? 0 : concurrency;
}

int _readTileSize(Object? value) {
  final tileSize = _readInt(value);
  return tileSize == null || tileSize <= 0 ? defaultRealSrTileSize : tileSize;
}

int _readSnoozeUntilMs(Object? value) {
  final snoozeUntilMs = _readInt(value);
  return snoozeUntilMs == null || snoozeUntilMs < 0 ? 0 : snoozeUntilMs;
}

RealSrResolutionThreshold _readResolutionThreshold(Object? value) => _readEnum(
  RealSrResolutionThreshold.values,
  value,
  RealSrResolutionThreshold.p720,
);

RealSrNoiseLevel _readNoiseLevel(Object? value) =>
    _readEnum(RealSrNoiseLevel.values, value, RealSrNoiseLevel.conservative);

AndroidNcnnMode _readAndroidNcnnMode(Object? value) => _readEnum(
  AndroidNcnnMode.values,
  value,
  AndroidNcnnModelConfig.defaultMode,
);

AndroidNcnnNoise _readAndroidNcnnNoise(Object? value) => _readEnum(
  AndroidNcnnNoise.values,
  value,
  AndroidNcnnModelConfig.defaultNoise,
);

DesktopCloseBehavior _readDesktopCloseBehavior(Object? value) =>
    _readEnum(DesktopCloseBehavior.values, value, DesktopCloseBehavior.ask);

Map<int, String> _readFontPaths(Object? value) {
  if (value is! Map) return const <int, String>{};
  final result = <int, String>{};
  for (final entry in value.entries) {
    final weight = _readInt(entry.key);
    final path = _readText(entry.value);
    if (weight == null || path.isEmpty) continue;
    if (weight < 100 || weight > 900) continue;
    result[weight] = path;
  }
  return result;
}

Map<String, String> _writeFontPaths(Map<int, String> value) => <String, String>{
  for (final entry in value.entries) '${entry.key}': entry.value,
};

LocalBookshelfPreference _readBookshelf(Object? value) =>
    LocalBookshelfPreference.fromJson(_readMap(value));

LocalWebtoonPreference _readWebtoon(Object? value) =>
    LocalWebtoonPreference.fromJson(_readMap(value));

LocalPluginHomePreference _readPluginHome(Object? value) =>
    LocalPluginHomePreference.fromJson(_readMap(value));

LocalRealSrPreference _readRealSr(Object? value) =>
    LocalRealSrPreference.fromJson(_readMap(value));

LocalUpdatePreference _readUpdate(Object? value) =>
    LocalUpdatePreference.fromJson(_readMap(value));

LocalDesktopWindowPreference _readDesktopWindow(Object? value) =>
    LocalDesktopWindowPreference.fromJson(_readMap(value));

LocalFontPreference _readFont(Object? value) =>
    LocalFontPreference.fromJson(_readMap(value));

LocalSyncPreference _readSync(Object? value) =>
    LocalSyncPreference.fromJson(_readMap(value));

LocalSearchSubscriptionPreference _readSearchSubscription(Object? value) =>
    LocalSearchSubscriptionPreference.fromJson(_readMap(value));

/// 本机偏好：`LocalPreferenceState` 的唯一读写入口。
///
/// - 存储：只用一个 `SharedPreferences` 键 [localPreferenceStoreKey]（JSON）。
/// - 迁移：首次加载时把历史散落键合并进统一键并清理，见 [_migrate]。
/// - 访问：应用启动时 [ensureLoaded] 一次，之后 UI 走
///   [localPreferenceProvider]，无 `WidgetRef` 的服务直接用 [instance] /
///   [ensureLoaded]。
class LocalPreferenceStore {
  LocalPreferenceStore._();

  static LocalPreferenceStore? _instance;

  /// 进程级单例：`main()` 会在启动期加载它，测试里也可以直接读写。
  static LocalPreferenceStore get instance =>
      _instance ??= LocalPreferenceStore._();

  /// 保证单例已从磁盘加载（含一次性迁移），反复调用只真正执行一次。
  static Future<LocalPreferenceStore> ensureLoaded() async {
    final store = instance;
    await store.load();
    return store;
  }

  /// 只给测试用：丢掉单例，下次访问会重新从 `SharedPreferences` 读取。
  @visibleForTesting
  static void resetForTest() {
    final store = _instance;
    _instance = null;
    if (store != null) {
      store._disposed = true;
      store._listeners.clear();
    }
  }

  LocalPreferenceState _state = const LocalPreferenceState();
  LocalPreferenceState get state => _state;

  final Set<VoidCallback> _listeners = <VoidCallback>{};
  bool _disposed = false;

  SharedPreferences? _prefs;
  Future<void>? _loading;

  /// 写盘串行化：连续更新按变更顺序落盘，最终磁盘内容一定等于最新状态。
  Future<void> _pendingWrite = Future<void>.value();

  void addListener(VoidCallback listener) {
    if (_disposed) return;
    _listeners.add(listener);
  }

  void removeListener(VoidCallback listener) {
    _listeners.remove(listener);
  }

  void _setState(LocalPreferenceState next) {
    if (_disposed) return;
    _state = next;
    for (final listener in List<VoidCallback>.of(_listeners)) {
      listener();
    }
  }

  /// 幂等加载；并发调用共享同一次读取。
  Future<void> load() => _loading ??= _load();

  Future<void> _load() async {
    LocalPreferenceState next;
    try {
      next = await _readAndMigrate();
    } catch (error, stackTrace) {
      // 本机偏好损坏或存储不可用时退回默认值，不能让启动路径崩溃。
      debugPrint('本机偏好读取失败，已回退默认值: $error\n$stackTrace');
      next = const LocalPreferenceState();
    }
    if (_disposed) return;
    _setState(next);
  }

  Future<SharedPreferences> _ensurePrefs() async =>
      _prefs ??= await SharedPreferences.getInstance();

  Future<LocalPreferenceState> _readAndMigrate() async {
    final prefs = await _ensurePrefs();
    final migrated = prefs.getBool(localPreferenceMigratedKey) ?? false;
    if (migrated) return _decode(prefs.getString(localPreferenceStoreKey));
    return _migrate(prefs);
  }

  LocalPreferenceState _decode(String? raw) {
    if (raw == null || raw.trim().isEmpty) return const LocalPreferenceState();
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return const LocalPreferenceState();
      return LocalPreferenceState.fromJson(Map<String, dynamic>.from(decoded));
    } catch (error) {
      debugPrint('本机偏好 JSON 解析失败，已回退默认值: $error');
      return const LocalPreferenceState();
    }
  }

  /// 一次性迁移：把历史散落键合并进统一 JSON 键，再清理已迁入的旧键。
  ///
  /// 只删确实读到值的键，`breeze_app_client_mode` / `breeze_server_url` /
  /// `sync.device_id` 这些必须在 `runApp` 之前独立读取的键不在迁移范围内。
  Future<LocalPreferenceState> _migrate(SharedPreferences prefs) async {
    // 兼容「统一键已写入、迁移标记丢失」的中间态：以统一键为底再叠加旧键。
    var migratedState = _decode(prefs.getString(localPreferenceStoreKey));
    final consumedKeys = <String>[];

    T? take<T>(String key) {
      final value = prefs.get(key);
      if (value is! T) return null;
      consumedKeys.add(key);
      return value;
    }

    final bookshelf = migratedState.bookshelf;
    final webtoon = migratedState.webtoon;
    final pluginHome = migratedState.pluginHome;
    final realSr = migratedState.realSr;
    final update = migratedState.update;
    final desktopWindow = migratedState.desktopWindow;
    final font = migratedState.font;
    final sync = migratedState.sync;
    // 搜索订阅提醒状态没有历史散落键，直接沿用统一键里的现值。
    final searchSubscription = migratedState.searchSubscription;

    var gridColumns = bookshelf.gridColumns;
    var limitEnabled = webtoon.limitEnabled;
    var speedPercent = webtoon.speedPercent;
    var homePluginId = pluginHome.homePluginId;
    var cloudFavoritePluginId = pluginHome.cloudFavoritePluginId;
    var autoUpscale = realSr.autoUpscale;
    var resolutionThreshold = realSr.resolutionThreshold;
    var concurrency = realSr.concurrency;
    var tileSize = realSr.tileSize;
    var noiseLevel = realSr.noiseLevel;
    var coreMlFamilyId = realSr.coreMlFamilyId;
    var coreMlVariantFileName = realSr.coreMlVariantFileName;
    var androidNcnnMode = realSr.androidNcnnMode;
    var androidNcnnNoise = realSr.androidNcnnNoise;
    var desktopNcnnMode = realSr.desktopNcnnMode;
    var desktopNcnnNoise = realSr.desktopNcnnNoise;
    var ohosUseCpu = realSr.ohosUseCpu;
    var snoozeUntilMs = update.snoozeUntilMs;
    var changelogSeenVersion = update.changelogSeenVersion;
    var maximized = desktopWindow.maximized;
    var closeBehavior = desktopWindow.closeBehavior;
    final profilePaths = Map<int, String>.from(font.profilePaths);
    var settingsBlockMetaJson = sync.settingsBlockMetaJson;

    final legacyGridColumns = take<int>(_legacyGridColumnsKey);
    if (legacyGridColumns != null) {
      gridColumns = legacyGridColumns;
    }

    final legacyLimit = take<bool>(_legacyWebtoonLimitKey);
    if (legacyLimit != null) {
      limitEnabled = legacyLimit;
    }
    final legacySpeed = take<int>(_legacyWebtoonSpeedKey);
    if (legacySpeed != null) {
      speedPercent = legacySpeed;
    }

    final legacyHomePlugin = take<String>(_legacyHomePluginKey);
    if (legacyHomePlugin != null) {
      homePluginId = legacyHomePlugin;
    }
    final legacyCloudPlugin = take<String>(_legacyCloudFavoritePluginKey);
    if (legacyCloudPlugin != null) {
      cloudFavoritePluginId = legacyCloudPlugin;
    }

    final legacyAutoUpscale = take<bool>(_legacyRealSrAutoUpscaleKey);
    if (legacyAutoUpscale != null) {
      autoUpscale = legacyAutoUpscale;
    }
    final legacyThreshold = take<String>(_legacyRealSrResolutionThresholdKey);
    if (legacyThreshold != null) {
      resolutionThreshold = _readEnum(
        RealSrResolutionThreshold.values,
        legacyThreshold,
        resolutionThreshold,
      );
    }
    final legacyConcurrency = take<int>(_legacyRealSrConcurrencyKey);
    if (legacyConcurrency != null) {
      concurrency = legacyConcurrency;
    }
    final legacyTileSize = take<int>(_legacyRealSrTileSizeKey);
    if (legacyTileSize != null) {
      tileSize = legacyTileSize;
    }
    final legacyNoiseLevel = take<String>(_legacyRealSrNoiseLevelKey);
    if (legacyNoiseLevel != null) {
      noiseLevel = _readEnum(
        RealSrNoiseLevel.values,
        legacyNoiseLevel,
        noiseLevel,
      );
    }
    final legacyCoreMlFamily = take<String>(_legacyRealSrCoreMlFamilyKey);
    if (legacyCoreMlFamily != null) {
      coreMlFamilyId = legacyCoreMlFamily;
    }
    final legacyCoreMlVariant = take<String>(_legacyRealSrCoreMlVariantKey);
    if (legacyCoreMlVariant != null) {
      coreMlVariantFileName = legacyCoreMlVariant;
    }
    final legacyAndroidMode = take<String>(_legacyRealSrAndroidNcnnModeKey);
    if (legacyAndroidMode != null) {
      androidNcnnMode = _readEnum(
        AndroidNcnnMode.values,
        legacyAndroidMode,
        androidNcnnMode,
      );
    }
    final legacyAndroidNoise = take<String>(_legacyRealSrAndroidNcnnNoiseKey);
    if (legacyAndroidNoise != null) {
      androidNcnnNoise = _readEnum(
        AndroidNcnnNoise.values,
        legacyAndroidNoise,
        androidNcnnNoise,
      );
    }
    final legacyDesktopMode = take<String>(_legacyRealSrDesktopNcnnModeKey);
    if (legacyDesktopMode != null) {
      desktopNcnnMode = _readEnum(
        AndroidNcnnMode.values,
        legacyDesktopMode,
        desktopNcnnMode,
      );
    }
    final legacyDesktopNoise = take<String>(_legacyRealSrDesktopNcnnNoiseKey);
    if (legacyDesktopNoise != null) {
      desktopNcnnNoise = _readEnum(
        AndroidNcnnNoise.values,
        legacyDesktopNoise,
        desktopNcnnNoise,
      );
    }
    final legacyOhosUseCpu = take<bool>(_legacyRealSrOhosUseCpuKey);
    if (legacyOhosUseCpu != null) {
      ohosUseCpu = legacyOhosUseCpu;
    }

    final legacySnoozeUntil = take<int>(_legacyUpdateSnoozeKey);
    if (legacySnoozeUntil != null) {
      snoozeUntilMs = legacySnoozeUntil;
    }
    final legacyChangelogSeen = take<String>(_legacyChangelogSeenKey);
    if (legacyChangelogSeen != null) {
      changelogSeenVersion = legacyChangelogSeen;
    }

    final legacyMaximized = take<bool>(_legacyWindowMaximizedKey);
    if (legacyMaximized != null) {
      maximized = legacyMaximized;
    }
    final legacyCloseBehavior = take<String>(_legacyCloseBehaviorKey);
    if (legacyCloseBehavior != null) {
      closeBehavior = _readEnum(
        DesktopCloseBehavior.values,
        legacyCloseBehavior,
        closeBehavior,
      );
    }

    for (final entry in _legacyFontKeys.entries) {
      final path = take<String>(entry.value);
      final normalized = _nullIfEmpty(path);
      if (normalized == null) continue;
      profilePaths[entry.key] = normalized;
    }

    final legacyBlockMeta = take<String>(_legacySyncBlockMetaKey);
    if (legacyBlockMeta != null) {
      settingsBlockMetaJson = legacyBlockMeta;
    }

    // 旧键可能是任意历史值，统一过一遍 JSON 读取器，保证迁移后的状态合法。
    migratedState = LocalPreferenceState(
      bookshelf: LocalBookshelfPreference(
        gridColumns: _readGridColumns(gridColumns),
      ),
      webtoon: LocalWebtoonPreference(
        limitEnabled: limitEnabled,
        speedPercent: _readSpeedPercent(speedPercent),
      ),
      pluginHome: LocalPluginHomePreference(
        homePluginId: _readText(homePluginId),
        cloudFavoritePluginId: _readText(cloudFavoritePluginId),
      ),
      realSr: LocalRealSrPreference(
        autoUpscale: autoUpscale,
        resolutionThreshold: resolutionThreshold,
        concurrency: _readConcurrency(concurrency),
        tileSize: _readTileSize(tileSize),
        noiseLevel: noiseLevel,
        coreMlFamilyId: _readText(coreMlFamilyId),
        coreMlVariantFileName: _readText(coreMlVariantFileName),
        androidNcnnMode: androidNcnnMode,
        androidNcnnNoise: androidNcnnNoise,
        desktopNcnnMode: desktopNcnnMode,
        desktopNcnnNoise: desktopNcnnNoise,
        ohosUseCpu: ohosUseCpu,
      ),
      update: LocalUpdatePreference(
        snoozeUntilMs: _readSnoozeUntilMs(snoozeUntilMs),
        changelogSeenVersion: _readText(changelogSeenVersion),
      ),
      desktopWindow: LocalDesktopWindowPreference(
        maximized: maximized,
        closeBehavior: closeBehavior,
      ),
      font: LocalFontPreference(profilePaths: _readFontPaths(profilePaths)),
      sync: LocalSyncPreference(
        settingsBlockMetaJson: _readText(settingsBlockMetaJson),
      ),
      searchSubscription: searchSubscription,
    );
    _state = migratedState;

    await _write(prefs, migratedState);
    await prefs.setBool(localPreferenceMigratedKey, true);
    for (final key in consumedKeys) {
      await prefs.remove(key);
    }
    return migratedState;
  }

  Future<void> _write(SharedPreferences prefs, LocalPreferenceState state) =>
      prefs.setString(localPreferenceStoreKey, jsonEncode(state.toJson()));

  /// 更新状态并落盘：先同步通知监听方让 UI 立刻响应，再排队写盘。
  ///
  /// 值没变化时不写盘也不广播。
  Future<void> _update(
    LocalPreferenceState Function(LocalPreferenceState current) changed,
  ) async {
    await load();
    if (_disposed) return;
    final next = changed(_state);
    if (next == _state) return;
    _setState(next);
    await _enqueueWrite(next);
  }

  Future<void> _enqueueWrite(LocalPreferenceState snapshot) {
    _pendingWrite = _pendingWrite.then((_) async {
      try {
        final prefs = await _ensurePrefs();
        await _write(prefs, snapshot);
      } catch (error, stackTrace) {
        debugPrint('本机偏好保存失败: $error\n$stackTrace');
      }
    });
    return _pendingWrite;
  }

  /// 书架网格列数（0 自适应，2-5 固定列数）。
  Future<void> setBookshelfGridColumns(int value) => _update(
    (current) => current.copyWith(
      bookshelf: current.bookshelf.copyWith(
        gridColumns: normalizeBookshelfGridColumns(value),
      ),
    ),
  );

  /// 条漫手动滑动限速设置；只改传入的字段。
  Future<void> setWebtoonScroll({bool? limitEnabled, int? speedPercent}) =>
      _update((current) {
        final webtoon = current.webtoon;
        return current.copyWith(
          webtoon: LocalWebtoonPreference(
            limitEnabled: limitEnabled ?? webtoon.limitEnabled,
            speedPercent: speedPercent == null
                ? webtoon.speedPercent
                : normalizeWebtoonScrollSpeedPercent(speedPercent),
          ),
        );
      });

  /// 插件首页记住的插件；[pluginId] 为 null 表示清空。
  Future<void> setHomePluginId(String? pluginId) => _update(
    (current) => current.copyWith(
      pluginHome: current.pluginHome.copyWith(homePluginId: pluginId ?? ''),
    ),
  );

  /// 云端收藏页记住的插件；[pluginId] 为 null 表示清空。
  Future<void> setCloudFavoritePluginId(String? pluginId) => _update(
    (current) => current.copyWith(
      pluginHome: current.pluginHome.copyWith(
        cloudFavoritePluginId: pluginId ?? '',
      ),
    ),
  );

  /// RealSR 自动放大开关。
  Future<void> setRealSrAutoUpscale(bool value) => _update(
    (current) =>
        current.copyWith(realSr: current.realSr.copyWith(autoUpscale: value)),
  );

  /// RealSR 分辨率阈值。
  Future<void> setRealSrResolutionThreshold(RealSrResolutionThreshold value) =>
      _update(
        (current) => current.copyWith(
          realSr: current.realSr.copyWith(resolutionThreshold: value),
        ),
      );

  /// RealSR 并发数；传 null 恢复平台推荐值。
  Future<void> setRealSrConcurrency(int? value) => _update(
    (current) => current.copyWith(
      realSr: current.realSr.copyWith(
        concurrency: value == null || value <= 0 ? 0 : value,
      ),
    ),
  );

  /// RealSR 瓦片尺寸。
  Future<void> setRealSrTileSize(int value) => _update(
    (current) => current.copyWith(
      realSr: current.realSr.copyWith(
        tileSize: value <= 0 ? defaultRealSrTileSize : value,
      ),
    ),
  );

  /// RealSR 降噪档位。
  Future<void> setRealSrNoiseLevel(RealSrNoiseLevel value) => _update(
    (current) =>
        current.copyWith(realSr: current.realSr.copyWith(noiseLevel: value)),
  );

  /// CoreML 模型族 id；null 表示默认族。
  Future<void> setRealSrCoreMlFamilyId(String? value) => _update(
    (current) => current.copyWith(
      realSr: current.realSr.copyWith(coreMlFamilyId: value ?? ''),
    ),
  );

  /// CoreML 模型变体文件名；null 表示该族第一个变体。
  Future<void> setRealSrCoreMlVariantFileName(String? value) => _update(
    (current) => current.copyWith(
      realSr: current.realSr.copyWith(coreMlVariantFileName: value ?? ''),
    ),
  );

  /// Android NCNN 超分模式。
  Future<void> setRealSrAndroidNcnnMode(AndroidNcnnMode value) => _update(
    (current) => current.copyWith(
      realSr: current.realSr.copyWith(androidNcnnMode: value),
    ),
  );

  /// Android NCNN 降噪档位。
  Future<void> setRealSrAndroidNcnnNoise(AndroidNcnnNoise value) => _update(
    (current) => current.copyWith(
      realSr: current.realSr.copyWith(androidNcnnNoise: value),
    ),
  );

  /// 桌面端 NCNN 超分模式。
  Future<void> setRealSrDesktopNcnnMode(AndroidNcnnMode value) => _update(
    (current) => current.copyWith(
      realSr: current.realSr.copyWith(desktopNcnnMode: value),
    ),
  );

  /// 桌面端 NCNN 降噪档位。
  Future<void> setRealSrDesktopNcnnNoise(AndroidNcnnNoise value) => _update(
    (current) => current.copyWith(
      realSr: current.realSr.copyWith(desktopNcnnNoise: value),
    ),
  );

  /// OHOS 是否用 CPU 超分。
  Future<void> setRealSrOhosUseCpu(bool value) => _update(
    (current) =>
        current.copyWith(realSr: current.realSr.copyWith(ohosUseCpu: value)),
  );

  /// 「一周内不再提醒」截止时间；null 表示取消静默期。
  Future<void> setUpdateSnoozeUntilMs(int? value) => _update(
    (current) => current.copyWith(
      update: current.update.copyWith(
        snoozeUntilMs: value == null || value <= 0 ? 0 : value,
      ),
    ),
  );

  /// 已查看过更新日志的版本号。
  Future<void> setChangelogSeenVersion(String? value) => _update(
    (current) => current.copyWith(
      update: current.update.copyWith(changelogSeenVersion: value ?? ''),
    ),
  );

  /// 桌面端窗口最大化状态。
  Future<void> setDesktopWindowMaximized(bool value) => _update(
    (current) => current.copyWith(
      desktopWindow: current.desktopWindow.copyWith(maximized: value),
    ),
  );

  /// 桌面端关闭窗口行为。
  Future<void> setDesktopCloseBehavior(DesktopCloseBehavior value) => _update(
    (current) => current.copyWith(
      desktopWindow: current.desktopWindow.copyWith(closeBehavior: value),
    ),
  );

  /// 设置某个字重的自定义字体；[path] 为空表示清空该字重。
  Future<void> setFontProfilePath(int weight, String? path) => _update((
    current,
  ) {
    final normalized = path?.trim() ?? '';
    final next = Map<int, String>.from(current.font.profilePaths);
    if (normalized.isEmpty) {
      next.remove(weight);
    } else {
      next[weight] = normalized;
    }
    return current.copyWith(font: current.font.copyWith(profilePaths: next));
  });

  /// 清空全部自定义字体。
  Future<void> clearFontProfiles() => _update(
    (current) => current.copyWith(
      font: current.font.copyWith(profilePaths: const <int, String>{}),
    ),
  );

  /// 同步设置块元数据（JSON 字符串），由同步服务自行解析。
  Future<void> setSyncSettingsBlockMetaJson(String? value) => _update(
    (current) => current.copyWith(
      sync: current.sync.copyWith(settingsBlockMetaJson: value ?? ''),
    ),
  );

  /// 首次订阅的「排序要选按时间从新到旧」提醒已完整看完（含 5 秒倒计时）。
  Future<void> markSearchSubscriptionSortReminderCompleted() => _update(
    (current) => current.copyWith(
      searchSubscription: current.searchSubscription.copyWith(
        sortReminderCompleted: true,
      ),
    ),
  );
}

/// 本机偏好的 Riverpod Notifier，同步镜像 [LocalPreferenceStore] 状态。
@Riverpod(keepAlive: true)
class LocalPreference extends _$LocalPreference {
  @override
  LocalPreferenceState build() {
    final store = LocalPreferenceStore.instance;
    void listener() {
      state = store.state;
    }

    store.addListener(listener);
    ref.onDispose(() => store.removeListener(listener));
    return store.state;
  }

  Future<void> setBookshelfGridColumns(int value) =>
      LocalPreferenceStore.instance.setBookshelfGridColumns(value);

  Future<void> setWebtoonScroll({bool? limitEnabled, int? speedPercent}) =>
      LocalPreferenceStore.instance.setWebtoonScroll(
        limitEnabled: limitEnabled,
        speedPercent: speedPercent,
      );

  Future<void> setHomePluginId(String? pluginId) =>
      LocalPreferenceStore.instance.setHomePluginId(pluginId);

  Future<void> setCloudFavoritePluginId(String? pluginId) =>
      LocalPreferenceStore.instance.setCloudFavoritePluginId(pluginId);

  Future<void> setRealSrAutoUpscale(bool value) =>
      LocalPreferenceStore.instance.setRealSrAutoUpscale(value);

  Future<void> setRealSrResolutionThreshold(RealSrResolutionThreshold value) =>
      LocalPreferenceStore.instance.setRealSrResolutionThreshold(value);

  Future<void> setRealSrConcurrency(int? value) =>
      LocalPreferenceStore.instance.setRealSrConcurrency(value);

  Future<void> setRealSrTileSize(int value) =>
      LocalPreferenceStore.instance.setRealSrTileSize(value);

  Future<void> setRealSrNoiseLevel(RealSrNoiseLevel value) =>
      LocalPreferenceStore.instance.setRealSrNoiseLevel(value);

  Future<void> setRealSrCoreMlFamilyId(String? value) =>
      LocalPreferenceStore.instance.setRealSrCoreMlFamilyId(value);

  Future<void> setRealSrCoreMlVariantFileName(String? value) =>
      LocalPreferenceStore.instance.setRealSrCoreMlVariantFileName(value);

  Future<void> setRealSrAndroidNcnnMode(AndroidNcnnMode value) =>
      LocalPreferenceStore.instance.setRealSrAndroidNcnnMode(value);

  Future<void> setRealSrAndroidNcnnNoise(AndroidNcnnNoise value) =>
      LocalPreferenceStore.instance.setRealSrAndroidNcnnNoise(value);

  Future<void> setRealSrDesktopNcnnMode(AndroidNcnnMode value) =>
      LocalPreferenceStore.instance.setRealSrDesktopNcnnMode(value);

  Future<void> setRealSrDesktopNcnnNoise(AndroidNcnnNoise value) =>
      LocalPreferenceStore.instance.setRealSrDesktopNcnnNoise(value);

  Future<void> setRealSrOhosUseCpu(bool value) =>
      LocalPreferenceStore.instance.setRealSrOhosUseCpu(value);

  Future<void> setUpdateSnoozeUntilMs(int? value) =>
      LocalPreferenceStore.instance.setUpdateSnoozeUntilMs(value);

  Future<void> setChangelogSeenVersion(String? value) =>
      LocalPreferenceStore.instance.setChangelogSeenVersion(value);

  Future<void> setDesktopWindowMaximized(bool value) =>
      LocalPreferenceStore.instance.setDesktopWindowMaximized(value);

  Future<void> setDesktopCloseBehavior(DesktopCloseBehavior value) =>
      LocalPreferenceStore.instance.setDesktopCloseBehavior(value);

  Future<void> setFontProfilePath(int weight, String? path) =>
      LocalPreferenceStore.instance.setFontProfilePath(weight, path);

  Future<void> clearFontProfiles() =>
      LocalPreferenceStore.instance.clearFontProfiles();

  Future<void> setSyncSettingsBlockMetaJson(String? value) =>
      LocalPreferenceStore.instance.setSyncSettingsBlockMetaJson(value);

  Future<void> markSearchSubscriptionSortReminderCompleted() =>
      LocalPreferenceStore.instance
          .markSearchSubscriptionSortReminderCompleted();
}

const String _legacyGridColumnsKey = 'bookshelf_grid_columns';
const String _legacyWebtoonLimitKey = 'webtoon_scroll_limit_enabled';
const String _legacyWebtoonSpeedKey = 'webtoon_scroll_speed_percent';
const String _legacyHomePluginKey = 'homePluginId';
const String _legacyCloudFavoritePluginKey = 'cloudFavoritePluginId';
const String _legacyRealSrAutoUpscaleKey = 'realsr_auto_upscale';
const String _legacyRealSrResolutionThresholdKey =
    'realsr_resolution_threshold';
const String _legacyRealSrConcurrencyKey = 'realsr_concurrency';
const String _legacyRealSrTileSizeKey = 'realsr_tile_size';
const String _legacyRealSrNoiseLevelKey = 'realsr_noise_level';
const String _legacyRealSrCoreMlFamilyKey = 'realsr_coreml_family';
const String _legacyRealSrCoreMlVariantKey = 'realsr_coreml_variant';
const String _legacyRealSrAndroidNcnnModeKey = 'realsr_android_ncnn_mode';
const String _legacyRealSrAndroidNcnnNoiseKey = 'realsr_android_ncnn_noise';
const String _legacyRealSrDesktopNcnnModeKey = 'realsr_desktop_ncnn_mode';
const String _legacyRealSrDesktopNcnnNoiseKey = 'realsr_desktop_ncnn_noise';
const String _legacyRealSrOhosUseCpuKey = 'realsr_ohos_use_cpu';
const String _legacyUpdateSnoozeKey = 'update_snooze_until_ms';
const String _legacyChangelogSeenKey = 'changelog_seen_version';
const String _legacyWindowMaximizedKey = 'desktop_window_maximized';
const String _legacyCloseBehaviorKey = 'desktop_close_behavior';
const String _legacySyncBlockMetaKey = 'sync.settings.block.meta.v3';

const Map<int, String> _legacyFontKeys = <int, String>{
  100: 'font_profile_w100',
  200: 'font_profile_w200',
  300: 'font_profile_w300',
  400: 'font_profile_w400',
  500: 'font_profile_w500',
  600: 'font_profile_w600',
  700: 'font_profile_w700',
  800: 'font_profile_w800',
  900: 'font_profile_w900',
};
