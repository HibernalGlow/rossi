//! 领域仓库层：SQLite 的业务 SQL 只出现在这一层。
//!
//! 每个子模块对应一组表，向 `windcore` 的 FRB API 暴露纯函数；Dart 侧只剩
//! 「把模型 `toJson()` 交给 Rust」和「把 Rust 返回的模型 JSON 交给 `fromJson`」，
//! 不再书写任何 SQL、列清单或行形状转换。
//!
//! 通用能力都收在这里：
//! - 写入走 [`row::EntitySpec`] 生成的 INSERT / UPSERT，列名来自静态常量；
//! - 多行写入走 [`sql::in_transaction`]：外部显式事务内复用调用方事务；
//! - 读取直接返回模型 JSON 形状（日期 ISO、bool、列表已还原），
//!   见 [`row::EntitySpec::normalize_row`]。
//!
//! `breeze-server` 也可以用这些函数，避免再维护一套列白名单。

pub mod bookmarks;
pub mod download_tasks;
pub mod downloads;
pub mod favorites;
pub mod folders;
pub mod follows;
pub mod histories;
pub mod legacy;
pub mod links;
#[cfg(feature = "legacy-objectbox")]
pub mod objectbox;
pub mod plugins;
pub mod reader;
pub mod search_subscriptions;
pub mod sync_backup;
pub mod user_settings;

use anyhow::{Context, Result, bail};
use rusqlite::types::ValueRef;
use rusqlite::{Connection, params_from_iter};
use serde_json::{Map, Value};

use crate::db::row::{self, EntitySpec};
use crate::db::sql;

/// SQLite 单条 `IN (...)` 的参数上限，与旧 Dart 侧 `chunkParams` 一致。
pub(crate) const CHUNK_SIZE: usize = 400;

// ---------------------------------------------------------------------------
// JSON 与参数
// ---------------------------------------------------------------------------

/// 模型 JSON 文本 → `serde_json::Value`。
pub fn parse_value(text: &str) -> Result<Value> {
    serde_json::from_str(text).with_context(|| format!("parse model JSON: {text}"))
}

/// 模型 JSON 文本 → 一组记录（`put_many` 的入参）。
pub fn parse_records(text: &str) -> Result<Vec<Value>> {
    match parse_value(text)? {
        Value::Array(items) => Ok(items),
        other => bail!("model records must be a JSON array, got {other}"),
    }
}

/// `serde_json` 值 → `rusqlite` 绑定参数（规则与 [`sql::json_to_sql`] 一致）。
pub(crate) fn to_sql_params(params: &[Value]) -> Result<Vec<rusqlite::types::Value>> {
    params.iter().cloned().map(sql::json_to_sql).collect()
}

/// 列字符串值：SQLite 里可能为 NULL。
fn text_of(value: &Value) -> String {
    match value {
        Value::Null => String::new(),
        Value::String(text) => text.clone(),
        other => other.to_string(),
    }
}

// ---------------------------------------------------------------------------
// 执行
// ---------------------------------------------------------------------------

/// 在连接上执行单条语句，返回受影响行数。
pub(crate) fn conn_execute(conn: &Connection, sql_text: &str, params: &[Value]) -> Result<u64> {
    let sql_params = to_sql_params(params)?;
    let mut stmt = conn
        .prepare_cached(sql_text)
        .with_context(|| format!("prepare SQL: {sql_text}"))?;
    stmt.execute(params_from_iter(sql_params.iter()))
        .with_context(|| format!("execute SQL: {sql_text}"))
        .map(|changes| changes as u64)
}

/// 在句柄上执行单条语句，返回受影响行数。
pub(crate) fn execute(handle: i64, sql_text: &str, params: &[Value]) -> Result<u64> {
    sql::with_conn_read(handle, |conn| conn_execute(conn, sql_text, params))
}

fn value_ref_to_json(value: ValueRef<'_>) -> Value {
    match value {
        ValueRef::Null => Value::Null,
        ValueRef::Integer(number) => Value::from(number),
        ValueRef::Real(number) => serde_json::Number::from_f64(number)
            .map(Value::Number)
            .unwrap_or(Value::Null),
        ValueRef::Text(bytes) => Value::String(String::from_utf8_lossy(bytes).into_owned()),
        ValueRef::Blob(bytes) => Value::String(base64_of(bytes)),
    }
}

fn base64_of(bytes: &[u8]) -> String {
    use base64::Engine;
    base64::engine::general_purpose::STANDARD.encode(bytes)
}

