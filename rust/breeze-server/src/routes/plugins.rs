//! 插件与在线代理 API。
//!
//! Web 瘦客户端不需要自己跑 QJS：把插件脚本装到服务端，调用与图片都由这里
//! 代理，返回值直接是 JSON / 图片字节。

use axum::Json;
use axum::body::Body;
use axum::extract::{Path, Query, State};
use axum::http::{HeaderValue, StatusCode, header};
use axum::response::{IntoResponse, Response};
use serde::Deserialize;
use serde_json::{Map, Value, json};

use crate::db::plugins::{self, InstallRequest, PluginPatch};
use crate::error::{ApiError, ApiResult};
use crate::services::image;
use crate::state::AppState;

/// 图片拉取默认超时。
const DEFAULT_IMAGE_TIMEOUT_MS: u64 = 30_000;

/// `GET /api/v1/plugins?includeDeleted=false`
#[derive(Debug, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct ListQuery {
    #[serde(default)]
    pub include_deleted: bool,
}

pub async fn list(
    State(state): State<AppState>,
    Query(query): Query<ListQuery>,
) -> ApiResult<Json<Value>> {
    let items = plugins::list(&state.db, query.include_deleted)?;
    Ok(Json(json!({
        "items": items,
        "count": items.len(),
    })))
}

/// `POST /api/v1/plugins/install`
pub async fn install(
    State(state): State<AppState>,
    Json(request): Json<InstallRequest>,
) -> ApiResult<Json<Value>> {
    if request.uuid.trim().is_empty() {
        return Err(ApiError::bad_request("uuid is required"));
    }
    let info = plugins::install(&state.db, &request)?;
    state.plugins.drop_runtime(request.uuid.trim()).await;
    Ok(Json(json!({ "plugin": info })))
}

/// `PATCH /api/v1/plugins/{uuid}`
pub async fn patch(
    State(state): State<AppState>,
    Path(uuid): Path<String>,
    Json(patch): Json<PluginPatch>,
) -> ApiResult<Json<Value>> {
    let info = plugins::patch(&state.db, &uuid, &patch)?;
    // 脚本 / 启用状态 / 调试地址任一变化都要释放 runtime：
    // 否则下一次调用可能还在跑旧 bundle（调试地址换了尤其明显）。
    let debug_changed = patch.debug.is_some() || patch.debug_url.is_some();
    if patch.script.is_some() || patch.is_enabled == Some(false) || debug_changed {
        state.plugins.drop_runtime(&uuid).await;
    }
    Ok(Json(json!({ "plugin": info })))
}

/// `DELETE /api/v1/plugins/{uuid}`（软删除 + 释放 runtime）
pub async fn delete(
    State(state): State<AppState>,
    Path(uuid): Path<String>,
) -> ApiResult<Json<Value>> {
    if !plugins::soft_delete(&state.db, &uuid)? {
        return Err(ApiError::not_found(format!("unknown plugin {uuid}")));
    }
    state.plugins.drop_runtime(&uuid).await;
    Ok(Json(json!({ "deleted": true, "uuid": uuid })))
}

/// `GET /api/v1/plugins/{uuid}/config`
pub async fn get_config(
    State(state): State<AppState>,
    Path(uuid): Path<String>,
) -> ApiResult<Json<Value>> {
    ensure_plugin(&state, &uuid)?;
    Ok(Json(
        json!({ "config": plugins::config_get(&state.db, &uuid)? }),
    ))
}

/// `PUT /api/v1/plugins/{uuid}/config`
pub async fn put_config(
    State(state): State<AppState>,
    Path(uuid): Path<String>,
    Json(body): Json<Value>,
) -> ApiResult<Json<Value>> {
    ensure_plugin(&state, &uuid)?;
    // 支持 `{ "config": {...} }` 与直接传对象两种写法。
    let config = match body {
        Value::Object(ref map) if map.contains_key("config") => map
            .get("config")
            .cloned()
            .unwrap_or(Value::Object(Map::new())),
        other => other,
    };
    let saved = plugins::config_put(&state.db, &uuid, &config)
        .map_err(|error| ApiError::bad_request(error.to_string()))?;
    Ok(Json(json!({ "config": saved })))
}

/// `POST /api/v1/plugins/{uuid}/call`
#[derive(Debug, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct CallRequest {
    pub fn_path: String,
    #[serde(default)]
    pub args: Value,
    #[serde(default)]
    pub runtime_name: Option<String>,
}

