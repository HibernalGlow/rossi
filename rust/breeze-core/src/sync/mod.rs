//! 云同步协议：加解密、漫画/设置/插件合并、WebDAV 与 S3 适配器、单飞锁。
//!
//! 这一层是 App 与 `breeze-server` 共用的同步内核：
//! - **wire 兼容**：压缩（brotli q11）、加密（AES-256-CTR）、文件名（
//!   `comic_<ts>.bin` / `settings_<ts>.bin` / `*.md5`）与 Dart 侧完全一致，
//!   云端数据因此可以在独立 App 与服务端之间互换；
//! - **存储无关**：设置 JSON 与块元数据的读写通过 [`SyncEnv`] 抽象，
//!   服务端落在 `app_meta`，App 侧可以落在 `SharedPreferences`；
//! - **单飞**：同一进程内同一时刻只允许一次同步，避免并发写云端。

pub mod codec;
pub mod comic;
pub mod paths;
pub mod plugins;
pub mod remote;
pub mod s3;
pub mod settings;

use std::collections::{BTreeMap, BTreeSet};
use std::sync::Arc;

use anyhow::{Result, anyhow};
use serde_json::{Map, Value, json};
use tokio::sync::{Mutex, OwnedMutexGuard};

use crate::db::repos::plugins as plugin_repos;
use crate::db::row;

pub use codec::{SyncDecryptionError, is_decryption_error, is_not_found_error, md5_hex};
pub use paths::{SYNC_DATA_VERSION, SyncLayout};
pub use remote::{RemoteAdapter, SyncService, WebDavConfig};
pub use s3::S3Config;
pub use settings::{BlockMeta, SettingsBlock, SettingsSnapshot, SyncedSettingItem};

/// 服务端同步块元数据在 `app_meta` 里的键。
pub const SETTINGS_BLOCK_META_KEY: &str = "server.sync_settings_block_meta_v3";

// ---------------------------------------------------------------------------
// 模式与配置
// ---------------------------------------------------------------------------

/// 同步模式。
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum SyncMode {
    /// 常规自动同步：下拉 → 合并 → 上传。
    Auto,
    /// 手动上传：漫画数据覆盖云端，设置/插件走合并。
    Upload,
    /// 强制覆盖上传：跳过解密预检，直接以本机为准覆盖云端。
    ForceUpload,
    /// 手动下载：把云端数据合并到本机，不回传。
    Download,
    /// 只做连接测试。
    Test,
}

impl SyncMode {
    /// 对外字符串（HTTP / WebSocket 事件用）。
    pub fn as_str(&self) -> &'static str {
        match self {
            Self::Auto => "auto",
            Self::Upload => "upload",
            Self::ForceUpload => "forceUpload",
            Self::Download => "download",
            Self::Test => "test",
        }
    }

    /// 解析 HTTP 请求里的模式名。
    pub fn parse(raw: &str) -> Option<Self> {
        match raw.trim() {
            "auto" => Some(Self::Auto),
            "upload" => Some(Self::Upload),
            "forceUpload" | "force_upload" => Some(Self::ForceUpload),
            "download" => Some(Self::Download),
            "test" => Some(Self::Test),
            _ => None,
        }
    }

    /// 是否是用户在 UI 上显式触发的同步（影响事件文案）。
    pub fn is_manual(&self) -> bool {
        !matches!(self, Self::Auto)
    }
}

/// 同步配置快照（从 `GlobalSetting.syncSetting` 解析）。
#[derive(Clone, Debug, Default)]
pub struct SyncConfig {
    pub service: SyncService,
    pub encryption_key: String,
    pub sync_settings: bool,
    pub sync_plugins: bool,
    pub auto_sync: bool,
    /// 自动同步间隔（秒），0 表示无法解析 / 未启用。
    pub interval_seconds: u64,
}

impl SyncConfig {
    /// 从 `GlobalSettingState` 的 JSON 解析同步配置。
    pub fn from_setting_json(state: &Value) -> Self {
        let sync_setting = state.get("syncSetting").cloned().unwrap_or(Value::Null);
        let text = |key: &str| -> String {
            sync_setting
                .get(key)
                .and_then(Value::as_str)
                .unwrap_or_default()
                .to_string()
        };
        let flag = |key: &str, fallback: bool| -> bool {
            sync_setting
                .get(key)
                .and_then(Value::as_bool)
                .unwrap_or(fallback)
        };

        let service = match text("syncServiceType").as_str() {
            "webdav" => {
                let webdav = sync_setting
                    .get("webdavSetting")
                    .cloned()
                    .unwrap_or(Value::Null);
                let field = |key: &str| -> String {
                    webdav
                        .get(key)
                        .and_then(Value::as_str)
                        .unwrap_or_default()
                        .to_string()
                };
                SyncService::WebDav(WebDavConfig {
                    host: field("host"),
                    username: field("username"),
                    password: field("password"),
                })
            }
            "s3" => SyncService::S3(s3::s3_config_from_json(
                sync_setting.get("s3Setting").unwrap_or(&Value::Null),
            )),
            _ => SyncService::None,
        };

        let interval_value = sync_setting
            .get("syncInterval")
            .and_then(Value::as_i64)
            .unwrap_or(5)
            .max(0) as u64;
        let unit_seconds = match text("syncIntervalUnit").as_str() {
            "second" => 1,
            "hour" => 3600,
            _ => 60,
        };

        let auto_sync = flag("autoSync", true);
        Self {
            service,
            encryption_key: text("encryptionKey"),
            sync_settings: flag("syncSettings", false),
            sync_plugins: flag("syncPlugins", false),
            auto_sync,
            interval_seconds: if auto_sync {
                interval_value * unit_seconds
            } else {
                0
            },
        }
    }

