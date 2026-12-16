import 'package:flutter/services.dart';

import 'package:zephyr/util/platform/platform_compat.dart';

/// iOS 静音后台保活通道，实现在 ios/Runner/AppDelegate.swift。
///
/// 该能力通过在后台循环播放无声音频维持进程运行，属于实验性开关；
/// 会增加耗电，并可能被来电、Siri 或系统策略中断。
const MethodChannel _channel = MethodChannel('zephyr/ios_background');

/// 启动静音保活；必须在 App 处于前台时调用。
Future<bool> startIosBackgroundKeepAlive() async {
  if (!BreezePlatform.isIOS) {
    throw UnsupportedError('startIosBackgroundKeepAlive is iOS-only');
  }
  return await _channel.invokeMethod<bool>('start') ?? false;
}

/// 停止静音保活并释放音频会话。
Future<bool> stopIosBackgroundKeepAlive() async {
  if (!BreezePlatform.isIOS) {
    throw UnsupportedError('stopIosBackgroundKeepAlive is iOS-only');
  }
  return await _channel.invokeMethod<bool>('stop') ?? false;
}
