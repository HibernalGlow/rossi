import 'package:flutter/services.dart';

import 'package:zephyr/util/ohos/platform.dart';

/// OHOS 长时任务（dataTransfer）通道，实现在 BreezeOhosPlugin。
///
/// 与 Android 前台服务对应：下载期间申请长时任务，避免应用退到后台后
/// 进程被挂起；系统 live view 通知由原生侧按下载进度更新。
const MethodChannel _channel = MethodChannel('zephyr/ohos_file');

/// 申请 dataTransfer 长时任务并写入首帧下载进度通知。
Future<bool> startOhosBackgroundDownload({
  required String title,
  required String fileName,
  required String text,
  required int progress,
}) async {
  if (!isOhos) {
    throw UnsupportedError('startOhosBackgroundDownload is OHOS-only');
  }
  return await _channel.invokeMethod<bool>('startBackgroundDownload', {
        'title': title,
        'fileName': fileName,
        'text': text,
        'progress': progress,
      }) ??
      false;
}

/// 更新长时任务通知；长时任务不在运行时返回 false。
Future<bool> updateOhosBackgroundDownload({
  required String title,
  required String fileName,
  required String text,
  required int progress,
}) async {
  if (!isOhos) {
    throw UnsupportedError('updateOhosBackgroundDownload is OHOS-only');
  }
  return await _channel.invokeMethod<bool>('updateBackgroundDownload', {
        'title': title,
        'fileName': fileName,
        'text': text,
        'progress': progress,
      }) ??
      false;
}

/// 停止长时任务并移除通知。
Future<void> stopOhosBackgroundDownload() async {
  if (!isOhos) {
    throw UnsupportedError('stopOhosBackgroundDownload is OHOS-only');
  }
  await _channel.invokeMethod<void>('stopBackgroundDownload');
}
