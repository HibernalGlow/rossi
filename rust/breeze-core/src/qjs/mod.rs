#[cfg(feature = "decode")]
use crate::decode;
use anyhow::{Context, Result, anyhow};
use ciborium::ser::into_writer;
use dashmap::DashMap;
use ferrous_opencc::{OpenCC, config::BuiltinConfig};
use rquickjs_playground::{
    AsyncHostRuntime, AsyncHostRuntimeBuilder, BridgeRuntimeConfig, WebRuntimeOptions,
    configure_bridge_runtime as configure_bridge_runtime_global, configure_http_client,
    configure_js_error_stack, configure_log_http_endpoint, current_http_client_config,
    is_http_requests_blocked as is_http_requests_blocked_global, js_error_stack_enabled,
    register_bridge_route_async_handler, register_bridge_route_blocking_handler,
    register_bridge_route_sync_handler,
    set_http_requests_blocked as set_http_requests_blocked_global, wrap_http_client,
};
use serde::{Deserialize, Serialize};
use serde_json::{Value, json};
use std::collections::{HashMap, HashSet};
use std::future::Future;
use std::pin::Pin;
use std::sync::{Arc, LazyLock, Mutex, OnceLock};
use std::time::{Duration, Instant};
use tokio::sync::{Mutex as AsyncMutex, Notify, RwLock, Semaphore};
use tokio::time;

type QjsRuntimeMap = HashMap<String, Arc<AsyncHostRuntime>>;
type QjsInFlightTaskMap = HashMap<String, HashSet<u64>>;
type QjsTrackedTaskMap = HashMap<String, HashMap<u64, Arc<TrackedQjsTask>>>;

#[derive(Clone, Debug)]
pub struct QjsFetchImageResult {
    pub bytes: Vec<u8>,
    pub status_code: Option<u16>,
    pub response_body_length: Option<u64>,
    pub response_headers: HashMap<String, String>,
    pub error: Option<String>,
}

const QJS_FETCH_IMAGE_RESULT_CBOR_VERSION: u8 = 1;

#[derive(Debug, Deserialize, Serialize, PartialEq)]
#[serde(rename_all = "camelCase")]
struct QjsFetchImageResultCbor {
    version: u8,
    #[serde(with = "serde_bytes")]
    bytes: Vec<u8>,
    status_code: Option<u16>,
    response_body_length: Option<u64>,
    #[serde(default)]
    response_headers: HashMap<String, String>,
    error: Option<String>,
}

impl QjsFetchImageResult {
    fn into_cbor(self) -> Result<Vec<u8>, String> {
        let payload = QjsFetchImageResultCbor {
            version: QJS_FETCH_IMAGE_RESULT_CBOR_VERSION,
            bytes: self.bytes,
            status_code: self.status_code,
            response_body_length: self.response_body_length,
            response_headers: self.response_headers,
            error: self.error,
        };
        let mut encoded = Vec::new();
        into_writer(&payload, &mut encoded)
            .map_err(|error| format!("编码 CBOR 结果失败: {error}"))?;
        Ok(encoded)
    }
}

static QJS_RUNTIMES: OnceLock<RwLock<QjsRuntimeMap>> = OnceLock::new();
static QJS_IN_FLIGHT_TASKS: OnceLock<RwLock<QjsInFlightTaskMap>> = OnceLock::new();
static QJS_TRACKED_TASKS: OnceLock<RwLock<QjsTrackedTaskMap>> = OnceLock::new();
static QJS_RUNTIME_INIT_LOCK: OnceLock<AsyncMutex<()>> = OnceLock::new();

const QJS_RUNTIME_CANCELLED_ERROR_CODE: &str = "__QJS_RUNTIME_CANCELLED__";
const BRIDGE_ROUTE_OPENCC_CONVERT: &str = "opencc.convert";
const BRIDGE_ROUTE_CROP_IMAGE_BY_REGIONS: &str = "image.crop_by_regions";
const BRIDGE_ROUTE_CACHE_GET: &str = "cache.get";
const BRIDGE_ROUTE_CACHE_SET: &str = "cache.set";
const BRIDGE_ROUTE_CACHE_GET_SYNC: &str = "cache.get.sync";
const BRIDGE_ROUTE_CACHE_SET_SYNC: &str = "cache.set.sync";
const BRIDGE_ROUTE_CACHE_SET_IF_ABSENT: &str = "cache.set_if_absent";
const BRIDGE_ROUTE_CACHE_COMPARE_AND_SET: &str = "cache.compare_and_set";
const BRIDGE_ROUTE_CACHE_DELETE: &str = "cache.delete";
const BRIDGE_ROUTE_RUNTIME_GC: &str = "runtime.gc";
const BRIDGE_ROUTE_RUNTIME_IS_TASK_GROUP_CANCELLED: &str = "runtime.is_task_group_cancelled";
const BRIDGE_ROUTE_SAVE_PLUGIN_CONFIG: &str = "save_plugin_config";
const BRIDGE_ROUTE_LOAD_PLUGIN_CONFIG: &str = "load_plugin_config";
const BRIDGE_ROUTE_DART_GET_APP_VERSION: &str = "dart.getAppVersion";
const BRIDGE_ROUTE_DART_GET_LOCALE_INFO: &str = "dart.getLocaleInfo";
const BRIDGE_ROUTE_FLUTTER_SHOW_TOAST: &str = "flutter.showToast";
const HOST_CACHE_VALUE_MAX_BYTES: usize = 500 * 1024;
const CANCELLED_GROUP_TTL: Duration = Duration::from_secs(120);
const REGISTERED_HOST_CALLBACK_TIMEOUT: Duration = Duration::from_secs(15);
const MAX_IMAGE_CROP_CONCURRENCY: usize = 4;

static OPENCC_CONVERTERS: LazyLock<DashMap<String, OpenCC>> = LazyLock::new(DashMap::new);

static HOST_CACHE_STORE: OnceLock<DashMap<String, HostCacheEntry>> = OnceLock::new();
static HOST_CACHE_GC_STARTED: OnceLock<()> = OnceLock::new();
static HOST_CACHE_GC_ENABLED: std::sync::atomic::AtomicBool =
    std::sync::atomic::AtomicBool::new(false);
static CANCELLED_TASK_GROUPS: OnceLock<DashMap<String, Instant>> = OnceLock::new();
static IMAGE_CROP_SEMAPHORE: Semaphore = Semaphore::const_new(MAX_IMAGE_CROP_CONCURRENCY);

#[derive(Clone)]
struct HostCacheEntry {
    value: Value,
    expires_at: Instant,
}

fn opencc_convert_by_config(text: &str, config_name: &str) -> Result<String> {
    if !config_name.ends_with(".json") {
        return Err(anyhow!(rquickjs_playground::tr!(
            "opencc-config-must-be-an-opencc-config-file-name"
        )));
    }

    // 命中缓存：转换器只读多线程共享，DashMap 读不阻塞。
    if let Some(converter) = OPENCC_CONVERTERS.get(config_name) {
        return Ok(converter.convert(text));
    }

    let builtin = BuiltinConfig::from_filename(config_name).map_err(|err| {
        anyhow!(rquickjs_playground::tr!(
            "unsupported-opencc-conversion-config",
            config_name = config_name,
            err = err
        ))
    })?;

    let converter = OpenCC::from_config(builtin).map_err(|err| {
        anyhow!(rquickjs_playground::tr!(
            "failed-to-initialize-opencc",
            err = err
        ))
    })?;

    let output = converter.convert(text);
    OPENCC_CONVERTERS.insert(config_name.to_owned(), converter);
    Ok(output)
}

fn opencc_convert_with_json_arg(arg: &Value) -> Result<String> {
    let obj = arg.as_object().ok_or_else(|| {
        anyhow!(rquickjs_playground::tr!(
            "opencc-argument-must-be-a-json-object"
        ))
    })?;

    let text = obj.get("text").and_then(Value::as_str).ok_or_else(|| {
        anyhow!(rquickjs_playground::tr!(
            "opencc-argument-missing-text-field"
        ))
    })?;

    let config_name = obj.get("config").and_then(Value::as_str).ok_or_else(|| {
        anyhow!(rquickjs_playground::tr!(
            "opencc-argument-missing-config-field-e-g-t2s-json"
        ))
    })?;

    opencc_convert_by_config(text, config_name)
}

fn cancelled_task_groups_cell() -> &'static DashMap<String, Instant> {
    CANCELLED_TASK_GROUPS.get_or_init(DashMap::new)
}

fn cancelled_group_key(runtime_name: &str, task_group_key: &str) -> String {
    format!("{runtime_name}::{task_group_key}")
}

fn mark_task_group_cancelled(runtime_name: &str, task_group_key: &str) {
    if task_group_key.trim().is_empty() {
        return;
    }
    cancelled_task_groups_cell().insert(
        cancelled_group_key(runtime_name, task_group_key),
        Instant::now() + CANCELLED_GROUP_TTL,
    );
}

fn clear_task_group_cancelled(runtime_name: &str, task_group_key: &str) {
    if task_group_key.trim().is_empty() {
        return;
    }
    cancelled_task_groups_cell().remove(&cancelled_group_key(runtime_name, task_group_key));
}

fn is_task_group_cancelled(runtime_name: &str, task_group_key: &str) -> bool {
    if task_group_key.trim().is_empty() {
        return false;
    }
    let key = cancelled_group_key(runtime_name, task_group_key);
    let now = Instant::now();
    if let Some(entry) = cancelled_task_groups_cell().get(&key) {
        if *entry > now {
            return true;
        }
    }
    cancelled_task_groups_cell().remove(&key);
    false
}

#[derive(Clone)]
struct TrackedQjsTaskOutput {
    bytes: Vec<u8>,
    status_code: Option<u16>,
    response_body_length: Option<u64>,
    response_headers: HashMap<String, String>,
    error: Option<String>,
}

struct TrackedQjsTaskState {
    outcome: Mutex<Option<std::result::Result<TrackedQjsTaskOutput, String>>>,
    notify: Notify,
}

struct TrackedQjsTask {
    group_key: String,
    cancel_runtime_name: String,
    meta: TrackedQjsTaskMeta,
    state: Arc<TrackedQjsTaskState>,
}

#[derive(Clone)]
struct TrackedQjsTaskMeta {
    source: String,
    bundle_name: Option<String>,
    fn_path: String,
    args_preview: String,
    started_at: Instant,
}

#[derive(Debug, Clone)]
pub struct QjsCancelTasksByGroupResult {
    pub cancelled: i32,
    pub not_found: i32,
    pub failed_runtime_groups: Vec<String>,
}

/// bundle 安装结果。
///
/// `used_bytecode=true` 表示走了预编译字节码快速路径；否则是源码加载，
/// `bytecode_error` 记录了字节码不可用的原因（None 表示本次本来就没有字节码）。
#[derive(Debug, Clone)]
pub struct QjsBundleInstallResult {
    pub used_bytecode: bool,
    pub bytecode_error: Option<String>,
}

#[derive(Debug, Clone)]
pub struct QjsRuntimeBundleBuild {
    pub bundle_name: String,
    pub bundle_js: String,
    /// 可选的预编译字节码（含宿主缓存头）。校验不过或加载失败会自动回退源码。
    pub bytecode: Option<Vec<u8>>,
}

#[derive(Debug, Clone)]
pub struct QjsRuntimeBuildRequest {
    pub runtime_name: String,
    pub inject_filesystem: bool,
    pub bundle: Option<QjsRuntimeBundleBuild>,
}

#[derive(Debug, Clone)]
pub struct QjsRuntimeBuilder {
    runtime_name: String,
    options: WebRuntimeOptions,
    bundle: Option<QjsRuntimeBundleBuild>,
}

impl QjsRuntimeBuilder {
    pub fn new(runtime_name: impl Into<String>) -> Self {
        Self {
            runtime_name: runtime_name.into(),
            options: WebRuntimeOptions::default(),
            bundle: None,
        }
    }

    pub fn filesystem(mut self, enabled: bool) -> Self {
        self.options.fs = enabled;
        self
    }