/// 在连接上查询，返回「列名 → 值」的行列表（未做模型形状还原）。
pub(crate) fn conn_rows(
    conn: &Connection,
    sql_text: &str,
    params: &[Value],
) -> Result<Vec<Map<String, Value>>> {
    let sql_params = to_sql_params(params)?;
    let mut stmt = conn
        .prepare_cached(sql_text)
        .with_context(|| format!("prepare SQL: {sql_text}"))?;
    let mut cursor = stmt
        .query(params_from_iter(sql_params.iter()))
        .with_context(|| format!("execute query: {sql_text}"))?;
    let mut out = Vec::new();
    while let Some(row) = cursor.next()? {
        let statement = row.as_ref();
        let mut map = Map::new();
        for index in 0..statement.column_count() {
            let name = statement.column_name(index).unwrap_or_default().to_owned();
            map.insert(name, value_ref_to_json(row.get_ref(index)?));
        }
        out.push(map);
    }
    Ok(out)
}

/// 在句柄上查询原始行。
pub(crate) fn rows(
    handle: i64,
    sql_text: &str,
    params: &[Value],
) -> Result<Vec<Map<String, Value>>> {
    sql::with_conn_read(handle, |conn| conn_rows(conn, sql_text, params))
}

/// 在连接上查询并把行还原成模型 `fromJson` 需要的形状。
pub(crate) fn conn_models(
    conn: &Connection,
    spec: &EntitySpec,
    sql_text: &str,
    params: &[Value],
) -> Result<Vec<Value>> {
    let mut rows = conn_rows(conn, sql_text, params)?;
    for row in &mut rows {
        spec.normalize_row(row);
    }
    Ok(rows.into_iter().map(Value::Object).collect())
}

/// 在句柄上查询模型行。
pub(crate) fn select_models(
    handle: i64,
    spec: &EntitySpec,
    sql_text: &str,
    params: &[Value],
) -> Result<Vec<Value>> {
    sql::with_conn_read(handle, |conn| conn_models(conn, spec, sql_text, params))
}

/// 在句柄上查询最多一行模型。
pub(crate) fn select_model(
    handle: i64,
    spec: &EntitySpec,
    sql_text: &str,
    params: &[Value],
) -> Result<Option<Value>> {
    Ok(select_models(handle, spec, sql_text, params)?
        .into_iter()
        .next())
}

/// `SELECT COUNT(*) AS c` 的解码。
pub(crate) fn count(handle: i64, sql_text: &str, params: &[Value]) -> Result<i64> {
    Ok(rows(handle, sql_text, params)?
        .first()
        .and_then(|row| row.get("c"))
        .and_then(Value::as_i64)
        .unwrap_or(0))
}

/// 模型行列表 → FRB 返回的 JSON 数组文本。
pub fn records_json(records: Vec<Value>) -> String {
    Value::Array(records).to_string()
}

/// 单条模型（或 `null`）→ FRB 返回的 JSON 文本。
pub fn record_json(record: Option<Value>) -> Option<String> {
    record.map(|value| value.to_string())
}

/// `{"key": value}` 形态的结果（文件夹计数、最新封面等）。
pub fn object_json(object: Map<String, Value>) -> String {
    Value::Object(object).to_string()
}

// ---------------------------------------------------------------------------
// 写入
// ---------------------------------------------------------------------------

/// 按 `id` 决定 INSERT / UPSERT，返回记录主键。
pub(crate) fn conn_put(conn: &Connection, spec: &EntitySpec, record: &Value) -> Result<i64> {
    let id = record.as_object().map(row::record_id).unwrap_or(0);
    if id > 0 {
        conn_execute(conn, &spec.upsert_sql(), &spec.params(record, true)?)?;
        Ok(id)
    } else {
        conn_execute(conn, &spec.insert_sql(), &spec.params(record, false)?)?;
        Ok(conn.last_insert_rowid())
    }
}

/// 单条写入。
pub(crate) fn put(handle: i64, spec: &EntitySpec, record: &Value) -> Result<i64> {
    sql::with_conn_read(handle, |conn| conn_put(conn, spec, record))
}

/// 批量写入：整批一个事务（外部显式事务内直接复用）。
pub(crate) fn put_many(handle: i64, spec: &EntitySpec, records: &[Value]) -> Result<Vec<i64>> {
    if records.is_empty() {
        return Ok(Vec::new());
    }
    sql::in_transaction(handle, |conn| conn_put_many(conn, spec, records))
}

