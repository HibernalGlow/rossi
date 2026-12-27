//! 设置同步：逐项协议 + 旧版三块 + 插件块。
//!
//! 与 Dart `settings_sync_payload.dart` + `sync_service.dart` 对齐：
//! - 每个设置项单独表示为 `{value, updatedAt}`，路径是设置 JSON 路径
//!   （例如 `readSetting.readMode`），合并/上传/下载都以单项为单位；
//! - 旧客户端只认识 `appearance` / `library` / `reader` 三块，因此仍然生成，
//!   块时间只由块内字段的时间决定；
//! - 插件块按字段级合并（见 [`crate::sync::plugins`]）。

use anyhow::Result;
use serde_json::{Map, Value, json};
use std::collections::{BTreeMap, BTreeSet};

use crate::sync::codec::md5_hex;
use crate::sync::paths::{SETTINGS_SYNC_SCHEMA_VERSION, SYNC_DATA_VERSION};
use crate::sync::plugins::{self, PLUGINS_BLOCK_NAME};

/// 同步负载中逐项设置记录的字段名。
pub const SETTING_ITEMS_PAYLOAD_KEY: &str = "settingItems";
/// 设置状态 JSON 中保存逐项修改时间的字段名。
pub const SETTING_UPDATED_AT_JSON_KEY: &str = "settingUpdatedAt";
/// 同步时间由同步流程单独维护，不参与设置项比较。
pub const SETTINGS_SYNC_TIME_PATH: &str = "syncSetting.settingsSyncTime";

pub const APPEARANCE_BLOCK_NAME: &str = "appearance";
pub const LIBRARY_BLOCK_NAME: &str = "library";
pub const READER_BLOCK_NAME: &str = "reader";

/// 旧版客户端认识的三个设置块（新版仍生成，用于向后兼容）。
pub const LEGACY_SETTINGS_BLOCK_NAMES: [&str; 3] =
    [APPEARANCE_BLOCK_NAME, LIBRARY_BLOCK_NAME, READER_BLOCK_NAME];

/// 不参与跨设备同步的设置路径。
///
/// 这些字段要么设备相关（窗口、缓存、日志、导出目录），要么安全敏感
/// （应用锁、同步服务凭据），要么是内部状态（迁移版本、瞬态清理标记）。
pub const LOCAL_ONLY_SETTING_PATHS: [&str; 18] = [
    "syncSetting",
    "appLockSetting",
    "cacheSetting",
    "customExportPath",
    "windowWidth",
    "windowHeight",
    "windowX",
    "windowY",
    "enableMemoryDebug",
    "blockRustHttpRequests",
    "logAddress",
    "forceEnableImpeller",
    "androidKeepAliveEnabled",
    "compatibleVersion",
    "themeInitState",
    "needCleanCache",
    "eInkSetting.enabled",
    "bookshelfSetting.homePageIndex",
];

/// 一个设置项的同步记录。
#[derive(Clone, Debug, PartialEq)]
pub struct SyncedSettingItem {
    pub value: Value,
    pub updated_at: i64,
}

impl SyncedSettingItem {
    pub fn to_json(&self) -> Value {
        json!({ "value": self.value, "updatedAt": self.updated_at })
    }
}

/// 一个设置块（旧版三块 + 插件块）。
#[derive(Clone, Debug)]
pub struct SettingsBlock {
    pub name: String,
    pub updated_at: i64,
    pub field_updated_at: BTreeMap<String, i64>,
    pub data: Value,
}

impl SettingsBlock {
    pub fn new(
        name: &str,
        updated_at: i64,
        field_updated_at: BTreeMap<String, i64>,
        data: Value,
    ) -> Self {
        Self {
            name: name.to_string(),
            updated_at,
            field_updated_at,
            data,
        }
    }

    /// 块内容的 md5，用于判断两边是否是同一份内容。
    pub fn content_md5(&self) -> String {
        structured_md5(&self.data)
    }

    pub fn to_json(&self) -> Value {
        let mut map = Map::new();
        map.insert("updatedAt".to_string(), Value::from(self.updated_at));
        if !self.field_updated_at.is_empty() {
            let fields: Map<String, Value> = self
                .field_updated_at
                .iter()
                .map(|(key, value)| (key.clone(), Value::from(*value)))
                .collect();
            map.insert("fieldUpdatedAt".to_string(), Value::Object(fields));
        }
        map.insert("data".to_string(), self.data.clone());
        Value::Object(map)
    }
}

/// 设置同步快照。
#[derive(Clone, Debug, Default)]
pub struct SettingsSnapshot {
    pub items: BTreeMap<String, SyncedSettingItem>,
    pub blocks: BTreeMap<String, SettingsBlock>,
}

