//! 插件远端抓取代理与服务端存储统计 / 缓存清理。
//!
//! 全部用例都用本地 mock HTTP 端点，不依赖任何公网资源。

mod common;

use std::collections::HashMap;
use std::sync::{Arc, Mutex, MutexGuard};

use axum::Router;
use axum::http::{StatusCode, header};
use axum::response::IntoResponse;
use breeze_server::app;
use breeze_server::state::AppState;
use serde_json::{Value, json};

/// 进程级互斥锁：`allow_private_network` 是全局配置，读写它的用例必须串行。
static GLOBAL_HTTP_LOCK: Mutex<()> = Mutex::new(());

fn global_lock() -> MutexGuard<'static, ()> {
    GLOBAL_HTTP_LOCK
        .lock()
        .unwrap_or_else(|error| error.into_inner())
}

/// 一个 mock 端点的响应。
#[derive(Clone)]
struct MockReply {
    status: u16,
    content_type: &'static str,
    body: Vec<u8>,
}

impl MockReply {
    fn text(body: &str) -> Self {
        Self {
            status: 200,
            content_type: "text/plain; charset=utf-8",
            body: body.as_bytes().to_vec(),
        }
    }

    fn json(body: Value) -> Self {
        Self {
            status: 200,
            content_type: "application/json",
            body: body.to_string().into_bytes(),
        }
    }

    fn bytes(body: Vec<u8>, content_type: &'static str) -> Self {
        Self {
            status: 200,
            content_type,
            body,
        }
    }

    fn not_found() -> Self {
        Self {
            status: 404,
            content_type: "text/html",
            body: b"<html><body>404 Not Found</body></html>".to_vec(),
        }
    }
}

/// 起一个本地 mock HTTP 服务：按路径返回预设响应，未命中返回 404 网页。
async fn spawn_mock(replies: HashMap<String, MockReply>) -> (String, tokio::task::JoinHandle<()>) {
    let shared = Arc::new(replies);
    let router = Router::new().fallback(move |request: axum::extract::Request| {
        let shared = Arc::clone(&shared);
        async move {
            let path = request.uri().path().to_string();
            let reply = shared
                .get(&path)
                .cloned()
                .unwrap_or_else(MockReply::not_found);
            (
                StatusCode::from_u16(reply.status).unwrap(),
                [(header::CONTENT_TYPE, reply.content_type)],
                reply.body,
            )
                .into_response()
        }
    });
    let listener = tokio::net::TcpListener::bind("127.0.0.1:0").await.unwrap();
    let addr = listener.local_addr().unwrap();
    let handle = tokio::spawn(async move {
        let _ = axum::serve(listener, router).await;
    });
    (format!("http://{addr}"), handle)
}

fn state_with_router() -> (AppState, Router) {
    let state = common::state();
    let router = app(state.clone());
    (state, router)
}

// ---------------------------------------------------------------- 插件抓取代理

#[tokio::test]
async fn fetch_url_proxies_text_from_remote() {
    let _guard = global_lock();
    let (base, _handle) = spawn_mock(HashMap::from([(
        "/plugin.cjs".to_string(),
        MockReply::text("module.exports = { getInfo: () => ({uuid: 'a'}) };"),
    )]))
    .await;
    let (_state, router) = state_with_router();

    let response = common::post(
        &router,
        "/api/v1/plugins/fetch-url",
        json!({ "url": format!("{base}/plugin.cjs") }),
    )
    .await;

    assert_eq!(response.status, StatusCode::OK, "{}", response.text());
    let body = response.json();
    assert_eq!(body["status"], json!(200));
    assert_eq!(body["ok"], json!(true));
    assert!(body["text"].as_str().unwrap().contains("getInfo"));
    assert_eq!(body["brotliDecoded"], json!(false));
    assert!(body["url"].as_str().unwrap().ends_with("/plugin.cjs"));
}

#[tokio::test]
async fn fetch_url_falls_back_through_candidates() {
    let _guard = global_lock();
    let (base, _handle) = spawn_mock(HashMap::from([(
        "/second.cjs".to_string(),
        MockReply::text("module.exports = {};"),
    )]))
    .await;
    let (_state, router) = state_with_router();

    let response = common::post(
        &router,
        "/api/v1/plugins/fetch-url",
        json!({
            "url": format!("{base}/missing.cjs"),
            "urls": [format!("{base}/second.cjs")],
        }),
    )
    .await;

    assert_eq!(response.status, StatusCode::OK, "{}", response.text());
    let body = response.json();
    assert!(body["url"].as_str().unwrap().ends_with("/second.cjs"));
    assert_eq!(body["text"], json!("module.exports = {};"));
}

