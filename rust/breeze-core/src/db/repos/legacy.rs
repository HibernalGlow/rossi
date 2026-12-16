//! 旧 Bika / 禁漫表：只用于 v1→v2 迁移与数据备份恢复，不再参与新业务。
//!
//! 备份 JSON 是模型形态（日期 ISO、列表数组、布尔 bool），恢复时按
//! [`LEGACY_COLUMNS`] 白名单生成 INSERT：只写备份里确实存在的列，
//! 缺失列交给 SQL DEFAULT；`id` 一律丢弃，由 SQLite 重新分配。

use anyhow::{Result, bail};
use serde_json::{Map, Value};

use crate::db::repos;
use crate::db::row::{self, ColumnKind, EntitySpec};
use crate::db::sql;

/// `BikaComicHistory` 表与列描述。
pub const BIKA_HISTORY: EntitySpec = EntitySpec {
    table: "BikaComicHistory",
    columns: &[
        ("updatedAt", ColumnKind::Date),
        ("thumbOriginalName", ColumnKind::Text),
        ("thumbPath", ColumnKind::Text),
        ("thumbFileServer", ColumnKind::Text),
        ("author", ColumnKind::Text),
        ("description", ColumnKind::Text),
        ("chineseTeam", ColumnKind::Text),
        ("createdAt", ColumnKind::Date),
        ("finished", ColumnKind::Bool),
        ("categories", ColumnKind::StringList),
        ("title", ColumnKind::Text),
        ("tags", ColumnKind::StringList),
        ("comicId", ColumnKind::Text),
        ("likesCount", ColumnKind::Int),
        ("history", ColumnKind::Date),
        ("creatorId", ColumnKind::Text),
        ("creatorGender", ColumnKind::Text),
        ("creatorName", ColumnKind::Text),
        ("creatorVerified", ColumnKind::Bool),
        ("creatorExp", ColumnKind::Int),
        ("creatorLevel", ColumnKind::Int),
        ("creatorCharacters", ColumnKind::StringList),
        ("creatorRole", ColumnKind::Text),
        ("creatorTitle", ColumnKind::Text),
        ("creatorAvatarOriginalName", ColumnKind::Text),
        ("creatorAvatarPath", ColumnKind::Text),
        ("creatorAvatarFileServer", ColumnKind::Text),
        ("creatorSlogan", ColumnKind::Text),
        ("pagesCount", ColumnKind::Int),
        ("epsCount", ColumnKind::Int),
        ("allowDownload", ColumnKind::Bool),
        ("allowComment", ColumnKind::Bool),
        ("totalLikes", ColumnKind::Int),
        ("totalViews", ColumnKind::Int),
        ("totalComments", ColumnKind::Int),
        ("viewsCount", ColumnKind::Int),
        ("commentsCount", ColumnKind::Int),
        ("isFavourite", ColumnKind::Bool),
        ("isLiked", ColumnKind::Bool),
        ("order", ColumnKind::Int),
        ("epPageCount", ColumnKind::Int),
        ("epTitle", ColumnKind::Text),
        ("creatorCharactersString", ColumnKind::Text),
        ("categoriesString", ColumnKind::Text),
        ("tagsString", ColumnKind::Text),
        ("deleted", ColumnKind::Bool),
        ("epId", ColumnKind::Text),
    ],
};

