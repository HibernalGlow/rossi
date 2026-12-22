//! `ComicFolder`：收藏/历史/下载三套目录树共用一张表。

use anyhow::Result;
use serde_json::Value;

use crate::db::repos;
use crate::db::row::{self, ColumnKind, EntitySpec};

/// 表与列描述（列顺序 = INSERT 顺序）。
pub const SPEC: EntitySpec = EntitySpec {
    table: "ComicFolder",
    columns: &[
        ("uniqueKey", ColumnKind::Text),
        ("name", ColumnKind::Text),
        ("typeData", ColumnKind::Text),
        ("versionVectorJson", ColumnKind::JsonText),
        ("deletedAt", ColumnKind::Int),
        ("createdAt", ColumnKind::Int),
        ("updatedAt", ColumnKind::Int),
        ("syncId", ColumnKind::Text),
        ("parentSyncId", ColumnKind::Text),
        ("coverComicUniqueKey", ColumnKind::Text),
        ("sortOrder", ColumnKind::Int),
    ],
};

fn direction(ascending: bool) -> &'static str {
    if ascending { "ASC" } else { "DESC" }
}

/// 根目录判定：`parentSyncId` 为 NULL 或空串。
fn root_clause(column: &str) -> String {
    format!("({q} IS NULL OR {q}='')", q = row::quote(column))
}

pub fn get_by_id(handle: i64, id: i64) -> Result<Option<Value>> {
    repos::get_by_id(handle, &SPEC, id)
}

pub fn get_by_unique_key(handle: i64, unique_key: &str) -> Result<Option<Value>> {
    repos::get_by_column(handle, &SPEC, "uniqueKey", &Value::from(unique_key))
}

pub fn get_by_sync_id(handle: i64, sync_id: &str) -> Result<Option<Value>> {
    repos::get_by_column(handle, &SPEC, "syncId", &Value::from(sync_id))
}

pub fn get_all(handle: i64) -> Result<Vec<Value>> {
    repos::get_all(handle, &SPEC)
}

pub fn list_by_type(handle: i64, type_data: &str, ascending: bool) -> Result<Vec<Value>> {
    let dir = direction(ascending);
    repos::select_models(
        handle,
        &SPEC,
        &format!(
            "SELECT * FROM \"ComicFolder\" WHERE \"typeData\"=? \
             ORDER BY \"name\" {dir}, \"id\" {dir}"
        ),
        &[Value::from(type_data)],
    )
}

pub fn list_children(
    handle: i64,
    parent_sync_id: Option<&str>,
    type_data: &str,
    ascending: bool,
) -> Result<Vec<Value>> {
    let dir = direction(ascending);
    match parent_sync_id.filter(|value| !value.is_empty()) {
        Some(parent) => repos::select_models(
            handle,
            &SPEC,
            &format!(
                "SELECT * FROM \"ComicFolder\" WHERE \"typeData\"=? AND \"parentSyncId\"=? \
                 ORDER BY \"name\" {dir}, \"id\" {dir}"
            ),
            &[Value::from(type_data), Value::from(parent)],
        ),
        None => repos::select_models(
            handle,
            &SPEC,
            &format!(
                "SELECT * FROM \"ComicFolder\" WHERE \"typeData\"=? AND {} \
                 ORDER BY \"name\" {dir}, \"id\" {dir}",
                root_clause("parentSyncId")
            ),
            &[Value::from(type_data)],
        ),
    }
}

/// 某类型下所有未软删除的文件夹，优先按 `sortOrder` 升序，未设置时按 `createdAt` 排序。
pub fn list_active_by_type(handle: i64, type_data: &str, ascending: bool) -> Result<Vec<Value>> {
    let dir = direction(ascending);
    repos::select_models(
        handle,
        &SPEC,
        &format!(
            "SELECT * FROM \"ComicFolder\" WHERE \"typeData\"=? AND \"deletedAt\" IS NULL \
             ORDER BY (\"sortOrder\" IS NULL) ASC, \"sortOrder\" ASC, \"createdAt\" {dir}, \"id\" {dir}"
        ),
        &[Value::from(type_data)],
    )
}

/// 某路径下未软删除的直接子文件夹，优先按 `sortOrder` 升序，未设置时按 `createdAt` 排序。
pub fn list_active_children(
    handle: i64,
    parent_sync_id: Option<&str>,
    type_data: &str,
    ascending: bool,
) -> Result<Vec<Value>> {
    let dir = direction(ascending);
    match parent_sync_id.filter(|value| !value.is_empty()) {
        Some(parent) => repos::select_models(
            handle,
            &SPEC,
            &format!(
                "SELECT * FROM \"ComicFolder\" WHERE \"typeData\"=? AND \"deletedAt\" IS NULL \
                 AND \"parentSyncId\"=? \
                 ORDER BY (\"sortOrder\" IS NULL) ASC, \"sortOrder\" ASC, \"createdAt\" {dir}, \"id\" {dir}"
            ),
            &[Value::from(type_data), Value::from(parent)],
        ),
        None => repos::select_models(
            handle,
            &SPEC,
            &format!(
                "SELECT * FROM \"ComicFolder\" WHERE \"typeData\"=? AND \"deletedAt\" IS NULL \
                 AND {} \
                 ORDER BY (\"sortOrder\" IS NULL) ASC, \"sortOrder\" ASC, \"createdAt\" {dir}, \"id\" {dir}",
                root_clause("parentSyncId")
            ),
            &[Value::from(type_data)],
        ),
    }
}

pub fn list_by_sync_ids(handle: i64, sync_ids: &[String]) -> Result<Vec<Value>> {
    if sync_ids.is_empty() {
        return Ok(Vec::new());
    }
    repos::select_models(
        handle,
        &SPEC,
        &format!(
            "SELECT * FROM \"ComicFolder\" WHERE \"syncId\" IN ({})",
            row::in_placeholders(sync_ids.len())
        ),
        &repos::string_params(sync_ids),
    )
}

pub fn count(handle: i64) -> Result<i64> {
    repos::count(handle, "SELECT COUNT(*) AS c FROM \"ComicFolder\"", &[])
}

pub fn put(handle: i64, record: &Value) -> Result<i64> {
    repos::put(handle, &SPEC, record)
}

pub fn put_many(handle: i64, records: &[Value]) -> Result<Vec<i64>> {
    repos::put_many(handle, &SPEC, records)
}

pub fn remove_by_id(handle: i64, id: i64) -> Result<u64> {
    repos::delete(handle, SPEC.table, Some("\"id\"=?"), &[Value::from(id)])
}

pub fn remove_by_type(handle: i64, type_data: &str) -> Result<u64> {
    repos::delete(
        handle,
        SPEC.table,
        Some("\"typeData\"=?"),
        &[Value::from(type_data)],
    )
}

pub fn remove_all(handle: i64) -> Result<u64> {
    repos::delete(handle, SPEC.table, None, &[])
}
