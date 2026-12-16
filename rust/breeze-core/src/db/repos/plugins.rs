//! 插件元数据与配置：`PluginInfo` / `PluginScript` / `PluginConfig`。
//!
//! 脚本是独立表：列表、启用状态等只读元数据的场景不把大段 JS 带进查询。

use anyhow::Result;
use serde_json::Value;

use crate::db::repos;
use crate::db::row::{self, ColumnKind, EntitySpec};
use crate::db::sql;

/// `PluginInfo` 的表与列描述（脚本列不在本表）。
pub const INFO_SPEC: EntitySpec = EntitySpec {
    table: "PluginInfo",
    columns: &[
        ("version", ColumnKind::Text),
        ("insertedAt", ColumnKind::Date),
        ("updatedAt", ColumnKind::Date),
        ("isEnabled", ColumnKind::Bool),
        ("isDeleted", ColumnKind::Bool),
        ("uuid", ColumnKind::Text),
        ("lastLoadSuccess", ColumnKind::Bool),
        ("lastLoadError", ColumnKind::Text),
        ("deletedAt", ColumnKind::DateNullable),
        ("debug", ColumnKind::Bool),
        ("debugUrl", ColumnKind::Text),
        ("getInfoJson", ColumnKind::Text),
        ("sortOrder", ColumnKind::Int),
    ],
};

/// `PluginConfig` 的表与列描述。
pub const CONFIG_SPEC: EntitySpec = EntitySpec {
    table: "PluginConfig",
    columns: &[("name", ColumnKind::Text), ("config", ColumnKind::Text)],
};

/// 只读元数据的列投影（不含脚本表）。
const INFO_COLUMNS: &str = "\"id\",\"version\",\"insertedAt\",\"updatedAt\",\"isEnabled\",\
     \"isDeleted\",\"uuid\",\"lastLoadSuccess\",\"lastLoadError\",\"deletedAt\",\"debug\",\
     \"debugUrl\",\"getInfoJson\",\"sortOrder\"";

/// 元数据 + 脚本的 LEFT JOIN 投影。
const INFO_WITH_SCRIPT_SELECT: &str = "SELECT i.*, COALESCE(s.\"originScript\", '') AS \"originScript\", \
     COALESCE(s.\"scriptUpdatedAt\", 0) AS \"scriptUpdatedAt\" \
     FROM \"PluginInfo\" i LEFT JOIN \"PluginScript\" s ON s.\"uuid\"=i.\"uuid\"";

/// 内容不变时不更新：`revision` 是字节码缓存的键，同步/备份重写同一脚本
/// 不应让缓存失效。
const SCRIPT_UPSERT: &str = "INSERT INTO \"PluginScript\" \
     (\"uuid\",\"originScript\",\"revision\",\"scriptUpdatedAt\") VALUES (?,?,?,?) \
     ON CONFLICT(\"uuid\") DO UPDATE SET \"originScript\"=excluded.\"originScript\",\
     \"revision\"=excluded.\"revision\",\"scriptUpdatedAt\"=excluded.\"scriptUpdatedAt\" \
     WHERE \"originScript\" <> excluded.\"originScript\"";

const SCRIPT_DELETE: &str = "DELETE FROM \"PluginScript\" WHERE \"uuid\"=?";

// ---------------------------------------------------------------------------
// 插件元数据
// ---------------------------------------------------------------------------

/// 只读元数据，不 JOIN 脚本表。
pub fn list_infos(handle: i64) -> Result<Vec<Value>> {
    repos::select_models(
        handle,
        &INFO_SPEC,
        &format!("SELECT {INFO_COLUMNS} FROM \"PluginInfo\" ORDER BY \"id\""),
        &[],
    )
}

/// 同步/备份等确实需要脚本的场景：一次性把脚本和元数据取回。
pub fn list_infos_with_scripts(handle: i64) -> Result<Vec<Value>> {
    repos::select_models(
        handle,
        &INFO_SPEC,
        &format!("{INFO_WITH_SCRIPT_SELECT} ORDER BY i.\"id\""),
        &[],
    )
}

pub fn get_info_by_id(handle: i64, id: i64) -> Result<Option<Value>> {
    repos::select_model(
        handle,
        &INFO_SPEC,
        &format!("SELECT {INFO_COLUMNS} FROM \"PluginInfo\" WHERE \"id\"=? LIMIT 1"),
        &[Value::from(id)],
    )
}

pub fn get_info_by_uuid(handle: i64, uuid: &str) -> Result<Option<Value>> {
    repos::select_model(
        handle,
        &INFO_SPEC,
        &format!("SELECT {INFO_COLUMNS} FROM \"PluginInfo\" WHERE \"uuid\"=? LIMIT 1"),
        &[Value::from(uuid)],
    )
}

