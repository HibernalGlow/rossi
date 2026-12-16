/// 原生平台：按 [AppClientMode] 选择插件 runtime 桥。
///
/// - [AppClientMode.local]：`FrbPluginRuntimeBridge`，插件跑在本进程 Rust QuickJS；
/// - [AppClientMode.server]：`ServerPluginRuntimeBridge`，插件转发给 `breeze-server`。
library;

import 'package:zephyr/config/client_mode/app_client_mode.dart';
import 'package:zephyr/plugin/plugin_runtime_bridge.dart';
import 'package:zephyr/plugin/plugin_runtime_bridge_frb.dart';
import 'package:zephyr/plugin/plugin_runtime_bridge_server.dart';

PluginRuntimeBridge createBridge() {
  if (AppClientModeStore.isServerMode) {
    return const ServerPluginRuntimeBridge();
  }
  return const FrbPluginRuntimeBridge();
}
