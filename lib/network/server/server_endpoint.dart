/// breeze-server 地址解析。
///
/// 注：因精力问题，服务端（`breeze-server`）与 Web / C/S 模式目前暂停推进，
/// 现有代码暂作保留。
///
/// 这里只做纯字符串 / `Uri` 处理，不依赖 `dart:io`，因此 Web Build
///（Phase 4 的 WASM 客户端）可以直接复用同一个服务端客户端。
library;

/// 服务端 API 前缀。
const String breezeServerApiPrefix = '/api/v1';

/// WebSocket 实时事件端点。
const String breezeServerWsPath = '$breezeServerApiPrefix/ws';

/// 规范化用户填写的服务器地址。
///
/// - 去掉首尾空白；
/// - 缺少协议时补 `http://`（局域网常见写法 `192.168.1.10:8080`）；
/// - 去掉末尾多余的 `/`，避免和 API 前缀拼出 `//api/v1`。
String normalizeServerUrl(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return '';
  final withScheme = trimmed.contains('://') ? trimmed : 'http://$trimmed';
  final uri = Uri.tryParse(withScheme);
  if (uri == null || uri.host.isEmpty) return '';
  final normalizedHost = uri.host.toLowerCase();
  var path = uri.path;
  while (path.endsWith('/')) {
    path = path.substring(0, path.length - 1);
  }
  final buffer = StringBuffer()
    ..write(uri.scheme.toLowerCase())
    ..write('://')
    ..write(normalizedHost);
  if (uri.hasPort) buffer.write(':${uri.port}');
  buffer.write(path);
  return buffer.toString();
}

/// 把 [baseUrl] + [path] 拼成完整 HTTP URL；[baseUrl] 无效时返回 null。
///
/// [query] 的值为 null 时跳过该参数，其余按 RFC 3986 转义。
Uri? buildServerApiUri(
  String baseUrl,
  String path, [
  Map<String, String?>? query,
]) {
  final base = Uri.tryParse(normalizeServerUrl(baseUrl));
  if (base == null || base.host.isEmpty) return null;
  final normalizedPath = path.startsWith('/') ? path : '/$path';
  // 自己拼 query：`Uri` 默认把空格编码成 `+`（form 编码），而服务端与
  // `assetUrl` 都用 RFC 3986 的 `%20`，这里保持一致。
  final encoded = <String>[];
  if (query != null) {
    for (final entry in query.entries) {
      final value = entry.value;
      if (value == null) continue;
      encoded.add(
        '${Uri.encodeComponent(entry.key)}='
        '${Uri.encodeComponent(value)}',
      );
    }
  }
  return base.replace(
    path: '${base.path}$normalizedPath',
    query: encoded.isEmpty ? null : encoded.join('&'),
  );
}

/// 把 [baseUrl] 换成 WebSocket 端点地址（`http -> ws`、`https -> wss`）。
Uri? buildServerWebSocketUri(
  String baseUrl, [
  String path = breezeServerWsPath,
]) {
  final http = buildServerApiUri(baseUrl, path);
  if (http == null) return null;
  final scheme = switch (http.scheme) {
    'https' => 'wss',
    'wss' => 'wss',
    _ => 'ws',
  };
  return http.replace(scheme: scheme);
}
