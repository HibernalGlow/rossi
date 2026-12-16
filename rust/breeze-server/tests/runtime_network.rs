//! `GET|PUT /api/v1/runtime/network`：应用 + 持久化 + 重启保留。
//!
//! 这些开关改的是进程级全局 HTTP 配置，因此本文件内的用例串行执行，
//! 并在结束时恢复默认值（`allow_private_network` 必须回到 true，否则同进程内
//! 访问 127.0.0.1 mock 服务端的用例会被拦住）。

mod common;

use std::sync::Mutex;

use axum::http::Method;
use breeze_server::state::AppState;
use breeze_server::{Config, app};
use serde_json::json;

/// 本文件内串行执行：全局 HTTP 配置是进程共享的。
static ENV_LOCK: Mutex<()> = Mutex::new(());

fn temp_dir(tag: &str) -> std::path::PathBuf {
    let dir =
        std::env::temp_dir().join(format!("breeze_server_netcfg_{}_{tag}", std::process::id()));
    let _ = std::fs::remove_dir_all(&dir);
    std::fs::create_dir_all(&dir).unwrap();
    dir
}

/// 把全局 HTTP 配置恢复成默认值，避免影响同文件后续用例。
fn reset_network() {
    let mut config = rquickjs_playground::current_http_client_config();
    config.use_http_proxy = false;
    config.http_proxy = None;
    config.use_socks5_proxy = false;
    config.socks5_proxy = None;
    config.doh_enabled = false;
    config.doh_providers = Vec::new();
    config.disable_tls_verify = true;
    config.allow_private_network = true;
    let _ = rquickjs_playground::configure_http_client(config);
    rquickjs_playground::set_http_requests_blocked(false);
}

fn network_of(response: &common::ApiResponse) -> serde_json::Value {
    response.json()["network"].clone()
}

#[tokio::test]
async fn put_applies_and_get_reports_live_config() {
    let _guard = ENV_LOCK.lock().unwrap_or_else(|error| error.into_inner());
    reset_network();
    let dir = temp_dir("apply");
    let state = AppState::new(Config::new("127.0.0.1", 0, dir.clone())).expect("build state");
    let router = app(state);

    let response = common::call(
        &router,
        Method::PUT,
        "/api/v1/runtime/network",
        Some(json!({
            "proxy": "http://127.0.0.1:7890",
            "tlsVerify": false,
            "allowPrivateNetwork": true,
        })),
    )
    .await;
    assert!(
        response.status.is_success(),
        "put status {}",
        response.status
    );
    let applied = network_of(&response);
    assert_eq!(applied["proxy"], json!("http://127.0.0.1:7890"));
    assert_eq!(applied["tlsVerify"], json!(false));

    // 真正落到全局 HTTP 配置上。
    let live = rquickjs_playground::current_http_client_config();
    assert!(live.use_http_proxy);
    assert_eq!(live.http_proxy.as_deref(), Some("http://127.0.0.1:7890"));
    assert!(live.disable_tls_verify);

    let response = common::call(&router, Method::GET, "/api/v1/runtime/network", None).await;
    assert!(response.status.is_success());
    assert_eq!(
        network_of(&response)["proxy"],
        json!("http://127.0.0.1:7890")
    );

    reset_network();
    let _ = std::fs::remove_dir_all(&dir);
}

#[tokio::test]
async fn persisted_config_survives_state_reopen() {
    let _guard = ENV_LOCK.lock().unwrap_or_else(|error| error.into_inner());
    reset_network();
    let dir = temp_dir("persist");

    {
        let state = AppState::new(Config::new("127.0.0.1", 0, dir.clone())).expect("build state");
        let router = app(state);
        let response = common::call(
            &router,
            Method::PUT,
            "/api/v1/runtime/network",
            Some(json!({
                "socks5Proxy": "127.0.0.1:1080",
                "dohEnabled": true,
                "dohProviders": ["https://doh.pub/dns-query"],
                "tlsVerify": true,
                "allowPrivateNetwork": false,
            })),
        )
        .await;
        assert!(
            response.status.is_success(),
            "put status {}",
            response.status
        );
    }

    // 模拟进程重启：把全局配置清回默认值，再用同一个数据目录重建 AppState。
    reset_network();
    assert!(!rquickjs_playground::current_http_client_config().use_socks5_proxy);

    let state = AppState::new(Config::new("127.0.0.1", 0, dir.clone())).expect("reopen state");
    let live = rquickjs_playground::current_http_client_config();
    assert!(live.use_socks5_proxy, "socks5 proxy should be restored");
    assert_eq!(live.socks5_proxy.as_deref(), Some("127.0.0.1:1080"));
    assert!(live.doh_enabled);
    assert_eq!(live.doh_providers, vec!["https://doh.pub/dns-query"]);
    assert!(!live.disable_tls_verify, "tls verify should be restored");
    assert!(!live.allow_private_network);

    let router = app(state);
    let response = common::call(&router, Method::GET, "/api/v1/runtime/network", None).await;
    let network = network_of(&response);
    assert_eq!(network["socks5Proxy"], json!("127.0.0.1:1080"));
    assert_eq!(network["dohEnabled"], json!(true));
    assert_eq!(network["tlsVerify"], json!(true));
    assert_eq!(network["allowPrivateNetwork"], json!(false));

    reset_network();
    let _ = std::fs::remove_dir_all(&dir);
}