    pub fn bundle(mut self, bundle_name: impl Into<String>, bundle_js: impl Into<String>) -> Self {
        self.bundle = Some(QjsRuntimeBundleBuild {
            bundle_name: bundle_name.into(),
            bundle_js: bundle_js.into(),
            bytecode: None,
        });
        self
    }

    pub fn with_bundle(mut self, bundle: QjsRuntimeBundleBuild) -> Self {
        self.bundle = Some(bundle);
        self
    }

    pub async fn build(self) -> Result<QjsBundleInstallResult> {
        let runtime_name = self.runtime_name.trim().to_string();
        if runtime_name.is_empty() {
            return Err(anyhow!(rquickjs_playground::tr!(
                "runtime_name-cannot-be-empty"
            )));
        }

        if let Some(bundle) = self.bundle {
            let bundle_name = bundle.bundle_name.trim().to_string();
            if bundle_name.is_empty() {
                return Err(anyhow!(rquickjs_playground::tr!(
                    "bundle_name-cannot-be-empty"
                )));
            }
            if bundle.bundle_js.trim().is_empty() && bundle.bytecode.is_none() {
                return Err(anyhow!(rquickjs_playground::tr!(
                    "bundle_js-cannot-be-empty"
                )));
            }
            return create_qjs_runtime_with_bundle_and_options(
                &runtime_name,
                &bundle_name,
                &bundle.bundle_js,
                bundle.bytecode.as_deref(),
                self.options,
            )
            .await;
        }

        let _runtime = qjs_runtime_with_options(&runtime_name, self.options).await?;
        Ok(QjsBundleInstallResult {
            used_bytecode: false,
            bytecode_error: None,
        })
    }
}

fn qjs_runtime_map() -> &'static RwLock<QjsRuntimeMap> {
    QJS_RUNTIMES.get_or_init(|| RwLock::new(HashMap::new()))
}

fn qjs_in_flight_task_map() -> &'static RwLock<QjsInFlightTaskMap> {
    QJS_IN_FLIGHT_TASKS.get_or_init(|| RwLock::new(HashMap::new()))
}

fn qjs_tracked_task_map() -> &'static RwLock<QjsTrackedTaskMap> {
    QJS_TRACKED_TASKS.get_or_init(|| RwLock::new(HashMap::new()))
}

fn qjs_runtime_init_lock() -> &'static AsyncMutex<()> {
    QJS_RUNTIME_INIT_LOCK.get_or_init(|| AsyncMutex::new(()))
}

/// 字节码缓存的应用版本号。
///
/// 落盘字节码头里记录它：应用升级后即便引擎 `BC_VERSION` 没变，旧字节码也
/// 一律作废（我们的 quickjs 补丁可能在版本号不变时改变生成的指令序列）。
/// 未设置时为空串，字节码校验必然失败 → 安全地回退源码。
static QJS_BYTECODE_APP_VERSION: LazyLock<std::sync::RwLock<String>> =
    LazyLock::new(|| std::sync::RwLock::new(String::new()));

pub fn set_bytecode_app_version(version: String) {
    let normalized = version.trim().to_string();
    match QJS_BYTECODE_APP_VERSION.write() {
        Ok(mut current) => *current = normalized,
        Err(_) => tracing::warn!("[qjs-bytecode] 应用版本锁已损坏，忽略写入"),
    }
}

fn bytecode_app_version() -> String {
    QJS_BYTECODE_APP_VERSION
        .read()
        .map(|value| value.clone())
        .unwrap_or_default()
}

fn host_cache_store_cell() -> &'static DashMap<String, HostCacheEntry> {
    HOST_CACHE_STORE.get_or_init(DashMap::new)
}

fn scoped_route_key(runtime: &str, key: &str) -> String {
    format!("{runtime}::{key}")
}

fn cache_value_size_exceeds_limit(value: &Value) -> bool {
    serde_json::to_vec(value)
        .map(|bytes| bytes.len() > HOST_CACHE_VALUE_MAX_BYTES)
        .unwrap_or(true)
}

fn truncate_preview(input: &str, max_chars: usize) -> String {
    let trimmed = input.trim();
    let mut out = String::new();
    for ch in trimmed.chars().take(max_chars) {
        out.push(ch);
    }
    if trimmed.chars().count() > max_chars {
        out.push_str("...");
    }
    out
}

fn new_host_cache_entry(value: Value) -> HostCacheEntry {
    HostCacheEntry {
        value,
        expires_at: Instant::now() + Duration::from_secs(30 * 60),
    }
}

fn handle_cache_get(runtime: &str, args: &[Value]) -> Result<Value> {
    let key = args.first().and_then(Value::as_str).ok_or_else(|| {
        anyhow!(rquickjs_playground::tr!(
            "cache-get-argument-invalid-missing-key"
        ))
    })?;
    let fallback = args.get(1).cloned().unwrap_or(Value::Null);
    let scoped_key = scoped_route_key(runtime, key);
    let cache = host_cache_store_cell();
    let out = match cache.get(&scoped_key) {
        Some(entry) => entry.value.clone(),
        None => fallback,
    };
    Ok(out)
}

fn handle_cache_set(runtime: &str, args: &[Value]) -> Result<Value> {
    let key = args.first().and_then(Value::as_str).ok_or_else(|| {
        anyhow!(rquickjs_playground::tr!(
            "cache-set-argument-invalid-missing-key"
        ))
    })?;
    let value = args.get(1).cloned().unwrap_or(Value::Null);
    if cache_value_size_exceeds_limit(&value) {
        tracing::warn!(
            "{}",
            rquickjs_playground::tr!(
                "cache-set-skipped-oversized-write-runtime-key",
                arg0 = runtime,
                arg1 = key,
                arg2 = HOST_CACHE_VALUE_MAX_BYTES
            )
        );
        return Ok(json!(false));
    }
    let scoped_key = scoped_route_key(runtime, key);
    host_cache_store_cell().insert(scoped_key, new_host_cache_entry(value));
    Ok(json!(true))
}

fn handle_cache_set_if_absent(runtime: &str, args: &[Value]) -> Result<Value> {
    let key = args.first().and_then(Value::as_str).ok_or_else(|| {
        anyhow!(rquickjs_playground::tr!(
            "cache-set_if_absent-argument-invalid-missing-key"
        ))
    })?;
    let value = args.get(1).cloned().unwrap_or(Value::Null);
    if cache_value_size_exceeds_limit(&value) {
        tracing::warn!(
            "{}",
            rquickjs_playground::tr!(
                "cache-set_if_absent-skipped-oversized-write",
                arg0 = runtime,
                arg1 = key,
                arg2 = HOST_CACHE_VALUE_MAX_BYTES
            )
        );
        return Ok(json!(false));
    }
    let scoped_key = scoped_route_key(runtime, key);
    let cache = host_cache_store_cell();
    let updated = match cache.entry(scoped_key) {
        dashmap::mapref::entry::Entry::Vacant(entry) => {
            entry.insert(new_host_cache_entry(value));
            true
        }
        dashmap::mapref::entry::Entry::Occupied(_) => false,
    };
    Ok(json!(updated))
}

fn handle_cache_compare_and_set(runtime: &str, args: &[Value]) -> Result<Value> {
    let key = args.first().and_then(Value::as_str).ok_or_else(|| {
        anyhow!(rquickjs_playground::tr!(
            "cache-compare_and_set-argument-invalid-missing-key"
        ))
    })?;
    let expected = args.get(1).cloned().unwrap_or(Value::Null);
    let next = args.get(2).cloned().unwrap_or(Value::Null);
    if cache_value_size_exceeds_limit(&next) {
        tracing::warn!(
            "{}",
            rquickjs_playground::tr!(
                "cache-compare_and_set-skipped-oversized-write",
                arg0 = runtime,
                arg1 = key,
                arg2 = HOST_CACHE_VALUE_MAX_BYTES
            )
        );
        return Ok(json!(false));
    }
    let scoped_key = scoped_route_key(runtime, key);
    let cache = host_cache_store_cell();
    let updated = match cache.get_mut(&scoped_key) {
        Some(mut current) if current.value == expected => {
            *current = new_host_cache_entry(next);
            true
        }
        _ => false,
    };
    Ok(json!(updated))
}

fn ensure_host_cache_gc_started() {
    if !is_host_cache_gc_enabled() {
        return;
    }

    if HOST_CACHE_GC_STARTED.get().is_some() {
        return;
    }

    HOST_CACHE_GC_STARTED.get_or_init(|| {
        if tokio::runtime::Handle::try_current().is_ok() {
            tokio::spawn(async move {
                let mut ticker = time::interval(Duration::from_secs(60));
                loop {
                    ticker.tick().await;
                    let now = Instant::now();
                    let cache = host_cache_store_cell();
                    let mut expired_keys = Vec::new();

                    for entry in cache.iter() {
                        if entry.value().expires_at <= now {
                            expired_keys.push(entry.key().clone());
                        }
                    }

                    if expired_keys.is_empty() {
                        continue;
                    }

                    let mut removed = 0usize;
                    for key in expired_keys {
                        if let Some((_, item)) = cache.remove(&key) {
                            if item.expires_at <= now {
                                removed += 1;
                            } else {
                                cache.insert(key, item);
                            }
                        }
                    }

                    if removed > 0 {
                        tracing::debug!("host cache gc removed expired entries: {}", removed);
                    }
                }
            });
            tracing::info!("host cache gc started: ttl=1800s, interval=60s");
        } else {
            tracing::warn!("host cache gc start skipped: no tokio runtime");
        }
    });
}

pub fn set_host_cache_gc_enabled(enabled: bool) {
    HOST_CACHE_GC_ENABLED.store(enabled, std::sync::atomic::Ordering::Relaxed);
    if enabled {
        ensure_host_cache_gc_started();
    }
}

pub fn is_host_cache_gc_enabled() -> bool {
    HOST_CACHE_GC_ENABLED.load(std::sync::atomic::Ordering::Relaxed)
}

impl TrackedQjsTaskState {
    fn new() -> Self {
        Self {
            outcome: Mutex::new(None),
            notify: Notify::new(),
        }
    }

    fn complete(&self, outcome: std::result::Result<TrackedQjsTaskOutput, String>) {
        let Ok(mut guard) = self.outcome.lock() else {
            return;
        };

        if guard.is_none() {
            *guard = Some(outcome);
            drop(guard);
            self.notify.notify_waiters();
        }
    }

    fn is_ready(&self) -> bool {
        self.outcome
            .lock()
            .map(|guard| guard.is_some())
            .unwrap_or(true)
    }

    async fn wait(&self) -> Result<TrackedQjsTaskOutput> {
        loop {
            if let Ok(guard) = self.outcome.lock() {
                if let Some(outcome) = guard.clone() {
                    return outcome.map_err(|err| anyhow!(err));
                }
            }

            self.notify.notified().await;
        }
    }
}

fn complete_tracked_task_as_cancelled(task: &TrackedQjsTask) {
    task.state
        .complete(Err(QJS_RUNTIME_CANCELLED_ERROR_CODE.to_string()));
}

async fn insert_tracked_task(runtime_name: &str, task_id: u64, task: Arc<TrackedQjsTask>) {
    let mut map = qjs_tracked_task_map().write().await;
    map.entry(runtime_name.to_owned())
        .or_default()
        .insert(task_id, task);
}

async fn get_tracked_task(runtime_name: &str, task_id: u64) -> Option<Arc<TrackedQjsTask>> {
    let map = qjs_tracked_task_map().read().await;
    map.get(runtime_name)
        .and_then(|tasks| tasks.get(&task_id))
        .cloned()
}

async fn remove_tracked_task(runtime_name: &str, task_id: u64) -> Option<Arc<TrackedQjsTask>> {
    let mut map = qjs_tracked_task_map().write().await;
    let tasks = map.get_mut(runtime_name)?;
    let removed = tasks.remove(&task_id);
    if tasks.is_empty() {
        map.remove(runtime_name);
    }
    removed
}

async fn tracked_task_ids_by_group(runtime_name: &str, group_key: &str) -> Vec<u64> {
    let map = qjs_tracked_task_map().read().await;
    let Some(tasks) = map.get(runtime_name) else {
        return Vec::new();
    };

    tasks
        .iter()
        .filter_map(|(task_id, task)| {
            if task.group_key == group_key {
                Some(*task_id)
            } else {
                None
            }
        })
        .collect()
}

