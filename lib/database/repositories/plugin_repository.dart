import 'package:zephyr/object_box/model.dart';

export 'package:zephyr/database/repositories/plugin_repository_impl_io.dart'
    if (dart.library.js_interop) 'package:zephyr/database/repositories/repository_impl_stub.dart';

/// 插件元数据与配置仓库。
abstract interface class PluginRepository {
  /// 插件元数据表名（表变更流按它过滤）。
  static const String infoTable = 'PluginInfo';

  /// 插件配置表名（表变更流按它过滤）。
  static const String configTable = 'PluginConfig';

  Future<List<PluginInfo>> listInfos();

  Future<List<PluginInfo>> listInfosWithScripts();

  Future<PluginInfo?> getInfoById(int id);

  Future<PluginInfo?> getInfoByUuid(String uuid);

  Future<PluginInfo?> getInfoWithScriptByUuid(String uuid);

  Future<String> getScriptByUuid(String uuid);

  Future<String> getScriptRevisionByUuid(String uuid);

  Future<List<PluginInfo>> listDeletedInfos();

  Future<int> putInfo(PluginInfo value);

  Future<int> putInfoWithScript(PluginInfo value);

  Future<List<int>> putInfos(List<PluginInfo> values);

  Future<List<int>> putInfosWithScripts(List<PluginInfo> values);

  Future<int> putScript(String uuid, String originScript);

  Future<int> removeScriptByUuid(String uuid);

  Future<int> removeInfoById(int id);

  Future<int> removeInfosByIds(List<int> ids);

  Future<int> removeAllInfos();

  Future<List<PluginConfig>> listConfigs();

  Future<PluginConfig?> getConfigById(int id);

  Future<PluginConfig?> getConfigByName(String name);

  Future<int> putConfig(PluginConfig value);

  Future<List<int>> putConfigs(List<PluginConfig> values);

  Future<int> removeConfigByIds(List<int> ids);

  Future<int> removeConfigByName(String name);

  Future<int> removeAllConfigs();
}
