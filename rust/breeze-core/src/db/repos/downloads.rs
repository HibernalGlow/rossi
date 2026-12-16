//! `UnifiedComicDownload`：统一下载记录表（下载入口/阅读器/备份共用）。

use anyhow::Result;
use serde_json::{Map, Value};

use crate::db::repos::{self, CHUNK_SIZE};
use crate::db::row::{self, ColumnKind, EntitySpec};

/// 表与列描述（列顺序 = INSERT 顺序）。
pub const SPEC: EntitySpec = EntitySpec {
    table: "UnifiedComicDownload",
    columns: &[
        ("uniqueKey", ColumnKind::Text),
        ("source", ColumnKind::Text),
        ("comicId", ColumnKind::Text),
        ("title", ColumnKind::Text),
        ("description", ColumnKind::Text),
        ("storageRoot", ColumnKind::Text),
        ("createdAt", ColumnKind::Date),
        ("updatedAt", ColumnKind::Date),
        ("downloadedAt", ColumnKind::Date),
        ("deleted", ColumnKind::Bool),
        ("schemaVersion", ColumnKind::Int),
        ("totalViews", ColumnKind::Int),
        ("totalLikes", ColumnKind::Int),
        ("totalComments", ColumnKind::Int),
        ("isFavourite", ColumnKind::Bool),
        ("isLiked", ColumnKind::Bool),
        ("allowComment", ColumnKind::Bool),
        ("allowLike", ColumnKind::Bool),
        ("allowFavorite", ColumnKind::Bool),
        ("allowDownload", ColumnKind::Bool),
        ("cover", ColumnKind::JsonText),
        ("creator", ColumnKind::JsonText),
        ("titleMeta", ColumnKind::JsonText),
        ("metadata", ColumnKind::JsonText),
        ("chapters", ColumnKind::JsonText),
        ("detailJson", ColumnKind::JsonText),
        ("titleOverride", ColumnKind::Text),
        ("coverOverride", ColumnKind::JsonText),
    ],
};

/// 书架轻量投影：不读 `chapters`/`detailJson`（章节含全部图片信息，量很大）。
pub const SHELF_COLUMNS: &str = "\"id\",\"uniqueKey\",\"source\",\"comicId\",\"title\",\
     \"description\",\"cover\",\"creator\",\"titleMeta\",\"metadata\",\
     \"totalViews\",\"totalLikes\",\"totalComments\",\"storageRoot\",\
     \"createdAt\",\"updatedAt\",\"downloadedAt\",\"deleted\",\
     \"schemaVersion\",\"titleOverride\",\"coverOverride\"";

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
            "SELECT * FROM \"UnifiedComicDownload\" WHERE \"uniqueKey\" IN ({})",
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

/// 只取 `chapters`（阅读器 worker 用，大字段分开取可少一半 JSON 往返）。
pub fn get_chapters_json(handle: i64, unique_key: &str) -> Result<Option<String>> {
    Ok(repos::rows(
        handle,
        "SELECT \"chapters\" FROM \"UnifiedComicDownload\" WHERE \"uniqueKey\"=? LIMIT 1",
        &[Value::from(unique_key)],
    )?
    .first()
    .map(|row| repos::column_text(row, "chapters")))
}

/// 只取 `detailJson`（`chapters` 无图片时兜底，或历史页解析 ComicInfo）。
pub fn get_detail_json(handle: i64, unique_key: &str) -> Result<Option<String>> {
    Ok(repos::rows(
        handle,
        "SELECT \"detailJson\" FROM \"UnifiedComicDownload\" WHERE \"uniqueKey\"=? LIMIT 1",
        &[Value::from(unique_key)],
    )?
    .first()
    .map(|row| repos::column_text(row, "detailJson")))
}

/// 一次取回 `chapters`/`detailJson` 两个大字段，返回
/// `{"chapters": "...", "detailJson": "..."}`；未命中返回 `None`。
pub fn get_chapter_payload(handle: i64, unique_key: &str) -> Result<Option<String>> {
    let rows = repos::rows(
        handle,
        "SELECT \"chapters\",\"detailJson\" FROM \"UnifiedComicDownload\" \
         WHERE \"uniqueKey\"=? LIMIT 1",
        &[Value::from(unique_key)],
    )?;
    let Some(row) = rows.first() else {
        return Ok(None);
    };
    let mut payload = Map::new();
    payload.insert(
        "chapters".to_string(),
        Value::from(repos::column_text(row, "chapters")),
    );
    payload.insert(
        "detailJson".to_string(),
        Value::from(repos::column_text(row, "detailJson")),
    );
    Ok(Some(repos::object_json(payload)))
}

/// 书架轻量行：不读 `chapters`/`detailJson`。
pub fn get_shelf_by_keys(handle: i64, unique_keys: &[String]) -> Result<Vec<Value>> {
    let mut records = Vec::new();
    for chunk in unique_keys.chunks(CHUNK_SIZE) {
        let statement = format!(
            "SELECT {SHELF_COLUMNS} FROM \"UnifiedComicDownload\" \
             WHERE \"uniqueKey\" IN ({})",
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

/// 按 `comicId` 取第一条下载记录（来源不一致时的兜底查找）。
pub fn get_first_by_comic_id(handle: i64, comic_id: &str) -> Result<Option<Value>> {
    repos::select_model(
        handle,
        &SPEC,
        "SELECT * FROM \"UnifiedComicDownload\" WHERE \"comicId\"=? ORDER BY \"id\" LIMIT 1",
        &[Value::from(comic_id)],
    )
}

/// 图片读取只核对当前下载的路径，不读取整本的元数据。
pub fn get_active_storage_root(handle: i64, unique_key: &str) -> Result<Option<String>> {
    Ok(repos::rows(
        handle,
        "SELECT \"storageRoot\" FROM \"UnifiedComicDownload\" \
         WHERE \"uniqueKey\"=? AND \"deleted\"=0 LIMIT 1",
        &[Value::from(unique_key)],
    )?
    .first()
    .map(|row| repos::column_text(row, "storageRoot")))
}

/// 列出所有仍有未删除下载记录的来源标识（包含 Ptilo 等外部来源）。
pub fn list_active_sources(handle: i64) -> Result<Vec<String>> {
    let rows = repos::rows(
        handle,
        "SELECT DISTINCT \"source\" FROM \"UnifiedComicDownload\" \
         WHERE \"deleted\"=0 AND \"source\"!=''",
        &[],
    )?;
    Ok(rows
        .iter()
        .map(|row| repos::column_text(row, "source").trim().to_string())
        .filter(|source| !source.is_empty())
        .collect())
}

pub fn get_all(handle: i64) -> Result<Vec<Value>> {
    repos::get_all(handle, &SPEC)
}

pub fn list_keys_by_source(handle: i64, source: &str) -> Result<Vec<String>> {
    repos::unique_keys(
        handle,
        "SELECT \"uniqueKey\" FROM \"UnifiedComicDownload\" WHERE \"source\"=?",
        &[Value::from(source)],
    )
}

pub fn list_active(handle: i64) -> Result<Vec<Value>> {
    repos::select_models(
        handle,
        &SPEC,
        "SELECT * FROM \"UnifiedComicDownload\" WHERE \"deleted\"=0 ORDER BY \"id\"",
        &[],
    )
}

pub fn count(handle: i64) -> Result<i64> {
    repos::count(
        handle,
        "SELECT COUNT(*) AS c FROM \"UnifiedComicDownload\"",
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

pub fn remove_all(handle: i64) -> Result<u64> {
    repos::delete(handle, SPEC.table, None, &[])
}
