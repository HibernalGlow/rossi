/// `WindHttp` 的平台无关部分：响应 / 异常类型与共用编解码工具。
///
/// IO（Rust `reqwest`）与 Web（`package:http`）两套实现共用这里的类型，
/// 因此本文件只依赖 `dart:convert` / `dart:typed_data`。
library;

import 'dart:convert';
import 'dart:typed_data';

/// 对齐浏览器 `Response` 的响应快照。
///
/// 实例本身不会因非 2xx 自动抛错；`WindHttp.fetch` 会调用 [ensureOk]。
/// 按状态码降级时捕获 [FetchException] 并读取 [FetchException.response]。
class FetchResponse {
  FetchResponse({
    required this.status,
    this.statusText = '',
    this.url = '',
    this.redirected = false,
    Map<String, String>? headers,
    Uint8List? body,
    bool? ok,
  }) : headers = headers ?? const <String, String>{},
       body = body ?? Uint8List(0),
       ok = ok ?? (status >= 200 && status < 300);

  final int status;
  final String statusText;
  final bool ok;
  final bool redirected;
  final String url;
  final Map<String, String> headers;
  final Uint8List body;

  /// 非 2xx 时抛出 [FetchException]。
  void ensureOk() {
    if (!ok) {
      throw FetchException(this);
    }
  }

  String get text => utf8.decode(body, allowMalformed: true);

  dynamic get json {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return null;
    return jsonDecode(trimmed);
  }

  /// 按名字取响应头，大小写不敏感。
  String? header(String name) {
    final target = name.toLowerCase();
    for (final entry in headers.entries) {
      if (entry.key.toLowerCase() == target) {
        return entry.value;
      }
    }
    return null;
  }
}

/// 非 2xx 响应异常。
///
/// [response] 保留完整响应（状态码、响应头、响应体），调用方仍可按需降级。
class FetchException implements Exception {
  FetchException(this.response);

  final FetchResponse response;

  /// 响应正文摘要：空白折叠并截断到 300 字符，便于日志输出。
  late final String bodyPreview = _buildBodyPreview(response.text);

  int get status => response.status;
  String get statusText => response.statusText;
  String get url => response.url;

  @override
  String toString() {
    final reason = statusText.isEmpty ? '' : ' $statusText';
    final body = bodyPreview.isEmpty ? '' : '\n$bodyPreview';
    return 'FetchException: HTTP $status$reason ($url)$body';
  }

  static String _buildBodyPreview(String text) {
    final normalized = text.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (normalized.length <= 300) {
      return normalized;
    }
    return '${normalized.substring(0, 300)}…';
  }
}

/// `WindHttp` 的最小出站契约。
///
/// `WindHttpAdapterClient` 与测试替身只依赖这个接口：真正实现的代理 / TLS /
/// 浏览器网络栈细节都藏在各自平台文件里。
abstract interface class WindHttpClient {
  Future<FetchResponse> fetch(
    String url, {
    String method,
    Map<String, String>? headers,
    Object? body,
    Map<String, dynamic>? query,
    Duration? timeout,
    bool? followRedirects,
  });

  void close();
}

/// 解析请求地址，与 Rust 侧 `HttpClient::resolve_url` 完全一致：
///
/// - 已是 `http://` / `https://` 时原样返回；
/// - [baseUrl] 为空时原样返回；
/// - 否则去掉 [baseUrl] 尾部斜杠后按「以 `/` 开头直接拼、否则补 `/`」拼接。
String resolveWindHttpUrl(String baseUrl, String url) {
  final trimmed = url.trim();
  if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
    return trimmed;
  }
  if (baseUrl.isEmpty) return trimmed;
  var base = baseUrl;
  while (base.endsWith('/')) {
    base = base.substring(0, base.length - 1);
  }
  if (trimmed.startsWith('/')) {
    return '$base$trimmed';
  }
  return '$base/$trimmed';
}

/// 把 `Map<String, dynamic>` 查询参数转成字符串表。
Map<String, String>? stringifyWindHttpQuery(Map<String, dynamic>? query) {
  if (query == null || query.isEmpty) return null;
  return query.map((key, value) => MapEntry(key, value?.toString() ?? ''));
}

/// 把查询参数合并进已经带查询串的 URL。
///
/// 既有参数保留，[query] 中的同名参数覆盖旧值（不产生重复键，服务端按
/// 单值解析时行为可预期）。
Uri mergeWindHttpQuery(Uri uri, Map<String, dynamic>? query) {
  final extra = stringifyWindHttpQuery(query);
  if (extra == null) return uri;
  final merged = <String, String>{
    for (final entry in uri.queryParameters.entries) entry.key: entry.value,
    ...extra,
  };
  // 用 RFC 3986 的 `%20`（`Uri.encodeQueryComponent` 会给空格出 `+`，
  // 与服务端和 `assetUrl` 的既有约定不一致）。
  final encoded = <String>[
    for (final entry in merged.entries)
      '${Uri.encodeComponent(entry.key)}=${Uri.encodeComponent(entry.value)}',
  ];
  return uri.replace(query: encoded.join('&'));
}

/// 编码请求体，与 Rust 侧 `_encodeBody` 一致：
///
/// - 二进制 / 字符串原样转字节；
/// - 其余（JSON 对象等）`jsonEncode` 后按 UTF-8 编码，并补默认 `Content-Type`。
Uint8List? encodeWindHttpBody(Object? body, Map<String, String>? headers) {
  if (body == null) return null;
  if (body is Uint8List) return body;
  if (body is List<int>) return Uint8List.fromList(body);
  if (body is String) return Uint8List.fromList(utf8.encode(body));
  headers?.putIfAbsent('Content-Type', () => 'application/json; charset=utf-8');
  return Uint8List.fromList(utf8.encode(jsonEncode(body)));
}
