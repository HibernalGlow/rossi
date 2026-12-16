import 'dart:async';

import 'package:flutter/widgets.dart';

import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/main.dart';
import 'package:zephyr/service/download/download_queue_manager.dart';
import 'package:zephyr/util/ios/background_keep_alive.dart';
import 'package:zephyr/util/platform/platform_compat.dart';

/// iOS 静音后台保活封装。
///
/// 仅当用户开启实验性开关且下载队列有任务时运行：原生侧循环播放无声音频，
/// 让插件驱动的 Dart 下载在退后台后继续。队列清空或关闭开关时立即停止。
class IosBackgroundKeepAliveService with WidgetsBindingObserver {
  IosBackgroundKeepAliveService._() {
    WidgetsBinding.instance.addObserver(this);
  }

  static final IosBackgroundKeepAliveService instance =
      IosBackgroundKeepAliveService._();

  bool _running = false;

  bool get _enabled =>
      BreezePlatform.isIOS && globalSetting.iosBackgroundKeepAliveEnabled;

  /// 设置开关变化后调用：开启且队列有任务时启动，关闭时停止。
  Future<void> applySetting() async {
    if (!BreezePlatform.isIOS) return;
    if (!_enabled) {
      await stop();
      return;
    }
    if (await DownloadQueueManager.instance.queueLength > 0) {
      await start();
    }
  }

  /// 应用冷启动后若还有未完成下载，在前台重新启动保活。
  Future<void> syncOnAppStart() async {
    if (!_enabled) return;
    if (await DownloadQueueManager.instance.queueLength <= 0) return;
    await start();
  }

  /// 下载队列开始处理任务时调用。
  Future<void> start({bool force = false}) async {
    if (!_enabled) return;
    if (_running && !force) return;
    try {
      _running = await startIosBackgroundKeepAlive();
      if (!_running) {
        logger.w('iOS 静音后台保活启动失败');
      }
    } catch (e, stackTrace) {
      _running = false;
      logger.w('iOS 静音后台保活启动失败', error: e, stackTrace: stackTrace);
    }
  }

  /// 下载队列清空或关闭开关时调用。
  Future<void> stop() async {
    if (!BreezePlatform.isIOS) return;
    if (!_running) return;
    _running = false;
    try {
      await stopIosBackgroundKeepAlive();
    } catch (e, stackTrace) {
      logger.w('iOS 静音后台保活停止失败', error: e, stackTrace: stackTrace);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    unawaited(_ensureRunningAfterResume());
  }

  Future<void> _ensureRunningAfterResume() async {
    if (!_enabled) return;
    if (await DownloadQueueManager.instance.queueLength <= 0) {
      await stop();
      return;
    }
    // 来电/Siri 等中断可能已经停掉原生播放器，回前台时强制重建。
    await start(force: true);
  }
}