async fn tracked_task_debug_items(runtime_name: &str) -> Vec<Value> {
    let map = qjs_tracked_task_map().read().await;
    let Some(tasks) = map.get(runtime_name) else {
        return Vec::new();
    };

    tasks
        .iter()
        .map(|(task_id, task)| {
            let elapsed_ms = task.meta.started_at.elapsed().as_millis() as u64;
            json!({
                "taskId": *task_id,
                "groupKey": task.group_key,
                "cancelRuntimeName": task.cancel_runtime_name,
                "ready": task.state.is_ready(),
                "source": task.meta.source,
                "bundleName": task.meta.bundle_name,
                "fnPath": task.meta.fn_path,
                "argsPreview": task.meta.args_preview,
                "elapsedMs": elapsed_ms,
            })
        })
        .collect()
}

fn spawn_tracked_task_waiter(
    handle: rquickjs_playground::RuntimeTaskHandle,
    state: Arc<TrackedQjsTaskState>,
) {
    tokio::spawn(async move {
        let outcome = match handle.wait_async().await {
            Ok(raw) => parse_tracked_task_output(&raw),
            Err(err) => Err(err.to_string()),
        };

        state.complete(outcome);
    });
}

fn parse_tracked_task_output(raw: &str) -> Result<TrackedQjsTaskOutput, String> {
    let payload: Value =
        serde_json::from_str(raw).map_err(|e| format!("解析 JS 任务结果失败: {e}"))?;
    if payload.get("ok").and_then(Value::as_bool) == Some(true) {
        return value_to_task_output(payload.get("data").unwrap_or(&Value::Null));
    }

    let error = payload
        .get("error")
        .and_then(Value::as_str)
        .unwrap_or("执行失败")
        .to_string();
    let stack = payload.get("stack").and_then(Value::as_str).unwrap_or("");
    let debug_scope = payload
        .get("debug_scope")
        .and_then(Value::as_str)
        .unwrap_or("");
    let error = format_qjs_error_message(&error, stack, debug_scope);
    let error = if is_cancelled_error_text(&error) {
        QJS_RUNTIME_CANCELLED_ERROR_CODE.to_string()
    } else {
        error
    };

    let mut bytes = Vec::new();
    let mut stored_response = None;
    if let Some(id) = payload
        .get("responseData")
        .and_then(|data| data.get("nativeBufferId"))
        .and_then(Value::as_u64)
    {
        if let Some((stored_bytes, response)) =
            rquickjs_playground::web_runtime::native_buffer_take_with_http_response(id)
        {
            bytes = stored_bytes;
            stored_response = response;
        }
    }
    let response_headers = response_headers_from_value(&payload)
        .filter(|headers| !headers.is_empty())
        .or_else(|| {
            payload
                .get("responseData")
                .and_then(response_headers_from_value)
                .filter(|headers| !headers.is_empty())
        })
        .or_else(|| {
            stored_response
                .as_ref()
                .map(|response| response.headers.clone())
        })
        .unwrap_or_default();

    Ok(TrackedQjsTaskOutput {
        response_body_length: value_u64(&payload, "httpResponseBodyLength")
            .or_else(|| {
                stored_response
                    .as_ref()
                    .map(|response| response.body_length)
            })
            .or_else(|| (!bytes.is_empty()).then_some(bytes.len() as u64)),
        status_code: value_u16(&payload, "httpStatusCode").or_else(|| {
            stored_response
                .as_ref()
                .map(|response| response.status_code)
        }),
        bytes,
        response_headers,
        error: Some(error),
    })
}

fn value_u16(value: &Value, key: &str) -> Option<u16> {
    value
        .get(key)
        .and_then(Value::as_u64)
        .and_then(|value| u16::try_from(value).ok())
}

fn value_u64(value: &Value, key: &str) -> Option<u64> {
    value.get(key).and_then(Value::as_u64)
}

async fn create_qjs_runtime_with_options(
    runtime_name: &str,
    options: WebRuntimeOptions,
) -> Result<AsyncHostRuntime> {
    let runtime = AsyncHostRuntimeBuilder::new(runtime_name)
        .filesystem(options.fs)
        // 跟随全局配置：用户改代理 / 改内网策略后，已加载的插件立刻生效，
        // 不需要重建 runtime。
        .follow_global_http_config(true)
        .build()
        .map_err(|err: String| anyhow!(err))?;
    let init_script = r#"(async () => {
            return "ok";
    })()"#;
    let task = runtime.spawn(init_script).map_err(|err| {
        anyhow!(rquickjs_playground::tr!(
            "failed-to-submit-qjs-initialization-task",
            err = err
        ))
    })?;
    task.wait_async().await.map_err(|err| {
        anyhow!(rquickjs_playground::tr!(
            "failed-to-wait-for-qjs-initialization-task",
            err = err
        ))
    })?;
    Ok(runtime)
}

fn ensure_runtime_options(
    runtime_name: &str,
    runtime: &AsyncHostRuntime,
    expected: WebRuntimeOptions,
) -> Result<()> {
    let actual = runtime.options();
    if actual == expected {
        return Ok(());
    }
    Err(anyhow!(rquickjs_playground::tr!(
        "runtime-already-exists-with-mismatched-config",
        runtime_name = runtime_name,
        arg1 = actual.fs,
        arg2 = expected.fs
    )))
}

async fn qjs_runtime_with_options(
    runtime_name: &str,
    options: WebRuntimeOptions,
) -> Result<Arc<AsyncHostRuntime>> {
    if runtime_name.trim().is_empty() {
        return Err(anyhow!(rquickjs_playground::tr!(
            "runtime_name-cannot-be-empty"
        )));
    }

    {
        let map = qjs_runtime_map().read().await;
        if let Some(runtime) = map.get(runtime_name) {
            ensure_runtime_options(runtime_name, runtime, options)?;
            return Ok(runtime.clone());
        }
    }

    let _init_guard = qjs_runtime_init_lock().lock().await;

    {
        let map = qjs_runtime_map().read().await;
        if let Some(runtime) = map.get(runtime_name) {
            ensure_runtime_options(runtime_name, runtime, options)?;
            return Ok(runtime.clone());
        }
    }

    let new_runtime = Arc::new(create_qjs_runtime_with_options(runtime_name, options).await?);

    let mut map = qjs_runtime_map().write().await;
    map.insert(runtime_name.to_owned(), new_runtime.clone());

    tracing::info!(
        "{}",
        rquickjs_playground::tr!(
            "created-a-new-qjs-instance-fs-thread-id",
            runtime_name = runtime_name,
            arg1 = options.fs,
            arg2 = format!("{:?}", std::thread::current().id())
        )
    );
    Ok(new_runtime)
}

async fn qjs_runtime(runtime_name: &str) -> Result<Arc<AsyncHostRuntime>> {
    if runtime_name.trim().is_empty() {
        return Err(anyhow!(rquickjs_playground::tr!(
            "runtime_name-cannot-be-empty"
        )));
    }

    {
        let map = qjs_runtime_map().read().await;
        if let Some(runtime) = map.get(runtime_name) {
            return Ok(runtime.clone());
        }
    }

    qjs_runtime_with_options(runtime_name, WebRuntimeOptions::default()).await
}

async fn create_qjs_runtime_with_bundle_and_options(
    runtime_name: &str,
    bundle_name: &str,
    bundle_js: &str,
    bundle_bytecode: Option<&[u8]>,
    options: WebRuntimeOptions,
) -> Result<QjsBundleInstallResult> {
    if runtime_name.trim().is_empty() {
        return Err(anyhow!(rquickjs_playground::tr!(
            "runtime_name-cannot-be-empty"
        )));
    }
    if bundle_name.trim().is_empty() {
        return Err(anyhow!(rquickjs_playground::tr!(
            "bundle_name-cannot-be-empty"
        )));
    }
    if bundle_js.trim().is_empty() && bundle_bytecode.is_none() {
        return Err(anyhow!(rquickjs_playground::tr!(
            "bundle_js-cannot-be-empty"
        )));
    }

    let _init_guard = qjs_runtime_init_lock().lock().await;

    {
        let map = qjs_runtime_map().read().await;
        if let Some(existing_runtime) = map.get(runtime_name) {
            ensure_runtime_options(runtime_name, existing_runtime, options)?;
            let install_result =
                replace_bundle_inner(existing_runtime, bundle_name, bundle_js, bundle_bytecode)
                    .await?;
            tracing::info!(
                "{}",
                rquickjs_playground::tr!(
                    "reused-qjs-instance-and-replaced-bundle",
                    runtime_name = runtime_name,
                    bundle_name = bundle_name
                )
            );
            return Ok(install_result);
        }
    }

    let new_runtime = Arc::new(create_qjs_runtime_with_options(runtime_name, options).await?);
    let install_result =
        install_bundle(&new_runtime, bundle_name, bundle_js, bundle_bytecode).await?;

    let mut map = qjs_runtime_map().write().await;
    map.insert(runtime_name.to_owned(), new_runtime);

    tracing::info!(
        "{}",
        rquickjs_playground::tr!(
            "created-new-qjs-instance-and-loaded-bundle-fs",
            runtime_name = runtime_name,
            bundle_name = bundle_name,
            arg2 = options.fs
        )
    );
    Ok(install_result)
}

fn parse_args_array(args_json: &str) -> Result<Value> {
    let args: Value = serde_json::from_str(args_json).context(rquickjs_playground::tr!(
        "call-arguments-are-not-valid-json"
    ))?;
    Ok(match args {
        Value::Array(_) => args,
        Value::Null => Value::Array(Vec::new()),
        other => Value::Array(vec![other]),
    })
}

fn is_cancelled_error_text(message: &str) -> bool {
    let lower = message.to_ascii_lowercase();
    if message.contains(QJS_RUNTIME_CANCELLED_ERROR_CODE) {
        return true;
    }

    // 只识别“明确取消”，避免把 TimeoutError 或诊断文本中的 AbortSignal/AbortController
    // 误判为取消。
    lower.contains("cancelled")
        || lower.contains("canceled")
        || lower.contains("cancellederror")
        || lower.contains("cancelederror")
        || lower.contains("interrupted")
        || lower.contains("request aborted")
        || lower.contains("operation was aborted")
        || message.contains(&rquickjs_playground::tr!("canceled"))
        || message.contains(&rquickjs_playground::tr!("cancelled"))
        || message.contains(&rquickjs_playground::tr!("task-cancelled"))
        || message.contains(&rquickjs_playground::tr!("user-cancelled"))
}

fn simplify_stack_message(raw: &str) -> String {
    let trimmed = raw.trim();
    if trimmed.is_empty() {
        return rquickjs_playground::tr!("execution-failed").to_string();
    }

    for line in trimmed.lines() {
        let text = line.trim();
        if text.is_empty() {
            continue;
        }
        if !text.starts_with("at ") {
            return text.to_string();
        }
    }

    trimmed.lines().next().unwrap_or(trimmed).trim().to_string()
}

fn format_qjs_error_message(error: &str, stack: &str, debug_scope: &str) -> String {
    let message = simplify_stack_message(error);
    if !js_error_stack_enabled() {
        return message;
    }

    let scope = debug_scope.trim();
    let scoped_message = if scope.is_empty() {
        message.clone()
    } else {
        format!("[{scope}] {message}")
    };

    let stack = stack.trim();
    if stack.is_empty() {
        return scoped_message;
    }
    if stack.starts_with(message.as_str()) {
        if scope.is_empty() {
            return stack.to_string();
        }
        return format!("[{scope}] {stack}");
    }
    format!("{scoped_message}\n{stack}")
}

async fn take_runtime_task_ids(runtime_name: &str) -> Vec<u64> {
    let mut map = qjs_in_flight_task_map().write().await;
    let Some(task_ids) = map.remove(runtime_name) else {
        return Vec::new();
    };
    task_ids.into_iter().collect()
}

fn cancel_runtime_tasks_many(runtime: &AsyncHostRuntime, task_ids: &[u64]) -> bool {
    runtime.cancel_many(task_ids.to_vec())
}

