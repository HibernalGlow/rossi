//! 漫画域云同步：负载构建 + 版本向量合并。
//!
//! 与 Dart `ComicSyncCore` / `runComicSync` 的语义保持一致：
//! - 收藏 / 历史 / 追更 / 搜索订阅 / 阅读偏好 / 已读章节按 `uniqueKey` 做 LWW；
//! - 文件夹 / 链接用版本向量合并，并处理 `uniqueKey` 归一化、同名不同
//!   `syncId` 的冲突、孤儿链接修复与子树 tombstone；
//! - 上传负载只带 `favorite` / `history` 两类目录，下载书架仅属于本机。

use anyhow::Result;
use serde_json::{Map, Value, json};
use std::collections::{BTreeMap, BTreeSet, HashMap, HashSet};

use crate::db::repos::{
    self, favorites, folders, follows, histories, links, reader, search_subscriptions, sync_backup,
};
use crate::db::row;
use crate::db::sql;

use crate::sync::paths::SYNC_DATA_VERSION;

/// 参与同步的目录类型。
const SYNC_FOLDER_TYPES: [&str; 2] = ["favorite", "history"];

/// 构建同步负载（`{version, favorites, histories, ...}`）。
pub fn build_payload(handle: i64) -> Result<Value> {
    sql::in_read_snapshot(handle, |conn| {
        let mut favorite_rows = collect(conn, &favorites::SPEC)?;
        let mut history_rows = collect(conn, &histories::SPEC)?;
        let mut follow_rows = collect(conn, &follows::SPEC)?;
        let mut subscription_rows = collect(conn, &search_subscriptions::SPEC)?;
        let mut preference_rows = collect(conn, &reader::PREFERENCE_SPEC)?;
        let mut chapter_rows = collect(conn, &reader::CHAPTER_SPEC)?;

        sort_by_updated_desc(&mut favorite_rows);
        sort_by_updated_desc(&mut history_rows);
        sort_by_updated_desc(&mut follow_rows);
        sort_by_updated_desc(&mut subscription_rows);
        sort_by_updated_desc(&mut preference_rows);
        sort_by_updated_desc(&mut chapter_rows);

        let folder_rows: Vec<Value> = collect(conn, &folders::SPEC)?
            .into_iter()
            .filter(is_synced_folder_type)
            .collect();
        let link_rows: Vec<Value> = collect(conn, &links::SPEC)?
            .into_iter()
            .filter(is_synced_folder_type)
            .collect();

        let mut data = Map::new();
        data.insert("version".to_string(), json!(SYNC_DATA_VERSION));
        data.insert(
            "favorites".to_string(),
            Value::Array(strip_ids(favorite_rows)),
        );
        data.insert(
            "histories".to_string(),
            Value::Array(strip_ids(history_rows)),
        );
        data.insert("follows".to_string(), Value::Array(strip_ids(follow_rows)));
        data.insert(
            "searchSubscriptions".to_string(),
            Value::Array(strip_ids(subscription_rows)),
        );
        data.insert("folders".to_string(), Value::Array(strip_ids(folder_rows)));
        data.insert("links".to_string(), Value::Array(strip_ids(link_rows)));
        data.insert(
            "readPreferences".to_string(),
            Value::Array(strip_ids(preference_rows)),
        );
        data.insert(
            "readChapters".to_string(),
            Value::Array(strip_ids(chapter_rows)),
        );
        Ok(Value::Object(data))
    })
}

/// 把云端负载合并进本地库，返回合并后的记录总数。
pub fn merge_payload(handle: i64, data: &Value, device_id: &str) -> Result<usize> {
    let local = sql::in_read_snapshot(handle, |conn| {
        Ok(LocalSnapshot {
            favorites: collect(conn, &favorites::SPEC)?,
            histories: collect(conn, &histories::SPEC)?,
            follows: collect(conn, &follows::SPEC)?,
            search_subscriptions: collect(conn, &search_subscriptions::SPEC)?,
            read_preferences: collect(conn, &reader::PREFERENCE_SPEC)?,
            read_chapters: collect(conn, &reader::CHAPTER_SPEC)?,
            folders: collect(conn, &folders::SPEC)?,
            links: collect(conn, &links::SPEC)?,
        })
    })?;

    let merged = merge_snapshots(local, data, device_id);
    let total = merged.favorites.len()
        + merged.histories.len()
        + merged.follows.len()
        + merged.search_subscriptions.len()
        + merged.folders.len()
        + merged.links.len()
        + merged.read_preferences.len()
        + merged.read_chapters.len();

    let mut payload = Map::new();
    payload.insert("favorites".to_string(), Value::Array(merged.favorites));
    payload.insert("histories".to_string(), Value::Array(merged.histories));
    payload.insert("follows".to_string(), Value::Array(merged.follows));
    payload.insert(
        "searchSubscriptions".to_string(),
        Value::Array(merged.search_subscriptions),
    );
    payload.insert(
        "readPreferences".to_string(),
        Value::Array(merged.read_preferences),
    );
    payload.insert(
        "readChapters".to_string(),
        Value::Array(merged.read_chapters),
    );
    payload.insert("folders".to_string(), Value::Array(merged.folders));
    payload.insert("links".to_string(), Value::Array(merged.links));
    sync_backup::replace_synced_comic_data(handle, &Value::Object(payload))?;
    Ok(total)
}