impl SettingsSnapshot {
    /// 快照时间：逐项时间与块时间的最大值。
    pub fn sync_time(&self) -> i64 {
        let mut result = max_synced_item_updated_at(&self.items);
        for block in self.blocks.values() {
            if block.updated_at > result {
                result = block.updated_at;
            }
        }
        result
    }
}

/// 本地块元数据（`localBlockMeta` / `server.sync_settings_block_meta_v3`）。
#[derive(Clone, Debug, Default, PartialEq)]
pub struct BlockMeta {
    pub updated_at: i64,
    pub hash: String,
}

impl BlockMeta {
    pub fn to_json(&self) -> Value {
        json!({ "updatedAt": self.updated_at, "hash": self.hash })
    }

    pub fn from_json(value: &Value) -> Self {
        Self {
            updated_at: value
                .get("updatedAt")
                .and_then(|item| {
                    item.as_i64().or_else(|| {
                        item.as_str()
                            .and_then(|text| text.trim().parse::<i64>().ok())
                    })
                })
                .unwrap_or(0),
            hash: value
                .get("hash")
                .and_then(Value::as_str)
                .unwrap_or_default()
                .to_string(),
        }
    }
}

/// 一次设置合并的结果。
pub struct SettingsMergeResult {
    pub merged_state: Value,
    pub merged_snapshot: SettingsSnapshot,
    pub sync_time: i64,
    pub should_apply_local_state: bool,
    pub should_apply_plugin_data: bool,
    pub plugin_block_data: Value,
    pub block_meta: BTreeMap<String, BlockMeta>,
}

// ---------------------------------------------------------------------------
// JSON 路径工具
// ---------------------------------------------------------------------------

/// 把设置 JSON 展开成 `路径 -> 叶子值`。
pub fn flatten_setting_json(json: &Value) -> BTreeMap<String, Value> {
    let mut result = BTreeMap::new();
    flatten_into(json, "", &mut result);
    result
}

fn flatten_into(value: &Value, prefix: &str, result: &mut BTreeMap<String, Value>) {
    let Value::Object(map) = value else {
        return;
    };
    for (key, child) in map {
        let path = if prefix.is_empty() {
            key.clone()
        } else {
            format!("{prefix}.{key}")
        };
        if path == SETTING_UPDATED_AT_JSON_KEY || path == SETTINGS_SYNC_TIME_PATH {
            continue;
        }
        match child {
            Value::Object(nested) if !nested.is_empty() => flatten_into(child, &path, result),
            other => {
                result.insert(path, other.clone());
            }
        }
    }
}

/// 移除指定路径（点号分隔）；父级不存在时跳过。
pub fn remove_setting_paths(json: &mut Value, paths: &[&str]) {
    for path in paths {
        let parts: Vec<&str> = path.split('.').filter(|item| !item.is_empty()).collect();
        if !parts.is_empty() {
            remove_path(json, &parts);
        }
    }
}

fn remove_path(node: &mut Value, parts: &[&str]) {
    let Value::Object(map) = node else {
        return;
    };
    if parts.len() == 1 {
        map.remove(parts[0]);
        return;
    }
    if let Some(child) = map.get_mut(parts[0]) {
        remove_path(child, &parts[1..]);
    }
}

/// 把单个设置项写到 JSON 的指定路径；父级不存在时创建嵌套 Map。
pub fn set_setting_json_value(json: &mut Value, path: &str, value: Value) {
    let parts: Vec<&str> = path.split('.').filter(|item| !item.is_empty()).collect();
    if parts.is_empty() {
        return;
    }
    let mut node = json;
    for part in &parts[..parts.len() - 1] {
        if !node.is_object() {
            *node = Value::Object(Map::new());
        }
        let map = node.as_object_mut().expect("object checked");
        let child = map
            .entry(part.to_string())
            .or_insert_with(|| Value::Object(Map::new()));
        if !child.is_object() {
            *child = Value::Object(Map::new());
        }
        node = child;
    }
    if !node.is_object() {
        *node = Value::Object(Map::new());
    }
    node.as_object_mut()
        .expect("object checked")
        .insert(parts.last().expect("non-empty parts").to_string(), value);
}

/// 读取点号路径的值。
pub fn get_setting_json_value<'a>(json: &'a Value, path: &str) -> Option<&'a Value> {
    let mut node = json;
    for part in path.split('.').filter(|item| !item.is_empty()) {
        node = node.get(part)?;
    }
    Some(node)
}

/// 是否本地专属字段。
pub fn is_local_only_setting_path(path: &str) -> bool {
    LOCAL_ONLY_SETTING_PATHS
        .iter()
        .any(|excluded| path == *excluded || path.starts_with(&format!("{excluded}.")))
}

