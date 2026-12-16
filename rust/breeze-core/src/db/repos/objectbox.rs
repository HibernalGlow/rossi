//! 旧 ObjectBox（LMDB）→ SQLite 的一次性导入。
//!
//! 旧库 schema 从 LMDB meta 行读取（[`crate::db::obx_reader`]），不依赖
//! `objectbox-model.json`；只按 [`legacy::LEGACY_COLUMNS`] 白名单插入，
//! 旧库缺列交给 SQL DEFAULT，并保留原 object id。
//!
//! 状态写在 `app_meta`：`done` / `none` / `started`。中途失败下次启动会清表重试。

use anyhow::{Context, Result};
use rusqlite::Connection;
use serde_json::{Map, Value};

use crate::db::repos::{self, legacy};
use crate::db::row;
use crate::db::sql;

/// `app_meta` 里的导入状态键。
pub const STATE_KEY: &str = "objectbox_import_state";

/// 导入报告键（诊断用，包含每张表实际写入行数）。
pub const REPORT_KEY: &str = "objectbox_import_report";

/// 一次性把旧 ObjectBox LMDB 数据导入 SQLite，返回 `{"state": "..."}` JSON。
///
/// 状态为 `done` 时是空操作；旧目录没有 `data.mdb` 时记为 `none`。
/// 归档 `data.mdb` 由调用方在成功后按需触发。
pub fn import(handle: i64, old_dir: &str) -> Result<String> {
    let state = read_state(handle)?;
    if state.as_deref() == Some("done") {
        return Ok(import_response("done", 0));
    }
    let data_file = std::path::Path::new(old_dir).join("data.mdb");
    if !data_file.exists() {
        write_state(handle, "none")?;
        return Ok(import_response("none", 0));
    }

    write_state(handle, "started")?;
    let snapshot = crate::db::obx_reader::read_objectbox_database(std::path::Path::new(old_dir))
        .with_context(|| format!("read legacy ObjectBox database {old_dir}"))?;
    let object_rows = snapshot.object_rows;
    let skipped_rows = snapshot.skipped_rows;
    let entities = snapshot.records;

    let mut imported = 0i64;
    let mut counts = Map::new();
    sql::in_transaction(handle, |conn| {
        // 上次可能中途失败；先清空全部业务表，避免重复主键。
        for (table, _) in legacy::LEGACY_COLUMNS {
            repos::conn_delete(conn, table, None, &[])?;
        }
        repos::conn_delete(conn, "PluginScript", None, &[])?;

        for (table, records) in &entities {
            let Some(columns) = legacy::legacy_columns(table) else {
                continue;
            };
            let mut count = 0i64;
            for record in records {
                if insert_legacy_record(conn, table, columns, record)? {
                    if *table == plugins_info_table() {
                        sync_plugin_script(conn, record)?;
                    }
                    imported += 1;
                    count += 1;
                }
            }
            counts.insert(table.clone(), Value::from(count));
        }

        let report = Value::Object(Map::from_iter([
            ("oldDir".to_string(), Value::from(old_dir)),
            ("objectRows".to_string(), Value::from(object_rows)),
            ("skippedRows".to_string(), Value::from(skipped_rows)),
            ("imported".to_string(), Value::from(imported)),
            ("entities".to_string(), Value::Object(counts.clone())),
        ]));
        write_meta(conn, STATE_KEY, "done")?;
        write_meta(conn, REPORT_KEY, &report.to_string())?;
        Ok(())
    })?;

    Ok(import_response("imported", imported))
}

/// 当前导入状态（`None` 表示从未跑过）。
pub fn state(handle: i64) -> Result<Option<String>> {
    read_state(handle)
}

fn import_response(state: &str, imported: i64) -> String {
    Value::Object(Map::from_iter([
        ("state".to_string(), Value::from(state)),
        ("imported".to_string(), Value::from(imported)),
    ]))
    .to_string()
}

fn plugins_info_table() -> &'static str {
    crate::db::repos::plugins::INFO_SPEC.table
}

/// 按白名单写入一条旧库记录；没有任何可写列时返回 `false`。
fn insert_legacy_record(
    conn: &Connection,
    table: &str,
    columns: &[&str],
    record: &Map<String, Value>,
) -> Result<bool> {
    // 旧库记录已经是列形态（date 为毫秒整数、List 为 JSON 数组），原样写入。
    let mut present: Vec<&str> = Vec::new();
    let mut params: Vec<Value> = Vec::new();
    for column in columns.iter().copied() {
        if let Some(value) = record.get(column) {
            present.push(column);
            params.push(value.clone());
        }
    }
    if present.is_empty() {
        return Ok(false);
    }
    let names = present
        .iter()
        .map(|column| row::quote(column))
        .collect::<Vec<_>>()
        .join(",");
    let statement = format!(
        "INSERT INTO {} ({names}) VALUES ({})",
        row::quote(table),
        row::in_placeholders(present.len())
    );
    repos::conn_execute(conn, &statement, &params)?;
    Ok(true)
}

/// `PluginInfo` 行里的脚本同步到 `PluginScript`（导入必须带 revision）。
fn sync_plugin_script(conn: &Connection, record: &Map<String, Value>) -> Result<()> {
    let uuid = record
        .get("uuid")
        .map(repos_value_text)
        .unwrap_or_default()
        .trim()
        .to_owned();
    let script = record
        .get("originScript")
        .map(repos_value_text)
        .unwrap_or_default();
    if uuid.is_empty() || script.trim().is_empty() {
        return Ok(());
    }
    let script_updated_at = match record.get("updatedAt") {
        Some(Value::Number(number)) => number.as_i64().unwrap_or(0),
        Some(other) => repos_value_text(other).trim().parse::<i64>().unwrap_or(0),
        None => 0,
    };
    repos::conn_execute(
        conn,
        "INSERT INTO \"PluginScript\" (\"uuid\",\"originScript\",\"revision\",\"scriptUpdatedAt\") \
         VALUES (?,?,?,?) ON CONFLICT(\"uuid\") DO UPDATE SET \
         \"originScript\"=excluded.\"originScript\",\"revision\"=excluded.\"revision\",\
         \"scriptUpdatedAt\"=excluded.\"scriptUpdatedAt\"",
        &[
            Value::from(uuid),
            Value::from(script),
            Value::from(uuid::Uuid::new_v4().to_string()),
            Value::from(script_updated_at),
        ],
    )?;
    Ok(())
}

fn repos_value_text(value: &Value) -> String {
    match value {
        Value::Null => String::new(),
        Value::String(text) => text.clone(),
        other => other.to_string(),
    }
}

fn read_state(handle: i64) -> Result<Option<String>> {
    Ok(repos::rows(
        handle,
        "SELECT \"value\" FROM app_meta WHERE \"key\"=?",
        &[Value::from(STATE_KEY)],
    )?
    .first()
    .map(|row| repos::column_text(row, "value")))
}

fn write_state(handle: i64, state: &str) -> Result<()> {
    repos::execute(
        handle,
        "INSERT INTO app_meta(key, value) VALUES(?, ?) \
         ON CONFLICT(key) DO UPDATE SET value = excluded.value",
        &[Value::from(STATE_KEY), Value::from(state)],
    )?;
    Ok(())
}

fn write_meta(conn: &Connection, key: &str, value: &str) -> Result<()> {
    repos::conn_execute(
        conn,
        "INSERT INTO app_meta(key, value) VALUES(?, ?) \
         ON CONFLICT(key) DO UPDATE SET value = excluded.value",
        &[Value::from(key), Value::from(value)],
    )?;
    Ok(())
}
