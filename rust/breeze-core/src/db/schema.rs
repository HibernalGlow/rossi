//! SQLite schema（v5）初始化与迁移。
//!
//! 建表脚本是本仓库唯一的一份（`schema_v3.sql`），版本号与
//! `lib/database/database_errors.dart` 的 `currentSchemaVersion` 对齐：App 与
//! breeze-server 可能读写同一个数据库文件，建表结果必须相同。
//!
//! 迁移策略也与 Dart 侧一致：`PRAGMA user_version` 为 0 时整体建表；否则按
//! 版本顺序补齐，每一步自己推进 `user_version`。

use anyhow::{Context, Result, bail};

use crate::db::sql;

/// 当前 schema 版本。
pub const CURRENT_SCHEMA_VERSION: i64 = 5;

/// 初始建表脚本（已包含到 v5 的全部表与索引）。
pub const DATABASE_SCHEMA_SQL: &str = include_str!("schema_v3.sql");

const MIGRATE_TO_V2_SQL: &str = r#"
ALTER TABLE "PluginScript" ADD COLUMN "scriptUpdatedAt" INTEGER NOT NULL DEFAULT 0;
UPDATE "PluginScript" SET "scriptUpdatedAt" = COALESCE(
  (SELECT "updatedAt" FROM "PluginInfo" WHERE "PluginInfo"."uuid" = "PluginScript"."uuid"),
  0
) WHERE "scriptUpdatedAt" = 0;
PRAGMA user_version = 2;
"#;

const MIGRATE_TO_V3_SQL: &str = r#"ALTER TABLE "ComicFolder" ADD COLUMN "coverComicUniqueKey" TEXT;
PRAGMA user_version = 3;
"#;

const ENSURE_SEARCH_SUBSCRIPTION_SQL: &str = r#"CREATE TABLE IF NOT EXISTS "SearchSubscription" (
  "id" INTEGER PRIMARY KEY AUTOINCREMENT,
  "uniqueKey" TEXT NOT NULL DEFAULT '',
  "source" TEXT NOT NULL DEFAULT '',
  "keyword" TEXT NOT NULL DEFAULT '',
  "externJson" TEXT NOT NULL DEFAULT '',
  "lastFirstComicId" TEXT NOT NULL DEFAULT '',
  "lastFirstComicTitle" TEXT NOT NULL DEFAULT '',
  "lastFirstChapterCount" INTEGER NOT NULL DEFAULT 0,
  "detectedFirstComicId" TEXT NOT NULL DEFAULT '',
  "detectedFirstComicTitle" TEXT NOT NULL DEFAULT '',
  "detectedFirstChapterCount" INTEGER NOT NULL DEFAULT 0,
  "cover" TEXT NOT NULL DEFAULT '',
  "hasUpdate" INTEGER NOT NULL DEFAULT 0,
  "updateTime" INTEGER NOT NULL DEFAULT 0,
  "deleted" INTEGER NOT NULL DEFAULT 0,
  "createdAt" INTEGER NOT NULL DEFAULT 0,
  "updatedAt" INTEGER NOT NULL DEFAULT 0,
  "schemaVersion" INTEGER NOT NULL DEFAULT 0
);
CREATE UNIQUE INDEX IF NOT EXISTS "ux_SearchSubscription_uniqueKey" ON "SearchSubscription" ("uniqueKey");
CREATE INDEX IF NOT EXISTS "ix_SearchSubscription_hasUpdate" ON "SearchSubscription" ("hasUpdate");
"#;

const MIGRATE_TO_V4_SQL: &str = r#"CREATE TABLE IF NOT EXISTS "SearchSubscription" (
  "id" INTEGER PRIMARY KEY AUTOINCREMENT,
  "uniqueKey" TEXT NOT NULL DEFAULT '',
  "source" TEXT NOT NULL DEFAULT '',
  "keyword" TEXT NOT NULL DEFAULT '',
  "externJson" TEXT NOT NULL DEFAULT '',
  "lastFirstComicId" TEXT NOT NULL DEFAULT '',
  "lastFirstComicTitle" TEXT NOT NULL DEFAULT '',
  "lastFirstChapterCount" INTEGER NOT NULL DEFAULT 0,
  "detectedFirstComicId" TEXT NOT NULL DEFAULT '',
  "detectedFirstComicTitle" TEXT NOT NULL DEFAULT '',
  "detectedFirstChapterCount" INTEGER NOT NULL DEFAULT 0,
  "cover" TEXT NOT NULL DEFAULT '',
  "hasUpdate" INTEGER NOT NULL DEFAULT 0,
  "updateTime" INTEGER NOT NULL DEFAULT 0,
  "deleted" INTEGER NOT NULL DEFAULT 0,
  "createdAt" INTEGER NOT NULL DEFAULT 0,
  "updatedAt" INTEGER NOT NULL DEFAULT 0,
  "schemaVersion" INTEGER NOT NULL DEFAULT 0
);
CREATE UNIQUE INDEX IF NOT EXISTS "ux_SearchSubscription_uniqueKey" ON "SearchSubscription" ("uniqueKey");
CREATE INDEX IF NOT EXISTS "ix_SearchSubscription_hasUpdate" ON "SearchSubscription" ("hasUpdate");
PRAGMA user_version = 4;
"#;

