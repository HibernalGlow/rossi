//! 漫画同步合并的单元测试（纯 JSON，不碰数据库）。

use super::*;
use serde_json::json;

fn iso(ms: i64) -> Value {
    json!(row::millis_to_iso(ms))
}

fn favorite(unique_key: &str, updated_at: i64) -> Value {
    json!({
        "id": 7,
        "uniqueKey": unique_key,
        "updatedAt": iso(updated_at),
        "name": unique_key,
    })
}

fn folder(
    sync_id: &str,
    parent: Option<&str>,
    unique_key: &str,
    name: &str,
    updated_at: i64,
    vector: serde_json::Value,
    deleted_at: Option<i64>,
) -> Value {
    json!({
        "syncId": sync_id,
        "parentSyncId": parent,
        "uniqueKey": unique_key,
        "name": name,
        "typeData": "favorite",
        "versionVectorJson": vector.to_string(),
        "deletedAt": deleted_at.map(iso).unwrap_or(Value::Null),
        "createdAt": iso(0),
        "updatedAt": iso(updated_at),
    })
}

fn link(comic: &str, folder_sync_id: &str, updated_at: i64, vector: serde_json::Value) -> Value {
    json!({
        "comicUniqueKey": comic,
        "folderSyncId": folder_sync_id,
        "uniqueKey": format!("{comic}|{folder_sync_id}|favorite"),
        "typeData": "favorite",
        "versionVectorJson": vector.to_string(),
        "deletedAt": Value::Null,
        "updatedAt": iso(updated_at),
    })
}

#[test]
fn favorites_merge_prefers_newer_updated_at() {
    let local = LocalSnapshot {
        favorites: vec![favorite("a", 1_000), favorite("b", 5_000)],
        ..LocalSnapshot::default()
    };
    let cloud = json!({
        "favorites": [favorite("a", 2_000), favorite("b", 4_000)],
    });
    let merged = merge_snapshots(local, &cloud, "device-a");
    let by_key: BTreeMap<String, i64> = merged
        .favorites
        .iter()
        .map(|row| (field_str(row, "uniqueKey"), field_ms(row, "updatedAt")))
        .collect();
    assert_eq!(by_key.get("a"), Some(&2_000));
    assert_eq!(by_key.get("b"), Some(&5_000));
}

#[test]
fn search_subscriptions_merge_prefers_newer_updated_at() {
    let subscription = |key: &str, updated_at: i64, detected: i64| {
        json!({
            "uniqueKey": key,
            "source": "bika",
            "keyword": key,
            "detectedFirstChapterCount": detected,
            "hasUpdate": true,
            "updatedAt": iso(updated_at),
        })
    };
    let local = LocalSnapshot {
        search_subscriptions: vec![
            subscription("sub:a", 1_000, 5),
            subscription("sub:b", 5_000, 1),
        ],
        ..LocalSnapshot::default()
    };
    let cloud = json!({
        "searchSubscriptions": [
            subscription("sub:a", 2_000, 9),
            subscription("sub:b", 4_000, 2),
        ],
    });
    let merged = merge_snapshots(local, &cloud, "device-a");
    let by_key: BTreeMap<String, (i64, i64)> = merged
        .search_subscriptions
        .iter()
        .map(|row| {
            (
                field_str(row, "uniqueKey"),
                (
                    field_ms(row, "updatedAt"),
                    row["detectedFirstChapterCount"]
                        .as_i64()
                        .unwrap_or_default(),
                ),
            )
        })
        .collect();
    assert_eq!(by_key.get("sub:a"), Some(&(2_000, 9)));
    assert_eq!(by_key.get("sub:b"), Some(&(5_000, 1)));
}

#[test]
fn ids_are_stripped_from_the_merged_payload() {
    let local = LocalSnapshot {
        favorites: vec![favorite("a", 1_000)],
        ..LocalSnapshot::default()
    };
    let merged = merge_snapshots(local, &json!({}), "device-a");
    assert!(merged.favorites[0].get("id").is_none());
}

#[test]
fn download_folders_never_participate() {
    let local = LocalSnapshot {
        folders: vec![folder(
            "f1",
            None,
            "/downloads|favorite",
            "downloads",
            1_000,
            json!({"device-a": 1}),
            None,
        )],
        ..LocalSnapshot::default()
    };
    let mut cloud_folder = folder(
        "f2",
        None,
        "/downloads|favorite",
        "downloads",
        9_000,
        json!({"device-b": 1}),
        None,
    );
    cloud_folder["typeData"] = json!("download");
    let merged = merge_snapshots(local, &json!({ "folders": [cloud_folder] }), "device-a");
    assert_eq!(merged.folders.len(), 1);
    assert_eq!(field_str(&merged.folders[0], "syncId"), "f1");
}

#[test]
fn folder_conflict_bumps_the_version_vector() {
    let local = LocalSnapshot {
        folders: vec![folder(
            "f1",
            None,
            "|Comics|favorite",
            "Comics",
            1_000,
            json!({"device-a": 1}),
            None,
        )],
        ..LocalSnapshot::default()
    };
    let cloud = json!({
        "folders": [folder(
            "f1",
            None,
            "|Comics|favorite",
            "Comics",
            2_000,
            json!({"device-b": 1}),
            None,
        )],
    });
    let merged = merge_snapshots(local, &cloud, "device-merge");
    assert_eq!(merged.folders.len(), 1);
    let vector = vector_of(&merged.folders[0]);
    // 冲突 → 向量取并集，再由本设备 bump 一次。
    assert_eq!(vector.get("device-a"), Some(&1));
    assert_eq!(vector.get("device-b"), Some(&1));
    assert_eq!(vector.get("device-merge"), Some(&1));
}