async fn load_bundle_inner(runtime: &AsyncHostRuntime, name: &str, bundle_js: &str) -> Result<()> {
    runtime.bundle_load(name, bundle_js).await.map_err(|err| {
        anyhow!(rquickjs_playground::tr!(
            "failed-to-load-qjs-bundle",
            err = err
        ))
    })
}

/// 安装 bundle：优先字节码快速路径，任何失败都回退到源码加载。
///
/// 回退不是错误路径的兜底而是预期行为（缓存过期/损坏/引擎升级），所以只在
/// `bytecode_error` 里回报原因，由 Dart 侧删除旧缓存并后台重编译。
async fn install_bundle(
    runtime: &AsyncHostRuntime,
    name: &str,
    bundle_js: &str,
    bundle_bytecode: Option<&[u8]>,
) -> Result<QjsBundleInstallResult> {
    if let Some(bytecode) = bundle_bytecode {
        let app_version = bytecode_app_version();
        if bundle_js.trim().is_empty() {
            // 宿主用脚本 revision 命名字节码文件，revision 命中即代表对应当前
            // 源码；这里只校验引擎/应用版本，加载失败再由 Dart 回退源码。
            let payload =
                rquickjs_playground::bytecode::validate_without_source(bytecode, &app_version)
                    .map_err(|err| anyhow!(err))?;
            runtime
                .bundle_load_bytecode(name, "", payload)
                .await
                .map_err(|err| {
                    anyhow!(rquickjs_playground::tr!(
                        "failed-to-load-qjs-bundle",
                        err = err
                    ))
                })?;
            return Ok(QjsBundleInstallResult {
                used_bytecode: true,
                bytecode_error: None,
            });
        }
        match rquickjs_playground::bytecode::load_bundle(
            runtime,
            name,
            bundle_js,
            &app_version,
            bytecode,
        )
        .await
        {
            Ok(()) => {
                return Ok(QjsBundleInstallResult {
                    used_bytecode: true,
                    bytecode_error: None,
                });
            }
            Err(err) => {
                tracing::warn!("[qjs-bytecode] {name}: {err}");
                load_bundle_inner(runtime, name, bundle_js).await?;
                return Ok(QjsBundleInstallResult {
                    used_bytecode: false,
                    bytecode_error: Some(err),
                });
            }
        }
    }

    if bundle_js.trim().is_empty() {
        return Err(anyhow!(rquickjs_playground::tr!(
            "bundle_js-cannot-be-empty"
        )));
    }

    load_bundle_inner(runtime, name, bundle_js).await?;
    Ok(QjsBundleInstallResult {
        used_bytecode: false,
        bytecode_error: None,
    })
}

async fn replace_bundle_inner(
    runtime: &AsyncHostRuntime,
    name: &str,
    bundle_js: &str,
    bundle_bytecode: Option<&[u8]>,
) -> Result<QjsBundleInstallResult> {
    let names = runtime.bundle_list().await.map_err(|err| {
        anyhow!(rquickjs_playground::tr!(
            "failed-to-read-bundle-list-2",
            err = err
        ))
    })?;

    // 先装新 bundle（同名直接覆盖注册表条目），再清理其它旧 bundle。
    // 反过来「先 unload 再 install」会在两次调用之间留下空注册表窗口：
    // 首页/云收藏等并发发起的 bundle_call 恰好落在窗口里就会报
    // "bundle not found"，旧 bundle 也会在安装失败时一起丢掉。
    let result = install_bundle(runtime, name, bundle_js, bundle_bytecode).await?;

    for existing in names {
        if existing == name {
            continue;
        }
        runtime.bundle_unload(&existing).await.map_err(|err| {
            anyhow!(rquickjs_playground::tr!(
                "failed-to-unload-old-bundle",
                existing = existing,
                err = err
            ))
        })?;
    }

    Ok(result)
}

async fn call_loaded_bundle_start(
    runtime_name: &str,
    runtime: &AsyncHostRuntime,
    name: &str,
    fn_path: &str,
    args: &Value,
    task_group_key: &str,
) -> Result<u64> {
    let handle = runtime
        .bundle_call_start(name, fn_path, args)
        .await
        .map_err(|err| anyhow!(err))?;

    let task_id = handle.id();
    let state = Arc::new(TrackedQjsTaskState::new());
    let task = Arc::new(TrackedQjsTask {
        group_key: task_group_key.to_owned(),
        cancel_runtime_name: runtime_name.to_owned(),
        meta: TrackedQjsTaskMeta {
            source: "current_bundle".to_string(),
            bundle_name: Some(name.to_string()),
            fn_path: fn_path.to_string(),
            args_preview: truncate_preview(&args.to_string(), 256),
            started_at: Instant::now(),
        },
        state: Arc::clone(&state),
    });
    insert_tracked_task(runtime_name, task_id, task).await;
    spawn_tracked_task_waiter(handle, state);

    Ok(task_id)
}

async fn call_bundle_once_start_by_json(
    runtime_name: &str,
    bundle_js: &str,
    fn_path: &str,
    args_json: &str,
    task_group_key: &str,
) -> Result<u64> {
    if bundle_js.trim().is_empty() {
        return Err(anyhow!(rquickjs_playground::tr!(
            "bundle_js-cannot-be-empty"
        )));
    }

    let runtime = qjs_runtime(runtime_name).await?;
    let args = parse_call_input(fn_path, args_json)?;
    let handle = runtime
        .bundle_call_once_start(bundle_js, fn_path, &args)
        .await
        .map_err(|err| anyhow!(err))?;
    let task_id = handle.id();
    let state = Arc::new(TrackedQjsTaskState::new());
    let task = Arc::new(TrackedQjsTask {
        group_key: task_group_key.to_owned(),
        cancel_runtime_name: runtime_name.to_owned(),
        meta: TrackedQjsTaskMeta {
            source: "bundle_once".to_string(),
            bundle_name: None,
            fn_path: fn_path.to_string(),
            args_preview: truncate_preview(args_json, 256),
            started_at: Instant::now(),
        },
        state: Arc::clone(&state),
    });

    insert_tracked_task(runtime_name, task_id, task).await;
    spawn_tracked_task_waiter(handle, state);

    Ok(task_id)
}

async fn call_current_bundle_start(
    runtime_name: &str,
    runtime: &AsyncHostRuntime,
    fn_path: &str,
    args: &Value,
    task_group_key: &str,
) -> Result<u64> {
    let Some(name) = current_bundle_name(runtime).await? else {
        return Err(anyhow!(rquickjs_playground::tr!(
            "current-runtime-has-no-bundle-loaded-please-call"
        )));
    };

    call_loaded_bundle_start(runtime_name, runtime, &name, fn_path, args, task_group_key).await
}

fn parse_call_input(fn_path: &str, args_json: &str) -> Result<Value> {
    if fn_path.trim().is_empty() {
        return Err(anyhow!(rquickjs_playground::tr!("fn_path-cannot-be-empty")));
    }
    parse_args_array(args_json)
}

async fn call_current_bundle_start_by_json(
    runtime_name: &str,
    fn_path: &str,
    args_json: &str,
    task_group_key: &str,
) -> Result<u64> {
    let runtime = qjs_runtime(runtime_name).await?;
    let args = parse_call_input(fn_path, args_json)?;
    call_current_bundle_start(runtime_name, &runtime, fn_path, &args, task_group_key).await
}

async fn load_bundle_js_from_url(bundle_url: &str) -> Result<String> {
    let bundle_url = bundle_url.trim();
    if bundle_url.is_empty() {
        return Err(anyhow!(rquickjs_playground::tr!(
            "bundle_url-cannot-be-empty"
        )));
    }

    // 与全局 TLS 校验开关保持一致，规避 reqwest 0.13 在部分证书场景下的验证失败问题
    let http_config = current_http_client_config();
    let client = reqwest::Client::builder()
        .danger_accept_invalid_certs(http_config.disable_tls_verify)
        .build()
        .with_context(|| rquickjs_playground::tr!("failed-to-create-bundle-download-client"))?;
    let client = wrap_http_client(client);
    let request = client.get(bundle_url);
    let response = request
        .send()
        .await
        .with_context(|| {
            rquickjs_playground::tr!("failed-to-download-bundle", bundle_url = bundle_url)
        })?
        .error_for_status()
        .with_context(|| {
            rquickjs_playground::tr!(
                "bundle-download-returned-non-success-status",
                bundle_url = bundle_url
            )
        })?;

    if bundle_url.ends_with(".br") {
        let compressed = response
            .bytes()
            .await
            .with_context(|| {
                rquickjs_playground::tr!(
                    "failed-to-read-brotli-bundle-response",
                    bundle_url = bundle_url
                )
            })?
            .to_vec();
        let decompressed = crate::compressed::compressed::decompress_extreme(compressed)
            .await
            .with_context(|| {
                rquickjs_playground::tr!(
                    "failed-to-decompress-brotli-bundle",
                    bundle_url = bundle_url
                )
            })?;
        return String::from_utf8(decompressed).with_context(|| {
            rquickjs_playground::tr!("bundle-is-not-valid-utf-8", bundle_url = bundle_url)
        });
    }

    response.text().await.with_context(|| {
        rquickjs_playground::tr!("failed-to-read-bundle-text", bundle_url = bundle_url)
    })
}

fn is_bundle_url(value: &str) -> bool {
    let value = value.trim();
    value.starts_with("http://") || value.starts_with("https://")
}

async fn call_bundle_once_start_by_url(
    runtime_name: &str,
    bundle_url: &str,
    fn_path: &str,
    args_json: &str,
    task_group_key: &str,
) -> Result<u64> {
    let bundle_js = load_bundle_js_from_url(bundle_url).await?;
    call_bundle_once_start_by_json(runtime_name, &bundle_js, fn_path, args_json, task_group_key)
        .await
}

async fn call_bundle_once_start_by_input(
    runtime_name: &str,
    bundle_input: &str,
    fn_path: &str,
    args_json: &str,
    task_group_key: &str,
) -> Result<u64> {
    if is_bundle_url(bundle_input) {
        return call_bundle_once_start_by_url(
            runtime_name,
            bundle_input,
            fn_path,
            args_json,
            task_group_key,
        )
        .await;
    }
    call_bundle_once_start_by_json(
        runtime_name,
        bundle_input,
        fn_path,
        args_json,
        task_group_key,
    )
    .await
}

async fn current_bundle_name(runtime: &AsyncHostRuntime) -> Result<Option<String>> {
    runtime
        .current_bundle_name()
        .await
        .map_err(|err| anyhow!("读取 bundle 列表失败: {err}"))
}

async fn wait_tracked_task_bytes(runtime_name: &str, task_id: u64) -> Result<Vec<u8>> {
    let task: Arc<TrackedQjsTask> = get_tracked_task(runtime_name, task_id)
        .await
        .ok_or_else(|| anyhow!("任务不存在: {task_id}"))?;

    let outcome = task.state.wait().await?;
    let _ = remove_tracked_task(runtime_name, task_id).await;
    if let Some(error) = outcome.error {
        return Err(anyhow!(error));
    }
    Ok(outcome.bytes)
}

async fn wait_tracked_task_result(runtime_name: &str, task_id: u64) -> Result<Vec<u8>> {
    let task: Arc<TrackedQjsTask> = get_tracked_task(runtime_name, task_id)
        .await
        .ok_or_else(|| anyhow!("任务不存在: {task_id}"))?;

    let outcome = task.state.wait().await?;
    let _ = remove_tracked_task(runtime_name, task_id).await;
    QjsFetchImageResult {
        bytes: outcome.bytes,
        status_code: outcome.status_code,
        response_body_length: outcome.response_body_length,
        response_headers: outcome.response_headers,
        error: outcome.error,
    }
    .into_cbor()
    .map_err(|error| anyhow!(error))
}

