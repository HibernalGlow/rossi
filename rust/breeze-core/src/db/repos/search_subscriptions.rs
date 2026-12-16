//! `SearchSubscription`：搜索订阅（图源 + 关键词 + 筛选/排序参数，定时巡检更新）。

use anyhow::Result;
use serde_json::Value;

use crate::db::repos;
use crate::db::row::{ColumnKind, EntitySpec};

/// 表与列描述（列顺序 = INSERT 顺序）。
pub const SPEC: EntitySpec = EntitySpec {
    table: "SearchSubscription",
    columns: &[
        ("uniqueKey", ColumnKind::Text),
        ("source", ColumnKind::Text),
        ("keyword", ColumnKind::Text),
        ("externJson", ColumnKind::JsonText),
        ("lastFirstComicId", ColumnKind::Text),
        ("lastFirstComicTitle", ColumnKind::Text),
        ("lastFirstChapterCount", ColumnKind::Int),
        ("detectedFirstComicId", ColumnKind::Text),
        ("detectedFirstComicTitle", ColumnKind::Text),
        ("detectedFirstChapterCount", ColumnKind::Int),
        ("cover", ColumnKind::JsonText),
        ("hasUpdate", ColumnKind::Bool),
        ("updateTime", ColumnKind::Date),
        ("deleted", ColumnKind::Bool),
        ("createdAt", ColumnKind::Date),
        ("updatedAt", ColumnKind::Date),
        ("schemaVersion", ColumnKind::Int),
    ],
};

pub fn get_by_id(handle: i64, id: i64) -> Result<Option<Value>> {
    repos::get_by_id(handle, &SPEC, id)
}

pub fn get_by_key(handle: i64, unique_key: &str) -> Result<Option<Value>> {
    repos::get_by_column(handle, &SPEC, "uniqueKey", &Value::from(unique_key))
}

pub fn get_all(handle: i64) -> Result<Vec<Value>> {
    repos::get_all(handle, &SPEC)
}

/// 未删除的订阅：有更新的排前面，最近巡检的次之。
pub fn list_active(handle: i64) -> Result<Vec<Value>> {
    repos::select_models(
        handle,
        &SPEC,
        "SELECT * FROM \"SearchSubscription\" WHERE \"deleted\"=0 \
         ORDER BY \"hasUpdate\" DESC, \"updateTime\" DESC, \"id\" DESC",
        &[],
    )
}

pub fn count(handle: i64) -> Result<i64> {
    repos::count(
        handle,
        "SELECT COUNT(*) AS c FROM \"SearchSubscription\"",
        &[],
    )
}

pub fn put(handle: i64, record: &Value) -> Result<i64> {
    repos::put(handle, &SPEC, record)
}

pub fn put_many(handle: i64, records: &[Value]) -> Result<Vec<i64>> {
    repos::put_many(handle, &SPEC, records)
}

pub fn remove_all(handle: i64) -> Result<u64> {
    repos::delete(handle, SPEC.table, None, &[])
}
