import 'dart:io';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:path/path.dart' as p;
import 'package:permission_guard/permission_guard.dart';
import 'package:zephyr/config/global/global.dart';
import 'package:zephyr/main.dart';
import 'package:zephyr/service/notify/notify_topic.dart';
import 'package:zephyr/util/ohos/platform.dart';
import 'package:zephyr/util/ohos/file_bridge.dart';
import 'package:zephyr/util/storage/get_path.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/widgets/toast.dart';
import 'package:venire_assets/venire_assets.dart';

Future<void> initializeNotifications() async {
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
    appName: appDisplayName,
    appUserModelId: 'com.hibernalglow.rossi',
    guid: 'bb35d986-9fc2-4462-a729-c3ba4f8b8a4c',
    iconPath: windowsIconPath,
  );

  final initializationSettingsLinux = LinuxInitializationSettings(
    defaultActionName: 'Open notification',
    defaultIcon: AssetsLinuxIcon(VenireAssets.appIconPng),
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

  if (Platform.isLinux) return;

  try {
    if (Platform.isMacOS) {
      final bool? granted = await flutterLocalNotificationsPlugin
          .resolvePlatformSpecificImplementation<
            MacOSFlutterLocalNotificationsPlugin
          >()
          ?.requestPermissions(alert: true, badge: true, sound: true);
      if (granted != true) {
        notifyAmbient(
          NotifyTopic.systemPermission,
          t.notification.macPermissionRequired,
          type: ToastType.error,
        );
      }
    } else if (Platform.isIOS) {
      final bool? granted = await flutterLocalNotificationsPlugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >()
          ?.requestPermissions(alert: true, badge: true, sound: true);
      if (granted != true) {
        notifyAmbient(
          NotifyTopic.systemPermission,
          t.notification.permissionRequired,
          type: ToastType.error,
        );
      }
    } else if (Platform.isAndroid) {
      final status = await Permission.notification.request();
      if (!status.isGranted) {
        notifyAmbient(
          NotifyTopic.systemPermission,
          t.notification.permissionRequired,
          type: ToastType.error,
        );
      }
    }
  } catch (e, stackTrace) {
    // 用户取消权限弹窗、系统拒绝等属于预期情况，不应作为未捕获异常上报。
    logger.w('权限请求异常', error: e, stackTrace: stackTrace);
    showErrorToast(t.notification.permissionRequired);
  }
}
