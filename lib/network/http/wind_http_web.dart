/// `WindHttp` 的 Web 实现：基于 `package:http`（浏览器里是 `BrowserClient`）。
///
/// 注：因精力问题，Web 瘦客户端与服务端（`breeze-server`）C/S 模式目前暂停推进，
/// 现有代码暂作保留。
///
/// 对外契约与原生实现一致：URL 解析、查询参数合并、默认请求头 + 单次请求头、
/// 请求体编码、超时、重定向与 `ensureOk()`。浏览器无法控制的代理 / TLS / UA
/// 开关与浏览器禁止的请求头会被静默忽略，保证 `BrowserClient` 不因它们抛错。
///
/// 浏览器没有本地文件系统，[WindHttp.download] 直接抛 [UnsupportedError]，
/// 下载 / 导出必须走 `breeze-server` 的 HTTP 端点。
library;

import 'dart:async';

import 'package:flutter/foundation.dart';

import 'package:http/http.dart' as http;
import 'package:zephyr/network/http/wind_http_shared.dart';

export 'package:zephyr/network/http/wind_http_shared.dart'
    show FetchResponse, FetchException, WindHttpClient, resolveWindHttpUrl;

/// 浏览器禁止脚本设置的请求头（`BrowserClient` 直接抛错，这里预先过滤）。
const Set<String> _kForbiddenHeaders = <String>{
  'user-agent',
  'referer',
  'host',
  'origin',
  'cookie',
  'content-length',
  'connection',
  'accept-encoding',
};

/// 浏览器禁止的前缀（`sec-*` / `proxy-*`）。
const List<String> _kForbiddenPrefixes = <String>['sec-', 'proxy-'];

bool isBrowserForbiddenHeader(String name) {
  final lower = name.trim().toLowerCase();
  if (_kForbiddenHeaders.contains(lower)) return true;
  for (final prefix in _kForbiddenPrefixes) {
    if (lower.startsWith(prefix)) return true;
  }
  return false;
}

/// Fetch 风格 HTTP 客户端（Web）。
class WindHttp implements WindHttpClient {
  WindHttp._({
    required this._client,
    required this._ownsClient,
    required this.baseUrl,
    required this.defaultHeaders,
    required this.receiveTimeout,
    required this.followRedirects,
  });

  /// 创建客户端。
  ///
  /// [noProxy] / [httpProxy] / [dangerAcceptInvalidCerts] / [userAgent] 只对
  /// 原生实现有意义，这里接受但忽略（浏览器自己管代理与 TLS）。
  /// [httpClient] 供测试注入；不传时用平台默认 `http.Client()`。
  factory WindHttp({
    String? baseUrl,
    Map<String, String>? headers,
    Duration? connectTimeout,
    Duration? receiveTimeout,
    bool followRedirects = true,
    bool noProxy = false,
    String? httpProxy,
    bool? dangerAcceptInvalidCerts,
    String? userAgent,
    http.Client? httpClient,
  }) {
    final ownsClient = httpClient == null;
    return WindHttp._(
      client: httpClient ?? http.Client(),
      ownsClient: ownsClient,
      baseUrl: (baseUrl ?? '').trim(),
      defaultHeaders: Map<String, String>.unmodifiable(headers ?? const {}),
      receiveTimeout: receiveTimeout ?? const Duration(seconds: 30),
      followRedirects: followRedirects,
    );
  }

  /// 强制直连：浏览器里与普通客户端等价（代理由浏览器决定）。
  factory WindHttp.direct({
    Duration? connectTimeout,
    Duration? receiveTimeout,
    bool followRedirects = true,
    http.Client? httpClient,
  }) {
    return WindHttp(
      connectTimeout: connectTimeout,
      receiveTimeout: receiveTimeout,
      followRedirects: followRedirects,
      noProxy: true,
      httpClient: httpClient,
    );
  }

  final http.Client _client;
  final bool _ownsClient;

  /// 基础地址；非空时相对路径会拼在它后面。
  final String baseUrl;

  /// 客户端级默认请求头。
  final Map<String, String> defaultHeaders;

