//! 服务端云同步：设备 ID / 块元数据持久化、同步执行、状态机与自动同步排期。
//!
//! 复用 `breeze_core::sync` 的协议实现（加解密、合并、WebDAV / S3 适配器），
//! 这一层只负责服务端特有的事：
//! - 把同步设备 ID 与设置块元数据存进 `app_meta`；
//! - 用 [`breeze_core::sync::SyncGate`] 保证同一时刻只有一次同步；
//! - 记录最近一次同步的状态，供 `GET /api/v1/sync/status` 与 WebSocket 事件使用；
//! - 按 `UserSetting.globalSettingData` 里的 `syncSetting` 排期自动同步。

use std::collections::BTreeMap;
use std::sync::{Arc, Mutex};
use std::time::Duration;

use anyhow::{Context, Result};
use breeze_core::db::repos::user_settings;
use breeze_core::sync::{
    self, BlockMeta, SyncConfig, SyncGate, SyncMode, SyncOutcome, SyncOverrides,
    SyncService as RemoteService,
};
use serde::Serialize;
use serde_json::{Value, json};
use tokio::sync::broadcast::error::RecvError;

use crate::db::Db;
use crate::events::{EventBus, ServerEvent};

/// 同步设备 ID 在 `app_meta` 里的键。
pub const DEVICE_ID_KEY: &str = "server.sync_device_id";
/// 设置块元数据在 `app_meta` 里的键。
pub const BLOCK_META_KEY: &str = "server.sync_settings_block_meta_v3";
/// 最近一次同步状态在 `app_meta` 里的键。
pub const LAST_STATUS_KEY: &str = "server.sync_last_status";
/// `UserSetting` 表名（表变更事件里用来判断「设置变了，需要重排自动同步」）。
const USER_SETTING_TABLE: &str = "UserSetting";
/// 自动同步间隔下限，避免用户填 0 秒把服务端打成忙等。
const MIN_INTERVAL_SECONDS: u64 = 5;

/// 同步状态取值。
#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize)]
#[serde(rename_all = "camelCase")]
pub enum SyncRunState {
    Never,
    Running,
    Succeeded,
    Failed,
}

impl SyncRunState {
    pub fn as_str(&self) -> &'static str {
        match self {
            Self::Never => "never",
            Self::Running => "running",
            Self::Succeeded => "succeeded",
            Self::Failed => "failed",
        }
    }

    #[allow(dead_code)]
    fn parse(raw: &str) -> Self {
        match raw {
            "running" => Self::Running,
            "succeeded" => Self::Succeeded,
            "failed" => Self::Failed,
            _ => Self::Never,
        }
    }
}

/// 最近一次同步的结果（会持久化到 `app_meta`）。
#[derive(Clone, Debug, Default, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct SyncLastRun {
    pub state: Option<String>,
    pub error: Option<String>,
    pub synced_at: Option<i64>,
    pub mode: Option<String>,
    pub summary: Option<Value>,
}

/// `GET /api/v1/sync/status` 的响应体。
#[derive(Clone, Debug, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct SyncStatusView {
    pub running: bool,
    pub last_status: String,
    pub last_error: Option<String>,
    pub last_synced_at: Option<i64>,
    pub last_mode: Option<String>,
    pub last_summary: Option<Value>,
    pub device_id: String,
    pub configured: bool,
    pub auto_sync: bool,
    pub interval_seconds: u64,
    pub service: String,
    pub sync_settings: bool,
    pub sync_plugins: bool,
}

/// 同步执行结果的 HTTP 视图。
#[derive(Clone, Debug, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct SyncRunResponse {
    pub status: SyncStatusView,
    pub summary: Value,
}

/// 把服务端的 `Db` 包成同步内核需要的宿主环境。
struct DbSyncEnv<'a> {
    db: &'a Db,
    device_id: String,
}

