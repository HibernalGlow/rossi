import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/config/global/setting_updated_at.dart';
import 'package:zephyr/i18n/i18n_helper.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/main.dart';
import 'package:zephyr/network/server/server_endpoint.dart';
import 'package:zephyr/ui/theme/calm_theme.dart';

part 'global_setting_provider.g.dart';

/// 全局设置：`GlobalSettingState` 的唯一读写入口。
///
/// - 存储：SQLite `user_settings.global_setting`（JSON）。
/// - 镜像：每次变更都同步写回 [globalSetting] 进程级快照，供路由构建器、
///   同步服务等拿不到 `WidgetRef` 的地方直读。
/// - 访问：启动期 [ensureLoaded] 一次；UI 订阅
///   [globalSettingNotifierProvider]，服务层直接用 [instance]。
class GlobalSettingStore {
  GlobalSettingStore._();

  static GlobalSettingStore? _instance;

  /// 进程级单例：`main()` 会在启动期加载它，测试里也可以直接读写。
  static GlobalSettingStore get instance =>
      _instance ??= GlobalSettingStore._();

  /// 保证单例已从数据库加载，反复调用只真正执行一次。
  static Future<GlobalSettingStore> ensureLoaded() async {
    final store = instance;
    await store.load();
    return store;
  }

  /// 只给测试用：丢掉单例并把进程级快照复位到默认值。
  @visibleForTesting
  static void resetForTest() {
    final store = _instance;
    _instance = null;
    if (store != null) {
      store._disposed = true;
      store._listeners.clear();
    }
    updateGlobalSettingSnapshot(const GlobalSettingState());
  }

  /// 当前状态直接读进程级快照，保证 UI 与无 `WidgetRef` 的调用方看到同一份。
  GlobalSettingState get state => globalSetting;

  /// freezed 里声明的默认值；[seedColor] 的默认值来自 CalmSeed，单独补齐。
  GlobalSettingState get defaults =>
      _defaults.copyWith(seedColor: _defaultSeedColor);

  static const GlobalSettingState _defaults = GlobalSettingState();
  // CalmSeed.sky.swatch 是 enum 字段，不能直接放进 const 构造函数默认值里，单独处理
  late final Color _defaultSeedColor = CalmSeed.sky.swatch;

  final Set<VoidCallback> _listeners = <VoidCallback>{};
  bool _disposed = false;

  Future<void>? _loading;

  void addListener(VoidCallback listener) {
    if (_disposed) return;
    _listeners.add(listener);
  }

  void removeListener(VoidCallback listener) {
    _listeners.remove(listener);
  }

  void _notify() {
    if (_disposed) return;
    for (final listener in List<VoidCallback>.of(_listeners)) {
      listener();
    }
  }

  /// 幂等加载；并发调用共享同一次读取。
  Future<void> load() => _loading ??= initBox();

  Future<void> initBox() async {
    final userSetting = await database.userSettings.getOrCreate();
    final persisted = _hydrateUpdatedAt(userSetting.globalSetting);
    _syncRuntimeFlags(persisted);
    updateGlobalSettingSnapshot(persisted);
    _notify();
    if (!mapEquals(
      persisted.settingUpdatedAt,
      userSetting.globalSetting.settingUpdatedAt,
    )) {
      unawaited(_persistGlobalSetting(persisted));
    }
  }

  void updateALl(GlobalSettingState state) {
    _persistAndEmit(state);
  }

  void updateState(
    GlobalSettingState Function(GlobalSettingState current) updates,
  ) {
    final newState = updates(state);
    _persistAndEmit(newState);
  }

  void updateReadSetting(
    ReadSettingState Function(ReadSettingState current) updates,
  ) {
    updateState(
      (current) => current.copyWith(readSetting: updates(current.readSetting)),
    );
  }

  void updateSyncSetting(
    SyncSettingState Function(SyncSettingState current) updates,
  ) {
    updateState(
      (current) => current.copyWith(syncSetting: updates(current.syncSetting)),
    );
  }

  void updateCacheSetting(
    CacheSettingState Function(CacheSettingState current) updates,
  ) {
    updateState(
      (current) =>
          current.copyWith(cacheSetting: updates(current.cacheSetting)),
    );
  }

  void updateBookshelfSetting(
    BookshelfSettingState Function(BookshelfSettingState current) updates,
  ) {
    updateState(
      (current) =>
          current.copyWith(bookshelfSetting: updates(current.bookshelfSetting)),
    );
  }

  void updateEInkSetting(
    EInkSettingState Function(EInkSettingState current) updates,
  ) {
    updateState(
      (current) => current.copyWith(eInkSetting: updates(current.eInkSetting)),
    );
  }

