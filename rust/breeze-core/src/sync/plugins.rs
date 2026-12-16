//! 插件同步块的字段级合并。
//!
//! 与 Dart `plugin_sync_merge.dart` 一一对应：插件条目里混着两类状态，
//!
//! - 脚本组：`version` / `originScript` / `scriptUpdatedAt` / `getInfoJson`；
//! - 元数据组：启停、排序、调试、加载结果、`updatedAt` 等。
//!
//! 脚本组按 `scriptUpdatedAt`（旧负载回退 `updatedAt`）单独 LWW，避免某台
//! 设备只是「加载得晚」刷新了 `updatedAt` 就把别人更新的脚本覆盖掉；元数据组
//! 仍按 `updatedAt` 整组 LWW。

use anyhow::Result;
use serde_json::{Map, Value, json};
use std::collections::{BTreeMap, BTreeSet};

use crate::db::repos::{self, plugins};
use crate::db::row;
use crate::db::sql;

/// 参与脚本组 LWW 的字段。
const SCRIPT_FIELDS: [&str; 4] = ["version", "originScript", "scriptUpdatedAt", "getInfoJson"];

/// 插件块在同步负载里的名字。
pub const PLUGINS_BLOCK_NAME: &str = "plugins";

/// 插件元数据的新旧：`updatedAt` / `insertedAt` 取较大者。
pub fn plugin_info_updated_at_ms(item: &Value) -> i64 {
    let updated = value_ms(item.get("updatedAt"));
    let inserted = value_ms(item.get("insertedAt"));
    updated.max(inserted)
}

/// 脚本的新旧；旧负载没有 `scriptUpdatedAt` 时回退到 `updatedAt`。
pub fn plugin_script_updated_at_ms(item: &Value) -> i64 {
    let explicit = value_ms(item.get("scriptUpdatedAt"));
    if explicit > 0 {
        return explicit;
    }
    value_ms(item.get("updatedAt"))
}

pub fn plugin_info_has_script(item: &Value) -> bool {
    !text_field(item, "originScript").trim().is_empty()
}

/// 给带脚本的条目补上显式 `scriptUpdatedAt`；旧负载按 `updatedAt` 归一。
pub fn normalize_plugin_info_entry(item: &Value) -> Value {
    let mut out = item.clone();
    if plugin_info_has_script(&out) {
        if value_ms(out.get("scriptUpdatedAt")) <= 0 {
            let fallback = plugin_info_updated_at_ms(&out);
            if let Value::Object(map) = &mut out {
                map.insert("scriptUpdatedAt".to_string(), Value::from(fallback));
            }
        }
    } else if let Value::Object(map) = &mut out {
        map.insert("scriptUpdatedAt".to_string(), Value::from(0));
    }
    out
}

/// 按字段组合并同一 uuid 的插件条目。
pub fn merge_plugin_info_entry(
    local: &Value,
    remote: &Value,
    prefer_remote_on_conflict: bool,
) -> Value {
    let local_has_script = plugin_info_has_script(local);
    let remote_has_script = plugin_info_has_script(remote);

    let use_remote_script = if local_has_script != remote_has_script {
        remote_has_script
    } else {
        let local_at = plugin_script_updated_at_ms(local);
        let remote_at = plugin_script_updated_at_ms(remote);
        if local_at != remote_at {
            remote_at > local_at
        } else {
            prefer_remote_on_conflict
        }
    };

    let local_meta = plugin_info_updated_at_ms(local);
    let remote_meta = plugin_info_updated_at_ms(remote);
    let use_remote_meta = if local_meta != remote_meta {
        remote_meta > local_meta
    } else {
        prefer_remote_on_conflict
    };

    let mut merged = if use_remote_meta {
        remote.clone()
    } else {
        local.clone()
    };
    let script_source = if use_remote_script { remote } else { local };
    if let Value::Object(map) = &mut merged {
        for field in SCRIPT_FIELDS {
            match script_source.get(field) {
                Some(value) => {
                    map.insert(field.to_string(), value.clone());
                }
                None => {
                    map.remove(field);
                }
            }
        }
    }
    normalize_plugin_info_entry(&merged)
}

