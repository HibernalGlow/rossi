//! 阅读相关：`ComicReadPreference`（阅读模式/逐漫画覆盖项）与
//! `ComicReadChapter`（已读章节）。

use anyhow::Result;
use serde_json::Value;

use crate::db::repos;
use crate::db::row::{ColumnKind, EntitySpec};

/// `ComicReadPreference` 的表与列描述。
pub const PREFERENCE_SPEC: EntitySpec = EntitySpec {
    table: "ComicReadPreference",
    columns: &[
        ("uniqueKey", ColumnKind::Text),
        ("source", ColumnKind::Text),
        ("comicId", ColumnKind::Text),
        ("readMode", ColumnKind::Int),
        ("updatedAt", ColumnKind::Date),
        ("deleted", ColumnKind::Bool),
        ("overridesJson", ColumnKind::JsonText),
    ],
};

/// `ComicReadChapter` 的表与列描述。
pub const CHAPTER_SPEC: EntitySpec = EntitySpec {
    table: "ComicReadChapter",
    columns: &[
        ("uniqueKey", ColumnKind::Text),
        ("source", ColumnKind::Text),
        ("comicId", ColumnKind::Text),
        ("chapterId", ColumnKind::Text),
        ("chapterTitle", ColumnKind::Text),
        ("chapterOrder", ColumnKind::Int),
        ("readAt", ColumnKind::Date),
        ("updatedAt", ColumnKind::Date),
    ],
};

// ---------------------------------------------------------------------------
// 阅读偏好
// ---------------------------------------------------------------------------

pub fn preference_get_by_key(handle: i64, unique_key: &str) -> Result<Option<Value>> {
    repos::get_by_column(
        handle,
        &PREFERENCE_SPEC,
        "uniqueKey",
        &Value::from(unique_key),
    )
}

pub fn preference_get_all(handle: i64) -> Result<Vec<Value>> {
    repos::get_all(handle, &PREFERENCE_SPEC)
}

pub fn preference_list_active(handle: i64) -> Result<Vec<Value>> {
    repos::select_models(
        handle,
        &PREFERENCE_SPEC,
        "SELECT * FROM \"ComicReadPreference\" WHERE \"deleted\"=0 ORDER BY \"id\"",
        &[],
    )
}

pub fn preference_count(handle: i64) -> Result<i64> {
    repos::count(
        handle,
        "SELECT COUNT(*) AS c FROM \"ComicReadPreference\"",
        &[],
    )
}

pub fn preference_put(handle: i64, record: &Value) -> Result<i64> {
    repos::put(handle, &PREFERENCE_SPEC, record)
}

pub fn preference_put_many(handle: i64, records: &[Value]) -> Result<Vec<i64>> {
    repos::put_many(handle, &PREFERENCE_SPEC, records)
}

pub fn preference_remove_all(handle: i64) -> Result<u64> {
    repos::delete(handle, PREFERENCE_SPEC.table, None, &[])
}

// ---------------------------------------------------------------------------
// 已读章节
// ---------------------------------------------------------------------------

pub fn chapter_get_by_key(handle: i64, unique_key: &str) -> Result<Option<Value>> {
    repos::get_by_column(handle, &CHAPTER_SPEC, "uniqueKey", &Value::from(unique_key))
}

pub fn chapter_list_by_comic(handle: i64, source: &str, comic_id: &str) -> Result<Vec<Value>> {
    repos::select_models(
        handle,
        &CHAPTER_SPEC,
        "SELECT * FROM \"ComicReadChapter\" WHERE \"source\"=? AND \"comicId\"=? \
         ORDER BY \"chapterOrder\", \"id\"",
        &[Value::from(source), Value::from(comic_id)],
    )
}

pub fn chapter_get_all(handle: i64) -> Result<Vec<Value>> {
    repos::get_all(handle, &CHAPTER_SPEC)
}

pub fn chapter_count(handle: i64) -> Result<i64> {
    repos::count(
        handle,
        "SELECT COUNT(*) AS c FROM \"ComicReadChapter\"",
        &[],
    )
}

pub fn chapter_put(handle: i64, record: &Value) -> Result<i64> {
    repos::put(handle, &CHAPTER_SPEC, record)
}

pub fn chapter_put_many(handle: i64, records: &[Value]) -> Result<Vec<i64>> {
    repos::put_many(handle, &CHAPTER_SPEC, records)
}

pub fn chapter_remove_all(handle: i64) -> Result<u64> {
    repos::delete(handle, CHAPTER_SPEC.table, None, &[])
}

// ---------------------------------------------------------------------------
// 章节人为已读标记（Rossi 扩展）
// ---------------------------------------------------------------------------

/// `ComicChapterReadMark` 的表与列描述。
pub const CHAPTER_MARK_SPEC: EntitySpec = EntitySpec {
    table: "ComicChapterReadMark",
    columns: &[
        ("uniqueKey", ColumnKind::Text),
        ("source", ColumnKind::Text),
        ("comicId", ColumnKind::Text),
        ("chapterId", ColumnKind::Text),
        ("chapterOrder", ColumnKind::Int),
        ("markedRead", ColumnKind::Bool),
        ("updatedAt", ColumnKind::Date),
        ("deleted", ColumnKind::Bool),
        ("schemaVersion", ColumnKind::Int),
    ],
};

pub fn chapter_mark_get_by_key(handle: i64, unique_key: &str) -> Result<Option<Value>> {
    repos::get_by_column(
        handle,
        &CHAPTER_MARK_SPEC,
        "uniqueKey",
        &Value::from(unique_key),
    )
}

pub fn chapter_mark_list_by_comic(
    handle: i64,
    source: &str,
    comic_id: &str,
) -> Result<Vec<Value>> {
    repos::select_models(
        handle,
        &CHAPTER_MARK_SPEC,
        "SELECT * FROM \"ComicChapterReadMark\" WHERE \"source\"=? AND \"comicId\"=? \
         ORDER BY \"chapterOrder\", \"id\"",
        &[Value::from(source), Value::from(comic_id)],
    )
}

pub fn chapter_mark_get_all(handle: i64) -> Result<Vec<Value>> {
    repos::get_all(handle, &CHAPTER_MARK_SPEC)
}

pub fn chapter_mark_count(handle: i64) -> Result<i64> {
    repos::count(
        handle,
        "SELECT COUNT(*) AS c FROM \"ComicChapterReadMark\"",
        &[],
    )
}

pub fn chapter_mark_put(handle: i64, record: &Value) -> Result<i64> {
    repos::put(handle, &CHAPTER_MARK_SPEC, record)
}

pub fn chapter_mark_put_many(handle: i64, records: &[Value]) -> Result<Vec<i64>> {
    repos::put_many(handle, &CHAPTER_MARK_SPEC, records)
}

pub fn chapter_mark_remove_all(handle: i64) -> Result<u64> {
    repos::delete(handle, CHAPTER_MARK_SPEC.table, None, &[])
}