/// 提取可跨设备同步的完整设置树（深拷贝，去掉本地专属字段与时间戳）。
pub fn extract_syncable_settings_data(state_json: &Value) -> Value {
    let mut json = state_json.clone();
    remove_setting_paths(&mut json, &LOCAL_ONLY_SETTING_PATHS);
    if let Value::Object(map) = &mut json {
        map.remove(SETTING_UPDATED_AT_JSON_KEY);
    }
    json
}

/// 结构化 md5。
pub fn structured_md5(data: &Value) -> String {
    md5_hex(&serde_json::to_vec(data).unwrap_or_default())
}

// ---------------------------------------------------------------------------
// 逐项设置
// ---------------------------------------------------------------------------

/// 把展平后的设置树组装成逐项记录。
pub fn build_synced_setting_items(
    data: &Value,
    updated_at_by_path: &BTreeMap<String, i64>,
) -> BTreeMap<String, SyncedSettingItem> {
    let mut result = BTreeMap::new();
    for (path, value) in flatten_setting_json(data) {
        if is_local_only_setting_path(&path) {
            continue;
        }
        let timestamp = updated_at_by_path.get(&path).copied().unwrap_or(0);
        result.insert(
            path,
            SyncedSettingItem {
                value,
                updated_at: if timestamp > 0 { timestamp } else { 0 },
            },
        );
    }
    result
}

/// 解析同步负载里的逐项设置记录，过滤本地专属字段。
pub fn parse_synced_setting_items(
    raw: Option<&Value>,
    fallback_updated_at: i64,
) -> BTreeMap<String, SyncedSettingItem> {
    let mut result = BTreeMap::new();
    let Some(Value::Object(map)) = raw else {
        return result;
    };
    for (path, item) in map {
        if is_local_only_setting_path(path) {
            continue;
        }
        let timestamp = item
            .get("updatedAt")
            .map(|value| match value {
                Value::Number(number) => number.as_i64().unwrap_or(0),
                Value::String(text) => text.trim().parse::<i64>().unwrap_or(0),
                _ => 0,
            })
            .unwrap_or(0);
        result.insert(
            path.clone(),
            SyncedSettingItem {
                value: item.get("value").cloned().unwrap_or(Value::Null),
                updated_at: if timestamp > 0 {
                    timestamp
                } else {
                    fallback_updated_at
                },
            },
        );
    }
    result
}

/// 按设置项自身的修改时间合并；时间相同保持本地优先。
pub fn merge_synced_setting_items(
    local: &BTreeMap<String, SyncedSettingItem>,
    remote: &BTreeMap<String, SyncedSettingItem>,
) -> BTreeMap<String, SyncedSettingItem> {
    let mut result = local.clone();
    for (path, remote_item) in remote {
        let replace = match result.get(path) {
            None => true,
            Some(local_item) => remote_item.updated_at > local_item.updated_at,
        };
        if replace {
            result.insert(path.clone(), remote_item.clone());
        }
    }
    result
}

/// 合并结果里是否有设置项的值与本地不同。
pub fn setting_items_differ(
    local: &BTreeMap<String, SyncedSettingItem>,
    merged: &BTreeMap<String, SyncedSettingItem>,
) -> bool {
    let mut paths: BTreeSet<&String> = local.keys().collect();
    paths.extend(merged.keys());
    for path in paths {
        match (local.get(path), merged.get(path)) {
            (Some(local_item), Some(merged_item)) => {
                if local_item.value != merged_item.value {
                    return true;
                }
            }
            _ => return true,
        }
    }
    false
}

/// 把逐项设置写回设置 JSON，并同步更新 `settingUpdatedAt`。
pub fn apply_synced_setting_items(
    state_json: &mut Value,
    items: &BTreeMap<String, SyncedSettingItem>,
    keep_newer_local_timestamps: bool,
) {
    let mut timestamps: BTreeMap<String, i64> = BTreeMap::new();
    if let Some(Value::Object(map)) = state_json.get(SETTING_UPDATED_AT_JSON_KEY) {
        for (key, value) in map {
            let timestamp = match value {
                Value::Number(number) => number.as_i64().unwrap_or(0),
                Value::String(text) => text.trim().parse::<i64>().unwrap_or(0),
                _ => 0,
            };
            timestamps.insert(key.clone(), timestamp);
        }
    }

    for (path, item) in items {
        if is_local_only_setting_path(path) {
            continue;
        }
        set_setting_json_value(state_json, path, item.value.clone());
        let existing = timestamps.get(path).copied().unwrap_or(0);
        if !keep_newer_local_timestamps || item.updated_at > existing {
            timestamps.insert(path.clone(), item.updated_at);
        }
    }

    if !state_json.is_object() {
        *state_json = Value::Object(Map::new());
    }
    let fields: Map<String, Value> = timestamps
        .into_iter()
        .map(|(key, value)| (key, Value::from(value)))
        .collect();
    state_json.as_object_mut().expect("object ensured").insert(
        SETTING_UPDATED_AT_JSON_KEY.to_string(),
        Value::Object(fields),
    );
}