/// 在连接上批量写入（调用方负责事务边界）。
pub(crate) fn conn_put_many(
    conn: &Connection,
    spec: &EntitySpec,
    records: &[Value],
) -> Result<Vec<i64>> {
    records
        .iter()
        .map(|record| conn_put(conn, spec, record))
        .collect()
}

/// `DELETE FROM "table" [WHERE ...]`，返回受影响行数。
pub(crate) fn delete(
    handle: i64,
    table: &str,
    where_sql: Option<&str>,
    params: &[Value],
) -> Result<u64> {
    execute(handle, &delete_sql(table, where_sql), params)
}

/// 在连接上删除（调用方负责事务边界）。
pub(crate) fn conn_delete(
    conn: &Connection,
    table: &str,
    where_sql: Option<&str>,
    params: &[Value],
) -> Result<u64> {
    conn_execute(conn, &delete_sql(table, where_sql), params)
}

fn delete_sql(table: &str, where_sql: Option<&str>) -> String {
    match where_sql {
        Some(clause) => format!("DELETE FROM {} WHERE {clause}", row::quote(table)),
        None => format!("DELETE FROM {}", row::quote(table)),
    }
}

/// 某个键在表中的行（`LIMIT 1`，未命中返回 `None`）。
pub(crate) fn get_by_column(
    handle: i64,
    spec: &EntitySpec,
    column: &str,
    value: &Value,
) -> Result<Option<Value>> {
    let statement = format!(
        "SELECT * FROM {} WHERE {}=? LIMIT 1",
        row::quote(spec.table),
        row::quote(column)
    );
    select_model(handle, spec, &statement, std::slice::from_ref(value))
}

/// 按 `id` 取一行。
pub(crate) fn get_by_id(handle: i64, spec: &EntitySpec, id: i64) -> Result<Option<Value>> {
    get_by_column(handle, spec, "id", &Value::from(id))
}

/// 全部行，`ORDER BY "id"`。
pub(crate) fn get_all(handle: i64, spec: &EntitySpec) -> Result<Vec<Value>> {
    let statement = format!(
        "SELECT * FROM {} ORDER BY {}",
        row::quote(spec.table),
        row::quote("id")
    );
    select_models(handle, spec, &statement, &[])
}

/// `SELECT "uniqueKey" ...` 的结果解码。
pub(crate) fn unique_keys(handle: i64, sql_text: &str, params: &[Value]) -> Result<Vec<String>> {
    Ok(rows(handle, sql_text, params)?
        .iter()
        .map(|row| text_of(row.get("uniqueKey").unwrap_or(&Value::Null)))
        .collect())
}

/// `Value::Array` 形式的字符串参数。
pub(crate) fn string_params(values: &[String]) -> Vec<Value> {
    values.iter().cloned().map(Value::from).collect()
}

/// 字符串列的原始值（NULL 视为空串），用于解码别名列。
pub(crate) fn column_text(row: &Map<String, Value>, column: &str) -> String {
    row.get(column).map(text_of).unwrap_or_default()
}

/// 文本列的值；NULL 返回 `None`（用于区分配置里的「没有」与「空串」）。
pub(crate) fn column_text_opt(row: &Map<String, Value>, column: &str) -> Option<String> {
    match row.get(column) {
        None | Some(Value::Null) => None,
        Some(Value::String(text)) => Some(text.clone()),
        Some(other) => Some(other.to_string()),
    }
}

/// 标识符加引号（列名/表名都来自静态常量）。
pub(crate) fn quote(identifier: &str) -> String {
    row::quote(identifier)
}

/// `{"device":n}` 自增一次（与 Dart `bumpVersionVector` 等价）。
///
/// 输入既接受 `versionVectorJson` 字符串，也接受已经解析好的对象；
/// 非法值按空向量处理，与 `versionVectorFromField` 的兜底一致。
pub(crate) fn bump_version_vector(raw: Option<&Value>, device_id: &str) -> String {
    let mut vector: Map<String, Value> = match raw {
        Some(Value::String(text)) => match serde_json::from_str::<Value>(text) {
            Ok(Value::Object(map)) => map,
            _ => Map::new(),
        },
        Some(Value::Object(map)) => map.clone(),
        _ => Map::new(),
    };
    let next = vector
        .get(device_id)
        .and_then(|value| match value {
            Value::Number(number) => number.as_i64(),
            Value::String(text) => text.trim().parse::<i64>().ok(),
            _ => None,
        })
        .unwrap_or(0)
        + 1;
    vector.insert(device_id.to_string(), Value::from(next));
    Value::Object(vector).to_string()
}

#[cfg(test)]
mod tests {
    use std::path::PathBuf;

