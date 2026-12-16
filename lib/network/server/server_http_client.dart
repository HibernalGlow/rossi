/// `breeze-server` HTTP 客户端的平台选择。
///
/// 注：因精力问题，服务端（`breeze-server`）与 Web / C/S 模式目前暂停推进，
/// 现有代码暂作保留。
///
/// - 原生：`server_http_client_io.dart`，用 `WindHttp` 适配器发出请求，连接远端
///   服务端时与本机插件请求共用代理 / DoH / TLS 配置；
/// - Web：`server_http_client_web.dart`，浏览器自带网络栈，直接用 `http.Client()`。
library;

export 'package:zephyr/network/server/server_http_client_io.dart'
    if (dart.library.js_interop) 'package:zephyr/network/server/server_http_client_web.dart'
    show createServerHttpClient;