pub fn max_synced_item_updated_at(items: &BTreeMap<String, SyncedSettingItem>) -> i64 {
    items
        .values()
        .map(|item| item.updated_at)
        .max()
        .unwrap_or(0)
}

// ---------------------------------------------------------------------------
// 旧版三块
// ---------------------------------------------------------------------------

/// 从设置状态提取旧版三个可同步块。
pub fn extract_syncable_settings_blocks(state_json: &Value) -> BTreeMap<String, Value> {
    let mut result = BTreeMap::new();
    let pick = |keys: &[&str]| -> Value {
        let mut map = Map::new();
        for key in keys {
            map.insert(
                key.to_string(),
                state_json.get(*key).cloned().unwrap_or(Value::Null),
            );
        }
        Value::Object(map)
    };
    result.insert(
        APPEARANCE_BLOCK_NAME.to_string(),
        pick(&[
            "dynamicColor",
            "themeMode",
            "isAMOLED",
            "seedColor",
            "locale",
            "showPluginHome",
            "showPluginCloudFavorite",
            "welcomePageNum",
        ]),
    );
    result.insert(
        LIBRARY_BLOCK_NAME.to_string(),
        pick(&[
            "maskedKeywords",
            "maskedCommentKeywords",
            "comicChoice",
            "disableBika",
            "updateAccelerate",
            "retryDownloadUntilSuccess",
            "searchHistory",
        ]),
    );
    result.insert(
        READER_BLOCK_NAME.to_string(),
        state_json
            .get("readSetting")
            .filter(|value| value.is_object())
            .cloned()
            .unwrap_or_else(|| Value::Object(Map::new())),
    );
    result
}

fn settings_block_path_prefix(block_name: &str) -> &'static str {
    if block_name == READER_BLOCK_NAME {
        "readSetting"
    } else {
        ""
    }
}

fn resolve_block_updated_at(field_updated_at: &BTreeMap<String, i64>, fallback: i64) -> i64 {
    let mut result = fallback;
    for timestamp in field_updated_at.values() {
        if *timestamp > result {
            result = *timestamp;
        }
    }
    result
}

fn normalize_timestamp(timestamp: i64, fallback: i64) -> i64 {
    if timestamp > 0 { timestamp } else { fallback }
}

/// 用逐项设置生成旧版三个块。
pub fn build_legacy_settings_blocks(
    state_json: &Value,
    items: &BTreeMap<String, SyncedSettingItem>,
) -> BTreeMap<String, SettingsBlock> {
    let mut result = BTreeMap::new();
    for (block_name, data) in extract_syncable_settings_blocks(state_json) {
        let prefix = settings_block_path_prefix(&block_name);
        let mut field_updated_at: BTreeMap<String, i64> = BTreeMap::new();
        for path in flatten_setting_json(&data).keys() {
            let state_path = if prefix.is_empty() {
                path.clone()
            } else {
                format!("{prefix}.{path}")
            };
            field_updated_at.insert(
                path.clone(),
                items
                    .get(&state_path)
                    .map(|item| item.updated_at)
                    .unwrap_or(0),
            );
        }
        let updated_at = resolve_block_updated_at(&field_updated_at, 0);
        result.insert(
            block_name.clone(),
            SettingsBlock::new(&block_name, updated_at, field_updated_at, data),
        );
    }
    result
}

// ---------------------------------------------------------------------------
// 负载构建
// ---------------------------------------------------------------------------

/// 构建设置同步负载。
pub fn build_payload(state_json: &Value, snapshot: &SettingsSnapshot) -> Value {
    let mut global_setting = state_json.clone();
    if let Value::Object(map) = &mut global_setting {
        map.remove(SETTING_UPDATED_AT_JSON_KEY);
    }
    remove_setting_paths(&mut global_setting, &LOCAL_ONLY_SETTING_PATHS);

    let plugin_block = snapshot.blocks.get(PLUGINS_BLOCK_NAME);
    let plugin_configs = plugin_block
        .map(|block| map_list(block.data.get("pluginConfigs")))
        .unwrap_or_default();
    let plugin_infos = plugin_block
        .map(|block| map_list(block.data.get("pluginInfos")))
        .unwrap_or_default();

    let items: Map<String, Value> = snapshot
        .items
        .iter()
        .map(|(path, item)| (path.clone(), item.to_json()))
        .collect();
    let blocks: Map<String, Value> = snapshot
        .blocks
        .iter()
        .map(|(name, block)| (name.clone(), block.to_json()))
        .collect();

    let mut payload = Map::new();
    payload.insert("version".to_string(), json!(SYNC_DATA_VERSION));
    payload.insert(
        "schemaVersion".to_string(),
        json!(SETTINGS_SYNC_SCHEMA_VERSION),
    );
    payload.insert("syncTime".to_string(), Value::from(snapshot.sync_time()));
    payload.insert("globalSetting".to_string(), global_setting);
    payload.insert("settingItems".to_string(), Value::Object(items));
    payload.insert("pluginConfigs".to_string(), Value::Array(plugin_configs));
    payload.insert("pluginInfos".to_string(), Value::Array(plugin_infos));
    payload.insert("blocks".to_string(), Value::Object(blocks));
    Value::Object(payload)
}

