/// 插件 runtime 的宿主能力桥。
///
/// 原生平台由 `plugin_runtime_bridge_frb.dart` 走 FRB → Rust QuickJS；
/// Web（`dart2wasm`）由 `plugin_runtime_bridge_server.dart` 转发到
/// `breeze-server` 的 `POST /api/v1/plugins/{uuid}/call`。
///
/// 业务代码只依赖本文件：`PluginRuntimeBridge.I` 由条件导入的工厂创建。
library;

import 'package:flutter/foundation.dart';
import 'package:zephyr/plugin/plugin_runtime_bridge_factory_io.dart'
    if (dart.library.js_interop) 'package:zephyr/plugin/plugin_runtime_bridge_factory_stub.dart'
    as bridge_factory;
import 'package:zephyr/src/rust/api/qjs.dart';
import 'package:zephyr/src/rust/qjs/frb_types.dart';

/// 插件执行与 runtime 生命周期所需的最小能力集合。
abstract interface class PluginRuntimeBridge {
  /// 插件是否在当前宿主里已有常驻 runtime。
  Future<bool> isRuntimeInitialized({required String name});

  /// 常驻 runtime 当前挂载的 bundle 名（JSON 字符串，`null`/空表示没有）。
  Future<String> currentBundle({required String runtimeName});

  /// 释放常驻 runtime。
  Future<bool> dropRuntime({required String runtimeName});

  /// 创建不预载 bundle 的 runtime，用于一次性调用传入源码的全局 runtime。
  Future<void> initializeRuntime({
    required String runtimeName,
    required bool injectFilesystem,
  });

  /// 一次性构建/替换 runtime 的 bundle。
  Future<QjsBundleInstallResult> buildRuntime({
    required String runtimeName,
    required bool injectFilesystem,
    required String bundleName,
    required String bundleJs,
    Uint8List? bytecode,
  });

  /// 执行插件函数；返回值与 FRB 侧 `QjsCallResult` 语义一致。
  Future<QjsCallResult> taskCall({
    required String runtimeName,
    required String source,
    required String taskGroupKey,
    required bool isOnce,
    String? bundleJs,
    String? bundleUrl,
    required String fnPath,
    required String argsJson,
  });

  /// 按任务组取消（Web 端没有本地任务调度，返回全零统计）。
  Future<QjsCancelTasksByGroupResult> cancelTasksByGroup({
    required String runtimeName,
    required String taskGroupKey,
  });

  /// 引擎字节码格式版本。
  int bytecodeVersion();

  /// 设置参与字节码缓存头校验的应用版本。
  void setBytecodeAppVersion({required String version});

  /// 把插件源码编译成可落盘字节码（仅原生平台）。
  Future<Uint8List> compileBundleBytecode({
    required String bundleName,
    required String source,
  });

  /// 当前生效的桥实现。
  static PluginRuntimeBridge get I =>
      _instance ??= bridge_factory.createBridge();

  static PluginRuntimeBridge? _instance;

  /// 测试注入替身；传 null 恢复默认实现。
  @visibleForTesting
  static set overrideForTest(PluginRuntimeBridge? bridge) => _instance = bridge;
}