pub async fn call(
    State(state): State<AppState>,
    Path(uuid): Path<String>,
    Json(request): Json<CallRequest>,
) -> ApiResult<Response> {
    let fn_path = request.fn_path.trim();
    if fn_path.is_empty() {
        return Err(ApiError::bad_request("fnPath is required"));
    }
    ensure_plugin(&state, &uuid)?;
    let runtime_name = request
        .runtime_name
        .clone()
        .filter(|name| !name.trim().is_empty())
        .unwrap_or_else(|| uuid.clone());

    let bytes = state
        .plugins
        .call(&uuid, &runtime_name, fn_path, &args_of(&request.args), "")
        .await
        .map_err(ApiError::internal)?;

    // 二进制（Uint8Array）直接透传，JSON 则保持 application/json。
    if let Ok(value) = serde_json::from_slice::<Value>(&bytes) {
        return Ok(Json(json!({
            "source": uuid,
            "fnPath": fn_path,
            "data": value,
        }))
        .into_response());
    }
    Ok(([(header::CONTENT_TYPE, "application/octet-stream")], bytes).into_response())
}

/// `GET /api/v1/plugins/{uuid}/image`
#[derive(Debug, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct ImageQuery {
    pub url: String,
    #[serde(default)]
    pub deobfuscate: Option<bool>,
    #[serde(default)]
    pub timeout_ms: Option<u64>,
    #[serde(default)]
    pub runtime_name: Option<String>,
}

pub async fn image_get(
    State(state): State<AppState>,
    Path(uuid): Path<String>,
    Query(query): Query<ImageQuery>,
) -> ApiResult<Response> {
    proxy_image(state, uuid, query).await
}

/// `POST /api/v1/plugins/{uuid}/image`
#[derive(Debug, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct ImageRequest {
    pub url: String,
    #[serde(default)]
    pub deobfuscate: Option<bool>,
    #[serde(default)]
    pub timeout_ms: Option<u64>,
    #[serde(default)]
    pub runtime_name: Option<String>,
}

pub async fn image_post(
    State(state): State<AppState>,
    Path(uuid): Path<String>,
    Json(request): Json<ImageRequest>,
) -> ApiResult<Response> {
    let query = ImageQuery {
        url: request.url,
        deobfuscate: request.deobfuscate,
        timeout_ms: request.timeout_ms,
        runtime_name: request.runtime_name,
    };
    proxy_image(state, uuid, query).await
}

async fn proxy_image(state: AppState, uuid: String, query: ImageQuery) -> ApiResult<Response> {
    ensure_plugin(&state, &uuid)?;
    let runtime_name = query
        .runtime_name
        .clone()
        .filter(|name| !name.trim().is_empty())
        .unwrap_or_else(|| uuid.clone());
    let deobfuscate = query.deobfuscate.unwrap_or_else(|| {
        uuid == breeze_core::builtin_plugins::JM_PLUGIN_UUID
            || state
                .plugins
                .plugin_info(&uuid)
                .ok()
                .and_then(|info| info.get("isJm").and_then(Value::as_bool))
                .unwrap_or(false)
    });

    let image = state
        .plugins
        .fetch_image(
            &uuid,
            &runtime_name,
            query.url.trim(),
            query.timeout_ms.unwrap_or(DEFAULT_IMAGE_TIMEOUT_MS),
            deobfuscate,
            "",
        )
        .await
        .map_err(ApiError::internal)?;

    let content_type = image::detect_content_type(&image.bytes);
    let mut response = Response::new(Body::from(image.bytes));
    *response.status_mut() = image
        .status_code
        .and_then(|code| StatusCode::from_u16(code).ok())
        .unwrap_or(StatusCode::OK);
    for (name, value) in &image.response_headers {
        let Ok(name) = axum::http::header::HeaderName::from_bytes(name.as_bytes()) else {
            continue;
        };
        let Ok(value) = HeaderValue::from_str(value) else {
            continue;
        };
        if name != header::CONTENT_LENGTH && name != header::TRANSFER_ENCODING {
            response.headers_mut().insert(name, value);
        }
    }
    response
        .headers_mut()
        .entry(header::CONTENT_TYPE)
        .or_insert_with(|| HeaderValue::from_static(content_type));
    response
        .headers_mut()
        .entry(header::CACHE_CONTROL)
        .or_insert_with(|| HeaderValue::from_static("public, max-age=86400"));
    Ok(response)
}

/// `args` 缺省时补 `extern`，与 App 侧 `callUnifiedComicPlugin` 的载荷一致。
fn args_of(args: &Value) -> Value {
    match args {
        Value::Null => json!({ "extern": {} }),
        Value::Object(map) if !map.contains_key("extern") => {
            let mut map = map.clone();
            map.insert("extern".to_string(), json!({}));
            Value::Object(map)
        }
        other => other.clone(),
    }
}

fn ensure_plugin(state: &AppState, uuid: &str) -> ApiResult<()> {
    let info = plugins::get(&state.db, uuid)?
        .ok_or_else(|| ApiError::not_found(format!("unknown plugin {uuid}")))?;
    if info.is_deleted {
        return Err(ApiError::not_found(format!("plugin {uuid} is deleted")));
    }
    Ok(())
}
