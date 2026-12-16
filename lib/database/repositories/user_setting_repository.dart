import 'package:zephyr/object_box/model.dart';

export 'package:zephyr/database/repositories/user_setting_repository_impl_io.dart'
    if (dart.library.js_interop) 'package:zephyr/database/repositories/repository_impl_stub.dart';

/// 全局设置仓库：`UserSetting` 恒为单行（id = 1）。
///
/// SQL 与 JSON 形状还原都在 Rust（`breeze_core::db::repos::user_settings`）。
abstract interface class UserSettingRepository {
  Future<UserSetting?> get();

  Future<UserSetting> getOrCreate();

  Future<void> put(UserSetting setting);

  Future<String?> getGlobalSettingData();

  Future<void> putGlobalSettingData(String data);
}
