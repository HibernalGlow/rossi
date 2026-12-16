import 'package:zephyr/object_box/model.dart';

export 'package:zephyr/database/repositories/search_bookmark_repository_impl_io.dart'
    if (dart.library.js_interop) 'package:zephyr/database/repositories/repository_impl_stub.dart';

/// 搜索书签仓库。
abstract interface class SearchBookmarkRepository {
  /// 数据表名（表变更流按它过滤）。
  static const String table = 'SearchBookmark';

  Future<SearchBookmark?> getById(int id);

  Future<SearchBookmark?> getByKey(String uniqueKey);

  Future<List<SearchBookmark>> getAll();

  Future<int> count();

  Future<int> put(SearchBookmark value);

  Future<int> removeById(int id);

  Future<int> removeAll();
}
