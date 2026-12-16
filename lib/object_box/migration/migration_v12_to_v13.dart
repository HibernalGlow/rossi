import 'package:zephyr/database/database.dart';
import 'package:zephyr/main.dart';
import 'package:venire_design_system/venire_design_system.dart';

/// v12 -> v13：一次性强制关闭动态取色并将主题色重置为「晴空」。
Future<void> migrateV12ToV13(Database database) async {
  final userSetting = await database.userSettings.get();
  if (userSetting == null) {
    throw Exception('Global setting not found');
  }

  userSetting.globalSetting = userSetting.globalSetting.copyWith(
    dynamicColor: false,
    seedColor: CalmSeed.sky.swatch,
  );
  await database.userSettings.put(userSetting);

  logger.i(
    '[migration_v12_to_v13] 已关闭动态取色并将主题色重置为晴空'
    '(${CalmSeed.sky.swatch.toARGB32()})',
  );
}