    /// 是否配置完整（选了服务且凭据齐全）。
    pub fn is_configured(&self) -> bool {
        self.service.is_configured()
    }

    /// 是否需要在后台按间隔自动同步。
    pub fn wants_auto_sync(&self) -> bool {
        self.is_configured() && self.auto_sync && self.interval_seconds > 0
    }
}

// ---------------------------------------------------------------------------
// 宿主环境
// ---------------------------------------------------------------------------

/// 同步宿主：把「读设置 / 写设置 / 块元数据 / 设备 ID」交给调用方实现。
///
/// `Send + Sync` 是硬要求：同步是 `async` 的，宿主会被持有跨 `.await`，
/// 在 `axum` 里必须能跨线程（`Handler` 要求 future 为 `Send`）。
pub trait SyncEnv: Send + Sync {
    /// SQLite 句柄。
    fn handle(&self) -> i64;
    /// 读取当前全局设置 JSON（`GlobalSettingState.toJson()` 形状）。
    fn load_global_setting(&self) -> Result<Value>;
    /// 写回合并后的全局设置 JSON。
    fn save_global_setting(&self, value: &Value) -> Result<()>;
    /// 读取设置块元数据。
    fn load_block_meta(&self) -> Result<BTreeMap<String, BlockMeta>>;
    /// 保存设置块元数据。
    fn save_block_meta(&self, meta: &BTreeMap<String, BlockMeta>) -> Result<()>;
    /// 同步设备 ID（版本向量用）。
    fn device_id(&self) -> &str;
}

/// 单次同步的覆盖项（HTTP 请求体里的 `syncSettings` / `syncPlugins`）。
#[derive(Clone, Copy, Debug, Default)]
pub struct SyncOverrides {
    pub sync_settings: Option<bool>,
    pub sync_plugins: Option<bool>,
}

impl SyncOverrides {
    /// 把覆盖项套到配置上。
    pub fn apply(&self, config: &mut SyncConfig) {
        if let Some(value) = self.sync_settings {
            config.sync_settings = value;
        }
        if let Some(value) = self.sync_plugins {
            config.sync_plugins = value;
        }
    }
}

/// 生成一个新的同步设备 ID（UUIDv4）。
pub fn new_device_id() -> String {
    uuid::Uuid::new_v4().to_string()
}

/// 同步单飞锁：同一时刻只允许一次同步。
#[derive(Clone, Default)]
pub struct SyncGate {
    inner: Arc<Mutex<()>>,
}

impl SyncGate {
    pub fn new() -> Self {
        Self::default()
    }

    /// 尝试独占；已在同步中返回 `None`。
    pub fn try_enter(&self) -> Option<OwnedMutexGuard<()>> {
        match Arc::clone(&self.inner).try_lock_owned() {
            Ok(guard) => Some(guard),
            Err(_) => None,
        }
    }
}

// ---------------------------------------------------------------------------
// 结果
// ---------------------------------------------------------------------------

/// 一次同步的结果。
#[derive(Clone, Debug, Default)]
pub struct SyncOutcome {
    pub mode: Option<SyncMode>,
    /// 本次是否上传了新的漫画数据。
    pub comic_uploaded: bool,
    /// 本次从云端读取并合并的漫画文件。
    pub comic_remote_file: Option<String>,
    /// 合并进本地库的漫画记录总数。
    pub comic_merged_records: usize,
    /// 是否处理了设置 / 插件。
    pub settings_synced: bool,
    /// 是否把云端设置应用到了本机。
    pub settings_applied: bool,
    /// 是否把云端插件块应用到了本机。
    pub plugins_applied: bool,
    /// 清理掉的旧文件数量。
    pub remote_cleaned: usize,
}

impl SyncOutcome {
    /// 供 HTTP 响应输出的 JSON。
    pub fn to_json(&self) -> Value {
        json!({
            "mode": self.mode.map(|mode| mode.as_str()).unwrap_or(""),
            "comicUploaded": self.comic_uploaded,
            "comicRemoteFile": self.comic_remote_file.clone().unwrap_or_default(),
            "comicMergedRecords": self.comic_merged_records,
            "settingsSynced": self.settings_synced,
            "settingsApplied": self.settings_applied,
            "pluginsApplied": self.plugins_applied,
            "remoteCleaned": self.remote_cleaned,
        })
    }
}

