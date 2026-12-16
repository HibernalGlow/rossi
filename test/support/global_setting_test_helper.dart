import 'package:zephyr/provider/global_setting_provider.dart';

/// 复位进程级全局设置单例，返回可直接读写的 store。
///
/// 单测没有打开数据库，[GlobalSettingStore] 的更新只改内存、不写盘，
/// 效果等价于 bloc 时代覆写 `updateState` 的测试替身。
GlobalSettingStore resetGlobalSettingForTest() {
  GlobalSettingStore.resetForTest();
  return GlobalSettingStore.instance;
}
