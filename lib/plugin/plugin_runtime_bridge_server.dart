/// Web 瘦客户端的插件桥：把插件调用转发到 `breeze-server`。
///
/// - 执行：`POST /api/v1/plugins/{uuid}/call`，返回 JSON 时把 `data` 重新编码
///   成 UTF-8，二进制（`Uint8Array`）时直接透传，与 FRB 侧语义一致；
/// - runtime 生命周期：常驻 runtime 由服务端维护，客户端"始终已就绪"，
///   `buildRuntime` 是空操作（服务端首次调用时惰性安装 bundle 并跑 `init`）；
/// - 取消：服务端没有按任务组取消的端点，返回全零统计，由上层忽略；
/// - 字节码：浏览器没有本地字节码缓存，编译接口直接报不支持。
library;

import 'dart:typed_data';

import 'package:zephyr/network/server/breeze_server_client.dart';
import 'package:zephyr/network/server/server_session.dart';
import 'package:zephyr/network/http/plugin/qjs_fetch_image_result.dart';
import 'package:zephyr/plugin/plugin_runtime_bridge.dart';
import 'package:zephyr/src/rust/api/qjs.dart';
import 'package:zephyr/src/rust/qjs/frb_types.dart';

class ServerPluginRuntimeBridge implements PluginRuntimeBridge {
  const ServerPluginRuntimeBridge({this.client});

  /// 测试注入的客户端；为空时取 [ServerSession.instance]。
  final BreezeServerClient? client;

  BreezeServerClient get _client =>
      client ?? ServerSession.instance.requireClient;

  Future<QjsFetchImageHttpResult> fetchImage({
    required String source,
    required String url,
    required int timeoutMs,
    required String runtimeName,
  }) async {
    final response = await _client.fetchPluginImage(
      uuid: source,
      url: url,
      timeoutMs: timeoutMs,
      runtimeName: runtimeName,
    );
    final bytes = response.bodyBytes;
    return QjsFetchImageHttpResult(
      source: source,
      bytes: bytes,
      statusCode: response.statusCode,
      responseBodyLength: bytes.length,
      responseHeaders: response.headers,
      error: response.statusCode >= 400 ? 'HTTP ${response.statusCode}' : null,
    );
  }

  @override
  Future<bool> isRuntimeInitialized({required String name}) async => true;

  @override
  Future<String> currentBundle({required String runtimeName}) async =>
      runtimeName;

  @override
  Future<bool> dropRuntime({required String runtimeName}) async => true;

  @override
  Future<void> initializeRuntime({
    required String runtimeName,
    required bool injectFilesystem,
  }) async {
    // 服务端在插件调用时自行创建并管理 runtime。
  }

  @override
  Future<QjsBundleInstallResult> buildRuntime({
    required String runtimeName,
    required bool injectFilesystem,
    required String bundleName,
    required String bundleJs,
    Uint8List? bytecode,
  }) async {
    // 服务端在首次 `call` 时惰性安装 bundle，客户端不需要预装。
    return const QjsBundleInstallResult(usedBytecode: false);
  }

  @override
  Future<QjsCallResult> taskCall({
    required String runtimeName,
    required String source,
    required String taskGroupKey,
    required bool isOnce,
    String? bundleJs,
    String? bundleUrl,
    required String fnPath,
    required String argsJson,
  }) async {
    // 服务端在真正执行插件函数前会惰性安装 bundle 并同步执行 init。
    // 客户端生命周期管理器仍会按原生语义显式请求 init，这里消费该请求，
    // 避免服务端首个 call 的 ensure_ready 与显式 init 连续运行两次。
    if (fnPath.trim() == 'init') {
      return QjsCallResult(source: source, bytes: Uint8List(0));
    }

    final uuid = source.trim().isNotEmpty ? source.trim() : runtimeName.trim();
    final result = await _client.callPlugin(
      uuid: uuid,
      fnPath: fnPath,
      argsJson: argsJson,
      runtimeName: runtimeName,
    );
    return QjsCallResult(source: result.source, bytes: result.bytes);
  }

  @override
  Future<QjsCancelTasksByGroupResult> cancelTasksByGroup({
    required String runtimeName,
    required String taskGroupKey,
  }) async {
    return const QjsCancelTasksByGroupResult(
      cancelled: 0,
      notFound: 0,
      failedRuntimeGroups: <String>[],
    );
  }

  @override
  int bytecodeVersion() => 0;

  @override
  void setBytecodeAppVersion({required String version}) {}

  @override
  Future<Uint8List> compileBundleBytecode({
    required String bundleName,
    required String source,
  }) {
    throw UnsupportedError('插件字节码编译只在原生平台可用');
  }
}