async fn start_qjs_task(
    runtime_name: &str,
    task_group_key: &str,
    is_once: bool,
    bundle_js: Option<String>,
    bundle_url: Option<String>,
    fn_path: &str,
    args_json: &str,
) -> Result<u64> {
    if !task_group_key.is_empty() {
        clear_task_group_cancelled(runtime_name, task_group_key);
    }

    if is_once {
        let bundle_input = match (bundle_js, bundle_url) {
            (Some(js), _) => js,
            (None, Some(url)) => load_bundle_js_from_url(&url).await?,
            (None, None) => {
                return Err(anyhow!("once 模式必须提供 bundle_js 或 bundle_url"));
            }
        };
        call_bundle_once_start_by_input(
            runtime_name,
            &bundle_input,
            fn_path,
            args_json,
            task_group_key,
        )
        .await
    } else {
        call_current_bundle_start_by_json(runtime_name, fn_path, args_json, task_group_key).await
    }
}

pub async fn qjs_replace_bundle(
    runtime_name: String,
    bundle_name: String,
    bundle_js: String,
    bundle_bytecode: Option<Vec<u8>>,
) -> Result<QjsBundleInstallResult> {
    let runtime = qjs_runtime(&runtime_name).await?;
    replace_bundle_inner(
        &runtime,
        &bundle_name,
        &bundle_js,
        bundle_bytecode.as_deref(),
    )
    .await
}

/// 把插件源码编译成可落盘字节码（不执行源码）。
///
/// 返回的 blob 自带缓存头（引擎版本 / 应用版本 / 源码指纹），加载时由
/// `rquickjs_playground::bytecode::validate` 校验。
pub async fn qjs_compile_bundle_bytecode(bundle_name: String, source: String) -> Result<Vec<u8>> {
    if source.trim().is_empty() {
        return Err(anyhow!(rquickjs_playground::tr!(
            "bundle_js-cannot-be-empty"
        )));
    }
    let app_version = bytecode_app_version();
    rquickjs_playground::bytecode::compile_bundle(&bundle_name, &source, &app_version)
        .await
        .map_err(anyhow::Error::msg)
}

/// 统一执行入口:调用插件 bundle 里的函数,返回原始字节。
///
/// - `is_once=true`:用 `bundle_js`/`bundle_url` 的源码走一次性 debug 池(不常驻)。
/// - `is_once=false`:走常驻运行时里已加载的当前 bundle。
/// - 返回值为原始字节:JS 返回 `Uint8Array`/`ArrayBuffer` 时为真实字节,
///   否则为 JSON 序列化后的 UTF-8 字节,由调用方自行转换。
pub async fn qjs_task_call(
    runtime_name: String,
    task_group_key: String,
    is_once: bool,
    bundle_js: Option<String>,
    bundle_url: Option<String>,
    fn_path: String,
    args_json: String,
) -> Result<Vec<u8>> {
    let task_id = start_qjs_task(
        &runtime_name,
        &task_group_key,
        is_once,
        bundle_js,
        bundle_url,
        &fn_path,
        &args_json,
    )
    .await?;

    wait_tracked_task_bytes(&runtime_name, task_id).await
}

pub async fn qjs_fetch_image(
    runtime_name: String,
    task_group_key: String,
    is_once: bool,
    bundle_js: Option<String>,
    bundle_url: Option<String>,
    fn_path: String,
    args_json: String,
) -> Result<Vec<u8>> {
    let task_id = start_qjs_task(
        &runtime_name,
        &task_group_key,
        is_once,
        bundle_js,
        bundle_url,
        &fn_path,
        &args_json,
    )
    .await?;

    wait_tracked_task_result(&runtime_name, task_id).await
}

fn value_to_task_output(data: &Value) -> Result<TrackedQjsTaskOutput, String> {
    if let Some(obj) = data.as_object() {
        if let Some(id) = obj.get("nativeBufferId").and_then(Value::as_u64) {
            let (bytes, stored_response) =
                rquickjs_playground::web_runtime::native_buffer_take_with_http_response(id)
                    .ok_or_else(|| "native buffer 不存在或已被消费".to_string())?;
            let status_code = value_u16(data, "httpStatusCode")
                .or_else(|| value_u16(data, "statusCode"))
                .or_else(|| {
                    stored_response
                        .as_ref()
                        .map(|response| response.status_code)
                });
            let response_body_length = value_u64(data, "httpResponseBodyLength")
                .or_else(|| value_u64(data, "bodyLength"))
                .or_else(|| {
                    stored_response
                        .as_ref()
                        .map(|response| response.body_length)
                });
            let response_headers = response_headers_from_value(data)
                .filter(|headers| !headers.is_empty())
                .or_else(|| stored_response.map(|response| response.headers))
                .unwrap_or_default();
            return Ok(TrackedQjsTaskOutput {
                bytes,
                status_code,
                response_body_length,
                response_headers,
                error: None,
            });
        }
    }
    let bytes = serde_json::to_vec(data).map_err(|e| format!("序列化结果为字节失败: {e}"))?;
    Ok(TrackedQjsTaskOutput {
        bytes,
        status_code: value_u16(data, "httpStatusCode").or_else(|| value_u16(data, "statusCode")),
        response_body_length: value_u64(data, "httpResponseBodyLength")
            .or_else(|| value_u64(data, "bodyLength")),
        response_headers: response_headers_from_value(data).unwrap_or_default(),
        error: None,
    })
}

fn response_headers_from_value(data: &Value) -> Option<HashMap<String, String>> {
    let value = data
        .get("httpResponseHeaders")
        .or_else(|| data.get("responseHeaders"))
        .or_else(|| data.get("headers"))?;
    let value = match value {
        Value::String(encoded) => serde_json::from_str(encoded).ok()?,
        value => value.clone(),
    };
    match value {
        Value::Object(headers) => Some(
            headers
                .into_iter()
                .filter_map(|(name, value)| value.as_str().map(|value| (name, value.to_string())))
                .collect(),
        ),
        Value::Array(headers) => Some(
            headers
                .into_iter()
                .filter_map(|header| {
                    let mut pair = header.as_array()?.iter();
                    let name = pair.next()?.as_str()?.to_string();
                    let value = pair.next()?.as_str()?.to_string();
                    Some((name, value))
                })
                .collect(),
        ),
        _ => None,
    }
}

pub async fn qjs_clear_bundle(runtime_name: String) -> Result<bool> {
    let runtime = qjs_runtime(&runtime_name).await?;
    let Some(name) = current_bundle_name(&runtime).await? else {
        return Ok(false);
    };
    runtime
        .bundle_unload(&name)
        .await
        .map_err(|err| anyhow!("清空当前 bundle 失败: {err}"))
}

pub async fn qjs_current_bundle(runtime_name: String) -> Result<String> {
    let runtime = qjs_runtime(&runtime_name).await?;
    let current = current_bundle_name(&runtime).await?;
    serde_json::to_string(&current).context("序列化当前 bundle 信息失败")
}

pub async fn qjs_drop_runtime(runtime_name: String) -> Result<bool> {
    if runtime_name.trim().is_empty() {
        return Err(anyhow!("runtime_name 不能为空"));
    }

    let _init_guard = qjs_runtime_init_lock().lock().await;

    let mut map = qjs_runtime_map().write().await;
    let runtime = map.remove(&runtime_name);
    drop(map);

    let task_ids = take_runtime_task_ids(&runtime_name).await;
    if let Some(runtime) = runtime.as_deref() {
        if !task_ids.is_empty() {
            tracing::info!(
                "销毁 qjs 实例并取消任务: runtime={}, task_count={}",
                runtime_name,
                task_ids.len()
            );
        }
        let _ = cancel_runtime_tasks_many(runtime, &task_ids);
    }

    let _ = qjs_tracked_task_map().write().await.remove(&runtime_name);

    Ok(runtime.is_some())
}

pub async fn qjs_debug_snapshot(runtime_name: String) -> Result<String> {
    let runtime_name = runtime_name.trim().to_string();
    let runtime = {
        let map = qjs_runtime_map().read().await;
        map.get(&runtime_name).cloned()
    };

    let in_flight_task_ids = {
        let map = qjs_in_flight_task_map().read().await;
        map.get(&runtime_name)
            .map(|ids| ids.iter().copied().collect::<Vec<_>>())
            .unwrap_or_default()
    };
    let tracked_tasks = tracked_task_debug_items(&runtime_name).await;
    let cancelled_groups = cancelled_task_groups_cell()
        .iter()
        .filter_map(|entry| {
            let key = entry.key();
            if !key.starts_with(&format!("{runtime_name}::")) {
                return None;
            }
            Some(json!({
                "key": key.clone(),
                "expiresInMs": entry.value().saturating_duration_since(Instant::now()).as_millis() as u64,
            }))
        })
        .collect::<Vec<_>>();
    let host_cache_entries = host_cache_store_cell()
        .iter()
        .filter(|entry| entry.key().starts_with(&format!("{runtime_name}::")))
        .count();

    let runtime_json = if let Some(runtime) = runtime {
        let stats = runtime.stats();
        let current_bundle = current_bundle_name(&runtime).await.unwrap_or(None);
        json!({
            "initialized": true,
            "cacheScopeId": runtime.cache_scope_id(),
            "options": {
                "fs": runtime.options().fs,
            },
            "taskStats": {
                "pending": stats.pending,
                "running": stats.running,
                "done": stats.done,
                "dropped": stats.dropped,
            },
            "currentBundle": current_bundle,
        })
    } else {
        json!({
            "initialized": false,
        })
    };

    let web_runtime_stats =
        serde_json::from_str::<Value>(&rquickjs_playground::web_runtime::runtime_stats())
            .unwrap_or_else(|err| {
                json!({
                    "ok": false,
                    "error": format!("parse runtime_stats failed: {err}"),
                })
            });

    let http_client_config = current_http_client_config();

    serde_json::to_string_pretty(&json!({
        "runtimeName": runtime_name,
        "capturedAtEpochMs": chrono::Utc::now().timestamp_millis(),
        "registeredDartCallbackTimeoutMs": REGISTERED_HOST_CALLBACK_TIMEOUT.as_millis() as u64,
        "runtime": runtime_json,
        "qjs": {
            "inFlightTaskCount": in_flight_task_ids.len(),
            "inFlightTaskIds": in_flight_task_ids,
            "trackedTaskCount": tracked_tasks.len(),
            "trackedTasks": tracked_tasks,
            "cancelledTaskGroupCount": cancelled_groups.len(),
            "cancelledTaskGroups": cancelled_groups,
            "hostCacheEntriesForRuntime": host_cache_entries,
            "hostCacheGcEnabled": is_host_cache_gc_enabled(),
            "jsErrorStackEnabled": js_error_stack_enabled(),
        },
        "webRuntime": web_runtime_stats,
        "httpClient": {
            "config": {
                "useHttpProxy": http_client_config.use_http_proxy,
                "useSocks5Proxy": http_client_config.use_socks5_proxy,
                "httpProxy": http_client_config.http_proxy,
                "socks5Proxy": http_client_config.socks5_proxy,
                "disableTlsVerify": http_client_config.disable_tls_verify,
                "allowPrivateNetwork": http_client_config.allow_private_network,
            },
        }
    }))
    .context("序列化 qjs 调试快照失败")
}

pub async fn qjs_cancel_tasks_by_group(
    runtime_name: String,
    task_group_key: String,
) -> Result<QjsCancelTasksByGroupResult> {
    mark_task_group_cancelled(&runtime_name, &task_group_key);
    let task_ids = tracked_task_ids_by_group(&runtime_name, &task_group_key).await;
    if task_ids.is_empty() {
        return Ok(QjsCancelTasksByGroupResult {
            cancelled: 0,
            not_found: 0,
            failed_runtime_groups: Vec::new(),
        });
    }

    let mut cancelled = 0usize;
    let mut not_found = 0usize;
    let mut failed_runtime_groups = Vec::new();
    let mut cancel_ids_by_runtime: HashMap<String, Vec<u64>> = HashMap::new();

    for task_id in task_ids {
        let Some(task) = get_tracked_task(&runtime_name, task_id).await else {
            not_found += 1;
            continue;
        };

        if task.state.is_ready() {
            let _ = remove_tracked_task(&runtime_name, task_id).await;
            not_found += 1;
            continue;
        }

        cancel_ids_by_runtime
            .entry(task.cancel_runtime_name.clone())
            .or_default()
            .push(task_id);
    }

    for (cancel_runtime_name, ids) in cancel_ids_by_runtime {
        let cancel_runtime = qjs_runtime(&cancel_runtime_name).await?;
        if cancel_runtime_tasks_many(&cancel_runtime, &ids) {
            for task_id in ids {
                if let Some(task) = get_tracked_task(&runtime_name, task_id).await {
                    complete_tracked_task_as_cancelled(&task);
                }
                let _ = remove_tracked_task(&runtime_name, task_id).await;
                cancelled += 1;
            }
        } else {
            failed_runtime_groups.push(format!(
                "{}:[{}]",
                cancel_runtime_name,
                ids.iter()
                    .map(|id| id.to_string())
                    .collect::<Vec<_>>()
                    .join(",")
            ));
        }
    }

    Ok(QjsCancelTasksByGroupResult {
        cancelled: cancelled as i32,
        not_found: not_found as i32,
        failed_runtime_groups,
    })
}