/// 合并结果（与 Dart `replaceSyncedComicData` 的入参形状一致）。
pub struct MergedComicData {
    pub favorites: Vec<Value>,
    pub histories: Vec<Value>,
    pub follows: Vec<Value>,
    pub search_subscriptions: Vec<Value>,
    pub read_preferences: Vec<Value>,
    pub read_chapters: Vec<Value>,
    pub folders: Vec<Value>,
    pub links: Vec<Value>,
}

/// 合并前的本地数据快照（测试与调用方都可以直接构造）。
#[derive(Default)]
pub struct LocalSnapshot {
    pub favorites: Vec<Value>,
    pub histories: Vec<Value>,
    pub follows: Vec<Value>,
    pub search_subscriptions: Vec<Value>,
    pub read_preferences: Vec<Value>,
    pub read_chapters: Vec<Value>,
    pub folders: Vec<Value>,
    pub links: Vec<Value>,
}

/// 合并核心：纯数据变换，便于单元测试直接喂 JSON。
pub fn merge_snapshots(local: LocalSnapshot, cloud: &Value, device_id: &str) -> MergedComicData {
    let now = row::now_millis();

    let merged_favorites = merge_by_unique_key(local.favorites, rows_of(cloud, "favorites"));
    let merged_histories = merge_by_unique_key(local.histories, rows_of(cloud, "histories"));
    let merged_follows = merge_by_unique_key(local.follows, rows_of(cloud, "follows"));
    let merged_search_subscriptions = merge_by_unique_key(
        local.search_subscriptions,
        rows_of(cloud, "searchSubscriptions"),
    );
    let merged_preferences =
        merge_by_unique_key(local.read_preferences, rows_of(cloud, "readPreferences"));
    let merged_chapters = merge_by_unique_key(local.read_chapters, rows_of(cloud, "readChapters"));

    let mut local_folders = local.folders;
    let mut local_links = local.links;
    let mut cloud_folders: Vec<Value> = rows_of(cloud, "folders")
        .into_iter()
        .filter(is_synced_folder_type)
        .collect();
    let mut cloud_links: Vec<Value> = rows_of(cloud, "links")
        .into_iter()
        .filter(is_synced_folder_type)
        .collect();

    // 旧数据可能没有 syncId，先兜底补一遍，后续才能按 syncId 合并。
    for folder in local_folders.iter_mut().chain(cloud_folders.iter_mut()) {
        if field_str(folder, "syncId").is_empty() {
            set_str(folder, "syncId", &uuid::Uuid::new_v4().to_string());
        }
    }

    let mut merged_folders = merge_by_version_vector(
        local_folders,
        cloud_folders,
        |folder| field_str(folder, "syncId"),
        canonical_json,
        device_id,
        now,
    );

    // 先建 uniqueKey 索引，给旧版 folder 补 parentSyncId。
    let mut folder_index = index_by(&merged_folders, |folder| field_str(folder, "uniqueKey"));
    for index in 0..merged_folders.len() {
        let mut folder = merged_folders[index].clone();
        ensure_folder_parent_sync_id(&mut folder, &folder_index);
        merged_folders[index] = folder;
    }
    folder_index = index_by(&merged_folders, |folder| field_str(folder, "uniqueKey"));

    for link in local_links.iter_mut().chain(cloud_links.iter_mut()) {
        ensure_link_folder_sync_id(link, &folder_index);
    }

    let mut merged_links = merge_by_version_vector(
        local_links,
        cloud_links,
        link_merge_key,
        canonical_json,
        device_id,
        now,
    );

    // 旧版 path|type 形式的 folder uniqueKey 归一化为 parentSyncId|name|type。
    for folder in merged_folders.iter_mut() {
        normalize_folder_unique_key(folder);
    }
    resolve_folder_unique_key_conflicts(&mut merged_folders, &mut merged_links, device_id, now);
    repair_orphan_links(&mut merged_folders, &mut merged_links, device_id, now);
    repair_orphan_folders(&mut merged_folders, &mut merged_links, device_id, now);

    for folder in merged_folders.iter_mut() {
        if field_str(folder, "syncId").is_empty() {
            set_str(folder, "syncId", &uuid::Uuid::new_v4().to_string());
        }
    }

    MergedComicData {
        favorites: strip_ids(merged_favorites),
        histories: strip_ids(merged_histories),
        follows: strip_ids(merged_follows),
        search_subscriptions: strip_ids(merged_search_subscriptions),
        read_preferences: strip_ids(merged_preferences),
        read_chapters: strip_ids(merged_chapters),
        folders: strip_ids(merged_folders),
        links: strip_ids(merged_links),
    }
}

// ---------------------------------------------------------------------------
// 通用工具
// ---------------------------------------------------------------------------

fn collect(conn: &rusqlite::Connection, spec: &crate::db::row::EntitySpec) -> Result<Vec<Value>> {
    let statement = format!(
        "SELECT * FROM {} ORDER BY {}",
        repos::quote(spec.table),
        repos::quote("id")
    );
    repos::conn_models(conn, spec, &statement, &[])
}

