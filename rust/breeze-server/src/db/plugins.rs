//! 插件元数据 / 脚本 / 配置的持久化。
//!
//! 表结构与 Dart 侧 `PluginRepository` 完全一致：
//! - `PluginInfo`：元数据（不含大段 JS）；
//! - `PluginScript`：插件源码 + revision（字节码缓存键）；
//! - `PluginConfig`：插件配置对象（读写语义复用 `breeze_core::db::plugin_config`）。

use anyhow::{Context, Result};
use breeze_core::builtin_plugins::{BUILTIN_PLUGINS, builtin_bundle};
use breeze_core::db::plugin_config;
use serde::{Deserialize, Serialize};
use serde_json::{Map, Value, json};
use xxhash_rust::xxh3::xxh3_128;

use crate::db::Db;

pub const INFO_TABLE: &str = "PluginInfo";
pub const SCRIPT_TABLE: &str = "PluginScript";
pub const CONFIG_TABLE: &str = "PluginConfig";

/// 列表 / 详情共用的列（都带 `i.` 前缀：`PluginInfo` 与 `PluginScript` 都叫 `uuid`）。
const INFO_COLUMNS: &str = "i.\"id\",i.\"uuid\",i.\"version\",i.\"insertedAt\",i.\"updatedAt\",\
i.\"isEnabled\",i.\"isDeleted\",i.\"lastLoadSuccess\",i.\"lastLoadError\",i.\"deletedAt\",\
i.\"debug\",i.\"debugUrl\",i.\"getInfoJson\",i.\"sortOrder\"";

/// 插件元数据（列表与详情共用，不含脚本正文）。
#[derive(Clone, Debug, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct PluginInfo {
    pub id: i64,
    pub uuid: String,
    pub name: String,
    pub version: String,
    pub is_enabled: bool,
    pub is_deleted: bool,
    pub debug: bool,
    pub debug_url: Option<String>,
    pub sort_order: Option<i64>,
    pub inserted_at: i64,
    pub updated_at: i64,
    pub last_load_success: bool,
    pub last_load_error: Option<String>,
    /// `getInfoJson` 解析结果（插件返回的 getInfo 内容）。
    pub info: Value,
    pub script_revision: String,
    pub script_updated_at: i64,
    pub has_script: bool,
}

/// 安装 / 更新插件的请求体。
#[derive(Clone, Debug, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct InstallRequest {
    pub uuid: String,
    #[serde(default)]
    pub name: Option<String>,
    #[serde(default)]
    pub version: Option<String>,
    #[serde(default)]
    pub script: String,
    #[serde(default)]
    pub revision: Option<String>,
    #[serde(default)]
    pub debug: bool,
    #[serde(default)]
    pub debug_url: Option<String>,
    #[serde(default = "default_true")]
    pub is_enabled: bool,
}

/// 部分更新。
#[derive(Clone, Debug, Default, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct PluginPatch {
    #[serde(default)]
    pub name: Option<String>,
    #[serde(default)]
    pub version: Option<String>,
    #[serde(default)]
    pub is_enabled: Option<bool>,
    #[serde(default)]
    pub debug: Option<bool>,
    #[serde(default)]
    pub debug_url: Option<String>,
    #[serde(default)]
    pub sort_order: Option<i64>,
    #[serde(default)]
    pub script: Option<String>,
}

fn default_true() -> bool {
    true
}

/// 脚本 revision：稳定 hash，脚本变了 revision 就变（字节码缓存随之失效）。
pub fn script_revision(script: &str) -> String {
    xxh3_128(script.as_bytes()).to_string()
}

/// 当前 UTC 毫秒。与 App 侧共用 `breeze_core::db::row` 的实现。
pub fn now_millis() -> i64 {
    breeze_core::db::row::now_millis()
}