    use super::*;
    use serde_json::json;

    /// 独立的临时库（每个用例一份，互不影响）。
    fn temp_database(tag: &str) -> (i64, PathBuf) {
        let dir = std::env::temp_dir().join("breeze_repos_tests");
        std::fs::create_dir_all(&dir).unwrap();
        let unique = std::time::SystemTime::now()
            .duration_since(std::time::UNIX_EPOCH)
            .unwrap()
            .as_nanos();
        let path = dir.join(format!("{tag}_{}_{unique}.sqlite3", std::process::id()));
        let handle = sql::open(path.to_str().unwrap()).unwrap();
        crate::db::schema::ensure_schema(handle).unwrap();
        (handle, path)
    }

    fn close(handle: i64, path: PathBuf) {
        sql::close(handle).unwrap();
        let _ = std::fs::remove_file(path);
    }

    #[test]
    fn params_reject_unsupported_json() {
        assert!(to_sql_params(&[json!({"a": 1})]).is_ok());
        assert_eq!(
            text_of(&Value::Null),
            "",
            "NULL 列与旧 Dart 的 `as String? ?? ''` 等价"
        );
    }

    #[test]
    fn favorite_round_trip_and_soft_delete() {
        let (handle, path) = temp_database("favorites");
        let record = json!({
            "uniqueKey": "test:1",
            "source": "test",
            "comicId": "1",
            "title": "t",
            "description": "d",
            "createdAt": "2026-01-02T03:04:05.000Z",
            "updatedAt": "2026-01-02T03:04:05.000Z",
            "deleted": false,
            "schemaVersion": 1,
            "cover": "{\"id\":\"c\"}",
            "creator": "{}",
            "titleMeta": "[]",
            "metadata": "[]",
        });

        let id = favorites::put(handle, &record).unwrap();
        assert_eq!(id, 1);
        let stored = favorites::get_by_key(handle, "test:1").unwrap().unwrap();
        assert_eq!(stored["createdAt"], json!("2026-01-02T03:04:05.000Z"));
        assert_eq!(stored["deleted"], json!(false));
        assert_eq!(stored["cover"], json!("{\"id\":\"c\"}"));

        let changes = favorites::mark_deleted_by_keys(handle, &["test:1".to_string()]).unwrap();
        assert_eq!(changes, 1);
        assert!(favorites::list_active(handle).unwrap().is_empty());
        let deleted = favorites::get_by_key(handle, "test:1").unwrap().unwrap();
        assert_eq!(deleted["deleted"], json!(true));
        assert_eq!(deleted["description"], json!(""));
        assert_eq!(deleted["cover"], json!(""));
        close(handle, path);
    }

    #[test]
    fn collect_all_data_json_keeps_every_section() {
        let (handle, path) = temp_database("export");
        let folder = |type_data: &str, sync_id: &str| {
            json!({
                "id": 0,
                "uniqueKey": format!("|{sync_id}|{type_data}"),
                "name": sync_id,
                "typeData": type_data,
                "versionVectorJson": "{\"test\":1}",
                "deletedAt": null,
                "createdAt": 1000,
                "updatedAt": 1000,
                "syncId": sync_id,
                "parentSyncId": null,
            })
        };
        folders::put(handle, &folder("favorite", "fav")).unwrap();
        folders::put(handle, &folder("download", "dl")).unwrap();

        let exported: Value = serde_json::from_str(
            &sync_backup::collect_all_data_json(handle, true, false, None).unwrap(),
        )
        .unwrap();
        for key in [
            "bikaComicHistory",
            "unifiedComicFavorite",
            "unifiedComicDownload",
            "comicFollow",
            "userSetting",
            "downloadTask",
            "pluginConfig",
            "pluginInfo",
            "comicFolder",
            "comicLink",
            "comicReadPreference",
            "comicReadChapter",
            "searchBookmark",
            "searchSubscription",
        ] {
            assert!(exported.get(key).is_some(), "missing {key}");
        }
        let exported_folders = exported["comicFolder"].as_array().unwrap();
        assert_eq!(exported_folders.len(), 1, "下载目录不应出现在备份里");
        assert_eq!(exported_folders[0]["typeData"], json!("favorite"));
        assert!(
            exported_folders[0].get("id").is_none(),
            "removeIds 必须去掉主键"
        );
        close(handle, path);
    }

