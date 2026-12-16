//! SQLite 行与模型 JSON 之间的列级转换。
//!
//! 数据库里 date 存 Unix 毫秒整数、bool 存 0/1、`List<String>` 与嵌套结构存
//! JSON 文本；而 `lib/object_box/model.dart` 的 `fromJson` / `toJson` 用的是
//! ISO 字符串、JSON bool、JSON 数组。仓库层读写都必须在这一层做形状还原，
//! 否则模型反序列化会拿到错误的类型。
//!
//! 每个实体用 [`EntitySpec`] 描述自己的列与列类型，通用 CRUD 由
//! [`crate::db::repos`] 基于它生成 SQL，不再有手写列清单。

use anyhow::{Result, bail};
use serde_json::{Map, Value};

/// Dart `DateTime.fromMillisecondsSinceEpoch(0, isUtc: true).toIso8601String()`。
pub const EPOCH_ISO: &str = "1970-01-01T00:00:00.000Z";

/// 一列在数据库里的存储形态（相对于模型 JSON 形态）。
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum ColumnKind {
    /// 文本原样存取（`String` / `String?`）。
    Text,
    /// 整数原样存取（`int` / `int?`）。
    Int,
    /// JSON 文本列：模型 `toJson` 已经是字符串，原样存取。
    JsonText,
    /// `List<String>` 列：写入前 `jsonEncode`，读取时解码成数组。
    StringList,
    /// 毫秒时间戳列（`DateTime`）。读取恒返回 ISO 字符串，0/null 视为 epoch。
    Date,
    /// 毫秒时间戳列（`DateTime?`）。读取 null/0 返回 JSON null。
    DateNullable,
    /// 0/1 列（`bool`）。读取 `0` 为 false，其余为 true。
    Bool,
}

/// 一张表的列描述：`id` 之外的列按 INSERT 顺序排列。
#[derive(Clone, Copy, Debug)]
pub struct EntitySpec {
    /// 实际表名（用于 SQL 拼接，来自静态常量而非请求）。
    pub table: &'static str,
    /// 非 `id` 列及其类型。
    pub columns: &'static [(&'static str, ColumnKind)],
}

impl EntitySpec {
    /// `INSERT INTO "t" ("a","b") VALUES (?,?)`。
    pub fn insert_sql(&self) -> String {
        let names = self.column_list();
        let marks = placeholders(self.columns.len());
        format!(
            "INSERT INTO {} ({names}) VALUES ({marks})",
            quote(self.table)
        )
    }

    /// 带 `id` 的 `INSERT ... ON CONFLICT("id") DO UPDATE SET`。
    pub fn upsert_sql(&self) -> String {
        let mut names = quote("id");
        if !self.columns.is_empty() {
            names.push(',');
            names.push_str(&self.column_list());
        }
        let marks = placeholders(self.columns.len() + 1);
        let assignments = self
            .columns
            .iter()
            .map(|(name, _)| format!("{q}=excluded.{q}", q = quote(name)))
            .collect::<Vec<_>>()
            .join(",");
        format!(
            "INSERT INTO {} ({names}) VALUES ({marks}) ON CONFLICT({}) DO UPDATE SET {assignments}",
            quote(self.table),
            quote("id"),
        )
    }

    /// 把一行数据库结果还原成模型 `fromJson` 需要的形状。
    ///
    /// 只转换行里实际存在的列：`SELECT` 投影（书架轻量行、插件元数据列）
    /// 缺少的字段保持缺失，由模型默认值兜底。
    pub fn normalize_row(&self, row: &mut Map<String, Value>) {
        for (name, kind) in self.columns {
            let Some(value) = row.get(*name) else {
                continue;
            };
            let converted = from_db_value(value, *kind);
            if let Some(slot) = row.get_mut(*name) {
                *slot = converted;
            }
        }
        // 模型里 `id` 是非空 int，缺列时必须补 0。
        row.entry("id".to_string()).or_insert(Value::from(0));
    }

