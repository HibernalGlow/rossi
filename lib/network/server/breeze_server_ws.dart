/// `breeze-server` 的 WebSocket 实时事件客户端。
///
/// 注：因精力问题，服务端（`breeze-server`）与 Web / C/S 模式目前暂停推进，
/// 现有代码暂作保留。
///
/// 只依赖 `package:web_socket_channel`，不引入 `dart:io`，Web Build 可直接复用。
/// 服务端帧格式为 `{"kind": "...", "at": <epochMs>, "data": ...}`，类型有
/// `hello` / `download.task` / `download.progress` / `db.change` / `lagged` / `pong`。
library;

import 'dart:async';
import 'dart:convert';

import 'package:web_socket_channel/web_socket_channel.dart';
import 'package:zephyr/network/server/breeze_server_client.dart'
    show ServerDownloadTaskView;
import 'package:zephyr/network/server/server_endpoint.dart';

/// 事件类型常量。
class BreezeServerEventKinds {
  const BreezeServerEventKinds._();

  static const String hello = 'hello';
  static const String downloadTask = 'download.task';
  static const String downloadProgress = 'download.progress';
  static const String dbChange = 'db.change';
  static const String lagged = 'lagged';
  static const String pong = 'pong';

  /// 服务端开始一次云同步（手动或排期）。
  static const String syncStarted = 'sync.started';

  /// 服务端同步成功，`data` 里带 `mode` / `manual` / `summary`。
  static const String syncSucceeded = 'sync.succeeded';

  /// 服务端同步失败，`data` 里带 `error` / `decryptionFailed`。
  static const String syncFailed = 'sync.failed';
}

/// 一条服务端实时事件。
class BreezeServerEvent {
  const BreezeServerEvent({
    required this.kind,
    required this.atMs,
    required this.data,
  });

  final String kind;
  final int atMs;
  final Object? data;

  DateTime? get at =>
      atMs <= 0 ? null : DateTime.fromMillisecondsSinceEpoch(atMs);

  Map<String, dynamic>? get dataMap =>
      data is Map ? Map<String, dynamic>.from(data as Map) : null;

  /// `download.task` / `download.progress` 的 `data` 就是 `TaskView`。
  ServerDownloadTaskView? get task {
    final map = dataMap;
    if (map == null) return null;
    return ServerDownloadTaskView.fromJson(map);
  }

  /// `db.change` 里被写过的表名。
  List<String> get changedTables {
    final map = dataMap;
    if (map == null) return const <String>[];
    final tables = (map['tables'] as List?) ?? const [];
    return tables.map((table) => table?.toString() ?? '').toList();
  }

  /// `lagged` 事件里被跳过的广播条数。
  int get skipped => (dataMap?['skipped'] as num?)?.toInt() ?? 0;

  /// `hello` 里服务端上报的 schema 版本。
  int get schemaVersion => (dataMap?['schemaVersion'] as num?)?.toInt() ?? 0;

  /// `hello` 里服务端上报的版本号。
  String get serverVersion => dataMap?['version']?.toString() ?? '';

  /// 是否是服务端云同步的结果事件（`sync.succeeded` / `sync.failed`）。
  bool get isSyncEvent =>
      kind == BreezeServerEventKinds.syncSucceeded ||
      kind == BreezeServerEventKinds.syncFailed;

  /// 同步事件是否由用户手动触发（排期触发的为 false）。
  bool get syncManual => dataMap?['manual'] == true;

  /// `sync.failed` 里的错误文案；其他事件为空串。
  String get syncError => dataMap?['error']?.toString() ?? '';

  /// `sync.failed` 是否属于「云端数据无法用当前密钥解密」。
  bool get syncDecryptionFailed => dataMap?['decryptionFailed'] == true;

  static BreezeServerEvent? tryParse(String raw) {
    final text = raw.trim();
    if (text.isEmpty) return null;
    Object? decoded;
    try {
      decoded = jsonDecode(text);
    } catch (_) {
      return null;
    }
    if (decoded is! Map) return null;
    final kind = decoded['kind']?.toString().trim() ?? '';
    if (kind.isEmpty) return null;
    return BreezeServerEvent(
      kind: kind,
      atMs: (decoded['at'] as num?)?.toInt() ?? 0,
      data: decoded['data'],
    );
  }
}

/// 连接状态。
enum BreezeServerWsStatus { stopped, connecting, connected, reconnecting }