fn rows_of(data: &Value, key: &str) -> Vec<Value> {
    data.get(key)
        .and_then(Value::as_array)
        .map(|items| {
            items
                .iter()
                .filter(|item| item.is_object())
                .cloned()
                .collect()
        })
        .unwrap_or_default()
}

fn is_synced_folder_type(record: &Value) -> bool {
    let type_data = field_str(record, "typeData");
    SYNC_FOLDER_TYPES.contains(&type_data.as_str())
}

fn sort_by_updated_desc(rows: &mut [Value]) {
    rows.sort_by_key(|record| std::cmp::Reverse(field_ms(record, "updatedAt")));
}

fn strip_ids(rows: Vec<Value>) -> Vec<Value> {
    rows.into_iter()
        .map(|mut record| {
            if let Value::Object(map) = &mut record {
                map.remove("id");
            }
            record
        })
        .collect()
}

fn field_str(record: &Value, key: &str) -> String {
    record
        .get(key)
        .and_then(Value::as_str)
        .unwrap_or_default()
        .to_string()
}

fn set_str(record: &mut Value, key: &str, value: &str) {
    if let Value::Object(map) = record {
        map.insert(key.to_string(), Value::String(value.to_string()));
    }
}

/// 时间字段 → 毫秒（接受 ISO 字符串或数字）。
fn field_ms(record: &Value, key: &str) -> i64 {
    value_ms(record.get(key))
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

fn set_ms(record: &mut Value, key: &str, millis: i64) {
    if let Value::Object(map) = record {
        map.insert(key.to_string(), Value::String(row::millis_to_iso(millis)));
    }
}

fn is_deleted(record: &Value) -> bool {
    record
        .get("deletedAt")
        .map(|value| !value.is_null())
        .unwrap_or(false)
}

fn set_deleted_at(record: &mut Value, millis: i64) {
    if let Value::Object(map) = record {
        map.insert("deletedAt".to_string(), Value::from(millis));
    }
}

fn clear_deleted_at(record: &mut Value) {
    if let Value::Object(map) = record {
        map.insert("deletedAt".to_string(), Value::Null);
    }
}

fn type_of(record: &Value) -> String {
    field_str(record, "typeData")
}

/// 去掉 `id` 后的确定性 JSON（serde_json 的 Map 按 key 排序）。
fn canonical_json(record: &Value) -> String {
    let mut copy = record.clone();
    if let Value::Object(map) = &mut copy {
        map.remove("id");
    }
    serde_json::to_string(&copy).unwrap_or_default()
}

fn index_by(rows: &[Value], key_of: impl Fn(&Value) -> String) -> HashMap<String, Value> {
    rows.iter().map(|row| (key_of(row), row.clone())).collect()
}

// ---------------------------------------------------------------------------
// LWW（uniqueKey）
// ---------------------------------------------------------------------------

fn merge_by_unique_key(local: Vec<Value>, cloud: Vec<Value>) -> Vec<Value> {
    let mut merged: Vec<Value> = Vec::with_capacity(local.len() + cloud.len());
    let mut positions: HashMap<String, usize> = HashMap::new();
    for record in local {
        positions.insert(field_str(&record, "uniqueKey"), merged.len());
        merged.push(record);
    }
    for record in cloud {
        let key = field_str(&record, "uniqueKey");
        match positions.get(&key) {
            Some(index) => {
                let local_updated = field_ms(&merged[*index], "updatedAt");
                if field_ms(&record, "updatedAt") > local_updated {
                    merged[*index] = record;
                }
            }
            None => {
                positions.insert(key, merged.len());
                merged.push(record);
            }
        }
    }
    merged
}

// ---------------------------------------------------------------------------
// 版本向量
// ---------------------------------------------------------------------------

/// 向量关系。
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
enum VectorRelation {
    Equal,
    LeftDominates,
    RightDominates,
    Conflict,
}

fn vector_of(record: &Value) -> BTreeMap<String, i64> {
    let raw = record.get("versionVectorJson");
    let parsed = match raw {
        Some(Value::String(text)) => serde_json::from_str::<Value>(text).ok(),
        Some(value @ Value::Object(_)) => Some(value.clone()),
        _ => None,
    };
    let mut vector = BTreeMap::new();
    if let Some(Value::Object(map)) = parsed {
        for (key, value) in map {
            let counter = match value {
                Value::Number(number) => number.as_i64().unwrap_or(0),
                Value::String(text) => text.trim().parse::<i64>().unwrap_or(0),
                _ => 0,
            };
            vector.insert(key, counter);
        }
    }
    vector
}

fn set_vector(record: &mut Value, vector: &BTreeMap<String, i64>) {
    if let Value::Object(map) = record {
        map.insert(
            "versionVectorJson".to_string(),
            Value::String(serde_json::to_string(vector).unwrap_or_else(|_| "{}".to_string())),
        );
    }
}

fn compare_vectors(a: &BTreeMap<String, i64>, b: &BTreeMap<String, i64>) -> VectorRelation {
    let keys: BTreeSet<&String> = a.keys().chain(b.keys()).collect();
    let mut left_greater = false;
    let mut right_greater = false;
    for key in keys {
        let av = a.get(key).copied().unwrap_or(0);
        let bv = b.get(key).copied().unwrap_or(0);
        if av > bv {
            left_greater = true;
        }
        if bv > av {
            right_greater = true;
        }
    }
    match (left_greater, right_greater) {
        (false, false) => VectorRelation::Equal,
        (true, false) => VectorRelation::LeftDominates,
        (false, true) => VectorRelation::RightDominates,
        (true, true) => VectorRelation::Conflict,
    }
}

fn merge_vectors(a: &BTreeMap<String, i64>, b: &BTreeMap<String, i64>) -> BTreeMap<String, i64> {
    let mut merged = a.clone();
    for (key, value) in b {
        let current = merged.get(key).copied().unwrap_or(0);
        merged.insert(key.clone(), current.max(*value));
    }
    merged
}

fn bump_vector(vector: &BTreeMap<String, i64>, device_id: &str) -> BTreeMap<String, i64> {
    let mut bumped = vector.clone();
    let next = bumped.get(device_id).copied().unwrap_or(0) + 1;
    bumped.insert(device_id.to_string(), next);
    bumped
}

fn merge_by_version_vector<KeyOf, TieOf>(
    local: Vec<Value>,
    cloud: Vec<Value>,
    key_of: KeyOf,
    tie_of: TieOf,
    device_id: &str,
    now: i64,
) -> Vec<Value>
where
    KeyOf: Fn(&Value) -> String,
    TieOf: Fn(&Value) -> String,
{
    let local_map: Vec<(String, Value)> =
        local.into_iter().map(|row| (key_of(&row), row)).collect();
    let cloud_map: Vec<(String, Value)> =
        cloud.into_iter().map(|row| (key_of(&row), row)).collect();
    let mut local_index: HashMap<String, Value> = HashMap::new();
    for (key, value) in local_map {
        local_index.insert(key, value);
    }
    let mut cloud_index: HashMap<String, Value> = HashMap::new();
    for (key, value) in cloud_map {
        cloud_index.insert(key, value);
    }

    let mut keys: Vec<String> = local_index.keys().cloned().collect();
    for key in cloud_index.keys() {
        if !local_index.contains_key(key) {
            keys.push(key.clone());
        }
    }

    let mut merged = Vec::with_capacity(keys.len());
    for key in keys {
        match (local_index.remove(&key), cloud_index.remove(&key)) {
            (None, Some(cloud_row)) => merged.push(cloud_row),
            (Some(local_row), None) => merged.push(local_row),
            (Some(local_row), Some(cloud_row)) => {
                let relation = compare_vectors(&vector_of(&local_row), &vector_of(&cloud_row));
                match relation {
                    VectorRelation::LeftDominates => merged.push(local_row),
                    VectorRelation::RightDominates => merged.push(cloud_row),
                    VectorRelation::Equal | VectorRelation::Conflict => {
                        let local_updated = field_ms(&local_row, "updatedAt");
                        let cloud_updated = field_ms(&cloud_row, "updatedAt");
                        // 向量与 updatedAt 都相同且内容一致：真正的 identical。
                        if relation == VectorRelation::Equal
                            && local_updated == cloud_updated
                            && tie_of(&local_row) == tie_of(&cloud_row)
                        {
                            merged.push(local_row);
                            continue;
                        }
                        let pick_local = if local_updated != cloud_updated {
                            local_updated > cloud_updated
                        } else {
                            tie_of(&local_row) >= tie_of(&cloud_row)
                        };
                        // 两边向量取并集后再由本设备 bump 一次，保证收敛。
                        let bumped = if pick_local {
                            bump_vector(
                                &merge_vectors(&vector_of(&local_row), &vector_of(&cloud_row)),
                                device_id,
                            )
                        } else {
                            bump_vector(
                                &merge_vectors(&vector_of(&cloud_row), &vector_of(&local_row)),
                                device_id,
                            )
                        };
                        let mut winner = if pick_local { local_row } else { cloud_row };
                        set_vector(&mut winner, &bumped);
                        set_ms(&mut winner, "updatedAt", now);
                        merged.push(winner);
                    }
                }
            }
            (None, None) => {}
        }
    }
    merged
}

// ---------------------------------------------------------------------------
// 文件夹 / 链接
// ---------------------------------------------------------------------------

fn link_merge_key(link: &Value) -> String {
    link_unique_key(
        &field_str(link, "comicUniqueKey"),
        &field_str(link, "folderSyncId"),
        &type_of(link),
    )
}

fn link_unique_key(comic_unique_key: &str, folder_sync_id: &str, type_data: &str) -> String {
    format!("{comic_unique_key}|{folder_sync_id}|{type_data}")
}

/// 旧版 folder uniqueKey（`path|type`）→ path。
fn folder_path_from_unique_key(unique_key: &str, type_data: &str) -> Option<String> {
    let suffix = format!("|{type_data}");
    unique_key
        .strip_suffix(&suffix)
        .map(|path| path.to_string())
}

/// 旧版 link uniqueKey（`comic|folderPath|type`）→ folderPath。
///
/// 只有以 `/` 开头的旧式路径才返回；新式的是 syncId（UUID）。
fn folder_path_from_link_unique_key(unique_key: &str) -> Option<String> {
    let last_pipe = unique_key.rfind('|')?;
    if last_pipe == 0 {
        return None;
    }
    let second_last_pipe = unique_key[..last_pipe].rfind('|')?;
    let folder_path = &unique_key[second_last_pipe + 1..last_pipe];
    if folder_path.starts_with('/') {
        Some(folder_path.to_string())
    } else {
        None
    }
}

fn parent_folder_path(path: &str) -> String {
    let trimmed = path.strip_suffix('/').unwrap_or(path);
    match trimmed.rfind('/') {
        Some(index) if index > 0 => trimmed[..index].to_string(),
        _ => String::new(),
    }
}

fn normalize_folder_unique_key(folder: &mut Value) {
    let parent = field_str(folder, "parentSyncId");
    let name = field_str(folder, "name");
    let type_data = type_of(folder);
    set_str(folder, "uniqueKey", &format!("{parent}|{name}|{type_data}"));
}

fn ensure_folder_parent_sync_id(folder: &mut Value, index: &HashMap<String, Value>) {
    if !field_str(folder, "parentSyncId").is_empty() {
        return;
    }
    let unique_key = field_str(folder, "uniqueKey");
    // 旧版数据 uniqueKey 为 path|type，可从中反推出 parentSyncId。
    if !unique_key.starts_with('/') {
        return;
    }
    let type_data = type_of(folder);
    let Some(path) = folder_path_from_unique_key(&unique_key, &type_data) else {
        return;
    };
    if path.is_empty() {
        return;
    }
    let parent_path = parent_folder_path(&path);
    if parent_path.is_empty() {
        return;
    }
    if let Some(parent) = index.get(&format!("{parent_path}|{type_data}"))
        && !is_deleted(parent)
    {
        let sync_id = field_str(parent, "syncId");
        set_str(folder, "parentSyncId", &sync_id);
    }
}

fn ensure_link_folder_sync_id(link: &mut Value, index: &HashMap<String, Value>) {
    if !field_str(link, "folderSyncId").is_empty() {
        return;
    }
    let unique_key = field_str(link, "uniqueKey");
    let Some(folder_path) = folder_path_from_link_unique_key(&unique_key) else {
        return;
    };
    if folder_path.is_empty() {
        return;
    }
    let key = format!("{folder_path}|{}", type_of(link));
    if let Some(folder) = index.get(&key) {
        let sync_id = field_str(folder, "syncId");
        set_str(link, "folderSyncId", &sync_id);
    }
}

fn collect_subtree_sync_ids(
    root_sync_id: &str,
    folders: &[Value],
    type_data: &str,
) -> HashSet<String> {
    let mut children: HashMap<String, Vec<String>> = HashMap::new();
    for folder in folders {
        if type_of(folder) != type_data {
            continue;
        }
        children
            .entry(field_str(folder, "parentSyncId"))
            .or_default()
            .push(field_str(folder, "syncId"));
    }
    let mut result: HashSet<String> = HashSet::new();
    result.insert(root_sync_id.to_string());
    let mut queue = vec![root_sync_id.to_string()];
    while let Some(parent_id) = queue.pop() {
        if let Some(children) = children.get(&parent_id) {
            for child in children {
                if result.insert(child.clone()) {
                    queue.push(child.clone());
                }
            }
        }
    }
    result
}

fn resolve_folder_conflict(a: &Value, b: &Value) -> bool {
    // 返回 true 表示 a 胜出。
    match compare_vectors(&vector_of(a), &vector_of(b)) {
        VectorRelation::LeftDominates => true,
        VectorRelation::RightDominates => false,
        VectorRelation::Equal | VectorRelation::Conflict => {
            let a_updated = field_ms(a, "updatedAt");
            let b_updated = field_ms(b, "updatedAt");
            if a_updated != b_updated {
                a_updated > b_updated
            } else {
                field_str(a, "syncId") >= field_str(b, "syncId")
            }
        }
    }
}

fn resolve_folder_unique_key_conflicts(
    folders: &mut Vec<Value>,
    links: &mut Vec<Value>,
    device_id: &str,
    now: i64,
) {
    let mut groups: HashMap<String, Vec<usize>> = HashMap::new();
    for (index, folder) in folders.iter().enumerate() {
        groups
            .entry(field_str(folder, "uniqueKey"))
            .or_default()
            .push(index);
    }

    let mut conflicts: Vec<Vec<usize>> = groups
        .into_values()
        .filter(|group| group.len() > 1)
        .collect();
    // 固定顺序，保证同一批数据每次跑出同样结果。
    conflicts.sort();

    let mut removed: HashSet<usize> = HashSet::new();
    for group in conflicts {
        let mut winner_index = group[0];
        for candidate in group.iter().skip(1) {
            if !resolve_folder_conflict(&folders[winner_index], &folders[*candidate]) {
                winner_index = *candidate;
            }
        }
        let winner = folders[winner_index].clone();
        if is_deleted(&winner) {
            tombstone_folder_subtree(&winner, folders, links, device_id, now);
        }
        for loser_index in &group {
            if *loser_index == winner_index {
                continue;
            }
            let loser = folders[*loser_index].clone();
            if is_deleted(&winner) {
                tombstone_folder_subtree(&loser, folders, links, device_id, now);
            } else {
                merge_folder_links(&loser, &winner, folders, links, device_id, now);
            }
            removed.insert(*loser_index);
        }
    }

    if removed.is_empty() {
        return;
    }
    let mut index = 0usize;
    folders.retain(|_| {
        let keep = !removed.contains(&index);
        index += 1;
        keep
    });
}

fn merge_folder_links(
    loser: &Value,
    winner: &Value,
    folders: &mut [Value],
    links: &mut Vec<Value>,
    device_id: &str,
    now: i64,
) {
    let winner_sync_id = field_str(winner, "syncId");
    let loser_sync_id = field_str(loser, "syncId");
    let loser_type = type_of(loser);

    // winner 的版本向量提升一次，标记已经吸收 loser。
    let bumped = bump_vector(
        &merge_vectors(&vector_of(winner), &vector_of(loser)),
        device_id,
    );
    for folder in folders.iter_mut() {
        if field_str(folder, "syncId") == winner_sync_id {
            set_vector(folder, &bumped);
            set_ms(folder, "updatedAt", now);
            break;
        }
    }

    // loser 的直接子文件夹挂到 winner 下。
    for child in folders.iter_mut() {
        if is_deleted(child) || type_of(child) != loser_type {
            continue;
        }
        if field_str(child, "parentSyncId") != loser_sync_id {
            continue;
        }
        set_str(child, "parentSyncId", &winner_sync_id);
        set_ms(child, "updatedAt", now);
    }

    let mut index = links.len();
    while index > 0 {
        index -= 1;
        let link = links[index].clone();
        if is_deleted(&link) || field_str(&link, "folderSyncId") != loser_sync_id {
            continue;
        }

        let comic_unique_key = field_str(&link, "comicUniqueKey");
        let link_type = type_of(&link);
        let existing = links.iter().position(|candidate| {
            !is_deleted(candidate)
                && field_str(candidate, "folderSyncId") == winner_sync_id
                && field_str(candidate, "comicUniqueKey") == comic_unique_key
                && type_of(candidate) == link_type
        });

        match existing {
            Some(existing_index) => {
                let kept_index =
                    resolve_link_conflict(existing_index, index, links, device_id, now);
                let removed_index = if kept_index == existing_index {
                    index
                } else {
                    existing_index
                };
                let kept = links[kept_index].clone();
                if field_str(&kept, "folderSyncId") != winner_sync_id {
                    let mut kept = kept;
                    let comic_unique_key = field_str(&kept, "comicUniqueKey");
                    let kept_type = type_of(&kept);
                    set_str(&mut kept, "folderSyncId", &winner_sync_id);
                    set_str(
                        &mut kept,
                        "uniqueKey",
                        &link_unique_key(&comic_unique_key, &winner_sync_id, &kept_type),
                    );
                    links[kept_index] = kept;
                }
                if removed_index < links.len() {
                    links.remove(removed_index);
                }
            }
            None => {
                let mut link = link;
                set_str(&mut link, "folderSyncId", &winner_sync_id);
                let unique_key = link_unique_key(
                    &field_str(&link, "comicUniqueKey"),
                    &winner_sync_id,
                    &type_of(&link),
                );
                set_str(&mut link, "uniqueKey", &unique_key);
                let bumped = bump_vector(&vector_of(&link), device_id);
                set_vector(&mut link, &bumped);
                set_ms(&mut link, "updatedAt", now);
                links[index] = link;
            }
        }
    }
}

/// 两条指向同一文件夹的链接冲突：返回要保留的那条的索引，并提升其版本向量。
fn resolve_link_conflict(
    a_index: usize,
    b_index: usize,
    links: &mut [Value],
    device_id: &str,
    now: i64,
) -> usize {
    let a = links[a_index].clone();
    let b = links[b_index].clone();
    let keep_a = match compare_vectors(&vector_of(&a), &vector_of(&b)) {
        VectorRelation::LeftDominates => true,
        VectorRelation::RightDominates => false,
        VectorRelation::Equal | VectorRelation::Conflict => {
            let a_updated = field_ms(&a, "updatedAt");
            let b_updated = field_ms(&b, "updatedAt");
            if a_updated != b_updated {
                a_updated > b_updated
            } else {
                canonical_json(&a) >= canonical_json(&b)
            }
        }
    };
    let (winner_index, winner, loser) = if keep_a {
        (a_index, a, b)
    } else {
        (b_index, b, a)
    };
    let bumped = bump_vector(
        &merge_vectors(&vector_of(&winner), &vector_of(&loser)),
        device_id,
    );
    let mut winner = winner;
    set_vector(&mut winner, &bumped);
    set_ms(&mut winner, "updatedAt", now);
    links[winner_index] = winner;
    winner_index
}

fn tombstone_folder_subtree(
    root: &Value,
    folders: &mut [Value],
    links: &mut [Value],
    device_id: &str,
    now: i64,
) {
    let type_data = type_of(root);
    let subtree = collect_subtree_sync_ids(&field_str(root, "syncId"), folders, &type_data);

    for folder in folders.iter_mut() {
        if type_of(folder) != type_data || is_deleted(folder) {
            continue;
        }
        if !subtree.contains(&field_str(folder, "syncId")) {
            continue;
        }
        let bumped = bump_vector(&vector_of(folder), device_id);
        set_vector(folder, &bumped);
        set_deleted_at(folder, now);
        set_ms(folder, "updatedAt", now);
    }

    for link in links.iter_mut() {
        if is_deleted(link) || type_of(link) != type_data {
            continue;
        }
        let folder_sync_id = field_str(link, "folderSyncId");
        if folder_sync_id.is_empty() || !subtree.contains(&folder_sync_id) {
            continue;
        }
        let bumped = bump_vector(&vector_of(link), device_id);
        set_vector(link, &bumped);
        set_deleted_at(link, now);
        set_ms(link, "updatedAt", now);
    }
}

/// 父文件夹已删除 / 不存在的 active folder → tombstone，并清理指向它的链接。
fn repair_orphan_folders(folders: &mut [Value], links: &mut [Value], device_id: &str, now: i64) {
    let mut active: HashMap<String, ()> = HashMap::new();
    for folder in folders.iter() {
        if !field_str(folder, "syncId").is_empty() && !is_deleted(folder) {
            active.insert(field_str(folder, "syncId"), ());
        }
    }

    let mut newly_tombstoned: HashSet<String> = HashSet::new();
    loop {
        let mut changed = false;
        for index in 0..folders.len() {
            if is_deleted(&folders[index]) {
                continue;
            }
            let parent_id = field_str(&folders[index], "parentSyncId");
            if parent_id.is_empty() {
                continue;
            }
            if active.contains_key(&parent_id) {
                continue;
            }
            let sync_id = field_str(&folders[index], "syncId");
            let bumped = bump_vector(&vector_of(&folders[index]), device_id);
            let mut folder = folders[index].clone();
            set_vector(&mut folder, &bumped);
            set_deleted_at(&mut folder, now);
            set_ms(&mut folder, "updatedAt", now);
            folders[index] = folder;
            active.remove(&sync_id);
            newly_tombstoned.insert(sync_id);
            changed = true;
        }
        if !changed {
            break;
        }
    }

    if newly_tombstoned.is_empty() {
        return;
    }
    for index in 0..links.len() {
        if is_deleted(&links[index]) {
            continue;
        }
        let folder_sync_id = field_str(&links[index], "folderSyncId");
        if folder_sync_id.is_empty() || !newly_tombstoned.contains(&folder_sync_id) {
            continue;
        }
        let bumped = bump_vector(&vector_of(&links[index]), device_id);
        let mut link = links[index].clone();
        set_vector(&mut link, &bumped);
        set_deleted_at(&mut link, now);
        set_ms(&mut link, "updatedAt", now);
        links[index] = link;
    }
}

/// 复活被 tombstone 的父文件夹 / 补全旧版路径链，再把链接指向正确的文件夹。
fn repair_orphan_links(folders: &mut Vec<Value>, links: &mut [Value], device_id: &str, now: i64) {
    let mut folder_by_sync_id: HashMap<String, usize> = HashMap::new();
    let mut children_by_parent: HashMap<String, Vec<usize>> = HashMap::new();
    for (index, folder) in folders.iter().enumerate() {
        let sync_id = field_str(folder, "syncId");
        if !sync_id.is_empty() {
            folder_by_sync_id.insert(sync_id, index);
        }
        children_by_parent
            .entry(field_str(folder, "parentSyncId"))
            .or_default()
            .push(index);
    }

    for link_index in 0..links.len() {
        if is_deleted(&links[link_index]) {
            continue;
        }

        // 1) 有 folderSyncId 时先按 syncId 处理 tombstone 冲突。
        let folder_sync_id = field_str(&links[link_index], "folderSyncId");
        if !folder_sync_id.is_empty()
            && let Some(&folder_index) = folder_by_sync_id.get(&folder_sync_id)
        {
            if is_deleted(&folders[folder_index]) {
                if should_resurrect(&links[link_index], &folders[folder_index]) {
                    let mut folder = folders[folder_index].clone();
                    let merged = merge_vectors(&vector_of(&links[link_index]), &vector_of(&folder));
                    let bumped = bump_vector(&merged, device_id);
                    clear_deleted_at(&mut folder);
                    set_vector(&mut folder, &bumped);
                    set_ms(&mut folder, "updatedAt", now);
                    folders[folder_index] = folder;
                } else {
                    let mut link = links[link_index].clone();
                    let merged =
                        merge_vectors(&vector_of(&link), &vector_of(&folders[folder_index]));
                    let bumped = bump_vector(&merged, device_id);
                    set_vector(&mut link, &bumped);
                    set_deleted_at(&mut link, now);
                    set_ms(&mut link, "updatedAt", now);
                    links[link_index] = link;
                    continue;
                }
            }
            let unique_key = link_unique_key(
                &field_str(&links[link_index], "comicUniqueKey"),
                &folder_sync_id,
                &type_of(&links[link_index]),
            );
            let mut link = links[link_index].clone();
            set_str(&mut link, "uniqueKey", &unique_key);
            links[link_index] = link;
            continue;
        }

        // 2) 从旧版 uniqueKey 里解析目标路径，按路径补全祖先文件夹。
        let unique_key = field_str(&links[link_index], "uniqueKey");
        let Some(target_path) = folder_path_from_link_unique_key(&unique_key) else {
            let mut link = links[link_index].clone();
            set_str(&mut link, "folderSyncId", "");
            let next_key =
                link_unique_key(&field_str(&link, "comicUniqueKey"), "", &type_of(&link));
            set_str(&mut link, "uniqueKey", &next_key);
            links[link_index] = link;
            continue;
        };
        if target_path.is_empty() {
            continue;
        }

        let link_type = type_of(&links[link_index]);
        let mut current_parent: Option<String> = None;
        let mut deepest: Option<String> = None;
        let mut aborted = false;

        for segment in target_path.split('/').filter(|item| !item.is_empty()) {
            let sibling_indexes = children_by_parent
                .get(&current_parent.clone().unwrap_or_default())
                .cloned()
                .unwrap_or_default();
            let existing = sibling_indexes.iter().copied().find(|index| {
                field_str(&folders[*index], "name") == segment
                    && type_of(&folders[*index]) == link_type
            });

            let folder_index = match existing {
                Some(index) => {
                    if is_deleted(&folders[index]) {
                        if should_resurrect(&links[link_index], &folders[index]) {
                            let mut folder = folders[index].clone();
                            let merged =
                                merge_vectors(&vector_of(&links[link_index]), &vector_of(&folder));
                            let bumped = bump_vector(&merged, device_id);
                            clear_deleted_at(&mut folder);
                            set_vector(&mut folder, &bumped);
                            set_ms(&mut folder, "updatedAt", now);
                            folders[index] = folder;
                        } else {
                            let mut link = links[link_index].clone();
                            let merged =
                                merge_vectors(&vector_of(&link), &vector_of(&folders[index]));
                            let bumped = bump_vector(&merged, device_id);
                            set_vector(&mut link, &bumped);
                            set_deleted_at(&mut link, now);
                            set_ms(&mut link, "updatedAt", now);
                            links[link_index] = link;
                            aborted = true;
                            break;
                        }
                    }
                    index
                }
                None => {
                    let bumped = bump_vector(&vector_of(&links[link_index]), device_id);
                    let sync_id = uuid::Uuid::new_v4().to_string();
                    let parent = current_parent.clone().unwrap_or_default();
                    let mut folder = new_folder(&sync_id, &parent, segment, &link_type, now);
                    set_vector(&mut folder, &bumped);
                    folders.push(folder);
                    let index = folders.len() - 1;
                    folder_by_sync_id.insert(sync_id, index);
                    children_by_parent.entry(parent).or_default().push(index);
                    index
                }
            };

            current_parent = Some(field_str(&folders[folder_index], "syncId"));
            deepest = Some(field_str(&folders[folder_index], "syncId"));
        }

        // 3) 补齐链接的 folderSyncId 与 uniqueKey。
        if !aborted
            && !is_deleted(&links[link_index])
            && let Some(deepest_sync_id) = deepest
        {
            let mut link = links[link_index].clone();
            set_str(&mut link, "folderSyncId", &deepest_sync_id);
            let next_key = link_unique_key(
                &field_str(&link, "comicUniqueKey"),
                &deepest_sync_id,
                &type_of(&link),
            );
            set_str(&mut link, "uniqueKey", &next_key);
            links[link_index] = link;
        }
    }
}

/// 在修复孤儿链接时补建的文件夹。
fn new_folder(sync_id: &str, parent_sync_id: &str, name: &str, type_data: &str, now: i64) -> Value {
    let mut map = Map::new();
    map.insert("syncId".to_string(), json!(sync_id));
    map.insert(
        "parentSyncId".to_string(),
        if parent_sync_id.is_empty() {
            Value::Null
        } else {
            json!(parent_sync_id)
        },
    );
    map.insert(
        "uniqueKey".to_string(),
        json!(format!("{parent_sync_id}|{name}|{type_data}")),
    );
    map.insert("name".to_string(), json!(name));
    map.insert("typeData".to_string(), json!(type_data));
    map.insert("createdAt".to_string(), json!(row::millis_to_iso(now)));
    map.insert("updatedAt".to_string(), json!(row::millis_to_iso(now)));
    map.insert("deletedAt".to_string(), Value::Null);
    map.insert("coverComicUniqueKey".to_string(), Value::Null);
    map.insert("sortOrder".to_string(), Value::Null);
    Value::Object(map)
}

/// 链接是否应该复活它指向的已删除文件夹。
fn should_resurrect(link: &Value, folder: &Value) -> bool {
    let link_updated = field_ms(link, "updatedAt");
    let folder_updated = field_ms(folder, "updatedAt");
    match compare_vectors(&vector_of(link), &vector_of(folder)) {
        VectorRelation::LeftDominates => true,
        VectorRelation::RightDominates => false,
        VectorRelation::Equal | VectorRelation::Conflict => link_updated >= folder_updated,
    }
}

#[cfg(test)]
mod tests;
