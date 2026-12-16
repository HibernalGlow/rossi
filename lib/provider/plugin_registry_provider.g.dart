// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'plugin_registry_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// 插件注册表服务的注入点：生产环境就是进程级单例，
/// 测试可 `overrideWith` 换成替身。

@ProviderFor(pluginRegistryService)
final pluginRegistryServiceProvider = PluginRegistryServiceProvider._();

/// 插件注册表服务的注入点：生产环境就是进程级单例，
/// 测试可 `overrideWith` 换成替身。

final class PluginRegistryServiceProvider
    extends
        $FunctionalProvider<
          PluginRegistryService,
          PluginRegistryService,
          PluginRegistryService
        >
    with $Provider<PluginRegistryService> {
  /// 插件注册表服务的注入点：生产环境就是进程级单例，
  /// 测试可 `overrideWith` 换成替身。
  PluginRegistryServiceProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'pluginRegistryServiceProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$pluginRegistryServiceHash();

  @$internal
  @override
  $ProviderElement<PluginRegistryService> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  PluginRegistryService create(Ref ref) {
    return pluginRegistryService(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(PluginRegistryService value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<PluginRegistryService>(value),
    );
  }
}

String _$pluginRegistryServiceHash() =>
    r'338dda5758429983761bebf5ec15b620be8a9875';

/// 全局插件注册表：runtime 列表与 getInfo 快照的唯一在读入口。

@ProviderFor(PluginRegistry)
final pluginRegistryProvider = PluginRegistryProvider._();

/// 全局插件注册表：runtime 列表与 getInfo 快照的唯一在读入口。
final class PluginRegistryProvider
    extends $NotifierProvider<PluginRegistry, PluginRegistryState> {
  /// 全局插件注册表：runtime 列表与 getInfo 快照的唯一在读入口。
  PluginRegistryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'pluginRegistryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$pluginRegistryHash();

  @$internal
  @override
  PluginRegistry create() => PluginRegistry();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(PluginRegistryState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<PluginRegistryState>(value),
    );
  }
}

String _$pluginRegistryHash() => r'2789e186f3344d0843453f0a45e62e49da9df2a5';

/// 全局插件注册表：runtime 列表与 getInfo 快照的唯一在读入口。

abstract class _$PluginRegistry extends $Notifier<PluginRegistryState> {
  PluginRegistryState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<PluginRegistryState, PluginRegistryState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<PluginRegistryState, PluginRegistryState>,
              PluginRegistryState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
