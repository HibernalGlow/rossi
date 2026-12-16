/// `search_subscription_repository` 的 SQLite 实现（`dart:ffi` / FRB，仅原生平台编译）。
///
/// 接口本身在 `search_subscription_repository.dart`，Web 走 `RemoteDatabase` 的远端实现。
library;

import 'dart:convert';

import 'package:zephyr/database/db.dart';
import 'package:zephyr/database/repo_json.dart';
import 'package:zephyr/database/repositories/search_subscription_repository.dart';
import 'package:zephyr/object_box/model.dart';
import 'package:zephyr/src/rust/api/database.dart' as rust;

class SqliteSearchSubscriptionRepository
    implements SearchSubscriptionRepository {
  final BreezeDatabase db;

  const SqliteSearchSubscriptionRepository(this.db);

  static const String table = SearchSubscriptionRepository.table;

  @override
  Future<SearchSubscription?> getById(int id) async => decodeRecordJson(
    await rust.dbSearchSubscriptionsGetById(handle: db.activeHandle, id: id),
    SearchSubscription.fromJson,
  );

  @override
  Future<SearchSubscription?> getByKey(String uniqueKey) async =>
      decodeRecordJson(
        await rust.dbSearchSubscriptionsGetByKey(
          handle: db.activeHandle,
          uniqueKey: uniqueKey,
        ),
        SearchSubscription.fromJson,
      );

  @override
  Future<List<SearchSubscription>> getAll() async => decodeRecordsJson(
    await rust.dbSearchSubscriptionsGetAll(handle: db.activeHandle),
    SearchSubscription.fromJson,
  );

  @override
  Future<List<SearchSubscription>> listActive() async => decodeRecordsJson(
    await rust.dbSearchSubscriptionsListActive(handle: db.activeHandle),
    SearchSubscription.fromJson,
  );

  @override
  Future<int> count() =>
      rust.dbSearchSubscriptionsCount(handle: db.activeHandle);

  @override
  Future<int> put(SearchSubscription value) async {
    final id = await rust.dbSearchSubscriptionsPut(
      handle: db.activeHandle,
      recordJson: jsonEncode(value.toJson()),
    );
    value.id = id;
    return id;
  }

  @override
  Future<List<int>> putMany(List<SearchSubscription> values) async {
    if (values.isEmpty) return const <int>[];
    final ids = await rust.dbSearchSubscriptionsPutMany(
      handle: db.activeHandle,
      recordsJson: jsonEncode([for (final value in values) value.toJson()]),
    );
    for (var index = 0; index < values.length; index++) {
      values[index].id = ids[index].toInt();
    }
    return <int>[for (final id in ids) id.toInt()];
  }

  @override
  Future<int> removeAll() =>
      rust.dbSearchSubscriptionsRemoveAll(handle: db.activeHandle);
}
