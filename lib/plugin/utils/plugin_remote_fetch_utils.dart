/// 插件远端抓取的门面：C/S 模式交给 `breeze-server`，本地模式直连。
///
/// 注：因精力问题，服务端（`breeze-server`）与 Web / C/S 模式目前暂停推进，
/// 服务端代理分支暂作保留；本地模式继续正常维护。
///
/// 完整 C/S 模式下浏览器 / 原生 App 都不该自己访问第三方：
/// - 服务端的 HTTP / SOCKS5 代理、DoH 与 TLS 配置对插件抓取同样生效；
/// - Web 端不再撞 GitHub / CDN 的 CORS；
/// - `.br` bundle 由服务端解压，浏览器不需要 brotli 能力。
///
/// 本地模式（Standalone）保持原样：仍然走 [`WindHttp`]（Rust `reqwest`，
/// 带本地代理 / DoH / TLS 设置）。
library;

import 'dart:async';

import 'package:zephyr/config/client_mode/app_client_mode.dart';
import 'package:zephyr/network/http/wind_http.dart';
import 'package:zephyr/network/server/breeze_server_client.dart';
import 'package:zephyr/network/server/server_session.dart';

/// 插件远端请求的默认超时。
///
/// 镜像链 / release 链可能要在服务端串行试多个候选，客户端的整请求超时
/// 必须比单跳超时宽松，否则会先于服务端结论断开。
const Duration kPluginRemoteTimeout = Duration(seconds: 60);

/// 一次插件远端抓取的结果。
///
/// [brotliDecoded] 为 true 表示正文已由服务端解压，调用方不要重复解压。
class PluginRemoteResponse {
  const PluginRemoteResponse({
    required this.response,
    this.brotliDecoded = false,
  });

  final FetchResponse response;
  final bool brotliDecoded;
}

/// 在 C/S 模式下用服务端客户端执行一次动作。
///
/// 已建立连接时复用 [ServerSession] 的客户端；否则按用户填写的地址临时建一个，
/// 用完立刻关闭（插件抓取是低频动作，不需要常驻连接池）。
Future<T> withPluginServerClient<T>(
  Future<T> Function(BreezeServerClient client) action,
) async {
  final session = ServerSession.instance;
  if (session.isConnected) {
    return action(session.requireClient);
  }
  final baseUrl = AppClientModeStore.serverUrl;
  if (baseUrl.isEmpty) {
    throw StateError('breeze-server 未连接，请先在设置页填写服务器地址');
  }
  final client = BreezeServerClient(
    baseUrl: baseUrl,
    requestTimeout: kPluginRemoteTimeout,
  );
  try {
    return await action(client);
  } finally {
    client.close();
  }
}

/// 抓取一个插件远端资源。
///
/// 语义与 [`WindHttp.fetch`] 一致：非 2xx 抛 [FetchException]（[FetchException.response]
/// 仍带着完整响应，调用方可以按状态码降级）。C/S 模式下一次请求就把状态码与正文
/// 带回来，因此错误分支与本地模式完全同构。
Future<PluginRemoteResponse> fetchPluginRemote(
  String url, {
  Map<String, String>? headers,
  Duration connectTimeout = const Duration(seconds: 12),
  Duration receiveTimeout = const Duration(seconds: 30),
  bool followRedirects = true,
  bool acceptErrorStatus = true,
}) async {
  final resolved = url.trim();
  if (resolved.isEmpty) {
    throw ArgumentError('URL 不能为空');
  }

  if (AppClientModeStore.isServerMode) {
    final ServerPluginFetchResult result;
    try {
      result = await withPluginServerClient(
        (client) => client.fetchPluginRemoteUrl(
          url: resolved,
          headers: headers ?? const <String, String>{},
          timeout: receiveTimeout > kPluginRemoteTimeout
              ? receiveTimeout
              : kPluginRemoteTimeout,
          acceptErrorStatus: acceptErrorStatus,
        ),
      );
    } on BreezeServerException catch (error) {
      // 传输层失败：转成 StateError，与插件链路其它错误保持同一种文案来源。
      throw StateError(error.message);
    }
    final response = FetchResponse(
      status: result.status,
      url: result.url.isEmpty ? resolved : result.url,
      headers: result.headers,
      body: result.bytes,
    );
    response.ensureOk();
    return PluginRemoteResponse(
      response: response,
      brotliDecoded: result.brotliDecoded,
    );
  }

  final client = WindHttp(
    connectTimeout: connectTimeout,
    receiveTimeout: receiveTimeout,
    followRedirects: followRedirects,
  );
  final response = await client.fetch(resolved, headers: headers);
  return PluginRemoteResponse(response: response);
}

/// 服务端抓云端插件列表：[sourceUrl] 为空时走完整降级链。
Future<String> fetchServerCloudPluginListPayload({
  String sourceUrl = '',
}) async {
  final list = await withPluginServerClient(
    (client) => client.fetchCloudPluginList(
      sourceUrl: sourceUrl,
      timeout: kPluginRemoteTimeout,
    ),
  );
  final payload = list.payload.trim();
  if (payload.isEmpty) {
    throw StateError('云端插件列表为空: ${list.url}');
  }
  return payload;
}

/// 服务端检查插件更新通道的远端版本。
Future<String> fetchServerPluginLatestVersion({
  String npmName = '',
  String updateUrl = '',
}) async {
  final check = await withPluginServerClient(
    (client) => client.checkPluginUpdate(
      npmName: npmName,
      updateUrl: updateUrl,
      timeout: kPluginRemoteTimeout,
    ),
  );
  final version = check.version.trim();
  if (version.isEmpty) {
    throw StateError('服务端未返回插件版本: ${check.url}');
  }
  return version;
}

/// 服务端跑一次插件 `getInfo`（安装 / 更新插件时解析 uuid 与版本）。
Future<Map<String, dynamic>> inspectPluginScriptViaServer(String script) {
  return withPluginServerClient(
    (client) =>
        client.inspectPluginScript(script, timeout: kPluginRemoteTimeout),
  );
}

/// 读取插件调试 bundle 的脚本正文。
///
/// C/S 模式走服务端（代理 / DoH 生效，浏览器也不需要第三方 CORS）；
/// 本地模式保持原有的直连实现。
Future<String> fetchPluginDebugBundle(String url) async {
  final resolved = url.trim();
  if (resolved.isEmpty) {
    throw ArgumentError('调试地址不能为空');
  }
  if (AppClientModeStore.isServerMode) {
    final response = await fetchPluginRemote(resolved);
    return response.response.text;
  }
  final response = await fetchDirect(resolved);
  return response.text;
}
