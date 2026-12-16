import 'dart:async';

import 'package:zephyr/config/global/global.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/main.dart';
import 'package:zephyr/service/download/download_queue_manager.dart';
import 'package:zephyr/util/ohos/background_task.dart';
import 'package:zephyr/util/ohos/platform.dart';

/// OHOS dataTransfer 长时任务封装。
///
/// 与 Android 的 [ForegroundTaskService] 对应，只负责长时任务生命周期与
/// 下载通知展示，不涉及下载业务逻辑：
/// - 队列有任务时申请长时任务，应用退到后台后进程不被挂起
/// - 下载进度通过系统 live view 通知展示
/// - 队列清空后停止长时任务并移除通知
class OhosBackgroundTaskService {
  OhosBackgroundTaskService._();

  static final OhosBackgroundTaskService instance =
      OhosBackgroundTaskService._();

  /// 系统要求 dataTransfer 长时任务在 10 分钟内至少更新一次进度，
  /// 这里用心跳兜底，避免下载长时间无进度导致任务被系统回收。
  static const Duration _heartbeatInterval = Duration(minutes: 5);

  bool _running = false;
  bool _wantRunning = false;
  Future<void> _operations = Future<void>.value();

  StreamSubscription<DownloadProgress>? _progressSubscription;
  Timer? _heartbeat;
  bool _publishing = false;
  bool _publishAgain = false;

  String _title = '';
  String _fileName = '';
  String _text = '';
  int _progress = 0;

  bool get isRunning => _running;

  /// 应用冷启动后若还有未完成下载，重新申请长时任务。
  Future<void> syncOnAppStart() async {
    if (!isOhos) return;
    if (await DownloadQueueManager.instance.queueLength <= 0) return;
    try {
      await start();
    } catch (e, stackTrace) {
      logger.w('OHOS 长时任务冷启动失败', error: e, stackTrace: stackTrace);
    }
  }

  /// 订阅下载进度并同步到长时任务通知；应用启动后调用一次。
  void listenEvents() {
    if (!isOhos) return;
    _progressSubscription ??= DownloadQueueManager.instance.progressStream
        .listen(_onProgress);
  }

  /// 申请长时任务；已在运行时仅确保任务存活。
  Future<void> start() {
    if (!isOhos) return Future<void>.value();
    _wantRunning = true;
    return _enqueue(() async {
      if (!_wantRunning || _running) return;
      _title = appName;
      _fileName = appName;
      _text = t.foregroundTask.waitingForTask;
      _progress = 0;
      try {
        _running = await startOhosBackgroundDownload(
          title: _title,
          fileName: _fileName,
          text: _text,
          progress: _progress,
        );
      } catch (e, stackTrace) {
        // 通知权限被拒或系统拒绝长时任务时下载仍可进行，只是退后台可能被挂起。
        _running = false;
        logger.w('OHOS 长时任务启动失败', error: e, stackTrace: stackTrace);
      }
      if (_running) {
        _startHeartbeat();
      }
    });
  }

  /// 停止长时任务并移除通知。
  Future<void> stop() {
    if (!isOhos) return Future<void>.value();
    _wantRunning = false;
    return _enqueue(() async {
      _stopHeartbeat();
      if (!_running) return;
      _running = false;
      try {
        await stopOhosBackgroundDownload();
      } catch (e, stackTrace) {
        logger.w('OHOS 长时任务停止失败', error: e, stackTrace: stackTrace);
      }
    });
  }

  void dispose() {
    _progressSubscription?.cancel();
    _progressSubscription = null;
    _stopHeartbeat();
  }

  void _onProgress(DownloadProgress progress) {
    if (!_running) return;
    _fileName = progress.comicName;
    _text = progress.message;
    final percent = progress.percent;
    if (percent != null) {
      _progress = percent < 0 ? 0 : (percent > 100 ? 100 : percent);
    }
    unawaited(_publish());
  }

  Future<void> _publish() async {
    if (!_running) return;
    if (_publishing) {
      _publishAgain = true;
      return;
    }
    _publishing = true;
    try {
      do {
        _publishAgain = false;
        await updateOhosBackgroundDownload(
          title: _title,
          fileName: _fileName,
          text: _text,
          progress: _progress,
        );
      } while (_publishAgain && _running);
    } catch (e, stackTrace) {
      logger.w('更新 OHOS 下载通知失败', error: e, stackTrace: stackTrace);
    } finally {
      _publishing = false;
    }
  }

  Future<void> _enqueue(Future<void> Function() action) {
    final next = _operations.then((_) => action());
    _operations = next.catchError((Object _) {});
    return next;
  }

  void _startHeartbeat() {
    _heartbeat?.cancel();
    _heartbeat = Timer.periodic(_heartbeatInterval, (_) {
      if (_running) {
        unawaited(_publish());
      }
    });
  }

  void _stopHeartbeat() {
    _heartbeat?.cancel();
    _heartbeat = null;
  }
}
