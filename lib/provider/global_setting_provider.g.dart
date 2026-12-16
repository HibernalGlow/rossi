// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'global_setting_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// 全局设置的 Riverpod Notifier，同步镜像 [GlobalSettingStore] 状态。
///
/// 显式指定 provider 名：riverpod_generator 会把类名里的 `Notifier` 后缀
/// 剥掉，不写 `name` 生成的是 `globalSettingProvider`。

@ProviderFor(GlobalSettingNotifier)
final globalSettingNotifierProvider = GlobalSettingNotifierProvider._();

/// 全局设置的 Riverpod Notifier，同步镜像 [GlobalSettingStore] 状态。
///
/// 显式指定 provider 名：riverpod_generator 会把类名里的 `Notifier` 后缀
/// 剥掉，不写 `name` 生成的是 `globalSettingProvider`。
final class GlobalSettingNotifierProvider
    extends $NotifierProvider<GlobalSettingNotifier, GlobalSettingState> {
  /// 全局设置的 Riverpod Notifier，同步镜像 [GlobalSettingStore] 状态。
  ///
  /// 显式指定 provider 名：riverpod_generator 会把类名里的 `Notifier` 后缀
  /// 剥掉，不写 `name` 生成的是 `globalSettingProvider`。
  GlobalSettingNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'globalSettingNotifierProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$globalSettingNotifierHash();

  @$internal
  @override
  GlobalSettingNotifier create() => GlobalSettingNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(GlobalSettingState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<GlobalSettingState>(value),
    );
  }
}

String _$globalSettingNotifierHash() =>
    r'fff1a86653fa244ef67ebf3506ef22816ed1bdb4';

/// 全局设置的 Riverpod Notifier，同步镜像 [GlobalSettingStore] 状态。
///
/// 显式指定 provider 名：riverpod_generator 会把类名里的 `Notifier` 后缀
/// 剥掉，不写 `name` 生成的是 `globalSettingProvider`。

abstract class _$GlobalSettingNotifier extends $Notifier<GlobalSettingState> {
  GlobalSettingState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<GlobalSettingState, GlobalSettingState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<GlobalSettingState, GlobalSettingState>,
              GlobalSettingState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