  /// 默认整请求超时。
  final Duration receiveTimeout;

  /// 默认是否跟随重定向。
  final bool followRedirects;

  /// `fetch(url, { method, headers, body, query, timeout })`
  ///
  /// 非 2xx 响应抛出 [FetchException]。
  @override
  Future<FetchResponse> fetch(
    String url, {
    String method = 'GET',
    Map<String, String>? headers,
    Object? body,
    Map<String, dynamic>? query,
    Duration? timeout,
    bool? followRedirects,
  }) async {
    final resolvedHeaders = <String, String>{...defaultHeaders};
    if (headers != null) {
      for (final entry in headers.entries) {
        _putHeader(resolvedHeaders, entry.key, entry.value);
      }
    }
    final encoded = encodeWindHttpBody(body, resolvedHeaders);

    final uri = mergeWindHttpQuery(
      Uri.parse(resolveWindHttpUrl(baseUrl, url)),
      query,
    );
    final request = http.Request(method.toUpperCase(), uri)
      ..followRedirects = followRedirects ?? this.followRedirects;
    if (encoded != null) {
      request.bodyBytes = encoded;
    }
    for (final entry in resolvedHeaders.entries) {
      if (isBrowserForbiddenHeader(entry.key)) {
        debugPrint('[WindHttp] 浏览器禁止的请求头已忽略: ${entry.key}');
        continue;
      }
      request.headers[entry.key] = entry.value;
    }

    final effectiveTimeout = timeout ?? receiveTimeout;
    final streamed = await _client.send(request).timeout(effectiveTimeout);
    final bytes = await streamed.stream.toBytes().timeout(effectiveTimeout);

    final response = FetchResponse(
      status: streamed.statusCode,
      statusText: streamed.reasonPhrase ?? '',
      url: streamed.request?.url.toString() ?? uri.toString(),
      // 浏览器不暴露重定向后的最终地址（重定向响应对脚本不透明）。
      redirected: false,
      headers: Map<String, String>.from(streamed.headers),
      body: Uint8List.fromList(bytes),
    );
    response.ensureOk();
    return response;
  }

  /// 浏览器没有本地文件系统：下载 / 导出必须走 `breeze-server`。
  Future<void> download(
    String url,
    String savePath, {
    String method = 'GET',
    Map<String, String>? headers,
    Object? body,
    Map<String, dynamic>? query,
    Duration? timeout,
    void Function(int received, int total)? onReceiveProgress,
  }) async {
    throw UnsupportedError('Web 端不支持直接流式写入本地路径');
  }

  /// 关闭底层 `http.Client`（注入的客户端由调用方负责）。
  @override
  void close() {
    if (_ownsClient) _client.close();
  }

  /// [close] 的别名，便于与 `http.Client` 的用法保持一致。
  void dispose() => close();

  /// 大小写不敏感地写入请求头：同名旧值被覆盖，不会产生重复键。
  static void _putHeader(
    Map<String, String> target,
    String name,
    String value,
  ) {
    final lower = name.toLowerCase();
    for (final key in target.keys.toList(growable: false)) {
      if (key.toLowerCase() == lower) {
        target.remove(key);
      }
    }
    target[name] = value;
  }
}

/// 顶层 fetch：每次新建默认客户端。
Future<FetchResponse> fetch(
  String url, {
  String method = 'GET',
  Map<String, String>? headers,
  Object? body,
  Map<String, dynamic>? query,
  Duration? timeout,
  bool? followRedirects,
}) => WindHttp().fetch(
  url,
  method: method,
  headers: headers,
  body: body,
  query: query,
  timeout: timeout,
  followRedirects: followRedirects,
);

/// 顶层直连 fetch：每次新建直连客户端。
Future<FetchResponse> fetchDirect(
  String url, {
  String method = 'GET',
  Map<String, String>? headers,
  Object? body,
  Map<String, dynamic>? query,
  Duration? timeout,
}) => WindHttp.direct().fetch(
  url,
  method: method,
  headers: headers,
  body: body,
  query: query,
  timeout: timeout,
);
