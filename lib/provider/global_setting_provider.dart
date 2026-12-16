import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:zephyr/config/global/global_setting.dart';

part 'global_setting_provider.g.dart';

/// 全局设置：`GlobalSettingState` 的唯一读写入口。
///
/// Rossi 侧沿用 [GlobalSettingCubit] 承载扩展方法与嵌入式阅读配置；本类把它
/// 桥接给上游的 Riverpod 消费者，保证两条访问路径读写同一份状态。
class GlobalSettingStore {
  GlobalSettingStore._() {
    _cubitSubscription = cubit.stream.listen((_) => _notify());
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
      unawaited(store._cubitSubscription.cancel());
      unawaited(store.cubit.close());
    }
    updateGlobalSettingSnapshot(const GlobalSettingState());
  }

  final GlobalSettingCubit cubit = GlobalSettingCubit();
  late final StreamSubscription<GlobalSettingState> _cubitSubscription;
  final Set<VoidCallback> _listeners = <VoidCallback>{};
  bool _disposed = false;
  Future<void>? _loading;

  GlobalSettingState get state => cubit.state;

  GlobalSettingState get defaults => cubit.defaults;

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

  Future<void> initBox() => cubit.initBox();

  void updateALl(GlobalSettingState state) => cubit.updateALl(state);

  void updateState(
    GlobalSettingState Function(GlobalSettingState current) updates,
  ) => cubit.updateState(updates);

  void updateReadSetting(
    ReadSettingState Function(ReadSettingState current) updates,
  ) => cubit.updateReadSetting(updates);

  void updateSyncSetting(
    SyncSettingState Function(SyncSettingState current) updates,
  ) => cubit.updateSyncSetting(updates);

  void updateCacheSetting(
    CacheSettingState Function(CacheSettingState current) updates,
  ) => cubit.updateCacheSetting(updates);

  void updateBookshelfSetting(
    BookshelfSettingState Function(BookshelfSettingState current) updates,
  ) => cubit.updateBookshelfSetting(updates);

  void updateEInkSetting(
    EInkSettingState Function(EInkSettingState current) updates,
  ) => cubit.updateEInkSetting(updates);

  void updateComicDetailSetting(
    ComicDetailSettingState Function(ComicDetailSettingState current) updates,
  ) => cubit.updateComicDetailSetting(updates);

  void updateServerUrl(String value) => cubit.updateServerUrl(value);

  void updateDownloadTargetMode(DownloadTargetMode mode) =>
      cubit.updateDownloadTargetMode(mode);

  Future<void> setLocale(Locale locale, {bool followsSystem = false}) =>
      cubit.setLocale(locale, followsSystem: followsSystem);

  Future<void> setSystemLocale(Locale systemLocale) =>
      cubit.setSystemLocale(systemLocale);

  void updateWebDavSetting(
    WebDavSettingState Function(WebDavSettingState current) updates,
  ) => cubit.updateWebDavSetting(updates);

  void resetState(
    GlobalSettingState Function(
      GlobalSettingState current,
      GlobalSettingState defaults,
    )
    updates,
  ) => cubit.resetState(updates);

  Future<void> applySyncedState(GlobalSettingState value) =>
      cubit.applySyncedState(value);

  void adoptRestoredState(GlobalSettingState value) =>
      cubit.adoptRestoredState(value);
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