/// 可注入的信道构造器，测试里换成内存信道或本地 `WebSocket`。
typedef BreezeServerChannelFactory = WebSocketChannel Function(Uri uri);

/// 通过 `/api/v1/ws` 订阅服务端实时事件。
///
/// 生命周期：
/// - [start] 后按 [reconnectDelay] 在断线时用指数退避重连（封顶
///   [maxReconnectDelay]），直到 [stop]；
/// - 连接建立后按 [pingInterval] 主动发 `{"type":"ping"}` 保活；
/// - 收到 `hello` 后把 backoff 重置为初始值。
class BreezeServerWsClient {
  BreezeServerWsClient({
    required this.baseUrl,
    BreezeServerChannelFactory? channelFactory,
    this.pingInterval = const Duration(seconds: 25),
    this.reconnectDelay = const Duration(milliseconds: 500),
    this.maxReconnectDelay = const Duration(seconds: 30),
  }) : _channelFactory = channelFactory ?? WebSocketChannel.connect;

  /// 用户配置的服务器地址（已规范化）。
  final String baseUrl;

  /// ping 间隔；`Duration.zero` 表示不主动 ping。
  final Duration pingInterval;

  /// 首次重连等待时间，之后每次翻倍。
  final Duration reconnectDelay;

  /// 重连等待时间上限。
  final Duration maxReconnectDelay;

  final BreezeServerChannelFactory _channelFactory;

  final StreamController<BreezeServerEvent> _events =
      StreamController<BreezeServerEvent>.broadcast();
  final StreamController<BreezeServerWsStatus> _statuses =
      StreamController<BreezeServerWsStatus>.broadcast();

  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _channelSubscription;
  Timer? _pingTimer;
  Timer? _reconnectTimer;
  Duration _currentDelay = Duration.zero;
  bool _enabled = false;
  BreezeServerWsStatus _status = BreezeServerWsStatus.stopped;

  /// 全部事件流。
  Stream<BreezeServerEvent> get events => _events.stream;

  /// 连接状态流。
  Stream<BreezeServerWsStatus> get statuses => _statuses.stream;

  BreezeServerWsStatus get status => _status;

  /// 是否已启动（含重连等待中）。
  bool get isEnabled => _enabled;

  /// 是否已建立连接。
  bool get isConnected => _status == BreezeServerWsStatus.connected;

  /// 按事件类型过滤的事件流。
  Stream<BreezeServerEvent> watchKind(String kind) =>
      _events.stream.where((event) => event.kind == kind);

  /// `download.task` 事件（入队 / 开始 / 结束 / 取消）。
  Stream<ServerDownloadTaskView> get downloadTaskEvents => _events.stream
      .where((event) => event.kind == BreezeServerEventKinds.downloadTask)
      .map((event) => event.task)
      .where((task) => task != null)
      .cast<ServerDownloadTaskView>();

  /// `download.progress` 事件（章节数 / 页数）。
  Stream<ServerDownloadTaskView> get downloadProgressEvents => _events.stream
      .where((event) => event.kind == BreezeServerEventKinds.downloadProgress)
      .map((event) => event.task)
      .where((task) => task != null)
      .cast<ServerDownloadTaskView>();

  /// 下载任务 + 进度合成一条流，便于上层只订阅一次。
  Stream<ServerDownloadTaskView> get downloadEvents => _events.stream
      .where(
        (event) =>
            event.kind == BreezeServerEventKinds.downloadTask ||
            event.kind == BreezeServerEventKinds.downloadProgress,
      )
      .map((event) => event.task)
      .where((task) => task != null)
      .cast<ServerDownloadTaskView>();

  /// `db.change` 事件携带的表名列表。
  Stream<List<String>> get dbChangeEvents => _events.stream
      .where((event) => event.kind == BreezeServerEventKinds.dbChange)
      .map((event) => event.changedTables);

  /// 服务端消费过慢、部分事件被跳过；订阅方应主动做一次全量刷新。
  Stream<int> get laggedEvents => _events.stream
      .where((event) => event.kind == BreezeServerEventKinds.lagged)
      .map((event) => event.skipped);

  /// 建立连接（幂等）。地址不可用时返回 false。
  bool start() {
    if (_enabled) return true;
    if (buildServerWebSocketUri(baseUrl) == null) return false;
    _enabled = true;
    _currentDelay = reconnectDelay;
    _connect();
    return true;
  }

