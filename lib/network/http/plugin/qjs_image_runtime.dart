import 'dart:typed_data';
import 'dart:convert';

import 'package:cbor/simple.dart' as cbor;
import 'package:zephyr/network/http/plugin/qjs_download_runtime.dart';
import 'package:zephyr/network/http/plugin/qjs_fetch_image_result.dart';
import 'package:zephyr/plugin/plugin_runtime_bridge_server.dart';
import 'package:zephyr/plugin/plugin_runtime_bridge.dart';
import 'package:zephyr/src/rust/api/qjs.dart';
import 'package:zephyr/util/async/worker_pool.dart';

typedef _QjsImageDecodeTask = ({Uint8List encoded, String source});

QjsFetchImageHttpResult _decodeQjsFetchImageResult(_QjsImageDecodeTask task) {
  return QjsFetchImageHttpResult.fromCbor(
    cbor.cbor.decode(task.encoded),
    source: task.source,
  );
}

/// 调用插件图片函数，并解码 Rust reqwest 返回的 CBOR 结果信息。
///
/// `source` 使用 Rust 侧回传的本次调用插件 id，不读取插件返回值里的 source。
Future<QjsFetchImageHttpResult> executeQjsFetchImageResult({
  required String pluginId,
  required String fnPath,
  required String argsJson,
  String? runtimeName,
  String? taskGroupKey,
}) async {
  final bridge = PluginRuntimeBridge.I;
  if (bridge is ServerPluginRuntimeBridge) {
    // C/S 客户端让服务端运行插件并取图，保留其真实 HTTP 状态与响应头。
    final decodedArgs = _decodeImageArgs(argsJson);
    final imageUrl = decodedArgs['url']?.toString() ?? '';
    final timeout = decodedArgs['timeoutMs'];
    return bridge.fetchImage(
      source: pluginId,
      url: imageUrl,
      timeoutMs: timeout is num ? timeout.toInt() : 30000,
      runtimeName: runtimeName ?? pluginId,
    );
  }
  final result = await runQjsTask<QjsCallResult>(
    pluginId: pluginId,
    fnPath: fnPath,
    argsJson: argsJson,
    runtimeName: runtimeName,
    taskGroupKey: taskGroupKey,
    call: qjsFetchImage,
  );
  final bytes = result.bytes;
  final source = result.source;
  // 大图 CBOR 解码会阻塞 UI isolate（Sentry ANR: _readBytes），放到后台 isolate。
  return runInIsolate(_decodeQjsFetchImageResult, (
    encoded: bytes,
    source: source,
  ));
}

Map<String, dynamic> _decodeImageArgs(String argsJson) {
  try {
    final decoded = jsonDecode(argsJson);
    return decoded is Map ? Map<String, dynamic>.from(decoded) : const {};
  } catch (_) {
    return const {};
  }
}
