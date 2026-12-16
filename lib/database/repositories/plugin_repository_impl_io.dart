/// `plugin_repository` 的 SQLite 实现（`dart:ffi` / FRB，仅原生平台编译）。
///
/// 接口本身在 `plugin_repository.dart`，Web 走 `RemoteDatabase` 的远端实现。
library;

import 'dart:convert';

import 'package:flutter_rust_bridge/flutter_rust_bridge.dart';
import 'package:zephyr/database/db.dart';
import 'package:zephyr/database/repo_json.dart';
import 'package:zephyr/database/repositories/plugin_repository.dart';
import 'package:zephyr/object_box/model.dart';
import 'package:zephyr/src/rust/api/database.dart' as rust;

class SqlitePluginRepository implements PluginRepository {
  final BreezeDatabase db;

  const SqlitePluginRepository(this.db);

  static const String infoTable = PluginRepository.infoTable;
  static const String configTable = PluginRepository.configTable;

  /// 只读元数据，不 JOIN 脚本表。列表、排序、启用状态等 UI 查询走这里。
  @override
  Future<List<PluginInfo>> listInfos() async => decodeRecordsJson(
    await rust.dbPluginsListInfos(handle: db.activeHandle),
    PluginInfo.fromJson,
  );

  /// 同步/备份等确实需要脚本的场景：一次性把脚本和元数据取回。
  @override
  Future<List<PluginInfo>> listInfosWithScripts() async => decodeRecordsJson(
    await rust.dbPluginsListInfosWithScripts(handle: db.activeHandle),
    PluginInfo.fromJson,
  );

  @override
  Future<PluginInfo?> getInfoById(int id) async => decodeRecordJson(
    await rust.dbPluginsGetInfoById(handle: db.activeHandle, id: id),
    PluginInfo.fromJson,
  );

  @override
  Future<PluginInfo?> getInfoByUuid(String uuid) async => decodeRecordJson(
    await rust.dbPluginsGetInfoByUuid(handle: db.activeHandle, uuid: uuid),
    PluginInfo.fromJson,
  );

  /// 元数据 + 脚本；仅在需要执行/比较脚本时使用。
  @override
  Future<PluginInfo?> getInfoWithScriptByUuid(String uuid) async =>
      decodeRecordJson(
        await rust.dbPluginsGetInfoWithScriptByUuid(
          handle: db.activeHandle,
          uuid: uuid,
        ),
        PluginInfo.fromJson,
      );

  /// 按 uuid 读取脚本；不存在或为空时返回空串。
  @override
  Future<String> getScriptByUuid(String uuid) =>
      rust.dbPluginsGetScriptByUuid(handle: db.activeHandle, uuid: uuid);

  /// 当前脚本 revision；字节码缓存按它命名，脚本一变 revision 就变。
  @override
  Future<String> getScriptRevisionByUuid(String uuid) => rust
      .dbPluginsGetScriptRevisionByUuid(handle: db.activeHandle, uuid: uuid);

  @override
  Future<List<PluginInfo>> listDeletedInfos() async => decodeRecordsJson(
    await rust.dbPluginsListDeletedInfos(handle: db.activeHandle),
    PluginInfo.fromJson,
  );

  /// 只写元数据，不触碰 `PluginScript`；用于启用状态、getInfo 缓存等更新。
  @override
  Future<int> putInfo(PluginInfo value) async {
    final id = await rust.dbPluginsPutInfo(
      handle: db.activeHandle,
      recordJson: jsonEncode(value.toJson()),
    );
    value.id = id;
    return id;
  }

  /// 元数据 + 脚本一起写；安装、更新、恢复等场景使用。
  @override
  Future<int> putInfoWithScript(PluginInfo value) async {
    final id = await rust.dbPluginsPutInfoWithScript(
      handle: db.activeHandle,
      recordJson: jsonEncode(value.toJson()),
    );
    value.id = id;
    return id;
  }

