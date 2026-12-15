//! `ComicLink`：把漫画挂进收藏/历史/下载文件夹。

use anyhow::Result;
use serde_json::{Map, Value};

use crate::db::repos;
use crate::db::row::{self, ColumnKind, EntitySpec};

/// 表与列描述（列顺序 = INSERT 顺序）。
pub const SPEC: EntitySpec = EntitySpec {
    table: "ComicLink",
    columns: &[
        ("uniqueKey", ColumnKind::Text),
        ("typeData", ColumnKind::Text),
        ("versionVectorJson", ColumnKind::JsonText),
        ("deletedAt", ColumnKind::Int),
        ("createdAt", ColumnKind::Int),
        ("updatedAt", ColumnKind::Int),
        ("comicUniqueKey", ColumnKind::Text),
        ("folderSyncId", ColumnKind::Text),
    ],
};

/// `ComicFolderType` 的名称，与 Dart 枚举 `.name` 一致。
const TYPE_FAVORITE: &str = "favorite";
const TYPE_DOWNLOAD: &str = "download";

fn direction(ascending: bool) -> &'static str {
    if ascending { "ASC" } else { "DESC" }
}

/// 根目录判定：`folderSyncId` 为 NULL 或空串。
fn root_clause(column: &str) -> String {
    format!("({q} IS NULL OR {q}='')", q = row::quote(column))
}

/// 这些来源筛选会被 `TRIM` 后按 `IN` 参与过滤，空串先丢掉。
fn cleaned_sources(sources: &[String]) -> Vec<String> {
    sources
        .iter()
        .map(|source| source.trim())
        .filter(|source| !source.is_empty())
        .map(str::to_owned)
        .collect()
}

fn source_clause(sources: &[String]) -> String {
    if sources.is_empty() {
        String::new()
    } else {
        format!(
            " AND TRIM(m.\"source\") IN ({})",
            row::in_placeholders(sources.len())
        )
    }
}

/// 书架/文件夹计数关联的漫画本体表（只有收藏与下载有）。
fn comic_table(type_data: &str) -> Option<&'static str> {
    match type_data {
        TYPE_FAVORITE => Some("\"UnifiedComicFavorite\""),
        TYPE_DOWNLOAD => Some("\"UnifiedComicDownload\""),
        _ => None,
    }
}

pub fn get_by_id(handle: i64, id: i64) -> Result<Option<Value>> {
    repos::get_by_id(handle, &SPEC, id)
}

pub fn get_by_unique_key(handle: i64, unique_key: &str) -> Result<Option<Value>> {
    repos::get_by_column(handle, &SPEC, "uniqueKey", &Value::from(unique_key))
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
            "SELECT * FROM \"ComicLink\" WHERE \"typeData\"=? \
             ORDER BY \"createdAt\" {dir}, \"id\" {dir}"
        ),
        &[Value::from(type_data)],
    )
}

pub fn list_by_folder(
    handle: i64,
    folder_sync_id: Option<&str>,
    type_data: &str,
    ascending: bool,
) -> Result<Vec<Value>> {
    let dir = direction(ascending);
    match folder_sync_id.filter(|value| !value.is_empty()) {
        Some(folder) => repos::select_models(
            handle,
            &SPEC,
            &format!(
                "SELECT * FROM \"ComicLink\" WHERE \"typeData\"=? AND \"folderSyncId\"=? \
                 ORDER BY \"createdAt\" {dir}, \"id\" {dir}"
            ),
            &[Value::from(type_data), Value::from(folder)],
        ),
        None => repos::select_models(
            handle,
            &SPEC,
            &format!(
                "SELECT * FROM \"ComicLink\" WHERE \"typeData\"=? AND {} \
                 ORDER BY \"createdAt\" {dir}, \"id\" {dir}",
                root_clause("folderSyncId")
            ),
            &[Value::from(type_data)],
        ),
    }
}

/// 某类型下全部未软删除的链接，按 `createdAt` 排序。
pub fn list_active_by_type(handle: i64, type_data: &str, ascending: bool) -> Result<Vec<Value>> {
    let dir = direction(ascending);
    repos::select_models(
        handle,
        &SPEC,
        &format!(
            "SELECT * FROM \"ComicLink\" WHERE \"typeData\"=? AND \"deletedAt\" IS NULL \
             ORDER BY \"createdAt\" {dir}, \"id\" {dir}"
        ),
        &[Value::from(type_data)],
    )
}