/// 一次同步的互斥错误（已有同步在跑）。
pub fn sync_already_running() -> anyhow::Error {
    anyhow!("已有同步任务正在运行")
}

// ---------------------------------------------------------------------------
// 入口
// ---------------------------------------------------------------------------

/// 执行一次同步。
///
/// `mode` 决定行为，语义与 Dart `autoSync` / `manualUploadToCloud` /
/// `manualDownloadFromCloud` 一致。已配置但云端数据无法用当前密钥解密时
/// 返回 [`SyncDecryptionError`]，调用方可提示用户或走强制覆盖上传。
pub async fn run_sync(
    env: &dyn SyncEnv,
    gate: &SyncGate,
    mode: SyncMode,
    overrides: SyncOverrides,
) -> Result<SyncOutcome> {
    let state = env.load_global_setting()?;
    let mut config = SyncConfig::from_setting_json(&state);
    overrides.apply(&mut config);
    if !config.is_configured() {
        return Err(anyhow!("未配置同步服务，请先选择并配置 WebDAV 或 S3"));
    }
    let layout = SyncLayout::default();
    let adapter = RemoteAdapter::build(&config.service, layout.clone())?
        .ok_or_else(|| anyhow!("未配置同步服务，请先选择并配置 WebDAV 或 S3"))?;

    let Some(_guard) = gate.try_enter() else {
        return Err(sync_already_running());
    };

    let mut outcome = SyncOutcome {
        mode: Some(mode),
        ..SyncOutcome::default()
    };

    if matches!(mode, SyncMode::Test) {
        adapter.test_connection().await?;
        return Ok(outcome);
    }

    let passphrase = config.encryption_key.as_str();
    let want_settings = config.sync_settings || config.sync_plugins;

    match mode {
        SyncMode::Auto => {
            let comic =
                run_comic_sync(env.handle(), &adapter, &layout, passphrase, env.device_id())
                    .await?;
            outcome.comic_uploaded = comic.uploaded;
            outcome.comic_remote_file = comic.remote_file;
            outcome.comic_merged_records = comic.merged_records;
            outcome.remote_cleaned += comic.cleaned;
            if want_settings {
                let summary =
                    sync_settings_block(env, &adapter, &layout, SettingsSyncOptions::default())
                        .await?;
                outcome.settings_synced = true;
                outcome.settings_applied = summary.applied_local_state;
                outcome.plugins_applied = summary.applied_plugin_data;
                outcome.remote_cleaned += summary.cleaned;
            }
        }
        SyncMode::Upload | SyncMode::ForceUpload => {
            let force = matches!(mode, SyncMode::ForceUpload);
            if !force {
                // 先确认现有云端数据能解密；失败时交给 UI 提示，不能静默覆盖。
                verify_remote_comic_decryptable(&adapter, &layout, passphrase).await?;
                if want_settings {
                    verify_remote_settings_decryptable(&adapter, &layout, passphrase).await?;
                }
            }
            let uploaded = upload_comic_data(env.handle(), &adapter, &layout, passphrase).await?;
            outcome.comic_uploaded = true;
            outcome.comic_remote_file = Some(uploaded);
            if want_settings {
                let summary = sync_settings_block(
                    env,
                    &adapter,
                    &layout,
                    SettingsSyncOptions {
                        overwrite_remote: force,
                        ..SettingsSyncOptions::default()
                    },
                )
                .await?;
                outcome.settings_synced = true;
                outcome.settings_applied = summary.applied_local_state;
                outcome.plugins_applied = summary.applied_plugin_data;
                outcome.remote_cleaned += summary.cleaned;
            }
        }
        SyncMode::Download => {
            let download =
                download_comic_data(env.handle(), &adapter, &layout, passphrase, env.device_id())
                    .await?;
            outcome.comic_remote_file = download.remote_file;
            outcome.comic_merged_records = download.merged_records;
            if want_settings {
                let summary = sync_settings_block(
                    env,
                    &adapter,
                    &layout,
                    SettingsSyncOptions {
                        upload_merged: false,
                        cleanup_remote: false,
                        ..SettingsSyncOptions::default()
                    },
                )
                .await?;
                outcome.settings_synced = true;
                outcome.settings_applied = summary.applied_local_state;
                outcome.plugins_applied = summary.applied_plugin_data;
            }
        }
        SyncMode::Test => {}
    }

    Ok(outcome)
}

/// 只做连接测试（不进入单飞锁，便于设置页随时点）。
pub async fn test_connection(config: &SyncConfig) -> Result<()> {
    if !config.is_configured() {
        return Err(anyhow!("未配置同步服务，请先选择并配置 WebDAV 或 S3"));
    }
    let adapter = RemoteAdapter::build(&config.service, SyncLayout::default())?
        .ok_or_else(|| anyhow!("未配置同步服务，请先选择并配置 WebDAV 或 S3"))?;
    adapter.test_connection().await
}

