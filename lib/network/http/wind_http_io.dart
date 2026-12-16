/// `WindHttp` 的原生（IO）实现：转发到 Rust `reqwest`。
///
/// 保留全部原生能力：DoH、HTTP / SOCKS5 代理、TLS 校验开关、`download()`
/// 流式写盘（带进度回调）。行为与 `rust/src/api/http.rs` 的 `HttpClient` 一致。
library;

import 'package:flutter_rust_bridge/flutter_rust_bridge_for_generated.dart';
import 'package:zephyr/network/http/wind_http_shared.dart';
import 'package:zephyr/service/performance/performance_monitor_service.dart';
import 'package:zephyr/src/rust/api/http.dart' as rust;

export 'package:zephyr/network/http/wind_http_shared.dart'
    show FetchResponse, FetchException, WindHttpClient, resolveWindHttpUrl;

/// Fetch 风格 HTTP 客户端。
///
/// 每次 `WindHttp()` / `fetch()` 都会新建底层 reqwest client（不复用全局单例）。
///
/// 响应状态码非 2xx 时抛出 [FetchException]（异常携带完整响应，便于降级）。
///
/// ```dart
/// try {
///   final res = await fetch(
///     'https://example.com/api',
///     method: 'POST',
///     headers: {'Accept': 'application/json'},
///     body: {'q': 'hi'},
///   );
///   print(res.json);
/// } on FetchException catch (e) {
///   print('${e.status} ${e.url}: ${e.bodyPreview}');
/// }
/// ```
class WindHttp implements WindHttpClient {
  WindHttp._(this._client);

  final rust.HttpClient _client;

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
  }) {
    final timeout = receiveTimeout ?? const Duration(seconds: 30);
    final connect = connectTimeout ?? const Duration(seconds: 15);
    return WindHttp._(
      rust.HttpClient.create(
        options: rust.HttpClientOptions(
          baseUrl: baseUrl,
          defaultHeaders: headers,
          timeoutMs: BigInt.from(timeout.inMilliseconds),
          connectTimeoutMs: BigInt.from(connect.inMilliseconds),
          followRedirects: followRedirects,
          noProxy: noProxy,
          httpProxy: httpProxy,
          dangerAcceptInvalidCerts: dangerAcceptInvalidCerts,
          userAgent: userAgent,
        ),
      ),
    );
  }

  /// 强制直连（忽略代理）。
  factory WindHttp.direct({
    Duration? connectTimeout,
    Duration? receiveTimeout,
    bool followRedirects = true,
  }) {
    return WindHttp(
      connectTimeout: connectTimeout,
      receiveTimeout: receiveTimeout,
      followRedirects: followRedirects,
      noProxy: true,
    );
  }

  String get baseUrl => _client.baseUrl();

  Map<String, String> get defaultHeaders => _client.defaultHeaders();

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
    final resolvedHeaders = headers == null
        ? null
        : Map<String, String>.from(headers);
    final encoded = encodeWindHttpBody(body, resolvedHeaders);
    final sw = Stopwatch()..start();

    try {
      final raw = await _client.fetch(
        url: url,
        init: rust.FetchInit(
          method: method,
          headers: resolvedHeaders,
          query: stringifyWindHttpQuery(query),
          body: encoded,
          timeoutMs: timeout == null ? null : BigInt.from(timeout.inMilliseconds),
          followRedirects: followRedirects,
        ),
      );
      sw.stop();
      final response = FetchResponse(
        status: raw.status,
        statusText: raw.statusText,
        ok: raw.ok,
        redirected: raw.redirected,
        url: raw.url,
        headers: raw.headers,
        body: raw.body,
      );
      PerformanceMonitorService.instance.recordNetworkRequest(
        url: response.url.isNotEmpty ? response.url : url,
        method: method,
        durationMs: sw.elapsedMilliseconds,
        statusCode: response.status,
        transferredBytes: response.body.length,
        isError: !response.ok,
      );
      response.ensureOk();
      return response;
    } on FetchException {
      rethrow;
    } catch (_) {
      sw.stop();
      PerformanceMonitorService.instance.recordNetworkRequest(
        url: url,
        method: method,
        durationMs: sw.elapsedMilliseconds,
        isError: true,
      );
      rethrow;
    }
  }

  /// 流式下载到本地文件。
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
    final resolvedHeaders = headers == null
        ? null
        : Map<String, String>.from(headers);
    final encoded = encodeWindHttpBody(body, resolvedHeaders);
    final init = rust.FetchInit(
      method: method,
      headers: resolvedHeaders,
      query: stringifyWindHttpQuery(query),
      body: encoded,
      timeoutMs: timeout == null ? null : BigInt.from(timeout.inMilliseconds),
    );

    final sw = Stopwatch()..start();
    var receivedBytes = 0;

    if (onReceiveProgress == null) {
      try {
        await _client.download(url: url, savePath: savePath, init: init);
        sw.stop();
        PerformanceMonitorService.instance.recordNetworkRequest(
          url: url,
          method: method,
          durationMs: sw.elapsedMilliseconds,
          statusCode: 200,
          isError: false,
        );
      } catch (_) {
        sw.stop();
        PerformanceMonitorService.instance.recordNetworkRequest(
          url: url,
          method: method,
          durationMs: sw.elapsedMilliseconds,
          isError: true,
        );
        rethrow;
      }
      return;
    }

    final sink = RustStreamSink<rust.HttpProgress>();
    final future = _client.download(
      url: url,
      savePath: savePath,
      init: init,
      progress: sink,
    );
    final sub = sink.stream.listen((event) {
      receivedBytes = event.received.toInt();
      onReceiveProgress(receivedBytes, event.total?.toInt() ?? -1);
    });
    try {
      await future;
      sw.stop();
      PerformanceMonitorService.instance.recordNetworkRequest(
        url: url,
        method: method,
        durationMs: sw.elapsedMilliseconds,
        statusCode: 200,
        transferredBytes: receivedBytes,
        isError: false,
      );
    } catch (_) {
      sw.stop();
      PerformanceMonitorService.instance.recordNetworkRequest(
        url: url,
        method: method,
        durationMs: sw.elapsedMilliseconds,
        transferredBytes: receivedBytes,
        isError: true,
      );
      rethrow;
    } finally {
      await sub.cancel();
    }
  }

  /// 释放底层连接。
  ///
  /// Rust 侧每次 `WindHttp()` 都会新建独立 client，离开作用域后即被回收；
  /// 这里只做幂等占位，供调用方在 `finally` 里统一关闭（Web 实现需要真正关闭）。
  @override
  void close() {}

  /// 无状态占位，保持与 Web 实现一致的可用性。
  void dispose() => close();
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
