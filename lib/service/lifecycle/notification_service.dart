import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:path/path.dart' as p;
import 'package:permission_guard/permission_guard.dart';
import 'package:zephyr/main.dart';
import 'package:zephyr/util/ohos/platform.dart';
import 'package:zephyr/util/ohos/file_bridge.dart';
import 'package:zephyr/util/storage/get_path.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/widgets/toast.dart';
import 'package:zephyr/util/platform/platform_compat.dart';

Future<void> initializeNotifications() async {
  // 浏览器没有本地通知插件实现（下载/追更提示由 UI 内 toast 承担）。
  if (isWeb) return;
  if (isOhos) {
    final granted = await requestOhosNotificationPermission();
    if (!granted) {
      showErrorToast(t.notification.permissionRequired);
    }
    return;
  }
  const initializationSettingsAndroid = AndroidInitializationSettings(
    '@mipmap/ic_launcher',
  );
  final appDirectory = await getAppDirectory();
  final windowsIconPath = p.join(
    appDirectory,
    'data',
    'flutter_assets',
    'asset',
    'image',
    'app-icon.png',
  );

  final initializationSettingsWindows = WindowsInitializationSettings(
    appName: 'Zephyr',
    appUserModelId: 'com.zephyr.breeze',
    guid: 'c4fce75a-b087-44bf-ac62-cc52b8e56990',
    iconPath: windowsIconPath,
  );

  final initializationSettingsLinux = LinuxInitializationSettings(
    defaultActionName: 'Open notification',
    defaultIcon: AssetsLinuxIcon('asset/image/app-icon.png'),
  );

  const initializationSettingsDarwin = DarwinInitializationSettings(
    requestAlertPermission: true,
    requestBadgePermission: true,
    requestSoundPermission: true,
    notificationCategories: [],
  );

  final initializationSettings = InitializationSettings(
    android: initializationSettingsAndroid,
    windows: initializationSettingsWindows,
    linux: initializationSettingsLinux,
    macOS: initializationSettingsDarwin,
    iOS: initializationSettingsDarwin,
  );

  await flutterLocalNotificationsPlugin.initialize(
    settings: initializationSettings,
    onDidReceiveNotificationResponse: (NotificationResponse response) async {},
  );

  if (BreezePlatform.isLinux) return;

  try {
    if (BreezePlatform.isMacOS) {
      final bool? granted = await flutterLocalNotificationsPlugin
          .resolvePlatformSpecificImplementation<
            MacOSFlutterLocalNotificationsPlugin
          >()
          ?.requestPermissions(alert: true, badge: true, sound: true);
      if (granted != true) {
        showErrorToast(t.notification.macPermissionRequired);
      }
    } else if (BreezePlatform.isIOS) {
      final bool? granted = await flutterLocalNotificationsPlugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >()
          ?.requestPermissions(alert: true, badge: true, sound: true);
      if (granted != true) {
        showErrorToast(t.notification.permissionRequired);
      }
    } else if (BreezePlatform.isAndroid) {
      final status = await Permission.notification.request();
      if (!status.isGranted) {
        showErrorToast(t.notification.permissionRequired);
      }
    }
  } catch (e, stackTrace) {
    // 用户取消权限弹窗、系统拒绝等属于预期情况，不应作为未捕获异常上报。
    logger.w('权限请求异常', error: e, stackTrace: stackTrace);
    showErrorToast(t.notification.permissionRequired);
  }
}