  /// 只写元数据；脚本保持不变。
  @override
  Future<List<int>> putInfos(List<PluginInfo> values) async {
    if (values.isEmpty) return const <int>[];
    final ids = await rust.dbPluginsPutInfos(
      handle: db.activeHandle,
      recordsJson: jsonEncode([for (final value in values) value.toJson()]),
    );
    for (var index = 0; index < values.length; index++) {
      values[index].id = ids[index].toInt();
    }
    return <int>[for (final id in ids) id.toInt()];
  }

  /// 元数据 + 脚本一起写；同步、备份恢复等场景使用。
  @override
  Future<List<int>> putInfosWithScripts(List<PluginInfo> values) async {
    if (values.isEmpty) return const <int>[];
    final ids = await rust.dbPluginsPutInfosWithScripts(
      handle: db.activeHandle,
      recordsJson: jsonEncode([for (final value in values) value.toJson()]),
    );
    for (var index = 0; index < values.length; index++) {
      values[index].id = ids[index].toInt();
    }
    return <int>[for (final id in ids) id.toInt()];
  }

  @override
  Future<int> putScript(String uuid, String originScript) =>
      rust.dbPluginsPutScript(
        handle: db.activeHandle,
        uuid: uuid,
        originScript: originScript,
      );

  @override
  Future<int> removeScriptByUuid(String uuid) =>
      rust.dbPluginsRemoveScriptByUuid(handle: db.activeHandle, uuid: uuid);

  @override
  Future<int> removeInfoById(int id) =>
      rust.dbPluginsRemoveInfoById(handle: db.activeHandle, id: id);

  @override
  Future<int> removeInfosByIds(List<int> ids) async {
    if (ids.isEmpty) return 0;
    return rust.dbPluginsRemoveInfosByIds(
      handle: db.activeHandle,
      ids: Int64List.fromList(ids),
    );
  }

  @override
  Future<int> removeAllInfos() =>
      rust.dbPluginsRemoveAllInfos(handle: db.activeHandle);

  @override
  Future<List<PluginConfig>> listConfigs() async => decodeRecordsJson(
    await rust.dbPluginsListConfigs(handle: db.activeHandle),
    PluginConfig.fromJson,
  );

  @override
  Future<PluginConfig?> getConfigById(int id) async => decodeRecordJson(
    await rust.dbPluginsGetConfigById(handle: db.activeHandle, id: id),
    PluginConfig.fromJson,
  );

  @override
  Future<PluginConfig?> getConfigByName(String name) async => decodeRecordJson(
    await rust.dbPluginsGetConfigByName(handle: db.activeHandle, name: name),
    PluginConfig.fromJson,
  );

  @override
  Future<int> putConfig(PluginConfig value) async {
    final id = await rust.dbPluginsPutConfig(
      handle: db.activeHandle,
      recordJson: jsonEncode(value.toJson()),
    );
    value.id = id;
    return id;
  }

  @override
  Future<List<int>> putConfigs(List<PluginConfig> values) async {
    if (values.isEmpty) return const <int>[];
    final ids = await rust.dbPluginsPutConfigs(
      handle: db.activeHandle,
      recordsJson: jsonEncode([for (final value in values) value.toJson()]),
    );
    for (var index = 0; index < values.length; index++) {
      values[index].id = ids[index].toInt();
    }
    return <int>[for (final id in ids) id.toInt()];
  }

  @override
  Future<int> removeConfigByIds(List<int> ids) async {
    if (ids.isEmpty) return 0;
    return rust.dbPluginsRemoveConfigByIds(
      handle: db.activeHandle,
      ids: Int64List.fromList(ids),
    );
  }

  @override
  Future<int> removeConfigByName(String name) =>
      rust.dbPluginsRemoveConfigByName(handle: db.activeHandle, name: name);

  @override
  Future<int> removeAllConfigs() =>
      rust.dbPluginsRemoveAllConfigs(handle: db.activeHandle);
}
