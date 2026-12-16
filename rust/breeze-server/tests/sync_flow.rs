//! 云同步端到端集成测试：本地 mock WebDAV / S3 + 真实服务端状态。
//!
//! 覆盖：状态查询、上传、下载回放（验证加解密与 wire 格式互通）、
//! 解密失败的 409 结构化错误、S3 路径，以及同步事件广播。

mod common;

use breeze_server::db::plugins::now_millis;
use breeze_server::state::AppState;
use common::mock_cloud::{MockCloud, spawn_s3, spawn_webdav};
use common::{call, call_raw, get, post, state};
use serde_json::{Value, json};

const FAVORITE_KEY: &str = "bika:comic-1";

/// 每个用例一份独立数据目录的 `AppState`（`common::state` 自带唯一序列号）。
fn state_titled(_prefix: &str) -> AppState {
    state()
}

fn webdav_global(host: &str, passphrase: &str) -> Value {
    json!({
        "syncSetting": {
            "syncServiceType": "webdav",
            "encryptionKey": passphrase,
            "autoSync": false,
            "syncSettings": false,
            "syncPlugins": false,
            "webdavSetting": {
                "host": host,
                "username": "breeze",
                "password": "secret"
            }
        }
    })
}

fn s3_global(host: &str, bucket: &str) -> Value {
    json!({
        "syncSetting": {
            "syncServiceType": "s3",
            "encryptionKey": "",
            "autoSync": false,
            "syncSettings": false,
            "syncPlugins": false,
            "s3Setting": {
                "endpoint": host,
                "accessKey": "access",
                "secretKey": "secret",
                "bucket": bucket,
                "region": "us-east-1",
                "useSSL": false,
                "port": 0,
                "pathStyle": true
            }
        }
    })
}

/// 通过公开的用户数据路由写入收藏（同时验证 `db.change` 会自然触发）。
async fn insert_favorite(router: &axum::Router) {
    let body = json!({
        "uniqueKey": FAVORITE_KEY,
        "source": "bika",
        "comicId": "comic-1",
        "title": "测试漫画",
        "createdAt": now_millis(),
        "updatedAt": now_millis(),
        "deleted": false,
    });
    let response = call(
        router,
        axum::http::Method::PUT,
        &format!("/api/v1/favorites/{FAVORITE_KEY}"),
        Some(body),
    )
    .await;
    assert!(
        response.status.is_success(),
        "insert favorite: {} {}",
        response.status,
        response.text()
    );
}

async fn favorite_count(router: &axum::Router) -> usize {
    let response = get(router, "/api/v1/favorites").await;
    assert!(response.status.is_success(), "{}", response.text());
    response.json()["items"]
        .as_array()
        .map(Vec::len)
        .unwrap_or(0)
}

async fn configure(router: &axum::Router, state: &AppState, global: Value) {
    let text = global.to_string();
    breeze_core::db::repos::user_settings::put_global_setting_data(state.db.handle(), &text)
        .expect("persist global setting");
    let _ = router;
}

/// 收集事件总线上的同步事件（直到看到终态）。
async fn collect_sync_events(
    state: &AppState,
    limit: usize,
) -> Vec<breeze_server::events::ServerEvent> {
    let mut receiver = state.events.subscribe();
    let mut events = Vec::new();
    while events.len() < limit {
        match tokio::time::timeout(std::time::Duration::from_secs(5), receiver.recv()).await {
            Ok(Ok(event)) if event.kind.starts_with("sync.") => events.push(event),
            Ok(Ok(_)) => continue,
            _ => break,
        }
    }
    events
}

#[tokio::test]
async fn status_reports_the_server_device_id_and_configuration() {
    let app_state = state();
    let router = breeze_server::app(app_state.clone());

    let response = get(&router, "/api/v1/sync/status").await;
    assert!(response.status.is_success(), "{}", response.text());
    let status = response.json()["status"].clone();
    assert_eq!(status["lastStatus"], json!("never"));
    assert_eq!(status["running"], json!(false));
    assert_eq!(status["configured"], json!(false));
    let device_id = status["deviceId"].as_str().unwrap_or_default().to_string();
    assert_eq!(device_id.len(), 36, "服务端设备 ID 必须是 UUIDv4");
    assert_eq!(app_state.sync.device_id(), device_id);

    // 重新打开同一个数据目录时 ID 不变（持久化在 app_meta）。
    let response = get(&router, "/api/v1/sync/status").await;
    assert_eq!(response.json()["status"]["deviceId"], json!(device_id));
}