// ---------------------------------------------------------------------------
// 漫画同步
// ---------------------------------------------------------------------------

/// 漫画同步的统计。
#[derive(Default)]
struct ComicSyncReport {
    uploaded: bool,
    remote_file: Option<String>,
    merged_records: usize,
    cleaned: usize,
}

fn encode_comic_payload(handle: i64, passphrase: &str) -> Result<(Vec<u8>, String)> {
    let payload = comic::build_payload(handle)?;
    let raw = serde_json::to_vec(&payload)?;
    let bytes = codec::encode_payload(&raw, passphrase)?;
    let md5 = codec::md5_hex(&bytes);
    Ok((bytes, md5))
}

async fn select_latest_remote_comic(
    adapter: &RemoteAdapter,
    layout: &SyncLayout,
    remote_paths: &[String],
    remote_md5: &str,
) -> Option<(String, Vec<u8>)> {
    let sorted = paths::sort_files_by_timestamp_desc(remote_paths, true);
    if sorted.is_empty() || remote_md5.is_empty() {
        return None;
    }
    for path in sorted {
        match adapter.download_file(&path).await {
            Ok(bytes) => {
                if codec::md5_hex(&bytes) == remote_md5 {
                    return Some((path, bytes));
                }
                tracing::warn!("远端漫画文件 md5 不匹配，尝试更旧版本: {path}");
            }
            Err(error) => {
                tracing::warn!("远端漫画文件下载失败，尝试更旧版本: {path}, error: {error}");
            }
        }
    }
    let _ = layout;
    None
}

async fn cleanup_remote_comic_files(
    adapter: &RemoteAdapter,
    layout: &SyncLayout,
    all_files: &[String],
    keep_path: &str,
) -> Result<usize> {
    let sync_root_files: Vec<String> = all_files
        .iter()
        .filter(|path| paths::is_sync_root_path(layout, path))
        .cloned()
        .collect();
    let comic_files: Vec<String> = sync_root_files
        .iter()
        .filter(|path| paths::is_comic_data_file_name(&paths::extract_file_name(path)))
        .cloned()
        .collect();
    let sorted = paths::sort_files_by_timestamp_desc(&comic_files, true);

    let mut keep: BTreeSet<String> = BTreeSet::new();
    keep.insert(paths::normalize_remote_path_no_leading_slash(keep_path));
    keep.insert(layout.comic_md5_path());
    for path in sorted.iter().take(3) {
        keep.insert(paths::normalize_remote_path_no_leading_slash(path));
    }

    let stale: Vec<String> = comic_files
        .into_iter()
        .filter(|path| !keep.contains(&paths::normalize_remote_path_no_leading_slash(path)))
        .collect();
    if stale.is_empty() {
        return Ok(0);
    }
    let count = stale.len();
    adapter.delete_files(&stale).await?;
    Ok(count)
}

async fn remove_legacy_files(
    adapter: &RemoteAdapter,
    layout: &SyncLayout,
    files: &[String],
) -> Result<usize> {
    let legacy: Vec<String> = files
        .iter()
        .filter(|path| paths::is_legacy_remote_path(layout, path))
        .cloned()
        .collect();
    if legacy.is_empty() {
        return Ok(0);
    }
    let count = legacy.len();
    adapter.delete_files(&legacy).await?;
    Ok(count)
}

async fn run_comic_sync(
    handle: i64,
    adapter: &RemoteAdapter,
    layout: &SyncLayout,
    passphrase: &str,
    device_id: &str,
) -> Result<ComicSyncReport> {
    adapter.test_connection().await?;
    adapter.ensure_remote_ready().await?;

    let mut report = ComicSyncReport::default();
    let (_local_bytes, local_md5) = encode_comic_payload(handle, passphrase)?;

    let all_files = adapter.list_files().await?;
    report.cleaned += remove_legacy_files(adapter, layout, &all_files).await?;
    let sync_root_files: Vec<String> = all_files
        .iter()
        .filter(|path| paths::is_sync_root_path(layout, path))
        .cloned()
        .collect();
    let remote_md5 = adapter.download_text(&layout.comic_md5_path()).await?;

    tracing::debug!(
        "[sync][comic] precheck localMd5={local_md5} remoteMd5={remote_md5} remoteFiles={}",
        sync_root_files.len()
    );

    if !remote_md5.is_empty() && remote_md5 == local_md5 {
        let keep = format!(
            "{}/{}",
            layout.sync_root_name(),
            SyncLayout::comic_file_name(row::now_millis())
        );
        report.cleaned += cleanup_remote_comic_files(adapter, layout, &all_files, &keep).await?;
        return Ok(report);
    }

    let remote = select_latest_remote_comic(adapter, layout, &sync_root_files, &remote_md5).await;
    if let Some((path, bytes)) = &remote {
        let raw = codec::decode_payload(bytes, passphrase)?;
        let payload: Value = serde_json::from_slice(&raw)
            .map_err(|error| anyhow!("comic payload is not valid JSON: {error}"))?;
        report.merged_records = comic::merge_payload(handle, &payload, device_id)?;
        report.remote_file = Some(path.clone());
    }

    let (current_bytes, current_md5) = encode_comic_payload(handle, passphrase)?;
    if current_md5 == remote_md5 && remote.is_some() {
        return Ok(report);
    }

    let upload_file = SyncLayout::comic_file_name(row::now_millis());
    adapter
        .upload_file(&upload_file, &current_bytes, "application/octet-stream")
        .await?;
    adapter
        .upload_text(&layout.comic_md5_path(), &current_md5)
        .await?;
    report.uploaded = true;
    tracing::debug!("[sync][comic] decision=upload file={upload_file} md5={current_md5}");

    let keep_path = format!("{}/{}", layout.sync_root_name(), upload_file);
    let all_files = adapter.list_files().await?;
    report.cleaned += cleanup_remote_comic_files(adapter, layout, &all_files, &keep_path).await?;
    Ok(report)
}

