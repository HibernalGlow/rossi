import 'package:zephyr/util/platform/platform_compat.dart';

/// 当前是否运行在 OpenHarmony / HarmonyOS（Flutter OH fork）。
///
/// 官方 Flutter 没有 `Platform.isOhos`，只能比较 `operatingSystem`；
/// 判定逻辑统一收口在 [BreezePlatform.isOhos]。
bool get isOhos => BreezePlatform.isOhos;
