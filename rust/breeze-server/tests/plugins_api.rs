//! 健康检查、插件安装 / 配置 / 开关 / 软删除。

mod common;

use axum::http::StatusCode;
use breeze_core::builtin_plugins;
use breeze_server::app;
use serde_json::json;

#[tokio::test]
async fn health_reports_schema_and_version() {
    let state = common::state();
    let router = app(state);

    let response = common::get(&router, "/api/v1/health").await;
    assert_eq!(response.status, StatusCode::OK);
    let body = response.json();
    assert_eq!(body["status"], json!("ok"));
    assert_eq!(
        body["schemaVersion"],
        json!(breeze_core::db::schema::CURRENT_SCHEMA_VERSION)
    );
    assert!(body["version"].as_str().is_some_and(|v| !v.is_empty()));
    assert!(
        body["downloadsRoot"]
            .as_str()
            .is_some_and(|v| !v.is_empty())
    );
}

#[tokio::test]
async fn builtin_plugins_are_seeded_without_scripts_in_list() {
    let state = common::state();
    let router = app(state);

    let response = common::get(&router, "/api/v1/plugins").await;
    assert_eq!(response.status, StatusCode::OK);
    let body = response.json();
    let items = body["items"].as_array().unwrap();
    assert_eq!(items.len(), 2);

    let bika = items
        .iter()
        .find(|item| item["uuid"] == json!(builtin_plugins::BIKA_PLUGIN_UUID))
        .expect("bika plugin seeded");
    assert_eq!(bika["name"], json!("Bika"));
    assert_eq!(bika["hasScript"], json!(true));
    assert!(bika.get("script").is_none(), "list must not ship scripts");

    let jm = items
        .iter()
        .find(|item| item["uuid"] == json!(builtin_plugins::JM_PLUGIN_UUID))
        .expect("jm plugin seeded");
    assert_eq!(jm["isEnabled"], json!(true));
}

#[tokio::test]
async fn plugin_install_config_patch_delete_roundtrip() {
    let state = common::state();
    let router = app(state);
    let uuid = "test-plugin-config-uuid";

    let installed = common::post(
        &router,
        "/api/v1/plugins/install",
        json!({
            "uuid": uuid,
            "name": "Config Test",
            "version": "0.0.1",
            "script": "module.exports = { getInfo: () => ({name: 'Config Test'}) };",
        }),
    )
    .await;
    assert_eq!(installed.status, StatusCode::OK);
    assert_eq!(installed.json()["plugin"]["uuid"], json!(uuid));

    // 配置：先空，再写，再读
    let config = common::get(&router, &format!("/api/v1/plugins/{uuid}/config")).await;
    assert_eq!(config.status, StatusCode::OK);
    assert_eq!(config.json()["config"], json!({}));

    let saved = common::put(
        &router,
        &format!("/api/v1/plugins/{uuid}/config"),
        json!({ "config": { "token": "abc", "pages": 2 } }),
    )
    .await;
    assert_eq!(saved.status, StatusCode::OK);
    assert_eq!(saved.json()["config"]["token"], json!("abc"));
    assert_eq!(saved.json()["config"]["pages"], json!(2));

    let reloaded = common::get(&router, &format!("/api/v1/plugins/{uuid}/config")).await;
    assert_eq!(reloaded.json()["config"]["token"], json!("abc"));

    // 局部更新
    let patched = common::patch(
        &router,
        &format!("/api/v1/plugins/{uuid}"),
        json!({ "isEnabled": false, "name": "Renamed" }),
    )
    .await;
    assert_eq!(patched.status, StatusCode::OK);
    assert_eq!(patched.json()["plugin"]["isEnabled"], json!(false));
    assert_eq!(patched.json()["plugin"]["name"], json!("Renamed"));

    // 软删除后：列表里消失，includeDeleted 里还在
    let deleted = common::delete(&router, &format!("/api/v1/plugins/{uuid}")).await;
    assert_eq!(deleted.status, StatusCode::OK);
    assert_eq!(deleted.json()["deleted"], json!(true));

    let list = common::get(&router, "/api/v1/plugins").await.json();
    assert!(
        list["items"]
            .as_array()
            .unwrap()
            .iter()
            .all(|item| item["uuid"] != json!(uuid))
    );
    let all = common::get(&router, "/api/v1/plugins?includeDeleted=true")
        .await
        .json();
    let tombstone = all["items"]
        .as_array()
        .unwrap()
        .iter()
        .find(|item| item["uuid"] == json!(uuid))
        .expect("tombstone kept");
    assert_eq!(tombstone["isDeleted"], json!(true));
    assert_eq!(tombstone["hasScript"], json!(false));
}

#[tokio::test]
async fn unknown_plugin_is_404() {
    let state = common::state();
    let router = app(state);
    let response = common::get(&router, "/api/v1/plugins/nope/config").await;
    assert_eq!(response.status, StatusCode::NOT_FOUND);
    assert!(response.json()["error"]["message"].is_string());
}

#[tokio::test]
async fn network_config_roundtrip() {
    let state = common::state();
    let router = app(state);

    let updated = common::put(
        &router,
        "/api/v1/runtime/network",
        json!({
            "proxy": "http://127.0.0.1:7890",
            "tlsVerify": false,
            "allowPrivateNetwork": true,
            "dohEnabled": false,
            "dohProviders": []
        }),
    )
    .await;
    assert_eq!(updated.status, StatusCode::OK);
    assert_eq!(
        updated.json()["network"]["proxy"],
        json!("http://127.0.0.1:7890")
    );
    assert_eq!(updated.json()["network"]["tlsVerify"], json!(false));

    // 只覆盖一个字段，其它保持
    let partial = common::put(
        &router,
        "/api/v1/runtime/network",
        json!({ "dohEnabled": true }),
    )
    .await;
    assert_eq!(partial.status, StatusCode::OK);
    assert_eq!(partial.json()["network"]["dohEnabled"], json!(true));
    assert_eq!(
        partial.json()["network"]["proxy"],
        json!("http://127.0.0.1:7890")
    );

    // 复位，避免影响同进程内的其它测试
    common::put(
        &router,
        "/api/v1/runtime/network",
        json!({ "proxy": "", "socks5Proxy": "", "dohEnabled": false }),
    )
    .await;
}