/// 手动上传：以本机漫画数据为准直接覆盖云端。
async fn upload_comic_data(
    handle: i64,
    adapter: &RemoteAdapter,
    layout: &SyncLayout,
    passphrase: &str,
) -> Result<String> {
    adapter.test_connection().await?;
    adapter.ensure_remote_ready().await?;

    let (local_bytes, local_md5) = encode_comic_payload(handle, passphrase)?;
    let upload_file = SyncLayout::comic_file_name(row::now_millis());
    adapter
        .upload_file(&upload_file, &local_bytes, "application/octet-stream")
        .await?;
    adapter
        .upload_text(&layout.comic_md5_path(), &local_md5)
        .await?;

    let keep_path = format!("{}/{}", layout.sync_root_name(), upload_file);
    let all_files = adapter.list_files().await?;
    let _ = cleanup_remote_comic_files(adapter, layout, &all_files, &keep_path).await?;
    Ok(upload_file)
}

/// 手动下载结果。
struct ComicDownloadReport {
    remote_file: Option<String>,
    merged_records: usize,
}

/// 手动下载：把云端漫画数据合并到本机，不回传。
async fn download_comic_data(
    handle: i64,
    adapter: &RemoteAdapter,
    layout: &SyncLayout,
    passphrase: &str,
    device_id: &str,
) -> Result<ComicDownloadReport> {
    adapter.test_connection().await?;
    adapter.ensure_remote_ready().await?;

    let all_files = adapter.list_files().await?;
    let sync_root_files: Vec<String> = all_files
        .iter()
        .filter(|path| paths::is_sync_root_path(layout, path))
        .cloned()
        .collect();
    let remote_md5 = adapter.download_text(&layout.comic_md5_path()).await?;
    let remote = select_latest_remote_comic(adapter, layout, &sync_root_files, &remote_md5).await;
    let Some((path, bytes)) = remote else {
        return Ok(ComicDownloadReport {
            remote_file: None,
            merged_records: 0,
        });
    };
    let raw = codec::decode_payload(&bytes, passphrase)?;
    let payload: Value = serde_json::from_slice(&raw)
        .map_err(|error| anyhow!("comic payload is not valid JSON: {error}"))?;
    let merged_records = comic::merge_payload(handle, &payload, device_id)?;
    Ok(ComicDownloadReport {
        remote_file: Some(path),
        merged_records,
    })
}

/// 只验证云端漫画数据能否用当前密钥解密。
async fn verify_remote_comic_decryptable(
    adapter: &RemoteAdapter,
    layout: &SyncLayout,
    passphrase: &str,
) -> Result<()> {
    let all_files = adapter.list_files().await?;
    let sync_root_files: Vec<String> = all_files
        .iter()
        .filter(|path| paths::is_sync_root_path(layout, path))
        .cloned()
        .collect();
    let remote_md5 = adapter.download_text(&layout.comic_md5_path()).await?;
    if let Some((_, bytes)) =
        select_latest_remote_comic(adapter, layout, &sync_root_files, &remote_md5).await
    {
        codec::decode_payload(&bytes, passphrase)?;
    }
    Ok(())
}

async fn verify_remote_settings_decryptable(
    adapter: &RemoteAdapter,
    layout: &SyncLayout,
    passphrase: &str,
) -> Result<()> {
    let all_files = adapter.list_files().await?;
    let sync_root_files: Vec<String> = all_files
        .iter()
        .filter(|path| paths::is_sync_root_path(layout, path))
        .cloned()
        .collect();
    let remote_md5 = download_optional_text(adapter, &layout.settings_md5_path()).await?;
    if let Some((_, bytes)) =
        select_latest_remote_settings(adapter, layout, &sync_root_files, &remote_md5).await
    {
        settings::verify_settings_payload(&bytes, passphrase)?;
    }
    Ok(())
}

