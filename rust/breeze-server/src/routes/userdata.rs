//! 用户数据 API（App 与 Web 共用）。
//!
//! 十张形状一致的表共用一个端点对：
//!
//! ```text
//! GET    /api/v1/{collection}?includeDeleted=&limit=&offset=
//! GET    /api/v1/{collection}/{key}
//! PUT    /api/v1/{collection}/{key}      （body 为行对象，按 key upsert）
//! DELETE /api/v1/{collection}/{key}      （有墓碑列则软删除）
//! ```
//!
//! `{collection}` 取值：`favorites`、`histories`、`folders`、`links`、`follows`、
//! `read-preferences`、`read-chapters`、`search-bookmarks`、`search-subscriptions`、
//! `settings`。
//!
//! 静态路由（`/plugins`、`/downloads/...`）在 axum 里优先于 `{collection}`，
//! 因此这些路径不会被这里抢走。

use axum::Json;
use axum::extract::{Path, Query, State};
use axum::http::StatusCode;
use serde::Deserialize;
use serde_json::{Value, json};

use crate::db::userdata::{self, TableSpec};
use crate::error::{ApiError, ApiResult};
use crate::state::AppState;

const DEFAULT_LIST_LIMIT: usize = 200;
const MAX_LIST_LIMIT: usize = 2000;

#[derive(Debug, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct ListQuery {
    #[serde(default)]
    pub include_deleted: bool,
    /// `includeDeleted` 的别名（与 App 侧 `all` 语义一致）。
    #[serde(default)]
    pub all: bool,
    #[serde(default)]
    pub limit: Option<usize>,
    #[serde(default)]
    pub offset: Option<usize>,
}

/// `GET /api/v1/{collection}`
pub async fn list(
    State(state): State<AppState>,
    Path(collection): Path<String>,
    Query(query): Query<ListQuery>,
) -> ApiResult<Json<Value>> {
    let spec = resolve(&collection)?;
    let limit = query
        .limit
        .unwrap_or(DEFAULT_LIST_LIMIT)
        .min(MAX_LIST_LIMIT);
    let offset = query.offset.unwrap_or_default();
    let items = userdata::list(
        &state.db,
        spec,
        query.include_deleted || query.all,
        limit,
        offset,
    )?;
    Ok(Json(json!({
        "collection": spec.route,
        "items": items,
        "count": items.len(),
        "limit": limit,
        "offset": offset,
    })))
}

/// `GET /api/v1/{collection}/{key}`
pub async fn get(
    State(state): State<AppState>,
    Path((collection, key)): Path<(String, String)>,
) -> ApiResult<Json<Value>> {
    let spec = resolve(&collection)?;
    let row = userdata::get(&state.db, spec, &key)?
        .ok_or_else(|| ApiError::not_found(format!("{} row {key} not found", spec.route)))?;
    Ok(Json(json!({ "collection": spec.route, "item": row })))
}

/// `PUT /api/v1/{collection}/{key}`
pub async fn upsert(
    State(state): State<AppState>,
    Path((collection, key)): Path<(String, String)>,
    Json(body): Json<Value>,
) -> ApiResult<(StatusCode, Json<Value>)> {
    let spec = resolve(&collection)?;
    let payload = match body {
        Value::Object(mut map) => {
            // 允许 `{ "item": {...} }` 包装写法。
            match map.remove("item") {
                Some(Value::Object(inner)) => inner,
                Some(_) => {
                    return Err(ApiError::bad_request("`item` must be a JSON object"));
                }
                None => map,
            }
        }
        _ => return Err(ApiError::bad_request("body must be a JSON object")),
    };
    let existed = userdata::get(&state.db, spec, &key)?.is_some();
    let row = userdata::upsert(&state.db, spec, &key, &payload)
        .map_err(|error| ApiError::bad_request(error.to_string()))?;
    let status = if existed {
        StatusCode::OK
    } else {
        StatusCode::CREATED
    };
    Ok((
        status,
        Json(json!({ "collection": spec.route, "item": row })),
    ))
}

/// `DELETE /api/v1/{collection}/{key}`
pub async fn delete(
    State(state): State<AppState>,
    Path((collection, key)): Path<(String, String)>,
) -> ApiResult<Json<Value>> {
    let spec = resolve(&collection)?;
    if !userdata::delete(&state.db, spec, &key)? {
        return Err(ApiError::not_found(format!(
            "{} row {key} not found",
            spec.route
        )));
    }
    Ok(Json(json!({
        "deleted": true,
        "collection": spec.route,
        "key": key,
        "soft": !matches!(spec.tombstone, userdata::Tombstone::None),
    })))
}

fn resolve(collection: &str) -> ApiResult<&'static TableSpec> {
    userdata::spec(collection).ok_or_else(|| {
        ApiError::not_found(format!(
            "unknown collection `{collection}`; available: {}",
            userdata::TABLES
                .iter()
                .map(|spec| spec.route)
                .collect::<Vec<_>>()
                .join(", ")
        ))
    })
}

/// 供测试与前端发现的表清单。
pub fn collections() -> Vec<Value> {
    userdata::TABLES
        .iter()
        .map(|spec| {
            json!({
                "collection": spec.route,
                "table": spec.table,
                "key": spec.key_column,
                "columns": spec.columns,
                "softDelete": !matches!(spec.tombstone, userdata::Tombstone::None),
            })
        })
        .collect()
}