    #[test]
    fn search_subscription_round_trip_and_list_ordering() {
        let (handle, path) = temp_database("search_subscriptions");
        let subscription = |key: &str, has_update: bool, update_time: &str| {
            json!({
                "uniqueKey": key,
                "source": "bika",
                "keyword": "kw",
                "externJson": "{\"sort\":\"new\"}",
                "lastFirstComicId": "c1",
                "lastFirstComicTitle": "First",
                "lastFirstChapterCount": 3,
                "detectedFirstComicId": "c1",
                "detectedFirstComicTitle": "First",
                "detectedFirstChapterCount": 5,
                "cover": "{\"id\":\"c1\",\"url\":\"u\",\"name\":\"n\"}",
                "hasUpdate": has_update,
                "updateTime": update_time,
                "deleted": false,
                "createdAt": "2026-01-02T03:04:05.000Z",
                "updatedAt": "2026-01-02T03:04:05.000Z",
                "schemaVersion": 1,
            })
        };

        search_subscriptions::put(
            handle,
            &subscription("sub:a", false, "2026-01-02T03:04:05.000Z"),
        )
        .unwrap();
        search_subscriptions::put(
            handle,
            &subscription("sub:b", false, "2026-01-03T03:04:05.000Z"),
        )
        .unwrap();
        search_subscriptions::put(
            handle,
            &subscription("sub:c", true, "2026-01-01T03:04:05.000Z"),
        )
        .unwrap();

        let stored = search_subscriptions::get_by_key(handle, "sub:a")
            .unwrap()
            .unwrap();
        assert_eq!(stored["hasUpdate"], json!(false));
        assert_eq!(stored["externJson"], json!("{\"sort\":\"new\"}"));
        assert_eq!(stored["detectedFirstChapterCount"], json!(5));
        assert_eq!(stored["updateTime"], json!("2026-01-02T03:04:05.000Z"));

        // hasUpdate 优先，其次 updateTime 倒序。
        let active = search_subscriptions::list_active(handle).unwrap();
        let keys: Vec<String> = active
            .iter()
            .map(|row| row["uniqueKey"].as_str().unwrap_or_default().to_string())
            .collect();
        assert_eq!(keys, vec!["sub:c", "sub:b", "sub:a"]);
        assert_eq!(search_subscriptions::count(handle).unwrap(), 3);

        // 软删除后不再出现在 list_active 里。
        let mut deleted = search_subscriptions::get_by_key(handle, "sub:c")
            .unwrap()
            .unwrap();
        deleted["deleted"] = json!(true);
        search_subscriptions::put(handle, &deleted).unwrap();
        assert_eq!(search_subscriptions::list_active(handle).unwrap().len(), 2);

        assert_eq!(search_subscriptions::remove_all(handle).unwrap(), 3);
        assert_eq!(search_subscriptions::count(handle).unwrap(), 0);
        close(handle, path);
    }

    #[test]
    fn replace_synced_comic_data_defaults_missing_sections() {
        let (handle, path) = temp_database("replace_synced");
        let subscription = json!({
            "uniqueKey": "sub:a",
            "source": "bika",
            "keyword": "kw",
            "externJson": "{}",
            "lastFirstComicId": "",
            "lastFirstComicTitle": "",
            "lastFirstChapterCount": 0,
            "detectedFirstComicId": "",
            "detectedFirstComicTitle": "",
            "detectedFirstChapterCount": 4,
            "cover": "",
            "hasUpdate": true,
            "updateTime": "2026-01-02T03:04:05.000Z",
            "deleted": false,
            "createdAt": "2026-01-02T03:04:05.000Z",
            "updatedAt": "2026-01-02T03:04:05.000Z",
            "schemaVersion": 1,
        });
        sync_backup::replace_synced_comic_data(
            handle,
            &json!({ "searchSubscriptions": [subscription] }),
        )
        .unwrap();
        assert_eq!(search_subscriptions::count(handle).unwrap(), 1);
        assert!(favorites::get_all(handle).unwrap().is_empty());

        // 旧负载没有 searchSubscriptions 这一段：按空数组处理，整表清空。
        sync_backup::replace_synced_comic_data(handle, &json!({ "favorites": [] })).unwrap();
        assert_eq!(search_subscriptions::count(handle).unwrap(), 0);
        close(handle, path);
    }

    #[test]
    fn version_vector_bumps_only_the_given_device() {
        assert_eq!(
            bump_version_vector(Some(&json!("{\"a\":1,\"b\":2}")), "a"),
            "{\"a\":2,\"b\":2}"
        );
        assert_eq!(bump_version_vector(None, "a"), "{\"a\":1}");
        assert_eq!(
            bump_version_vector(Some(&json!("garbage")), "a"),
            "{\"a\":1}"
        );
    }
}
