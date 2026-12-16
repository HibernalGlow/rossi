// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'favorite_keys_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// 全局本地收藏键集合：漫画卡片上的收藏标记只订阅这里。
///
/// 数据源是 `UnifiedComicFavorite` 的未删除行；SQLite 表变更由 Rust 侧的
/// `ChangeBus` 在提交后广播，仓库的 `watchActiveKeys` 负责转成键集合。
/// 使用 `distinct(setEquals)` 去重，封面自修复、同步合并等写入在键集合
/// 未变化时不会重复通知订阅方。

@ProviderFor(favoriteKeys)
final favoriteKeysProvider = FavoriteKeysProvider._();

/// 全局本地收藏键集合：漫画卡片上的收藏标记只订阅这里。
///
/// 数据源是 `UnifiedComicFavorite` 的未删除行；SQLite 表变更由 Rust 侧的
/// `ChangeBus` 在提交后广播，仓库的 `watchActiveKeys` 负责转成键集合。
/// 使用 `distinct(setEquals)` 去重，封面自修复、同步合并等写入在键集合
/// 未变化时不会重复通知订阅方。

final class FavoriteKeysProvider
    extends
        $FunctionalProvider<
          AsyncValue<Set<String>>,
          Set<String>,
          Stream<Set<String>>
        >
    with $FutureModifier<Set<String>>, $StreamProvider<Set<String>> {
  /// 全局本地收藏键集合：漫画卡片上的收藏标记只订阅这里。
  ///
  /// 数据源是 `UnifiedComicFavorite` 的未删除行；SQLite 表变更由 Rust 侧的
  /// `ChangeBus` 在提交后广播，仓库的 `watchActiveKeys` 负责转成键集合。
  /// 使用 `distinct(setEquals)` 去重，封面自修复、同步合并等写入在键集合
  /// 未变化时不会重复通知订阅方。
  FavoriteKeysProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'favoriteKeysProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$favoriteKeysHash();

  @$internal
  @override
  $StreamProviderElement<Set<String>> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<Set<String>> create(Ref ref) {
    return favoriteKeys(ref);
  }
}

String _$favoriteKeysHash() => r'08b5fe456181821c79ec58d8546c27f13d22a9d7';
