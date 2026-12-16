/// 原生平台：`breeze-server` 请求走本机 Rust 网络栈。
///
/// 注：因精力问题，服务端（`breeze-server`）与 Web / C/S 模式目前暂停推进，
/// 现有代码暂作保留。
library;

import 'package:http/http.dart' as http;
import 'package:zephyr/network/http/wind_http_client_adapter.dart';

/// 创建服务端 API 客户端。
///
/// 用 [WindHttpAdapterClient] 承载，因此 HTTP / SOCKS5 代理、DoH 与「关闭 TLS
/// 校验」这些本地设置对连远端 `breeze-server` 同样生效。
http.Client createServerHttpClient({required String baseUrl}) =>
    WindHttpAdapterClient(baseUrl: baseUrl);
