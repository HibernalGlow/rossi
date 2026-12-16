// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'search_subscription_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// 搜索订阅巡检用的网关注入点（列表页 / 章节数 / 插件可用性）。

@ProviderFor(searchSubscriptionGateway)
final searchSubscriptionGatewayProvider = SearchSubscriptionGatewayProvider._();

/// 搜索订阅巡检用的网关注入点（列表页 / 章节数 / 插件可用性）。

final class SearchSubscriptionGatewayProvider
    extends
        $FunctionalProvider<
          SearchSubscriptionGateway,
          SearchSubscriptionGateway,
          SearchSubscriptionGateway
        >
    with $Provider<SearchSubscriptionGateway> {
  /// 搜索订阅巡检用的网关注入点（列表页 / 章节数 / 插件可用性）。
  SearchSubscriptionGatewayProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'searchSubscriptionGatewayProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$searchSubscriptionGatewayHash();

  @$internal
  @override
  $ProviderElement<SearchSubscriptionGateway> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  SearchSubscriptionGateway create(Ref ref) {
    return searchSubscriptionGateway(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(SearchSubscriptionGateway value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<SearchSubscriptionGateway>(value),
    );
  }
}

String _$searchSubscriptionGatewayHash() =>
    r'2e8b03363bb61b059f63d4cc2c23c7cadf43297c';

/// 巡检更新通知的注入点。

@ProviderFor(searchSubscriptionUpdateCallback)
final searchSubscriptionUpdateCallbackProvider =
    SearchSubscriptionUpdateCallbackProvider._();

/// 巡检更新通知的注入点。

final class SearchSubscriptionUpdateCallbackProvider
    extends
        $FunctionalProvider<
          SearchSubscriptionUpdateCallback,
          SearchSubscriptionUpdateCallback,
          SearchSubscriptionUpdateCallback
        >
    with $Provider<SearchSubscriptionUpdateCallback> {
  /// 巡检更新通知的注入点。
  SearchSubscriptionUpdateCallbackProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'searchSubscriptionUpdateCallbackProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$searchSubscriptionUpdateCallbackHash();

  @$internal
  @override
  $ProviderElement<SearchSubscriptionUpdateCallback> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  SearchSubscriptionUpdateCallback create(Ref ref) {
    return searchSubscriptionUpdateCallback(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(SearchSubscriptionUpdateCallback value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<SearchSubscriptionUpdateCallback>(
        value,
      ),
    );
  }
}

String _$searchSubscriptionUpdateCallbackHash() =>
    r'7eaab61913c45298faa890e7877bc201997a4e60';

/// 构造期是否自动从数据库加载。单测里关掉，避免与用例里显式的
/// `loadFromDatabase()` 竞争。

@ProviderFor(searchSubscriptionLoadOnCreate)
final searchSubscriptionLoadOnCreateProvider =
    SearchSubscriptionLoadOnCreateProvider._();

/// 构造期是否自动从数据库加载。单测里关掉，避免与用例里显式的
/// `loadFromDatabase()` 竞争。

final class SearchSubscriptionLoadOnCreateProvider
    extends $FunctionalProvider<bool, bool, bool>
    with $Provider<bool> {
  /// 构造期是否自动从数据库加载。单测里关掉，避免与用例里显式的
  /// `loadFromDatabase()` 竞争。
  SearchSubscriptionLoadOnCreateProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'searchSubscriptionLoadOnCreateProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$searchSubscriptionLoadOnCreateHash();

  @$internal
  @override
  $ProviderElement<bool> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  bool create(Ref ref) {
    return searchSubscriptionLoadOnCreate(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(bool value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<bool>(value),
    );
  }
}

String _$searchSubscriptionLoadOnCreateHash() =>
    r'86195ca77910d0e78dca6d5262af7263bfa1df86';

/// 搜索订阅：把一次搜索存成可重复巡检的条目。
///
/// 只拉第 1 页（已过屏蔽词）判断「第一本换人 / 章节数变多」，红点一直保留到
/// 用户进结果页看到第一页，或手动「全部标为已读」为止。
///
/// 显式指定 provider 名：riverpod_generator 会把类名里的 `Notifier` 后缀
/// 剥掉，不写 `name` 生成的是 `searchSubscriptionProvider`。

@ProviderFor(SearchSubscriptionNotifier)
final searchSubscriptionNotifierProvider =
    SearchSubscriptionNotifierProvider._();

/// 搜索订阅：把一次搜索存成可重复巡检的条目。
///
/// 只拉第 1 页（已过屏蔽词）判断「第一本换人 / 章节数变多」，红点一直保留到
/// 用户进结果页看到第一页，或手动「全部标为已读」为止。
///
/// 显式指定 provider 名：riverpod_generator 会把类名里的 `Notifier` 后缀
/// 剥掉，不写 `name` 生成的是 `searchSubscriptionProvider`。
final class SearchSubscriptionNotifierProvider
    extends
        $NotifierProvider<SearchSubscriptionNotifier, SearchSubscriptionState> {
  /// 搜索订阅：把一次搜索存成可重复巡检的条目。
  ///
  /// 只拉第 1 页（已过屏蔽词）判断「第一本换人 / 章节数变多」，红点一直保留到
  /// 用户进结果页看到第一页，或手动「全部标为已读」为止。
  ///
  /// 显式指定 provider 名：riverpod_generator 会把类名里的 `Notifier` 后缀
  /// 剥掉，不写 `name` 生成的是 `searchSubscriptionProvider`。
  SearchSubscriptionNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'searchSubscriptionNotifierProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$searchSubscriptionNotifierHash();

  @$internal
  @override
  SearchSubscriptionNotifier create() => SearchSubscriptionNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(SearchSubscriptionState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<SearchSubscriptionState>(value),
    );
  }
}

String _$searchSubscriptionNotifierHash() =>
    r'881dbd296ff2d5a3212ee79afc03aa03a166a363';

/// 搜索订阅：把一次搜索存成可重复巡检的条目。
///
/// 只拉第 1 页（已过屏蔽词）判断「第一本换人 / 章节数变多」，红点一直保留到
/// 用户进结果页看到第一页，或手动「全部标为已读」为止。
///
/// 显式指定 provider 名：riverpod_generator 会把类名里的 `Notifier` 后缀
/// 剥掉，不写 `name` 生成的是 `searchSubscriptionProvider`。

abstract class _$SearchSubscriptionNotifier
    extends $Notifier<SearchSubscriptionState> {
  SearchSubscriptionState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref =
        this.ref as $Ref<SearchSubscriptionState, SearchSubscriptionState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<SearchSubscriptionState, SearchSubscriptionState>,
              SearchSubscriptionState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