    /// 把模型 `toJson()` 转成绑定参数。
    ///
    /// `include_id` 为 true 时第一位是 `id`（走 upsert），否则按
    /// [`Self::insert_sql`] 的列顺序。
    ///
    /// 模型里被 `@JsonKey(includeToJson: false)` 隐藏的列（如
    /// `ComicReadPreference.readMode`）不会出现在 JSON 里，此时按列类型取
    /// SQL 默认值，而不是写 NULL 撞 NOT NULL 约束。
    pub fn params(&self, value: &Value, include_id: bool) -> Result<Vec<Value>> {
        let object = value
            .as_object()
            .ok_or_else(|| anyhow::anyhow!("{} record must be a JSON object", self.table))?;
        let mut params = Vec::with_capacity(self.columns.len() + 1);
        if include_id {
            params.push(Value::from(record_id(object)));
        }
        for (name, kind) in self.columns {
            let raw = match object.get(*name) {
                Some(raw) => to_db_value(raw, *kind)?,
                None => missing_value(*kind),
            };
            params.push(raw);
        }
        Ok(params)
    }

    fn column_list(&self) -> String {
        self.columns
            .iter()
            .map(|(name, _)| quote(name))
            .collect::<Vec<_>>()
            .join(",")
    }
}

/// 读取模型 JSON 里的主键，缺失或 null 视为 0（新行）。
pub fn record_id(object: &Map<String, Value>) -> i64 {
    object
        .get("id")
        .and_then(Value::as_i64)
        .filter(|id| *id > 0)
        .unwrap_or(0)
}

/// 模型 JSON 里根本没有这一列时使用的绑定值（与建表默认值一致）。
fn missing_value(kind: ColumnKind) -> Value {
    match kind {
        ColumnKind::Int | ColumnKind::Bool | ColumnKind::Date => Value::from(0),
        ColumnKind::StringList => Value::from("[]"),
        ColumnKind::Text | ColumnKind::JsonText | ColumnKind::DateNullable => Value::Null,
    }
}

/// 模型 JSON 值 → SQLite 绑定值。
pub fn to_db_value(value: &Value, kind: ColumnKind) -> Result<Value> {
    Ok(match kind {
        ColumnKind::Text | ColumnKind::Int => match value {
            Value::Null => Value::Null,
            Value::String(_) | Value::Bool(_) | Value::Number(_) => value.clone(),
            other => Value::String(serde_json::to_string(other)?),
        },
        ColumnKind::JsonText => match value {
            Value::Null => Value::Null,
            Value::String(_) => value.clone(),
            other => Value::String(serde_json::to_string(other)?),
        },
        ColumnKind::StringList => match value {
            Value::Null => Value::String("[]".to_string()),
            Value::String(text) => {
                // 备份/同步里可能已经是 JSON 文本；保持原样，避免二次编码。
                Value::String(text.clone())
            }
            other => Value::String(serde_json::to_string(other)?),
        },
        ColumnKind::Date | ColumnKind::DateNullable => match value {
            Value::Null => Value::Null,
            Value::Number(number) => {
                let ms = number
                    .as_i64()
                    .ok_or_else(|| anyhow::anyhow!("date column got non-integer {number}"))?;
                Value::from(ms)
            }
            Value::String(text) => match iso_to_millis(text) {
                Some(ms) => Value::from(ms),
                None if text.trim().is_empty() => Value::from(0),
                None => bail!("unparseable date value: {text}"),
            },
            other => bail!("date column got {}", type_name(other)),
        },
        ColumnKind::Bool => match value {
            Value::Null => Value::from(0),
            Value::Bool(flag) => Value::from(i64::from(*flag)),
            Value::Number(number) => Value::from(i64::from(number.as_i64().unwrap_or(0) != 0)),
            Value::String(text) => Value::from(i64::from(text.trim().eq_ignore_ascii_case("true"))),
            other => bail!("bool column got {}", type_name(other)),
        },
    })
}