  void updateComicDetailSetting(
    ComicDetailSettingState Function(ComicDetailSettingState current) updates,
  ) {
    updateState(
      (current) => current.copyWith(
        comicDetailSetting: updates(current.comicDetailSetting),
      ),
    );
  }

  /// 设置远程下载服务地址。
  ///
  /// 写入前统一规范化（补协议、去尾部斜杠）；无法解析的输入存空串，
  /// 等同于「未配置服务器」。
  void updateServerUrl(String value) {
    final normalized = normalizeServerUrl(value);
    updateState((current) => current.copyWith(serverUrl: normalized));
  }

  /// 设置下载落盘目标（本地 / 服务器）。
  void updateDownloadTargetMode(DownloadTargetMode mode) {
    updateState((current) => current.copyWith(downloadTargetMode: mode));
  }

  /// 设置应用显示语言。
  ///
  /// [locale] 为目标 Flutter Locale；[followsSystem] 为 true 时表示跟随系统。
  /// 该方法会自动持久化、切换 slang 当前 locale，并同步 Rust 侧错误消息语言。
  /// 如果 [locale] 无法匹配到已支持的语言，则回退到英文。
  Future<void> setLocale(Locale locale, {bool followsSystem = false}) async {
    final appLocale = I18nHelper.toAppLocale(locale) ?? AppLocale.enUs;

    await LocaleSettings.setLocale(appLocale);
    I18nHelper.setRustErrorLanguage(appLocale);

    updateState(
      (current) => current.copyWith(
        locale: I18nHelper.toFlutterLocale(appLocale),
        localeFollowsSystem: followsSystem,
      ),
    );
  }

  /// 根据系统 locale 设置应用语言。
  /// 无法匹配时由 [setLocale] 自动回退到英文。
  Future<void> setSystemLocale(Locale systemLocale) async {
    await setLocale(systemLocale, followsSystem: true);
  }

  void updateWebDavSetting(
    WebDavSettingState Function(WebDavSettingState current) updates,
  ) {
    updateSyncSetting(
      (current) =>
          current.copyWith(webdavSetting: updates(current.webdavSetting)),
    );
  }

  void resetState(
    GlobalSettingState Function(
      GlobalSettingState current,
      GlobalSettingState defaults,
    )
    updates,
  ) {
    final newState = updates(state, defaults);
    _persistAndEmit(newState);
  }

  void _persistAndEmit(GlobalSettingState newState) {
    final normalizedState = _preserveCompatibleVersion(newState, state);
    _syncRuntimeFlags(normalizedState);
    if (_withoutSyncMetadata(normalizedState) == _withoutSyncMetadata(state)) {
      return;
    }

    final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    final updatedTimestamps = updateSettingUpdatedAt(
      previous: state.toJson(),
      next: normalizedState.toJson(),
      current: state.settingUpdatedAt,
      now: nowMs,
    );
    final persistedState = normalizedState.copyWith(
      settingUpdatedAt: hydrateSettingUpdatedAt(
        stateJson: normalizedState.toJson(),
        current: updatedTimestamps,
        baseline: normalizedState.syncSetting.settingsSyncTime,
      ),
      syncSetting: normalizedState.syncSetting.copyWith(
        settingsSyncTime: nowMs,
      ),
    );
    _updateDataBase(persistedState);
    _notify();
  }

  void applySyncedState(GlobalSettingState value) {
    final normalized = _hydrateUpdatedAt(
      _preserveCompatibleVersion(value, state),
    );
    _syncRuntimeFlags(normalized);
    _updateDataBase(normalized);
    _notify();
  }

  /// 备份导入：数据库已由导入 worker 按原始 JSON 写好，这里只替换内存状态。
  void adoptRestoredState(GlobalSettingState value) {
    _syncRuntimeFlags(value);
    updateGlobalSettingSnapshot(value);
    _notify();
  }

  GlobalSettingState _hydrateUpdatedAt(GlobalSettingState value) {
    final hydrated = hydrateSettingUpdatedAt(
      stateJson: value.toJson(),
      current: value.settingUpdatedAt,
      baseline: value.syncSetting.settingsSyncTime,
    );
    if (mapEquals(hydrated, value.settingUpdatedAt)) {
      return value;
    }
    return value.copyWith(settingUpdatedAt: hydrated);
  }

  void _syncRuntimeFlags(GlobalSettingState value) {
    eInkInstantRoutes = value.eInkSetting.shouldRemoveRouteTransition;
  }

  GlobalSettingState _preserveCompatibleVersion(
    GlobalSettingState incoming,
    GlobalSettingState fallback,
  ) {
    if (incoming.compatibleVersion.trim().isNotEmpty) {
      return incoming;
    }
    final preserved = fallback.compatibleVersion.trim();
    if (preserved.isEmpty) {
      return incoming;
    }
    return incoming.copyWith(compatibleVersion: preserved);
  }

