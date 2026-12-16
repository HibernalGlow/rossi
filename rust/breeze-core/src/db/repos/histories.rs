//! `UnifiedComicHistory`：统一阅读历史表（软删除即同步墓碑）。

use anyhow::Result;
use serde_json::Value;

use crate::db::repos::{self, CHUNK_SIZE};
use crate::db::row::{self, ColumnKind, EntitySpec};

/// 表与列描述（列顺序 = INSERT 顺序）。
pub const SPEC: EntitySpec = EntitySpec {
    table: "UnifiedComicHistory",
    columns: &[
        ("uniqueKey", ColumnKind::Text),
        ("source", ColumnKind::Text),
        ("comicId", ColumnKind::Text),
        ("title", ColumnKind::Text),
        ("description", ColumnKind::Text),
        ("chapterId", ColumnKind::Text),
        ("chapterTitle", ColumnKind::Text),
        ("chapterOrder", ColumnKind::Int),
        ("pageIndex", ColumnKind::Int),
        ("lastReadAt", ColumnKind::Date),
        ("deleted", ColumnKind::Bool),
        ("schemaVersion", ColumnKind::Int),
        ("createdAt", ColumnKind::Date),
        ("updatedAt", ColumnKind::Date),
        ("cover", ColumnKind::JsonText),
        ("creator", ColumnKind::JsonText),
        ("titleMeta", ColumnKind::JsonText),
        ("metadata", ColumnKind::JsonText),
    ],
};

/// 软删除同一份 SQL：刷新 `updatedAt`/`lastReadAt`，清空展示字段。
///
/// 章节定位字段（`chapterId`/`chapterOrder`）保留，避免删除后仍从旧入口
/// 打开阅读器时行为变化。
const MARK_DELETED: &str = "UPDATE \"UnifiedComicHistory\" \
     SET \"deleted\"=1,\"updatedAt\"=?,\"lastReadAt\"=?,\"description\"='',\
     \"cover\"='',\"creator\"='',\"titleMeta\"='',\"metadata\"='' \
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
            "SELECT * FROM \"UnifiedComicHistory\" WHERE \"uniqueKey\" IN ({})",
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
        "SELECT \"uniqueKey\" FROM \"UnifiedComicHistory\" WHERE \"source\"=?",
        &[Value::from(source)],
    )
}

/// 未软删除的历史，按 `updatedAt` 排序；`limit` 为空时不加 `LIMIT`。
pub fn list_active(
    handle: i64,
    ascending: bool,
    limit: Option<i64>,
    offset: Option<i64>,
) -> Result<Vec<Value>> {
    let direction = if ascending { "ASC" } else { "DESC" };
    let base = format!(
        "SELECT * FROM \"UnifiedComicHistory\" WHERE \"deleted\"=0 \
         ORDER BY \"updatedAt\" {direction}, \"id\" {direction}"
    );
    match limit {
        Some(limit) => repos::select_models(
            handle,
            &SPEC,
            &format!("{base} LIMIT ? OFFSET ?"),
            &[Value::from(limit), Value::from(offset.unwrap_or(0))],
        ),
        None => repos::select_models(handle, &SPEC, &base, &[]),
    }
}

pub fn count(handle: i64) -> Result<i64> {
    repos::count(
        handle,
        "SELECT COUNT(*) AS c FROM \"UnifiedComicHistory\"",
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
            let mut params = vec![Value::from(stamp), Value::from(stamp)];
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
