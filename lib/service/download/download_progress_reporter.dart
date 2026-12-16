import 'package:zephyr/config/global/global.dart';
import 'package:zephyr/i18n/strings.g.dart';

/// 下载进度报告抽象接口
///
/// 用于将下载逻辑与平台特定的进度报告机制解耦。
/// Android 端通过前台服务通知栏报告进度，桌面端通过 Stream 通知 UI。
abstract class DownloadProgressReporter {
  /// 当前正在下载的漫画名称
  String comicName = appDisplayName;

  /// 当前进度消息
  String message = t.foregroundTask.waitingForTask;

  void Function(String comicName, String message, int? percent)? _onUpdate;

  /// 设置进度更新回调
  void setOnUpdate(
    void Function(String comicName, String message, int? percent) callback,
  ) {
    _onUpdate = callback;
  }

  /// 更新进度消息；[percent] 为当前章节百分比（0-100），未知时传 null。
  void updateMessage(String msg, {int? percent}) {
    message = msg;
    _onUpdate?.call(comicName, msg, percent);
  }

  /// 更新漫画名称
  void updateComicName(String name) {
    comicName = name;
    _onUpdate?.call(name, message, null);
  }

  /// 发送系统通知（下载完成/失败）
  Future<void> sendNotification(String title, String body);
}