/// SQLite 列值 → 模型 JSON 形状。
pub fn from_db_value(value: &Value, kind: ColumnKind) -> Value {
    match kind {
        ColumnKind::Text | ColumnKind::Int | ColumnKind::JsonText => value.clone(),
        ColumnKind::StringList => Value::Array(string_list_from_db(value)),
        ColumnKind::Date => Value::String(millis_to_iso(date_millis(value).unwrap_or(0))),
        ColumnKind::DateNullable => match date_millis(value) {
            Some(ms) => Value::String(millis_to_iso(ms)),
            None => Value::Null,
        },
        ColumnKind::Bool => Value::Bool(bool_from_db(value)),
    }
}

/// 与 Dart `dateFromDb` 一致：null 与 0 都表示"没有时间"。
pub fn date_millis(value: &Value) -> Option<i64> {
    let ms = match value {
        Value::Number(number) => number.as_i64()?,
        Value::String(text) => text.parse::<i64>().ok()?,
        _ => return None,
    };
    (ms != 0).then_some(ms)
}

/// 与 Dart `boolFromDb` 一致：`true` 或非 0 数字都算真。
pub fn bool_from_db(value: &Value) -> bool {
    match value {
        Value::Bool(flag) => *flag,
        Value::Number(number) => number.as_i64().unwrap_or(0) != 0,
        _ => false,
    }
}

fn string_list_from_db(value: &Value) -> Vec<Value> {
    match value {
        Value::Null => Vec::new(),
        Value::Array(items) => items
            .iter()
            .map(|item| Value::String(json_scalar_to_string(item)))
            .collect(),
        Value::String(text) => {
            if text.is_empty() {
                return Vec::new();
            }
            match serde_json::from_str::<Value>(text) {
                Ok(Value::Array(items)) => items
                    .iter()
                    .map(|item| Value::String(json_scalar_to_string(item)))
                    .collect(),
                _ => Vec::new(),
            }
        }
        other => vec![Value::String(json_scalar_to_string(other))],
    }
}

fn json_scalar_to_string(value: &Value) -> String {
    match value {
        Value::String(text) => text.clone(),
        other => other.to_string(),
    }
}

/// 毫秒 → Dart `toIso8601String()` 的 UTC 形式。
pub fn millis_to_iso(ms: i64) -> String {
    chrono::DateTime::from_timestamp_millis(ms)
        .map(|time| time.format("%Y-%m-%dT%H:%M:%S%.3fZ").to_string())
        .unwrap_or_else(|| EPOCH_ISO.to_string())
}

/// ISO 8601 → 毫秒。
///
/// Dart 的 `toIso8601String()` 对本地时间不带时区后缀，因此除了 RFC 3339
/// 还要接受"无后缀按本地时间解释"的写法，语义与 `DateTime.toUtc()` 一致。
pub fn iso_to_millis(text: &str) -> Option<i64> {
    let trimmed = text.trim();
    if trimmed.is_empty() {
        return None;
    }
    if let Ok(time) = chrono::DateTime::parse_from_rfc3339(trimmed) {
        return Some(time.timestamp_millis());
    }
    let naive = chrono::NaiveDateTime::parse_from_str(trimmed, "%Y-%m-%dT%H:%M:%S%.f")
        .or_else(|_| chrono::NaiveDateTime::parse_from_str(trimmed, "%Y-%m-%dT%H:%M:%S"))
        .ok()?;
    let utc = chrono::TimeZone::from_utc_datetime(&chrono::Utc, &naive);
    Some(utc.timestamp_millis())
}

/// 当前 UTC 毫秒，与 Dart `DateTime.now().toUtc().millisecondsSinceEpoch` 等价。
pub fn now_millis() -> i64 {
    std::time::SystemTime::now()
        .duration_since(std::time::UNIX_EPOCH)
        .map(|elapsed| elapsed.as_millis() as i64)
        .unwrap_or(0)
}

fn type_name(value: &Value) -> &'static str {
    match value {
        Value::Null => "null",
        Value::Bool(_) => "bool",
        Value::Number(_) => "number",
        Value::String(_) => "string",
        Value::Array(_) => "array",
        Value::Object(_) => "object",
    }
}

