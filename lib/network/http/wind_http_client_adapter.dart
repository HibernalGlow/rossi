/// `http.Client` 适配层：让 `BreezeServerClient` 之类的 `package:http` 调用方
/// 也能走 [WindHttp]。
///
/// 原生平台上这带来一个好处：连接远端 `breeze-server` 时沿用本机 Rust 侧的
/// 代理 / DoH / TLS 配置（与插件请求同一套出站策略）。
///
/// 代价：`WindHttp.fetch` 返回的是完整字节，因此这里把响应体整体缓冲后再交给
/// 调用方；`/downloads/comics/{...}/export` 这种整包 ZIP 用它会占一份等量内存。
/// 需要流式导出时仍应注入标准 `http.Client()`（`BreezeServerClient` 的默认行为）。
library;

import 'dart:async';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:zephyr/network/http/wind_http.dart';

/// 用 [WindHttp] 承载请求的 `http.BaseClient`。
///
/// 非 2xx 响应不会被抛成异常，而是照常作为 `StreamedResponse` 返回，
/// 保持 `package:http` 调用方的错误处理路径不变。
class WindHttpAdapterClient extends http.BaseClient {
  WindHttpAdapterClient({
    String? baseUrl,
    Map<String, String>? headers,
    Duration? connectTimeout,
    Duration? receiveTimeout,
    bool followRedirects = true,
    bool noProxy = false,
    String? httpProxy,
    bool? dangerAcceptInvalidCerts,
    String? userAgent,
    WindHttpClient? windHttp,
  }) : _ownHttp = windHttp == null,
       _http =
           windHttp ??
           WindHttp(
             baseUrl: baseUrl,
             headers: headers,
             connectTimeout: connectTimeout,
             receiveTimeout: receiveTimeout,
             followRedirects: followRedirects,
             noProxy: noProxy,
             httpProxy: httpProxy,
             dangerAcceptInvalidCerts: dangerAcceptInvalidCerts,
             userAgent: userAgent,
           );

  final WindHttpClient _http;
  final bool _ownHttp;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final bodyBytes = await request.finalize().toBytes();
    try {
      final response = await _http.fetch(
        request.url.toString(),
        method: request.method,
        headers: Map<String, String>.from(request.headers),
        body: bodyBytes.isEmpty ? null : Uint8List.fromList(bodyBytes),
        followRedirects: request.followRedirects,
      );
      return _toStreamed(response, request);
    } on FetchException catch (error) {
      return _toStreamed(error.response, request);
    }
  }

  @override
  void close() {
    if (_ownHttp) _http.close();
    super.close();
  }

  static http.StreamedResponse _toStreamed(
    FetchResponse response,
    http.BaseRequest request,
  ) {
    return http.StreamedResponse(
      http.ByteStream.fromBytes(response.body),
      response.status,
      contentLength: response.body.length,
      request: request,
      headers: response.headers,
      reasonPhrase: response.statusText,
      isRedirect: false,
      persistentConnection: false,
    );
  }
}