/// `BikaComicDownload` 表与列描述。
pub const BIKA_DOWNLOAD: EntitySpec = EntitySpec {
    table: "BikaComicDownload",
    columns: &[
        ("comicId", ColumnKind::Text),
        ("creatorId", ColumnKind::Text),
        ("creatorGender", ColumnKind::Text),
        ("creatorName", ColumnKind::Text),
        ("creatorVerified", ColumnKind::Bool),
        ("creatorExp", ColumnKind::Int),
        ("creatorLevel", ColumnKind::Int),
        ("creatorCharacters", ColumnKind::StringList),
        ("creatorCharactersString", ColumnKind::Text),
        ("creatorRole", ColumnKind::Text),
        ("creatorTitle", ColumnKind::Text),
        ("creatorAvatarOriginalName", ColumnKind::Text),
        ("creatorAvatarPath", ColumnKind::Text),
        ("creatorAvatarFileServer", ColumnKind::Text),
        ("creatorSlogan", ColumnKind::Text),
        ("title", ColumnKind::Text),
        ("description", ColumnKind::Text),
        ("thumbOriginalName", ColumnKind::Text),
        ("thumbPath", ColumnKind::Text),
        ("thumbFileServer", ColumnKind::Text),
        ("author", ColumnKind::Text),
        ("chineseTeam", ColumnKind::Text),
        ("categories", ColumnKind::StringList),
        ("categoriesString", ColumnKind::Text),
        ("tags", ColumnKind::StringList),
        ("tagsString", ColumnKind::Text),
        ("pagesCount", ColumnKind::Int),
        ("epsCount", ColumnKind::Int),
        ("finished", ColumnKind::Bool),
        ("updatedAt", ColumnKind::Date),
        ("createdAt", ColumnKind::Date),
        ("allowDownload", ColumnKind::Bool),
        ("allowComment", ColumnKind::Bool),
        ("totalLikes", ColumnKind::Int),
        ("totalViews", ColumnKind::Int),
        ("totalComments", ColumnKind::Int),
        ("viewsCount", ColumnKind::Int),
        ("likesCount", ColumnKind::Int),
        ("commentsCount", ColumnKind::Int),
        ("isFavourite", ColumnKind::Bool),
        ("isLiked", ColumnKind::Bool),
        ("comicInfoAll", ColumnKind::Text),
        ("epsTitle", ColumnKind::StringList),
        ("downloadTime", ColumnKind::Date),
    ],
};

/// `JmFavorite` 表与列描述。
pub const JM_FAVORITE: EntitySpec = EntitySpec {
    table: "JmFavorite",
    columns: &[
        ("comicId", ColumnKind::Text),
        ("name", ColumnKind::Text),
        ("description", ColumnKind::Text),
        ("totalViews", ColumnKind::Text),
        ("likes", ColumnKind::Text),
        ("seriesId", ColumnKind::Text),
        ("commentTotal", ColumnKind::Text),
        ("author", ColumnKind::StringList),
        ("tags", ColumnKind::StringList),
        ("works", ColumnKind::StringList),
        ("actors", ColumnKind::StringList),
        ("liked", ColumnKind::Bool),
        ("isFavorite", ColumnKind::Bool),
        ("isAids", ColumnKind::Bool),
        ("price", ColumnKind::Text),
        ("purchased", ColumnKind::Text),
        ("addtime", ColumnKind::Text),
        ("deleted", ColumnKind::Bool),
        ("history", ColumnKind::Date),
    ],
};

/// `JmHistory` 表与列描述。
pub const JM_HISTORY: EntitySpec = EntitySpec {
    table: "JmHistory",
    columns: &[
        ("comicId", ColumnKind::Text),
        ("name", ColumnKind::Text),
        ("description", ColumnKind::Text),
        ("totalViews", ColumnKind::Text),
        ("likes", ColumnKind::Text),
        ("seriesId", ColumnKind::Text),
        ("commentTotal", ColumnKind::Text),
        ("author", ColumnKind::StringList),
        ("tags", ColumnKind::StringList),
        ("works", ColumnKind::StringList),
        ("actors", ColumnKind::StringList),
        ("liked", ColumnKind::Bool),
        ("isFavorite", ColumnKind::Bool),
        ("isAids", ColumnKind::Bool),
        ("price", ColumnKind::Text),
        ("purchased", ColumnKind::Text),
        ("addtime", ColumnKind::Text),
        ("order", ColumnKind::Int),
        ("epTitle", ColumnKind::Text),
        ("epPageCount", ColumnKind::Int),
        ("epId", ColumnKind::Text),
        ("deleted", ColumnKind::Bool),
        ("history", ColumnKind::Date),
    ],
};

/// `JmDownload` 表与列描述。
pub const JM_DOWNLOAD: EntitySpec = EntitySpec {
    table: "JmDownload",
    columns: &[
        ("comicId", ColumnKind::Text),
        ("name", ColumnKind::Text),
        ("addtime", ColumnKind::Text),
        ("description", ColumnKind::Text),
        ("totalViews", ColumnKind::Text),
        ("likes", ColumnKind::Text),
        ("seriesId", ColumnKind::Text),
        ("commentTotal", ColumnKind::Text),
        ("author", ColumnKind::StringList),
        ("tags", ColumnKind::StringList),
        ("works", ColumnKind::StringList),
        ("actors", ColumnKind::StringList),
        ("liked", ColumnKind::Bool),
        ("isFavorite", ColumnKind::Bool),
        ("isAids", ColumnKind::Bool),
        ("price", ColumnKind::Text),
        ("purchased", ColumnKind::Text),
        ("allInfo", ColumnKind::Text),
        ("epsIds", ColumnKind::StringList),
        ("downloadTime", ColumnKind::Date),
    ],
};

