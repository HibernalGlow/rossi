import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:venire_design_system/venire_design_system.dart';
import 'package:zephyr/util/platform/platform_compat.dart';

/// 是否已经展示过「后台下载可能受电池优化影响」的提示。
const _downloadBatteryHintShownKey = 'download_battery_hint_shown';

bool _showingDownloadBatteryHint = false;

/// 首次在 Android 上开始下载时，提示用户关闭电池优化 / 允许后台运行。
///
/// 只在 Android 上触发，且只弹一次；提示是否展示过保存在
/// [SharedPreferences] 中。非 Android 平台直接返回。
Future<void> maybeShowDownloadBatteryHint(BuildContext context) async {
  if (!BreezePlatform.isAndroid || _showingDownloadBatteryHint) return;

  _showingDownloadBatteryHint = true;
  try {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(_downloadBatteryHintShownKey) ?? false) return;
    if (!context.mounted) return;

    // 先落标记再弹窗：即使用户在弹窗期间退出页面/杀掉应用，也不会再次打扰。
    await prefs.setBool(_downloadBatteryHintShownKey, true);
    if (!context.mounted) return;

    await showCalmDialog<void>(
      context,
      title: t.download.batteryOptimizationHintTitle,
      icon: Icons.battery_alert_rounded,
      tone: CalmTone.warning,
      barrierDismissible: false,
      bodyBuilder: (ctx) => Text(
        t.download.batteryOptimizationHintBody,
        style: TextStyle(
          fontSize: ctx.calmMetrics.body,
          color: ctx.calm.text2,
          height: 1.45,
        ),
      ),
      actionsBuilder: (ctx) => [
        CalmButton(
          label: t.common.gotIt,
          variant: CalmButtonVariant.primary,
          onPressed: () => Navigator.of(ctx).pop(),
        ),
      ],
    );
  } finally {
    _showingDownloadBatteryHint = false;
  }
}
