/// Fetch 风格 HTTP 客户端的统一门面。
///
/// 平台实现由条件导入选择：
/// - 原生（`dart:io`）：`wind_http_io.dart` → Rust `reqwest`（DoH / 代理 / TLS）；
/// - Web（`dart.library.js_interop`）：`wind_http_web.dart` → `package:http`。
///
/// 共享的 [FetchResponse] / [FetchException] 是纯 Dart 类，任何平台都能直接构造
/// 与断言，业务代码不需要关心底层是 Rust 还是浏览器。
///
/// ```dart
/// final res = await fetch('https://example.com/api');
/// print(res.json);
/// ```
library;

export 'package:zephyr/network/http/wind_http_shared.dart'
    show
        FetchResponse,
        FetchException,
        WindHttpClient,
        resolveWindHttpUrl,
        stringifyWindHttpQuery,
        mergeWindHttpQuery,
        encodeWindHttpBody;
export 'package:zephyr/network/http/wind_http_io.dart'
    if (dart.library.js_interop) 'package:zephyr/network/http/wind_http_web.dart'
    show WindHttp, fetch, fetchDirect;
