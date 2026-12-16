/// 原生平台：插件 runtime 走 FRB → Rust QuickJS。
library;

import 'dart:typed_data';

import 'package:zephyr/plugin/plugin_runtime_bridge.dart';
import 'package:zephyr/src/rust/api/qjs.dart';
import 'package:zephyr/src/rust/qjs/frb_types.dart';

class FrbPluginRuntimeBridge implements PluginRuntimeBridge {
  const FrbPluginRuntimeBridge();

  @override
  Future<bool> isRuntimeInitialized({required String name}) =>
      isQjsRuntimeInitialized(name: name);

  @override
  Future<String> currentBundle({required String runtimeName}) =>
      qjsCurrentBundle(runtimeName: runtimeName);

  @override
  Future<bool> dropRuntime({required String runtimeName}) =>
      qjsDropRuntime(runtimeName: runtimeName);

  @override
  Future<void> initializeRuntime({
    required String runtimeName,
    required bool injectFilesystem,
  }) async {
    await buildQjsRuntime(
      request: QjsRuntimeBuildRequest(
        runtimeName: runtimeName,
        injectFilesystem: injectFilesystem,
      ),
    );
  }

  @override
  Future<QjsBundleInstallResult> buildRuntime({
    required String runtimeName,
    required bool injectFilesystem,
    required String bundleName,
    required String bundleJs,
    Uint8List? bytecode,
  }) {
    return buildQjsRuntime(
      request: QjsRuntimeBuildRequest(
        runtimeName: runtimeName,
        injectFilesystem: injectFilesystem,
        bundle: QjsRuntimeBundleBuild(
          bundleName: bundleName,
          bundleJs: bundleJs,
          bytecode: bytecode,
        ),
      ),
    );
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
  }) {
    return qjsTaskCall(
      runtimeName: runtimeName,
      source: source,
      taskGroupKey: taskGroupKey,
      isOnce: isOnce,
      bundleJs: bundleJs,
      bundleUrl: bundleUrl,
      fnPath: fnPath,
      argsJson: argsJson,
    );
  }

  @override
  Future<QjsCancelTasksByGroupResult> cancelTasksByGroup({
    required String runtimeName,
    required String taskGroupKey,
  }) {
    return qjsCancelTasksByGroup(
      runtimeName: runtimeName,
      taskGroupKey: taskGroupKey,
    );
  }

  @override
  int bytecodeVersion() => qjsBytecodeVersion();

  @override
  void setBytecodeAppVersion({required String version}) =>
      qjsSetBytecodeAppVersion(version: version);

  @override
  Future<Uint8List> compileBundleBytecode({
    required String bundleName,
    required String source,
  }) => qjsCompileBundleBytecode(bundleName: bundleName, source: source);
}