// ---------------------------------------------------------------------------
// 设置同步
// ---------------------------------------------------------------------------

/// 设置同步选项。
#[derive(Clone, Copy, Debug)]
struct SettingsSyncOptions {
    /// 是否把合并结果回传云端。
    upload_merged: bool,
    /// 是否清理远端旧文件。
    cleanup_remote: bool,
    /// 是否直接以本机为准覆盖云端。
    overwrite_remote: bool,
}

impl Default for SettingsSyncOptions {
    fn default() -> Self {
        Self {
            upload_merged: true,
            cleanup_remote: true,
            overwrite_remote: false,
        }
    }
}

/// 设置同步统计。
#[derive(Default)]
struct SettingsSyncSummary {
    applied_local_state: bool,
    applied_plugin_data: bool,
    cleaned: usize,
}

async fn download_optional_text(adapter: &RemoteAdapter, path: &str) -> Result<String> {
    match adapter.download_text(path).await {
        Ok(text) => Ok(text),
        Err(error) if codec::is_not_found_error(&error) => Ok(String::new()),
        Err(error) => Err(error),
    }
}

async fn select_latest_remote_settings(
    adapter: &RemoteAdapter,
    layout: &SyncLayout,
    remote_paths: &[String],
    remote_md5: &str,
) -> Option<(String, Vec<u8>)> {
    let sorted = paths::sort_files_by_timestamp_desc(remote_paths, false);
    if sorted.is_empty() || remote_md5.is_empty() {
        return None;
    }
    for path in sorted {
        match adapter.download_file(&path).await {
            Ok(bytes) => {
                if codec::md5_hex(&bytes) == remote_md5 {
                    return Some((path, bytes));
                }
            }
            Err(error) => {
                tracing::warn!("远端设置文件读取失败，尝试更旧版本: {path}, error: {error}");
            }
        }
    }
    let _ = layout;
    None
}

async fn cleanup_remote_settings_files(
    adapter: &RemoteAdapter,
    layout: &SyncLayout,
) -> Result<usize> {
    let all_files = adapter.list_files().await?;
    let mut cleaned = remove_legacy_files(adapter, layout, &all_files).await?;
    let sync_root_files: Vec<String> = all_files
        .iter()
        .filter(|path| paths::is_sync_root_path(layout, path))
        .cloned()
        .collect();
    let settings_files: Vec<String> = sync_root_files
        .iter()
        .filter(|path| paths::is_settings_data_file_name(&paths::extract_file_name(path)))
        .cloned()
        .collect();
    let sorted = paths::sort_files_by_timestamp_desc(&settings_files, false);

    let mut keep: BTreeSet<String> = BTreeSet::new();
    keep.insert(layout.settings_md5_path());
    for path in sorted.iter().take(3) {
        keep.insert(paths::normalize_remote_path_no_leading_slash(path));
    }
    let stale: Vec<String> = sync_root_files
        .into_iter()
        .filter(|path| {
            !keep.contains(&paths::normalize_remote_path_no_leading_slash(path))
                && paths::is_settings_data_file_name(&paths::extract_file_name(path))
        })
        .collect();
    if !stale.is_empty() {
        cleaned += stale.len();
        adapter.delete_files(&stale).await?;
    }
    Ok(cleaned)
}

fn encode_settings_payload(
    state: &Value,
    snapshot: &SettingsSnapshot,
    passphrase: &str,
) -> Result<(Vec<u8>, String)> {
    let payload = settings::build_payload(state, snapshot);
    let raw = serde_json::to_vec(&payload)?;
    let bytes = codec::encode_payload(&raw, passphrase)?;
    let md5 = codec::md5_hex(&bytes);
    Ok((bytes, md5))
}

async fn upload_settings_payload(
    adapter: &RemoteAdapter,
    layout: &SyncLayout,
    bytes: &[u8],
    md5: &str,
    sync_time: i64,
) -> Result<()> {
    let file_name = SyncLayout::settings_file_name(sync_time);
    adapter
        .upload_file(&file_name, bytes, "application/octet-stream")
        .await?;
    adapter
        .upload_text(&layout.settings_md5_path(), md5)
        .await?;
    tracing::debug!("[sync][settings] uploaded file={file_name} md5={md5}");
    Ok(())
}