/// 解析云端设置负载。
pub fn snapshot_from_payload(payload: &Value, fallback_sync_time: i64) -> SettingsSnapshot {
    let blocks_json = payload
        .get("blocks")
        .and_then(Value::as_object)
        .cloned()
        .unwrap_or_default();
    let sync_time = payload
        .get("syncTime")
        .map(|value| match value {
            Value::Number(number) => number.as_i64().unwrap_or(0),
            Value::String(text) => text.trim().parse::<i64>().unwrap_or(0),
            _ => 0,
        })
        .filter(|value| *value > 0)
        .unwrap_or(fallback_sync_time);

    let mut blocks: BTreeMap<String, SettingsBlock> = BTreeMap::new();
    let mut items = parse_synced_setting_items(payload.get(SETTING_ITEMS_PAYLOAD_KEY), sync_time);

    for (name, raw_block) in &blocks_json {
        let data = raw_block
            .get("data")
            .filter(|value| value.is_object())
            .cloned()
            .unwrap_or_else(|| Value::Object(Map::new()));
        if data.as_object().map(|map| map.is_empty()).unwrap_or(true) {
            continue;
        }
        let updated_at = normalize_timestamp(
            raw_block
                .get("updatedAt")
                .map(|value| match value {
                    Value::Number(number) => number.as_i64().unwrap_or(0),
                    Value::String(text) => text.trim().parse::<i64>().unwrap_or(0),
                    _ => 0,
                })
                .unwrap_or(0),
            sync_time,
        );
        let field_updated_at = if name == PLUGINS_BLOCK_NAME || name == "skwir" {
            BTreeMap::new()
        } else {
            setting_timestamps_from_payload(&data, raw_block.get("fieldUpdatedAt"), updated_at)
        };
        blocks.insert(
            name.clone(),
            SettingsBlock::new(name, updated_at, field_updated_at, data),
        );
    }

    if blocks.is_empty() {
        let global_setting = payload
            .get("globalSetting")
            .filter(|value| value.is_object())
            .cloned()
            .unwrap_or_else(|| Value::Object(Map::new()));
        if global_setting
            .as_object()
            .map(|map| !map.is_empty())
            .unwrap_or(false)
        {
            for (name, data) in extract_syncable_settings_blocks(&global_setting) {
                let field_updated_at = flatten_setting_json(&data)
                    .keys()
                    .map(|path| (path.clone(), sync_time))
                    .collect();
                blocks.insert(
                    name.clone(),
                    SettingsBlock::new(&name, sync_time, field_updated_at, data),
                );
            }
        }
    }

    if items.is_empty() {
        items = synthesize_synced_setting_items(payload, &blocks, sync_time);
    }

    if !blocks.contains_key(PLUGINS_BLOCK_NAME) {
        let plugin_configs = map_list(payload.get("pluginConfigs"));
        let plugin_infos = map_list(payload.get("pluginInfos"));
        if !plugin_configs.is_empty() || !plugin_infos.is_empty() {
            let mut data = Map::new();
            data.insert("pluginConfigs".to_string(), Value::Array(plugin_configs));
            data.insert("pluginInfos".to_string(), Value::Array(plugin_infos));
            blocks.insert(
                PLUGINS_BLOCK_NAME.to_string(),
                SettingsBlock::new(
                    PLUGINS_BLOCK_NAME,
                    sync_time,
                    BTreeMap::new(),
                    Value::Object(data),
                ),
            );
        }
    }

    SettingsSnapshot { items, blocks }
}

/// 解析块级逐项时间；旧负载没有 `fieldUpdatedAt` 时整块回退到块时间。
pub fn setting_timestamps_from_payload(
    block_data: &Value,
    raw_field_updated_at: Option<&Value>,
    block_updated_at: i64,
) -> BTreeMap<String, i64> {
    let raw = raw_field_updated_at
        .and_then(Value::as_object)
        .cloned()
        .unwrap_or_default();
    let mut result = BTreeMap::new();
    for path in flatten_setting_json(block_data).keys() {
        let value = raw
            .get(path)
            .map(|value| match value {
                Value::Number(number) => number.as_i64().unwrap_or(0),
                Value::String(text) => text.trim().parse::<i64>().unwrap_or(0),
                _ => 0,
            })
            .unwrap_or(0);
        result.insert(path.clone(), positive_timestamp(value, block_updated_at));
    }
    result
}