pub fn set_http_proxy(proxy: String) -> Result<()> {
    // 与 `set_socks5_proxy` 保持一致：只改代理相关字段，其它设置（TLS 校验、
    // 内网策略）保持用户当前值。以前这里硬编码 `disable_tls_verify: true` /
    // `allow_private_network: false`，设个代理会顺手把这两项覆盖掉。
    let mut config = current_http_client_config();
    let proxy = proxy.trim();
    if proxy.is_empty() {
        config.use_http_proxy = false;
        config.http_proxy = None;
    } else {
        config.use_http_proxy = true;
        config.http_proxy = Some(proxy.to_string());
        config.use_socks5_proxy = false;
        config.socks5_proxy = None;
    }
    configure_http_client(config).map_err(|err| anyhow!("设置 http 代理失败: {err}"))
}

pub fn set_socks5_proxy(proxy: String) -> Result<()> {
    let mut config = current_http_client_config();
    let proxy = proxy.trim();
    if proxy.is_empty() {
        config.use_socks5_proxy = false;
        config.socks5_proxy = None;
    } else {
        config.use_http_proxy = false;
        config.http_proxy = None;
        config.use_socks5_proxy = true;
        config.socks5_proxy = Some(proxy.to_string());
    }
    configure_http_client(config).map_err(|err| anyhow!("设置 socks5 代理失败: {err}"))
}

/// 设置 DoH（DNS over HTTPS）。
///
/// `providers` 是完整端点 URL 列表（例如 `https://doh.pub/dns-query`）。
/// 开启且有端点时，普通 HTTP 请求与 ECH 引导都会用 DoH 解析，与是否配置代理无关。
pub fn set_doh_config(enabled: bool, providers: Vec<String>) -> Result<()> {
    let mut config = current_http_client_config();
    config.doh_enabled = enabled;
    config.doh_providers = providers
        .into_iter()
        .map(|url| url.trim().to_string())
        .filter(|url| !url.is_empty())
        .collect();
    configure_http_client(config).map_err(|err| anyhow!("设置 DoH 失败: {err}"))
}

pub fn set_tls_verify_enabled(enabled: bool) -> Result<()> {
    let mut config = current_http_client_config();
    config.disable_tls_verify = !enabled;
    configure_http_client(config).map_err(|err| anyhow!("设置 TLS 校验开关失败: {err}"))
}

/// 设置是否允许访问内网 / 保留地址段。
///
/// `true` 放行（默认），`false` 拦截。与 `set_tls_verify_enabled` 一样只改这一个
/// 字段，配置变更会通过代际机制立刻同步到已加载的插件。
pub fn set_allow_private_network(enabled: bool) -> Result<()> {
    let mut config = current_http_client_config();
    config.allow_private_network = enabled;
    configure_http_client(config).map_err(|err| anyhow!("设置内网访问开关失败: {err}"))
}

pub fn is_allow_private_network() -> bool {
    current_http_client_config().allow_private_network
}

pub fn set_http_requests_blocked(blocked: bool) -> Result<()> {
    set_http_requests_blocked_global(blocked);
    Ok(())
}

pub fn is_http_requests_blocked() -> bool {
    is_http_requests_blocked_global()
}

pub fn is_tls_verify_enabled() -> bool {
    !current_http_client_config().disable_tls_verify
}

pub fn set_qjs_error_stack_enabled(enabled: bool) -> Result<()> {
    configure_js_error_stack(enabled);
    Ok(())
}

pub fn configure_bridge_runtime(
    allowed_route_prefixes: Vec<String>,
    max_args_json_bytes: u64,
    max_return_binary_bytes: u64,
) -> Result<()> {
    let max_args_json_bytes =
        usize::try_from(max_args_json_bytes).context("max_args_json_bytes 超出 usize 范围")?;
    let max_return_binary_bytes = usize::try_from(max_return_binary_bytes)
        .context("max_return_binary_bytes 超出 usize 范围")?;

    configure_bridge_runtime_global(BridgeRuntimeConfig {
        allowed_route_prefixes,
        max_args_json_bytes,
        max_return_binary_bytes,
    })
    .map_err(|err| anyhow!("配置 bridge runtime 失败: {err}"))
}

pub fn set_log_http_forward(url: String) -> Result<()> {
    configure_log_http_endpoint(Some(url));
    Ok(())
}

pub fn get_js_bundle(name: String) -> Result<String> {
    #[cfg(feature = "builtin-plugins")]
    {
        Ok(crate::builtin_plugins::builtin_bundle(name.trim())
            .unwrap_or_default()
            .to_string())
    }
    #[cfg(not(feature = "builtin-plugins"))]
    {
        let _ = name;
        Ok(String::new())
    }
}

pub async fn is_qjs_runtime_initialized(name: String) -> Result<bool> {
    let map = qjs_runtime_map().read().await;
    Ok(map.contains_key(&name))
}

pub async fn build_qjs_runtime(request: QjsRuntimeBuildRequest) -> Result<QjsBundleInstallResult> {
    let mut builder =
        QjsRuntimeBuilder::new(request.runtime_name).filesystem(request.inject_filesystem);

    if let Some(bundle) = request.bundle {
        builder = builder.with_bundle(bundle);
    }

    builder.build().await
}

/// 注册一个宿主（FFI / HTTP）侧异步回调，插件用同名全局函数调用。
///
/// `callback` 收到的是 `[runtimeName, ...args]` 的 JSON 字符串，返回 JSON
/// 文本；返回空串时插件侧看到 `null`。
///
/// 这一层刻意不出现 `flutter_rust_bridge::DartFnFuture`：FRB 的闭包类型是
/// 在 `windcore` 里包一层后再传进来的，`breeze-core` 只认标准 `Future`。
pub fn register_async_function(
    function_name: String,
    callback: impl Fn(String) -> Pin<Box<dyn Future<Output = Result<String>> + Send>>
    + Send
    + Sync
    + 'static,
) -> Result<()> {
    let dart_callback = Arc::new(callback);
    let function_name_for_timeout = function_name.clone();

    register_bridge_route_async_handler(function_name, move |runtime, args| {
        let dart_callback = Arc::clone(&dart_callback);
        let function_name_for_timeout = function_name_for_timeout.clone();

        async move {
            let mut full_args = vec![json!(runtime)];
            full_args.extend(args);
            let input = serde_json::to_string(&full_args).context("序列化 bridge 参数失败")?;

            let out = time::timeout(REGISTERED_HOST_CALLBACK_TIMEOUT, dart_callback(input))
                .await
                .with_context(|| {
                    format!(
                        "{function_name_for_timeout} 宿主回调超时 (timeout_ms={})",
                        REGISTERED_HOST_CALLBACK_TIMEOUT.as_millis()
                    )
                })??;

            let value = if out.is_empty() {
                Value::Null
            } else {
                Value::String(out)
            };

            Ok(value)
        }
    })?;

    Ok(())
}

/// 服务端 / 无 GUI 宿主的默认宿主工具实现。
///
/// App 里这三个函数由 Flutter 侧 `registerDartTools()` 注册；breeze-server
/// 没有 Dart，用这里的默认实现补齐，插件才能在同一套代码路径上跑起来：
/// - `dart.getAppVersion`：返回编译期 crate 版本；
/// - `dart.getLocaleInfo`：返回固定的 zh-CN / UTC 信息；
/// - `flutter.showToast`：写 tracing 日志，不弹窗。
pub fn register_headless_host_tools() -> Result<()> {
    register_bridge_route_async_handler(BRIDGE_ROUTE_DART_GET_APP_VERSION, |_, _| async move {
        let version = Value::String(env!("CARGO_PKG_VERSION").to_string());
        let out = serde_json::to_string(&version).context("序列化 getAppVersion 结果失败")?;
        Ok(Value::String(out))
    })?;

    register_bridge_route_async_handler(BRIDGE_ROUTE_DART_GET_LOCALE_INFO, |_, _| async move {
        let info = json!({
            "language": "zh",
            "locale": "zh-CN",
            "systemLocale": "zh-CN",
            "timezoneOffset": "+00:00",
            "timezoneOffsetMinutes": 0,
            "timezoneName": "UTC",
            "timeZone": "UTC",
            "timeZoneIANA": "UTC",
        });
        let out = serde_json::to_string(&info).context("序列化 getLocaleInfo 结果失败")?;
        Ok(Value::String(out))
    })?;

    register_bridge_route_async_handler(BRIDGE_ROUTE_FLUTTER_SHOW_TOAST, |_, args| async move {
        // 服务端没有 UI：只把消息记进日志，返回值与 Flutter 实现一致（空串）。
        if let Some(payload) = args.get(1) {
            let text = match payload {
                Value::String(raw) => raw.clone(),
                other => other.to_string(),
            };
            tracing::info!(target: "breeze_core::qjs", "plugin toast: {text}");
        }
        Ok(Value::Null)
    })?;

    Ok(())
}

/// 解码 [`qjs_fetch_image`] 返回的 CBOR 结果。
pub fn decode_fetch_image_result(raw: &[u8]) -> Result<QjsFetchImageResult> {
    let payload: QjsFetchImageResultCbor =
        ciborium::de::from_reader(raw).context("decode qjs fetch image result")?;
    Ok(QjsFetchImageResult {
        bytes: payload.bytes,
        status_code: payload.status_code,
        response_body_length: payload.response_body_length,
        response_headers: payload.response_headers,
        error: payload.error,
    })
}

