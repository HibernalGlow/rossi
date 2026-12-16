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
import 'package:zephyr/service/operation_binding/operation_binding_migration.dart';
import 'package:zephyr/ui/theme/calm_theme.dart';
import 'package:zephyr/util/layout/layout_overflow_guard.dart';
import 'package:zephyr/util/text/tag_translation.dart';
import 'package:zephyr/widgets/motion/motion_level.dart';

part 'global_setting_provider.g.dart';

/// 全局设置：`GlobalSettingState` 的唯一读写入口。
///
/// Store 持有唯一的进程内状态与 SQLite 写入流程；旧 Bloc consumer 通过
/// [GlobalSettingCubit] 订阅镜像，Riverpod consumer 直接订阅本 Store。
class GlobalSettingStore implements GlobalSettingCubitDelegate {
  GlobalSettingStore._() : _state = globalSetting {
    cubit = GlobalSettingCubit.forStoreAdapter(this, _state);
  }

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
      unawaited(store.cubit.close());
    }
    updateGlobalSettingSnapshot(const GlobalSettingState());
  }

  @override
  late final GlobalSettingCubit cubit;
  GlobalSettingState _state;
  final Set<VoidCallback> _listeners = <VoidCallback>{};
  bool _disposed = false;
  Future<void>? _loading;
  Future<void> _pendingSettingsWrite = Future<void>.value();

  @override
  GlobalSettingState get state => _state;

  @override
  GlobalSettingState get defaults =>
      _defaults.copyWith(seedColor: _defaultSeedColor);

  static const GlobalSettingState _defaults = GlobalSettingState();
  late final Color _defaultSeedColor = CalmSeed.sky.swatch;

  @override
  void addListener(VoidCallback listener) {
    if (_disposed) return;
    _listeners.add(listener);
  }

  @override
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
  Future<void> load() => _loading ??= _loadFromDatabase();

  @override
  Future<void> initBox() => load();

  Future<void> _loadFromDatabase() async {
    TagTranslation.ensureLoaded();
    final userSetting = await database.userSettings.getOrCreate();
    final migrated = migrateOperationBindingsInSettings(
      userSetting.globalSetting,
    );
    final persisted = _hydrateUpdatedAt(migrated);
    _syncRuntimeFlags(persisted);
    _setState(persisted);
    if (!identical(userSetting.globalSetting, migrated) ||
        !mapEquals(
          persisted.settingUpdatedAt,
          userSetting.globalSetting.settingUpdatedAt,
        )) {
      unawaited(_enqueueSettingsWrite(persisted));
    }
  }

  void updateALl(GlobalSettingState value) => updateState((_) => value);

  @override
  void updateState(
    GlobalSettingState Function(GlobalSettingState current) updates,
  ) => unawaited(persistAndEmit(updates(state)));

  void updateReadSetting(
    ReadSettingState Function(ReadSettingState current) updates,
  ) => updateState(
    (current) => current.copyWith(readSetting: updates(current.readSetting)),
  );

  void updateSyncSetting(
    SyncSettingState Function(SyncSettingState current) updates,
  ) => updateState(
    (current) => current.copyWith(syncSetting: updates(current.syncSetting)),
  );

  void updateCacheSetting(
    CacheSettingState Function(CacheSettingState current) updates,
  ) => updateState(
    (current) => current.copyWith(cacheSetting: updates(current.cacheSetting)),
  );

  void updateBookshelfSetting(
    BookshelfSettingState Function(BookshelfSettingState current) updates,
  ) => updateState(
    (current) =>
        current.copyWith(bookshelfSetting: updates(current.bookshelfSetting)),
  );

  void updateEInkSetting(
    EInkSettingState Function(EInkSettingState current) updates,
  ) => updateState(
    (current) => current.copyWith(eInkSetting: updates(current.eInkSetting)),
  );

  void updateComicDetailSetting(
    ComicDetailSettingState Function(ComicDetailSettingState current) updates,
  ) => updateState(
    (current) => current.copyWith(
      comicDetailSetting: updates(current.comicDetailSetting),
    ),
  );

  void updateServerUrl(String value) => updateState(
    (current) => current.copyWith(serverUrl: normalizeServerUrl(value)),
  );

  void updateDownloadTargetMode(DownloadTargetMode mode) =>
      updateState((current) => current.copyWith(downloadTargetMode: mode));

  Future<void> setLocale(Locale locale, {bool followsSystem = false}) =>
      _setLocale(locale, followsSystem: followsSystem);

  Future<void> setSystemLocale(Locale systemLocale) =>
      _setLocale(systemLocale, followsSystem: true);

  void updateWebDavSetting(
    WebDavSettingState Function(WebDavSettingState current) updates,
  ) => updateSyncSetting(
    (current) =>
        current.copyWith(webdavSetting: updates(current.webdavSetting)),
  );

  void resetState(
    GlobalSettingState Function(
      GlobalSettingState current,
      GlobalSettingState defaults,
    )
    updates,
  ) => unawaited(persistAndEmit(updates(state, defaults)));

  @override
  Future<void> applySyncedState(GlobalSettingState value) async {
    final normalized = _hydrateUpdatedAt(
      _preserveCompatibleVersion(
        migrateOperationBindingsInSettings(value, fallback: state),
        state,
      ),
    );
    await _enqueueSettingsWrite(normalized);
    _syncRuntimeFlags(normalized);
    _setState(normalized);
  }

  @override
  void adoptRestoredState(GlobalSettingState value) {
    _syncRuntimeFlags(value);
    _setState(value);
  }

  @override
  Future<void> waitForSettingsWrites() => _pendingSettingsWrite;

  Future<void> _setLocale(Locale locale, {required bool followsSystem}) async {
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

  @override
  Future<void> persistAndEmit(
    GlobalSettingState newState, {
    bool forceWrite = false,
  }) async {
    final incoming =
        newState.operationBindingSetting.bindingsJson ==
            state.operationBindingSetting.bindingsJson
        ? newState
        : migrateOperationBindingsInSettings(newState, fallback: state);
    final normalized = _preserveCompatibleVersion(incoming, state);
    _syncRuntimeFlags(normalized);
    if (_withoutSyncMetadata(normalized) == _withoutSyncMetadata(state)) {
      if (forceWrite) await _enqueueSettingsWrite(state);
      return;
    }

    final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    final updatedAt = updateSettingUpdatedAt(
      previous: state.toJson(),
      next: normalized.toJson(),
      current: state.settingUpdatedAt,
      now: nowMs,
    );
    final persisted = normalized.copyWith(
      settingUpdatedAt: hydrateSettingUpdatedAt(
        stateJson: normalized.toJson(),
        current: updatedAt,
        baseline: normalized.syncSetting.settingsSyncTime,
      ),
      syncSetting: normalized.syncSetting.copyWith(settingsSyncTime: nowMs),
    );
    _syncRuntimeFlags(persisted);
    _setState(persisted);
    await _enqueueSettingsWrite(persisted);
  }

  void _setState(GlobalSettingState value) {
    _state = value;
    updateGlobalSettingSnapshot(value);
    _applyLayoutOverflowGuard(value);
    _notify();
  }

  GlobalSettingState _hydrateUpdatedAt(GlobalSettingState value) {
    final hydrated = hydrateSettingUpdatedAt(
      stateJson: value.toJson(),
      current: value.settingUpdatedAt,
      baseline: value.syncSetting.settingsSyncTime,
    );
    if (mapEquals(hydrated, value.settingUpdatedAt)) return value;
    return value.copyWith(settingUpdatedAt: hydrated);
  }

  void _syncRuntimeFlags(GlobalSettingState value) {
    eInkInstantRoutes = value.eInkSetting.shouldRemoveRouteTransition;
    activeMotionLevel = eInkInstantRoutes ? MotionLevel.off : value.motionLevel;
    activeExpressiveShapeStyle = value.expressiveShapeStyle;
  }

  GlobalSettingState _preserveCompatibleVersion(
    GlobalSettingState incoming,
    GlobalSettingState fallback,
  ) {
    if (incoming.compatibleVersion.trim().isNotEmpty) return incoming;
    final previous = fallback.compatibleVersion.trim();
    return previous.isEmpty
        ? incoming
        : incoming.copyWith(compatibleVersion: previous);
  }

  GlobalSettingState _withoutSyncMetadata(GlobalSettingState value) =>
      value.copyWith(
        settingUpdatedAt: const <String, int>{},
        syncSetting: value.syncSetting.copyWith(settingsSyncTime: 0),
      );

  void _applyLayoutOverflowGuard(GlobalSettingState value) {
    setLayoutOverflowStripesEnabled(enabled: value.showLayoutOverflowStripes);
  }

  Future<void> _enqueueSettingsWrite(GlobalSettingState value) {
    final write = _pendingSettingsWrite.then(
      (_) => _persistGlobalSetting(value),
    );
    _pendingSettingsWrite = write.then<void>(
      (_) {},
      onError: (Object error, StackTrace stack) {
        logger.e(
          'Persist Rossi settings failed',
          error: error,
          stackTrace: stack,
        );
      },
    );
    return write;
  }

  Future<void> _persistGlobalSetting(GlobalSettingState value) async {
    if (databaseOrNull == null) return;
    final userSetting = await database.userSettings.get();
    if (userSetting == null) return;
    var toSave = value;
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