/// 旧 ObjectBox 表 → 当前 SQLite 列白名单（一次性迁移用）。
pub const LEGACY_COLUMNS: &[(&str, &[&str])] = &[
    (
        BIKA_HISTORY.table,
        &[
            "id",
            "updatedAt",
            "thumbOriginalName",
            "thumbPath",
            "thumbFileServer",
            "author",
            "description",
            "chineseTeam",
            "createdAt",
            "finished",
            "categories",
            "title",
            "tags",
            "comicId",
            "likesCount",
            "history",
            "creatorId",
            "creatorGender",
            "creatorName",
            "creatorVerified",
            "creatorExp",
            "creatorLevel",
            "creatorCharacters",
            "creatorRole",
            "creatorTitle",
            "creatorAvatarOriginalName",
            "creatorAvatarPath",
            "creatorAvatarFileServer",
            "creatorSlogan",
            "pagesCount",
            "epsCount",
            "allowDownload",
            "allowComment",
            "totalLikes",
            "totalViews",
            "totalComments",
            "viewsCount",
            "commentsCount",
            "isFavourite",
            "isLiked",
            "order",
            "epPageCount",
            "epTitle",
            "creatorCharactersString",
            "categoriesString",
            "tagsString",
            "deleted",
            "epId",
        ],
    ),
    (
        BIKA_DOWNLOAD.table,
        &[
            "id",
            "comicId",
            "creatorId",
            "creatorGender",
            "creatorName",
            "creatorVerified",
            "creatorExp",
            "creatorLevel",
            "creatorCharacters",
            "creatorCharactersString",
            "creatorRole",
            "creatorTitle",
            "creatorAvatarOriginalName",
            "creatorAvatarPath",
            "creatorAvatarFileServer",
            "creatorSlogan",
            "title",
            "description",
            "thumbOriginalName",
            "thumbPath",
            "thumbFileServer",
            "author",
            "chineseTeam",
            "categories",
            "categoriesString",
            "tags",
            "tagsString",
            "pagesCount",
            "epsCount",
            "finished",
            "updatedAt",
            "createdAt",
            "allowDownload",
            "allowComment",
            "totalLikes",
            "totalViews",
            "totalComments",
            "viewsCount",
            "likesCount",
            "commentsCount",
            "isFavourite",
            "isLiked",
            "comicInfoAll",
            "epsTitle",
            "downloadTime",
        ],
    ),
    (
        JM_FAVORITE.table,
        &[
            "id",
            "comicId",
            "name",
            "description",
            "totalViews",
            "likes",
            "seriesId",
            "commentTotal",
            "author",
            "tags",
            "works",
            "actors",
            "liked",
            "isFavorite",
            "isAids",
            "price",
            "purchased",
            "addtime",
            "deleted",
            "history",
        ],
    ),
    (
        JM_HISTORY.table,
        &[
            "id",
            "comicId",
            "name",
            "description",
            "totalViews",
            "likes",
            "seriesId",
            "commentTotal",
            "author",
            "tags",
            "works",
            "actors",
            "liked",
            "isFavorite",
            "isAids",
            "price",
            "purchased",
            "addtime",
            "order",
            "epTitle",
            "epPageCount",
            "epId",
            "deleted",
            "history",
        ],
    ),
    (
        JM_DOWNLOAD.table,
        &[
            "id",
            "comicId",
            "name",
            "addtime",
            "description",
            "totalViews",
            "likes",
            "seriesId",
            "commentTotal",
            "author",
            "tags",
            "works",
            "actors",
            "liked",
            "isFavorite",
            "isAids",
            "price",
            "purchased",
            "allInfo",
            "epsIds",
            "downloadTime",
        ],
    ),
    (
        "UserSetting",
        &[
            "id",
            "globalSettingData",
            "bikaSettingData",
            "jmSettingData",
            "jmJwt",
        ],
    ),
    (
        "DownloadTask",
        &[
            "id",
            "isDownloading",
            "comicId",
            "comicName",
            "isCompleted",
            "status",
            "dbTaskInfoStr",
        ],
    ),
    ("PluginConfig", &["id", "name", "config"]),
    (
        "PluginInfo",
        &[
            "id",
            "version",
            "insertedAt",
            "updatedAt",
            "isEnabled",
            "isDeleted",
            "uuid",
            "lastLoadSuccess",
            "lastLoadError",
            "deletedAt",
            "debug",
            "debugUrl",
            "getInfoJson",
            "sortOrder",
        ],
    ),
    (
        "UnifiedComicDownload",
        &[
            "id",
            "uniqueKey",
            "source",
            "comicId",
            "title",
            "description",
            "storageRoot",
            "createdAt",
            "updatedAt",
            "downloadedAt",
            "deleted",
            "schemaVersion",
            "totalViews",
            "totalLikes",
            "totalComments",
            "isFavourite",
            "isLiked",
            "allowComment",
            "allowLike",
            "allowFavorite",
            "allowDownload",
            "cover",
            "creator",
            "titleMeta",
            "metadata",
            "chapters",
            "detailJson",
            "titleOverride",
            "coverOverride",
        ],
    ),
    (
        "UnifiedComicFavorite",
        &[
            "id",
            "uniqueKey",
            "source",
            "comicId",
            "title",
            "description",
            "createdAt",
            "updatedAt",
            "deleted",
            "schemaVersion",
            "cover",
            "creator",
            "titleMeta",
            "metadata",
        ],
    ),
    (
        "UnifiedComicHistory",
        &[
            "id",
            "uniqueKey",
            "source",
            "comicId",
            "title",
            "description",
            "chapterId",
            "chapterTitle",
            "chapterOrder",
            "pageIndex",
            "lastReadAt",
            "deleted",
            "schemaVersion",
            "createdAt",
            "updatedAt",
            "cover",
            "creator",
            "titleMeta",
            "metadata",
        ],
    ),
    (
        "ComicFolder",
        &[
            "id",
            "uniqueKey",
            "name",
            "typeData",
            "versionVectorJson",
            "deletedAt",
            "createdAt",
            "updatedAt",
            "syncId",
            "parentSyncId",
        ],
    ),
    (
        "ComicLink",
        &[
            "id",
            "uniqueKey",
            "typeData",
            "versionVectorJson",
            "deletedAt",
            "createdAt",
            "updatedAt",
            "comicUniqueKey",
            "folderSyncId",
        ],
    ),
    (
        "ComicFollow",
        &[
            "id",
            "uniqueKey",
            "source",
            "comicId",
            "title",
            "description",
            "cover",
            "creator",
            "titleMeta",
            "metadata",
            "lastChapterCount",
            "detectedChapterCount",
            "hasUpdate",
            "updateTime",
            "deleted",
            "createdAt",
            "updatedAt",
            "schemaVersion",
            "detectedChapterTitle",
        ],
    ),
    (
        "ComicReadPreference",
        &[
            "id",
            "uniqueKey",
            "source",
            "comicId",
            "readMode",
            "updatedAt",
            "deleted",
            "overridesJson",
        ],
    ),
    (
        "SearchBookmark",
        &[
            "id",
            "uniqueKey",
            "source",
            "keyword",
            "externJson",
            "anchorComicId",
            "anchorTitle",
            "anchorCover",
            "anchorPage",
            "createdAt",
            "updatedAt",
            "anchorIndex",
        ],
    ),
    (
        "ComicReadChapter",
        &[
            "id",
            "uniqueKey",
            "source",
            "comicId",
            "chapterId",
            "chapterTitle",
            "chapterOrder",
            "readAt",
            "updatedAt",
        ],
    ),
];