/// 某路径下未软删除的链接，按 `createdAt` 排序。
pub fn list_active_by_folder(
    handle: i64,
    folder_sync_id: Option<&str>,
    type_data: &str,
    ascending: bool,
) -> Result<Vec<Value>> {
    let dir = direction(ascending);
    match folder_sync_id.filter(|value| !value.is_empty()) {
        Some(folder) => repos::select_models(
            handle,
            &SPEC,
            &format!(
                "SELECT * FROM \"ComicLink\" WHERE \"typeData\"=? AND \"deletedAt\" IS NULL \
                 AND \"folderSyncId\"=? ORDER BY \"createdAt\" {dir}, \"id\" {dir}"
            ),
            &[Value::from(type_data), Value::from(folder)],
        ),
        None => repos::select_models(
            handle,
            &SPEC,
            &format!(
                "SELECT * FROM \"ComicLink\" WHERE \"typeData\"=? AND \"deletedAt\" IS NULL \
                 AND {} ORDER BY \"createdAt\" {dir}, \"id\" {dir}",
                root_clause("folderSyncId")
            ),
            &[Value::from(type_data)],
        ),
    }
}

/// 书架分页查询：按目录与排序取一页未软删除的链接。
///
/// `all_folders` 为 true 时不限制目录（搜索）；否则 `folder_sync_id` 为空
/// 表示根目录。`vd`/`va` 按观看时间排序（LEFT JOIN 历史表，未观看的条目恒在
/// 已观看之后）。按漫画本身的收藏/下载时间和记录 ID 排序，移动或解散目录不改变顺序。
pub fn list_shelf_links(
    handle: i64,
    type_data: &str,
    folder_sync_id: Option<&str>,
    all_folders: bool,
    sort: &str,
    offset: i64,
    limit: i64,
) -> Result<Vec<Value>> {
    let dir = if sort == "da" || sort == "va" {
        "ASC"
    } else {
        "DESC"
    };
    let by_view_time = sort == "vd" || sort == "va";
    let mut where_sql = String::from("l.\"typeData\"=? AND l.\"deletedAt\" IS NULL");
    let mut params = vec![Value::from(type_data)];
    if !all_folders {
        match folder_sync_id.filter(|value| !value.is_empty()) {
            Some(folder) => {
                where_sql.push_str(" AND l.\"folderSyncId\"=?");
                params.push(Value::from(folder));
            }
            None => {
                where_sql.push_str(" AND (l.\"folderSyncId\" IS NULL OR l.\"folderSyncId\"='')")
            }
        }
    }
    let mut joins = String::new();
    // 目录关联会在移动、复制或解散时重建。关联时间仍供自动封面使用，
    // 书架排序和同毫秒内的次序则取自漫画本体。失效链接保留原有分页语义。
    let item_order = if let Some(table) = comic_table(type_data) {
        joins.push_str(&format!(
            " LEFT JOIN {table} AS m ON m.\"uniqueKey\"=l.\"comicUniqueKey\""
        ));
        let time = if type_data == TYPE_DOWNLOAD {
            "downloadedAt"
        } else {
            "createdAt"
        };
        format!(
            "COALESCE(m.\"{time}\", l.\"createdAt\") {dir}, COALESCE(m.\"id\", l.\"id\") {dir}, l.\"id\" {dir}"
        )
    } else {
        format!("l.\"createdAt\" {dir}, l.\"id\" {dir}")
    };
    let order = if by_view_time {
        joins.push_str(
            " LEFT JOIN \"UnifiedComicHistory\" AS h \
             ON h.\"uniqueKey\"=l.\"comicUniqueKey\" AND h.\"deleted\"=0",
        );
        format!("(h.\"lastReadAt\" IS NULL) ASC, h.\"lastReadAt\" {dir}, {item_order}")
    } else {
        item_order
    };
    params.push(Value::from(limit));
    params.push(Value::from(offset));
    repos::select_models(
        handle,
        &SPEC,
        &format!(
            "SELECT l.* FROM \"ComicLink\" AS l{joins} WHERE {where_sql} \
             ORDER BY {order} LIMIT ? OFFSET ?"
        ),
        &params,
    )
}

/// 各文件夹下未软删除链接数，键为文件夹 `syncId`（空串表示根目录）。
///
/// 收藏/下载会关联漫画本体表并跳过已软删除的记录，避免详情模式的「N 本」
/// 把列表里看不到的条目也算进去。
pub fn count_active_by_folder(
    handle: i64,
    type_data: &str,
    sources: &[String],
) -> Result<Map<String, Value>> {
    let cleaned = cleaned_sources(sources);
    let rows = match comic_table(type_data) {
        None => repos::rows(
            handle,
            "SELECT \"folderSyncId\", COUNT(*) AS c FROM \"ComicLink\" \
             WHERE \"typeData\"=? AND \"deletedAt\" IS NULL GROUP BY \"folderSyncId\"",
            &[Value::from(type_data)],
        )?,
        Some(table) => {
            let statement = format!(
                "SELECT l.\"folderSyncId\", COUNT(*) AS c FROM \"ComicLink\" AS l \
                 JOIN {table} AS m ON m.\"uniqueKey\"=l.\"comicUniqueKey\" AND m.\"deleted\"=0 \
                 WHERE l.\"typeData\"=? AND l.\"deletedAt\" IS NULL{} \
                 GROUP BY l.\"folderSyncId\"",
                source_clause(&cleaned)
            );
            let mut params = vec![Value::from(type_data)];
            params.extend(repos::string_params(&cleaned));
            repos::rows(handle, &statement, &params)?
        }
    };
    let mut counts = Map::new();
    for row in rows {
        let key = repos::column_text(&row, "folderSyncId");
        let value = row.get("c").and_then(Value::as_i64).unwrap_or(0);
        counts.insert(key, Value::from(value));
    }
    Ok(counts)
}