/// 同步 apply：远端优先，但保留本地可空的排序与 getInfo 缓存回退。
pub fn resolve_plugin_info_for_apply(local: Option<&Value>, remote: &Value) -> Value {
    let mut resolved = match local {
        None => normalize_plugin_info_entry(remote),
        Some(local) => merge_plugin_info_entry(local, remote, true),
    };
    if let Some(local) = local {
        let local_inserted_at = local.get("insertedAt").cloned().unwrap_or(Value::Null);
        let local_sort_order = local.get("sortOrder").cloned();
        let local_info = text_field(local, "getInfoJson");
        // 与历史 apply 一致：本机安装时间不被远端元数据带走。
        let resolved_has_info = !text_field(&resolved, "getInfoJson").is_empty();
        if let Value::Object(map) = &mut resolved {
            map.insert("insertedAt".to_string(), local_inserted_at);
            if map.get("sortOrder").is_none_or(Value::is_null)
                && let Some(sort_order) = local_sort_order
            {
                map.insert("sortOrder".to_string(), sort_order);
            }
            if !resolved_has_info && !local_info.is_empty() {
                map.insert("getInfoJson".to_string(), json!(local_info));
            }
        }
    }
    if let Value::Object(map) = &mut resolved {
        map.insert("isDeleted".to_string(), Value::Bool(false));
        map.insert("deletedAt".to_string(), Value::Null);
    }
    resolved
}

/// 合并两个 `plugins` 同步块（`pluginInfos` + `pluginConfigs`）。
pub fn merge_plugin_block_data(
    local: &Value,
    remote: &Value,
    prefer_remote_on_conflict: bool,
) -> Value {
    let mut info_by_uuid: BTreeMap<String, Value> = BTreeMap::new();
    for item in infos(local) {
        info_by_uuid.insert(text_field(&item, "uuid"), item);
    }
    for remote_item in infos(remote) {
        let uuid = text_field(&remote_item, "uuid");
        let merged = match info_by_uuid.get(&uuid) {
            None => normalize_plugin_info_entry(&remote_item),
            Some(local_item) => {
                merge_plugin_info_entry(local_item, &remote_item, prefer_remote_on_conflict)
            }
        };
        info_by_uuid.insert(uuid, merged);
    }

    let mut config_by_name: BTreeMap<String, Value> = BTreeMap::new();
    for item in configs(local) {
        config_by_name.insert(text_field(&item, "name"), item);
    }
    for remote_item in configs(remote) {
        let name = text_field(&remote_item, "name");
        if !config_by_name.contains_key(&name) || prefer_remote_on_conflict {
            config_by_name.insert(name, remote_item);
        }
    }

    let mut merged_infos: Vec<Value> = info_by_uuid.into_values().collect();
    merged_infos.sort_by(|a, b| {
        let a_key = format!("{}:{}", text_field(a, "uuid"), text_field(a, "version"));
        let b_key = format!("{}:{}", text_field(b, "uuid"), text_field(b, "version"));
        a_key.cmp(&b_key)
    });
    let merged_configs: Vec<Value> = config_by_name.into_values().collect();

    let mut data = Map::new();
    data.insert("pluginConfigs".to_string(), Value::Array(merged_configs));
    data.insert("pluginInfos".to_string(), Value::Array(merged_infos));
    Value::Object(data)
}

/// 结构化 md5（与 Dart `_calculateStructuredMd5` 一致）。
pub fn structured_md5(data: &Value) -> String {
    let text = serde_json::to_vec(data).unwrap_or_default();
    crate::sync::codec::md5_hex(&text)
}

/// 插件块的时间：取所有条目 `updatedAt` / `insertedAt` 的最大值，取不到时用 fallback。
pub fn derive_block_timestamp(plugin_data: &Value, fallback: i64) -> i64 {
    let mut latest = 0i64;
    for item in infos(plugin_data) {
        let candidate = plugin_info_updated_at_ms(&item);
        if candidate > latest {
            latest = candidate;
        }
    }
    if latest > 0 { latest } else { fallback }
}

