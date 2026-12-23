//! SQLite schema 初始化与迁移（与 Dart 侧 `lib/database/` 对齐）。

use std::path::PathBuf;
use std::sync::atomic::{AtomicU64, Ordering};

use breeze_core::db::{schema, sql};
use serde_json::Value;

static SEQ: AtomicU64 = AtomicU64::new(0);

fn temp_db(name: &str) -> (i64, PathBuf) {
    let dir = std::env::temp_dir().join("breeze_core_schema_tests");
    std::fs::create_dir_all(&dir).unwrap();
    let path = dir.join(format!(
        "{name}_{}_{}.sqlite3",
        std::process::id(),
        SEQ.fetch_add(1, Ordering::SeqCst)
    ));
    let _ = std::fs::remove_file(&path);
    let handle = sql::open(path.to_str().unwrap()).unwrap();
    (handle, path)
}

fn query(handle: i64, statement: &str, params: &str) -> Vec<Value> {
    let raw = sql::get(handle)
        .unwrap()
        .query_json(statement, params)
        .unwrap();
    serde_json::from_str::<Value>(&raw)
        .unwrap()
        .as_array()
        .cloned()
        .unwrap_or_default()
}

fn user_version(handle: i64) -> i64 {
    query(handle, "PRAGMA user_version", "[]")[0]["user_version"]
        .as_i64()
        .unwrap_or_default()
}

#[test]
fn fresh_database_gets_full_v5_schema() {
    let (handle, path) = temp_db("fresh");
    schema::ensure_schema(handle).unwrap();
    assert_eq!(schema::read_user_version(handle).unwrap(), 5);
    assert_eq!(user_version(handle), 5);

    let tables = query(
        handle,
        "SELECT name FROM sqlite_master WHERE type = 'table' ORDER BY name",
        "[]",
    );
    let names: Vec<String> = tables
        .iter()
        .map(|row| row["name"].as_str().unwrap_or_default().to_string())
        .collect();
    for expected in [
        "PluginInfo",
        "PluginScript",
        "PluginConfig",
        "UnifiedComicDownload",
        "UnifiedComicFavorite",
        "UnifiedComicHistory",
        "ComicFolder",
        "ComicLink",
        "ComicFollow",
        "ComicReadPreference",
        "ComicReadChapter",
        "SearchBookmark",
        "SearchSubscription",
        "ComicChapterReadMark",
        "UserSetting",
        "DownloadTask",
        "app_meta",
        "BikaComicHistory",
        "BikaComicDownload",
        "JmFavorite",
        "JmHistory",
        "JmDownload",
    ] {
        assert!(
            names.contains(&expected.to_string()),
            "missing {expected}: {names:?}"
        );
    }

    // 唯一索引（upsert 依赖它们）
    let indexes = query(
        handle,
        "SELECT name FROM sqlite_master WHERE type = 'index' ORDER BY name",
        "[]",
    );
    let index_names: Vec<String> = indexes
        .iter()
        .map(|row| row["name"].as_str().unwrap_or_default().to_string())
        .collect();
    for expected in [
        "ux_PluginInfo_uuid",
        "ux_UnifiedComicDownload_uniqueKey",
        "ux_UnifiedComicFavorite_uniqueKey",
        "ux_ComicFolder_uniqueKey",
        "ux_ComicLink_uniqueKey",
        "ux_SearchSubscription_uniqueKey",
    ] {
        assert!(
            index_names.contains(&expected.to_string()),
            "missing index {expected}"
        );
    }

    // 重复调用是幂等的
    schema::ensure_schema(handle).unwrap();
    assert_eq!(user_version(handle), 5);

    sql::close(handle).unwrap();
    let _ = std::fs::remove_file(path);
}