fn positive_timestamp(value: i64, fallback: i64) -> i64 {
    if value > 0 {
        value
    } else if fallback > 0 {
        fallback
    } else {
        0
    }
}

/// 旧负载没有 `settingItems` 时，从 `globalSetting` + 旧版三块合成逐项记录。
fn synthesize_synced_setting_items(
    payload: &Value,
    blocks: &BTreeMap<String, SettingsBlock>,
    remote_sync_time: i64,
) -> BTreeMap<String, SyncedSettingItem> {
    let has_legacy_block = LEGACY_SETTINGS_BLOCK_NAMES
        .iter()
        .any(|name| blocks.contains_key(*name));
    if !has_legacy_block && !blocks.is_empty() {
        return BTreeMap::new();
    }

    let global_setting = payload
        .get("globalSetting")
        .filter(|value| value.is_object())
        .cloned()
        .unwrap_or_else(|| Value::Object(Map::new()));
    if !has_legacy_block
        && global_setting
            .as_object()
            .map(|map| map.is_empty())
            .unwrap_or(true)
    {
        return BTreeMap::new();
    }

    let mut full_data = if global_setting
        .as_object()
        .map(|map| map.is_empty())
        .unwrap_or(true)
    {
        Value::Object(Map::new())
    } else {
        extract_syncable_settings_data(&global_setting)
    };
    for name in LEGACY_SETTINGS_BLOCK_NAMES {
        let Some(block) = blocks.get(name) else {
            continue;
        };
        if name == READER_BLOCK_NAME {
            set_setting_json_value(&mut full_data, "readSetting", block.data.clone());
        } else if let (Value::Object(target), Some(source)) =
            (&mut full_data, block.data.as_object())
        {
            for (key, value) in source {
                target.insert(key.clone(), value.clone());
            }
        }
    }
    if full_data
        .as_object()
        .map(|map| map.is_empty())
        .unwrap_or(true)
    {
        return BTreeMap::new();
    }

    let mut legacy_timestamps: BTreeMap<String, i64> = BTreeMap::new();
    for name in LEGACY_SETTINGS_BLOCK_NAMES {
        let Some(block) = blocks.get(name) else {
            continue;
        };
        let prefix = settings_block_path_prefix(name);
        for (path, timestamp) in &block.field_updated_at {
            let state_path = if prefix.is_empty() {
                path.clone()
            } else {
                format!("{prefix}.{path}")
            };
            let existing = legacy_timestamps.get(&state_path).copied().unwrap_or(0);
            if *timestamp > existing {
                legacy_timestamps.insert(state_path, *timestamp);
            }
        }
    }

    let mut explicit_timestamps: BTreeMap<String, i64> = BTreeMap::new();
    if let Some(Value::Object(map)) = global_setting.get(SETTING_UPDATED_AT_JSON_KEY) {
        for (path, value) in map {
            let timestamp = match value {
                Value::Number(number) => number.as_i64().unwrap_or(0),
                Value::String(text) => text.trim().parse::<i64>().unwrap_or(0),
                _ => 0,
            };
            if timestamp > 0 {
                explicit_timestamps.insert(path.clone(), timestamp);
            }
        }
    }

    let mut item_updated_at: BTreeMap<String, i64> = BTreeMap::new();
    for path in flatten_setting_json(&full_data).keys() {
        let timestamp = legacy_timestamps
            .get(path)
            .copied()
            .or_else(|| explicit_timestamps.get(path).copied())
            .map(|value| normalize_timestamp(value, remote_sync_time))
            .unwrap_or(remote_sync_time);
        item_updated_at.insert(path.clone(), timestamp);
    }
    build_synced_setting_items(&full_data, &item_updated_at)
}