/// 首次启动时把内置插件（Bika / 禁漫）写进库。
///
/// 只在 uuid 不存在时插入，已有记录（用户可能改过开关或升级过脚本）保持不动。
pub fn seed_builtins(db: &Db) -> Result<usize> {
    let mut inserted = 0;
    for plugin in BUILTIN_PLUGINS {
        if get(db, plugin.uuid)?.is_some() {
            continue;
        }
        let info = json!({
            "name": plugin.name,
            "uuid": plugin.uuid,
            "version": "",
            "bundled": true,
        });
        let request = InstallRequest {
            uuid: plugin.uuid.to_string(),
            name: Some(plugin.name.to_string()),
            version: None,
            script: plugin.bundle_js.to_string(),
            revision: None,
            debug: false,
            debug_url: None,
            is_enabled: true,
        };
        install_with_info(db, &request, info)?;
        inserted += 1;
    }
    Ok(inserted)
}

/// 安装或升级插件（元数据由 `getInfoJson` 驱动）。
pub fn install(db: &Db, request: &InstallRequest) -> Result<PluginInfo> {
    let info = json!({
        "name": request.name.clone().unwrap_or_else(|| request.uuid.clone()),
        "uuid": request.uuid,
        "version": request.version.clone().unwrap_or_default(),
    });
    install_with_info(db, request, info)
}

fn install_with_info(db: &Db, request: &InstallRequest, info: Value) -> Result<PluginInfo> {
    let uuid = request.uuid.trim();
    if uuid.is_empty() {
        anyhow::bail!("plugin uuid must not be empty");
    }
    let now = now_millis();
    let existing = get(db, uuid)?;
    let inserted_at = existing
        .as_ref()
        .map(|item| item.inserted_at)
        .unwrap_or(now);

    db.execute(
        &format!(
            "INSERT INTO \"{INFO_TABLE}\" \
             (\"uuid\",\"version\",\"insertedAt\",\"updatedAt\",\"isEnabled\",\"isDeleted\",\
              \"lastLoadSuccess\",\"lastLoadError\",\"deletedAt\",\"debug\",\"debugUrl\",\
              \"getInfoJson\",\"sortOrder\") \
             VALUES (?,?,?,?,?,0,0,NULL,NULL,?,?,?,?) \
             ON CONFLICT(\"uuid\") DO UPDATE SET \
              \"version\"=excluded.\"version\",\"updatedAt\"=excluded.\"updatedAt\",\
              \"isEnabled\"=excluded.\"isEnabled\",\"isDeleted\"=0,\"deletedAt\"=NULL,\
              \"debug\"=excluded.\"debug\",\"debugUrl\"=excluded.\"debugUrl\",\
              \"getInfoJson\"=excluded.\"getInfoJson\",\"sortOrder\"=excluded.\"sortOrder\""
        ),
        &[
            Value::String(uuid.to_string()),
            Value::String(request.version.clone().unwrap_or_default()),
            json!(inserted_at),
            json!(now),
            json!(i64::from(request.is_enabled)),
            json!(i64::from(request.debug)),
            request
                .debug_url
                .clone()
                .map(Value::String)
                .unwrap_or(Value::Null),
            Value::String(info.to_string()),
            Value::Null,
        ],
    )
    .context("upsert PluginInfo")?;

    if !request.script.trim().is_empty() {
        let revision = request
            .revision
            .clone()
            .unwrap_or_else(|| script_revision(&request.script));
        db.execute(
            "INSERT INTO \"PluginScript\" (\"uuid\",\"originScript\",\"revision\",\"scriptUpdatedAt\") \
             VALUES (?,?,?,?) \
             ON CONFLICT(\"uuid\") DO UPDATE SET \
              \"originScript\"=excluded.\"originScript\",\"revision\"=excluded.\"revision\",\
              \"scriptUpdatedAt\"=excluded.\"scriptUpdatedAt\"",
            &[
                Value::String(uuid.to_string()),
                Value::String(request.script.clone()),
                Value::String(revision),
                json!(now),
            ],
        )
        .context("upsert PluginScript")?;
    }

    get(db, uuid)?.context("plugin disappeared after install")
}

