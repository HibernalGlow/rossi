//! QJS 插件调用与图片代理（含本地 mock 图源）。

mod common;

use axum::http::StatusCode;
use breeze_server::app;
use serde_json::json;

#[tokio::test]
async fn plugin_call_get_info_returns_json() {
    let state = common::state();
    let router = app(state.clone());
    let uuid = "it-call-uuid";
    let (base, handle) = common::spawn_image_server().await;
    common::install_test_plugin(&state, uuid, &base).await;

    let response = common::post(
        &router,
        &format!("/api/v1/plugins/{uuid}/call"),
        json!({ "fnPath": "getInfo", "args": {} }),
    )
    .await;
    assert_eq!(response.status, StatusCode::OK, "{}", response.text());
    let body = response.json();
    assert_eq!(body["source"], json!(uuid));
    assert_eq!(body["fnPath"], json!("getInfo"));
    assert_eq!(body["data"]["name"], json!("Test Plugin"));
    assert_eq!(body["data"]["uuid"], json!(uuid));

    handle.abort();
}

#[tokio::test]
async fn plugin_call_get_comic_detail_passes_args() {
    let state = common::state();
    let router = app(state.clone());
    let uuid = "it-detail-uuid";
    let (base, handle) = common::spawn_image_server().await;
    common::install_test_plugin(&state, uuid, &base).await;

    let response = common::post(
        &router,
        &format!("/api/v1/plugins/{uuid}/call"),
        json!({ "fnPath": "getComicDetail", "args": { "comicId": "comic-42" } }),
    )
    .await;
    assert_eq!(response.status, StatusCode::OK, "{}", response.text());
    let body = response.json();
    assert_eq!(
        body["data"]["data"]["normal"]["comicInfo"]["id"],
        json!("comic-42")
    );
    assert_eq!(body["data"]["data"]["normal"]["eps"][0]["id"], json!("ch1"));

    handle.abort();
}

#[tokio::test]
async fn plugin_call_unknown_function_is_500_with_message() {
    let state = common::state();
    let router = app(state.clone());
    let uuid = "it-missing-fn-uuid";
    let (base, handle) = common::spawn_image_server().await;
    common::install_test_plugin(&state, uuid, &base).await;

    let response = common::post(
        &router,
        &format!("/api/v1/plugins/{uuid}/call"),
        json!({ "fnPath": "doesNotExist", "args": {} }),
    )
    .await;
    assert_eq!(response.status, StatusCode::INTERNAL_SERVER_ERROR);
    assert!(response.json()["error"]["message"].is_string());

    handle.abort();
}

#[tokio::test]
async fn image_proxy_returns_png_bytes() {
    let state = common::state();
    let router = app(state.clone());
    let uuid = "it-image-uuid";
    let (base, handle) = common::spawn_image_server().await;
    common::install_test_plugin(&state, uuid, &base).await;

    let url = format!("{base}/img/proxy.png");
    let encoded = url.replace(':', "%3A").replace('/', "%2F");
    let response = common::get(
        &router,
        &format!("/api/v1/plugins/{uuid}/image?url={encoded}"),
    )
    .await;
    assert_eq!(response.status, StatusCode::OK, "{}", response.text());
    assert_eq!(response.headers.get("content-type").unwrap(), "image/png");
    assert!(response.body.starts_with(&[0x89, 0x50, 0x4E, 0x47]));

    // POST 形式等价
    let posted = common::post(
        &router,
        &format!("/api/v1/plugins/{uuid}/image"),
        json!({ "url": url }),
    )
    .await;
    assert_eq!(posted.status, StatusCode::OK);
    assert_eq!(posted.body, response.body);

    handle.abort();
}

#[tokio::test]
async fn image_proxy_preserves_upstream_status_and_headers() {
    let state = common::state();
    let router = app(state.clone());
    let uuid = "it-image-status-uuid";
    let (base, handle) = common::spawn_image_server().await;
    common::install_test_plugin(&state, uuid, &base).await;

    let url = format!("{base}/img/partial.png");
    let encoded = url.replace(':', "%3A").replace('/', "%2F");
    let response = common::get(
        &router,
        &format!("/api/v1/plugins/{uuid}/image?url={encoded}"),
    )
    .await;
    assert_eq!(response.status, StatusCode::PARTIAL_CONTENT);
    assert_eq!(
        response.headers.get("x-image-origin").unwrap(),
        "mock-upstream"
    );
    assert_eq!(response.headers.get("content-type").unwrap(), "image/png");

    handle.abort();
}

#[tokio::test]
async fn image_proxy_preserves_upstream_error_status_headers_and_body() {
    let state = common::state();
    let router = app(state.clone());
    let uuid = "it-image-error-status-uuid";
    let (base, handle) = common::spawn_image_server().await;
    common::install_test_plugin(&state, uuid, &base).await;

    for (name, expected_status) in [
        ("not-found.png", StatusCode::NOT_FOUND),
        ("service-unavailable.png", StatusCode::SERVICE_UNAVAILABLE),
    ] {
        let url = format!("{base}/img/{name}");
        let encoded = url.replace(':', "%3A").replace('/', "%2F");
        let response = common::get(
            &router,
            &format!("/api/v1/plugins/{uuid}/image?url={encoded}"),
        )
        .await;
        assert_eq!(response.status, expected_status, "{name}");
        assert_eq!(
            response.headers.get("x-image-origin").unwrap(),
            "mock-error-upstream",
            "{name}"
        );
        assert_eq!(response.headers.get("content-type").unwrap(), "image/png");
        assert_eq!(response.body, common::TEST_PNG, "{name}");
    }

    handle.abort();
}
