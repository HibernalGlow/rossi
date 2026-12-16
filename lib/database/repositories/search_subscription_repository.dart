import 'package:zephyr/object_box/model.dart';

export 'package:zephyr/database/repositories/search_subscription_repository_impl_io.dart'
    if (dart.library.js_interop) 'package:zephyr/database/repositories/repository_impl_stub.dart';

/// 搜索订阅仓库。
abstract interface class SearchSubscriptionRepository {
  /// 数据表名（表变更流按它过滤）。
  static const String table = 'SearchSubscription';

  Future<SearchSubscription?> getById(int id);

  Future<SearchSubscription?> getByKey(String uniqueKey);

  Future<List<SearchSubscription>> getAll();

  /// 未删除的订阅：有更新的在前，其次最近巡检时间倒序。
  Future<List<SearchSubscription>> listActive();

  Future<int> count();

  Future<int> put(SearchSubscription value);

  Future<List<int>> putMany(List<SearchSubscription> values);

  Future<int> removeAll();
}