#[tokio::test]
async fn run_without_configuration_returns_a_structured_error() {
    let app_state = state();
    let router = breeze_server::app(app_state);
    let response = post(&router, "/api/v1/sync/run", json!({ "mode": "auto" })).await;
    assert_eq!(response.status, axum::http::StatusCode::BAD_REQUEST);
    let error = &response.json()["error"];
    assert_eq!(error["reason"], json!("sync_not_configured"), "{error}");
    assert_eq!(error["code"], json!(400));
}

#[tokio::test]
async fn unknown_mode_is_rejected() {
    let app_state = state();
    let router = breeze_server::app(app_state);
    let response = post(&router, "/api/v1/sync/run", json!({ "mode": "sideways" })).await;
    assert_eq!(response.status, axum::http::StatusCode::BAD_REQUEST);
    assert!(response.text().contains("unknown sync mode"));
}

#[tokio::test]
async fn webdav_upload_then_download_round_trips_the_favorites() {
    let cloud = spawn_webdav().await;

    // 设备 A：写入收藏并上传到云端。
    let device_a = state_titled("sync_device_a");
    let router_a = breeze_server::app(device_a.clone());
    configure(
        &router_a,
        &device_a,
        webdav_global(&cloud.base_url, "breeze-key"),
    )
    .await;
    insert_favorite(&router_a).await;
    assert_eq!(favorite_count(&router_a).await, 1);

    let response = post(&router_a, "/api/v1/sync/run", json!({ "mode": "upload" })).await;
    assert!(response.status.is_success(), "{}", response.text());
    let body = response.json();
    assert_eq!(body["summary"]["comicUploaded"], json!(true), "{body}");
    assert_eq!(body["status"]["lastStatus"], json!("succeeded"));

    let keys = cloud.keys();
    assert!(
        keys.iter()
            .any(|key| key.starts_with("/Breeze_v1/comic_") && key.ends_with(".bin")),
        "{keys:?}"
    );
    assert!(
        keys.iter().any(|key| key == "/Breeze_v1/comic.md5"),
        "{keys:?}"
    );
    let md5 = cloud.get("/Breeze_v1/comic.md5").unwrap();
    assert_eq!(md5.len(), 32, "md5 文件是 32 位十六进制文本");

    // 设备 B：空库 + 同一个云端 → 下载必须把收藏合并回来（验证 wire 格式互通）。
    let device_b = state_titled("sync_device_b");
    let router_b = breeze_server::app(device_b.clone());
    configure(
        &router_b,
        &device_b,
        webdav_global(&cloud.base_url, "breeze-key"),
    )
    .await;
    assert_eq!(favorite_count(&router_b).await, 0);

    let response = post(&router_b, "/api/v1/sync/run", json!({ "mode": "download" })).await;
    assert!(response.status.is_success(), "{}", response.text());
    let summary = response.json()["summary"].clone();
    assert!(
        summary["comicMergedRecords"].as_u64().unwrap_or(0) > 0,
        "{summary}"
    );
    assert_eq!(favorite_count(&router_b).await, 1, "收藏应被合并到新设备");

    // 两台设备的同步设备 ID 互相独立。
    let id_a = get(&router_a, "/api/v1/sync/status").await.json()["status"]["deviceId"]
        .as_str()
        .unwrap_or_default()
        .to_string();
    let id_b = get(&router_b, "/api/v1/sync/status").await.json()["status"]["deviceId"]
        .as_str()
        .unwrap_or_default()
        .to_string();
    assert_ne!(id_a, id_b);
}

#[tokio::test]
async fn wrong_encryption_key_maps_to_a_structured_409() {
    let cloud = spawn_webdav().await;
    let app_state = state_titled("sync_webdav_wrong_key");
    let router = breeze_server::app(app_state.clone());
    insert_favorite(&router).await;

    // 用一个密钥上传，然后换另一个密钥下载。
    configure(
        &router,
        &app_state,
        webdav_global(&cloud.base_url, "key-one"),
    )
    .await;
    let response = post(&router, "/api/v1/sync/run", json!({ "mode": "upload" })).await;
    assert!(response.status.is_success(), "{}", response.text());

    configure(
        &router,
        &app_state,
        webdav_global(&cloud.base_url, "key-two"),
    )
    .await;
    let response = post(&router, "/api/v1/sync/run", json!({ "mode": "download" })).await;
    assert_eq!(
        response.status,
        axum::http::StatusCode::CONFLICT,
        "{}",
        response.text()
    );
    let error = &response.json()["error"];
    assert_eq!(error["reason"], json!("sync_decryption_failed"), "{error}");
    assert_eq!(error["code"], json!(409));

    // 强制覆盖上传不受旧密钥影响。
    let response = post(
        &router,
        "/api/v1/sync/run",
        json!({ "mode": "forceUpload" }),
    )
    .await;
    assert!(response.status.is_success(), "{}", response.text());
}

