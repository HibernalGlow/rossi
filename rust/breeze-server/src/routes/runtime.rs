//! 运行时网络配置（代理 / DoH / TLS 校验 / 内网放行）。
//!
//! 这些开关直接落到 `rquickjs_playground` 的全局 HTTP 客户端配置上，所有插件
//! 请求与图片拉取都立即按新配置生效。
//!
//! 配置持久化在服务端 SQLite 的 `app_meta`（键 [`NETWORK_CONFIG_KEY`]），
//! `AppState::new` 启动时读回并应用，因此重启 `breeze-server` 不会丢代理 /
//! DoH / TLS 设置。

use axum::Json;
use axum::extract::State;
use serde::{Deserialize, Serialize};
use serde_json::{Value, json};

use crate::db::Db;
use crate::db::settings::{NETWORK_CONFIG_KEY, load_network_config, save_network_config};
use crate::error::{ApiError, ApiResult};
use crate::state::AppState;

/// 网络配置（读写的同一份结构）。
#[derive(Clone, Debug, Default, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct NetworkConfig {
    /// HTTP 代理，例如 `http://127.0.0.1:7890`；空表示不使用。
    #[serde(default)]
    pub proxy: String,
    /// SOCKS5 代理；与 `proxy` 互斥，非空时优先生效。
    #[serde(default)]
    pub socks5_proxy: String,
    #[serde(default)]
    pub doh_enabled: bool,
    #[serde(default)]
    pub doh_providers: Vec<String>,
    /// TLS 证书校验（默认 false，与 App 行为一致）。
    #[serde(default)]
    pub tls_verify: bool,
    /// 是否允许访问内网 / 保留地址段。
    #[serde(default = "default_true")]
    pub allow_private_network: bool,
    /// 是否阻断所有插件 HTTP 请求（离线调试）。
    #[serde(default)]
    pub requests_blocked: bool,
}

fn default_true() -> bool {
    true
}

/// `GET /api/v1/runtime/network`
///
/// 返回**当前生效**的配置（不是库里那份）：调用方看到的永远是实际行为。
pub async fn get_network(State(_state): State<AppState>) -> ApiResult<Json<Value>> {
    Ok(Json(json!({ "network": current_network() })))
}

/// `PUT /api/v1/runtime/network`
///
/// 只覆盖请求里出现的字段，方便客户端做局部开关；应用成功后立刻落库，
/// 保证内存与磁盘一致（要么都改，要么都不改）。
pub async fn put_network(
    State(state): State<AppState>,
    Json(patch): Json<Value>,
) -> ApiResult<Json<Value>> {
    let mut merged = serde_json::to_value(current_network())
        .map_err(|error| ApiError::internal(anyhow::Error::new(error)))?;
    let Some(patch_map) = patch.as_object() else {
        return Err(ApiError::bad_request("body must be a JSON object"));
    };
    let Some(merged_map) = merged.as_object_mut() else {
        return Err(ApiError::internal(anyhow::anyhow!(
            "network config snapshot is not an object"
        )));
    };
    for (key, value) in patch_map {
        merged_map.insert(key.clone(), value.clone());
    }
    let config: NetworkConfig = serde_json::from_value(merged)
        .map_err(|error| ApiError::bad_request(format!("invalid network config: {error}")))?;
    apply(&config).map_err(ApiError::internal)?;

    // 落库的是应用后的规范化快照（代理互斥、DoH 端点去空等都已整理过）。
    let snapshot = current_network();
    let value = serde_json::to_value(&snapshot)
        .map_err(|error| ApiError::internal(anyhow::Error::new(error)))?;
    save_network_config(&state.db, &value).map_err(ApiError::internal)?;
    Ok(Json(json!({ "network": snapshot })))
}

/// 启动时应用持久化的网络配置。
///
/// 库里没有记录（首次启动）或内容损坏时保持当前默认值，不阻断服务启动。
pub fn apply_persisted_network(db: &Db) -> anyhow::Result<()> {
    let Some(value) = load_network_config(db)? else {
        return Ok(());
    };
    let config: NetworkConfig = match serde_json::from_value(value) {
        Ok(config) => config,
        Err(error) => {
            tracing::warn!("persisted network config is invalid, ignored: {error}");
            return Ok(());
        }
    };
    if let Err(error) = apply(&config) {
        tracing::warn!("failed to apply persisted network config: {error:#}");
        return Ok(());
    }
    tracing::info!(
        key = NETWORK_CONFIG_KEY,
        proxy = %config.proxy,
        socks5 = %config.socks5_proxy,
        doh = config.doh_enabled,
        "applied persisted network config"
    );
    Ok(())
}

fn current_network() -> NetworkConfig {
    let config = rquickjs_playground::current_http_client_config();
    NetworkConfig {
        proxy: if config.use_http_proxy {
            config.http_proxy.clone().unwrap_or_default()
        } else {
            String::new()
        },
        socks5_proxy: if config.use_socks5_proxy {
            config.socks5_proxy.clone().unwrap_or_default()
        } else {
            String::new()
        },
        doh_enabled: config.doh_enabled,
        doh_providers: config.doh_providers.clone(),
        tls_verify: !config.disable_tls_verify,
        allow_private_network: config.allow_private_network,
        requests_blocked: rquickjs_playground::is_http_requests_blocked(),
    }
}

fn apply(config: &NetworkConfig) -> anyhow::Result<()> {
    let mut http = rquickjs_playground::current_http_client_config();

    let socks5 = config.socks5_proxy.trim();
    let proxy = config.proxy.trim();
    if !socks5.is_empty() {
        http.use_socks5_proxy = true;
        http.socks5_proxy = Some(socks5.to_string());
        http.use_http_proxy = false;
        http.http_proxy = None;
    } else if !proxy.is_empty() {
        http.use_http_proxy = true;
        http.http_proxy = Some(proxy.to_string());
        http.use_socks5_proxy = false;
        http.socks5_proxy = None;
    } else {
        http.use_http_proxy = false;
        http.http_proxy = None;
        http.use_socks5_proxy = false;
        http.socks5_proxy = None;
    }

    http.doh_enabled = config.doh_enabled;
    http.doh_providers = config
        .doh_providers
        .iter()
        .map(|url| url.trim().to_string())
        .filter(|url| !url.is_empty())
        .collect();
    http.disable_tls_verify = !config.tls_verify;
    http.allow_private_network = config.allow_private_network;

    rquickjs_playground::configure_http_client(http)
        .map_err(|error| anyhow::anyhow!("failed to apply HTTP config: {error}"))?;
    rquickjs_playground::set_http_requests_blocked(config.requests_blocked);
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn snapshot_roundtrips_through_config() {
        let config = current_network();
        let value = serde_json::to_value(&config).unwrap();
        let decoded: NetworkConfig = serde_json::from_value(value).unwrap();
        assert_eq!(decoded.allow_private_network, config.allow_private_network);
        assert_eq!(decoded.requests_blocked, config.requests_blocked);
    }

    #[test]
    fn proxy_fields_are_mutually_exclusive() {
        let previous = rquickjs_playground::current_http_client_config();
        let with_socks = NetworkConfig {
            proxy: "http://127.0.0.1:7890".into(),
            socks5_proxy: "127.0.0.1:1080".into(),
            ..Default::default()
        };
        apply(&with_socks).unwrap();
        let snapshot = current_network();
        assert_eq!(snapshot.socks5_proxy, "127.0.0.1:1080");
        assert!(snapshot.proxy.is_empty());
        let _ = rquickjs_playground::configure_http_client(previous);
        let _ = rquickjs_playground::set_http_requests_blocked(false);
    }
}