#[test]
fn migrates_v1_database_to_v5() {
    let (handle, path) = temp_db("migrate_v1");
    // 造一个 v1 库：有 PluginInfo / PluginScript（没有 scriptUpdatedAt）、
    // ComicFolder（没有 coverComicUniqueKey），user_version = 1。
    sql::get(handle)
        .unwrap()
        .execute_script(
            r#"
            CREATE TABLE "PluginInfo" (
              "id" INTEGER PRIMARY KEY AUTOINCREMENT,
              "updatedAt" INTEGER NOT NULL DEFAULT 0,
              "uuid" TEXT NOT NULL DEFAULT ''
            );
            CREATE TABLE "PluginScript" (
              "uuid" TEXT PRIMARY KEY,
              "originScript" TEXT NOT NULL DEFAULT '',
              "revision" TEXT NOT NULL DEFAULT ''
            );
            CREATE TABLE "ComicFolder" (
              "id" INTEGER PRIMARY KEY AUTOINCREMENT,
              "uniqueKey" TEXT NOT NULL DEFAULT '',
              "name" TEXT NOT NULL DEFAULT ''
            );
            CREATE TABLE "DownloadTask" (
              "id" INTEGER PRIMARY KEY AUTOINCREMENT,
              "comicId" TEXT NOT NULL DEFAULT '',
              "isCompleted" INTEGER NOT NULL DEFAULT 0
            );
            INSERT INTO "PluginInfo" ("uuid", "updatedAt") VALUES ('p1', 1234);
            INSERT INTO "PluginScript" ("uuid", "originScript") VALUES ('p1', 'x');
            PRAGMA user_version = 1;
            "#,
        )
        .unwrap();

    schema::ensure_schema(handle).unwrap();
    assert_eq!(user_version(handle), 5);

    // v2：scriptUpdatedAt 已补齐并回填
    let scripts = query(
        handle,
        "SELECT \"scriptUpdatedAt\" FROM \"PluginScript\" WHERE \"uuid\" = 'p1'",
        "[]",
    );
    assert_eq!(scripts[0]["scriptUpdatedAt"].as_i64(), Some(1234));

    // v3 & v5：coverComicUniqueKey 与 sortOrder 已补齐
    let columns = query(handle, "PRAGMA table_info(\"ComicFolder\")", "[]");
    assert!(
        columns
            .iter()
            .any(|row| row["name"].as_str() == Some("coverComicUniqueKey")),
        "coverComicUniqueKey missing"
    );
    assert!(
        columns
            .iter()
            .any(|row| row["name"].as_str() == Some("sortOrder")),
        "sortOrder missing"
    );

    // v4：SearchSubscription 已建表
    let tables = query(
        handle,
        "SELECT name FROM sqlite_master WHERE type = 'table'",
        "[]",
    );
    assert!(
        tables
            .iter()
            .any(|row| row["name"].as_str() == Some("SearchSubscription")),
        "SearchSubscription missing"
    );
    assert!(
        tables
            .iter()
            .any(|row| row["name"].as_str() == Some("ComicChapterReadMark")),
        "ComicChapterReadMark missing"
    );

    sql::close(handle).unwrap();
    let _ = std::fs::remove_file(path);
}

#[test]
fn migrates_v3_database_to_v5() {
    let (handle, path) = temp_db("migrate_v3");
    // 造一个 v3 库：ComicFolder 已有 coverComicUniqueKey，但还没有 SearchSubscription。
    sql::get(handle)
        .unwrap()
        .execute_script(
            r#"
            CREATE TABLE "PluginInfo" (
              "id" INTEGER PRIMARY KEY AUTOINCREMENT,
              "updatedAt" INTEGER NOT NULL DEFAULT 0,
              "uuid" TEXT NOT NULL DEFAULT ''
            );
            CREATE TABLE "ComicFolder" (
              "id" INTEGER PRIMARY KEY AUTOINCREMENT,
              "uniqueKey" TEXT NOT NULL DEFAULT '',
              "name" TEXT NOT NULL DEFAULT '',
              "coverComicUniqueKey" TEXT
            );
            CREATE TABLE "DownloadTask" (
              "id" INTEGER PRIMARY KEY AUTOINCREMENT,
              "comicId" TEXT NOT NULL DEFAULT '',
              "isCompleted" INTEGER NOT NULL DEFAULT 0
            );
            CREATE UNIQUE INDEX "ux_ComicFolder_uniqueKey" ON "ComicFolder" ("uniqueKey");
            INSERT INTO "ComicFolder" ("uniqueKey", "name") VALUES ('|fav|favorite', 'Fav');
            PRAGMA user_version = 3;
            "#,
        )
        .unwrap();

    schema::ensure_schema(handle).unwrap();
    assert_eq!(user_version(handle), 5);

    // v4 / v5：订阅表与章节阅读标记表补齐，且旧数据不受影响。
    let tables = query(
        handle,
        "SELECT name FROM sqlite_master WHERE type = 'table' ORDER BY name",
        "[]",
    );
    assert!(
        tables
            .iter()
            .any(|row| row["name"].as_str() == Some("SearchSubscription")),
        "SearchSubscription missing: {tables:?}"
    );
    assert!(
        tables
            .iter()
            .any(|row| row["name"].as_str() == Some("ComicChapterReadMark")),
        "ComicChapterReadMark missing: {tables:?}"
    );
    let indexes = query(
        handle,
        "SELECT name FROM sqlite_master WHERE type = 'index' ORDER BY name",
        "[]",
    );
    assert!(
        indexes
            .iter()
            .any(|row| { row["name"].as_str() == Some("ux_SearchSubscription_uniqueKey") }),
        "unique index missing: {indexes:?}"
    );
    let folders = query(handle, "SELECT \"name\" FROM \"ComicFolder\"", "[]");
    assert_eq!(folders.len(), 1);

    // 重复执行仍然幂等
    schema::ensure_schema(handle).unwrap();
    assert_eq!(user_version(handle), 5);

    sql::close(handle).unwrap();
    let _ = std::fs::remove_file(path);
}

