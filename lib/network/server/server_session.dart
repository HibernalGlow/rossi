/// `breeze-server` 连接会话（Web 瘦客户端与原生完整 C/S 模式共用）。
///
/// 注：因精力问题，服务端（`breeze-server`）与 Web / C/S 模式目前暂停推进，
/// 现有代码暂作保留。
///
/// 完整 C/S 模式下插件调用、图片、导出都走服务端，因此客户端需要一个进程级的
/// 连接句柄：登录（确认地址可用）后由 `RemoteDatabase` 建立，之后插件桥、
/// 图片代理、下载/导出与服务端网络设置都从这里取 [BreezeServerClient]。
///
/// 这里只持有对象与地址，不做平台判断，也不依赖 `dart:io`，
/// 因此原生平台与 Web 都能编译。
library;

import 'package:zephyr/network/server/breeze_server_client.dart';
import 'package:zephyr/network/server/breeze_server_ws.dart';

/// 当前生效的服务端会话。
class ServerSession {
  ServerSession._();

  /// 全局单例；Web 启动时由 `RemoteDatabase.open` 填充。
  static final ServerSession instance = ServerSession._();

  BreezeServerClient? _client;
  BreezeServerWsClient? _ws;
  String _baseUrl = '';

  /// 已连接的客户端；未连接时为 null。
  BreezeServerClient? get client => _client;

  /// 已连接的实时事件客户端；未连接时为 null。
  BreezeServerWsClient? get ws => _ws;

  /// 已规范化的服务端地址；未连接时为空串。
  String get baseUrl => _baseUrl;

  /// 是否已连接。
  bool get isConnected => _client != null;

  /// 取客户端，未连接时抛 [StateError]（调用方应先确认 [isConnected]）。
  BreezeServerClient get requireClient {
    final client = _client;
    if (client == null) {
      throw StateError('breeze-server 未连接，请先在设置页填写服务器地址');
    }
    return client;
  }

  /// 绑定一次已确认可用的连接。
  ///
  /// 重复绑定同一地址时保留既有连接；地址变化时先释放旧连接。
  void attach({
    required String baseUrl,
    required BreezeServerClient client,
    BreezeServerWsClient? ws,
  }) {
    final normalized = baseUrl.trim();
    if (_client != null && _baseUrl == normalized) {
      if (ws != null && _ws == null) {
        _ws = ws;
      }
      return;
    }
    _detach();
    _baseUrl = normalized;
    _client = client;
    _ws = ws;
  }

  /// 断开并释放连接。
  Future<void> disconnect() async {
    final ws = _ws;
    _detach();
    if (ws != null) {
      await ws.dispose();
    }
  }

  void _detach() {
    final client = _client;
    final ws = _ws;
    _client = null;
    _ws = null;
    _baseUrl = '';
    client?.close();
    if (ws != null) {
      // 释放由 [disconnect] 负责；这里只断开，不重复 close。
      ws.stop();
    }
  }
}
