//! `ComicFollow`：追更表。

use anyhow::Result;
use serde_json::Value;

use crate::db::repos;
use crate::db::row::{ColumnKind, EntitySpec};

/// 表与列描述（列顺序 = INSERT 顺序）。
pub const SPEC: EntitySpec = EntitySpec {
    table: "ComicFollow",
    columns: &[
        ("uniqueKey", ColumnKind::Text),
        ("source", ColumnKind::Text),
        ("comicId", ColumnKind::Text),
        ("title", ColumnKind::Text),
        ("description", ColumnKind::Text),
        ("cover", ColumnKind::JsonText),
        ("creator", ColumnKind::JsonText),
        ("titleMeta", ColumnKind::JsonText),
        ("metadata", ColumnKind::JsonText),
        ("lastChapterCount", ColumnKind::Int),
        ("detectedChapterCount", ColumnKind::Int),
        ("hasUpdate", ColumnKind::Bool),
        ("updateTime", ColumnKind::Date),
        ("deleted", ColumnKind::Bool),
        ("createdAt", ColumnKind::Date),
        ("updatedAt", ColumnKind::Date),
        ("schemaVersion", ColumnKind::Int),
        ("detectedChapterTitle", ColumnKind::Text),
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

pub fn list_active(handle: i64) -> Result<Vec<Value>> {
    repos::select_models(
        handle,
        &SPEC,
        "SELECT * FROM \"ComicFollow\" WHERE \"deleted\"=0 \
         ORDER BY \"hasUpdate\" DESC, \"updateTime\" DESC, \"id\" DESC",
        &[],
    )
}

pub fn count(handle: i64) -> Result<i64> {
    repos::count(handle, "SELECT COUNT(*) AS c FROM \"ComicFollow\"", &[])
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
