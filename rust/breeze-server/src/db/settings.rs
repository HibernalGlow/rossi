//! 服务端进程级设置：落在 `app_meta` 通用键值表。
//!
//! 用 `app_meta` 而不是 `UserSetting`：这张表本来就是无 schema 的 key-value，
//! 与 App 的用户设置互不影响，也不需要新增迁移分支。

use anyhow::{Context, Result};
use serde_json::Value;

use crate::db::Db;

/// 网络配置在 `app_meta` 里的键。
pub const NETWORK_CONFIG_KEY: &str = "server.network_config";

/// 读取网络配置快照；没存过时返回 `None`。
pub fn load_network_config(db: &Db) -> Result<Option<Value>> {
    let row = db.row(
        "SELECT \"value\" FROM app_meta WHERE \"key\" = ?",
        &[Value::String(NETWORK_CONFIG_KEY.to_string())],
    )?;
    let Some(row) = row else {
        return Ok(None);
    };
    let Some(text) = row.get("value").and_then(Value::as_str) else {
        return Ok(None);
    };
    if text.trim().is_empty() {
        return Ok(None);
    }
    let parsed: Value = serde_json::from_str(text)
        .with_context(|| format!("app_meta[{NETWORK_CONFIG_KEY}] is not valid JSON"))?;
    Ok(Some(parsed))
}

/// 写入网络配置快照（幂等覆盖）。
pub fn save_network_config(db: &Db, value: &Value) -> Result<()> {
    db.execute(
        "INSERT INTO app_meta (\"key\", \"value\") VALUES (?, ?) \
         ON CONFLICT(\"key\") DO UPDATE SET \"value\" = excluded.\"value\"",
        &[
            Value::String(NETWORK_CONFIG_KEY.to_string()),
            Value::String(value.to_string()),
        ],
    )?;
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;
    use serde_json::json;

    fn temp_db(tag: &str) -> (std::path::PathBuf, Db) {
        let dir = std::env::temp_dir().join("breeze_server_settings_tests");
        std::fs::create_dir_all(&dir).unwrap();
        let path = dir.join(format!("{tag}_{}.sqlite3", std::process::id()));
        let _ = std::fs::remove_file(&path);
        let db = Db::open(&path).unwrap();
        (path, db)
    }

    #[test]
    fn roundtrips_through_app_meta() {
        let (path, db) = temp_db("network_roundtrip");
        assert!(load_network_config(&db).unwrap().is_none());

        let value = json!({ "proxy": "http://127.0.0.1:7890", "tlsVerify": false });
        save_network_config(&db, &value).unwrap();
        assert_eq!(load_network_config(&db).unwrap(), Some(value.clone()));

        // 覆盖写而不是插入第二行。
        let next = json!({ "proxy": "", "tlsVerify": true });
        save_network_config(&db, &next).unwrap();
        assert_eq!(load_network_config(&db).unwrap(), Some(next));
        let rows = db
            .rows(
                "SELECT \"key\" FROM app_meta WHERE \"key\" = ?",
                &[Value::String(NETWORK_CONFIG_KEY.to_string())],
            )
            .unwrap();
        assert_eq!(rows.len(), 1);

        db.close().unwrap();
        let _ = std::fs::remove_file(&path);
    }
}