/// 每个文件夹下最新加入的未删除漫画链接，用于文件夹自动封面。
///
/// 返回 `folderSyncId -> comicUniqueKey`。按链接加入时间和 ID 倒序选择封面，
/// 与书架按漫画收藏或下载时间的排序相互独立。
pub fn latest_comic_key_by_folder(
    handle: i64,
    type_data: &str,
    sources: &[String],
) -> Result<Map<String, Value>> {
    let Some(table) = comic_table(type_data) else {
        return Ok(Map::new());
    };
    let cleaned = cleaned_sources(sources);
    let statement = format!(
        "SELECT \"folderSyncId\", \"comicUniqueKey\" FROM (\
         SELECT l.\"folderSyncId\" AS \"folderSyncId\", \
         l.\"comicUniqueKey\" AS \"comicUniqueKey\", \
         ROW_NUMBER() OVER (PARTITION BY l.\"folderSyncId\" \
         ORDER BY l.\"createdAt\" DESC, l.\"id\" DESC) AS \"rn\" \
         FROM \"ComicLink\" AS l \
         JOIN {table} AS m ON m.\"uniqueKey\"=l.\"comicUniqueKey\" AND m.\"deleted\"=0 \
         WHERE l.\"typeData\"=? AND l.\"deletedAt\" IS NULL \
         AND l.\"folderSyncId\" IS NOT NULL AND l.\"folderSyncId\"!=''{}\
         ) WHERE \"rn\"=1",
        source_clause(&cleaned)
    );
    let mut params = vec![Value::from(type_data)];
    params.extend(repos::string_params(&cleaned));
    let mut latest = Map::new();
    for row in repos::rows(handle, &statement, &params)? {
        let folder = repos::column_text(&row, "folderSyncId");
        let comic = repos::column_text(&row, "comicUniqueKey");
        if !folder.is_empty() && !comic.is_empty() {
            latest.insert(folder, Value::from(comic));
        }
    }
    Ok(latest)
}

/// 漫画在某类型下未软删除的全部链接（含根目录）。
pub fn list_active_by_comic(
    handle: i64,
    comic_unique_key: &str,
    type_data: &str,
) -> Result<Vec<Value>> {
    repos::select_models(
        handle,
        &SPEC,
        "SELECT * FROM \"ComicLink\" WHERE \"typeData\"=? AND \"deletedAt\" IS NULL \
         AND \"comicUniqueKey\"=? ORDER BY \"createdAt\" ASC, \"id\" ASC",
        &[Value::from(type_data), Value::from(comic_unique_key)],
    )
}

pub fn list_by_comic(
    handle: i64,
    comic_unique_key: &str,
    type_data: Option<&str>,
) -> Result<Vec<Value>> {
    match type_data {
        None => repos::select_models(
            handle,
            &SPEC,
            "SELECT * FROM \"ComicLink\" WHERE \"comicUniqueKey\"=?",
            &[Value::from(comic_unique_key)],
        ),
        Some(type_data) => repos::select_models(
            handle,
            &SPEC,
            "SELECT * FROM \"ComicLink\" WHERE \"comicUniqueKey\"=? AND \"typeData\"=?",
            &[Value::from(comic_unique_key), Value::from(type_data)],
        ),
    }
}

pub fn list_by_folder_sync_ids(
    handle: i64,
    sync_ids: &[String],
    type_data: Option<&str>,
) -> Result<Vec<Value>> {
    if sync_ids.is_empty() {
        return Ok(Vec::new());
    }
    let marks = row::in_placeholders(sync_ids.len());
    let mut params = repos::string_params(sync_ids);
    let statement = match type_data {
        None => format!("SELECT * FROM \"ComicLink\" WHERE \"folderSyncId\" IN ({marks})"),
        Some(value) => {
            params.push(Value::from(value));
            format!(
                "SELECT * FROM \"ComicLink\" WHERE \"folderSyncId\" IN ({marks}) AND \"typeData\"=?"
            )
        }
    };
    repos::select_models(handle, &SPEC, &statement, &params)
}

pub fn count(handle: i64) -> Result<i64> {
    repos::count(handle, "SELECT COUNT(*) AS c FROM \"ComicLink\"", &[])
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
