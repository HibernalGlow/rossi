use anyhow::Result;
use flutter_rust_bridge::{DartFnFuture, frb};

pub use crate::qjs::{QjsBundleInstallResult, QjsCancelTasksByGroupResult, QjsRuntimeBuildRequest};

/// 插件调用结果：`source` 由宿主写入（本次调用的插件 id），
/// `bytes` 是插件返回值原文，宿主不再信任插件返回里的 source 字段。
#[frb]
#[derive(Clone, Debug)]
pub struct QjsCallResult {
    pub source: String,
    pub bytes: Vec<u8>,
}

/// 插件调用失败：Rust 顶层捕获原始错误并带上本次调用的插件 id。
/// Dart 直接读取 `source` / `message`，不再解析 AnyhowException 文本。
#[frb]
#[derive(Clone, Debug)]
pub struct QjsCallFailure {
    pub source: String,
    pub message: String,
}

#[frb]
pub async fn qjs_replace_bundle(
    runtime_name: String,
    bundle_name: String,
    bundle_js: String,
    bundle_bytecode: Option<Vec<u8>>,
) -> Result<QjsBundleInstallResult> {
    crate::qjs::qjs_replace_bundle(runtime_name, bundle_name, bundle_js, bundle_bytecode)
        .await
        .map(Into::into)
}

/// 当前引擎的字节码格式版本（quickjs `BC_VERSION`）。
///
/// 用于给落盘字节码命名：版本变化时旧缓存自然不再命中，也便于清理。
#[frb(sync)]
pub fn qjs_bytecode_version() -> u32 {
    rquickjs_playground::bytecode::engine_bytecode_version()
}

/// 设置字节码缓存使用的应用版本号（应用升级后旧字节码作废）。
#[frb(sync)]
pub fn qjs_set_bytecode_app_version(version: String) {
    crate::qjs::set_bytecode_app_version(version);
}

/// 把插件源码编译成可落盘字节码（不执行）。失败时返回错误，调用方按源码运行。
#[frb]
pub async fn qjs_compile_bundle_bytecode(bundle_name: String, source: String) -> Result<Vec<u8>> {
    crate::qjs::qjs_compile_bundle_bytecode(bundle_name, source).await
}

/// 统一执行入口:调用插件 bundle 里的函数,返回原始字节。
///
/// `is_once=true` 用 `bundle_js`/`bundle_url` 走一次性 debug 池(不常驻);
/// `false` 走常驻运行时里已加载的当前 bundle。
/// 返回值为字节数组:JS 返回 `Uint8Array`/`ArrayBuffer` 时为真实字节,
/// 否则为 JSON 序列化后的 UTF-8 字节,由调用方自行转换。
/// 通过 FRB 按普通 `Uint8List` 传递，避免跨 FFI 共享 Rust 堆内存。
#[frb]
pub async fn qjs_task_call(
    runtime_name: String,
    source: String,
    task_group_key: String,
    is_once: bool,
    bundle_js: Option<String>,
    bundle_url: Option<String>,
    fn_path: String,
    args_json: String,
) -> std::result::Result<QjsCallResult, QjsCallFailure> {
    let (args_json, network_profile) = take_site_network_profile(args_json);
    rquickjs_playground::configure_runtime_site_network_profile(
        &runtime_name,
        network_profile,
    );
    let result = crate::qjs::qjs_task_call(
        runtime_name.clone(),
        task_group_key,
        is_once,
        bundle_js,
        bundle_url,
        fn_path,
        args_json.clone(),
    )
    .await;
    match result {
        Ok(bytes) => Ok(QjsCallResult { source, bytes }),
        Err(error) => Err(QjsCallFailure {
            source,
            message: error.to_string(),
        }),
    }
}

fn take_site_network_profile(args_json: String) -> (String, Option<serde_json::Value>) {
    let Ok(mut args) = serde_json::from_str::<serde_json::Value>(&args_json) else {
        return (args_json, None);
    };
    let profile = args
        .as_object_mut()
        .and_then(|object| object.remove("__ptiloSiteNetworkProfile"));
    let clean_args = serde_json::to_string(&args).unwrap_or(args_json);
    (clean_args, profile.filter(|value| !value.is_null()))
}

/// 调用插件图片函数，并以 CBOR 返回 Rust reqwest 采集的 HTTP 结果信息。
#[frb]
pub async fn qjs_fetch_image(
    runtime_name: String,
    source: String,
    task_group_key: String,
    is_once: bool,
    bundle_js: Option<String>,
    bundle_url: Option<String>,
    fn_path: String,
    args_json: String,
) -> std::result::Result<QjsCallResult, QjsCallFailure> {
    let result = crate::qjs::qjs_fetch_image(
        runtime_name,
        task_group_key,
        is_once,
        bundle_js,
        bundle_url,
        fn_path,
        args_json,
    )
    .await;
    match result {
        Ok(bytes) => Ok(QjsCallResult { source, bytes }),
        Err(error) => Err(QjsCallFailure {
            source,
            message: error.to_string(),
        }),
    }
}