/// 表名 → 列白名单。
pub fn legacy_columns(table: &str) -> Option<&'static [&'static str]> {
    LEGACY_COLUMNS
        .iter()
        .find(|(name, _)| *name == table)
        .map(|(_, columns)| *columns)
}

pub fn list_bika_histories(handle: i64) -> Result<Vec<Value>> {
    repos::get_all(handle, &BIKA_HISTORY)
}

pub fn list_bika_downloads(handle: i64) -> Result<Vec<Value>> {
    repos::get_all(handle, &BIKA_DOWNLOAD)
}

pub fn list_jm_favorites(handle: i64) -> Result<Vec<Value>> {
    repos::get_all(handle, &JM_FAVORITE)
}

pub fn list_jm_histories(handle: i64) -> Result<Vec<Value>> {
    repos::get_all(handle, &JM_HISTORY)
}

pub fn list_jm_downloads(handle: i64) -> Result<Vec<Value>> {
    repos::get_all(handle, &JM_DOWNLOAD)
}

pub fn clear_bika_histories(handle: i64) -> Result<u64> {
    repos::delete(handle, BIKA_HISTORY.table, None, &[])
}

pub fn clear_bika_downloads(handle: i64) -> Result<u64> {
    repos::delete(handle, BIKA_DOWNLOAD.table, None, &[])
}