  /// 主动断开并停止重连。
  Future<void> stop() async {
    _enabled = false;
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    _pingTimer?.cancel();
    _pingTimer = null;
    await _channelSubscription?.cancel();
    _channelSubscription = null;
    final channel = _channel;
    _channel = null;
    if (channel != null) {
      try {
        await channel.sink.close();
      } catch (_) {
        // 关连接失败不影响本地状态。
      }
    }
    _emitStatus(BreezeServerWsStatus.stopped);
  }

  /// 发送 `{"type":"ping"}`；未连接时什么都不做。
  void ping() {
    _send(<String, Object?>{'type': 'ping'});
  }

  /// 按类型过滤订阅；传空表示订阅全部事件。
  void subscribe(List<String> kinds) {
    _send(<String, Object?>{'type': 'subscribe', 'kinds': kinds});
  }

  Future<void> dispose() async {
    await stop();
    await _events.close();
    await _statuses.close();
  }

  void _send(Map<String, Object?> payload) {
    final channel = _channel;
    if (channel == null) return;
    try {
      channel.sink.add(jsonEncode(payload));
    } catch (_) {
      // 写失败时交给断线重连处理。
    }
  }

  void _connect() {
    if (!_enabled) return;
    final uri = buildServerWebSocketUri(baseUrl);
    if (uri == null) return;
    _emitStatus(BreezeServerWsStatus.connecting);

    final WebSocketChannel channel;
    try {
      channel = _channelFactory(uri);
    } catch (_) {
      _scheduleReconnect();
      return;
    }
    _channel = channel;
    unawaited(
      channel.ready.then(
        (_) {},
        onError: (Object error, StackTrace stackTrace) {
          if (identical(_channel, channel)) {
            _handleDisconnect();
          }
        },
      ),
    );
    _channelSubscription = channel.stream.listen(
      _handleMessage,
      onError: (Object error, StackTrace stackTrace) => _handleDisconnect(),
      onDone: _handleDisconnect,
      cancelOnError: true,
    );
    _emitStatus(BreezeServerWsStatus.connected);
    _currentDelay = reconnectDelay;
    _startPing();
    // 连接就绪后立即 ping 一次，顺便验证链路。
    ping();
  }

  void _handleMessage(dynamic message) {
    if (message is! String) {
      // 服务端只发文本帧，其余忽略。
      if (message is List<int>) {
        final text = utf8.decode(message, allowMalformed: true);
        _dispatch(BreezeServerEvent.tryParse(text));
      }
      return;
    }
    _dispatch(BreezeServerEvent.tryParse(message));
  }

  void _dispatch(BreezeServerEvent? event) {
    if (event == null || _events.isClosed) return;
    if (event.kind == BreezeServerEventKinds.hello) {
      _currentDelay = reconnectDelay;
    }
    _events.add(event);
  }

  void _startPing() {
    _pingTimer?.cancel();
    if (pingInterval <= Duration.zero) return;
    _pingTimer = Timer.periodic(pingInterval, (_) => ping());
  }

  void _handleDisconnect() {
    _pingTimer?.cancel();
    _pingTimer = null;
    final subscription = _channelSubscription;
    _channelSubscription = null;
    if (subscription != null) {
      unawaited(subscription.cancel());
    }
    final channel = _channel;
    _channel = null;
    if (channel != null) {
      try {
        unawaited(channel.sink.close().catchError((Object _) {}));
      } catch (_) {
        // 忽略关闭失败。
      }
    }
    if (!_enabled) {
      _emitStatus(BreezeServerWsStatus.stopped);
      return;
    }
    _scheduleReconnect();
  }

  void _scheduleReconnect() {
    if (!_enabled) return;
    _reconnectTimer?.cancel();
    _emitStatus(BreezeServerWsStatus.reconnecting);
    final delay = _currentDelay <= Duration.zero
        ? const Duration(milliseconds: 200)
        : _currentDelay;
    _reconnectTimer = Timer(delay, () {
      _reconnectTimer = null;
      final next = _currentDelay * 2;
      _currentDelay = next > maxReconnectDelay ? maxReconnectDelay : next;
      _connect();
    });
  }

  void _emitStatus(BreezeServerWsStatus status) {
    if (identical(_status, status) &&
        status != BreezeServerWsStatus.connecting) {
      return;
    }
    _status = status;
    if (!_statuses.isClosed) _statuses.add(status);
  }
}
