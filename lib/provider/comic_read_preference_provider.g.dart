// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'comic_read_preference_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// 全局的本漫独立阅读设置：只有当前阅读页会 [bind]。
///
/// 显式指定 provider 名：riverpod_generator 会把类名里的 `Notifier` 后缀
/// 剥掉，不写 `name` 生成的是 `comicReadPreferenceProvider`。

@ProviderFor(ComicReadPreferenceNotifier)
final comicReadPreferenceNotifierProvider =
    ComicReadPreferenceNotifierProvider._();

/// 全局的本漫独立阅读设置：只有当前阅读页会 [bind]。
///
/// 显式指定 provider 名：riverpod_generator 会把类名里的 `Notifier` 后缀
/// 剥掉，不写 `name` 生成的是 `comicReadPreferenceProvider`。
final class ComicReadPreferenceNotifierProvider
    extends
        $NotifierProvider<
          ComicReadPreferenceNotifier,
          ComicReadPreferenceState
        > {
  /// 全局的本漫独立阅读设置：只有当前阅读页会 [bind]。
  ///
  /// 显式指定 provider 名：riverpod_generator 会把类名里的 `Notifier` 后缀
  /// 剥掉，不写 `name` 生成的是 `comicReadPreferenceProvider`。
  ComicReadPreferenceNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'comicReadPreferenceNotifierProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$comicReadPreferenceNotifierHash();

  @$internal
  @override
  ComicReadPreferenceNotifier create() => ComicReadPreferenceNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ComicReadPreferenceState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<ComicReadPreferenceState>(value),
    );
  }
}

String _$comicReadPreferenceNotifierHash() =>
    r'9ce293a8ac4a1a326133e3ecf7151193fbe3ce3e';

/// 全局的本漫独立阅读设置：只有当前阅读页会 [bind]。
///
/// 显式指定 provider 名：riverpod_generator 会把类名里的 `Notifier` 后缀
/// 剥掉，不写 `name` 生成的是 `comicReadPreferenceProvider`。

abstract class _$ComicReadPreferenceNotifier
    extends $Notifier<ComicReadPreferenceState> {
  ComicReadPreferenceState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref =
        this.ref as $Ref<ComicReadPreferenceState, ComicReadPreferenceState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<ComicReadPreferenceState, ComicReadPreferenceState>,
              ComicReadPreferenceState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