/// 设置 + 插件同步主流程（对应 Dart `_syncSettings`）。
async fn sync_settings_block(
    env: &dyn SyncEnv,
    adapter: &RemoteAdapter,
    layout: &SyncLayout,
    options: SettingsSyncOptions,
) -> Result<SettingsSyncSummary> {
    let handle = env.handle();
    let state = env.load_global_setting()?;
    let config = SyncConfig::from_setting_json(&state);
    let passphrase = config.encryption_key.as_str();
    let block_meta = env.load_block_meta()?;

    let plugin_data = if config.sync_plugins {
        Some(plugins::build_plugin_block_data(handle)?)
    } else {
        None
    };

    let local_snapshot = settings::build_local_snapshot(&state, &block_meta, plugin_data);
    // 与 Dart 一致：先持久化本地块元数据（让下一轮能判断「内容没变」）。
    let local_meta: BTreeMap<String, BlockMeta> = local_snapshot
        .blocks
        .iter()
        .map(|(name, block)| {
            (
                name.clone(),
                BlockMeta {
                    updated_at: block.updated_at,
                    hash: block.content_md5(),
                },
            )
        })
        .collect();
    let mut merged_meta = block_meta.clone();
    merged_meta.extend(local_meta);
    env.save_block_meta(&merged_meta)?;

    let (local_bytes, local_md5) = encode_settings_payload(&state, &local_snapshot, passphrase)?;
    let mut summary = SettingsSyncSummary::default();

    if options.overwrite_remote {
        tracing::debug!("[sync][settings] decision=overwrite reason=manual_force");
        upload_settings_payload(
            adapter,
            layout,
            &local_bytes,
            &local_md5,
            local_snapshot.sync_time(),
        )
        .await?;
        save_sync_time(env, &state, local_snapshot.sync_time())?;
        if options.cleanup_remote {
            summary.cleaned += cleanup_remote_settings_files(adapter, layout).await?;
        }
        return Ok(summary);
    }

    let all_files = adapter.list_files().await?;
    if options.cleanup_remote {
        summary.cleaned += remove_legacy_files(adapter, layout, &all_files).await?;
    }
    let sync_root_files: Vec<String> = all_files
        .iter()
        .filter(|path| paths::is_sync_root_path(layout, path))
        .cloned()
        .collect();
    let remote_md5 = download_optional_text(adapter, &layout.settings_md5_path()).await?;

    tracing::debug!(
        "[sync][settings] precheck localTime={} localMd5={local_md5} remoteMd5={remote_md5} remoteFiles={}",
        local_snapshot.sync_time(),
        sync_root_files.len()
    );

    if !remote_md5.is_empty() && remote_md5 == local_md5 {
        if options.cleanup_remote {
            summary.cleaned += cleanup_remote_settings_files(adapter, layout).await?;
        }
        save_sync_time(env, &state, local_snapshot.sync_time())?;
        return Ok(summary);
    }

    let remote =
        select_latest_remote_settings(adapter, layout, &sync_root_files, &remote_md5).await;
    if remote_md5.is_empty() || remote.is_none() {
        if !options.upload_merged {
            return Ok(summary);
        }
        upload_settings_payload(
            adapter,
            layout,
            &local_bytes,
            &local_md5,
            local_snapshot.sync_time(),
        )
        .await?;
        save_sync_time(env, &state, local_snapshot.sync_time())?;
        if options.cleanup_remote {
            summary.cleaned += cleanup_remote_settings_files(adapter, layout).await?;
        }
        return Ok(summary);
    }

    let (remote_path, remote_bytes) = remote.expect("checked above");
    let fallback_sync_time =
        paths::settings_timestamp_of(&paths::extract_file_name(&remote_path)).unwrap_or(0);
    let remote_payload: Value = {
        let raw = codec::decode_payload(&remote_bytes, passphrase)?;
        serde_json::from_slice(&raw)
            .map_err(|error| anyhow!("settings payload is not valid JSON: {error}"))?
    };
    let remote_snapshot = settings::snapshot_from_payload(&remote_payload, fallback_sync_time);
    let merge = settings::merge_snapshots(&state, &local_snapshot, &remote_snapshot, &block_meta);

    if merge.should_apply_local_state {
        env.save_global_setting(&merge.merged_state)?;
        summary.applied_local_state = true;
    } else {
        save_sync_time(env, &state, merge.sync_time)?;
    }

    if merge.should_apply_plugin_data {
        apply_plugin_block_data(handle, &merge.plugin_block_data)?;
        summary.applied_plugin_data = true;
    }

    env.save_block_meta(&merge.block_meta)?;

    if !options.upload_merged {
        return Ok(summary);
    }

    let (merged_bytes, merged_md5) =
        encode_settings_payload(&merge.merged_state, &merge.merged_snapshot, passphrase)?;
    if merged_md5 != remote_md5 {
        upload_settings_payload(adapter, layout, &merged_bytes, &merged_md5, merge.sync_time)
            .await?;
    }

    if options.cleanup_remote {
        summary.cleaned += cleanup_remote_settings_files(adapter, layout).await?;
    }
    Ok(summary)
}

fn save_sync_time(env: &dyn SyncEnv, state: &Value, sync_time: i64) -> Result<()> {
    let mut next = state.clone();
    settings::set_setting_json_value(
        &mut next,
        settings::SETTINGS_SYNC_TIME_PATH,
        Value::from(sync_time),
    );
    env.save_global_setting(&next)
}