/// 全部插件（默认跳过已删除）。
pub fn list(db: &Db, include_deleted: bool) -> Result<Vec<PluginInfo>> {
    let filter = if include_deleted {
        ""
    } else {
        " WHERE i.\"isDeleted\" = 0"
    };
    let sql = format!(
        "SELECT {INFO_COLUMNS}, COALESCE(s.\"revision\", '') AS \"revision\", \
         COALESCE(s.\"scriptUpdatedAt\", 0) AS \"scriptUpdatedAt\", \
         CASE WHEN s.\"uuid\" IS NULL THEN 0 ELSE 1 END AS \"hasScript\" \
         FROM \"{INFO_TABLE}\" i LEFT JOIN \"{SCRIPT_TABLE}\" s ON s.\"uuid\" = i.\"uuid\"{filter} \
         ORDER BY COALESCE(i.\"sortOrder\", 0), i.\"id\""
    );
    Ok(db
        .rows(&sql, &[])?
        .into_iter()
        .map(plugin_from_row)
        .collect())
}

/// 单个插件。
pub fn get(db: &Db, uuid: &str) -> Result<Option<PluginInfo>> {
    let sql = format!(
        "SELECT {INFO_COLUMNS}, COALESCE(s.\"revision\", '') AS \"revision\", \
         COALESCE(s.\"scriptUpdatedAt\", 0) AS \"scriptUpdatedAt\", \
         CASE WHEN s.\"uuid\" IS NULL THEN 0 ELSE 1 END AS \"hasScript\" \
         FROM \"{INFO_TABLE}\" i LEFT JOIN \"{SCRIPT_TABLE}\" s ON s.\"uuid\" = i.\"uuid\" \
         WHERE i.\"uuid\" = ?"
    );
    Ok(db
        .row(&sql, &[Value::String(uuid.to_string())])?
        .map(plugin_from_row))
}

/// 插件源码（`PluginScript.originScript`）。
pub fn script_source(db: &Db, uuid: &str) -> Result<Option<String>> {
    if let Some(row) = db.row(
        "SELECT \"originScript\" FROM \"PluginScript\" WHERE \"uuid\" = ?",
        &[Value::String(uuid.to_string())],
    )? {
        return Ok(Some(
            row.get("originScript")
                .and_then(Value::as_str)
                .unwrap_or_default()
                .to_string(),
        ));
    }
    // 没有落库脚本的内置插件直接吃打包进二进制的 bundle。
    Ok(builtin_bundle(uuid).map(str::to_string))
}