impl sync::SyncEnv for DbSyncEnv<'_> {
    fn handle(&self) -> i64 {
        self.db.handle()
    }

    fn load_global_setting(&self) -> Result<Value> {
        load_global_setting(self.db)
    }

    fn save_global_setting(&self, value: &Value) -> Result<()> {
        let text = serde_json::to_string(value)?;
        user_settings::put_global_setting_data(self.db.handle(), &text)
    }

    fn load_block_meta(&self) -> Result<BTreeMap<String, BlockMeta>> {
        load_block_meta(self.db)
    }

    fn save_block_meta(&self, meta: &BTreeMap<String, BlockMeta>) -> Result<()> {
        save_block_meta(self.db, meta)
    }

    fn device_id(&self) -> &str {
        &self.device_id
    }
}

// ---------------------------------------------------------------------------
// app_meta 读写
// ---------------------------------------------------------------------------

fn read_meta(db: &Db, key: &str) -> Result<Option<String>> {
    let row = db.row(
        "SELECT \"value\" FROM app_meta WHERE \"key\" = ?",
        &[Value::String(key.to_string())],
    )?;
    Ok(row.and_then(|row| row.get("value").and_then(Value::as_str).map(str::to_string)))
}

fn write_meta(db: &Db, key: &str, value: &str) -> Result<()> {
    db.execute(
        "INSERT INTO app_meta (\"key\", \"value\") VALUES (?, ?) \
         ON CONFLICT(\"key\") DO UPDATE SET \"value\" = excluded.\"value\"",
        &[
            Value::String(key.to_string()),
            Value::String(value.to_string()),
        ],
    )?;
    Ok(())
}

/// 读取（必要时生成并持久化）服务端同步设备 ID。
pub fn ensure_device_id(db: &Db) -> Result<String> {
    if let Some(existing) = read_meta(db, DEVICE_ID_KEY)?
        && !existing.trim().is_empty()
    {
        return Ok(existing);
    }
    let generated = sync::new_device_id();
    write_meta(db, DEVICE_ID_KEY, &generated)?;
    Ok(generated)
}

/// 读取设置块元数据（读不到 / 解析失败时返回空表）。
pub fn load_block_meta(db: &Db) -> Result<BTreeMap<String, BlockMeta>> {
    let Some(text) = read_meta(db, BLOCK_META_KEY)? else {
        return Ok(BTreeMap::new());
    };
    if text.trim().is_empty() {
        return Ok(BTreeMap::new());
    }
    let parsed: Value = match serde_json::from_str(&text) {
        Ok(value) => value,
        Err(error) => {
            tracing::warn!("ignoring unreadable sync block meta: {error}");
            return Ok(BTreeMap::new());
        }
    };
    let Some(map) = parsed.as_object() else {
        return Ok(BTreeMap::new());
    };
    Ok(map
        .iter()
        .map(|(name, value)| (name.clone(), BlockMeta::from_json(value)))
        .collect())
}

/// 写入设置块元数据。
pub fn save_block_meta(db: &Db, meta: &BTreeMap<String, BlockMeta>) -> Result<()> {
    let payload: BTreeMap<String, Value> = meta
        .iter()
        .map(|(name, item)| (name.clone(), item.to_json()))
        .collect();
    let text = serde_json::to_string(&payload)?;
    write_meta(db, BLOCK_META_KEY, &text)
}

/// 读取服务端当前全局设置 JSON（`UserSetting.globalSettingData`）。
pub fn load_global_setting(db: &Db) -> Result<Value> {
    let Some(text) = user_settings::get_global_setting_data(db.handle())? else {
        return Ok(Value::Object(Default::default()));
    };
    if text.trim().is_empty() {
        return Ok(Value::Object(Default::default()));
    }
    serde_json::from_str(&text).context("UserSetting.globalSettingData is not valid JSON")
}

/// 读取服务端的同步配置（不校验凭据是否完整）。
pub fn current_sync_config(db: &Db) -> Result<SyncConfig> {
    Ok(SyncConfig::from_setting_json(&load_global_setting(db)?))
}