pub fn init_rust_functions() -> Result<()> {
    register_bridge_route_blocking_handler(BRIDGE_ROUTE_OPENCC_CONVERT, |_, args| {
        let arg: &Value = args
            .first()
            .ok_or_else(|| anyhow!("opencc 需要一个 JSON 参数"))?;

        let out = opencc_convert_with_json_arg(arg)?;
        Ok(json!(out))
    })?;

    #[cfg(feature = "decode")]
    register_bridge_route_async_handler(
        BRIDGE_ROUTE_CROP_IMAGE_BY_REGIONS,
        |_, args| async move {
            let mut args = args.into_iter();
            let image_data = args
                .next()
                .ok_or_else(|| anyhow!("image.crop_by_regions 缺少 imageData 参数"))?;
            let regions = args
                .next()
                .ok_or_else(|| anyhow!("image.crop_by_regions 缺少 regions 参数"))?;
            if args.next().is_some() {
                return Err(anyhow!(
                    "image.crop_by_regions 只接受 imageData 和 regions 两个参数"
                ));
            }

            let permit = IMAGE_CROP_SEMAPHORE
                .acquire()
                .await
                .map_err(|err| anyhow!("image crop limiter closed: {err}"))?;

            let cropped = rquickjs_playground::global_handle()
                .spawn_blocking(move || {
                    // 许可必须覆盖参数解码、图片解码、裁剪、WebP 编码和返回值序列化的整个生命周期。
                    let _permit = permit;
                    let image_data: Vec<u8> = serde_json::from_value(image_data)
                        .context("image.crop_by_regions 的 imageData 必须是字节数组")?;
                    let regions: Vec<decode::ImageCropRegion> = serde_json::from_value(regions)
                        .context("image.crop_by_regions 的 regions 参数格式无效")?;
                    let cropped = decode::crop_image_by_regions(image_data, regions)?;
                    serde_json::to_value(cropped).context("序列化 image.crop_by_regions 返回值失败")
                })
                .await
                .map_err(|err| anyhow!("image crop task failed: {err}"))??;

            Ok(cropped)
        },
    )?;

    register_bridge_route_sync_handler(BRIDGE_ROUTE_CACHE_GET, |runtime, args| {
        handle_cache_get(&runtime, &args)
    })?;

    register_bridge_route_sync_handler(BRIDGE_ROUTE_CACHE_GET_SYNC, |runtime, args| {
        handle_cache_get(&runtime, &args)
    })?;

    register_bridge_route_sync_handler(BRIDGE_ROUTE_CACHE_SET, |runtime, args| {
        handle_cache_set(&runtime, &args)
    })?;

    register_bridge_route_sync_handler(BRIDGE_ROUTE_CACHE_SET_SYNC, |runtime, args| {
        handle_cache_set(&runtime, &args)
    })?;

    register_bridge_route_sync_handler(BRIDGE_ROUTE_CACHE_SET_IF_ABSENT, |runtime, args| {
        handle_cache_set_if_absent(&runtime, &args)
    })?;

    register_bridge_route_sync_handler(BRIDGE_ROUTE_CACHE_COMPARE_AND_SET, |runtime, args| {
        handle_cache_compare_and_set(&runtime, &args)
    })?;

    register_bridge_route_sync_handler(BRIDGE_ROUTE_CACHE_DELETE, |runtime, args| {
        let key = args
            .first()
            .and_then(Value::as_str)
            .ok_or_else(|| anyhow!("cache.delete 参数无效: 缺少 key"))?;
        let scoped_key = scoped_route_key(&runtime, key);
        let deleted = host_cache_store_cell().remove(&scoped_key).is_some();
        Ok(json!(deleted))
    })?;

    register_bridge_route_async_handler(BRIDGE_ROUTE_RUNTIME_GC, |runtime_name, _| async move {
        let runtime = qjs_runtime(&runtime_name).await?;
        runtime.run_gc().await.map_err(|e| anyhow!(e))?;
        Ok(json!(true))
    })?;

    register_bridge_route_sync_handler(
        BRIDGE_ROUTE_RUNTIME_IS_TASK_GROUP_CANCELLED,
        |runtime_name, args| {
            let task_group_key = args.first().and_then(Value::as_str).unwrap_or_default();
            Ok(json!(is_task_group_cancelled(
                &runtime_name,
                task_group_key
            )))
        },
    )?;

    register_bridge_route_async_handler(
        BRIDGE_ROUTE_SAVE_PLUGIN_CONFIG,
        |runtime, args| async move {
            let handle = crate::db::plugin_config::app_handle()?;
            rquickjs_playground::global_handle()
                .spawn_blocking(move || plugin_config_save_route(handle, &runtime, &args))
                .await
                .map_err(|err| anyhow!("save_plugin_config 任务失败: {err}"))?
        },
    )?;

    register_bridge_route_async_handler(
        BRIDGE_ROUTE_LOAD_PLUGIN_CONFIG,
        |runtime, args| async move {
            let handle = crate::db::plugin_config::app_handle()?;
            rquickjs_playground::global_handle()
                .spawn_blocking(move || plugin_config_load_route(handle, &runtime, &args))
                .await
                .map_err(|err| anyhow!("load_plugin_config 任务失败: {err}"))?
        },
    )?;

    Ok(())
}

fn plugin_config_save_route(handle: i64, runtime: &str, args: &[Value]) -> Result<Value> {
    let key = args
        .first()
        .and_then(Value::as_str)
        .context("save_plugin_config 参数无效: 缺少 key")?;
    let value = args
        .get(1)
        .and_then(Value::as_str)
        .context("save_plugin_config 参数无效: 缺少 value")?;
    crate::db::plugin_config::save_value(handle, runtime, key, value)?;
    Ok(Value::String(
        crate::db::plugin_config::save_response_string(),
    ))
}

fn plugin_config_load_route(handle: i64, runtime: &str, args: &[Value]) -> Result<Value> {
    let key = args
        .first()
        .and_then(Value::as_str)
        .context("load_plugin_config 参数无效: 缺少 key")?;
    let fallback = args
        .get(1)
        .and_then(Value::as_str)
        .context("load_plugin_config 参数无效: 缺少 fallback")?;
    let value = crate::db::plugin_config::load_value(handle, runtime, key, fallback)?;
    Ok(Value::String(
        crate::db::plugin_config::load_response_string(value),
    ))
}

pub fn opencc_convert(text: String, config: String) -> Result<String> {
    opencc_convert_by_config(&text, &config)
}

#[cfg(test)]
mod tests {
    use super::{
        HostCacheEntry, QjsFetchImageResult, QjsFetchImageResultCbor, handle_cache_compare_and_set,
        handle_cache_get, handle_cache_set_if_absent, host_cache_store_cell,
        is_cancelled_error_text, plugin_config_load_route, plugin_config_save_route,
        scoped_route_key,
    };
    use ciborium::de::from_reader;
    use image::{DynamicImage, ImageFormat, RgbaImage};
    use rquickjs_playground::{configure_http_client, current_http_client_config};
    use serde_json::{Value, json};
    use std::collections::HashMap;
    use std::io::{Cursor, Read, Write};
    use std::net::TcpListener;
    use std::thread;
    use std::time::{Duration, Instant};

    use super::{
        QjsRuntimeBuilder, QjsRuntimeBundleBuild, init_rust_functions, qjs_drop_runtime,
        qjs_fetch_image, qjs_task_call, set_bytecode_app_version, set_http_proxy,
    };
    use rquickjs_playground::HttpClientConfig;

    /// 设置代理只能改代理相关字段，不能顺手覆盖 TLS 校验 / 内网策略。
    #[test]
    fn set_http_proxy_preserves_unrelated_config() {
        let _guard = crate::HTTP_CONFIG_TEST_LOCK
            .lock()
            .unwrap_or_else(|e| e.into_inner());
        let previous = current_http_client_config();

        let mut seeded = previous.clone();
        seeded.disable_tls_verify = true;
        seeded.allow_private_network = true;
        configure_http_client(seeded).expect("seed http config");

        set_http_proxy("http://127.0.0.1:7890".to_string()).expect("set http proxy");
        let after = current_http_client_config();
        assert!(after.use_http_proxy);
        assert_eq!(after.http_proxy.as_deref(), Some("http://127.0.0.1:7890"));
        assert!(after.disable_tls_verify, "TLS 校验设置被覆盖了");
        assert!(after.allow_private_network, "内网策略被覆盖了");

        // 空地址等于关闭代理，同样不能动其它字段。
        set_http_proxy(String::new()).expect("clear http proxy");
        let cleared = current_http_client_config();
        assert!(!cleared.use_http_proxy);
        assert!(cleared.http_proxy.is_none());
        assert!(cleared.disable_tls_verify);
        assert!(cleared.allow_private_network);

        configure_http_client(previous).expect("restore http config");
    }

    #[test]
    fn opencc_convert_caches_converters_and_rejects_bad_config() {
        // 非法配置名直接报错，不污染缓存。
        assert!(super::opencc_convert_by_config("test", "bad-config").is_err());
        // 同一配置两次调用结果一致；第二次走缓存。
        let first = super::opencc_convert_by_config("开放中文转换", "tw2sp.json")
            .expect("convert with tw2sp");
        assert!(!first.is_empty());
        let second = super::opencc_convert_by_config("开放中文转换", "tw2sp.json")
            .expect("convert with tw2sp again");
        assert_eq!(first, second);
        assert!(super::OPENCC_CONVERTERS.contains_key("tw2sp.json"));
    }

    #[test]
    fn cancelled_detection_should_not_match_timeout_diagnostics() {
        let msg = "ky request failed: TimeoutError: Request timed out: GET https://example.com | diagnostics: typeof AbortController=function; typeof AbortSignal=function; typeof AbortSignal.any=function";
        assert!(!is_cancelled_error_text(msg));
    }

    #[test]
    fn cancelled_detection_should_match_explicit_cancel() {
        assert!(is_cancelled_error_text("__QJS_RUNTIME_CANCELLED__"));
        assert!(is_cancelled_error_text("request canceled by user"));
        assert!(is_cancelled_error_text(&rquickjs_playground::tr!(
            "task-cancelled-2"
        )));
    }

    #[test]
    fn qjs_fetch_image_result_is_encoded_as_versioned_cbor() {
        let encoded = QjsFetchImageResult {
            bytes: vec![0, 1, 255],
            status_code: Some(404),
            response_body_length: Some(3),
            response_headers: HashMap::new(),
            error: Some("HTTP 404".to_string()),
        }
        .into_cbor()
        .expect("encode CBOR result");

        let decoded: QjsFetchImageResultCbor =
            from_reader(encoded.as_slice()).expect("decode CBOR result");

        assert_eq!(
            decoded,
            QjsFetchImageResultCbor {
                version: 1,
                bytes: vec![0, 1, 255],
                status_code: Some(404),
                response_body_length: Some(3),
                response_headers: HashMap::new(),
                error: Some("HTTP 404".to_string()),
            }
        );
    }

    #[tokio::test(flavor = "multi_thread", worker_threads = 2)]
    // 全局 HTTP 配置必须在整个请求期间保持被改写状态（客户端是调用时按配置建的），
    // 所以这把测试串行锁确实要跨 await 持有。
    #[allow(clippy::await_holding_lock)]
    async fn qjs_fetch_image_should_forward_reqwest_404_to_result() {
        let listener = TcpListener::bind("127.0.0.1:0").expect("bind local HTTP test server");
        listener
            .set_nonblocking(true)
            .expect("configure local HTTP test server");
        let address = listener.local_addr().expect("read local HTTP test address");
        let body = vec![0, 1, 255];
        let expected_body = body.clone();
        let server = thread::spawn(move || {
            let deadline = Instant::now() + Duration::from_secs(10);
            loop {
                match listener.accept() {
                    Ok((mut stream, _)) => {
                        stream
                            .set_nonblocking(false)
                            .expect("configure local HTTP connection");
                        let mut request = Vec::new();
                        let mut chunk = [0_u8; 1024];
                        while !request.windows(4).any(|window| window == b"\r\n\r\n") {
                            let read = stream.read(&mut chunk).expect("read local HTTP request");
                            if read == 0 {
                                return false;
                            }
                            request.extend_from_slice(&chunk[..read]);
                        }
                        let header = format!(
                            "HTTP/1.1 404 Not Found\r\nContent-Length: {}\r\nContent-Type: application/octet-stream\r\nConnection: close\r\n\r\n",
                            expected_body.len()
                        );
                        stream
                            .write_all(header.as_bytes())
                            .expect("write local HTTP test response headers");
                        stream
                            .write_all(&expected_body)
                            .expect("write local HTTP test response body");
                        stream.flush().expect("flush local HTTP test response");
                        return true;
                    }
                    Err(error) if error.kind() == std::io::ErrorKind::WouldBlock => {
                        if Instant::now() >= deadline {
                            return false;
                        }
                        thread::sleep(Duration::from_millis(10));
                    }
                    Err(_) => return false,
                }
            }
        });

        let _config_guard = crate::HTTP_CONFIG_TEST_LOCK
            .lock()
            .unwrap_or_else(|e| e.into_inner());
        let previous_config = current_http_client_config();
        let test_config = HttpClientConfig {
            no_proxy: true,
            use_http_proxy: false,
            use_socks5_proxy: false,
            http_proxy: None,
            socks5_proxy: None,
            disable_tls_verify: previous_config.disable_tls_verify,
            allow_private_network: true,
            doh_enabled: false,
            doh_providers: Vec::new(),
            host_overrides: Default::default(),
            disable_sni: false,
            connect_timeout_ms: 15_000,
            read_timeout_ms: 30_000,
        };
        configure_http_client(test_config.clone()).expect("configure local HTTP test client");

        let bundle = r#"
            module.exports = {
              fetchImageBytes: async ({ url }) => {
                const response = await fetch(url);
                if (!response.ok) {
                  const error = new Error(`Request failed with status code ${response.status}`);
                  error.response = {
                    status: response.status,
                    data: await response.arrayBuffer(),
                  };
                  throw error;
                }
                return response.arrayBuffer();
              },
            };
        "#;
        let runtime_name = format!("test-qjs-fetch-image-404-{}", address.port());
        let result = qjs_fetch_image(
            runtime_name.clone(),
            "test-404".to_string(),
            true,
            Some(bundle.to_string()),
            None,
            "fetchImageBytes".to_string(),
            serde_json::json!({
                "url": format!("http://{address}/not-found"),
            })
            .to_string(),
        )
        .await;

        configure_http_client(previous_config).expect("restore HTTP client configuration");
        assert!(
            qjs_drop_runtime(runtime_name).await.is_ok(),
            "drop test QJS runtime"
        );
        assert!(server.join().expect("join local HTTP test server"));

        let encoded = result.expect("qjs_fetch_image should return CBOR result");
        let decoded: QjsFetchImageResultCbor =
            from_reader(encoded.as_slice()).expect("decode CBOR result");
        assert_eq!(decoded.version, 1);
        assert_eq!(decoded.bytes, vec![0, 1, 255]);
        assert_eq!(decoded.status_code, Some(404));
        assert_eq!(decoded.response_body_length, Some(3));
        assert!(
            decoded
                .error
                .as_deref()
                .is_some_and(|error| error.contains("status code 404"))
        );
    }

