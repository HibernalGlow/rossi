import 'package:zephyr/widgets/comic_entry/models/models.dart';
import 'package:zephyr/type/pipe.dart';

import 'package:zephyr/widgets/comic_simplify_entry/comic_simplify_entry_info.dart';

/// 把插件返回的原始条目统一转成列表视图模型。
///
/// [source] 是宿主已知的插件 id。传入时会覆盖条目自带的 `source`：
/// 插件列表/发现页的 scheme 数据不一定回填 source，宿主的调用上下文才是
/// 可靠来源；收藏标记和详情跳转都依赖同一个 `from`。
List<ComicSimplifyEntryInfo> mapToUnifiedComicSimplifyEntryInfoList(
  Iterable<dynamic> items, {
  String? source,
}) {
  final hostSource = source?.trim() ?? '';
  return items.map((item) {
    final comic = item is UnifiedComicListItem
        ? item
        : (item as Map)
              .map((key, value) => MapEntry('$key', value))
              .let(Map<String, dynamic>.from)
              .debug((d) => d['cover'])
              .let(UnifiedComicListItem.fromJson);
    final info = comic.toSimplifyEntryInfo();
    return hostSource.isEmpty
        ? info
        : info.copyWith(source: hostSource, from: hostSource);
  }).toList();
}