/// 局部更新插件字段（脚本可选）。
pub fn patch(db: &Db, uuid: &str, patch: &PluginPatch) -> Result<PluginInfo> {
    let current = get(db, uuid)?.with_context(|| format!("unknown plugin {uuid}"))?;
    let now = now_millis();
    let mut info = match current.info.clone() {
        Value::Object(map) => map,
        _ => Map::new(),
    };
    if let Some(name) = patch.name.clone() {
        info.insert("name".to_string(), Value::String(name));
    }
    if let Some(version) = patch.version.clone() {
        info.insert("version".to_string(), Value::String(version));
    }

    db.execute(
        &format!(
            "UPDATE \"{INFO_TABLE}\" SET \"updatedAt\" = ?, \"getInfoJson\" = ?, \
             \"isEnabled\" = COALESCE(?, \"isEnabled\"), \"debug\" = COALESCE(?, \"debug\"), \
             \"debugUrl\" = COALESCE(?, \"debugUrl\"), \"sortOrder\" = COALESCE(?, \"sortOrder\"), \
             \"version\" = COALESCE(?, \"version\") WHERE \"uuid\" = ?"
        ),
        &[
            json!(now),
            Value::String(Value::Object(info).to_string()),
            patch
                .is_enabled
                .map_or(Value::Null, |v| json!(i64::from(v))),
            patch.debug.map_or(Value::Null, |v| json!(i64::from(v))),
            patch
                .debug_url
                .clone()
                .map(Value::String)
                .unwrap_or(Value::Null),
            patch.sort_order.map_or(Value::Null, |v| json!(v)),
            patch
                .version
                .clone()
                .map(Value::String)
                .unwrap_or(Value::Null),
            Value::String(uuid.to_string()),
        ],
    )
    .context("update PluginInfo")?;

    if let Some(script) = patch.script.clone() {
        if !script.trim().is_empty() {
            db.execute(
                "INSERT INTO \"PluginScript\" (\"uuid\",\"originScript\",\"revision\",\"scriptUpdatedAt\") \
                 VALUES (?,?,?,?) ON CONFLICT(\"uuid\") DO UPDATE SET \
                 \"originScript\"=excluded.\"originScript\",\"revision\"=excluded.\"revision\",\
                 \"scriptUpdatedAt\"=excluded.\"scriptUpdatedAt\"",
                &[
                    Value::String(uuid.to_string()),
                    Value::String(script.clone()),
                    Value::String(script_revision(&script)),
                    json!(now),
                ],
            )
            .context("update PluginScript")?;
        }
    }

    get(db, uuid)?.with_context(|| format!("unknown plugin {uuid}"))
}

/// 软删除：留墓碑 + 清脚本 / 配置（与 Dart 侧行为一致）。
pub fn soft_delete(db: &Db, uuid: &str) -> Result<bool> {
    let now = now_millis();
    let changes = db.execute(
        &format!(
            "UPDATE \"{INFO_TABLE}\" SET \"isDeleted\" = 1, \"isEnabled\" = 0, \
             \"deletedAt\" = ?, \"updatedAt\" = ? WHERE \"uuid\" = ? AND \"isDeleted\" = 0"
        ),
        &[json!(now), json!(now), Value::String(uuid.to_string())],
    )?;
    db.execute(
        "DELETE FROM \"PluginScript\" WHERE \"uuid\" = ?",
        &[Value::String(uuid.to_string())],
    )?;
    Ok(changes > 0)
}

/// 读取插件配置对象。
pub fn config_get(db: &Db, uuid: &str) -> Result<Value> {
    plugin_config::load_value(db.handle(), uuid, "", "")
}

/// 整体覆盖插件配置对象。
///
/// 逐 key 合并写入（`PluginConfig` 没有唯一索引，逐 key 复用已经过测试的
/// 读-改-写语义），空对象只保证行存在。
pub fn config_put(db: &Db, uuid: &str, config: &Value) -> Result<Value> {
    let Value::Object(map) = config else {
        anyhow::bail!("plugin config must be a JSON object");
    };
    plugin_config::save_value(db.handle(), uuid, "", "")?;
    for (key, value) in map {
        plugin_config::save_value(db.handle(), uuid, key, &value.to_string())?;
    }
    config_get(db, uuid)
}

