//! 浏览器跨域（CORS）行为：预检、普通请求、错误响应，以及带 `Origin` 的
//! WebSocket 握手。
//!
//! Web 瘦客户端（Flutter Web / WASM）与服务端不同源，浏览器会强制：
//! 1. 非简单请求先发 `OPTIONS` 预检，预检必须带 `Access-Control-Allow-*`；
//! 2. 每个真实响应（含 4xx/5xx、404 fallback、405）都要带 `Access-Control-Allow-Origin`，
//!    否则 JS 只能看到不透明的网络错误；
//! 3. 只有 `Access-Control-Expose-Headers` 里列出的响应头才能被 JS 读到
//!    （客户端要读 `ETag` 做资产缓存、读 `Content-Disposition` 拿导出文件名）。

mod common;

use std::time::Duration;

use axum::http::{Method, StatusCode};
use breeze_server::app;
use futures_util::StreamExt;
use serde_json::json;
use tokio::net::TcpListener;
use tokio_tungstenite::tungstenite::Message;
use tokio_tungstenite::tungstenite::client::IntoClientRequest;

/// 浏览器 Web 客户端的来源（与 `:8080` 的服务端不同源）。
const BROWSER_ORIGIN: &str = "http://localhost:3000";

fn text_header(response: &common::ApiResponse, name: &str) -> String {
    response
        .headers
        .get(name)
        .map(|value| value.to_str().expect("header is ascii").to_string())
        .unwrap_or_default()
}

fn allow_origin(response: &common::ApiResponse) -> String {
    text_header(response, "access-control-allow-origin")
}

/// 预检必须短路返回成功，并带齐 origin / method / header / max-age。
#[tokio::test]
async fn options_preflight_returns_cors_headers() {
    let router = app(common::state());
    let response = common::call_raw(
        &router,
        Method::OPTIONS,
        "/api/v1/plugins/demo/call",
        &[
            ("origin", BROWSER_ORIGIN),
            ("access-control-request-method", "POST"),
            (
                "access-control-request-headers",
                "content-type, if-none-match",
            ),
        ],
        None,
    )
    .await;

    assert!(
        response.status.is_success(),
        "preflight status {}",
        response.status
    );
    assert!(
        response.body.is_empty(),
        "preflight must not carry a body, got {} bytes",
        response.body.len()
    );
    assert_eq!(allow_origin(&response), "*");

    let methods = text_header(&response, "access-control-allow-methods");
    for method in ["GET", "POST", "PUT", "PATCH", "DELETE"] {
        assert!(
            methods.contains(method),
            "access-control-allow-methods {methods:?} misses {method}"
        );
    }

    // 请求头按浏览器实际索要的回显，客户端可以自带 `If-None-Match`（资产 304）。
    let allowed = text_header(&response, "access-control-allow-headers").to_ascii_lowercase();
    assert!(allowed.contains("content-type"), "{allowed:?}");
    assert!(allowed.contains("if-none-match"), "{allowed:?}");

    // 预检结果可以缓存，避免每个 JSON 请求都多一次往返。
    let max_age = text_header(&response, "access-control-max-age");
    assert!(
        max_age.parse::<u64>().unwrap_or(0) > 0,
        "access-control-max-age {max_age:?}"
    );
}

/// 预检由 CORS 中间件短路，不进入路由匹配：未注册的路径也不该 404/405。
#[tokio::test]
async fn options_preflight_is_answered_before_routing() {
    let router = app(common::state());
    for uri in ["/definitely/not/a/route", "/api/v1/health"] {
        let response = common::call_raw(
            &router,
            Method::OPTIONS,
            uri,
            &[
                ("origin", BROWSER_ORIGIN),
                ("access-control-request-method", "PUT"),
            ],
            None,
        )
        .await;
        assert!(
            response.status.is_success(),
            "preflight {uri} -> {}",
            response.status
        );
        assert_eq!(allow_origin(&response), "*", "preflight {uri}");
    }
}

