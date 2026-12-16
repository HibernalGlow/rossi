//! 数据备份导出 / 导入路由。
//!
//! C/S 模式下客户端的完整备份必须打到服务端：服务端持有唯一的业务库，
//! 导出直接把整库序列化成 JSON 附件，导入则在单个事务里清库 + 恢复。
//!
//! 备份体格式（导出与导入共用）：
//! ```json
//! {
//!   "version": "0.1.0",
//!   "exportedAt": "2024-01-01T00:00:00.000Z",
//!   "includeDownloads": true,
//!   "objectbox": { "unifiedComicFavorite": [], ... }
//! }
//! ```
//! 导入端也接受「只有 `objectbox` 内层内容」的裸对象，方便直接吃旧备份。

use axum::Json;
use axum::body::{Body, Bytes};
use axum::extract::{Query, State};
use axum::http::{HeaderValue, Response, header};
use breeze_core::db::repos::sync_backup;
use breeze_core::db::row;
use serde::Deserialize;
use serde_json::{Value, json};

use crate::error::{ApiError, ApiResult};
use crate::routes::downloads::content_disposition;
use crate::state::AppState;

/// 备份里被识别的业务表键名（用于判断是不是裸 objectbox 对象）。
const OBJECTBOX_KEYS: [&str; 4] = [
    "unifiedComicFavorite",
    "unifiedComicHistory",
    "userSetting",
    "comicFolder",
];

/// `GET /api/v1/backup/export` 的查询参数。
#[derive(Debug, Default, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct ExportQuery {
    /// 是否包含下载书架的目录结构（默认 true，与 App 侧默认一致）。
    #[serde(default)]
    include_downloads: Option<bool>,
}

/// `POST /api/v1/backup/import` 的查询参数。
#[derive(Debug, Default, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct ImportQuery {
    /// 是否恢复本机下载记录（默认 true）。
    #[serde(default)]
    restore_downloads: Option<bool>,
}

/// `GET /api/v1/backup/export?includeDownloads=true|false`
pub async fn export(
    State(state): State<AppState>,
    Query(query): Query<ExportQuery>,
) -> ApiResult<Response<Body>> {
    let include_downloads = query.include_downloads.unwrap_or(true);
    let data_json = sync_backup::collect_all_data_json(
        state.db.handle(),
        // 备份不带本地主键，导入端重新分配，避免跨库 id 冲突。
        true,
        include_downloads,
        None,
    )
    .map_err(ApiError::internal)?;
    let objectbox: Value = serde_json::from_str(&data_json)
        .map_err(|error| ApiError::internal(anyhow::anyhow!("backup JSON is invalid: {error}")))?;

    let timestamp = row::now_millis();
    let payload = json!({
        "version": env!("CARGO_PKG_VERSION"),
        "exportedAt": row::millis_to_iso(timestamp),
        "includeDownloads": include_downloads,
        "objectbox": objectbox,
    });
    let body = serde_json::to_vec_pretty(&payload)
        .map_err(|error| ApiError::internal(anyhow::anyhow!("failed to encode backup: {error}")))?;

    let file_name = format!("Breeze-backup-{timestamp}.json");
    let mut response = Response::new(Body::from(body));
    response.headers_mut().insert(
        header::CONTENT_TYPE,
        HeaderValue::from_static("application/json; charset=utf-8"),
    );
    response
        .headers_mut()
        .insert(header::CONTENT_DISPOSITION, content_disposition(&file_name));
    // 浏览器跨域下载也要能读到文件名。
    response.headers_mut().insert(
        header::ACCESS_CONTROL_EXPOSE_HEADERS,
        HeaderValue::from_static("Content-Disposition"),
    );
    Ok(response)
}

/// `POST /api/v1/backup/import?restoreDownloads=true|false`
///
/// 请求体可以是完整备份信封，也可以直接是 `objectbox.json` 的内容。
/// 整个恢复在单个事务里完成，失败时保留导入前的数据。
pub async fn import(
    State(state): State<AppState>,
    Query(query): Query<ImportQuery>,
    body: Bytes,
) -> ApiResult<Json<Value>> {
    if body.is_empty() {
        return Err(ApiError::bad_request("backup body is empty"));
    }
    let parsed: Value = serde_json::from_slice(&body)
        .map_err(|error| ApiError::bad_request(format!("invalid backup JSON: {error}")))?;
    let objectbox = extract_objectbox(&parsed)?;
    let restore_downloads = query.restore_downloads.unwrap_or(true);
    let data_json = objectbox.to_string();

    let restored_global = sync_backup::restore_backup_data(
        state.db.handle(),
        Some(&data_json),
        restore_downloads,
        state.sync.device_id(),
    )
    .map_err(ApiError::internal)?;

    tracing::info!(
        "backup imported restoreDownloads={restore_downloads} restoredGlobalSetting={}",
        restored_global.is_some()
    );

    Ok(Json(json!({
        "restored": true,
        "restoreDownloads": restore_downloads,
        "restoredGlobalSetting": restored_global.is_some(),
    })))
}

/// 从请求体里取出 `objectbox` 对象（支持完整信封与裸对象两种形态）。
fn extract_objectbox(payload: &Value) -> ApiResult<Value> {
    let Some(map) = payload.as_object() else {
        return Err(ApiError::bad_request("backup body must be a JSON object"));
    };
    if let Some(objectbox) = map.get("objectbox") {
        if !objectbox.is_object() {
            return Err(ApiError::bad_request("`objectbox` must be a JSON object"));
        }
        return Ok(objectbox.clone());
    }
    if OBJECTBOX_KEYS.iter().any(|key| map.contains_key(*key)) {
        return Ok(payload.clone());
    }
    Err(ApiError::bad_request(
        "backup body has no `objectbox` object and no known data table keys",
    ))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn objectbox_is_extracted_from_the_envelope() {
        let payload = json!({ "objectbox": { "userSetting": [] } });
        assert_eq!(
            extract_objectbox(&payload).unwrap(),
            json!({ "userSetting": [] })
        );
    }

    #[test]
    fn bare_objectbox_payloads_are_accepted() {
        let payload = json!({ "unifiedComicFavorite": [{"uniqueKey": "a"}], "userSetting": [] });
        assert!(extract_objectbox(&payload).is_ok());
    }

    #[test]
    fn unknown_payloads_are_rejected() {
        assert!(extract_objectbox(&json!({"hello": 1})).is_err());
        assert!(extract_objectbox(&json!({ "objectbox": 1 })).is_err());
        assert!(extract_objectbox(&json!([1, 2])).is_err());
    }
}