#[tokio::test]
async fn fetch_url_accepts_error_status_when_asked() {
    let _guard = global_lock();
    let (base, _handle) = spawn_mock(HashMap::from([(
        "/release".to_string(),
        MockReply {
            status: 404,
            content_type: "application/json",
            body: br#"{"message":"Not Found"}"#.to_vec(),
        },
    )]))
    .await;
    let (_state, router) = state_with_router();

    // 默认行为：非 2xx 直接失败。
    let failed = common::post(
        &router,
        "/api/v1/plugins/fetch-url",
        json!({ "url": format!("{base}/release") }),
    )
    .await;
    assert_eq!(failed.status, StatusCode::INTERNAL_SERVER_ERROR);

    // `acceptErrorStatus`：把状态码与正文交给调用方降级。
    let response = common::post(
        &router,
        "/api/v1/plugins/fetch-url",
        json!({ "url": format!("{base}/release"), "acceptErrorStatus": true }),
    )
    .await;
    assert_eq!(response.status, StatusCode::OK, "{}", response.text());
    let body = response.json();
    assert_eq!(body["status"], json!(404));
    assert_eq!(body["ok"], json!(false));
    assert!(body["text"].as_str().unwrap().contains("Not Found"));
}

#[tokio::test]
async fn fetch_url_decodes_brotli_bundles_server_side() {
    let _guard = global_lock();
    let source = "module.exports = { getInfo: () => ({ uuid: 'br-plugin' }) };";
    let (base, _handle) = spawn_mock(HashMap::from([(
        "/plugin.cjs.br".to_string(),
        MockReply::bytes(brotli_compress(source), "application/octet-stream"),
    )]))
    .await;
    let (_state, router) = state_with_router();

    let response = common::post(
        &router,
        "/api/v1/plugins/fetch-url",
        json!({ "url": format!("{base}/plugin.cjs.br") }),
    )
    .await;

    assert_eq!(response.status, StatusCode::OK, "{}", response.text());
    let body = response.json();
    assert_eq!(body["brotliDecoded"], json!(true));
    assert_eq!(body["text"], json!(source));
}

#[tokio::test]
async fn fetch_url_rejects_non_http_schemes() {
    let _guard = global_lock();
    let (_state, router) = state_with_router();

    let response = common::post(
        &router,
        "/api/v1/plugins/fetch-url",
        json!({ "url": "file:///etc/passwd" }),
    )
    .await;

    assert_eq!(response.status, StatusCode::BAD_REQUEST);
    assert!(
        response.json()["error"]["message"]
            .as_str()
            .unwrap()
            .contains("协议")
    );

    let empty = common::post(&router, "/api/v1/plugins/fetch-url", json!({})).await;
    assert_eq!(empty.status, StatusCode::BAD_REQUEST);
}

#[tokio::test]
async fn fetch_url_enforces_private_network_policy() {
    let _guard = global_lock();
    let (base, _handle) = spawn_mock(HashMap::from([(
        "/plugin.cjs".to_string(),
        MockReply::text("module.exports = {};"),
    )]))
    .await;
    let (_state, router) = state_with_router();

    let previous = rquickjs_playground::current_http_client_config();
    let mut blocked = previous.clone();
    blocked.allow_private_network = false;
    rquickjs_playground::configure_http_client(blocked).expect("disable private network");

    let response = common::post(
        &router,
        "/api/v1/plugins/fetch-url",
        json!({ "url": format!("{base}/plugin.cjs") }),
    )
    .await;

    rquickjs_playground::configure_http_client(previous).expect("restore private network");

    assert_eq!(response.status, StatusCode::INTERNAL_SERVER_ERROR);
    assert!(
        response.json()["error"]["message"]
            .as_str()
            .unwrap()
            .contains("拦截"),
        "{}",
        response.text()
    );
}

