//! `SearchBookmark`：搜索书签（一次搜索现场 + 锚点漫画）。

use anyhow::Result;
use serde_json::Value;

use crate::db::repos;
use crate::db::row::{ColumnKind, EntitySpec};

/// 表与列描述（列顺序 = INSERT 顺序）。
pub const SPEC: EntitySpec = EntitySpec {
    table: "SearchBookmark",
    columns: &[
        ("uniqueKey", ColumnKind::Text),
        ("source", ColumnKind::Text),
        ("keyword", ColumnKind::Text),
        ("externJson", ColumnKind::JsonText),
        ("anchorComicId", ColumnKind::Text),
        ("anchorTitle", ColumnKind::Text),
        ("anchorCover", ColumnKind::JsonText),
        ("anchorPage", ColumnKind::Int),
        ("createdAt", ColumnKind::Date),
        ("updatedAt", ColumnKind::Date),
        ("anchorIndex", ColumnKind::Int),
    ],
};

pub fn get_by_id(handle: i64, id: i64) -> Result<Option<Value>> {
    repos::get_by_id(handle, &SPEC, id)
}

pub fn get_by_key(handle: i64, unique_key: &str) -> Result<Option<Value>> {
    repos::get_by_column(handle, &SPEC, "uniqueKey", &Value::from(unique_key))
}

pub fn get_all(handle: i64) -> Result<Vec<Value>> {
    repos::select_models(
        handle,
        &SPEC,
        "SELECT * FROM \"SearchBookmark\" ORDER BY \"updatedAt\" DESC, \"id\" DESC",
        &[],
    )
}

pub fn count(handle: i64) -> Result<i64> {
    repos::count(handle, "SELECT COUNT(*) AS c FROM \"SearchBookmark\"", &[])
}

pub fn put(handle: i64, record: &Value) -> Result<i64> {
    repos::put(handle, &SPEC, record)
}

pub fn remove_by_id(handle: i64, id: i64) -> Result<u64> {
    repos::delete(handle, SPEC.table, Some("\"id\"=?"), &[Value::from(id)])
}

pub fn remove_all(handle: i64) -> Result<u64> {
    repos::delete(handle, SPEC.table, None, &[])
}
