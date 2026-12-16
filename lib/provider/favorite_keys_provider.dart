import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:zephyr/main.dart';
import 'package:zephyr/widgets/comic_simplify_entry/comic_simplify_entry_info.dart';

part 'favorite_keys_provider.g.dart';

/// 全局本地收藏键集合：漫画卡片上的收藏标记只订阅这里。
///
/// 数据源是 `UnifiedComicFavorite` 的未删除行；SQLite 表变更由 Rust 侧的
/// `ChangeBus` 在提交后广播，仓库的 `watchActiveKeys` 负责转成键集合。
/// 使用 `distinct(setEquals)` 去重，封面自修复、同步合并等写入在键集合
/// 未变化时不会重复通知订阅方。
@Riverpod(keepAlive: true)
Stream<Set<String>> favoriteKeys(Ref ref) async* {
  try {
    await for (final keys in database.favorites.watchActiveKeys().distinct(
      setEquals,
    )) {
      yield keys;
    }
  } catch (error, stackTrace) {
    logger.e('监听收藏标记失败', error: error, stackTrace: stackTrace);
    rethrow;
  }
}

/// 判断指定漫画是否在当前已加载的收藏键集合中。
bool containsFavoriteKey(
  AsyncValue<Set<String>> keys,
  String from,
  String comicId,
) => keys.value?.contains(comicFavoriteKey(from, comicId)) ?? false;