  GlobalSettingState _withoutSyncMetadata(GlobalSettingState value) {
    return value.copyWith(
      settingUpdatedAt: const <String, int>{},
      syncSetting: value.syncSetting.copyWith(settingsSyncTime: 0),
    );
  }

  void _updateDataBase(GlobalSettingState state) {
    updateGlobalSettingSnapshot(state);
    unawaited(_persistGlobalSetting(state));
  }

  Future<void> _persistGlobalSetting(GlobalSettingState state) async {
    // 数据库还没打开时（启动早期、纯内存测试）只保留进程内快照。
    if (!isDatabaseOpen) return;
    final userSetting = await database.userSettings.get();
    if (userSetting == null) return;
    var toSave = state;
    final existingVersion = userSetting.globalSetting.compatibleVersion.trim();
    if (toSave.compatibleVersion.trim().isEmpty && existingVersion.isNotEmpty) {
      toSave = toSave.copyWith(compatibleVersion: existingVersion);
    }
    userSetting.globalSetting = toSave;
    await database.userSettings.put(userSetting);
  }
}

/// 全局设置的 Riverpod Notifier，同步镜像 [GlobalSettingStore] 状态。
///
/// 显式指定 provider 名：riverpod_generator 会把类名里的 `Notifier` 后缀
/// 剥掉，不写 `name` 生成的是 `globalSettingProvider`。
@Riverpod(keepAlive: true, name: 'globalSettingNotifierProvider')
class GlobalSettingNotifier extends _$GlobalSettingNotifier {
  @override
  GlobalSettingState build() {
    final store = GlobalSettingStore.instance;
    void listener() {
      state = store.state;
    }

    store.addListener(listener);
    ref.onDispose(() => store.removeListener(listener));
    return store.state;
  }

  /// 当前状态。`Notifier.state` 是 protect 成员，外部读取统一走这里。
  GlobalSettingState get currentState => GlobalSettingStore.instance.state;

  /// freezed 里声明的默认值（供「恢复默认」类操作使用）。
  GlobalSettingState get defaults => GlobalSettingStore.instance.defaults;

  Future<void> initBox() => GlobalSettingStore.instance.initBox();

  void updateALl(GlobalSettingState state) =>
      GlobalSettingStore.instance.updateALl(state);

  void updateState(
    GlobalSettingState Function(GlobalSettingState current) updates,
  ) => GlobalSettingStore.instance.updateState(updates);

  void updateReadSetting(
    ReadSettingState Function(ReadSettingState current) updates,
  ) => GlobalSettingStore.instance.updateReadSetting(updates);

  void updateSyncSetting(
    SyncSettingState Function(SyncSettingState current) updates,
  ) => GlobalSettingStore.instance.updateSyncSetting(updates);

  void updateCacheSetting(
    CacheSettingState Function(CacheSettingState current) updates,
  ) => GlobalSettingStore.instance.updateCacheSetting(updates);

  void updateBookshelfSetting(
    BookshelfSettingState Function(BookshelfSettingState current) updates,
  ) => GlobalSettingStore.instance.updateBookshelfSetting(updates);

  void updateEInkSetting(
    EInkSettingState Function(EInkSettingState current) updates,
  ) => GlobalSettingStore.instance.updateEInkSetting(updates);

  void updateComicDetailSetting(
    ComicDetailSettingState Function(ComicDetailSettingState current) updates,
  ) => GlobalSettingStore.instance.updateComicDetailSetting(updates);

  void updateServerUrl(String value) =>
      GlobalSettingStore.instance.updateServerUrl(value);

  void updateDownloadTargetMode(DownloadTargetMode mode) =>
      GlobalSettingStore.instance.updateDownloadTargetMode(mode);

  Future<void> setLocale(Locale locale, {bool followsSystem = false}) =>
      GlobalSettingStore.instance.setLocale(
        locale,
        followsSystem: followsSystem,
      );

  Future<void> setSystemLocale(Locale systemLocale) =>
      GlobalSettingStore.instance.setSystemLocale(systemLocale);

  void updateWebDavSetting(
    WebDavSettingState Function(WebDavSettingState current) updates,
  ) => GlobalSettingStore.instance.updateWebDavSetting(updates);

  void resetState(
    GlobalSettingState Function(
      GlobalSettingState current,
      GlobalSettingState defaults,
    )
    updates,
  ) => GlobalSettingStore.instance.resetState(updates);

  void applySyncedState(GlobalSettingState value) =>
      GlobalSettingStore.instance.applySyncedState(value);

  void adoptRestoredState(GlobalSettingState value) =>
      GlobalSettingStore.instance.adoptRestoredState(value);
}
