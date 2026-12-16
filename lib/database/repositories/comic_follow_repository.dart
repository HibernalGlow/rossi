import 'package:zephyr/object_box/model.dart';

export 'package:zephyr/database/repositories/comic_follow_repository_impl_io.dart'
    if (dart.library.js_interop) 'package:zephyr/database/repositories/repository_impl_stub.dart';

/// 追更仓库。
abstract interface class ComicFollowRepository {
  /// 数据表名（表变更流按它过滤）。
  static const String table = 'ComicFollow';

  Future<ComicFollow?> getById(int id);

  Future<ComicFollow?> getByKey(String uniqueKey);

  Future<List<ComicFollow>> getAll();

  Future<List<ComicFollow>> listActive();

  /// 追更页加载用：整表追更查询与解码不占 UI isolate。
  Future<List<ComicFollow>> listActiveInWorker();

  Future<int> count();

  Future<int> put(ComicFollow value);

  Future<List<int>> putMany(List<ComicFollow> values);

  Future<int> removeAll();
}