fn load_last_run(db: &Db) -> SyncLastRun {
    let Ok(Some(text)) = read_meta(db, LAST_STATUS_KEY) else {
        return SyncLastRun::default();
    };
    let Ok(parsed) = serde_json::from_str::<Value>(&text) else {
        return SyncLastRun::default();
    };
    SyncLastRun {
        state: parsed
            .get("state")
            .and_then(Value::as_str)
            .map(str::to_string),
        error: parsed
            .get("error")
            .and_then(Value::as_str)
            .map(str::to_string),
        synced_at: parsed.get("syncedAt").and_then(Value::as_i64),
        mode: parsed
            .get("mode")
            .and_then(Value::as_str)
            .map(str::to_string),
        summary: parsed.get("summary").cloned(),
    }
}

fn save_last_run(db: &Db, run: &SyncLastRun) {
    let payload = json!({
        "state": run.state,
        "error": run.error,
        "syncedAt": run.synced_at,
        "mode": run.mode,
        "summary": run.summary,
    });
    if let Err(error) = write_meta(db, LAST_STATUS_KEY, &payload.to_string()) {
        tracing::warn!("failed to persist sync status: {error:#}");
    }
}

// ---------------------------------------------------------------------------
// 服务
// ---------------------------------------------------------------------------

/// 服务端同步服务。
pub struct SyncService {
    db: Db,
    events: Arc<EventBus>,
    gate: SyncGate,
    running: Arc<Mutex<bool>>,
    device_id: String,
}

impl SyncService {
    /// 构造服务；首次调用会生成并持久化同步设备 ID。
    pub fn new(db: Db, events: Arc<EventBus>) -> Result<Self> {
        let device_id = ensure_device_id(&db)?;
        Ok(Self {
            db,
            events,
            gate: SyncGate::new(),
            running: Arc::new(Mutex::new(false)),
            device_id,
        })
    }

    /// 同步设备 ID（版本向量的来源）。
    pub fn device_id(&self) -> &str {
        &self.device_id
    }

    /// 当前是否正在同步。
    pub fn is_running(&self) -> bool {
        self.running.lock().map(|flag| *flag).unwrap_or(false)
    }

    fn set_running(&self, value: bool) {
        if let Ok(mut flag) = self.running.lock() {
            *flag = value;
        }
    }

    /// 组装状态视图。
    pub fn status(&self) -> Result<SyncStatusView> {
        let config = current_sync_config(&self.db)?;
        let last = load_last_run(&self.db);
        Ok(SyncStatusView {
            running: self.is_running(),
            last_status: last
                .state
                .clone()
                .unwrap_or_else(|| SyncRunState::Never.as_str().to_string()),
            last_error: last.error.clone(),
            last_synced_at: last.synced_at,
            last_mode: last.mode.clone(),
            last_summary: last.summary.clone(),
            device_id: self.device_id.clone(),
            configured: config.is_configured(),
            // 未选服务 / 未填凭据时后台不会排期，状态里如实反映「没有在自动同步」。
            auto_sync: config.wants_auto_sync(),
            interval_seconds: if config.is_configured() {
                config.interval_seconds
            } else {
                0
            },
            service: config.service.name().to_string(),
            sync_settings: config.sync_settings,
            sync_plugins: config.sync_plugins,
        })
    }