/// 从数据库组装插件同步块（与 Dart `buildPluginBlockDataInWorker` 一致）。
pub fn build_plugin_block_data(handle: i64) -> Result<Value> {
    sql::in_read_snapshot(handle, |conn| {
        let infos = repos::conn_models(
            conn,
            &plugins::INFO_SPEC,
            "SELECT i.*, COALESCE(s.\"originScript\", '') AS \"originScript\", \
             COALESCE(s.\"scriptUpdatedAt\", 0) AS \"scriptUpdatedAt\" \
             FROM \"PluginInfo\" i LEFT JOIN \"PluginScript\" s ON s.\"uuid\"=i.\"uuid\" \
             ORDER BY i.\"id\"",
            &[],
        )?;
        let configs = repos::conn_models(
            conn,
            &plugins::CONFIG_SPEC,
            "SELECT * FROM \"PluginConfig\" ORDER BY \"id\"",
            &[],
        )?;

        let deleted_uuids: BTreeSet<String> = infos
            .iter()
            .filter(|item| bool_field(item, "isDeleted"))
            .map(|item| text_field(item, "uuid").trim().to_string())
            .filter(|uuid| !uuid.is_empty())
            .collect();
        let mut blocked_names: BTreeSet<String> = BTreeSet::new();
        for uuid in &deleted_uuids {
            blocked_names.extend(plugin_config_name_candidates(uuid));
        }

        let mut plugin_configs: Vec<Value> = Vec::new();
        for item in configs {
            let name = text_field(&item, "name").trim().to_string();
            if name.is_empty() || blocked_names.contains(&name) {
                continue;
            }
            let mut json = item;
            if let Value::Object(map) = &mut json {
                map.remove("id");
                map.insert("name".to_string(), json!(name));
            }
            plugin_configs.push(json);
        }
        plugin_configs.sort_by(|a, b| text_field(a, "name").cmp(&text_field(b, "name")));

        let mut plugin_infos: Vec<Value> = infos
            .into_iter()
            .filter(|item| !bool_field(item, "isDeleted"))
            .map(|mut item| {
                if let Value::Object(map) = &mut item {
                    map.remove("id");
                }
                item
            })
            .collect();
        plugin_infos.sort_by(|a, b| {
            let a_key = format!("{}:{}", text_field(a, "uuid"), text_field(a, "version"));
            let b_key = format!("{}:{}", text_field(b, "uuid"), text_field(b, "version"));
            a_key.cmp(&b_key)
        });

        let mut data = Map::new();
        data.insert("pluginConfigs".to_string(), Value::Array(plugin_configs));
        data.insert("pluginInfos".to_string(), Value::Array(plugin_infos));
        Ok(Value::Object(data))
    })
}

/// 已删除插件的配置名候选（uuid / 带括号 / once 运行时名）。
pub fn plugin_config_name_candidates(uuid: &str) -> BTreeSet<String> {
    let mut candidates: BTreeSet<String> = BTreeSet::new();
    let mut normalized_names: BTreeSet<String> = BTreeSet::new();
    let mut value = uuid.trim().to_string();
    if value.is_empty() {
        return candidates;
    }
    normalized_names.insert(value.clone());
    while value.len() >= 2 && value.starts_with('(') && value.ends_with(')') {
        value = value[1..value.len() - 1].trim().to_string();
        if value.is_empty() {
            break;
        }
        normalized_names.insert(value.clone());
    }
    for normalized in normalized_names {
        candidates.insert(normalized.clone());
        candidates.insert(format!("({normalized})"));
        let once_runtime = format!("plugin_info_{}", normalized.replace('-', "_"));
        candidates.insert(once_runtime.clone());
        candidates.insert(format!("({once_runtime})"));
    }
    candidates
        .into_iter()
        .filter(|item| !item.trim().is_empty())
        .collect()
}

// ---------------------------------------------------------------------------
// 内部工具
// ---------------------------------------------------------------------------

fn infos(data: &Value) -> Vec<Value> {
    map_list(data.get("pluginInfos"))
        .into_iter()
        .filter_map(|item| {
            let uuid = text_field(&item, "uuid").trim().to_string();
            if uuid.is_empty() || bool_field(&item, "isDeleted") {
                return None;
            }
            let mut item = item;
            if let Value::Object(map) = &mut item {
                map.insert("uuid".to_string(), json!(uuid));
            }
            Some(item)
        })
        .collect()
}

fn configs(data: &Value) -> Vec<Value> {
    map_list(data.get("pluginConfigs"))
        .into_iter()
        .filter_map(|item| {
            let name = text_field(&item, "name").trim().to_string();
            if name.is_empty() {
                return None;
            }
            let mut item = item;
            if let Value::Object(map) = &mut item {
                map.insert("name".to_string(), json!(name));
            }
            Some(item)
        })
        .collect()
}

fn map_list(raw: Option<&Value>) -> Vec<Value> {
    raw.and_then(Value::as_array)
        .map(|items| {
            items
                .iter()
                .filter(|item| item.is_object())
                .cloned()
                .collect()
        })
        .unwrap_or_default()
}

fn text_field(record: &Value, key: &str) -> String {
    match record.get(key) {
        Some(Value::String(text)) => text.clone(),
        Some(Value::Null) | None => String::new(),
        Some(other) => other.to_string(),
    }
}

fn bool_field(record: &Value, key: &str) -> bool {
    match record.get(key) {
        Some(Value::Bool(flag)) => *flag,
        Some(Value::Number(number)) => number.as_i64().unwrap_or(0) != 0,
        Some(Value::String(text)) => text.trim().eq_ignore_ascii_case("true"),
        _ => false,
    }
}

fn value_ms(value: Option<&Value>) -> i64 {
    match value {
        Some(Value::Number(number)) => number.as_i64().unwrap_or(0),
        Some(Value::String(text)) => {
            if let Ok(ms) = text.parse::<i64>() {
                return ms;
            }
            row::iso_to_millis(text).unwrap_or(0)
        }
        _ => 0,
    }
}