/// 把云端插件块应用到数据库（对应 Dart `applyPluginBlockDataInWorker`）。
pub fn apply_plugin_block_data(handle: i64, plugin_block_data: &Value) -> Result<()> {
    let remote_infos = plugin_block_data
        .get("pluginInfos")
        .and_then(Value::as_array)
        .cloned()
        .unwrap_or_default();
    let remote_configs = plugin_block_data
        .get("pluginConfigs")
        .and_then(Value::as_array)
        .cloned()
        .unwrap_or_default();

    let local_infos = plugin_repos::list_infos_with_scripts(handle)?;
    let mut local_by_uuid: BTreeMap<String, Value> = BTreeMap::new();
    for item in &local_infos {
        let uuid = item
            .get("uuid")
            .and_then(Value::as_str)
            .unwrap_or_default()
            .trim()
            .to_string();
        if uuid.is_empty() {
            continue;
        }
        local_by_uuid.insert(uuid, strip_id(item));
    }
    let deleted_uuids: BTreeSet<String> = local_infos
        .iter()
        .filter(|item| {
            item.get("isDeleted")
                .and_then(Value::as_bool)
                .unwrap_or(false)
        })
        .map(|item| {
            item.get("uuid")
                .and_then(Value::as_str)
                .unwrap_or_default()
                .trim()
                .to_string()
        })
        .filter(|uuid| !uuid.is_empty())
        .collect();

    let mut upserts: Vec<Value> = Vec::new();
    for remote in &remote_infos {
        if !remote.is_object() {
            continue;
        }
        let uuid = remote
            .get("uuid")
            .and_then(Value::as_str)
            .unwrap_or_default()
            .trim()
            .to_string();
        if uuid.is_empty()
            || remote
                .get("isDeleted")
                .and_then(Value::as_bool)
                .unwrap_or(false)
        {
            continue;
        }
        if deleted_uuids.contains(&uuid) {
            continue;
        }
        let existing = local_by_uuid.get(&uuid);
        let resolved = plugins::resolve_plugin_info_for_apply(existing, &strip_id(remote));
        if let Some(existing) = existing
            && same_plugin_info_json(existing, &resolved)
        {
            continue;
        }
        let mut record = resolved;
        if let Value::Object(map) = &mut record {
            map.insert(
                "id".to_string(),
                existing
                    .and_then(|item| item.get("id"))
                    .cloned()
                    .unwrap_or(Value::from(0)),
            );
        }
        local_by_uuid.insert(uuid, strip_id(&record));
        upserts.push(record);
    }
    if !upserts.is_empty() {
        plugin_repos::put_infos_with_scripts(handle, &upserts)?;
    }

    let mut blocked_names: BTreeSet<String> = BTreeSet::new();
    for uuid in &deleted_uuids {
        blocked_names.extend(plugins::plugin_config_name_candidates(uuid));
    }
    let existing_configs = plugin_repos::list_configs(handle)?;
    let mut blocked_ids: Vec<i64> = Vec::new();
    let mut config_by_name: BTreeMap<String, Value> = BTreeMap::new();
    for item in &existing_configs {
        let name = item
            .get("name")
            .and_then(Value::as_str)
            .unwrap_or_default()
            .trim()
            .to_string();
        if name.is_empty() {
            continue;
        }
        if blocked_names.contains(&name) {
            if let Some(id) = item.get("id").and_then(Value::as_i64) {
                blocked_ids.push(id);
            }
            continue;
        }
        config_by_name.insert(name, item.clone());
    }
    if !blocked_ids.is_empty() {
        plugin_repos::remove_config_by_ids(handle, &blocked_ids)?;
    }

    let mut config_upserts: Vec<Value> = Vec::new();
    for remote in &remote_configs {
        if !remote.is_object() {
            continue;
        }
        let name = remote
            .get("name")
            .and_then(Value::as_str)
            .unwrap_or_default()
            .trim()
            .to_string();
        if name.is_empty() || blocked_names.contains(&name) {
            continue;
        }
        let existing_id = config_by_name
            .get(&name)
            .and_then(|item| item.get("id"))
            .cloned()
            .unwrap_or(Value::from(0));
        let mut record = Map::new();
        record.insert("id".to_string(), existing_id);
        record.insert("name".to_string(), Value::String(name.clone()));
        record.insert(
            "config".to_string(),
            remote.get("config").cloned().unwrap_or(Value::Null),
        );
        let record = Value::Object(record);
        config_by_name.insert(name, record.clone());
        config_upserts.push(record);
    }
    if !config_upserts.is_empty() {
        plugin_repos::put_configs(handle, &config_upserts)?;
    }
    Ok(())
}

fn strip_id(record: &Value) -> Value {
    let mut copy = record.clone();
    if let Value::Object(map) = &mut copy {
        map.remove("id");
    }
    copy
}

fn same_plugin_info_json(a: &Value, b: &Value) -> bool {
    let (Some(a), Some(b)) = (a.as_object(), b.as_object()) else {
        return false;
    };
    if a.len() != b.len() {
        return false;
    }
    a.iter().all(|(key, value)| b.get(key) == Some(value))
}

#[cfg(test)]
mod tests;
