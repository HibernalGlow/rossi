//! 同步内核的单元测试：配置解析、单飞锁、设置/插件合并与块元数据。

use super::*;
use serde_json::json;

fn webdav_state() -> Value {
    json!({
        "syncSetting": {
            "syncServiceType": "webdav",
            "encryptionKey": "breeze-key",
            "syncSettings": true,
            "syncPlugins": false,
            "autoSync": true,
            "syncInterval": 3,
            "syncIntervalUnit": "minute",
            "webdavSetting": {
                "host": "https://dav.example.com",
                "username": "user",
                "password": "pass"
            },
            "s3Setting": {}
        }
    })
}

#[test]
fn config_parses_webdav_settings() {
    let config = SyncConfig::from_setting_json(&webdav_state());
    assert!(config.is_configured());
    assert_eq!(config.service.name(), "webdav");
    assert_eq!(config.encryption_key, "breeze-key");
    assert!(config.sync_settings);
    assert!(!config.sync_plugins);
    assert_eq!(config.interval_seconds, 180);
    assert!(config.wants_auto_sync());
}

#[test]
fn config_parses_s3_settings() {
    let state = json!({
        "syncSetting": {
            "syncServiceType": "s3",
            "autoSync": false,
            "s3Setting": {
                "endpoint": "minio.local",
                "accessKey": "ak",
                "secretKey": "sk",
                "bucket": "breeze",
                "region": "cn-east-1",
                "useSSL": false,
                "port": 9000,
                "pathStyle": true
            }
        }
    });
    let config = SyncConfig::from_setting_json(&state);
    assert!(config.is_configured());
    assert_eq!(config.service.name(), "s3");
    assert!(!config.sync_settings);
    assert!(!config.wants_auto_sync(), "autoSync 关闭时不应排期");
}

#[test]
fn config_with_no_service_is_not_configured() {
    let config = SyncConfig::from_setting_json(&json!({}));
    assert!(!config.is_configured());
    assert_eq!(config.service.name(), "none");
    assert!(!config.wants_auto_sync());
}

#[test]
fn interval_unit_is_honoured() {
    for (unit, expected) in [("second", 2u64), ("minute", 120), ("hour", 7200)] {
        let mut state = webdav_state();
        state["syncSetting"]["syncInterval"] = json!(2);
        state["syncSetting"]["syncIntervalUnit"] = json!(unit);
        assert_eq!(
            SyncConfig::from_setting_json(&state).interval_seconds,
            expected,
            "unit {unit}"
        );
    }
}

#[test]
fn gate_is_single_flight() {
    let runtime = tokio::runtime::Builder::new_current_thread()
        .enable_all()
        .build()
        .expect("runtime");
    runtime.block_on(async {
        let gate = SyncGate::new();
        let first = gate.try_enter();
        assert!(first.is_some());
        assert!(gate.try_enter().is_none(), "第二次进入应被拒绝");
        drop(first);
        assert!(gate.try_enter().is_some(), "释放后应能再次进入");
    });
}

#[test]
fn sync_mode_round_trips_through_strings() {
    for mode in [
        SyncMode::Auto,
        SyncMode::Upload,
        SyncMode::ForceUpload,
        SyncMode::Download,
        SyncMode::Test,
    ] {
        assert_eq!(SyncMode::parse(mode.as_str()), Some(mode));
    }
    assert_eq!(SyncMode::parse("force_upload"), Some(SyncMode::ForceUpload));
    assert_eq!(SyncMode::parse("nope"), None);
    assert!(SyncMode::Upload.is_manual());
    assert!(!SyncMode::Auto.is_manual());
}

#[test]
fn block_meta_round_trips() {
    let meta = BlockMeta {
        updated_at: 1234,
        hash: "abc".to_string(),
    };
    assert_eq!(BlockMeta::from_json(&meta.to_json()), meta);
    // 字符串时间戳也要能读（旧负载里有这种写法）。
    assert_eq!(
        BlockMeta::from_json(&json!({"updatedAt": "42", "hash": "h"})).updated_at,
        42
    );
}

