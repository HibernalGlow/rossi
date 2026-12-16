//! `UnifiedComicFavorite`：统一收藏表（软删除即同步墓碑）。

use anyhow::Result;
use serde_json::Value;

use crate::db::repos::{self, CHUNK_SIZE};
use crate::db::row::{self, ColumnKind, EntitySpec};

/// 表与列描述（列顺序 = INSERT 顺序）。
pub const SPEC: EntitySpec = EntitySpec {
    table: "UnifiedComicFavorite",
    columns: &[
        ("uniqueKey", ColumnKind::Text),
        ("source", ColumnKind::Text),
        ("comicId", ColumnKind::Text),
        ("title", ColumnKind::Text),
        ("description", ColumnKind::Text),
        ("createdAt", ColumnKind::Date),
        ("updatedAt", ColumnKind::Date),
        ("deleted", ColumnKind::Bool),
        ("schemaVersion", ColumnKind::Int),
        ("cover", ColumnKind::JsonText),
        ("creator", ColumnKind::JsonText),
        ("titleMeta", ColumnKind::JsonText),
        ("metadata", ColumnKind::JsonText),
    ],
};

/// 软删除同一份 SQL：立墓碑、刷新 `updatedAt`、清空展示字段。
const MARK_DELETED: &str = "UPDATE \"UnifiedComicFavorite\" \
     SET \"deleted\"=1,\"updatedAt\"=?,\"description\"='',\"cover\"='',\
     \"creator\"='',\"titleMeta\"='',\"metadata\"='' \
     WHERE \"uniqueKey\" IN (%KEYS%) AND \"deleted\"=0";

pub fn get_by_id(handle: i64, id: i64) -> Result<Option<Value>> {
    repos::get_by_id(handle, &SPEC, id)
}

pub fn get_by_key(handle: i64, unique_key: &str) -> Result<Option<Value>> {
    repos::get_by_column(handle, &SPEC, "uniqueKey", &Value::from(unique_key))
}

/// 批量按 `uniqueKey` 取行（`IN` 分块，避免 SQLite 变量上限）。
pub fn get_by_keys(handle: i64, unique_keys: &[String]) -> Result<Vec<Value>> {
    let mut records = Vec::new();
    for chunk in unique_keys.chunks(CHUNK_SIZE) {
        let statement = format!(
            "SELECT * FROM \"UnifiedComicFavorite\" WHERE \"uniqueKey\" IN ({})",
            row::in_placeholders(chunk.len())
        );
        records.extend(repos::select_models(
            handle,
            &SPEC,
            &statement,
            &repos::string_params(chunk),
        )?);
    }
    Ok(records)
}

pub fn get_all(handle: i64) -> Result<Vec<Value>> {
    repos::get_all(handle, &SPEC)
}

pub fn list_keys_by_source(handle: i64, source: &str) -> Result<Vec<String>> {
    repos::unique_keys(
        handle,
        "SELECT \"uniqueKey\" FROM \"UnifiedComicFavorite\" WHERE \"source\"=?",
        &[Value::from(source)],
    )
}

pub fn list_active(handle: i64) -> Result<Vec<Value>> {
    repos::select_models(
        handle,
        &SPEC,
        "SELECT * FROM \"UnifiedComicFavorite\" WHERE \"deleted\"=0 ORDER BY \"id\"",
        &[],
    )
}

pub fn list_active_keys(handle: i64) -> Result<Vec<String>> {
    repos::unique_keys(
        handle,
        "SELECT \"uniqueKey\" FROM \"UnifiedComicFavorite\" WHERE \"deleted\"=0",
        &[],
    )
}

pub fn count(handle: i64) -> Result<i64> {
    repos::count(
        handle,
        "SELECT COUNT(*) AS c FROM \"UnifiedComicFavorite\"",
        &[],
    )
}

pub fn put(handle: i64, record: &Value) -> Result<i64> {
    repos::put(handle, &SPEC, record)
}

pub fn put_many(handle: i64, records: &[Value]) -> Result<Vec<i64>> {
    repos::put_many(handle, &SPEC, records)
}

/// 批量软删除：按变量上限分块，整批一个事务。
pub fn mark_deleted_by_keys(handle: i64, unique_keys: &[String]) -> Result<i64> {
    if unique_keys.is_empty() {
        return Ok(0);
    }
    let stamp = row::now_millis();
    let mut changes = 0i64;
    crate::db::sql::in_transaction(handle, |conn| {
        for chunk in unique_keys.chunks(CHUNK_SIZE) {
            let statement = MARK_DELETED.replace("%KEYS%", &row::in_placeholders(chunk.len()));
            let mut params = vec![Value::from(stamp)];
            params.extend(repos::string_params(chunk));
            changes += repos::conn_execute(conn, &statement, &params)? as i64;
        }
        Ok(())
    })?;
    Ok(changes)
}

pub fn remove_by_id(handle: i64, id: i64) -> Result<u64> {
    repos::delete(handle, SPEC.table, Some("\"id\"=?"), &[Value::from(id)])
}

pub fn remove_all(handle: i64) -> Result<u64> {
    repos::delete(handle, SPEC.table, None, &[])
}
