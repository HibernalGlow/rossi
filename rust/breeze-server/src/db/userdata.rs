//! 通用用户数据表：收藏、历史、文件夹、链接、关注、阅读偏好、已读章节、
//! 搜索书签、搜索订阅与用户设置。
//!
//! 这几张表的形状高度一致（`uniqueKey` 主键 + 一堆 JSON 文本列），因此用一份
//! 表描述（[`TableSpec`]）驱动读写，避免为每张表手写一遍 SQL：
//! - 列名走白名单，绝不把请求里的键直接拼进 SQL；
//! - 有 `deleted` 列的表软删除并立墓碑，只有 `deletedAt` 的表写 `deletedAt`，
//!   两者都没有的表只能物理删除。

use anyhow::{Context, Result};
use serde::Serialize;
use serde_json::{Map, Value, json};

use crate::db::Db;
use crate::db::plugins::now_millis;

/// 软删除方式。
#[derive(Clone, Copy, Debug, Serialize)]
#[serde(rename_all = "camelCase")]
pub enum Tombstone {
    /// 没有墓碑列：物理删除。
    None,
    /// `deleted` 整型标记 + 可选清空展示字段。
    DeletedFlag {
        clear_columns: &'static [&'static str],
    },
    /// `deletedAt` 时间戳。
    DeletedAt,
}

/// 一张用户数据表的描述。
#[derive(Clone, Copy, Debug, Serialize)]
pub struct TableSpec {
    /// 路由里使用的名字（`/api/v1/favorites` 等）。
    pub route: &'static str,
    /// 实际表名。
    pub table: &'static str,
    /// 主键列（`uniqueKey` 或 `id`）。
    pub key_column: &'static str,
    /// 允许写入的列（白名单）。
    pub columns: &'static [&'static str],
    /// 软删除方式。
    pub tombstone: Tombstone,
}

const FAVORITE_COLUMNS: &[&str] = &[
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
];

const HISTORY_COLUMNS: &[&str] = &[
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
];

const FOLDER_COLUMNS: &[&str] = &[
    "uniqueKey",
    "name",
    "typeData",
    "versionVectorJson",
    "deletedAt",
    "createdAt",
    "updatedAt",
    "syncId",
    "parentSyncId",
    "coverComicUniqueKey",
    "sortOrder",
];

const LINK_COLUMNS: &[&str] = &[
    "uniqueKey",
    "typeData",
    "versionVectorJson",
    "deletedAt",
    "createdAt",
    "updatedAt",
    "comicUniqueKey",
    "folderSyncId",
];

const FOLLOW_COLUMNS: &[&str] = &[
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
];

const READ_PREFERENCE_COLUMNS: &[&str] = &[
    "uniqueKey",
    "source",
    "comicId",
    "readMode",
    "updatedAt",
    "deleted",
    "overridesJson",
];

const READ_CHAPTER_COLUMNS: &[&str] = &[
    "uniqueKey",
    "source",
    "comicId",
    "chapterId",
    "chapterTitle",
    "chapterOrder",
    "readAt",
    "updatedAt",
];

const SEARCH_BOOKMARK_COLUMNS: &[&str] = &[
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
];

const SEARCH_SUBSCRIPTION_COLUMNS: &[&str] = &[
    "uniqueKey",
    "source",
    "keyword",
    "externJson",
    "lastFirstComicId",
    "lastFirstComicTitle",
    "lastFirstChapterCount",
    "detectedFirstComicId",
    "detectedFirstComicTitle",
    "detectedFirstChapterCount",
    "cover",
    "hasUpdate",
    "updateTime",
    "deleted",
    "createdAt",
    "updatedAt",
    "schemaVersion",
];

const SETTING_COLUMNS: &[&str] = &[
    "id",
    "globalSettingData",
    "bikaSettingData",
    "jmSettingData",
    "jmJwt",
];

const FAVORITE_CLEAR_COLUMNS: &[&str] =
    &["description", "cover", "creator", "titleMeta", "metadata"];