/// 普通 GET 带 `Access-Control-Allow-Origin`，并暴露下载相关的响应头。
#[tokio::test]
async fn get_carries_allow_origin_and_exposes_download_headers() {
    let router = app(common::state());
    let response = common::call_raw(
        &router,
        Method::GET,
        "/api/v1/health",
        &[("origin", BROWSER_ORIGIN)],
        None,
    )
    .await;

    assert_eq!(response.status, StatusCode::OK);
    assert_eq!(allow_origin(&response), "*");

    let exposed = text_header(&response, "access-control-expose-headers").to_ascii_lowercase();
    assert!(exposed.contains("etag"), "expose-headers {exposed:?}");
    assert!(
        exposed.contains("content-disposition"),
        "expose-headers {exposed:?}"
    );
}

/// 所有出错路径也必须带 `Access-Control-Allow-Origin`，浏览器才读得到错误体。
#[tokio::test]
async fn error_responses_keep_cors_headers() {
    let router = app(common::state());
    let origin = [("origin", BROWSER_ORIGIN)];

    // 1) 业务错误：ApiError → 统一 JSON 404
    let not_found = common::call_raw(
        &router,
        Method::GET,
        "/api/v1/plugins/missing/config",
        &origin,
        None,
    )
    .await;
    assert_eq!(not_found.status, StatusCode::NOT_FOUND);
    assert_eq!(not_found.json()["error"]["code"], json!(404));
    assert_eq!(allow_origin(&not_found), "*");

    // 2) 参数错误：handler 自己返回 400
    let bad_request = common::call_raw(
        &router,
        Method::POST,
        "/api/v1/plugins/install",
        &origin,
        Some(r#"{"uuid":"  ","script":"x"}"#),
    )
    .await;
    assert_eq!(bad_request.status, StatusCode::BAD_REQUEST);
    assert_eq!(allow_origin(&bad_request), "*");

    // 3) 提取器拒绝：body 不是合法 JSON（在进入 handler 之前就失败了）
    let rejected = common::call_raw(
        &router,
        Method::POST,
        "/api/v1/plugins/install",
        &origin,
        Some("{not-json"),
    )
    .await;
    assert_eq!(rejected.status, StatusCode::BAD_REQUEST);
    assert_eq!(allow_origin(&rejected), "*");

    // 4) 方法不允许
    let not_allowed =
        common::call_raw(&router, Method::DELETE, "/api/v1/health", &origin, None).await;
    assert_eq!(not_allowed.status, StatusCode::METHOD_NOT_ALLOWED);
    assert_eq!(allow_origin(&not_allowed), "*");

    // 5) 未注册路径（axum 默认 fallback）
    let fallback = common::call_raw(
        &router,
        Method::GET,
        "/definitely/not/a/route",
        &origin,
        None,
    )
    .await;
    assert_eq!(fallback.status, StatusCode::NOT_FOUND);
    assert_eq!(allow_origin(&fallback), "*");
}

/// 浏览器在 WebSocket 握手里发 `Origin`，但**不做** CORS 校验；
/// 服务端也不能因为来源不同就拒绝升级（单用户、无鉴权、无 Origin 白名单）。
#[tokio::test]
async fn websocket_handshake_accepts_browser_origin() {
    let router = app(common::state());
    let listener = TcpListener::bind("127.0.0.1:0").await.unwrap();
    let addr = listener.local_addr().unwrap();
    let server = tokio::spawn(async move {
        let _ = axum::serve(listener, router).await;
    });

    let mut request = format!("ws://{addr}/api/v1/ws")
        .into_client_request()
        .expect("build ws request");
    request
        .headers_mut()
        .insert("origin", BROWSER_ORIGIN.parse().expect("origin header"));
    request
        .headers_mut()
        .insert("user-agent", "breeze-web-test".parse().unwrap());

    let (mut ws, response) = tokio_tungstenite::connect_async(request)
        .await
        .expect("cross-origin ws handshake is accepted");
    assert_eq!(response.status().as_u16(), 101);

    // 首帧 hello 说明升级真的完成、订阅通道可用。
    let frame = tokio::time::timeout(Duration::from_secs(5), ws.next())
        .await
        .expect("hello frame timeout")
        .expect("ws stream open")
        .expect("ws frame ok");
    let Message::Text(text) = frame else {
        panic!("expected a text frame, got {frame:?}");
    };
    let hello: serde_json::Value = serde_json::from_str(&text).expect("valid json event");
    assert_eq!(hello["kind"], json!("hello"));

    let _ = ws.close(None).await;
    server.abort();
}