#[tokio::test]
async fn cloud_list_uses_server_side_fallback_chain() {
    let _guard = global_lock();
    // 自建接口不可达（mock 里没有该路径），直链候选命中的是 `/plugins_data.json`。
    let payload = json!([{ "repo": "breeze-plugin-org/test", "manifest": { "uuid": "u1" } }]);
    let (base, _handle) = spawn_mock(HashMap::from([(
        "/plugins_data.json".to_string(),
        MockReply::json(payload.clone()),
    )]))
    .await;
    let (_state, router) = state_with_router();

    let uri = format!(
        "/api/v1/plugins/cloud-list?sourceUrl={}",
        url_encode(&format!("{base}/plugins_data.json"))
    );
    let response = common::get(&router, &uri).await;

    assert_eq!(response.status, StatusCode::OK, "{}", response.text());
    let body = response.json();
    assert!(
        body["url"]
            .as_str()
            .unwrap()
            .ends_with("/plugins_data.json")
    );
    let parsed: Value = serde_json::from_str(body["payload"].as_str().unwrap()).unwrap();
    assert_eq!(parsed, payload);
}

#[tokio::test]
async fn check_update_resolves_version_from_update_url() {
    let _guard = global_lock();
    let (base, _handle) = spawn_mock(HashMap::from([(
        "/releases/latest".to_string(),
        MockReply::json(json!({ "tag_name": "v1.4.0", "name": "v1.4.0" })),
    )]))
    .await;
    let (_state, router) = state_with_router();

    let response = common::post(
        &router,
        "/api/v1/plugins/check-update",
        json!({ "updateUrl": format!("{base}/releases/latest") }),
    )
    .await;

    assert_eq!(response.status, StatusCode::OK, "{}", response.text());
    let body = response.json();
    assert_eq!(body["version"], json!("v1.4.0"));
    assert_eq!(body["channel"], json!("updateUrl"));

    let empty = common::post(&router, "/api/v1/plugins/check-update", json!({})).await;
    assert_eq!(empty.status, StatusCode::BAD_REQUEST);
}

#[tokio::test]
async fn inspect_runs_get_info_for_arbitrary_script() {
    let _guard = global_lock();
    let (_state, router) = state_with_router();

    let response = common::post(
        &router,
        "/api/v1/plugins/inspect",
        json!({
            "script": "async function getInfo() { return { name: 'Inspect', uuid: 'inspect-uuid', version: '2.0.0' }; } \
                       module.exports = { getInfo };",
        }),
    )
    .await;

    assert_eq!(response.status, StatusCode::OK, "{}", response.text());
    let info = &response.json()["info"];
    assert_eq!(info["uuid"], json!("inspect-uuid"));
    assert_eq!(info["version"], json!("2.0.0"));

    let empty = common::post(&router, "/api/v1/plugins/inspect", json!({ "script": "" })).await;
    assert_eq!(empty.status, StatusCode::BAD_REQUEST);
}

#[tokio::test]
async fn debug_url_bundle_overrides_database_script() {
    let _guard = global_lock();
    let uuid = "debug-plugin-uuid";
    let (base, _handle) = spawn_mock(HashMap::from([(
        "/debug.plugin.cjs".to_string(),
        MockReply::text(
            "async function init() { return { ok: true }; } \
             async function getInfo() { return { name: 'Debug Plugin', uuid: 'debug-plugin-uuid', version: '9.9.9' }; } \
             module.exports = { init, getInfo };",
        ),
    )]))
    .await;
    let (_state, router) = state_with_router();

    // 数据库里的脚本版本是 1.0.0，调试地址上的版本是 9.9.9。
    let installed = common::post(
        &router,
        "/api/v1/plugins/install",
        json!({
            "uuid": uuid,
            "name": "Debug Plugin",
            "version": "1.0.0",
            "debug": true,
            "debugUrl": format!("{base}/debug.plugin.cjs"),
            "script": "async function init() { return { ok: true }; } \
                       async function getInfo() { return { name: 'Debug Plugin', uuid: 'debug-plugin-uuid', version: '1.0.0' }; } \
                       module.exports = { init, getInfo };",
        }),
    )
    .await;
    assert_eq!(installed.status, StatusCode::OK, "{}", installed.text());

    let called = common::post(
        &router,
        &format!("/api/v1/plugins/{uuid}/call"),
        json!({ "fnPath": "getInfo" }),
    )
    .await;
    assert_eq!(called.status, StatusCode::OK, "{}", called.text());
    assert_eq!(called.json()["data"]["version"], json!("9.9.9"));
}

