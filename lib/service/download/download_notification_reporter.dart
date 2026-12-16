import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/main.dart';
import 'package:zephyr/util/ohos/platform.dart';
import 'package:zephyr/util/ohos/notification.dart';
import 'package:zephyr/service/download/download_progress_reporter.dart';
import 'package:zephyr/widgets/toast.dart';
import 'package:zephyr/util/platform/platform_compat.dart';

/// 三端统一的下载完成/失败通知 reporter。
///
/// 下载过程中的进度通知由调用方各自处理：
/// - Android：通过 [FlutterForegroundTask.updateService] 更新前台服务通知
/// - 桌面端 / iOS：通过 [DownloadQueueManager.progressStream] 传播给 UI
class DownloadNotificationReporter extends DownloadProgressReporter {
  final FlutterLocalNotificationsPlugin? _notificationsPlugin;

  DownloadNotificationReporter({this._notificationsPlugin});

  FlutterLocalNotificationsPlugin get _plugin =>
      _notificationsPlugin ?? flutterLocalNotificationsPlugin;

  @override
  Future<void> sendNotification(String title, String body) async {
    // Web 端没有 flutter_local_notifications 实现，完成提示由应用内 toast 承担。
    if (isWeb) return;
    try {
      if (isOhos) {
        await publishOhosNotification(
          id: DateTime.now().millisecondsSinceEpoch ~/ 1000 % 2147483647,
          title: title,
          body: body,
        );
        return;
      }
      await _plugin.show(
        id: DateTime.now().millisecondsSinceEpoch ~/ 1000,
        title: title,
        body: body,
        payload: 'download_complete',
        notificationDetails: await _buildNotificationDetails(),
      );
    } catch (e, stackTrace) {
      // 通知是尽力而为：iOS 未授权、模拟器等场景会抛 PlatformException。
      logger.w('发送下载通知失败', error: e, stackTrace: stackTrace);
      showErrorToast(t.notification.permissionRequired);
    }
  }

  Future<NotificationDetails> _buildNotificationDetails() async {
    if (BreezePlatform.isAndroid) {
      return NotificationDetails(
        android: AndroidNotificationDetails(
          'download_complete',
          t.download.notificationCompleteTitle,
          channelDescription: t.download.notificationCompleteTitle,
          importance: Importance.max,
          priority: Priority.high,
          icon: '@mipmap/ic_launcher',
        ),
      );
    }

    if (BreezePlatform.isWindows) {
      return const NotificationDetails(windows: WindowsNotificationDetails());
    }

    if (BreezePlatform.isLinux) {
      return const NotificationDetails(linux: LinuxNotificationDetails());
    }

    if (BreezePlatform.isMacOS || BreezePlatform.isIOS) {
      return const NotificationDetails(
        iOS: DarwinNotificationDetails(
          presentAlert: true,
          presentSound: true,
          presentBadge: true,
        ),
        macOS: DarwinNotificationDetails(
          presentAlert: true,
          presentSound: true,
          presentBadge: true,
        ),
      );
    }

    return const NotificationDetails();
  }
}
