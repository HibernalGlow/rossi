import 'package:zephyr/provider/local_preference_provider.dart';

/// 第一页 / 第二页各自独立的本机插件选中记忆，不进 ObjectBox。
///
/// 纯粹的薄包装：真正的存储在 [LocalPreferenceStore]，这里只保留既有的
/// `read*/write*` 函数签名，供 [PluginHomeCubit] 以回调方式注入。
class PluginHomeMemory {
  PluginHomeMemory._();

  static Future<String?> readHomePluginId() async =>
      (await LocalPreferenceStore.ensureLoaded())
          .state
          .pluginHome
          .homePluginIdOrNull;

  static Future<String?> readCloudFavoritePluginId() async =>
      (await LocalPreferenceStore.ensureLoaded())
          .state
          .pluginHome
          .cloudFavoritePluginIdOrNull;

  static Future<void> writeHomePluginId(String pluginId) =>
      LocalPreferenceStore.instance.setHomePluginId(pluginId);

  static Future<void> writeCloudFavoritePluginId(String pluginId) =>
      LocalPreferenceStore.instance.setCloudFavoritePluginId(pluginId);
}
