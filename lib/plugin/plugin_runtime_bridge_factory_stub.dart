/// Web（`dart2wasm`）：插件执行全部转发给 `breeze-server`。
///
/// 注：因精力问题，Web 瘦客户端与服务端（`breeze-server`）C/S 模式目前暂停推进，
/// 现有代码暂作保留。
library;

import 'package:zephyr/plugin/plugin_runtime_bridge.dart';
import 'package:zephyr/plugin/plugin_runtime_bridge_server.dart';

PluginRuntimeBridge createBridge() => const ServerPluginRuntimeBridge();