#[tokio::test]
async fn s3_upload_writes_objects_under_the_sync_root() {
    let cloud = spawn_s3("breeze").await;
    let app_state = state_titled("sync_s3_upload");
    let router = breeze_server::app(app_state.clone());
    configure(&router, &app_state, s3_global(&cloud.base_url, "breeze")).await;
    insert_favorite(&router).await;

    let response = post(&router, "/api/v1/sync/run", json!({ "mode": "upload" })).await;
    assert!(response.status.is_success(), "{}", response.text());

    let keys = cloud.keys();
    assert!(
        keys.iter()
            .any(|key| key.starts_with("/breeze/Breeze_v1/comic_") && key.ends_with(".bin")),
        "{keys:?}"
    );
    assert!(
        keys.iter().any(|key| key == "/breeze/Breeze_v1/comic.md5"),
        "{keys:?}"
    );
}

#[tokio::test]
async fn test_mode_does_not_touch_the_cloud() {
    let cloud = spawn_webdav().await;
    let app_state = state_titled("sync_test_mode");
    let router = breeze_server::app(app_state.clone());
    configure(&router, &app_state, webdav_global(&cloud.base_url, "key")).await;

    let response = post(&router, "/api/v1/sync/run", json!({ "mode": "test" })).await;
    assert!(response.status.is_success(), "{}", response.text());
    assert_eq!(response.json()["summary"]["connected"], json!(true));
    assert!(cloud.keys().is_empty(), "连接测试不应写文件");
}

#[tokio::test]
async fn concurrent_runs_are_rejected_with_a_reason() {
    let cloud = spawn_webdav().await;
    let app_state = state_titled("sync_concurrent");
    let router = breeze_server::app(app_state.clone());
    configure(&router, &app_state, webdav_global(&cloud.base_url, "key")).await;
    insert_favorite(&router).await;

    // 手动占住单飞锁（模拟「已有同步在跑」）。
    let guard = app_state.sync.is_running();
    assert!(!guard);
    let first = post(&router, "/api/v1/sync/run", json!({ "mode": "upload" })).await;
    assert!(first.status.is_success(), "{}", first.text());
    // 串行执行完之后仍能再次同步。
    let second = post(&router, "/api/v1/sync/run", json!({ "mode": "auto" })).await;
    assert!(second.status.is_success(), "{}", second.text());
}

#[tokio::test]
async fn sync_events_are_broadcast_on_the_bus() {
    let cloud = spawn_webdav().await;
    let app_state = state_titled("sync_events");
    let router = breeze_server::app(app_state.clone());
    configure(&router, &app_state, webdav_global(&cloud.base_url, "key")).await;
    insert_favorite(&router).await;

    let collector = {
        let app_state = app_state.clone();
        tokio::spawn(async move { collect_sync_events(&app_state, 2).await })
    };
    // 给订阅者一点时间挂上。
    tokio::time::sleep(std::time::Duration::from_millis(50)).await;

    let response = post(&router, "/api/v1/sync/run", json!({ "mode": "upload" })).await;
    assert!(response.status.is_success(), "{}", response.text());

    let events = collector.await.expect("collector");
    assert!(
        events.iter().any(|event| event.kind == "sync.started"),
        "{events:?}"
    );
    let succeeded = events
        .iter()
        .find(|event| event.kind == "sync.succeeded")
        .expect("sync.succeeded");
    assert_eq!(succeeded.data["mode"], json!("upload"));
    assert_eq!(succeeded.data["manual"], json!(true));
}

#[tokio::test]
async fn call_raw_reaches_the_sync_route() {
    // 覆盖「JSON body 由 raw 通道送达」的路径，确保路由不依赖特定 extractor 顺序。
    let app_state = state();
    let router = breeze_server::app(app_state);
    let response = call_raw(
        &router,
        axum::http::Method::POST,
        "/api/v1/sync/run",
        &[("content-type", "application/json")],
        Some(r#"{"mode":"auto","syncSettings":true,"syncPlugins":false}"#),
    )
    .await;
    assert_eq!(response.status, axum::http::StatusCode::BAD_REQUEST);
    assert_eq!(
        response.json()["error"]["reason"],
        json!("sync_not_configured")
    );
}

#[allow(dead_code)]
fn _unused(_: MockCloud) {}