/// 构建本地快照。
///
/// `plugin_block_data` 由调用方从数据库取（`None` 表示本次不同步插件）。
pub fn build_local_snapshot(
    state_json: &Value,
    block_meta: &BTreeMap<String, BlockMeta>,
    plugin_block_data: Option<Value>,
) -> SettingsSnapshot {
    let sync_setting = state_json.get("syncSetting");
    let sync_settings = sync_setting
        .and_then(|value| value.get("syncSettings"))
        .and_then(Value::as_bool)
        .unwrap_or(false);
    let sync_plugins = sync_setting
        .and_then(|value| value.get("syncPlugins"))
        .and_then(Value::as_bool)
        .unwrap_or(false);
    let base_timestamp = sync_setting
        .and_then(|value| value.get("settingsSyncTime"))
        .and_then(Value::as_i64)
        .unwrap_or(0);
    let now = crate::db::row::now_millis();

    let mut items = BTreeMap::new();
    let mut blocks: BTreeMap<String, SettingsBlock> = BTreeMap::new();

    if sync_settings {
        let syncable = extract_syncable_settings_data(state_json);
        let item_updated_at =
            build_local_setting_item_updated_at(state_json, &syncable, block_meta);
        items = build_synced_setting_items(&syncable, &item_updated_at);
        for (name, block) in build_legacy_settings_blocks(state_json, &items) {
            blocks.insert(name, block);
        }
    }

    if sync_plugins && let Some(plugin_data) = plugin_block_data {
        let hash = structured_md5(&plugin_data);
        let previous = block_meta.get(PLUGINS_BLOCK_NAME);
        let plugin_base_timestamp = plugins::derive_block_timestamp(&plugin_data, base_timestamp);
        let updated_at = match previous {
            None => plugin_base_timestamp,
            Some(meta) if meta.hash == hash => {
                normalize_timestamp(meta.updated_at, plugin_base_timestamp)
            }
            Some(_) => now,
        };
        blocks.insert(
            PLUGINS_BLOCK_NAME.to_string(),
            SettingsBlock::new(PLUGINS_BLOCK_NAME, updated_at, BTreeMap::new(), plugin_data),
        );
    }

    SettingsSnapshot { items, blocks }
}

/// 逐项时间：优先 `settingUpdatedAt`，旧版本回退到块时间 / 上次同步时间。
pub fn build_local_setting_item_updated_at(
    state_json: &Value,
    data: &Value,
    block_meta: &BTreeMap<String, BlockMeta>,
) -> BTreeMap<String, i64> {
    let legacy_block_by_path = legacy_block_by_path(state_json);
    let baseline = state_json
        .get("syncSetting")
        .and_then(|value| value.get("settingsSyncTime"))
        .and_then(Value::as_i64)
        .unwrap_or(0);
    let explicit = state_json.get(SETTING_UPDATED_AT_JSON_KEY);

    let mut result = BTreeMap::new();
    for path in flatten_setting_json(data).keys() {
        let explicit_timestamp = explicit
            .and_then(|value| value.get(path))
            .map(|value| match value {
                Value::Number(number) => number.as_i64().unwrap_or(0),
                Value::String(text) => text.trim().parse::<i64>().unwrap_or(0),
                _ => 0,
            })
            .unwrap_or(0);
        if explicit_timestamp > 0 {
            result.insert(path.clone(), explicit_timestamp);
            continue;
        }
        let block_time = legacy_block_by_path
            .get(path)
            .and_then(|name| block_meta.get(name))
            .map(|meta| normalize_timestamp(meta.updated_at, 0))
            .unwrap_or(0);
        result.insert(
            path.clone(),
            if block_time > 0 {
                block_time
            } else if baseline > 0 {
                baseline
            } else {
                0
            },
        );
    }
    result
}

fn legacy_block_by_path(state_json: &Value) -> BTreeMap<String, String> {
    let mut result = BTreeMap::new();
    for (name, data) in extract_syncable_settings_blocks(state_json) {
        let prefix = settings_block_path_prefix(&name);
        for path in flatten_setting_json(&data).keys() {
            let state_path = if prefix.is_empty() {
                path.clone()
            } else {
                format!("{prefix}.{path}")
            };
            result.insert(state_path, name.clone());
        }
    }
    result
}

// ---------------------------------------------------------------------------
// 合并
// ---------------------------------------------------------------------------

fn same_block(a: Option<&SettingsBlock>, b: Option<&SettingsBlock>) -> bool {
    match (a, b) {
        (None, None) => true,
        (Some(a), Some(b)) => a.content_md5() == b.content_md5(),
        _ => false,
    }
}

fn merge_plugin_blocks(
    local: Option<&SettingsBlock>,
    remote: Option<&SettingsBlock>,
) -> Option<SettingsBlock> {
    match (local, remote) {
        (None, None) => None,
        (None, Some(remote)) => Some(remote.clone()),
        (Some(local), None) => Some(local.clone()),
        (Some(local), Some(remote)) => {
            if same_block(Some(local), Some(remote)) {
                return Some(local.clone());
            }
            let prefer_remote = remote.updated_at > local.updated_at;
            let merged = plugins::merge_plugin_block_data(&local.data, &remote.data, prefer_remote);
            let merged_md5 = structured_md5(&merged);
            if merged_md5 == local.content_md5() {
                return Some(local.clone());
            }
            if merged_md5 == remote.content_md5() {
                return Some(remote.clone());
            }
            Some(SettingsBlock::new(
                PLUGINS_BLOCK_NAME,
                local.updated_at.max(remote.updated_at),
                BTreeMap::new(),
                merged,
            ))
        }
    }
}

