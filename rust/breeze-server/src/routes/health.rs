//! 健康检查。

use axum::Json;
use axum::extract::State;
use serde_json::{Value, json};

use crate::error::ApiResult;
use crate::state::AppState;

/// `GET /api/v1/health`
pub async fn health(State(state): State<AppState>) -> ApiResult<Json<Value>> {
    let schema_version = state.db.schema_version().unwrap_or(0);
    Ok(Json(json!({
        "status": "ok",
        "version": env!("CARGO_PKG_VERSION"),
        "schemaVersion": schema_version,
        "uptimeSecs": state.uptime_secs(),
        "dataDir": state.config.data_dir.to_string_lossy(),
        "downloadsRoot": state.config.downloads_root().to_string_lossy(),
    })))
}