const ENSURE_COMIC_CHAPTER_READ_MARK_SQL: &str = r#"CREATE TABLE IF NOT EXISTS "ComicChapterReadMark" (
  "id" INTEGER PRIMARY KEY AUTOINCREMENT,
  "uniqueKey" TEXT NOT NULL DEFAULT '',
  "source" TEXT NOT NULL DEFAULT '',
  "comicId" TEXT NOT NULL DEFAULT '',
  "chapterId" TEXT NOT NULL DEFAULT '',
  "chapterOrder" INTEGER NOT NULL DEFAULT 0,
  "markedRead" INTEGER NOT NULL DEFAULT 0,
  "updatedAt" INTEGER NOT NULL DEFAULT 0,
  "deleted" INTEGER NOT NULL DEFAULT 0,
  "schemaVersion" INTEGER NOT NULL DEFAULT 1
);
CREATE UNIQUE INDEX IF NOT EXISTS "ux_ComicChapterReadMark_uniqueKey" ON "ComicChapterReadMark" ("uniqueKey");
CREATE INDEX IF NOT EXISTS "ix_ComicChapterReadMark_source" ON "ComicChapterReadMark" ("source");
CREATE INDEX IF NOT EXISTS "ix_ComicChapterReadMark_comicId" ON "ComicChapterReadMark" ("comicId");
"#;

const MIGRATE_TO_V5_SQL: &str = r#"ALTER TABLE "ComicFolder" ADD COLUMN "sortOrder" INTEGER;
PRAGMA user_version = 5;
"#;

/// 纯二级索引补齐：不升级 `user_version`，保持与 v4 数据库完全双向兼容。
const ENSURE_DOWNLOAD_TASK_INDEXES_SQL: &str = r#"
CREATE INDEX IF NOT EXISTS "ix_DownloadTask_incomplete_id" ON "DownloadTask" ("isCompleted", "id");
CREATE INDEX IF NOT EXISTS "ix_DownloadTask_comicId" ON "DownloadTask" ("comicId");
"#;

fn table_exists(handle: i64, table_name: &str) -> Result<bool> {
    let db = sql::get(handle)?;
    let params = serde_json::json!([table_name]).to_string();
    let raw = db
        .query_json(
            "SELECT 1 AS ok FROM sqlite_master WHERE type = 'table' AND name = ? LIMIT 1",
            &params,
        )
        .with_context(|| format!("check table existence: {table_name}"))?;
    let exists = serde_json::from_str::<serde_json::Value>(&raw)
        .ok()
        .and_then(|rows| rows.as_array().map(|items| !items.is_empty()))
        .unwrap_or(false);
    Ok(exists)
}

/// 读取 `PRAGMA user_version`。
pub fn read_user_version(handle: i64) -> Result<i64> {
    let db = sql::get(handle)?;
    let raw = db
        .query_json("PRAGMA user_version", "[]")
        .context("query PRAGMA user_version")?;
    let rows: serde_json::Value =
        serde_json::from_str(&raw).context("parse PRAGMA user_version result")?;
    Ok(rows
        .as_array()
        .and_then(|rows| rows.first())
        .and_then(|row| row.get("user_version"))
        .and_then(serde_json::Value::as_i64)
        .unwrap_or(0))
}

