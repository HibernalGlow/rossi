//! `DownloadTask`：下载队列任务表，以及「下载记录 + 根目录链接」的原子落库。

use anyhow::{Context, Result};
use serde_json::{Map, Value};

use crate::db::repos;
use crate::db::row::{self, ColumnKind, EntitySpec};
use crate::db::sql;

/// 表与列描述（列顺序 = INSERT 顺序）。
pub const SPEC: EntitySpec = EntitySpec {
    table: "DownloadTask",
    columns: &[
        ("isDownloading", ColumnKind::Bool),
        ("comicId", ColumnKind::Text),
        ("comicName", ColumnKind::Text),
        ("isCompleted", ColumnKind::Bool),
        ("status", ColumnKind::Text),
        ("dbTaskInfoStr", ColumnKind::JsonText),
    ],
};

/// `ComicFolderType.download.name`。
const TYPE_DOWNLOAD: &str = "download";

pub fn get_by_id(handle: i64, id: i64) -> Result<Option<Value>> {
    repos::get_by_id(handle, &SPEC, id)
}

pub fn get_all(handle: i64) -> Result<Vec<Value>> {
    repos::get_all(handle, &SPEC)
}

pub fn list_incomplete(handle: i64) -> Result<Vec<Value>> {
    repos::select_models(
        handle,
        &SPEC,
        "SELECT * FROM \"DownloadTask\" WHERE \"isCompleted\"=0 ORDER BY \"id\"",
        &[],
    )
}

pub fn list_completed(handle: i64) -> Result<Vec<Value>> {
    repos::select_models(
        handle,
        &SPEC,
        "SELECT * FROM \"DownloadTask\" WHERE \"isCompleted\"=1 ORDER BY \"id\"",
        &[],
    )
}

pub fn list_by_comic_id(handle: i64, comic_id: &str) -> Result<Vec<Value>> {
    repos::select_models(
        handle,
        &SPEC,
        "SELECT * FROM \"DownloadTask\" WHERE \"comicId\"=? ORDER BY \"id\"",
        &[Value::from(comic_id)],
    )
}

pub fn count(handle: i64) -> Result<i64> {
    repos::count(handle, "SELECT COUNT(*) AS c FROM \"DownloadTask\"", &[])
}

/// 未完成任务数（`isCompleted = 0`），下载队列长度用。
pub fn count_incomplete(handle: i64) -> Result<i64> {
    repos::count(
        handle,
        "SELECT COUNT(*) AS c FROM \"DownloadTask\" WHERE \"isCompleted\"=0",
        &[],
    )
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

pub fn remove_by_ids(handle: i64, ids: &[i64]) -> Result<u64> {
    if ids.is_empty() {
        return Ok(0);
    }
    let params = ids.iter().copied().map(Value::from).collect::<Vec<_>>();
    repos::delete(
        handle,
        SPEC.table,
        Some(&format!("\"id\" IN ({})", row::in_placeholders(ids.len()))),
        &params,
    )
}

pub fn remove_all(handle: i64) -> Result<u64> {
    repos::delete(handle, SPEC.table, None, &[])
}

/// 下载记录 + 根目录下载链接同事务提交，返回记录主键。
///
/// 下载完成时两者必须原子落库：记录写成功但链接缺失会让书架看不到这本下载，
/// 链接写成功但记录缺失则是悬空链接。链接已存在且未软删除时不动它
/// （与 `ComicLinkService.addComic` 一致）。
pub fn save_download_record_with_root_link(
    handle: i64,
    record: &Value,
    link_unique_key: &str,
    link_comic_key: &str,
    device_id: &str,
) -> Result<i64> {
    sql::in_transaction(handle, |conn| {
        let record_id = repos::conn_put(conn, &repos::downloads::SPEC, record)?;
        let updated_at = record
            .get("updatedAt")
            .map(|value| row::to_db_value(value, ColumnKind::Date))
            .transpose()?
            .and_then(|value| value.as_i64())
            .unwrap_or_else(row::now_millis);

        let existing = repos::conn_rows(
            conn,
            "SELECT * FROM \"ComicLink\" WHERE \"uniqueKey\"=? LIMIT 1",
            &[Value::from(link_unique_key)],
        )?
        .into_iter()
        .next();

        match existing {
            None => {
                let mut version = Map::new();
                version.insert(device_id.to_string(), Value::from(1));
                repos::conn_execute(
                    conn,
                    &repos::links::SPEC.insert_sql(),
                    &[
                        Value::from(link_unique_key),
                        Value::from(TYPE_DOWNLOAD),
                        Value::Object(version),
                        Value::Null,
                        Value::from(updated_at),
                        Value::from(updated_at),
                        Value::from(link_comic_key),
                        Value::Null,
                    ],
                )
                .context("insert download shelf root link")?;
            }
            Some(mut link) => {
                if link.get("deletedAt").is_some_and(|value| !value.is_null()) {
                    link.insert("deletedAt".to_string(), Value::Null);
                    link.insert("createdAt".to_string(), Value::from(updated_at));
                    link.insert("updatedAt".to_string(), Value::from(updated_at));
                    let vector =
                        repos::bump_version_vector(link.get("versionVectorJson"), device_id);
                    link.insert("versionVectorJson".to_string(), Value::from(vector));
                    repos::conn_put(conn, &repos::links::SPEC, &Value::Object(link))?;
                }
            }
        }
        Ok(record_id)
    })
}