#[test]
fn setting_items_merge_by_timestamp_and_keep_local_on_ties() {
    let mut local = BTreeMap::new();
    local.insert(
        "themeMode".to_string(),
        SyncedSettingItem {
            value: json!("dark"),
            updated_at: 100,
        },
    );
    let mut remote = BTreeMap::new();
    remote.insert(
        "themeMode".to_string(),
        SyncedSettingItem {
            value: json!("light"),
            updated_at: 100,
        },
    );
    remote.insert(
        "locale".to_string(),
        SyncedSettingItem {
            value: json!("en"),
            updated_at: 200,
        },
    );
    let merged = settings::merge_synced_setting_items(&local, &remote);
    assert_eq!(merged.get("themeMode").unwrap().value, json!("dark"));
    assert_eq!(merged.get("locale").unwrap().value, json!("en"));
    assert!(settings::setting_items_differ(&local, &merged));
}

#[test]
fn settings_payload_round_trips_through_the_snapshot_parser() {
    let state = json!({
        "themeMode": "dark",
        "readSetting": {"readMode": 2},
        "settingUpdatedAt": {"themeMode": 500, "readSetting.readMode": 900},
        "syncSetting": {"syncSettings": true, "syncPlugins": false, "settingsSyncTime": 0},
    });
    let snapshot = settings::build_local_snapshot(&state, &BTreeMap::new(), None);
    assert_eq!(snapshot.items.len(), 2);
    assert_eq!(snapshot.sync_time(), 900);

    let payload = settings::build_payload(&state, &snapshot);
    let parsed = settings::snapshot_from_payload(&payload, 0);
    assert_eq!(parsed.items.len(), 2);
    assert_eq!(parsed.items.get("themeMode").unwrap().updated_at, 500);
    assert_eq!(parsed.blocks.len(), 3, "旧版三块必须仍然生成");
    // globalSetting 要剔除本地专属字段。
    assert!(payload["globalSetting"].get("syncSetting").is_none());
}

#[test]
fn local_only_settings_never_reach_the_payload() {
    let state = json!({
        "themeMode": "dark",
        "customExportPath": "/tmp/export",
        "windowWidth": 1280,
        "syncSetting": {"syncSettings": false, "settingsSyncTime": 0},
    });
    let syncable = settings::extract_syncable_settings_data(&state);
    assert!(syncable.get("customExportPath").is_none());
    assert!(syncable.get("windowWidth").is_none());
    assert!(syncable.get("syncSetting").is_none());
    assert_eq!(syncable.get("themeMode"), Some(&json!("dark")));
}

#[test]
fn nested_setting_values_are_written_back() {
    let mut json = json!({"readSetting": {"readMode": 1}});
    settings::set_setting_json_value(&mut json, "readSetting.readMode", json!(3));
    settings::set_setting_json_value(&mut json, "eInkSetting.enabled", json!(true));
    assert_eq!(json["readSetting"]["readMode"], json!(3));
    assert_eq!(json["eInkSetting"]["enabled"], json!(true));
}

#[test]
fn legacy_payload_without_items_is_synthesized() {
    // 旧客户端只写 globalSetting + 三块，没有 settingItems。
    let payload = json!({
        "version": "v1",
        "schemaVersion": "v2",
        "syncTime": 4321,
        "globalSetting": {"themeMode": "dark", "readSetting": {"readMode": 2}},
        "blocks": {
            "appearance": {"updatedAt": 4000, "data": {"themeMode": "dark"}},
            "reader": {"updatedAt": 4321, "data": {"readMode": 2}}
        }
    });
    let snapshot = settings::snapshot_from_payload(&payload, 0);
    assert_eq!(snapshot.items.get("themeMode").unwrap().updated_at, 4000);
    assert_eq!(
        snapshot
            .items
            .get("readSetting.readMode")
            .unwrap()
            .updated_at,
        4321
    );
    assert_eq!(
        snapshot.items.get("readSetting.readMode").unwrap().value,
        json!(2)
    );
}

