import 'dart:isolate';
import 'dart:typed_data';
import 'dart:convert';

import 'package:cbor/simple.dart' as cbor;
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:zephyr/network/http/plugin/qjs_download_runtime.dart';
import 'package:zephyr/network/http/plugin/qjs_fetch_image_result.dart';
import 'package:zephyr/plugin/plugin_runtime_bridge_server.dart';
import 'package:zephyr/plugin/plugin_runtime_bridge.dart';
import 'package:zephyr/src/rust/api/qjs.dart';
import 'package:zephyr/util/async/worker_pool.dart';

typedef _DecodedQjsFetchImageWire = ({
  TransferableTypedData bytes,
  int? statusCode,
  int? responseBodyLength,
  String? error,
});

_DecodedQjsFetchImageWire _decodeQjsFetchImageWire(
  TransferableTypedData encoded,
  String source,
) {
  final raw = encoded.materialize().asUint8List();
  final decoded = QjsFetchImageHttpResult.fromCbor(
    cbor.cbor.decode(raw),
    source: source,
  );
  return (
    bytes: TransferableTypedData.fromList(<TypedData>[decoded.bytes]),
    statusCode: decoded.statusCode,
    responseBodyLength: decoded.responseBodyLength,
    error: decoded.error,
  );
}

Future<_DecodedQjsFetchImageWire> _decodeQjsFetchImageInWorker(
  TransferableTypedData transferable,
  String source,
) {
  return runInWorker(() => _decodeQjsFetchImageWire(transferable, source));
}

@visibleForTesting
Future<QjsFetchImageHttpResult> decodeQjsFetchImageBytesInWorkerForTest(
  Uint8List bytes, {
  required String source,
}) async {
  final transferable = TransferableTypedData.fromList(<TypedData>[bytes]);
  final wire = await _decodeQjsFetchImageInWorker(transferable, source);
  return QjsFetchImageHttpResult(
    source: source,
    bytes: wire.bytes.materialize().asUint8List(),
    statusCode: wire.statusCode,
    responseBodyLength: wire.responseBodyLength,
    error: wire.error,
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
  // 大图 CBOR 解码放到常驻 worker 池并用 TransferableTypedData 双向零拷贝传输：
  // 避免阻塞 UI isolate，也避免 Release 模式下 compute/Isolate.run 逐图 spawn 新 isolate
  // 和深拷贝大图字节造成的帧抖动与 GC 压力。
  final transferable = TransferableTypedData.fromList(<TypedData>[bytes]);
  final wire = await _decodeQjsFetchImageInWorker(transferable, source);
  return QjsFetchImageHttpResult(
    source: source,
    bytes: wire.bytes.materialize().asUint8List(),
    statusCode: wire.statusCode,
    responseBodyLength: wire.responseBodyLength,
    error: wire.error,
  );
}

Map<String, dynamic> _decodeImageArgs(String argsJson) {
  try {
    final decoded = jsonDecode(argsJson);
    return decoded is Map ? Map<String, dynamic>.from(decoded) : const {};
  } catch (_) {
    return const {};
  }
}