pub const TABLES: &[TableSpec] = &[
    TableSpec {
        route: "favorites",
        table: "UnifiedComicFavorite",
        key_column: "uniqueKey",
        columns: FAVORITE_COLUMNS,
        tombstone: Tombstone::DeletedFlag {
            clear_columns: FAVORITE_CLEAR_COLUMNS,
        },
    },
    TableSpec {
        route: "histories",
        table: "UnifiedComicHistory",
        key_column: "uniqueKey",
        columns: HISTORY_COLUMNS,
        tombstone: Tombstone::DeletedFlag {
            clear_columns: FAVORITE_CLEAR_COLUMNS,
        },
    },
    TableSpec {
        route: "folders",
        table: "ComicFolder",
        key_column: "uniqueKey",
        columns: FOLDER_COLUMNS,
        tombstone: Tombstone::DeletedAt,
    },
    TableSpec {
        route: "links",
        table: "ComicLink",
        key_column: "uniqueKey",
        columns: LINK_COLUMNS,
        tombstone: Tombstone::DeletedAt,
    },
    TableSpec {
        route: "follows",
        table: "ComicFollow",
        key_column: "uniqueKey",
        columns: FOLLOW_COLUMNS,
        tombstone: Tombstone::DeletedFlag {
            clear_columns: FAVORITE_CLEAR_COLUMNS,
        },
    },
    TableSpec {
        route: "read-preferences",
        table: "ComicReadPreference",
        key_column: "uniqueKey",
        columns: READ_PREFERENCE_COLUMNS,
        tombstone: Tombstone::DeletedFlag { clear_columns: &[] },
    },
    TableSpec {
        route: "read-chapters",
        table: "ComicReadChapter",
        key_column: "uniqueKey",
        columns: READ_CHAPTER_COLUMNS,
        // 这张表没有墓碑列：已读章节本身就是可丢弃的派生数据。
        tombstone: Tombstone::None,
    },
    TableSpec {
        route: "search-bookmarks",
        table: "SearchBookmark",
        key_column: "uniqueKey",
        columns: SEARCH_BOOKMARK_COLUMNS,
        tombstone: Tombstone::None,
    },
    TableSpec {
        route: "search-subscriptions",
        table: "SearchSubscription",
        key_column: "uniqueKey",
        columns: SEARCH_SUBSCRIPTION_COLUMNS,
        tombstone: Tombstone::DeletedFlag { clear_columns: &[] },
    },
    TableSpec {
        route: "settings",
        table: "UserSetting",
        key_column: "id",
        columns: SETTING_COLUMNS,
        tombstone: Tombstone::None,
    },
];

/// 按路由名查表描述。
pub fn spec(route: &str) -> Option<&'static TableSpec> {
    TABLES.iter().find(|spec| spec.route == route)
}

impl TableSpec {
    fn has_deleted_flag(&self) -> bool {
        matches!(self.tombstone, Tombstone::DeletedFlag { .. })
    }

    fn has_deleted_at(&self) -> bool {
        matches!(self.tombstone, Tombstone::DeletedAt)
    }

    fn is_writable(&self, column: &str) -> bool {
        self.columns.iter().any(|item| *item == column)
    }
}

/// 列出记录。`include_deleted = false` 时过滤掉墓碑。
pub fn list(
    db: &Db,
    spec: &TableSpec,
    include_deleted: bool,
    limit: usize,
    offset: usize,
) -> Result<Vec<Value>> {
    let filter = if include_deleted {
        String::new()
    } else if spec.has_deleted_flag() {
        " WHERE \"deleted\" = 0".to_string()
    } else if spec.has_deleted_at() {
        " WHERE \"deletedAt\" IS NULL".to_string()
    } else {
        String::new()
    };
    db.rows(
        &format!(
            "SELECT * FROM \"{}\"{filter} ORDER BY \"id\" LIMIT ? OFFSET ?",
            spec.table
        ),
        &[json!(limit as i64), json!(offset as i64)],
    )
}

/// 按主键读一条。
pub fn get(db: &Db, spec: &TableSpec, key: &str) -> Result<Option<Value>> {
    db.row(
        &format!(
            "SELECT * FROM \"{}\" WHERE \"{}\" = ? LIMIT 1",
            spec.table, spec.key_column
        ),
        &[Value::String(key.to_string())],
    )
}

/// 写入（按主键 upsert）。
///
/// 请求体里的键必须是白名单列，否则报错 —— 这样既避免 SQL 注入，也能让拼错的
/// 字段立刻暴露，而不是被静默忽略。
pub fn upsert(db: &Db, spec: &TableSpec, key: &str, payload: &Map<String, Value>) -> Result<Value> {
    if payload.is_empty() {
        anyhow::bail!("payload must contain at least one column");
    }
    let mut columns = Vec::new();
    let mut params = Vec::new();
    for (column, value) in payload {
        if !spec.is_writable(column) {
            anyhow::bail!(
                "unknown column `{column}` for {}; allowed: {}",
                spec.route,
                spec.columns.join(", ")
            );
        }
        if column == spec.key_column {
            continue;
        }
        columns.push(column.as_str());
        params.push(value.clone());
    }
    if columns.is_empty() {
        anyhow::bail!("payload must contain at least one non-key column");
    }

    let placeholders = std::iter::repeat_n("?", columns.len() + 1)
        .collect::<Vec<_>>()
        .join(",");
    let updates = columns
        .iter()
        .map(|column| format!("\"{column}\" = excluded.\"{column}\""))
        .collect::<Vec<_>>()
        .join(", ");
    let mut all_params = vec![Value::String(key.to_string())];
    all_params.extend(params);

    let sql = format!(
        "INSERT INTO \"{}\" (\"{}\",{}) VALUES ({placeholders}) \
         ON CONFLICT(\"{}\") DO UPDATE SET {updates}",
        spec.table,
        spec.key_column,
        columns
            .iter()
            .map(|column| format!("\"{column}\""))
            .collect::<Vec<_>>()
            .join(","),
        spec.key_column,
    );
    db.execute(&sql, &all_params)
        .with_context(|| format!("upsert {}", spec.table))?;

    get(db, spec, key)?.with_context(|| format!("{} row disappeared after upsert", spec.table))
}