#[test]
fn plugin_script_field_merge_prefers_newer_script() {
    let local = json!({
        "uuid": "p1",
        "version": "1.0",
        "originScript": "local-script",
        "scriptUpdatedAt": 100,
        "updatedAt": 900,
        "isDeleted": false,
    });
    let remote = json!({
        "uuid": "p1",
        "version": "2.0",
        "originScript": "remote-script",
        "scriptUpdatedAt": 500,
        "updatedAt": 200,
        "isDeleted": false,
    });
    let merged = plugins::merge_plugin_info_entry(&local, &remote, false);
    // 元数据取更新的本地（updatedAt 更大），脚本取更新的远端（scriptUpdatedAt 更大）。
    assert_eq!(merged["originScript"], json!("remote-script"));
    assert_eq!(merged["version"], json!("2.0"));
    assert_eq!(merged["scriptUpdatedAt"], json!(500));
}

#[test]
fn plugin_block_merge_keeps_union_of_infos_and_configs() {
    let local = json!({
        "pluginInfos": [{"uuid": "p1", "version": "1.0", "updatedAt": 100}],
        "pluginConfigs": [{"name": "a", "config": "1"}]
    });
    let remote = json!({
        "pluginInfos": [{"uuid": "p2", "version": "1.0", "updatedAt": 200}],
        "pluginConfigs": [{"name": "b", "config": "2"}]
    });
    let merged = plugins::merge_plugin_block_data(&local, &remote, false);
    assert_eq!(merged["pluginInfos"].as_array().unwrap().len(), 2);
    assert_eq!(merged["pluginConfigs"].as_array().unwrap().len(), 2);
}

#[test]
fn plugin_config_name_candidates_cover_both_spellings() {
    let candidates = plugins::plugin_config_name_candidates("abc-def");
    assert!(candidates.contains("abc-def"));
    assert!(candidates.contains("(abc-def)"));
    assert!(candidates.contains("plugin_info_abc_def"));
}

#[test]
fn decryption_error_is_reported_as_such() {
    let raw = br#"{"version":"v1"}"#.to_vec();
    let bytes = codec::encode_payload(&raw, "key-a").unwrap();
    let error = codec::decode_payload(&bytes, "key-b").unwrap_err();
    assert!(codec::is_decryption_error(&error));
    assert_eq!(error.to_string(), SyncDecryptionError::MESSAGE);
}

#[test]
fn outcome_serializes_camel_case_fields() {
    let outcome = SyncOutcome {
        mode: Some(SyncMode::Upload),
        comic_uploaded: true,
        comic_merged_records: 3,
        ..SyncOutcome::default()
    };
    let json = outcome.to_json();
    assert_eq!(json["mode"], json!("upload"));
    assert_eq!(json["comicUploaded"], json!(true));
    assert_eq!(json["comicMergedRecords"], json!(3));
}

#[test]
fn already_running_error_is_detectable() {
    let error = sync_already_running();
    assert!(error.to_string().contains("正在运行"));
}

#[test]
fn server_keeps_opaque_skwir_block_on_settings_upload() {
    let state = webdav_state();
    let block =
        json!({"updatedAt": 42, "data": {"version": 1, "records": [{"key": "tags.pinned"}]}});
    let remote = settings::snapshot_from_payload(&json!({"blocks": {"skwir": block}}), 42);
    let merged =
        settings::merge_snapshots(&state, &Default::default(), &remote, &Default::default());
    let payload = settings::build_payload(&merged.merged_state, &merged.merged_snapshot);
    assert_eq!(merged.sync_time, 42);
    assert_eq!(payload["blocks"]["skwir"], block);
}
