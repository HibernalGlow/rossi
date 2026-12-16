//! 云同步 HTTP 路由。
//!
//! 服务端在 C/S 模式下承担全部 WebDAV / S3 同步：客户端只查状态、触发同步，
//! 真正的加解密与合并都在服务端完成（代理 / DoH / TLS 设置也因此生效）。

use axum::Json;
use axum::extract::State;
use breeze_core::sync::{SyncMode, SyncOverrides, is_decryption_error};
use serde::Deserialize;
use serde_json::{Value, json};

use crate::error::{ApiError, ApiResult};
use crate::state::AppState;

/// `POST /api/v1/sync/run` 的请求体。
#[derive(Debug, Default, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct RunRequest {
    /// `auto` / `upload` / `forceUpload` / `download` / `test`；缺省按 `auto`。
    #[serde(default)]
    mode: Option<String>,
    /// 本次是否同步设置（覆盖服务端保存的开关）。
    #[serde(default)]
    sync_settings: Option<bool>,
    /// 本次是否同步插件（覆盖服务端保存的开关）。
    #[serde(default)]
    sync_plugins: Option<bool>,
}

/// `GET /api/v1/sync/status`
///
/// 返回 `{ running, lastStatus, lastError, lastSyncedAt, lastMode, deviceId,
/// configured, autoSync }` 以及若干便于 UI 展示的附加字段。
pub async fn status(State(state): State<AppState>) -> ApiResult<Json<Value>> {
    let status = state.sync.status().map_err(ApiError::internal)?;
    Ok(Json(json!({ "status": status })))
}

/// `POST /api/v1/sync/run`
///
/// 解密失败返回 `409` + `error.reason = "sync_decryption_failed"`，UI 据此提示
/// 用户检查加密密钥，或改用 `forceUpload` 覆盖云端。
pub async fn run(
    State(state): State<AppState>,
    Json(request): Json<RunRequest>,
) -> ApiResult<Json<Value>> {
    let mode = match request.mode.as_deref().map(str::trim) {
        None | Some("") => SyncMode::Auto,
        Some(raw) => SyncMode::parse(raw).ok_or_else(|| {
            ApiError::bad_request(format!(
                "unknown sync mode: {raw}（可用：auto / upload / forceUpload / download / test）"
            ))
        })?,
    };

    if matches!(mode, SyncMode::Test) {
        state.sync.test_connection().await.map_err(map_sync_error)?;
        let status = state.sync.status().map_err(ApiError::internal)?;
        return Ok(Json(json!({
            "status": status,
            "summary": { "mode": "test", "connected": true },
        })));
    }

    let overrides = SyncOverrides {
        sync_settings: request.sync_settings,
        sync_plugins: request.sync_plugins,
    };
    let response = state
        .sync
        .run(mode, overrides)
        .await
        .map_err(map_sync_error)?;
    Ok(Json(json!({
        "status": response.status,
        "summary": response.summary,
    })))
}

/// 把同步内核的错误映射成带 `reason` 的结构化 HTTP 错误。
fn map_sync_error(error: anyhow::Error) -> ApiError {
    let message = format!("{error:#}");
    if is_decryption_error(&error) {
        return ApiError::conflict_with(
            "sync_decryption_failed",
            format!("{message}（可改用强制覆盖上传）"),
        );
    }
    if message.contains("正在运行") {
        return ApiError::conflict_with("sync_already_running", message);
    }
    if message.contains("未配置同步服务") {
        return ApiError::bad_request_with("sync_not_configured", message);
    }
    ApiError::Internal(error)
}
