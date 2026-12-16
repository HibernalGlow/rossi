//! 服务端存储统计与缓存清理。
//!
//! C/S 模式（Web 与原生 App）下客户端看不到服务端磁盘，存储页展示的
//! 「服务端存储 / 缓存」就是这两个端点给出的数字。
//!
//! 清理只覆盖缓存类目录：下载资产与 SQLite 数据库永远不会被删。

use axum::Json;
use axum::extract::State;
use serde_json::{Value, json};

use crate::error::{ApiError, ApiResult};
use crate::services::storage;
use crate::state::AppState;
/// `GET /api/v1/storage/stats`
pub async fn stats(State(state): State<AppState>) -> ApiResult<Json<Value>> {
    let config = (*state.config).clone();
    let stats = storage::stats(config).await.map_err(ApiError::internal)?;
    Ok(Json(json!({
        "cacheBytes": stats.cache_bytes,
        "downloadsBytes": stats.downloads_bytes,
        "databaseBytes": stats.database_bytes,
        "totalBytes": stats.total_bytes,
    })))
}

/// `POST /api/v1/storage/clear-cache`
///
/// 只删缓存 / 临时目录；下载资产与数据库不动，返回本次释放的字节数。
pub async fn clear_cache(State(state): State<AppState>) -> ApiResult<Json<Value>> {
    let config = (*state.config).clone();
    let result = storage::clear_cache(config)
        .await
        .map_err(ApiError::internal)?;
    Ok(Json(json!({
        "clearedBytes": result.cleared_bytes,
        "remainingCacheBytes": result.remaining_cache_bytes,
    })))
}
