// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'comic_follow_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// 全局追更状态：追更列表 + 阅读历史 + 筛选/排序。
///
/// 显式指定 provider 名：riverpod_generator 会把类名里的 `Notifier` 后缀
/// 剥掉，不写 `name` 生成的是 `comicFollowProvider`。

@ProviderFor(ComicFollowNotifier)
final comicFollowNotifierProvider = ComicFollowNotifierProvider._();

/// 全局追更状态：追更列表 + 阅读历史 + 筛选/排序。
///
/// 显式指定 provider 名：riverpod_generator 会把类名里的 `Notifier` 后缀
/// 剥掉，不写 `name` 生成的是 `comicFollowProvider`。
final class ComicFollowNotifierProvider
    extends $NotifierProvider<ComicFollowNotifier, ComicFollowState> {
  /// 全局追更状态：追更列表 + 阅读历史 + 筛选/排序。
  ///
  /// 显式指定 provider 名：riverpod_generator 会把类名里的 `Notifier` 后缀
  /// 剥掉，不写 `name` 生成的是 `comicFollowProvider`。
  ComicFollowNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'comicFollowNotifierProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$comicFollowNotifierHash();

  @$internal
  @override
  ComicFollowNotifier create() => ComicFollowNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ComicFollowState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<ComicFollowState>(value),
    );
  }
}

String _$comicFollowNotifierHash() =>
    r'e5526b8087cc61da73356a65d276ed530bae18a9';

/// 全局追更状态：追更列表 + 阅读历史 + 筛选/排序。
///
/// 显式指定 provider 名：riverpod_generator 会把类名里的 `Notifier` 后缀
/// 剥掉，不写 `name` 生成的是 `comicFollowProvider`。

abstract class _$ComicFollowNotifier extends $Notifier<ComicFollowState> {
  ComicFollowState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<ComicFollowState, ComicFollowState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<ComicFollowState, ComicFollowState>,
              ComicFollowState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