fn placeholders(count: usize) -> String {
    vec!["?"; count].join(",")
}

/// `"name"` 加引号（列名/表名都来自静态常量）。
pub fn quote(identifier: &str) -> String {
    format!("\"{}\"", identifier.replace('"', "\"\""))
}

/// `IN (?,?,?)` 的占位符片段。
pub fn in_placeholders(count: usize) -> String {
    placeholders(count)
}

#[cfg(test)]
mod tests {
    use super::*;
    use serde_json::json;

    const DEMO: EntitySpec = EntitySpec {
        table: "Demo",
        columns: &[
            ("name", ColumnKind::Text),
            ("createdAt", ColumnKind::Date),
            ("deletedAt", ColumnKind::DateNullable),
            ("deleted", ColumnKind::Bool),
            ("tags", ColumnKind::StringList),
            ("cover", ColumnKind::JsonText),
        ],
    };

    #[test]
    fn insert_and_upsert_sql_cover_every_column() {
        assert_eq!(
            DEMO.insert_sql(),
            "INSERT INTO \"Demo\" (\"name\",\"createdAt\",\"deletedAt\",\"deleted\",\"tags\",\"cover\") \
             VALUES (?,?,?,?,?,?)"
        );
        assert!(
            DEMO.upsert_sql()
                .starts_with("INSERT INTO \"Demo\" (\"id\",\"name\"")
        );
        assert!(
            DEMO.upsert_sql()
                .contains("\"createdAt\"=excluded.\"createdAt\"")
        );
    }

    #[test]
    fn params_follow_the_column_kinds() {
        let params = DEMO
            .params(
                &json!({
                    "id": 7,
                    "name": "a",
                    "createdAt": "2026-01-02T03:04:05.000Z",
                    "deletedAt": null,
                    "deleted": true,
                    "tags": ["x", "y"],
                    "cover": "{\"id\":\"\"}",
                }),
                true,
            )
            .unwrap();
        assert_eq!(params[0], json!(7));
        assert_eq!(params[1], json!("a"));
        assert_eq!(params[2], json!(1767323045000i64));
        assert_eq!(params[3], Value::Null);
        assert_eq!(params[4], json!(1));
        assert_eq!(params[5], json!("[\"x\",\"y\"]"));
        assert_eq!(params[6], json!("{\"id\":\"\"}"));
    }

    #[test]
    fn normalize_row_restores_model_shape() {
        let mut row = json!({
            "id": 3,
            "name": "a",
            "createdAt": 1767323045000i64,
            "deletedAt": 0,
            "deleted": 1,
            "tags": "[\"x\",\"y\"]",
            "cover": "{\"id\":\"\"}",
        })
        .as_object()
        .unwrap()
        .clone();
        DEMO.normalize_row(&mut row);
        assert_eq!(row["createdAt"], json!("2026-01-02T03:04:05.000Z"));
        assert_eq!(row["deletedAt"], Value::Null);
        assert_eq!(row["deleted"], json!(true));
        assert_eq!(row["tags"], json!(["x", "y"]));
        assert_eq!(row["cover"], json!("{\"id\":\"\"}"));
    }

    #[test]
    fn normalize_row_keeps_missing_columns_missing() {
        let mut row = json!({ "name": "a" }).as_object().unwrap().clone();
        DEMO.normalize_row(&mut row);
        assert_eq!(row["id"], json!(0));
        assert!(!row.contains_key("createdAt"));
    }

    #[test]
    fn dates_round_trip_and_zero_is_epoch() {
        assert_eq!(millis_to_iso(0), EPOCH_ISO);
        assert_eq!(iso_to_millis(EPOCH_ISO), Some(0));
        assert_eq!(
            iso_to_millis("2026-01-02T03:04:05.000Z"),
            Some(1767323045000)
        );
        assert_eq!(millis_to_iso(1767323045000), "2026-01-02T03:04:05.000Z");
    }
}