#[test]
fn migrates_v4_database_to_v5() {
    let (handle, path) = temp_db("migrate_v4");
    sql::get(handle)
        .unwrap()
        .execute_script(
            r#"
            CREATE TABLE "ComicFolder" (
              "id" INTEGER PRIMARY KEY AUTOINCREMENT,
              "uniqueKey" TEXT NOT NULL DEFAULT '',
              "name" TEXT NOT NULL DEFAULT '',
              "coverComicUniqueKey" TEXT
            );
            CREATE TABLE "DownloadTask" (
              "id" INTEGER PRIMARY KEY AUTOINCREMENT,
              "comicId" TEXT NOT NULL DEFAULT '',
              "isCompleted" INTEGER NOT NULL DEFAULT 0
            );
            INSERT INTO "ComicFolder" ("uniqueKey", "name") VALUES ('|fav|favorite', 'Fav');
            PRAGMA user_version = 4;
            "#,
        )
        .unwrap();

    schema::ensure_schema(handle).unwrap();
    assert_eq!(user_version(handle), 5);

    let columns = query(handle, "PRAGMA table_info(\"ComicFolder\")", "[]");
    assert!(
        columns
            .iter()
            .any(|row| row["name"].as_str() == Some("sortOrder")),
        "sortOrder missing: {columns:?}"
    );
    let folders = query(
        handle,
        "SELECT \"name\", \"sortOrder\" FROM \"ComicFolder\"",
        "[]",
    );
    assert_eq!(folders.len(), 1);
    assert!(folders[0]["sortOrder"].is_null());

    // 重复执行仍然幂等
    schema::ensure_schema(handle).unwrap();
    assert_eq!(user_version(handle), 5);

    sql::close(handle).unwrap();
    let _ = std::fs::remove_file(path);
}

#[test]
fn repairs_legacy_rossi_v4_and_v5_missing_search_subscription() {
    for start_version in [4, 5] {
        let (handle, path) = temp_db(&format!("repair_v{start_version}"));
        sql::get(handle)
            .unwrap()
            .execute_script(&format!(
                r#"
                CREATE TABLE "ComicChapterReadMark" (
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
                PRAGMA user_version = {start_version};
                "#
            ))
            .unwrap();

        schema::ensure_schema(handle).unwrap();
        assert_eq!(user_version(handle), 5);

        let tables = query(
            handle,
            "SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'SearchSubscription'",
            "[]",
        );
        assert_eq!(tables.len(), 1, "SearchSubscription should be repaired");

        let indexes = query(
            handle,
            "SELECT name FROM sqlite_master WHERE type = 'index' AND tbl_name = 'SearchSubscription'",
            "[]",
        );
        let index_names: Vec<&str> = indexes
            .iter()
            .filter_map(|row| row["name"].as_str())
            .collect();
        assert!(index_names.contains(&"ux_SearchSubscription_uniqueKey"));
        assert!(index_names.contains(&"ix_SearchSubscription_hasUpdate"));

        sql::close(handle).unwrap();
        let _ = std::fs::remove_file(path);
    }
}

#[test]
fn rejects_newer_schema() {
    let (handle, path) = temp_db("newer");
    sql::get(handle)
        .unwrap()
        .execute_script("PRAGMA user_version = 99;")
        .unwrap();
    let error = schema::ensure_schema(handle).unwrap_err();
    assert!(error.to_string().contains("newer"), "{error}");
    sql::close(handle).unwrap();
    let _ = std::fs::remove_file(path);
}

#[test]
fn plugin_config_merge_semantics() {
    let (handle, path) = temp_db("plugin_config");
    schema::ensure_schema(handle).unwrap();

    // 空 key 只建行，返回空对象
    breeze_core::db::plugin_config::save_value(handle, "rt", "", "").unwrap();
    let config = breeze_core::db::plugin_config::load_value(handle, "rt", "", "").unwrap();
    assert_eq!(config, Value::Object(Default::default()));

    // 逐 key 合并
    breeze_core::db::plugin_config::save_value(handle, "rt", "token", "\"abc\"").unwrap();
    breeze_core::db::plugin_config::save_value(handle, "rt", "n", "42").unwrap();
    let config = breeze_core::db::plugin_config::load_value(handle, "rt", "", "").unwrap();
    assert_eq!(config["token"], Value::String("abc".to_string()));
    assert_eq!(config["n"], Value::Number(42.into()));

    // 单 key 读取 + fallback
    assert_eq!(
        breeze_core::db::plugin_config::load_value(handle, "rt", "token", "\"\"").unwrap(),
        Value::String("abc".to_string())
    );
    assert_eq!(
        breeze_core::db::plugin_config::load_value(handle, "rt", "missing", "\"dflt\"").unwrap(),
        Value::String("dflt".to_string())
    );

    sql::close(handle).unwrap();
    let _ = std::fs::remove_file(path);
}