#[tokio::test]
async fn plugin_proxy_routes_are_behind_the_cors_layer() {
    let _guard = global_lock();
    let (_state, router) = state_with_router();

    let preflight = common::call_raw(
        &router,
        axum::http::Method::OPTIONS,
        "/api/v1/plugins/fetch-url",
        &[
            ("Origin", "https://web.example.com"),
            ("Access-Control-Request-Method", "POST"),
        ],
        None,
    )
    .await;
    assert!(preflight.status.is_success());
    assert_eq!(
        preflight
            .headers
            .get("access-control-allow-origin")
            .unwrap(),
        "*"
    );

    let storage = common::get(&router, "/api/v1/storage/stats").await;
    assert_eq!(
        storage.headers.get("access-control-allow-origin").unwrap(),
        "*"
    );
}

// ---------------------------------------------------------------- 存储与缓存

#[tokio::test]
async fn storage_stats_report_server_directories() {
    let _guard = global_lock();
    let (state, router) = state_with_router();
    let config = (*state.config).clone();
    std::fs::write(config.cache_root().join("image.bin"), vec![0u8; 120]).unwrap();
    std::fs::write(config.downloads_root().join("asset.bin"), vec![0u8; 30]).unwrap();
    let database_size = std::fs::metadata(config.database_path()).unwrap().len();

    let response = common::get(&router, "/api/v1/storage/stats").await;
    assert_eq!(response.status, StatusCode::OK, "{}", response.text());
    let body = response.json();
    assert_eq!(body["cacheBytes"], json!(120));
    assert_eq!(body["downloadsBytes"], json!(30));
    // 数据库开启了 WAL：文件大小在写入 / checkpoint 之间会变，只断言「至少包含主文件」。
    let database_bytes = body["databaseBytes"].as_u64().unwrap();
    assert!(
        database_bytes >= database_size,
        "{database_bytes} < {database_size}"
    );
    assert_eq!(
        body["totalBytes"].as_u64().unwrap(),
        120 + 30 + database_bytes
    );
}

#[tokio::test]
async fn clear_cache_keeps_downloads_and_database() {
    let _guard = global_lock();
    let (state, router) = state_with_router();
    let config = (*state.config).clone();
    std::fs::write(config.cache_root().join("image.bin"), vec![0u8; 200]).unwrap();
    std::fs::write(config.temp_root().join("export.zip.part"), vec![0u8; 100]).unwrap();
    std::fs::write(config.downloads_root().join("asset.bin"), vec![0u8; 40]).unwrap();

    let response = common::post(&router, "/api/v1/storage/clear-cache", json!({})).await;
    assert_eq!(response.status, StatusCode::OK, "{}", response.text());
    let body = response.json();
    assert_eq!(body["clearedBytes"], json!(300));
    assert_eq!(body["remainingCacheBytes"], json!(0));

    assert!(config.downloads_root().join("asset.bin").exists());
    assert!(config.database_path().exists());
    assert!(config.cache_root().is_dir());
    assert!(config.temp_root().is_dir());
}

#[tokio::test]
async fn storage_routes_survive_empty_directories() {
    let _guard = global_lock();
    let (_state, router) = state_with_router();

    let stats = common::get(&router, "/api/v1/storage/stats").await;
    assert_eq!(stats.status, StatusCode::OK);
    assert_eq!(stats.json()["cacheBytes"], json!(0));

    let cleared = common::post(&router, "/api/v1/storage/clear-cache", json!({})).await;
    assert_eq!(cleared.status, StatusCode::OK);
    assert_eq!(cleared.json()["clearedBytes"], json!(0));
}

// ---------------------------------------------------------------- 工具

fn brotli_compress(source: &str) -> Vec<u8> {
    use std::io::Write;
    let mut out = Vec::new();
    {
        let mut writer = brotli::CompressorWriter::new(&mut out, 4096, 5, 22);
        writer.write_all(source.as_bytes()).unwrap();
        writer.flush().unwrap();
    }
    out
}

fn url_encode(raw: &str) -> String {
    let mut out = String::with_capacity(raw.len());
    for byte in raw.bytes() {
        match byte {
            b'A'..=b'Z' | b'a'..=b'z' | b'0'..=b'9' | b'-' | b'.' | b'_' | b'~' => {
                out.push(byte as char);
            }
            other => out.push_str(&format!("%{other:02X}")),
        }
    }
    out
}