/// 合并本地与云端快照。
pub fn merge_snapshots(
    local_state: &Value,
    local_snapshot: &SettingsSnapshot,
    remote_snapshot: &SettingsSnapshot,
    local_block_meta: &BTreeMap<String, BlockMeta>,
) -> SettingsMergeResult {
    let sync_setting = local_state.get("syncSetting");
    let sync_settings = sync_setting
        .and_then(|value| value.get("syncSettings"))
        .and_then(Value::as_bool)
        .unwrap_or(false);
    let sync_plugins = sync_setting
        .and_then(|value| value.get("syncPlugins"))
        .and_then(Value::as_bool)
        .unwrap_or(false);

    let mut merged_blocks: BTreeMap<String, SettingsBlock> = BTreeMap::new();
    let merged_items: BTreeMap<String, SyncedSettingItem>;
    let mut next_meta: BTreeMap<String, BlockMeta> = local_block_meta.clone();
    let mut should_apply_local_state = false;

    if sync_settings {
        merged_items = merge_synced_setting_items(&local_snapshot.items, &remote_snapshot.items);
        should_apply_local_state = setting_items_differ(&local_snapshot.items, &merged_items);

        let mut merged_state_for_legacy = local_state.clone();
        apply_synced_setting_items(&mut merged_state_for_legacy, &merged_items, true);
        for (name, block) in build_legacy_settings_blocks(&merged_state_for_legacy, &merged_items) {
            next_meta.insert(
                name.clone(),
                BlockMeta {
                    updated_at: block.updated_at,
                    hash: block.content_md5(),
                },
            );
            merged_blocks.insert(name, block);
        }
    } else {
        // 本地关闭设置同步时，云端逐项设置只保留在负载里，不应用到本机。
        merged_items = remote_snapshot.items.clone();
        for name in LEGACY_SETTINGS_BLOCK_NAMES {
            if let Some(block) = remote_snapshot.blocks.get(name) {
                merged_blocks.insert(name.to_string(), block.clone());
            }
        }
    }

    let mut plugin_block_data = Value::Object(Map::new());
    let mut should_apply_plugin_data = false;
    let local_plugin_block = local_snapshot.blocks.get(PLUGINS_BLOCK_NAME);
    let remote_plugin_block = remote_snapshot.blocks.get(PLUGINS_BLOCK_NAME);

    if sync_plugins {
        if let Some(merged) = merge_plugin_blocks(local_plugin_block, remote_plugin_block) {
            next_meta.insert(
                PLUGINS_BLOCK_NAME.to_string(),
                BlockMeta {
                    updated_at: merged.updated_at,
                    hash: merged.content_md5(),
                },
            );
            plugin_block_data = merged.data.clone();
            should_apply_plugin_data = !same_block(local_plugin_block, Some(&merged));
            merged_blocks.insert(PLUGINS_BLOCK_NAME.to_string(), merged);
        }
    } else if let Some(remote) = remote_plugin_block {
        merged_blocks.insert(PLUGINS_BLOCK_NAME.to_string(), remote.clone());
    }

    // The headless server has no Skwir host. Preserve desktop data on re-upload.
    if let Some(block) = remote_snapshot.blocks.get("skwir") {
        merged_blocks.insert("skwir".into(), block.clone());
    }

    let mut merged_sync_time = if sync_settings {
        max_synced_item_updated_at(&merged_items)
    } else {
        0
    };
    if sync_settings && let Some(block) = merged_blocks.get("skwir") {
        merged_sync_time = merged_sync_time.max(block.updated_at);
    }
    if sync_plugins
        && let Some(block) = merged_blocks.get(PLUGINS_BLOCK_NAME)
        && block.updated_at > merged_sync_time
    {
        merged_sync_time = block.updated_at;
    }

    let mut merged_state = local_state.clone();
    if sync_settings {
        apply_synced_setting_items(&mut merged_state, &merged_items, true);
    }
    set_setting_json_value(
        &mut merged_state,
        SETTINGS_SYNC_TIME_PATH,
        Value::from(merged_sync_time),
    );

    SettingsMergeResult {
        merged_state,
        merged_snapshot: SettingsSnapshot {
            items: merged_items,
            blocks: merged_blocks,
        },
        sync_time: merged_sync_time,
        should_apply_local_state,
        should_apply_plugin_data,
        plugin_block_data,
        block_meta: next_meta,
    }
}

/// 只验证云端设置负载能否用当前密钥解密，不合并（供手动上传前预检）。
pub fn verify_settings_payload(raw_bytes: &[u8], passphrase: &str) -> Result<()> {
    let raw = crate::sync::codec::decode_payload(raw_bytes, passphrase)?;
    let payload: Value = serde_json::from_slice(&raw)
        .map_err(|error| anyhow::anyhow!("settings payload is not valid JSON: {error}"))?;
    let _ = snapshot_from_payload(&payload, 0);
    Ok(())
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