    /// 手动 / 自动执行一次同步，并把状态与事件都发出去。
    ///
    /// 返回 `Err` 时错误已经通过 `sync.failed` 广播；调用方只需映射 HTTP 状态。
    pub async fn run(&self, mode: SyncMode, overrides: SyncOverrides) -> Result<SyncRunResponse> {
        if self.is_running() {
            return Err(sync::sync_already_running());
        }
        self.set_running(true);
        self.events.publish(
            "sync.started",
            json!({
                "mode": mode.as_str(),
                "manual": mode.is_manual(),
            }),
        );

        let env = DbSyncEnv {
            db: &self.db,
            device_id: self.device_id.clone(),
        };
        let result = sync::run_sync(&env, &self.gate, mode, overrides).await;

        let run = match &result {
            Ok(outcome) => {
                let summary = outcome.to_json();
                self.events.publish(
                    "sync.succeeded",
                    json!({
                        "mode": mode.as_str(),
                        "manual": mode.is_manual(),
                        "summary": summary.clone(),
                    }),
                );
                SyncLastRun {
                    state: Some(SyncRunState::Succeeded.as_str().to_string()),
                    error: None,
                    synced_at: Some(breeze_core::db::row::now_millis()),
                    mode: Some(mode.as_str().to_string()),
                    summary: Some(summary),
                }
            }
            Err(error) => {
                let message = format!("{error:#}");
                self.events.publish(
                    "sync.failed",
                    json!({
                        "mode": mode.as_str(),
                        "manual": mode.is_manual(),
                        "error": message,
                        "decryptionFailed": sync::is_decryption_error(error),
                    }),
                );
                SyncLastRun {
                    state: Some(SyncRunState::Failed.as_str().to_string()),
                    error: Some(message),
                    synced_at: None,
                    mode: Some(mode.as_str().to_string()),
                    summary: None,
                }
            }
        };
        save_last_run(&self.db, &run);
        self.set_running(false);
        result.map(|outcome| self.response(outcome.mode, outcome.to_json()))
    }

    fn response(&self, _mode: Option<SyncMode>, summary: Value) -> SyncRunResponse {
        SyncRunResponse {
            status: self.status().unwrap_or_else(|_| SyncStatusView {
                running: false,
                last_status: SyncRunState::Never.as_str().to_string(),
                last_error: None,
                last_synced_at: None,
                last_mode: None,
                last_summary: None,
                device_id: self.device_id.clone(),
                configured: false,
                auto_sync: false,
                interval_seconds: 0,
                service: RemoteService::None.name().to_string(),
                sync_settings: false,
                sync_plugins: false,
            }),
            summary,
        }
    }

    /// 连接测试（不置 running，也不落状态）。
    pub async fn test_connection(&self) -> Result<()> {
        let config = current_sync_config(&self.db)?;
        sync::test_connection(&config).await
    }

    /// 是否应当排期自动同步，以及间隔（秒）。
    pub fn auto_sync_interval(&self) -> Result<Option<u64>> {
        let config = current_sync_config(&self.db)?;
        if !config.wants_auto_sync() {
            return Ok(None);
        }
        Ok(Some(config.interval_seconds.max(MIN_INTERVAL_SECONDS)))
    }

    /// 后台自动同步循环：设置变化时重新排期，`shutdown` 关闭时退出。
    pub async fn scheduler_loop(&self, mut shutdown: tokio::sync::watch::Receiver<bool>) {
        let mut events = self.events.subscribe();
        loop {
            if *shutdown.borrow() {
                break;
            }
            let interval = match self.auto_sync_interval() {
                Ok(Some(seconds)) => seconds,
                Ok(None) => {
                    // 未启用自动同步：等下一次设置变更。
                    tokio::select! {
                        changed = shutdown.changed() => {
                            if changed.is_err() || *shutdown.borrow() { break; }
                        }
                        event = events.recv() => {
                            if is_settings_change(event) { continue; }
                        }
                    }
                    continue;
                }
                Err(error) => {
                    tracing::warn!("failed to read sync config: {error:#}");
                    60
                }
            };

            let deadline = tokio::time::Instant::now() + Duration::from_secs(interval);
            let mut rearm = false;
            loop {
                tokio::select! {
                    _ = tokio::time::sleep_until(deadline) => break,
                    changed = shutdown.changed() => {
                        if changed.is_err() || *shutdown.borrow() {
                            return;
                        }
                        rearm = true;
                        break;
                    }
                    event = events.recv() => {
                        // `UserSetting` 变了就重新排期，其它表变更忽略。
                        if is_settings_change(event) {
                            rearm = true;
                            break;
                        }
                    }
                }
            }
            if rearm {
                continue;
            }
            if self.auto_sync_interval().ok().flatten().is_none() {
                continue;
            }
            if let Err(error) = self.run(SyncMode::Auto, SyncOverrides::default()).await {
                tracing::warn!("scheduled sync failed: {error:#}");
            }
        }
    }
}