    #[tokio::test(flavor = "multi_thread", worker_threads = 2)]
    async fn qjs_crop_image_bridge_route_accepts_binary_input() {
        init_rust_functions().expect("register Rust bridge routes");

        let source = RgbaImage::from_raw(2, 1, vec![255, 0, 0, 255, 0, 255, 0, 255])
            .expect("create test image");
        let mut encoded_source = Cursor::new(Vec::new());
        DynamicImage::ImageRgba8(source)
            .write_to(&mut encoded_source, ImageFormat::Png)
            .expect("encode test image");
        let image_json =
            serde_json::to_string(encoded_source.get_ref()).expect("serialize test image bytes");
        let bundle = format!(
            r#"
                module.exports = {{
                  run: async () => {{
                    const result = await bridge.call(
                      "image.crop_by_regions",
                      new Uint8Array({image_json}),
                      [
                        {{ number: 2, x: 1, y: 0, width: 1, height: 1 }},
                        {{ number: 1, x: 0, y: 0, width: 1, height: 1 }},
                      ],
                    );
                    const data = result[0].imgData;
                    return {{
                      count: result.length,
                      numbers: result.map((item) => item.number),
                      isByteArray: Array.isArray(data),
                      isWebp: data[0] === 82 && data[1] === 73 && data[2] === 70 && data[3] === 70
                        && data[8] === 87 && data[9] === 69 && data[10] === 66 && data[11] === 80,
                    }};
                  }},
                }};
            "#
        );
        let runtime_name = format!("test-qjs-crop-image-{}", std::process::id());
        let result = qjs_task_call(
            runtime_name.clone(),
            "test-crop-image".to_string(),
            true,
            Some(bundle),
            None,
            "run".to_string(),
            "[]".to_string(),
        )
        .await;
        qjs_drop_runtime(runtime_name)
            .await
            .expect("drop test QJS runtime");

        let output = result.expect("call crop image bridge route");
        let parsed: Value = serde_json::from_slice(&output).expect("parse route result");
        assert_eq!(parsed["count"], 2);
        assert_eq!(parsed["numbers"], json!([2, 1]));
        assert_eq!(parsed["isByteArray"], true);
        assert_eq!(parsed["isWebp"], true);
    }

    #[tokio::test(flavor = "multi_thread", worker_threads = 2)]
    async fn bytecode_only_bundle_runs_without_source() {
        let runtime_name = format!("test-qjs-bytecode-only-{}", std::process::id());
        let app_version = "test-bytecode-only-app";
        set_bytecode_app_version(app_version.to_string());
        let source = "module.exports = { run: () => ({ ok: true }) };";
        let blob =
            rquickjs_playground::bytecode::compile_bundle(&runtime_name, source, app_version)
                .await
                .expect("compile bundle bytecode");

        let install = QjsRuntimeBuilder::new(&runtime_name)
            .with_bundle(QjsRuntimeBundleBuild {
                bundle_name: runtime_name.clone(),
                bundle_js: String::new(),
                bytecode: Some(blob),
            })
            .build()
            .await
            .expect("build runtime from bytecode only");
        assert!(install.used_bytecode);

        let output = qjs_task_call(
            runtime_name.clone(),
            "test-bytecode-only".to_string(),
            false,
            None,
            None,
            "run".to_string(),
            "[]".to_string(),
        )
        .await;
        qjs_drop_runtime(runtime_name)
            .await
            .expect("drop bytecode-only runtime");
        let parsed: Value = serde_json::from_slice(&output.expect("call")).expect("parse result");
        assert_eq!(parsed["ok"], true);
    }

    #[tokio::test(flavor = "multi_thread", worker_threads = 2)]
    async fn failed_bundle_replacement_keeps_previous_bundle_registered() {
        let runtime_name = format!("test-qjs-replace-keeps-old-{}", std::process::id());
        let bundle_name = format!("{runtime_name}-bundle");
        QjsRuntimeBuilder::new(runtime_name.clone())
            .bundle(
                bundle_name.clone(),
                "module.exports = { run: () => ({ version: 1 }) };",
            )
            .build()
            .await
            .expect("install first bundle");

        let call = || {
            qjs_task_call(
                runtime_name.clone(),
                "test-replace-keeps-old".to_string(),
                false,
                None,
                None,
                "run".to_string(),
                "[]".to_string(),
            )
        };

        let first: Value =
            serde_json::from_slice(&call().await.expect("call first bundle")).expect("parse");
        assert_eq!(first["version"], json!(1));

        // 新 bundle 顶层直接抛错：安装失败。替换实现必须先装新的再 unload 旧的，
        // 否则旧 bundle 会被提前摘掉，同 runtime 上并发的调用就会报
        // "bundle not found"（首页/云收藏同时做首次初始化时触发）。
        let failed = QjsRuntimeBuilder::new(runtime_name.clone())
            .bundle(bundle_name, "throw new Error('bundle load failed');")
            .build()
            .await;
        assert!(failed.is_err(), "throwing bundle should fail to install");

        let again: Value = serde_json::from_slice(
            &call()
                .await
                .expect("previous bundle must stay callable after failed replace"),
        )
        .expect("parse");
        assert_eq!(again["version"], json!(1));

        qjs_drop_runtime(runtime_name)
            .await
            .expect("drop test QJS runtime");
    }

    #[tokio::test(flavor = "multi_thread", worker_threads = 2)]
    async fn bundle_replacement_switches_calls_to_new_source() {
        let runtime_name = format!("test-qjs-replace-success-{}", std::process::id());
        let bundle_name = format!("{runtime_name}-bundle");
        QjsRuntimeBuilder::new(runtime_name.clone())
            .bundle(
                bundle_name.clone(),
                "module.exports = { run: () => ({ version: 1 }) };",
            )
            .build()
            .await
            .expect("install first bundle");

        QjsRuntimeBuilder::new(runtime_name.clone())
            .bundle(
                bundle_name.clone(),
                "module.exports = { run: () => ({ version: 2 }) };",
            )
            .build()
            .await
            .expect("replace bundle");

        let output = qjs_task_call(
            runtime_name.clone(),
            "test-replace-success".to_string(),
            false,
            None,
            None,
            "run".to_string(),
            "[]".to_string(),
        )
        .await
        .expect("call replaced bundle");
        let parsed: Value = serde_json::from_slice(&output).expect("parse");
        assert_eq!(parsed["version"], json!(2));

        // 同名替换后当前 bundle 仍是这个名字，不能因为跳过 unload 留下旧名。
        let raw = super::qjs_current_bundle(runtime_name.clone())
            .await
            .expect("read current bundle");
        let current: Option<String> = serde_json::from_str(&raw).expect("parse current bundle");
        assert_eq!(current.as_deref(), Some(bundle_name.as_str()));

        qjs_drop_runtime(runtime_name)
            .await
            .expect("drop test QJS runtime");
    }

    #[test]
    fn cache_get_should_ignore_expiration_when_gc_is_disabled() {
        let runtime = "test-runtime-cache-get-expired";
        let key = "expired-key";
        let scoped_key = scoped_route_key(runtime, key);
        let cache = host_cache_store_cell();
        cache.remove(&scoped_key);
        cache.insert(
            scoped_key.clone(),
            HostCacheEntry {
                value: json!("stale"),
                expires_at: Instant::now() - Duration::from_secs(1),
            },
        );

        let out = handle_cache_get(runtime, &[json!(key), json!("fallback")]).unwrap();

        assert_eq!(out, json!("stale"));
        assert!(cache.get(&scoped_key).is_some());
    }

    #[test]
    fn cache_set_if_absent_should_not_overwrite_expired_entry_without_gc() {
        let runtime = "test-runtime-cache-set-if-absent";
        let key = "set-if-absent-key";
        let scoped_key = scoped_route_key(runtime, key);
        let cache = host_cache_store_cell();
        cache.remove(&scoped_key);
        cache.insert(
            scoped_key.clone(),
            HostCacheEntry {
                value: json!("stale"),
                expires_at: Instant::now() - Duration::from_secs(1),
            },
        );

        let updated = handle_cache_set_if_absent(runtime, &[json!(key), json!("fresh")]).unwrap();

        assert_eq!(updated, json!(false));
        assert_eq!(
            cache.get(&scoped_key).map(|entry| entry.clone().value),
            Some(json!("stale"))
        );
    }

    #[test]
    fn plugin_config_routes_return_json_strings_for_legacy_plugins() {
        let dir = std::env::temp_dir().join("breeze_qjs_plugin_config_route_tests");
        std::fs::create_dir_all(&dir).unwrap();
        let path = dir.join(format!("route_{}.sqlite3", std::process::id()));
        let _ = std::fs::remove_file(&path);
        let handle = crate::db::sql::open(path.to_str().unwrap()).unwrap();
        crate::db::sql::get(handle)
            .unwrap()
            .execute_script(
                r#"CREATE TABLE "PluginConfig" (
                    "id" INTEGER PRIMARY KEY AUTOINCREMENT,
                    "name" TEXT NOT NULL DEFAULT '',
                    "config" TEXT NOT NULL DEFAULT ''
                )"#,
            )
            .unwrap();

        // 旧 Dart bridge 返回的是 JSON 字符串，JM 插件只做 JSON.parse(String(r))，
        // 因此这里必须保持 Value::String 而不是对象。
        let saved = plugin_config_save_route(handle, "rt", &[json!("k"), json!(r#"{"v":1}"#)])
            .expect("save route");
        let Value::String(saved_text) = saved else {
            panic!("save route must return a JSON string");
        };
        assert_eq!(saved_text, r#"{"ok":true}"#);

        let loaded = plugin_config_load_route(handle, "rt", &[json!("k"), json!("null")])
            .expect("load route");
        let Value::String(loaded_text) = loaded else {
            panic!("load route must return a JSON string");
        };
        assert_eq!(loaded_text, r#"{"ok":true,"value":{"v":1}}"#);
        assert_eq!(
            plugin_config_load_route(handle, "rt", &[json!("missing"), json!("7")]).unwrap(),
            Value::String(r#"{"ok":true,"value":7}"#.to_string())
        );

        crate::db::sql::close(handle).unwrap();
        let _ = std::fs::remove_file(path);
    }

    #[test]
    fn cache_compare_and_set_should_allow_expired_entry_without_gc() {
        let runtime = "test-runtime-cache-compare-and-set";
        let key = "compare-and-set-key";
        let scoped_key = scoped_route_key(runtime, key);
        let cache = host_cache_store_cell();
        cache.remove(&scoped_key);
        cache.insert(
            scoped_key.clone(),
            HostCacheEntry {
                value: json!("stale"),
                expires_at: Instant::now() - Duration::from_secs(1),
            },
        );

        let updated =
            handle_cache_compare_and_set(runtime, &[json!(key), json!("stale"), json!("fresh")])
                .unwrap();

        assert_eq!(updated, json!(true));
        assert_eq!(
            cache.get(&scoped_key).map(|entry| entry.clone().value),
            Some(json!("fresh"))
        );
    }
}