/// 删除：有墓碑列就立墓碑，否则物理删除。
pub fn delete(db: &Db, spec: &TableSpec, key: &str) -> Result<bool> {
    let changes = match spec.tombstone {
        Tombstone::DeletedFlag { clear_columns } => {
            let mut assignments = vec!["\"deleted\" = 1".to_string()];
            assignments.extend(
                clear_columns
                    .iter()
                    .map(|column| format!("\"{column}\" = ''")),
            );
            let mut params: Vec<Value> = Vec::new();
            if spec.is_writable("updatedAt") {
                assignments.push("\"updatedAt\" = ?".to_string());
                params.push(json!(now_millis()));
            }
            params.push(Value::String(key.to_string()));
            db.execute(
                &format!(
                    "UPDATE \"{}\" SET {} WHERE \"{}\" = ? AND \"deleted\" = 0",
                    spec.table,
                    assignments.join(", "),
                    spec.key_column
                ),
                &params,
            )?
        }
        Tombstone::DeletedAt => {
            let now = now_millis();
            let mut assignments = vec![format!("\"deletedAt\" = {now}")];
            if spec.is_writable("updatedAt") {
                assignments.push(format!("\"updatedAt\" = {now}"));
            }
            db.execute(
                &format!(
                    "UPDATE \"{}\" SET {} WHERE \"{}\" = ? AND \"deletedAt\" IS NULL",
                    spec.table,
                    assignments.join(", "),
                    spec.key_column
                ),
                &[Value::String(key.to_string())],
            )?
        }
        Tombstone::None => db.execute(
            &format!(
                "DELETE FROM \"{}\" WHERE \"{}\" = ?",
                spec.table, spec.key_column
            ),
            &[Value::String(key.to_string())],
        )?,
    };
    Ok(changes > 0)
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::test_support::temp_db;

    #[test]
    fn every_route_resolves() {
        for route in [
            "favorites",
            "histories",
            "folders",
            "links",
            "follows",
            "read-preferences",
            "read-chapters",
            "search-bookmarks",
            "search-subscriptions",
            "settings",
        ] {
            assert!(spec(route).is_some(), "{route} missing");
        }
        assert!(spec("nope").is_none());
    }

    #[test]
    fn favorite_roundtrip_and_tombstone() {
        let (db, path) = temp_db("userdata_favorites");
        let spec = spec("favorites").unwrap();
        let mut payload = Map::new();
        payload.insert("source".into(), json!("bika"));
        payload.insert("comicId".into(), json!("c1"));
        payload.insert("title".into(), json!("Title"));
        payload.insert("description".into(), json!("desc"));
        payload.insert("deleted".into(), json!(0));

        let row = upsert(&db, spec, "bika:c1", &payload).unwrap();
        assert_eq!(row["title"], json!("Title"));
        assert_eq!(list(&db, spec, false, 10, 0).unwrap().len(), 1);

        // 二次 upsert 走 ON CONFLICT 分支。
        payload.insert("title".into(), json!("Updated"));
        let row = upsert(&db, spec, "bika:c1", &payload).unwrap();
        assert_eq!(row["title"], json!("Updated"));

        assert!(delete(&db, spec, "bika:c1").unwrap());
        assert!(list(&db, spec, false, 10, 0).unwrap().is_empty());
        let all = list(&db, spec, true, 10, 0).unwrap();
        assert_eq!(all.len(), 1);
        assert_eq!(all[0]["deleted"], json!(1));
        assert_eq!(all[0]["description"], json!(""));
        db.close().unwrap();
        let _ = std::fs::remove_file(path);
    }

    #[test]
    fn rejects_unknown_columns() {
        let (db, path) = temp_db("userdata_columns");
        let spec = spec("favorites").unwrap();
        let mut payload = Map::new();
        payload.insert("nope".into(), json!(1));
        assert!(upsert(&db, spec, "k", &payload).is_err());
        db.close().unwrap();
        let _ = std::fs::remove_file(path);
    }

    #[test]
    fn folder_tombstone_uses_deleted_at() {
        let (db, path) = temp_db("userdata_folders");
        let spec = spec("folders").unwrap();
        let mut payload = Map::new();
        payload.insert("name".into(), json!("Folder"));
        upsert(&db, spec, "f1", &payload).unwrap();
        assert!(delete(&db, spec, "f1").unwrap());
        assert!(list(&db, spec, false, 10, 0).unwrap().is_empty());
        assert_eq!(list(&db, spec, true, 10, 0).unwrap().len(), 1);
        db.close().unwrap();
        let _ = std::fs::remove_file(path);
    }

    #[test]
    fn read_chapter_delete_is_physical() {
        let (db, path) = temp_db("userdata_read_chapters");
        let spec = spec("read-chapters").unwrap();
        let mut payload = Map::new();
        payload.insert("source".into(), json!("bika"));
        payload.insert("comicId".into(), json!("c1"));
        upsert(&db, spec, "rc1", &payload).unwrap();
        assert!(delete(&db, spec, "rc1").unwrap());
        assert!(list(&db, spec, true, 10, 0).unwrap().is_empty());
        db.close().unwrap();
        let _ = std::fs::remove_file(path);
    }
}