/// 建表 + 迁移到 [`CURRENT_SCHEMA_VERSION`]。
///
/// 数据库版本高于当前代码时直接报错，避免新版本写的库被旧代码静默改坏
/// （与 Dart 侧 `DatabaseIncompatibleException` 对应）。
pub fn ensure_schema(handle: i64) -> Result<()> {
    let version = read_user_version(handle)?;
    if version > CURRENT_SCHEMA_VERSION {
        bail!("SQLite schema v{version} is newer than supported v{CURRENT_SCHEMA_VERSION}");
    }
    let db = sql::get(handle)?;
    if version == 0 {
        db.execute_script(DATABASE_SCHEMA_SQL)
            .context("create SQLite schema")?;
        return Ok(());
    }
    if version < 2 {
        db.execute_script(MIGRATE_TO_V2_SQL)
            .context("migrate SQLite schema to v2")?;
    }
    if version < 3 {
        // v2 → v3 可能已经手工加过该列（部分中间版本写过），先探测再决定。
        let columns = db
            .query_json(r#"PRAGMA table_info("ComicFolder")"#, "[]")
            .context("query ComicFolder columns")?;
        let has_cover_column = serde_json::from_str::<serde_json::Value>(&columns)
            .ok()
            .and_then(|rows| {
                rows.as_array().map(|rows| {
                    rows.iter().any(|row| {
                        row.get("name").and_then(|v| v.as_str()) == Some("coverComicUniqueKey")
                    })
                })
            })
            .unwrap_or(false);
        let script = if has_cover_column {
            "PRAGMA user_version = 3;\n"
        } else {
            MIGRATE_TO_V3_SQL
        };
        db.execute_script(script)
            .context("migrate SQLite schema to v3")?;
    }
    if version < 4 {
        db.execute_script(MIGRATE_TO_V4_SQL)
            .context("migrate SQLite schema to v4")?;
    }
    // 兼容历史 Rossi v5（已建 ComicChapterReadMark 但缺 sortOrder）与上游 v5（已加 sortOrder 但缺 ComicChapterReadMark）：
    // 无论 user_version 是否已到 5，均幂等检查 sortOrder 列、SearchSubscription 与 ComicChapterReadMark 表。
    let columns = db
        .query_json(r#"PRAGMA table_info("ComicFolder")"#, "[]")
        .context("query ComicFolder columns for v5")?;
    let has_sort_order_column = serde_json::from_str::<serde_json::Value>(&columns)
        .ok()
        .and_then(|rows| {
            rows.as_array().map(|rows| {
                rows.iter()
                    .any(|row| row.get("name").and_then(|v| v.as_str()) == Some("sortOrder"))
            })
        })
        .unwrap_or(false);
    if !has_sort_order_column {
        db.execute_script(MIGRATE_TO_V5_SQL)
            .context("migrate SQLite schema to v5 (add ComicFolder.sortOrder)")?;
    } else if version < 5 {
        db.execute_script("PRAGMA user_version = 5;\n")
            .context("bump SQLite schema to v5")?;
    }
    if !table_exists(handle, "SearchSubscription")? {
        db.execute_script(ENSURE_SEARCH_SUBSCRIPTION_SQL)
            .context("repair missing SearchSubscription table")?;
    }
    if !table_exists(handle, "ComicChapterReadMark")? {
        db.execute_script(ENSURE_COMIC_CHAPTER_READ_MARK_SQL)
            .context("ensure ComicChapterReadMark table")?;
    }
    db.execute_script(ENSURE_DOWNLOAD_TASK_INDEXES_SQL)
        .context("ensure DownloadTask indexes")?;
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn schema_sql_marks_version_five() {
        assert!(DATABASE_SCHEMA_SQL.contains("PRAGMA user_version = 5;"));
        assert!(DATABASE_SCHEMA_SQL.contains(r#"CREATE TABLE IF NOT EXISTS "PluginScript""#));
        assert!(DATABASE_SCHEMA_SQL.contains(r#""sortOrder" INTEGER"#));
        assert!(DATABASE_SCHEMA_SQL.contains(r#""ux_SearchSubscription_uniqueKey""#));
        assert!(DATABASE_SCHEMA_SQL.contains(r#"CREATE TABLE IF NOT EXISTS "ComicChapterReadMark""#));
        assert!(DATABASE_SCHEMA_SQL.contains(r#""ix_DownloadTask_incomplete_id""#));
        assert!(DATABASE_SCHEMA_SQL.contains(r#""ix_DownloadTask_comicId""#));
        assert!(CURRENT_SCHEMA_VERSION == 5);
    }

    #[test]
    fn ensure_chapter_read_mark_sql_creates_the_table() {
        assert!(ENSURE_COMIC_CHAPTER_READ_MARK_SQL.contains(r#"CREATE TABLE IF NOT EXISTS "ComicChapterReadMark""#));
        assert!(ENSURE_COMIC_CHAPTER_READ_MARK_SQL.contains(r#""ux_ComicChapterReadMark_uniqueKey""#));
    }

    #[test]
    fn v4_migration_creates_the_search_subscription_table() {
        assert!(MIGRATE_TO_V4_SQL.contains(r#"CREATE TABLE IF NOT EXISTS "SearchSubscription""#));
        assert!(MIGRATE_TO_V4_SQL.contains(r#""ux_SearchSubscription_uniqueKey""#));
        assert!(MIGRATE_TO_V4_SQL.contains(r#""detectedFirstChapterCount" INTEGER"#));
        assert!(MIGRATE_TO_V4_SQL.contains("PRAGMA user_version = 4;"));
    }

    #[test]
    fn v5_migration_adds_folder_sort_order() {
        assert!(
            MIGRATE_TO_V5_SQL
                .contains(r#"ALTER TABLE "ComicFolder" ADD COLUMN "sortOrder" INTEGER;"#)
        );
        assert!(MIGRATE_TO_V5_SQL.contains("PRAGMA user_version = 5;"));
    }
}
