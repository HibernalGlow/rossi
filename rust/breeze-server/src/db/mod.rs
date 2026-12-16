//! 服务端 SQLite 访问层。
//!
//! 注：因精力问题，`breeze-server` 与 Web / C/S 模式目前暂停推进，现有代码暂作保留。
//!
//! 复用 `breeze_core::db::sql`（连接注册表 + 表变更广播 + 参数化执行），
//! 在其上加一层强类型辅助：
//! - [`Db`]：打开数据库、跑 schema 迁移、按 JSON 参数读写；
//! - [`plugins`]：`PluginInfo` / `PluginScript` / `PluginConfig`；
//! - [`downloads`]：`UnifiedComicDownload` 与章节 / 分页元数据；
//! - [`userdata`]：收藏、历史、文件夹、链接、关注、阅读偏好等通用表；
//! - [`settings`]：服务端进程级设置（`app_meta` 键值表，例如运行时网络配置）。

pub mod downloads;
pub mod plugins;
pub mod settings;
pub mod userdata;

use std::path::{Path, PathBuf};

use anyhow::{Context, Result};
use breeze_core::db::{schema, sql};
use serde_json::Value;

/// 一个已打开并完成迁移的数据库。
///
/// `Clone` 只是复制句柄 id：连接由 `breeze_core::db::sql` 的句柄表统一持有，
/// 因此克隆出来的 `Db` 共享同一条主连接与同一个表变更总线。
#[derive(Clone, Debug)]
pub struct Db {
    handle: i64,
    path: PathBuf,
}

impl Db {
    /// 打开（必要时创建）数据库并跑完 schema 迁移。
    pub fn open(path: &Path) -> Result<Self> {
        if let Some(parent) = path.parent() {
            std::fs::create_dir_all(parent)
                .with_context(|| format!("failed to create {}", parent.display()))?;
        }
        let path_str = path
            .to_str()
            .with_context(|| format!("database path is not valid UTF-8: {}", path.display()))?;
        let handle = sql::open(path_str)
            .with_context(|| format!("failed to open SQLite database {}", path.display()))?;
        let db = Self {
            handle,
            path: path.to_path_buf(),
        };
        schema::ensure_schema(handle).context("failed to initialize SQLite schema")?;
        Ok(db)
    }

    pub fn handle(&self) -> i64 {
        self.handle
    }

    pub fn path(&self) -> &Path {
        &self.path
    }

    /// 当前 schema 版本（`PRAGMA user_version`）。
    pub fn schema_version(&self) -> Result<i64> {
        schema::read_user_version(self.handle)
    }

    /// 查询并返回 JSON 数组。
    pub fn rows(&self, sql_text: &str, params: &[Value]) -> Result<Vec<Value>> {
        let db = sql::get(self.handle)?;
        let raw = db
            .query_json(sql_text, &params_json(params))
            .with_context(|| format!("query failed: {sql_text}"))?;
        let value: Value = serde_json::from_str(&raw).context("parse query result JSON")?;
        Ok(value.as_array().cloned().unwrap_or_default())
    }

    /// 查询最多一行。
    pub fn row(&self, sql_text: &str, params: &[Value]) -> Result<Option<Value>> {
        Ok(self.rows(sql_text, params)?.into_iter().next())
    }

    /// 执行一条语句，返回受影响行数。
    pub fn execute(&self, sql_text: &str, params: &[Value]) -> Result<u64> {
        let db = sql::get(self.handle)?;
        let raw = db
            .execute(sql_text, &params_json(params))
            .with_context(|| format!("execute failed: {sql_text}"))?;
        let value: Value = serde_json::from_str(&raw).context("parse execute result JSON")?;
        Ok(value
            .get("changes")
            .and_then(Value::as_u64)
            .unwrap_or_default())
    }

    /// 执行多语句脚本（DDL / 迁移）。
    pub fn execute_script(&self, script: &str) -> Result<()> {
        sql::get(self.handle)?.execute_script(script)
    }

    pub fn close(&self) -> Result<()> {
        sql::close(self.handle)
    }
}

fn params_json(params: &[Value]) -> String {
    if params.is_empty() {
        return "[]".to_string();
    }
    Value::Array(params.to_vec()).to_string()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn opens_creates_and_migrates() {
        let dir = std::env::temp_dir().join("breeze_server_db_tests");
        std::fs::create_dir_all(&dir).unwrap();
        let path = dir.join(format!("open_{}.sqlite3", std::process::id()));
        let _ = std::fs::remove_file(&path);

        let db = Db::open(&path).unwrap();
        assert_eq!(
            db.schema_version().unwrap(),
            schema::CURRENT_SCHEMA_VERSION,
            "打开后应迁移到当前 schema 版本"
        );
        let rows = db
            .rows(
                "SELECT name FROM sqlite_master WHERE type = 'table' AND name = ?",
                &[Value::String("PluginInfo".to_string())],
            )
            .unwrap();
        assert_eq!(rows.len(), 1);
        db.close().unwrap();
        let _ = std::fs::remove_file(&path);
    }

    #[test]
    fn params_are_bound_not_interpolated() {
        let dir = std::env::temp_dir().join("breeze_server_db_tests");
        std::fs::create_dir_all(&dir).unwrap();
        let path = dir.join(format!("params_{}.sqlite3", std::process::id()));
        let _ = std::fs::remove_file(&path);
        let db = Db::open(&path).unwrap();

        let injected = "x'); DROP TABLE \"PluginInfo\"; --";
        let changes = db
            .execute(
                "INSERT INTO \"PluginInfo\" (\"uuid\", \"getInfoJson\") VALUES (?, ?)",
                &[
                    Value::String(injected.to_string()),
                    Value::String("{}".to_string()),
                ],
            )
            .unwrap();
        assert_eq!(changes, 1);
        let rows = db.rows("SELECT \"uuid\" FROM \"PluginInfo\"", &[]).unwrap();
        assert_eq!(rows.len(), 1);
        assert_eq!(rows[0]["uuid"], Value::String(injected.to_string()));
        db.close().unwrap();
        let _ = std::fs::remove_file(&path);
    }
}