#[frb]
pub async fn qjs_clear_bundle(runtime_name: String) -> Result<bool> {
    crate::qjs::qjs_clear_bundle(runtime_name).await
}

#[frb]
pub async fn qjs_current_bundle(runtime_name: String) -> Result<String> {
    crate::qjs::qjs_current_bundle(runtime_name).await
}

#[frb]
pub async fn qjs_drop_runtime(runtime_name: String) -> Result<bool> {
    crate::qjs::qjs_drop_runtime(runtime_name).await
}

#[frb]
pub async fn qjs_cancel_tasks_by_group(
    runtime_name: String,
    task_group_key: String,
) -> Result<QjsCancelTasksByGroupResult> {
    crate::qjs::qjs_cancel_tasks_by_group(runtime_name, task_group_key)
        .await
        .map(Into::into)
}

#[frb]
pub async fn qjs_debug_snapshot(runtime_name: String) -> Result<String> {
    crate::qjs::qjs_debug_snapshot(runtime_name).await
}

#[frb(sync)]
pub fn set_http_proxy(proxy: String) -> Result<()> {
    crate::qjs::set_http_proxy(proxy)
}

#[frb(sync)]
pub fn set_socks5_proxy(proxy: String) -> Result<()> {
    crate::qjs::set_socks5_proxy(proxy)
}

#[frb(sync)]
pub fn set_doh_config(enabled: bool, providers: Vec<String>) -> Result<()> {
    crate::qjs::set_doh_config(enabled, providers)
}

#[frb(sync)]
pub fn set_tls_verify_enabled(enabled: bool) -> Result<()> {
    crate::qjs::set_tls_verify_enabled(enabled)
}

/// 设置是否允许访问内网 / 保留地址段（默认允许）。
#[frb(sync)]
pub fn set_allow_private_network(enabled: bool) -> Result<()> {
    crate::qjs::set_allow_private_network(enabled)
}

#[frb(sync)]
pub fn is_allow_private_network() -> bool {
    crate::qjs::is_allow_private_network()
}

#[frb(sync)]
pub fn set_http_requests_blocked(blocked: bool) -> Result<()> {
    crate::qjs::set_http_requests_blocked(blocked)
}

#[frb(sync)]
/// 设置 QuickJS 运行时错误消息语言（BCP-47 locale），默认 zh-CN
/// Set the QuickJS runtime error-message language (BCP-47 locale), defaults to zh-CN.
pub fn set_qjs_error_message_language(lang: String) -> Result<()> {
    rquickjs_playground::i18n::set_locale(&lang)
        .map_err(|e| anyhow::anyhow!("failed to set QJS locale: {e}"))?;
    Ok(())
}

#[frb(sync)]
pub fn is_tls_verify_enabled() -> Result<bool> {
    Ok(crate::qjs::is_tls_verify_enabled())
}

#[frb(sync)]
pub fn set_qjs_error_stack_enabled(enabled: bool) -> Result<()> {
    crate::qjs::set_qjs_error_stack_enabled(enabled)
}

#[frb(sync)]
pub fn configure_bridge_runtime(
    allowed_route_prefixes: Vec<String>,
    max_args_json_bytes: u64,
    max_return_binary_bytes: u64,
) -> Result<()> {
    crate::qjs::configure_bridge_runtime(
        allowed_route_prefixes,
        max_args_json_bytes,
        max_return_binary_bytes,
    )
}

#[frb(sync)]
pub fn set_host_cache_gc_enabled(enabled: bool) -> Result<()> {
    crate::qjs::set_host_cache_gc_enabled(enabled);
    Ok(())
}

#[frb(sync)]
pub fn is_host_cache_gc_enabled() -> Result<bool> {
    Ok(crate::qjs::is_host_cache_gc_enabled())
}

#[frb(sync)]
pub fn set_log_http_forward(url: String) -> Result<()> {
    crate::qjs::set_log_http_forward(url)
}

#[frb(sync)]
pub fn get_js_bundle(name: String) -> Result<String> {
    crate::qjs::get_js_bundle(name)
}

#[frb]
pub async fn is_qjs_runtime_initialized(name: String) -> Result<bool> {
    crate::qjs::is_qjs_runtime_initialized(name).await
}

#[frb]
pub async fn build_qjs_runtime(request: QjsRuntimeBuildRequest) -> Result<QjsBundleInstallResult> {
    crate::qjs::build_qjs_runtime(request.into())
        .await
        .map(Into::into)
}

#[frb(sync)]
// 使用这个办法注册的都应该返回string，而不是一个类型
pub fn register_function(
    function_name: String,
    dart_callback: impl Fn(String) -> DartFnFuture<String> + Send + Sync + 'static,
) -> Result<()> {
    crate::qjs::register_function(function_name, dart_callback)
}

#[frb(sync)]
pub fn opencc_convert(text: String, config: String) -> Result<String> {
    crate::qjs::opencc_convert(text, config)
}