#[test]
fn tombstone_wins_and_takes_the_subtree_with_it() {
    let tombstone = folder(
        "root",
        None,
        "|Comics|favorite",
        "Comics",
        5_000,
        json!({"device-a": 5}),
        Some(5_000),
    );
    let child = folder(
        "child",
        Some("root"),
        "root|Anime|favorite",
        "Anime",
        1_000,
        json!({"device-a": 1}),
        None,
    );
    let local = LocalSnapshot {
        folders: vec![tombstone],
        ..LocalSnapshot::default()
    };
    let cloud = json!({ "folders": [child] });
    let merged = merge_snapshots(local, &cloud, "device-a");
    let by_id: BTreeMap<String, bool> = merged
        .folders
        .iter()
        .map(|row| (field_str(row, "syncId"), is_deleted(row)))
        .collect();
    assert_eq!(by_id.get("root"), Some(&true));
    assert_eq!(by_id.get("child"), Some(&true));
}

#[test]
fn links_follow_the_surviving_folder() {
    let local = LocalSnapshot {
        folders: vec![folder(
            "f1",
            None,
            "|Comics|favorite",
            "Comics",
            1_000,
            json!({"device-a": 1}),
            None,
        )],
        links: vec![link("src:1", "f1", 1_000, json!({"device-a": 1}))],
        ..LocalSnapshot::default()
    };
    let merged = merge_snapshots(local, &json!({}), "device-a");
    assert_eq!(merged.links.len(), 1);
    assert_eq!(field_str(&merged.links[0], "folderSyncId"), "f1");
}

#[test]
fn orphan_folders_are_tombstoned() {
    // 父文件夹不存在：子文件夹不可达，必须被 tombstone。
    let local = LocalSnapshot {
        folders: vec![folder(
            "child",
            Some("missing-parent"),
            "missing-parent|Anime|favorite",
            "Anime",
            1_000,
            json!({"device-a": 1}),
            None,
        )],
        links: vec![link("src:1", "child", 1_000, json!({"device-a": 1}))],
        ..LocalSnapshot::default()
    };
    let merged = merge_snapshots(local, &json!({}), "device-a");
    assert!(is_deleted(&merged.folders[0]));
    assert!(is_deleted(&merged.links[0]));
}

#[test]
fn legacy_link_paths_recreate_the_folder_chain() {
    // 旧版 link.uniqueKey 是 comic|/path|type，folderSyncId 为空。
    let local = LocalSnapshot {
        links: vec![json!({
            "comicUniqueKey": "src:1",
            "folderSyncId": Value::Null,
            "uniqueKey": "src:1|/Comics/Marvel|favorite",
            "typeData": "favorite",
            "versionVectorJson": json!({"device-a": 1}).to_string(),
            "updatedAt": iso(1_000),
            "deletedAt": Value::Null,
        })],
        ..LocalSnapshot::default()
    };
    let merged = merge_snapshots(local, &json!({}), "device-a");
    // 补出 Comics / Marvel 两级文件夹，链接挂到最深层。
    let names: Vec<String> = merged
        .folders
        .iter()
        .map(|row| field_str(row, "name"))
        .collect();
    assert!(names.contains(&"Comics".to_string()), "{names:?}");
    assert!(names.contains(&"Marvel".to_string()), "{names:?}");
    let deepest = merged
        .folders
        .iter()
        .find(|row| field_str(row, "name") == "Marvel")
        .expect("marvel folder");
    assert_eq!(
        field_str(&merged.links[0], "folderSyncId"),
        field_str(deepest, "syncId")
    );
}

#[test]
fn missing_folder_sync_ids_are_generated() {
    let local = LocalSnapshot {
        folders: vec![json!({
            "syncId": "",
            "parentSyncId": Value::Null,
            "uniqueKey": "|Comics|favorite",
            "name": "Comics",
            "typeData": "favorite",
            "versionVectorJson": "{}",
            "deletedAt": Value::Null,
            "createdAt": iso(0),
            "updatedAt": iso(1_000),
        })],
        ..LocalSnapshot::default()
    };
    let merged = merge_snapshots(local, &json!({}), "device-a");
    assert!(!field_str(&merged.folders[0], "syncId").is_empty());
}

#[test]
fn version_vector_relations_are_symmetric() {
    let mut a = BTreeMap::new();
    a.insert("x".to_string(), 2);
    let mut b = BTreeMap::new();
    b.insert("x".to_string(), 2);
    assert_eq!(compare_vectors(&a, &b), VectorRelation::Equal);

    b.insert("y".to_string(), 1);
    assert_eq!(compare_vectors(&a, &b), VectorRelation::RightDominates);
    assert_eq!(compare_vectors(&b, &a), VectorRelation::LeftDominates);

    a.insert("z".to_string(), 1);
    assert_eq!(compare_vectors(&a, &b), VectorRelation::Conflict);
}

#[test]
fn legacy_path_parsing_matches_the_dart_rules() {
    assert_eq!(
        folder_path_from_link_unique_key("src:1|/Comics/Marvel|favorite"),
        Some("/Comics/Marvel".to_string())
    );
    assert_eq!(
        folder_path_from_link_unique_key("src:1|f1-uuid|favorite"),
        None
    );
    assert_eq!(
        folder_path_from_unique_key("/Comics|favorite", "favorite"),
        Some("/Comics".to_string())
    );
    assert_eq!(parent_folder_path("/Comics/Marvel"), "/Comics");
    assert_eq!(parent_folder_path("/Comics"), "");
}