fn plugin_from_row(row: Value) -> PluginInfo {
    let uuid = row
        .get("uuid")
        .and_then(Value::as_str)
        .unwrap_or_default()
        .to_string();
    let info = row
        .get("getInfoJson")
        .and_then(Value::as_str)
        .and_then(|raw| serde_json::from_str::<Value>(raw).ok())
        .filter(|value| value.is_object())
        .unwrap_or_else(|| Value::Object(Map::new()));
    let name = info
        .get("name")
        .and_then(Value::as_str)
        .map(str::to_string)
        .or_else(|| {
            BUILTIN_PLUGINS
                .iter()
                .find(|plugin| plugin.uuid == uuid && !uuid.is_empty())
                .map(|plugin| plugin.name.to_string())
        })
        .unwrap_or_else(|| uuid.clone());
    PluginInfo {
        id: row.get("id").and_then(Value::as_i64).unwrap_or_default(),
        uuid,
        name,
        version: string_field(&row, "version"),
        is_enabled: flag(&row, "isEnabled"),
        is_deleted: flag(&row, "isDeleted"),
        debug: flag(&row, "debug"),
        debug_url: row
            .get("debugUrl")
            .and_then(Value::as_str)
            .map(str::to_string),
        sort_order: row.get("sortOrder").and_then(Value::as_i64),
        inserted_at: row
            .get("insertedAt")
            .and_then(Value::as_i64)
            .unwrap_or_default(),
        updated_at: row
            .get("updatedAt")
            .and_then(Value::as_i64)
            .unwrap_or_default(),
        last_load_success: flag(&row, "lastLoadSuccess"),
        last_load_error: row
            .get("lastLoadError")
            .and_then(Value::as_str)
            .map(str::to_string),
        info,
        script_revision: string_field(&row, "revision"),
        script_updated_at: row
            .get("scriptUpdatedAt")
            .and_then(Value::as_i64)
            .unwrap_or_default(),
        has_script: flag(&row, "hasScript"),
    }
}

fn string_field(row: &Value, key: &str) -> String {
    row.get(key)
        .and_then(Value::as_str)
        .unwrap_or_default()
        .to_string()
}

fn flag(row: &Value, key: &str) -> bool {
    row.get(key).and_then(Value::as_i64).unwrap_or_default() != 0
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::test_support::temp_db;

    #[test]
    fn seeds_builtins_once() {
        let (db, path) = temp_db("plugins_seed");
        assert_eq!(seed_builtins(&db).unwrap(), 2);
        assert_eq!(seed_builtins(&db).unwrap(), 0);

        let plugins = list(&db, false).unwrap();
        assert_eq!(plugins.len(), 2);
        assert!(plugins.iter().all(|plugin| plugin.has_script));
        assert!(
            plugins
                .iter()
                .any(|plugin| plugin.uuid == breeze_core::builtin_plugins::BIKA_PLUGIN_UUID)
        );

        let script = script_source(&db, breeze_core::builtin_plugins::JM_PLUGIN_UUID)
            .unwrap()
            .unwrap();
        assert!(!script.is_empty());
        db.close().unwrap();
        let _ = std::fs::remove_file(path);
    }

    #[test]
    fn install_patch_and_delete() {
        let (db, path) = temp_db("plugins_crud");
        let info = install(
            &db,
            &InstallRequest {
                uuid: "test-uuid".to_string(),
                name: Some("Test".to_string()),
                version: Some("1.0.0".to_string()),
                script: "exports.getInfo = () => ({name: 'Test'})".to_string(),
                revision: None,
                debug: false,
                debug_url: None,
                is_enabled: true,
            },
        )
        .unwrap();
        assert_eq!(info.name, "Test");
        assert_eq!(info.version, "1.0.0");
        assert!(info.is_enabled);
        assert!(info.has_script);

        let patched = patch(
            &db,
            "test-uuid",
            &PluginPatch {
                is_enabled: Some(false),
                ..Default::default()
            },
        )
        .unwrap();
        assert!(!patched.is_enabled);

        config_put(&db, "test-uuid", &json!({"token": "abc", "n": 1})).unwrap();
        let config = config_get(&db, "test-uuid").unwrap();
        assert_eq!(config["token"], json!("abc"));
        assert_eq!(config["n"], json!(1));

        assert!(soft_delete(&db, "test-uuid").unwrap());
        assert!(get(&db, "test-uuid").unwrap().unwrap().is_deleted);
        assert!(script_source(&db, "test-uuid").unwrap().is_none());
        assert_eq!(list(&db, false).unwrap().len(), 0);
        db.close().unwrap();
        let _ = std::fs::remove_file(path);
    }

    #[test]
    fn revision_changes_with_script() {
        assert_eq!(script_revision("a"), script_revision("a"));
        assert_ne!(script_revision("a"), script_revision("b"));
    }
}
