//! `UserSetting`：全局设置恒为单行（`id = 1`）。

use anyhow::Result;
use rusqlite::Connection;
use serde_json::{Map, Value};

use crate::db::repos;

const SELECT_SETTING: &str = "SELECT * FROM \"UserSetting\" WHERE \"id\"=1 LIMIT 1";

const UPSERT_SETTING: &str = "INSERT INTO \"UserSetting\" \
     (\"id\",\"globalSettingData\",\"bikaSettingData\",\"jmSettingData\",\"jmJwt\") \
     VALUES (1,?,?,?,?) ON CONFLICT(\"id\") DO UPDATE SET \
     \"globalSettingData\"=excluded.\"globalSettingData\",\
     \"bikaSettingData\"=excluded.\"bikaSettingData\",\
     \"jmSettingData\"=excluded.\"jmSettingData\",\"jmJwt\"=excluded.\"jmJwt\"";

const UPSERT_GLOBAL_DATA: &str = "INSERT INTO \"UserSetting\" (\"id\",\"globalSettingData\",\"jmJwt\") \
     VALUES (1,?, '') ON CONFLICT(\"id\") DO UPDATE SET \
     \"globalSettingData\"=excluded.\"globalSettingData\"";

/// 读取设置行（模型形状），未写入过时返回 `None`。
///
/// 模型 `fromJson` 会强制读取 `globalSetting` / `bikaSetting` / `jmSetting`
/// 三个对象，并在 setter 里回写对应的 `*SettingData` 文本；因此这里把三条
/// JSON 文本解析成对象一并返回，语义与旧 Dart 侧 `_decode` 完全一致。
pub fn get(handle: i64) -> Result<Option<Value>> {
    crate::db::sql::with_conn_read(handle, conn_get)
}

/// 覆盖 id=1 槽位：`id` 由 SQL 固定为 1，与模型里的 `id` 无关。
pub fn put(handle: i64, record: &Value) -> Result<()> {
    let column = |name: &str| -> Value {
        match record.get(name) {
            Some(value) if !value.is_null() => value.clone(),
            _ => Value::Null,
        }
    };
    let jm_jwt = match record.get("jmJwt") {
        Some(Value::String(text)) => Value::from(text.clone()),
        _ => Value::from(""),
    };
    repos::execute(
        handle,
        UPSERT_SETTING,
        &[
            column("globalSettingData"),
            column("bikaSettingData"),
            column("jmSettingData"),
            jm_jwt,
        ],
    )?;
    Ok(())
}

pub fn get_global_setting_data(handle: i64) -> Result<Option<String>> {
    Ok(repos::rows(
        handle,
        "SELECT \"globalSettingData\" FROM \"UserSetting\" WHERE \"id\"=1",
        &[],
    )?
    .first()
    .and_then(|row| row.get("globalSettingData").cloned())
    .and_then(|value| match value {
        Value::Null => None,
        Value::String(text) => Some(text),
        other => Some(other.to_string()),
    }))
}

pub fn put_global_setting_data(handle: i64, data: &str) -> Result<()> {
    repos::execute(handle, UPSERT_GLOBAL_DATA, &[Value::from(data)])?;
    Ok(())
}

/// 在连接上读取设置行（备份导出等调用方自管快照）。
pub(crate) fn conn_get(conn: &Connection) -> Result<Option<Value>> {
    let mut rows = repos::conn_rows(conn, SELECT_SETTING, &[])?;
    let Some(mut row) = rows.pop() else {
        return Ok(None);
    };
    for (text_column, object_column) in [
        ("globalSettingData", "globalSetting"),
        ("bikaSettingData", "bikaSetting"),
        ("jmSettingData", "jmSetting"),
    ] {
        let value = setting_object(row.get(text_column));
        row.insert(object_column.to_string(), value);
    }
    Ok(Some(Value::Object(row)))
}

/// `*SettingData` 文本 → 对象；缺失或非法时给空对象（与 `_settingMap` 一致）。
fn setting_object(raw: Option<&Value>) -> Value {
    let Some(Value::String(text)) = raw else {
        return Value::Object(Map::new());
    };
    if text.trim().is_empty() {
        return Value::Object(Map::new());
    }
    match serde_json::from_str::<Value>(text) {
        Ok(Value::Object(map)) => Value::Object(map),
        _ => Value::Object(Map::new()),
    }
}