pub fn clear_jm_favorites(handle: i64) -> Result<u64> {
    repos::delete(handle, JM_FAVORITE.table, None, &[])
}

pub fn clear_jm_histories(handle: i64) -> Result<u64> {
    repos::delete(handle, JM_HISTORY.table, None, &[])
}

pub fn clear_jm_downloads(handle: i64) -> Result<u64> {
    repos::delete(handle, JM_DOWNLOAD.table, None, &[])
}

/// 从备份行恢复旧 Bika 历史表，返回写入行数。
pub fn restore_bika_histories(handle: i64, records: &[Value]) -> Result<u64> {
    restore_rows(handle, &BIKA_HISTORY, records)
}

/// 从备份行恢复旧 Bika 下载表，返回写入行数。
pub fn restore_bika_downloads(handle: i64, records: &[Value]) -> Result<u64> {
    restore_rows(handle, &BIKA_DOWNLOAD, records)
}

/// 从备份行恢复禁漫收藏表，返回写入行数。
pub fn restore_jm_favorites(handle: i64, records: &[Value]) -> Result<u64> {
    restore_rows(handle, &JM_FAVORITE, records)
}

/// 从备份行恢复禁漫历史表，返回写入行数。
pub fn restore_jm_histories(handle: i64, records: &[Value]) -> Result<u64> {
    restore_rows(handle, &JM_HISTORY, records)
}

/// 从备份行恢复禁漫下载表，返回写入行数。
pub fn restore_jm_downloads(handle: i64, records: &[Value]) -> Result<u64> {
    restore_rows(handle, &JM_DOWNLOAD, records)
}

/// 按 [`LEGACY_COLUMNS`] 白名单写入备份行。
///
/// 只写备份里确实存在的列，缺失列交给表默认值；`id` 一律丢弃。
/// 整批一个事务，调用方已在事务内时直接复用。
fn restore_rows(handle: i64, spec: &EntitySpec, records: &[Value]) -> Result<u64> {
    if records.is_empty() {
        return Ok(0);
    }
    sql::in_transaction(handle, |conn| conn_restore_rows(conn, spec, records))
}

/// 在连接上恢复旧表行（备份导入的调用方自己管事务）。
pub(crate) fn conn_restore_rows(
    conn: &rusqlite::Connection,
    spec: &EntitySpec,
    records: &[Value],
) -> Result<u64> {
    if records.is_empty() {
        return Ok(0);
    }
    let columns = legacy_columns(spec.table)
        .ok_or_else(|| anyhow::anyhow!("unknown legacy table {}", spec.table))?;
    let mut inserted = 0u64;
    for record in records {
        let Some(object) = record.as_object() else {
            bail!("legacy backup row must be a JSON object");
        };
        insert_legacy_row(conn, spec, columns, object)?;
        inserted += 1;
    }
    Ok(inserted)
}

fn insert_legacy_row(
    conn: &rusqlite::Connection,
    spec: &EntitySpec,
    columns: &[&str],
    record: &Map<String, Value>,
) -> Result<()> {
    // 只挑白名单里存在且非 null 的列，保住 SQL DEFAULT 的语义。
    let mut present: Vec<&str> = Vec::new();
    let mut params: Vec<Value> = Vec::new();
    for column in columns.iter().copied() {
        if column == "id" {
            continue;
        }
        let Some(value) = record.get(column).filter(|value| !value.is_null()) else {
            continue;
        };
        let kind = spec
            .columns
            .iter()
            .find(|(name, _)| *name == column)
            .map(|(_, kind)| *kind)
            .unwrap_or(ColumnKind::Text);
        present.push(column);
        params.push(row::to_db_value(value, kind)?);
    }
    if present.is_empty() {
        return Ok(());
    }
    let names = present
        .iter()
        .map(|column| row::quote(column))
        .collect::<Vec<_>>()
        .join(",");
    let statement = format!(
        "INSERT INTO {} ({names}) VALUES ({})",
        row::quote(spec.table),
        row::in_placeholders(present.len())
    );
    repos::conn_execute(conn, &statement, &params)?;
    Ok(())
}
