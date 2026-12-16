//! 插件远端抓取代理：云插件列表、任意插件资源 URL、更新通道与脚本 `getInfo` 解析。
//!
//! 这些端点存在的意义是把「访问第三方」的活儿挪到服务端：
//! - Web 瘦客户端不再直连 GitHub / CDN，第三方 CORS 问题消失；
//! - 服务端的 HTTP / SOCKS5 代理、DoH 与内网策略对插件抓取同样生效；
//! - `.br` 压缩的插件 bundle 由服务端解压，浏览器不需要 brotli 能力。
//!
//! 所有出站请求都走 [`crate::services::plugin_fetch`]，与插件运行时共用一份
//! 全局 HTTP 配置。

use std::collections::BTreeMap;

use axum::Json;
use axum::extract::{Query, State};
use serde::Deserialize;
use serde_json::{Value, json};

use crate::error::{ApiError, ApiResult};
use crate::services::plugin_fetch::{self, FetchedText};
use crate::state::AppState;

/// 请求体里允许的超时上限（毫秒）。
const MAX_TIMEOUT_MS: u64 = 120_000;

/// `POST /api/v1/plugins/fetch-url`
#[derive(Debug, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct FetchUrlRequest {
    /// 主地址；为空时只看 `urls`。
    #[serde(default)]
    pub url: String,
    /// 回退候选，按顺序尝试（与 `url` 一起去重）。
    #[serde(default)]
    pub urls: Vec<String>,
    /// 透传给远端的请求头。
    #[serde(default)]
    pub headers: BTreeMap<String, String>,
    #[serde(default)]
    pub timeout_ms: Option<u64>,
    /// `true` 时非 2xx 也返回响应（调用方按状态码降级，例如 GitHub Release）。
    #[serde(default)]
    pub accept_error_status: bool,
}

pub async fn fetch_url(Json(request): Json<FetchUrlRequest>) -> ApiResult<Json<Value>> {
    let mut candidates = Vec::with_capacity(request.urls.len() + 1);
    if !request.url.trim().is_empty() {
        candidates.push(request.url.trim().to_string());
    }
    candidates.extend(
        request
            .urls
            .iter()
            .map(|url| url.trim().to_string())
            .filter(|url| !url.is_empty()),
    );
    if candidates.is_empty() {
        return Err(ApiError::bad_request("url or urls is required"));
    }
    // 协议先在校验层挡住：`file://` 这类请求不该走到 HTTP 客户端再报 500。
    for candidate in &candidates {
        plugin_fetch::parse_remote_url(candidate)
            .map_err(|error| ApiError::bad_request(format!("{error:#}")))?;
    }

    let headers = collect_headers(&request.headers);
    let text = plugin_fetch::fetch_plugin_resource(
        &candidates,
        &headers,
        clamp_timeout(request.timeout_ms),
        request.accept_error_status,
    )
    .await
    .map_err(ApiError::internal)?;

    Ok(Json(fetched_text_payload(text)))
}

/// `GET /api/v1/plugins/cloud-list?sourceUrl=`
#[derive(Debug, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct CloudListQuery {
    #[serde(default)]
    pub source_url: Option<String>,
}

pub async fn cloud_list(Query(query): Query<CloudListQuery>) -> ApiResult<Json<Value>> {
    let source = query.source_url.unwrap_or_default();
    let list = plugin_fetch::fetch_cloud_plugin_list(&source)
        .await
        .map_err(ApiError::internal)?;
    Ok(Json(json!({
        "url": list.url,
        "payload": list.payload,
    })))
}

/// `POST /api/v1/plugins/check-update`
#[derive(Debug, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct CheckUpdateRequest {
    #[serde(default)]
    pub npm_name: String,
    #[serde(default)]
    pub update_url: String,
}

pub async fn check_update(Json(request): Json<CheckUpdateRequest>) -> ApiResult<Json<Value>> {
    if request.npm_name.trim().is_empty() && request.update_url.trim().is_empty() {
        return Err(ApiError::bad_request("npmName or updateUrl is required"));
    }
    let check = plugin_fetch::fetch_latest_version(&request.npm_name, &request.update_url)
        .await
        .map_err(ApiError::internal)?;
    Ok(Json(json!({
        "version": check.version,
        "channel": check.channel,
        "url": check.url,
    })))
}

/// `POST /api/v1/plugins/inspect`
#[derive(Debug, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct InspectRequest {
    #[serde(default)]
    pub script: String,
}

/// 在临时 runtime 里跑一次 `getInfo`，供客户端安装 / 更新插件前解析 uuid 与版本。
///
/// Web 瘦客户端没有本地 QJS，安装流程的这一步也必须落到服务端。
pub async fn inspect(
    State(state): State<AppState>,
    Json(request): Json<InspectRequest>,
) -> ApiResult<Json<Value>> {
    if request.script.trim().is_empty() {
        return Err(ApiError::bad_request("script is required"));
    }
    let info = state
        .plugins
        .inspect_script(&request.script)
        .await
        .map_err(|error| ApiError::bad_request(format!("{error:#}")))?;
    Ok(Json(json!({ "info": info })))
}

fn fetched_text_payload(fetched: FetchedText) -> Value {
    let outcome = fetched.outcome;
    let headers = outcome
        .headers
        .iter()
        .map(|(key, value)| (key.clone(), Value::String(value.clone())))
        .collect::<serde_json::Map<String, Value>>();
    json!({
        "url": outcome.url,
        "status": outcome.status,
        "ok": outcome.is_success(),
        "contentType": outcome.content_type,
        "contentEncoding": outcome.content_encoding,
        "brotliDecoded": fetched.brotli_decoded,
        "text": fetched.text,
        "headers": Value::Object(headers),
    })
}

fn collect_headers(headers: &BTreeMap<String, String>) -> Vec<(String, String)> {
    headers
        .iter()
        .filter(|(name, _)| !name.trim().is_empty())
        .map(|(name, value)| (name.trim().to_string(), value.clone()))
        .collect()
}

fn clamp_timeout(raw: Option<u64>) -> u64 {
    match raw {
        Some(value) if value > 0 => value.min(MAX_TIMEOUT_MS),
        Some(_) | None => plugin_fetch::DEFAULT_TIMEOUT_MS,
    }
}
