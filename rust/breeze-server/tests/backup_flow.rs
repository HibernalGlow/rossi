//! 数据备份导出 / 导入的集成测试（C/S 模式下客户端的完整备份走服务端）。

mod common;

use common::{call_raw, get, state};
use serde_json::{Value, json};

const FAVORITE_KEY: &str = "bika:backup-comic";

async fn insert_favorite(router: &axum::Router) {
    let body = json!({
        "uniqueKey": FAVORITE_KEY,
        "source": "bika",
        "comicId": "backup-comic",
        "title": "备份测试漫画",
        "createdAt": 1_700_000_000_000i64,
        "updatedAt": 1_700_000_000_000i64,
        "deleted": false,
    });
    let response = call_raw(
        router,
        axum::http::Method::PUT,
        &format!("/api/v1/favorites/{FAVORITE_KEY}"),
        &[("content-type", "application/json")],
        Some(&body.to_string()),
    )
    .await;
    assert!(response.status.is_success(), "{}", response.text());
}

async fn favorite_count(router: &axum::Router) -> usize {
    let response = get(router, "/api/v1/favorites").await;
    assert!(response.status.is_success(), "{}", response.text());
    response.json()["items"]
        .as_array()
        .map(Vec::len)
        .unwrap_or(0)
}

#[tokio::test]
async fn export_returns_a_json_attachment() {
    let app_state = state();
    let router = breeze_server::app(app_state);
    insert_favorite(&router).await;

    let response = get(&router, "/api/v1/backup/export?includeDownloads=false").await;
    assert!(response.status.is_success(), "{}", response.text());
    let content_type = response
        .headers
        .get("content-type")
        .and_then(|value| value.to_str().ok())
        .unwrap_or_default();
    assert!(
        content_type.starts_with("application/json"),
        "{content_type}"
    );

    let disposition = response
        .headers
        .get("content-disposition")
        .and_then(|value| value.to_str().ok())
        .unwrap_or_default()
        .to_string();
    assert!(disposition.starts_with("attachment;"), "{disposition}");
    assert!(
        disposition.contains("filename=\"Breeze-backup-"),
        "{disposition}"
    );
    assert!(
        disposition.contains("filename*=UTF-8''Breeze-backup-"),
        "{disposition}"
    );

    let body = response.json();
    assert_eq!(body["includeDownloads"], json!(false));
    let favorites = body["objectbox"]["unifiedComicFavorite"]
        .as_array()
        .cloned()
        .unwrap_or_default();
    assert_eq!(favorites.len(), 1);
    assert_eq!(favorites[0]["uniqueKey"], json!(FAVORITE_KEY));
    // 备份不带本地主键。
    assert!(favorites[0].get("id").is_none(), "{:?}", favorites[0]);
    assert!(body["objectbox"]["userSetting"].is_array());
}

#[tokio::test]
async fn export_then_import_restores_the_data_on_another_server() {
    let source = state();
    let router_source = breeze_server::app(source);
    insert_favorite(&router_source).await;
    let exported = get(&router_source, "/api/v1/backup/export").await;
    assert!(exported.status.is_success(), "{}", exported.text());
    let backup: Value = exported.json();

    let target = state();
    let router_target = breeze_server::app(target);
    assert_eq!(favorite_count(&router_target).await, 0);

    let body = backup.to_string();
    let response = call_raw(
        &router_target,
        axum::http::Method::POST,
        "/api/v1/backup/import?restoreDownloads=true",
        &[("content-type", "application/json")],
        Some(&body),
    )
    .await;
    assert!(response.status.is_success(), "{}", response.text());
    let summary = response.json();
    assert_eq!(summary["restored"], json!(true));
    assert_eq!(summary["restoreDownloads"], json!(true));

    assert_eq!(favorite_count(&router_target).await, 1);
}

#[tokio::test]
async fn import_accepts_a_bare_objectbox_payload() {
    let app_state = state();
    let router = breeze_server::app(app_state);
    let payload = json!({
        "unifiedComicFavorite": [{
            "uniqueKey": FAVORITE_KEY,
            "source": "bika",
            "comicId": "backup-comic",
            "title": "裸对象备份",
            "description": "",
            "createdAt": 1_700_000_000_000i64,
            "updatedAt": 1_700_000_000_000i64,
            "deleted": false,
            "cover": "",
            "creator": "",
            "titleMeta": "",
            "metadata": "",
            "schemaVersion": 1,
        }],
        "userSetting": [],
    });
    let response = call_raw(
        &router,
        axum::http::Method::POST,
        "/api/v1/backup/import",
        &[("content-type", "application/json")],
        Some(&payload.to_string()),
    )
    .await;
    assert!(response.status.is_success(), "{}", response.text());
    assert_eq!(favorite_count(&router).await, 1);
}

#[tokio::test]
async fn import_rejects_garbage_bodies() {
    let app_state = state();
    let router = breeze_server::app(app_state);

    let response = call_raw(
        &router,
        axum::http::Method::POST,
        "/api/v1/backup/import",
        &[("content-type", "application/json")],
        Some("not json"),
    )
    .await;
    assert_eq!(response.status, axum::http::StatusCode::BAD_REQUEST);
    assert!(response.text().contains("invalid backup JSON"));

    let response = call_raw(
        &router,
        axum::http::Method::POST,
        "/api/v1/backup/import",
        &[("content-type", "application/json")],
        Some(r#"{"hello":1}"#),
    )
    .await;
    assert_eq!(response.status, axum::http::StatusCode::BAD_REQUEST);
    assert!(response.text().contains("objectbox"));

    let response = call_raw(
        &router,
        axum::http::Method::POST,
        "/api/v1/backup/import",
        &[("content-type", "application/json")],
        None,
    )
    .await;
    assert_eq!(response.status, axum::http::StatusCode::BAD_REQUEST);
    assert!(response.text().contains("empty"));
}

#[tokio::test]
async fn import_without_restore_downloads_keeps_local_downloads() {
    let app_state = state();
    let router = breeze_server::app(app_state);
    insert_favorite(&router).await;
    let exported = get(&router, "/api/v1/backup/export").await;
    let backup = exported.json();

    let response = call_raw(
        &router,
        axum::http::Method::POST,
        "/api/v1/backup/import?restoreDownloads=false",
        &[("content-type", "application/json")],
        Some(&backup.to_string()),
    )
    .await;
    assert!(response.status.is_success(), "{}", response.text());
    assert_eq!(response.json()["restoreDownloads"], json!(false));
    assert_eq!(favorite_count(&router).await, 1);
}