fn is_settings_change(event: Result<ServerEvent, RecvError>) -> bool {
    match event {
        Ok(event) => {
            if event.kind != "db.change" {
                return false;
            }
            event
                .data
                .get("tables")
                .and_then(Value::as_array)
                .map(|tables| {
                    tables
                        .iter()
                        .any(|table| table.as_str() == Some(USER_SETTING_TABLE))
                })
                .unwrap_or(false)
        }
        // 订阅落后可能漏掉设置变更，重排一次最安全。
        Err(RecvError::Lagged(_)) => true,
        Err(RecvError::Closed) => true,
    }
}

/// 内部同步结果 → HTTP 视图（供路由直接复用）。
pub fn outcome_summary(outcome: &SyncOutcome) -> Value {
    outcome.to_json()
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::test_support::temp_state;
    use breeze_core::sync::SyncService as Remote;

    /// `temp_state` 会拉起下载 worker，所以每个用例都需要 tokio 运行时。
    async fn state(prefix: &str) -> crate::state::AppState {
        temp_state(prefix)
    }

    #[tokio::test]
    async fn device_id_is_generated_once_and_persisted() {
        let state = state("sync_device_id").await;
        let first = ensure_device_id(&state.db).unwrap();
        assert_eq!(first.len(), 36, "UUIDv4 字符串长度");
        let second = ensure_device_id(&state.db).unwrap();
        assert_eq!(first, second, "重复调用不应生成新 ID");
        assert_eq!(state.sync.device_id(), first);
    }

    #[tokio::test]
    async fn block_meta_round_trips_through_app_meta() {
        let state = state("sync_block_meta").await;
        assert!(load_block_meta(&state.db).unwrap().is_empty());

        let mut meta = BTreeMap::new();
        meta.insert(
            "plugins".to_string(),
            BlockMeta {
                updated_at: 10,
                hash: "h".to_string(),
            },
        );
        save_block_meta(&state.db, &meta).unwrap();
        let loaded = load_block_meta(&state.db).unwrap();
        assert_eq!(loaded.len(), 1);
        assert_eq!(loaded.get("plugins").unwrap().updated_at, 10);

        // 坏数据不应让同步崩掉。
        write_meta(&state.db, BLOCK_META_KEY, "not json").unwrap();
        assert!(load_block_meta(&state.db).unwrap().is_empty());
    }

    #[tokio::test]
    async fn status_reports_unconfigured_state() {
        let state = state("sync_status_empty").await;
        let status = state.sync.status().unwrap();
        assert!(!status.running);
        assert_eq!(status.last_status, "never");
        assert!(!status.configured);
        assert_eq!(status.service, Remote::None.name());
        assert!(!status.auto_sync);
        assert_eq!(status.interval_seconds, 0);
    }

    #[tokio::test]
    async fn status_reads_the_persisted_global_setting() {
        let state = state("sync_status_configured").await;
        let global = json!({
            "syncSetting": {
                "syncServiceType": "webdav",
                "autoSync": true,
                "syncInterval": 2,
                "syncIntervalUnit": "minute",
                "syncSettings": true,
                "syncPlugins": true,
                "webdavSetting": {"host": "https://dav", "username": "u", "password": "p"}
            }
        });
        user_settings::put_global_setting_data(state.db.handle(), &global.to_string()).unwrap();
        let status = state.sync.status().unwrap();
        assert!(status.configured);
        assert!(status.auto_sync);
        assert_eq!(status.interval_seconds, 120);
        assert_eq!(status.service, "webdav");
        assert!(status.sync_settings);
        assert!(status.sync_plugins);
        assert_eq!(state.sync.auto_sync_interval().unwrap(), Some(120));
    }

    #[tokio::test]
    async fn run_without_configuration_fails_cleanly() {
        let state = state("sync_unconfigured_run").await;
        let error = state
            .sync
            .run(SyncMode::Auto, SyncOverrides::default())
            .await
            .expect_err("未配置时必须报错");
        assert!(error.to_string().contains("未配置同步服务"), "{error}");
        assert!(!state.sync.is_running());
    }
}