/// 元数据 + 脚本；仅在需要执行/比较脚本时使用。
pub fn get_info_with_script_by_uuid(handle: i64, uuid: &str) -> Result<Option<Value>> {
    repos::select_model(
        handle,
        &INFO_SPEC,
        &format!("{INFO_WITH_SCRIPT_SELECT} WHERE i.\"uuid\"=? LIMIT 1"),
        &[Value::from(uuid)],
    )
}

/// 按 uuid 读取脚本；不存在或为空时返回空串。
pub fn get_script_by_uuid(handle: i64, uuid: &str) -> Result<String> {
    Ok(repos::rows(
        handle,
        "SELECT \"originScript\" FROM \"PluginScript\" WHERE \"uuid\"=? LIMIT 1",
        &[Value::from(uuid)],
    )?
    .first()
    .map(|row| repos::column_text(row, "originScript"))
    .unwrap_or_default())
}

/// 当前脚本 revision；字节码缓存按它命名，脚本一变 revision 就变。
pub fn get_script_revision_by_uuid(handle: i64, uuid: &str) -> Result<String> {
    Ok(repos::rows(
        handle,
        "SELECT \"revision\" FROM \"PluginScript\" WHERE \"uuid\"=? LIMIT 1",
        &[Value::from(uuid)],
    )?
    .first()
    .map(|row| repos::column_text(row, "revision"))
    .unwrap_or_default())
}

pub fn list_deleted_infos(handle: i64) -> Result<Vec<Value>> {
    repos::select_models(
        handle,
        &INFO_SPEC,
        &format!("SELECT {INFO_COLUMNS} FROM \"PluginInfo\" WHERE \"isDeleted\"=1 ORDER BY \"id\""),
        &[],
    )
}

/// 只写元数据，不触碰 `PluginScript`。
pub fn put_info(handle: i64, record: &Value) -> Result<i64> {
    repos::put(handle, &INFO_SPEC, record)
}

/// 元数据 + 脚本一起写；安装、更新、恢复等场景使用。
pub fn put_info_with_script(handle: i64, record: &Value) -> Result<i64> {
    sql::in_transaction(handle, |conn| {
        let id = repos::conn_put(conn, &INFO_SPEC, record)?;
        let (uuid, script) = script_of(record);
        put_script_in(conn, uuid, script, script_updated_at(record))?;
        Ok(id)
    })
}

/// 只写元数据；脚本保持不变。
pub fn put_infos(handle: i64, records: &[Value]) -> Result<Vec<i64>> {
    repos::put_many(handle, &INFO_SPEC, records)
}

/// 元数据 + 脚本一起写；同步、备份恢复等场景使用。
pub fn put_infos_with_scripts(handle: i64, records: &[Value]) -> Result<Vec<i64>> {
    if records.is_empty() {
        return Ok(Vec::new());
    }
    sql::in_transaction(handle, |conn| conn_put_infos_with_scripts(conn, records))
}

/// 只写脚本；空脚本等价于删除脚本行。
pub fn put_script(handle: i64, uuid: &str, origin_script: &str) -> Result<u64> {
    if origin_script.trim().is_empty() {
        return remove_script_by_uuid(handle, uuid);
    }
    repos::execute(
        handle,
        SCRIPT_UPSERT,
        &[
            Value::from(uuid),
            Value::from(origin_script),
            Value::from(uuid::Uuid::new_v4().to_string()),
            Value::from(row::now_millis()),
        ],
    )
}

pub fn remove_script_by_uuid(handle: i64, uuid: &str) -> Result<u64> {
    repos::execute(handle, SCRIPT_DELETE, &[Value::from(uuid)])
}

pub fn remove_info_by_id(handle: i64, id: i64) -> Result<u64> {
    sql::in_transaction(handle, |conn| {
        repos::conn_execute(
            conn,
            "DELETE FROM \"PluginScript\" WHERE \"uuid\" IN \
             (SELECT \"uuid\" FROM \"PluginInfo\" WHERE \"id\"=?)",
            &[Value::from(id)],
        )?;
        repos::conn_execute(
            conn,
            "DELETE FROM \"PluginInfo\" WHERE \"id\"=?",
            &[Value::from(id)],
        )
    })
}

pub fn remove_infos_by_ids(handle: i64, ids: &[i64]) -> Result<u64> {
    if ids.is_empty() {
        return Ok(0);
    }
    let marks = row::in_placeholders(ids.len());
    let params = ids.iter().copied().map(Value::from).collect::<Vec<_>>();
    sql::in_transaction(handle, |conn| {
        repos::conn_execute(
            conn,
            &format!(
                "DELETE FROM \"PluginScript\" WHERE \"uuid\" IN \
                 (SELECT \"uuid\" FROM \"PluginInfo\" WHERE \"id\" IN ({marks}))"
            ),
            &params,
        )?;
        repos::conn_execute(
            conn,
            &format!("DELETE FROM \"PluginInfo\" WHERE \"id\" IN ({marks})"),
            &params,
        )
    })
}

pub fn remove_all_infos(handle: i64) -> Result<u64> {
    sql::in_transaction(handle, conn_remove_all_infos)
}

/// 在连接上清空插件元数据与脚本（备份导入的调用方自己管事务）。
pub(crate) fn conn_remove_all_infos(conn: &rusqlite::Connection) -> Result<u64> {
    repos::conn_execute(conn, "DELETE FROM \"PluginScript\"", &[])?;
    repos::conn_execute(conn, "DELETE FROM \"PluginInfo\"", &[])
}

/// 在连接上写元数据 + 脚本（备份导入的调用方自己管事务）。
pub(crate) fn conn_put_infos_with_scripts(
    conn: &rusqlite::Connection,
    records: &[Value],
) -> Result<Vec<i64>> {
    let mut ids = Vec::with_capacity(records.len());
    for record in records {
        ids.push(repos::conn_put(conn, &INFO_SPEC, record)?);
        let (uuid, script) = script_of(record);
        put_script_in(conn, uuid, script, script_updated_at(record))?;
    }
    Ok(ids)
}

/// 在连接上写插件配置（备份导入的调用方自己管事务）。
pub(crate) fn conn_put_configs(conn: &rusqlite::Connection, records: &[Value]) -> Result<Vec<i64>> {
    repos::conn_put_many(conn, &CONFIG_SPEC, records)
}

// ---------------------------------------------------------------------------
// 插件配置
// ---------------------------------------------------------------------------

pub fn list_configs(handle: i64) -> Result<Vec<Value>> {
    repos::get_all(handle, &CONFIG_SPEC)
}

pub fn get_config_by_id(handle: i64, id: i64) -> Result<Option<Value>> {
    repos::get_by_id(handle, &CONFIG_SPEC, id)
}

pub fn get_config_by_name(handle: i64, name: &str) -> Result<Option<Value>> {
    repos::get_by_column(handle, &CONFIG_SPEC, "name", &Value::from(name))
}

pub fn put_config(handle: i64, record: &Value) -> Result<i64> {
    repos::put(handle, &CONFIG_SPEC, record)
}

pub fn put_configs(handle: i64, records: &[Value]) -> Result<Vec<i64>> {
    repos::put_many(handle, &CONFIG_SPEC, records)
}

pub fn remove_config_by_ids(handle: i64, ids: &[i64]) -> Result<u64> {
    if ids.is_empty() {
        return Ok(0);
    }
    let params = ids.iter().copied().map(Value::from).collect::<Vec<_>>();
    repos::delete(
        handle,
        CONFIG_SPEC.table,
        Some(&format!("\"id\" IN ({})", row::in_placeholders(ids.len()))),
        &params,
    )
}

pub fn remove_config_by_name(handle: i64, name: &str) -> Result<u64> {
    repos::delete(
        handle,
        CONFIG_SPEC.table,
        Some("\"name\"=?"),
        &[Value::from(name)],
    )
}

pub fn remove_all_configs(handle: i64) -> Result<u64> {
    repos::delete(handle, CONFIG_SPEC.table, None, &[])
}

// ---------------------------------------------------------------------------
// 内部
// ---------------------------------------------------------------------------

fn script_of(record: &Value) -> (&str, &str) {
    let uuid = record
        .get("uuid")
        .and_then(Value::as_str)
        .unwrap_or_default();
    let script = record
        .get("originScript")
        .and_then(Value::as_str)
        .unwrap_or_default();
    (uuid, script)
}

/// 显式 `scriptUpdatedAt` 优先；安装/更新等新建对象用 `updatedAt` 兜底。
fn script_updated_at(record: &Value) -> i64 {
    let explicit = record
        .get("scriptUpdatedAt")
        .and_then(Value::as_i64)
        .unwrap_or(0);
    if explicit > 0 {
        return explicit;
    }
    record
        .get("updatedAt")
        .map(|value| row::to_db_value(value, ColumnKind::Date))
        .transpose()
        .ok()
        .flatten()
        .and_then(|value| value.as_i64())
        .unwrap_or(0)
}

fn put_script_in(
    conn: &rusqlite::Connection,
    uuid: &str,
    origin_script: &str,
    script_updated_at: i64,
) -> Result<()> {
    if origin_script.trim().is_empty() {
        repos::conn_execute(conn, SCRIPT_DELETE, &[Value::from(uuid)])?;
        return Ok(());
    }
    repos::conn_execute(
        conn,
        SCRIPT_UPSERT,
        &[
            Value::from(uuid),
            Value::from(origin_script),
            Value::from(uuid::Uuid::new_v4().to_string()),
            Value::from(script_updated_at),
        ],
    )?;
    Ok(())
}
