use base64::Engine as _;
use rquickjs::qjs;
use rquickjs::{AsyncContext, AsyncRuntime, Ctx, Function, Value as JsValue, function::Func};
use serde::de::DeserializeOwned;
use serde_json::Value;
use std::collections::{HashMap, VecDeque};
use std::future::IntoFuture;
use std::hash::{DefaultHasher, Hash, Hasher};
use std::marker::PhantomData;
use std::sync::atomic::{AtomicBool, AtomicU64, Ordering};
use std::sync::{Arc, Mutex, OnceLock};
use std::thread;
use tokio::sync::mpsc as tokio_mpsc;
use tokio::sync::oneshot;

use crate::web_runtime::{
    HttpClientConfig, WebRuntimeOptions, install_host_bindings, native_buffer_take_raw,
    polyfill_script, timer_drop_evented, timer_start_kind_evented,
};

/// bundle 分发层：每个上下文求值一次，之后由 Rust 侧按需直接调用。
///
/// 装载 / 卸载 / 列表 / 调用都走这里，宿主不再为每次操作拼 JS 源码：
/// 参数以 JS 值传入，1~2MB 的插件源码因此不必转义进源码字符串，也不必
/// 每次 `ctx.eval` 一段模板。入口函数统一返回
/// `{"ok":true,"data":...}` 或
/// `{"ok":false,error,stack,debug_scope,httpStatusCode,httpResponseBodyLength}`。
const BUNDLE_DISPATCHER_JS: &str = r#"(() => {
  if (typeof globalThis.__host_bundle_load_source === "function") {
    return;
  }

  const REGISTRY_KEY = "__host_bundle_registry";

  const ensureRegistry = () => {
    let registry = globalThis[REGISTRY_KEY];
    if (!(registry instanceof Map)) {
      registry = new Map();
      globalThis[REGISTRY_KEY] = registry;
    }
    return registry;
  };

  const normalizeApi = (api) => {
    let out = api;
    if (out && typeof out === "object" && out.default !== undefined) {
      out = out.default;
    }
    if (!out || (typeof out !== "object" && typeof out !== "function")) {
      throw new TypeError("bundle must export object or function");
    }
    return out;
  };

  const isSafeKey = (k) => k !== "__proto__" && k !== "prototype" && k !== "constructor";
  const sanitizeSourceName = (name) => String(name || "bundle")
    .replace(/[^a-zA-Z0-9._-]/g, "_")
    .slice(0, 120);
  const appendSourceUrl = (source, logicalName) =>
    `${String(source || "")}\n//# sourceURL=${sanitizeSourceName(logicalName)}.cjs`;
  const attachHttpResponseMetadata = (target, source) => {
    const response = source?.response;
    const statusCode = Number(
      source?.__breezeHttpStatusCode ?? source?.status ?? response?.status,
    );
    const bodyLength = Number(
      source?.__breezeHttpResponseBodyLength ??
        response?.data?.byteLength ??
        response?.data?.length,
    );
    if (Number.isInteger(statusCode) && statusCode >= 0 && statusCode <= 999) {
      target.__breezeHttpStatusCode = statusCode;
    }
    if (Number.isFinite(bodyLength) && bodyLength >= 0) {
      target.__breezeHttpResponseBodyLength = Math.floor(bodyLength);
    }
    return target;
  };
  const withInvokeContextError = (err, ctx) => {
    const scope = `bundle:${ctx?.name || "?"} fn:${ctx?.fnPath || "?"} args:${ctx?.args || "[]"} source:${ctx?.sourceName || "?"}`;

    if (err instanceof Error) {
      attachHttpResponseMetadata(err, err);
      err.__bundle_scope = scope;
      return err;
    }

    const base = Error.isError(err) ? err.message : String(err || "执行失败");
    const enriched = new Error(base);
    if (typeof Error.captureStackTrace === "function") {
      Error.captureStackTrace(enriched, withInvokeContextError);
    }
    attachHttpResponseMetadata(enriched, err);
    enriched.__bundle_scope = scope;
    return enriched;
  };

  const safeTypeOf = (value) => {
    if (value === null) return "null";
    if (Array.isArray(value)) return "array";
    return typeof value;
  };
  const ownKeysPreview = (obj, max = 24) => {
    if (!obj || (typeof obj !== "object" && typeof obj !== "function")) return [];
    try {
      return Object.keys(obj).slice(0, max);
    } catch (_err) {
      return [];
    }
  };
  const resolveCallable = (api, fnPath) => {
    const parts = String(fnPath).split(".").filter(Boolean);
    if (parts.length === 0) {
      throw new TypeError("function path is empty");
    }

    let owner = api;
    for (let i = 0; i < parts.length - 1; i++) {
      const key = parts[i];
      if (!isSafeKey(key)) throw new TypeError(`unsafe path segment: ${key}`);
      owner = owner?.[key];
      if (owner === undefined || owner === null) {
        throw new Error(
          `function path not found: ${fnPath}; missing segment=${key}; rootType=${safeTypeOf(api)}; rootKeys=${JSON.stringify(ownKeysPreview(api))}`
        );
      }
    }

    const leaf = parts[parts.length - 1];
    if (!isSafeKey(leaf)) throw new TypeError(`unsafe path segment: ${leaf}`);
    const fn = owner?.[leaf];
    if (typeof fn !== "function") {
      throw new TypeError(
        `target is not function: ${fnPath}; targetType=${safeTypeOf(fn)}; ownerType=${safeTypeOf(owner)}; ownerKeys=${JSON.stringify(ownKeysPreview(owner))}; rootKeys=${JSON.stringify(ownKeysPreview(api))}`
      );
    }

    return { owner, fn };
  };

  const getHttpResponseMetadata = (value) => {
    const buffer = value instanceof ArrayBuffer ? value : value?.buffer;
    if (!(buffer instanceof ArrayBuffer)) return null;
    const statusCode = Number(buffer.__breezeHttpStatus);
    const bodyLength = Number(buffer.__breezeHttpBodyLength);
    const headers = buffer.__breezeHttpHeaders || "[]";
    if (!Number.isInteger(statusCode) || statusCode < 0 || statusCode > 999) return null;
    return [
      statusCode,
      Number.isFinite(bodyLength) && bodyLength >= 0 ? Math.floor(bodyLength) : 0,
      headers,
    ];
  };

  // 二进制返回值（TypedArray / ArrayBuffer）转成 native buffer 句柄随 metadata
  // 一起回宿主，其它值原样返回。
  const encodeHostData = (value) => {
    if (
      (
        typeof globalThis.__native_buffer_put_raw_with_http_response === "function"
        ||
        typeof globalThis.__native_buffer_put_raw === "function"
        || typeof globalThis.__native_buffer_put === "function"
      )
      && (
        value instanceof Uint8Array
        || value instanceof ArrayBuffer
        || ArrayBuffer.isView(value)
      )
    ) {
      let bytes;
      if (value instanceof Uint8Array) bytes = value;
      else if (value instanceof ArrayBuffer) bytes = new Uint8Array(value);
      else bytes = new Uint8Array(value.buffer, value.byteOffset, value.byteLength);
      const httpResponse = getHttpResponseMetadata(value);
      let id;
      if (
        httpResponse &&
        typeof globalThis.__native_buffer_put_raw_with_http_response === "function"
      ) {
        try {
          id = globalThis.__native_buffer_put_raw_with_http_response(
            bytes,
            httpResponse[0],
            httpResponse[1],
            httpResponse[2],
          );
        } catch (_err) {}
      }
      if (typeof globalThis.__native_buffer_put_binary === "function") {
        try {
          if (id === undefined || id === null) {
            id = globalThis.__native_buffer_put_binary(bytes);
          }
        } catch (_err) {}
      }
      // put_raw 现接受 TypedArray，直接传 bytes（一次 memcpy），不再 Array.from。
      if ((id === undefined || id === null) && typeof globalThis.__native_buffer_put_raw === "function") {
        try {
          id = globalThis.__native_buffer_put_raw(bytes);
        } catch (_err) {}
      }
      if ((id === undefined || id === null) && typeof globalThis.__native_buffer_put === "function") {
        const raw = globalThis.__native_buffer_put(JSON.stringify(Array.from(bytes)));
        const payload = JSON.parse(raw);
        if (!payload || payload.ok !== true) {
          throw new Error(payload && payload.error ? String(payload.error) : "native put failed");
        }
        id = payload.id;
      }
      if (id === undefined || id === null) {
        throw new Error("native binary bridge unavailable");
      }
      return {
        __hostReturnKind: "bytes",
        nativeBufferId: id,
        tag: Object.prototype.toString.call(value),
        ctor: value && value.constructor ? String(value.constructor.name || "") : "",
        byteLength: Number(bytes.byteLength || 0),
        httpStatusCode: httpResponse ? httpResponse[0] : null,
        httpResponseBodyLength: httpResponse ? httpResponse[1] : null,
        httpResponseHeaders: httpResponse ? httpResponse[2] : null,
      };
    }
    return value;
  };

  // 统一错误序列化：宿主只认这一份字段集合，不再由每个模板各拼一次。
  const serializeError = (err) => {
    const base = Error.isError(err) ? err.message : String(err || "执行失败");
    const stack = Error.isError(err) ? (err.stack || "") : "";
    const debugScope = Error.isError(err) ? (err.__bundle_scope || "") : "";
    const httpStatusCode = Error.isError(err)
      ? Number(err.__breezeHttpStatusCode ?? err.status ?? err.response?.status)
      : NaN;
    const responseData = Error.isError(err) ? err.response?.data : null;
    const response = Error.isError(err) ? err.response : null;
    const httpResponseBodyLength = Error.isError(err)
      ? Number(err.__breezeHttpResponseBodyLength ?? responseData?.byteLength)
      : NaN;
    let responseHeaders = null;
    try {
      if (response?.headers && typeof response.headers.entries === "function") {
        responseHeaders = Array.from(response.headers.entries());
      } else if (response?.headers && typeof response.headers === "object") {
        responseHeaders = Object.entries(response.headers).map(([name, value]) => [name, String(value)]);
      }
    } catch (_err) {}
    let encodedResponseData = null;
    try {
      if (responseData !== null && responseData !== undefined) {
        encodedResponseData = encodeHostData(responseData);
      }
    } catch (_err) {}
    return {
      ok: false,
      error: base,
      stack,
      debug_scope: debugScope,
      httpStatusCode: Number.isInteger(httpStatusCode) ? httpStatusCode : null,
      httpResponseBodyLength: Number.isFinite(httpResponseBodyLength)
        ? Math.floor(httpResponseBodyLength)
        : null,
      responseHeaders,
      responseData: encodedResponseData,
    };
  };

  const runSync = (work) => {
    try {
      return JSON.stringify({ ok: true, data: encodeHostData(work()) });
    } catch (err) {
      return JSON.stringify(serializeError(err));
    }
  };

  const runAsync = async (work) => {
    try {
      return JSON.stringify({ ok: true, data: encodeHostData(await work()) });
    } catch (err) {
      return JSON.stringify(serializeError(err));
    }
  };

  const registerApi = (name, api) => {
    ensureRegistry().set(String(name), normalizeApi(api));
  };
  // 与 `new Function("module", "exports", "require", source)` 完全一致的调用
  // 约定：执行包装函数，注册 module.exports。
  const loadModule = (name, runner) => {
    const module = { exports: {} };
    const requireFn = typeof require === "function" ? require.bind(globalThis) : undefined;
    runner(module, module.exports, requireFn);
    registerApi(name, module.exports);
  };

  const loadSource = (name, source) => {
    const runner = new Function("module", "exports", "require", appendSourceUrl(source, name));
    loadModule(name, runner);
    return null;
  };
  const loadBytecode = (name, wrapper) => {
    if (typeof wrapper !== "function") {
      throw new Error("bytecode entry is not a function");
    }
    loadModule(name, wrapper);
    return null;
  };
  const unloadBundle = (name) => ensureRegistry().delete(String(name));
  const listBundles = () => Array.from(ensureRegistry().keys()).map((v) => String(v));
  const parseArgs = (argsJson) => {
    const parsed = JSON.parse(String(argsJson ?? "[]"));
    return Array.isArray(parsed) ? parsed : [];
  };
  const requireBundle = (name) => {
    const api = ensureRegistry().get(String(name));
    if (!api) {
      throw new Error(`bundle not found: ${name}`);
    }
    return api;
  };
  // 调用失败时补上 bundle / 函数路径 / 参数 / 脚本名，供宿主格式化诊断。
  const invokeCallable = async (api, fnPath, args, scope) => {
    try {
      const { owner, fn } = resolveCallable(api, fnPath);
      return await fn.apply(owner, args);
    } catch (err) {
      throw withInvokeContextError(err, scope);
    }
  };

  const invoke = async (name, fnPath, argsJson) => {
    const api = requireBundle(name);
    const args = parseArgs(argsJson);
    return invokeCallable(api, fnPath, args, {
      name,
      fnPath,
      args: JSON.stringify(args),
      sourceName: `${sanitizeSourceName(name)}.cjs`,
    });
  };

  // `source` 为空表示槽位里已加载同一份源码，直接复用。
  const invokeOnceLoaded = async (name, fnPath, argsJson, source, debugName, sourceName) => {
    if (source !== undefined && source !== null) {
      loadSource(name, source);
    }
    const api = requireBundle(name);
    const args = parseArgs(argsJson);
    return invokeCallable(api, fnPath, args, {
      name: debugName,
      fnPath,
      args: JSON.stringify(args),
      sourceName,
    });
  };

  const expose = (name, fn) => {
    Object.defineProperty(globalThis, name, {
      value: fn,
      enumerable: false,
      configurable: true,
      writable: true,
    });
  };

  expose("__host_bundle_load_source", (name, source) => runSync(() => loadSource(name, source)));
  expose("__host_bundle_load_bytecode", (name, wrapper) =>
    runSync(() => loadBytecode(name, wrapper)));
  expose("__host_bundle_unload", (name) => runSync(() => unloadBundle(name)));
  expose("__host_bundle_list", () => runSync(() => listBundles()));
  expose("__host_bundle_call", (name, fnPath, argsJson) =>
    runAsync(() => invoke(name, fnPath, argsJson)));
  expose("__host_bundle_call_once", (name, fnPath, argsJson, source, debugName, sourceName) =>
    runAsync(() => invokeOnceLoaded(name, fnPath, argsJson, source, debugName, sourceName)));
})()"#;

/// 通用脚本路径下字节码包装函数暴露给脚本的全局名。
const BYTECODE_WRAPPER_GLOBAL: &str = "__breeze_bytecode_wrapper";
/// 一次性调用的调试作用域名与脚本名，会原样出现在错误诊断里。
const ONCE_DEBUG_NAME: &str = "__once__";
const ONCE_SOURCE_NAME: &str = "__bundle_once__.cjs";

const MAX_BUNDLE_CALL_ONCE_CONTEXTS: usize = 10;

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
enum ContextRoute {
    Primary,
    Once(usize),
}

struct ContextSlot {
    context: AsyncContext,
    busy_task_id: Option<u64>,
    last_bundle_source_hash: Option<u64>,
    last_bundle_name: Option<String>,
}

struct PendingOnceSubmission {
    id: u64,
    submission: OnceTaskSubmission,
}

struct OnceTaskSubmission {
    source: String,
    source_hash: u64,
    fn_path: String,
    args_json: String,
}

pub struct HostRuntime {
    runtime: AsyncRuntime,
    context: AsyncContext,
    once_contexts: Vec<ContextSlot>,
    pending_once_submissions: VecDeque<PendingOnceSubmission>,
    worker_signal_tx: Option<tokio_mpsc::UnboundedSender<WorkerSignal>>,
    cache_scope_id: String,
    options: WebRuntimeOptions,
}

#[derive(Debug, Clone)]
pub struct RuntimeTaskStats {
    pub pending: usize,
    pub running: usize,
    pub done: usize,
    pub dropped: usize,
}

pub struct AsyncHostRuntime {
    runtime_id: u64,
    cache_scope_id: String,
    options: WebRuntimeOptions,
    tx: tokio_mpsc::UnboundedSender<WorkerSignal>,
    tokio_handle: tokio::runtime::Handle,
    states: Arc<Mutex<HashMap<u64, TaskState>>>,
    waiters: Arc<Mutex<HashMap<u64, oneshot::Sender<Result<String, String>>>>>,
    next_id: AtomicU64,
    bundle_names: Mutex<Vec<String>>,
}

pub struct AsyncHostRuntimeBuilder {
    cache_scope_id: String,
    options: WebRuntimeOptions,
    /// 是否跟随全局 HTTP 配置（代理 / 内网策略等）。
    ///
    /// `false`（默认）：创建时快照一份并钉住，之后全局变更不影响该 runtime。
    /// `true`：不钉住，`configure_http_client` 之后能直接看到新配置，
    /// 用户改代理 / 改内网策略不需要重建 runtime。
    follow_global_http_config: bool,
    /// 显式指定该 runtime 使用的 HTTP 配置，优先级最高。
    ///
    /// 主要给测试用：测试需要访问本地服务，但不应该为了这一点去改全局配置
    /// （会让并行用例互相干扰）。
    http_config_override: Option<HttpClientConfig>,
}

impl AsyncHostRuntimeBuilder {
    pub fn new(cache_scope_id: impl Into<String>) -> Self {
        Self {
            cache_scope_id: cache_scope_id.into(),
            options: WebRuntimeOptions::default(),
            follow_global_http_config: false,
            http_config_override: None,
        }
    }

    pub fn with_options(mut self, options: WebRuntimeOptions) -> Self {
        self.options = options;
        self
    }

    pub fn filesystem(mut self, enabled: bool) -> Self {
        self.options.fs = enabled;
        self
    }

    /// 让该 runtime 跟随全局 HTTP 配置，而不是创建时快照一份。
    pub fn follow_global_http_config(mut self, follow: bool) -> Self {
        self.follow_global_http_config = follow;
        self
    }

    /// 显式指定该 runtime 的 HTTP 配置，不修改全局配置。
    pub fn http_config_override(mut self, config: Option<HttpClientConfig>) -> Self {
        self.http_config_override = config;
        self
    }

    pub fn build(self) -> Result<AsyncHostRuntime, String> {
        AsyncHostRuntime::build_inner(
            self.cache_scope_id,
            self.options,
            self.follow_global_http_config,
            self.http_config_override,
        )
    }
}

pub struct RuntimeTaskHandle {
    id: u64,
    rx: Option<oneshot::Receiver<Result<String, String>>>,
    states: Arc<Mutex<HashMap<u64, TaskState>>>,
    waiters: Arc<Mutex<HashMap<u64, oneshot::Sender<Result<String, String>>>>>,
    tx: tokio_mpsc::UnboundedSender<WorkerSignal>,
    drop_cleanup: bool,
}

pub struct RuntimeJsonTaskHandle<T> {
    inner: RuntimeTaskHandle,
    _marker: PhantomData<T>,
}

/// 交给 JS 上下文执行的结构化工作。
///
/// 除通用脚本外，变体只描述「做什么」，不携带 JS 源码：加载 / 卸载 / 列表 /
/// 调用都由 [`BUNDLE_DISPATCHER_JS`] 预装的分发函数执行，参数以 JS 值传入。
enum JsTask {
    /// 求值一段脚本（`AsyncHostRuntime::spawn`）。
    Script(String),
    /// 先把字节码还原成包装函数，再求值脚本
    /// （`AsyncHostRuntime::spawn_with_bytecode`）。
    ScriptWithBytecode { script: String, bytecode: Vec<u8> },
    /// 用源码加载 bundle，`module.exports` / `require` 语义不变。
    BundleLoad { name: String, source: String },
    /// 用字节码加载 bundle：包装函数在 Rust 侧还原后直接作为参数传入。
    BundleLoadBytecode { name: String, bytecode: Vec<u8> },
    /// 卸载 bundle，返回是否真的删除了条目。
    BundleUnload { name: String },
    /// 列出已加载的 bundle 名。
    BundleList,
    /// 调用已加载 bundle 的函数。
    BundleCall {
        name: String,
        fn_path: String,
        args_json: String,
    },
    /// 一次性调用：`source` 只在槽位源码指纹变化时下发。
    BundleCallOnce {
        name: String,
        fn_path: String,
        args_json: String,
        source: Option<String>,
    },
}

/// worker 命令。
///
/// 携带 JS 工作的命令只传 [`JsTask`]：工作体的参数结构由 `JsTask` 描述，命令
/// 枚举不再为每种操作重复一遍字段。
enum AsyncCommand {
    /// 在主上下文里执行一次结构化工作。
    Run {
        id: u64,
        task: JsTask,
    },
    /// 一次性调用：拿到空闲槽位后在自己的上下文里执行。
    RunOnce {
        id: u64,
        submission: OnceTaskSubmission,
    },
    Drop {
        id: u64,
    },
    DropMany {
        ids: Vec<u64>,
    },
    RunGc {
        tx: oneshot::Sender<Result<(), String>>,
    },
    Shutdown,
}

enum HostEvent {
    TimerCompleted {
        route: ContextRoute,
        id: u64,
        payload: String,
    },
}

enum WorkerSignal {
    Command(AsyncCommand),
    HostEvent(HostEvent),
    TaskCompleted { id: u64 },
}

#[derive(Debug, Clone)]
enum TaskState {
    Pending,
    Running,
    Done(Result<String, String>),
    Dropped,
}

static ASYNC_RUNTIME_ID: AtomicU64 = AtomicU64::new(1);
static ASYNC_RUNTIME_SHARED: OnceLock<Mutex<HashMap<u64, Arc<RuntimeShared>>>> = OnceLock::new();
static JS_ERROR_INCLUDE_STACK: AtomicBool = AtomicBool::new(true);

pub fn configure_js_error_stack(include_stack: bool) {
    JS_ERROR_INCLUDE_STACK.store(include_stack, Ordering::Relaxed);
}

pub fn js_error_stack_enabled() -> bool {
    JS_ERROR_INCLUDE_STACK.load(Ordering::Relaxed)
}

struct RuntimeShared {
    states: Arc<Mutex<HashMap<u64, TaskState>>>,
    waiters: Arc<Mutex<HashMap<u64, oneshot::Sender<Result<String, String>>>>>,
    worker_signal_tx: tokio_mpsc::UnboundedSender<WorkerSignal>,
}

fn serialize_js_value<'js>(ctx: &Ctx<'js>, value: JsValue<'js>) -> Result<String, String> {
    if value.is_undefined() {
        return Ok("undefined".to_string());
    }
    if value.is_string() {
        return value
            .as_string()
            .and_then(|s| s.to_string().ok())
            .ok_or_else(|| crate::tr!("cannot-read-string").to_string());
    }
    match ctx.json_stringify(value) {
        Ok(Some(js_str)) => js_str.to_string().map_err(|e| format!("{e}")),
        Ok(None) => Ok("undefined".to_string()),
        Err(_) => Ok("null".to_string()),
    }
}

/// 从字节码还原 `(module, exports, require) => void` 包装函数。
///
/// `JS_ReadObject` 得到编译期产物，`JS_EvalFunction` 执行它得到包装函数；
/// 返回值作为参数直接交给 JS 侧分发函数，不再改写全局变量。
fn read_bytecode_wrapper<'js>(ctx: &Ctx<'js>, bytecode: &[u8]) -> Result<Function<'js>, String> {
    let raw = unsafe {
        qjs::JS_ReadObject(
            ctx.as_raw().as_ptr(),
            bytecode.as_ptr(),
            bytecode.len() as qjs::size_t,
            qjs::JS_READ_OBJ_BYTECODE as ::core::ffi::c_int,
        )
    };
    if unsafe { qjs::JS_IsException(raw) } {
        return Err(crate::bytecode::take_exception_text(ctx));
    }

    // JS_EvalFunction 接管 raw 的所有权（内部 JS_CallFree / JS_FreeValue）。
    let evaluated = unsafe { qjs::JS_EvalFunction(ctx.as_raw().as_ptr(), raw) };
    if unsafe { qjs::JS_IsException(evaluated) } {
        return Err(crate::bytecode::take_exception_text(ctx));
    }

    // from_raw 接管 evaluated 的所有权，drop 时释放。
    let value = unsafe { JsValue::from_raw(ctx.clone(), evaluated) };
    Function::from_value(value)
        .map_err(|e| crate::tr!("bytecode-entry-is-not-a-function", e = e).to_string())
}

impl HostRuntime {
    async fn install_promise_rejection_tracker(runtime: &AsyncRuntime) {
        runtime
            .set_host_promise_rejection_tracker(Some(Box::new(
                move |ctx, _promise, reason, is_handled| {
                    if is_handled {
                        return;
                    }

                    let message = if reason.is_string() {
                        reason
                            .get::<String>()
                            .unwrap_or_else(|_| "Promise rejected".to_string())
                    } else if reason.is_undefined() {
                        "Promise rejected".to_string()
                    } else {
                        ctx.json_stringify(reason)
                            .ok()
                            .and_then(|v| v.and_then(|s| s.to_string().ok()))
                            .unwrap_or_else(|| "Promise rejected".to_string())
                    };

                    tracing::warn!("[qjs-unhandled-promise] {}", message);
                },
            )))
            .await;
    }

    async fn init_context(
        runtime: &AsyncRuntime,
        cache_scope_id: &str,
        options: WebRuntimeOptions,
    ) -> Result<AsyncContext, String> {
        let context = AsyncContext::full(runtime)
            .await
            .map_err(|e| crate::tr!("failed-to-initialize-asynccontext", e = e))?;
        let polyfill = polyfill_script(options);
        context
            .with(|ctx| {
                install_host_bindings(&ctx, cache_scope_id, options)?;
                ctx.eval::<(), _>(polyfill.as_str())?;
                Ok::<(), rquickjs::Error>(())
            })
            .await
            .map_err(|e| crate::tr!("failed-to-initialize-context-bindings", e = e))?;
        Ok(context)
    }

    pub async fn new_with_options_async(
        cache_scope_id: String,
        options: WebRuntimeOptions,
        follow_global_http_config: bool,
        http_config_override: Option<HttpClientConfig>,
    ) -> Result<Self, String> {
        if options.fs && !cfg!(feature = "host-fs") {
            return Err(crate::tr!("current-build-does-not-enable-the-host-fs-cargo").to_string());
        }
        // 优先级：显式覆盖 > 创建时快照 > 跟随全局（不钉住）。
        let pinned_config = http_config_override.or_else(|| {
            (!follow_global_http_config).then(crate::web_runtime::current_http_client_config)
        });
        if let Some(config) = pinned_config {
            crate::web_runtime::set_worker_http_config(config);
        }
        let runtime = AsyncRuntime::new()
            .map_err(|e| crate::tr!("failed-to-initialize-asyncruntime", e = e))?;
        Self::install_promise_rejection_tracker(&runtime).await;
        let context = Self::init_context(&runtime, &cache_scope_id, options).await?;

        Ok(Self {
            runtime,
            context,
            once_contexts: Vec::new(),
            pending_once_submissions: VecDeque::new(),
            worker_signal_tx: None,
            cache_scope_id,
            options,
        })
    }

    /// 在指定路由的上下文里执行结构化工作。
    ///
    /// 结果的写入、等待者唤醒与 `TaskCompleted` 通知都在这里收口：JS 侧错误由
    /// 分发函数序列化成 `{"ok":false,...}`，Rust 侧失败（求值失败、上下文已
    /// 释放等）包成同形状的错误文本，因此 `wait_async` 的输出格式保持不变。
    fn spawn_js_task(
        &self,
        route: ContextRoute,
        runtime_id: u64,
        id: u64,
        task: JsTask,
    ) -> Result<(), String> {
        let context = match route {
            ContextRoute::Primary => self.context.clone(),
            ContextRoute::Once(slot_index) => self
                .once_contexts
                .get(slot_index)
                .ok_or_else(|| {
                    crate::tr!(
                        "one-shot-context-slot-does-not-exist",
                        slot_index = slot_index
                    )
                })?
                .context
                .clone(),
        };

        tokio::spawn(async move {
            let result: Result<String, String> = context
                .async_with(async |ctx| run_js_task(ctx, task).await)
                .await;
            let outcome = result.unwrap_or_else(|message| task_error_output(&message));
            with_runtime_shared(runtime_id, |shared| {
                finalize_task_and_notify(shared, id, Ok(outcome));
                let _ = shared
                    .worker_signal_tx
                    .send(WorkerSignal::TaskCompleted { id });
            });
        });
        Ok(())
    }

    fn set_worker_signal_tx(&mut self, tx: tokio_mpsc::UnboundedSender<WorkerSignal>) {
        self.worker_signal_tx = Some(tx);
    }

    async fn ensure_async_runtime_bindings_on_context(
        &self,
        context: &AsyncContext,
    ) -> Result<(), String> {
        let Some(signal_tx) = self.worker_signal_tx.clone() else {
            return Err(
                crate::tr!("asynchostruntime-worker-signal-channel-unavailable").to_string(),
            );
        };
        context
            .with(|ctx| {
                install_evented_host_bindings_worker(
                    &ctx,
                    signal_tx.clone(),
                    ContextRoute::Primary,
                )?;
                ctx.eval::<(), _>(BUNDLE_DISPATCHER_JS)?;
                Ok::<(), rquickjs::Error>(())
            })
            .await
            .map_err(|e| crate::tr!("failed-to-install-asynchostruntime-context", e = e))
    }

    async fn ensure_once_context_pool_capacity(
        &mut self,
        max_contexts: usize,
    ) -> Result<(), String> {
        while self.once_contexts.len() < max_contexts {
            let context =
                Self::init_context(&self.runtime, &self.cache_scope_id, self.options).await?;
            let slot_index = self.once_contexts.len();
            context
                .with(|ctx| {
                    install_evented_host_bindings_worker(
                        &ctx,
                        self.worker_signal_tx.clone().ok_or_else(|| {
                            rquickjs::Error::new_from_js_message(
                                "rust",
                                "runtime",
                                "worker signal channel unavailable",
                            )
                        })?,
                        ContextRoute::Once(slot_index),
                    )?;
                    ctx.eval::<(), _>(BUNDLE_DISPATCHER_JS)?;
                    Ok::<(), rquickjs::Error>(())
                })
                .await
                .map_err(|e| crate::tr!("failed-to-install-one-shot-context-bindings", e = e))?;
            self.once_contexts.push(ContextSlot {
                context,
                busy_task_id: None,
                last_bundle_source_hash: None,
                last_bundle_name: None,
            });
        }
        Ok(())
    }

    async fn acquire_once_slot_for_task(
        &mut self,
        task_id: u64,
        max_contexts: usize,
    ) -> Result<Option<usize>, String> {
        if let Some((index, slot)) = self
            .once_contexts
            .iter_mut()
            .enumerate()
            .find(|(_, slot)| slot.busy_task_id.is_none())
        {
            slot.busy_task_id = Some(task_id);
            return Ok(Some(index));
        }

        if self.once_contexts.len() < max_contexts {
            self.ensure_once_context_pool_capacity(self.once_contexts.len() + 1)
                .await?;
            let index = self.once_contexts.len() - 1;
            self.once_contexts[index].busy_task_id = Some(task_id);
            return Ok(Some(index));
        }

        Ok(None)
    }

    /// 在一次性调用槽位上执行 `submission`。
    ///
    /// 槽位的源码指纹没变时复用上下文里已加载的 bundle，不再重传源码；变了才
    /// 把源码随任务下发，由分发函数重新加载。
    async fn submit_once_task_on_slot(
        &mut self,
        runtime_id: u64,
        task_id: u64,
        slot_index: usize,
        submission: OnceTaskSubmission,
    ) -> Result<(), String> {
        let OnceTaskSubmission {
            source,
            source_hash,
            fn_path,
            args_json,
        } = submission;
        let reload_source = self
            .once_contexts
            .get(slot_index)
            .and_then(|slot| slot.last_bundle_source_hash)
            != Some(source_hash);
        let bundle_name = format!("__bundle_once__{:016x}", source_hash);

        self.spawn_js_task(
            ContextRoute::Once(slot_index),
            runtime_id,
            task_id,
            JsTask::BundleCallOnce {
                name: bundle_name.clone(),
                fn_path,
                args_json,
                source: reload_source.then_some(source),
            },
        )?;

        if let Some(slot) = self.once_contexts.get_mut(slot_index) {
            slot.last_bundle_source_hash = Some(source_hash);
            slot.last_bundle_name = Some(bundle_name);
        }
        Ok(())
    }

    async fn with_context_route<R>(
        &self,
        route: ContextRoute,
        f: impl for<'js> FnOnce(rquickjs::Ctx<'js>) -> Result<R, rquickjs::Error> + Send + 'static,
    ) -> Result<R, rquickjs::Error>
    where
        R: Send + 'static,
    {
        match route {
            ContextRoute::Primary => self.context.with(f).await,
            ContextRoute::Once(slot_index) => {
                self.once_contexts
                    .get(slot_index)
                    .ok_or_else(|| {
                        rquickjs::Error::new_from_js_message(
                            "rust",
                            "runtime",
                            &format!("once context slot not found: {slot_index}"),
                        )
                    })?
                    .context
                    .with(f)
                    .await
            }
        }
    }

    fn queue_pending_once_submission(&mut self, id: u64, submission: OnceTaskSubmission) {
        self.pending_once_submissions
            .push_back(PendingOnceSubmission { id, submission });
    }

    fn remove_pending_once_submission(&mut self, id: u64) -> bool {
        let before = self.pending_once_submissions.len();
        self.pending_once_submissions.retain(|item| item.id != id);
        before != self.pending_once_submissions.len()
    }

    fn release_once_slot(&mut self, task_id: u64) -> Result<bool, String> {
        let Some((slot_index, _)) = self
            .once_contexts
            .iter()
            .enumerate()
            .find(|(_, slot)| slot.busy_task_id == Some(task_id))
        else {
            return Ok(false);
        };

        self.once_contexts[slot_index].busy_task_id = None;
        Ok(true)
    }

    async fn try_schedule_pending_once_submissions(
        &mut self,
        runtime_id: u64,
        states: &Arc<Mutex<HashMap<u64, TaskState>>>,
        waiters: &Arc<Mutex<HashMap<u64, oneshot::Sender<Result<String, String>>>>>,
    ) {
        loop {
            let Some(pending) = self.pending_once_submissions.pop_front() else {
                break;
            };

            if !is_task_active(states, pending.id) {
                remove_waiter(waiters, pending.id);
                clear_task_state(states, pending.id);
                continue;
            }

            match self
                .acquire_once_slot_for_task(pending.id, MAX_BUNDLE_CALL_ONCE_CONTEXTS)
                .await
            {
                Ok(Some(slot_index)) => {
                    if let Err(err) = self
                        .submit_once_task_on_slot(
                            runtime_id,
                            pending.id,
                            slot_index,
                            pending.submission,
                        )
                        .await
                    {
                        let _ = self.release_once_slot(pending.id);
                        finalize_task_with_waiter(states, waiters, pending.id, Err(err));
                        continue;
                    }
                }
                Ok(None) => {
                    self.pending_once_submissions.push_front(pending);
                    break;
                }
                Err(err) => {
                    finalize_task_with_waiter(states, waiters, pending.id, Err(err));
                }
            }
        }
    }

    pub async fn pump_jobs(&self, max_jobs: usize) -> Result<usize, String> {
        let mut executed = 0usize;
        while executed < max_jobs && self.runtime.is_job_pending().await {
            match self.runtime.execute_pending_job().await {
                Ok(true) => executed += 1,
                Ok(false) => break,
                Err(err) => {
                    return Err(crate::tr!("failed-to-execute-js-event-loop-job", err = err));
                }
            }
        }
        Ok(executed)
    }

    pub async fn with_context<R>(
        &self,
        f: impl for<'js> FnOnce(rquickjs::Ctx<'js>) -> Result<R, rquickjs::Error> + Send + 'static,
    ) -> Result<R, rquickjs::Error>
    where
        R: Send + 'static,
    {
        self.context.with(f).await
    }

    pub async fn run_gc(&self) {
        self.runtime.run_gc().await;
    }
}

impl AsyncHostRuntime {
    pub fn builder(cache_scope_id: impl Into<String>) -> AsyncHostRuntimeBuilder {
        AsyncHostRuntimeBuilder::new(cache_scope_id)
    }

    pub fn new(cache_scope_id: impl Into<String>) -> Result<Self, String> {
        Self::builder(cache_scope_id).build()
    }

    pub fn new_with_options(
        cache_scope_id: impl Into<String>,
        options: WebRuntimeOptions,
    ) -> Result<Self, String> {
        Self::builder(cache_scope_id).with_options(options).build()
    }

    fn build_inner(
        cache_scope_id: String,
        options: WebRuntimeOptions,
        follow_global_http_config: bool,
        http_config_override: Option<HttpClientConfig>,
    ) -> Result<Self, String> {
        if options.fs && !cfg!(feature = "host-fs") {
            return Err(crate::tr!("current-build-does-not-enable-the-host-fs-cargo").to_string());
        }
        let cache_scope_id_for_worker = cache_scope_id.clone();
        let options_for_worker = options;
        let (tx, mut rx) = tokio_mpsc::unbounded_channel::<WorkerSignal>();
        let tx_for_worker = tx.clone();
        let states = Arc::new(Mutex::new(HashMap::<u64, TaskState>::new()));
        let states_for_worker = Arc::clone(&states);
        let waiters = Arc::new(Mutex::new(HashMap::<
            u64,
            oneshot::Sender<Result<String, String>>,
        >::new()));
        let waiters_for_worker = Arc::clone(&waiters);
        let runtime_id = ASYNC_RUNTIME_ID.fetch_add(1, Ordering::SeqCst);
        register_runtime_shared(
            runtime_id,
            Arc::new(RuntimeShared {
                states: Arc::clone(&states),
                waiters: Arc::clone(&waiters),
                worker_signal_tx: tx.clone(),
            }),
        );
        let (init_tx, init_rx) = std::sync::mpsc::channel::<Result<(), String>>();
        let (handle_tx, handle_rx) = std::sync::mpsc::channel::<tokio::runtime::Handle>();

        thread::spawn(move || {
            let rt = tokio::runtime::Builder::new_current_thread()
                .enable_all()
                .thread_name(format!("qjs-{cache_scope_id_for_worker}"))
                .build()
                .expect(&crate::tr!("failed-to-create-per-instance-tokio-runtime"));

            let _ = handle_tx.send(rt.handle().clone());

            rt.block_on(async move {
                let mut host = match HostRuntime::new_with_options_async(
                    cache_scope_id_for_worker,
                    options_for_worker,
                    follow_global_http_config,
                    http_config_override,
                )
                .await
                {
                    Ok(host) => host,
                    Err(err) => {
                        let _ = init_tx.send(Err(crate::tr!(
                            "failed-to-initialize-hostruntime",
                            err = err
                        )));
                        return;
                    }
                };

                host.set_worker_signal_tx(tx_for_worker.clone());

                if let Err(err) = install_async_runtime_bindings(&host, tx_for_worker.clone()).await
                {
                    let _ = init_tx.send(Err(err));
                    return;
                }

                let _ = init_tx.send(Ok(()));

                // AsyncRuntime::drive() 负责驱动 QuickJS 自身的异步任务，并通过内部 waker
                // 在任务有进展时唤醒；worker channel 只负责处理真正到达的外部事件。
                let mut qjs_driver = std::pin::pin!(host.runtime.drive());
                loop {
                    tokio::select! {
                        biased;
                        signal = rx.recv() => {
                            let Some(signal) = signal else {
                                break;
                            };
                            if !handle_worker_signal(
                                signal,
                                &mut host,
                                runtime_id,
                                &states_for_worker,
                                &waiters_for_worker,
                            )
                            .await
                            {
                                break;
                            }

                            // 外部事件通过 context.with() 注入 JS 回调后，可能产生新的 QuickJS
                            // job；这个入口不会自动唤醒 drive()，所以只在收到事件后补一次 job drain。
                            if let Err(err) = host.pump_jobs(2048).await {
                                fail_all_active_tasks(&states_for_worker, &waiters_for_worker, err);
                                break;
                            }
                        }
                        _ = &mut qjs_driver => {
                            break;
                        }
                    }
                }
            });
        });

        let tokio_handle = handle_rx
            .recv()
            .map_err(|_| crate::tr!("failed-to-get-tokio-handle").to_string())?;

        match init_rx.recv() {
            Ok(Ok(())) => Ok(Self {
                runtime_id,
                cache_scope_id,
                options,
                tx,
                tokio_handle,
                states,
                waiters,
                next_id: AtomicU64::new(1),
                bundle_names: Mutex::new(Vec::new()),
            }),
            Ok(Err(err)) => {
                unregister_runtime_shared(runtime_id);
                Err(err)
            }
            Err(_) => {
                unregister_runtime_shared(runtime_id);
                Err(crate::tr!("failed-to-initialize-hostruntime-worker-exited").to_string())
            }
        }
    }

    /// 提交一段脚本执行。
    pub fn spawn(&self, script: impl Into<String>) -> Result<RuntimeTaskHandle, String> {
        self.submit_command(|id| AsyncCommand::Run {
            id,
            task: JsTask::Script(script.into()),
        })
    }

    /// 提交一个「先把字节码还原成包装函数、再执行脚本」的任务。
    ///
    /// 包装函数只在脚本求值期间挂在 `globalThis.__breeze_bytecode_wrapper` 上，
    /// 脚本需要同步读取它；bundle 加载走 `JsTask::BundleLoadBytecode`，包装函数
    /// 直接作为参数传入，不经过全局变量。
    pub fn spawn_with_bytecode(
        &self,
        script: impl Into<String>,
        bytecode: Vec<u8>,
    ) -> Result<RuntimeTaskHandle, String> {
        self.submit_command(|id| AsyncCommand::Run {
            id,
            task: JsTask::ScriptWithBytecode {
                script: script.into(),
                bytecode,
            },
        })
    }

    /// 登记任务状态与等待者，然后把命令投递给 worker。
    fn submit_command(
        &self,
        build: impl FnOnce(u64) -> AsyncCommand,
    ) -> Result<RuntimeTaskHandle, String> {
        let id = self.next_id.fetch_add(1, Ordering::SeqCst);
        let (result_tx, result_rx) = oneshot::channel::<Result<String, String>>();

        {
            let mut guard = self.states.lock().map_err(|_| {
                crate::tr!("failed-to-submit-task-state-lock-is-poisoned").to_string()
            })?;
            guard.insert(id, TaskState::Pending);
        }

        {
            let mut guard = self.waiters.lock().map_err(|_| {
                crate::tr!("failed-to-submit-task-waiter-lock-is-poisoned").to_string()
            })?;
            guard.insert(id, result_tx);
        }

        if self.tx.send(WorkerSignal::Command(build(id))).is_err() {
            if let Ok(mut guard) = self.states.lock() {
                guard.remove(&id);
            }
            if let Ok(mut guard) = self.waiters.lock() {
                guard.remove(&id);
            }
            return Err(crate::tr!("failed-to-submit-task-worker-unavailable").to_string());
        }

        Ok(RuntimeTaskHandle {
            id,
            rx: Some(result_rx),
            states: Arc::clone(&self.states),
            waiters: Arc::clone(&self.waiters),
            tx: self.tx.clone(),
            drop_cleanup: true,
        })
    }

    pub fn spawn_json<T>(
        &self,
        script: impl Into<String>,
    ) -> Result<RuntimeJsonTaskHandle<T>, String>
    where
        T: DeserializeOwned + Send + 'static,
    {
        let inner = self.spawn(script)?;
        Ok(RuntimeJsonTaskHandle {
            inner,
            _marker: PhantomData,
        })
    }

    pub fn cancel(&self, id: u64) -> bool {
        if self
            .tx
            .send(WorkerSignal::Command(AsyncCommand::Drop { id }))
            .is_err()
        {
            return false;
        }
        true
    }

    pub fn cancel_many(&self, ids: Vec<u64>) -> bool {
        if ids.is_empty() {
            return true;
        }

        if self
            .tx
            .send(WorkerSignal::Command(AsyncCommand::DropMany { ids }))
            .is_err()
        {
            return false;
        }
        true
    }

    pub fn stats(&self) -> RuntimeTaskStats {
        let Ok(guard) = self.states.lock() else {
            return RuntimeTaskStats {
                pending: 0,
                running: 0,
                done: 0,
                dropped: 0,
            };
        };

        let mut pending = 0usize;
        let mut running = 0usize;
        let mut done = 0usize;
        let mut dropped = 0usize;

        for state in guard.values() {
            match state {
                TaskState::Pending => pending += 1,
                TaskState::Running => running += 1,
                TaskState::Done(_) => done += 1,
                TaskState::Dropped => dropped += 1,
            }
        }

        RuntimeTaskStats {
            pending,
            running,
            done,
            dropped,
        }
    }

    pub fn cache_scope_id(&self) -> &str {
        &self.cache_scope_id
    }

    pub fn options(&self) -> WebRuntimeOptions {
        self.options
    }

    pub fn tokio_handle(&self) -> &tokio::runtime::Handle {
        &self.tokio_handle
    }

    pub async fn run_gc(&self) -> Result<(), String> {
        let (tx, rx) = oneshot::channel::<Result<(), String>>();
        self.tx
            .send(WorkerSignal::Command(AsyncCommand::RunGc { tx }))
            .map_err(|_| crate::tr!("failed-to-trigger-gc-worker-unavailable").to_string())?;
        rx.await
            .map_err(|_| crate::tr!("failed-to-trigger-gc-worker-closed").to_string())?
    }

    /// 用源码加载 bundle。
    ///
    /// 源码以 JS 字符串传给分发函数，由它按
    /// `new Function("module", "exports", "require", source)` 的语义执行并注册
    /// `module.exports`；`sourceURL` 与行号对应关系保持不变。
    pub async fn bundle_load(&self, name: &str, source: &str) -> Result<(), String> {
        let _ = crate::source_map::extract_and_register(name, source);
        let raw = self
            .submit_command(|id| AsyncCommand::Run {
                id,
                task: JsTask::BundleLoad {
                    name: name.to_string(),
                    source: source.to_string(),
                },
            })
            .map_err(|e| crate::tr!("failed-to-load-bundle", e = e))?
            .wait_async()
            .await
            .map_err(|e| crate::tr!("failed-to-load-bundle", e = e))?;
        let _ = parse_ok_json_payload(&raw)?;
        self.remember_bundle_loaded(name);
        Ok(())
    }

    /// 用 QuickJS 字节码加载 bundle（`bundle_load` 的快速路径）。
    ///
    /// `bytecode` 必须是 `JS_WriteObject(.., JS_WRITE_OBJ_BYTECODE)` 产出的裸
    /// 字节码（不含宿主的缓存头）。加载语义与 `bundle_load` 一致：执行字节码
    /// 里的程序得到 `(module, exports, require) => void` 包装函数，再用同样的
    /// 参数调用并注册 `module.exports`；包装函数由 Rust 侧还原后直接作为参数
    /// 传给分发函数，不再借道临时全局变量。
    pub async fn bundle_load_bytecode(
        &self,
        name: &str,
        source: &str,
        bytecode: &[u8],
    ) -> Result<(), String> {
        let _ = crate::source_map::extract_and_register(name, source);
        let raw = self
            .submit_command(|id| AsyncCommand::Run {
                id,
                task: JsTask::BundleLoadBytecode {
                    name: name.to_string(),
                    bytecode: bytecode.to_vec(),
                },
            })
            .map_err(|e| crate::tr!("failed-to-load-bundle", e = e))?
            .wait_async()
            .await
            .map_err(|e| crate::tr!("failed-to-load-bundle", e = e))?;
        let _ = parse_ok_json_payload(&raw)?;
        self.remember_bundle_loaded(name);
        Ok(())
    }

    pub async fn bundle_call(
        &self,
        name: &str,
        fn_path: &str,
        args: &Value,
    ) -> Result<Value, String> {
        let raw = self
            .bundle_call_start(name, fn_path, args)
            .await?
            .wait_async()
            .await
            .map_err(|e| crate::tr!("failed-to-execute-bundle-function", e = e))?;
        parse_ok_json_payload(&raw)
    }

    pub async fn bundle_call_bytes(
        &self,
        name: &str,
        fn_path: &str,
        args: &Value,
    ) -> Result<Vec<u8>, String> {
        self.bundle_call_start(name, fn_path, args)
            .await?
            .wait_bytes_async()
            .await
    }

    pub async fn bundle_call_start(
        &self,
        name: &str,
        fn_path: &str,
        args: &Value,
    ) -> Result<RuntimeTaskHandle, String> {
        if !args.is_array() {
            return Err(crate::tr!("call-arguments-must-be-a-json-array").to_string());
        }

        let args_json = serialize_args(args)?;
        self.submit_command(|id| AsyncCommand::Run {
            id,
            task: JsTask::BundleCall {
                name: name.to_string(),
                fn_path: fn_path.to_string(),
                args_json,
            },
        })
        .map_err(|e| crate::tr!("failed-to-submit-bundle-call-task", e = e))
    }

    pub async fn bundle_call_once(
        &self,
        source: &str,
        fn_path: &str,
        args: &Value,
    ) -> Result<Value, String> {
        let raw = self
            .bundle_call_once_start(source, fn_path, args)
            .await?
            .wait_async()
            .await
            .map_err(|e| crate::tr!("failed-to-execute-one-shot-bundle-call", e = e))?;
        parse_ok_json_payload(&raw)
    }

    pub async fn bundle_call_once_bytes(
        &self,
        source: &str,
        fn_path: &str,
        args: &Value,
    ) -> Result<Vec<u8>, String> {
        self.bundle_call_once_start(source, fn_path, args)
            .await?
            .wait_bytes_async()
            .await
    }

    pub async fn bundle_call_once_start(
        &self,
        source: &str,
        fn_path: &str,
        args: &Value,
    ) -> Result<RuntimeTaskHandle, String> {
        if !args.is_array() {
            return Err(crate::tr!("call-arguments-must-be-a-json-array").to_string());
        }

        self.submit_once_call(source, fn_path, args)
            .await
            .map_err(|e| crate::tr!("failed-to-execute-one-shot-bundle-call", e = e))
    }

    pub async fn bundle_unload(&self, name: &str) -> Result<bool, String> {
        let raw = self
            .submit_command(|id| AsyncCommand::Run {
                id,
                task: JsTask::BundleUnload {
                    name: name.to_string(),
                },
            })
            .map_err(|e| crate::tr!("failed-to-unload-bundle", e = e))?
            .wait_async()
            .await
            .map_err(|e| crate::tr!("failed-to-unload-bundle", e = e))?;
        let data = parse_ok_json_payload(&raw)?;
        let removed = data.as_bool().unwrap_or(false);
        if removed {
            crate::source_map::unregister(name);
            self.remember_bundle_unloaded(name);
        }
        Ok(removed)
    }

    pub async fn bundle_list(&self) -> Result<Vec<String>, String> {
        let raw = self
            .submit_command(|id| AsyncCommand::Run {
                id,
                task: JsTask::BundleList,
            })
            .map_err(|e| crate::tr!("failed-to-read-bundle-list-2", err = e))?
            .wait_async()
            .await
            .map_err(|e| crate::tr!("failed-to-read-bundle-list-2", err = e))?;
        let data = parse_ok_json_payload(&raw)?;
        let arr = data.as_array().ok_or_else(|| {
            crate::tr!("failed-to-read-bundle-list-return-value-is-not-an").to_string()
        })?;
        let names = arr
            .iter()
            .map(|v| v.as_str().unwrap_or_default().to_string())
            .collect::<Vec<_>>();
        if let Ok(mut cached) = self.bundle_names.lock() {
            *cached = names.clone();
        }
        Ok(names)
    }

    fn remember_bundle_loaded(&self, name: &str) {
        let Ok(mut names) = self.bundle_names.lock() else {
            return;
        };
        if !names.iter().any(|current| current == name) {
            names.push(name.to_string());
        }
    }

    fn remember_bundle_unloaded(&self, name: &str) {
        if let Ok(mut names) = self.bundle_names.lock() {
            names.retain(|current| current != name);
        }
    }

    pub async fn current_bundle_name(&self) -> Result<Option<String>, String> {
        if let Ok(names) = self.bundle_names.lock() {
            if let Some(name) = names.first() {
                return Ok(Some(name.clone()));
            }
        }

        Ok(self.bundle_list().await?.into_iter().next())
    }

    /// 提交一次性调用，由槽位决定要不要重新下源码。
    async fn submit_once_call(
        &self,
        source: &str,
        fn_path: &str,
        args: &Value,
    ) -> Result<RuntimeTaskHandle, String> {
        let source_owned = source.to_string();
        let source_hash = crate::global_handle()
            .spawn_blocking({
                let source_for_hash = source_owned.clone();
                move || fast_u64_hash(&source_for_hash)
            })
            .await
            .map_err(|e| crate::tr!("failed-to-compute-one-shot-bundle-hash", e = e))?;
        let submission = OnceTaskSubmission {
            source: source_owned,
            source_hash,
            fn_path: fn_path.to_string(),
            args_json: serialize_args(args)?,
        };

        self.submit_command(|id| AsyncCommand::RunOnce { id, submission })
    }
}

impl Drop for AsyncHostRuntime {
    fn drop(&mut self) {
        // runtime 销毁时清掉该插件的前置表，避免插件卸载/重建后残留状态。
        #[cfg(feature = "host-fronting")]
        let _ = crate::web_runtime::clear_front_hosts(&self.cache_scope_id);
        // 在途配额信号量按插件分开，也要跟着回收，否则插件反复重建会一直累积。
        crate::web_runtime::release_http_io_sem(&self.cache_scope_id);
        fail_all_active_tasks(
            &self.states,
            &self.waiters,
            crate::tr!("failed-to-wait-for-task-result-runtime-is-closed").to_string(),
        );
        let _ = self.tx.send(WorkerSignal::Command(AsyncCommand::Shutdown));
        unregister_runtime_shared(self.runtime_id);
    }
}

impl RuntimeTaskHandle {
    pub fn id(&self) -> u64 {
        self.id
    }

    pub fn wait(mut self) -> Result<String, String> {
        let Some(rx) = self.rx.take() else {
            self.drop_cleanup = false;
            clear_task_state(&self.states, self.id);
            return Err(crate::tr!("failed-to-wait-for-task-result-task-handle-is").to_string());
        };

        let out = match rx.blocking_recv() {
            Ok(result) => {
                clear_task_state(&self.states, self.id);
                result
            }
            Err(_) => {
                clear_task_state(&self.states, self.id);
                Err(crate::tr!("failed-to-wait-for-task-result-runtime-is-closed").to_string())
            }
        };

        self.drop_cleanup = false;
        out
    }

    pub async fn wait_async(mut self) -> Result<String, String> {
        let Some(rx) = self.rx.take() else {
            self.drop_cleanup = false;
            clear_task_state(&self.states, self.id);
            return Err(crate::tr!("failed-to-wait-for-task-result-task-handle-is").to_string());
        };

        let out = match rx.await {
            Ok(result) => {
                clear_task_state(&self.states, self.id);
                result
            }
            Err(_) => {
                clear_task_state(&self.states, self.id);
                Err(crate::tr!("failed-to-wait-for-task-result-runtime-is-closed").to_string())
            }
        };

        self.drop_cleanup = false;
        out
    }

    pub fn wait_bytes(self) -> Result<Vec<u8>, String> {
        parse_bytes_payload(self.wait())
    }

    pub async fn wait_bytes_async(self) -> Result<Vec<u8>, String> {
        parse_bytes_payload(self.wait_async().await)
    }
}

impl Drop for RuntimeTaskHandle {
    fn drop(&mut self) {
        if !self.drop_cleanup {
            return;
        }

        remove_waiter(&self.waiters, self.id);

        if is_task_active(&self.states, self.id) {
            if self
                .tx
                .send(WorkerSignal::Command(AsyncCommand::Drop { id: self.id }))
                .is_err()
            {
                clear_task_state(&self.states, self.id);
            }
        } else {
            clear_task_state(&self.states, self.id);
        }
    }
}

impl IntoFuture for RuntimeTaskHandle {
    type Output = Result<String, String>;
    type IntoFuture =
        std::pin::Pin<Box<dyn std::future::Future<Output = Result<String, String>> + Send>>;

    fn into_future(self) -> Self::IntoFuture {
        Box::pin(async move { self.wait_async().await })
    }
}

impl<T> RuntimeJsonTaskHandle<T>
where
    T: DeserializeOwned + Send + 'static,
{
    pub fn id(&self) -> u64 {
        self.inner.id()
    }

    pub fn wait(self) -> Result<T, String> {
        parse_json_payload(self.inner.wait())
    }

    pub async fn wait_async(self) -> Result<T, String> {
        parse_json_payload(self.inner.wait_async().await)
    }
}

impl<T> IntoFuture for RuntimeJsonTaskHandle<T>
where
    T: DeserializeOwned + Send + 'static,
{
    type Output = Result<T, String>;
    type IntoFuture =
        std::pin::Pin<Box<dyn std::future::Future<Output = Result<T, String>> + Send>>;

    fn into_future(self) -> Self::IntoFuture {
        Box::pin(async move { self.wait_async().await })
    }
}

fn parse_json_payload<T>(raw: Result<String, String>) -> Result<T, String>
where
    T: DeserializeOwned,
{
    match raw {
        Ok(payload) => serde_json::from_str(&payload).map_err(|e| {
            crate::tr!(
                "failed-to-parse-json-task-result-payload",
                e = e,
                payload = payload
            )
        }),
        Err(err) => Err(err),
    }
}

fn parse_bytes_payload(raw: Result<String, String>) -> Result<Vec<u8>, String> {
    let data = parse_ok_json_payload(&raw?)?;
    bytes_from_value(&data)
}

fn bytes_from_value(data: &Value) -> Result<Vec<u8>, String> {
    if let Some(obj) = data.as_object() {
        if let Some(id) = obj.get("nativeBufferId").and_then(Value::as_u64) {
            return native_buffer_take_raw(id).ok_or_else(|| {
                crate::tr!("native-buffer-does-not-exist-or-has-been-consumed", id = id)
            });
        }
    }

    if let Some(arr) = data.as_array() {
        let mut out = Vec::with_capacity(arr.len());
        for (idx, item) in arr.iter().enumerate() {
            let n = item.as_u64().ok_or_else(|| {
                crate::tr!("byte-array-item-is-not-an-unsigned-integer", idx = idx)
            })?;
            if n > 255 {
                return Err(crate::tr!("byte-array-item-out-of-range", idx = idx, n = n));
            }
            out.push(n as u8);
        }
        return Ok(out);
    }

    if let Some(raw) = data.as_str() {
        let text = raw.trim();
        if text.is_empty() {
            return Ok(Vec::new());
        }
        let b64 = if let Some(idx) = text.find(',') {
            let (prefix, tail) = text.split_at(idx);
            if prefix.to_ascii_lowercase().contains(";base64") {
                tail.trim_start_matches(',').trim()
            } else {
                text
            }
        } else {
            text
        };
        return base64::engine::general_purpose::STANDARD
            .decode(b64)
            .map_err(|e| crate::tr!("cannot-decode-string-as-base64-bytes", e = e));
    }

    Err(crate::tr!("unsupported-binary-return-type-expected").to_string())
}

fn fast_u64_hash(text: &str) -> u64 {
    let mut hasher = DefaultHasher::new();
    text.hash(&mut hasher);
    hasher.finish()
}

fn parse_ok_json_payload(raw: &str) -> Result<Value, String> {
    let payload: Value = serde_json::from_str(raw)
        .map_err(|e| crate::tr!("failed-to-parse-js-return-json", e = e))?;
    if payload.get("ok").and_then(Value::as_bool) == Some(true) {
        Ok(payload.get("data").cloned().unwrap_or(Value::Null))
    } else {
        let raw_error = payload
            .get("error")
            .and_then(Value::as_str)
            .map(|s| s.to_string())
            .unwrap_or_else(|| crate::tr!("execution-failed"));
        let raw_stack = payload.get("stack").and_then(Value::as_str).unwrap_or("");
        let debug_scope = payload
            .get("debug_scope")
            .and_then(Value::as_str)
            .unwrap_or("");
        Err(format_js_error_with_stack(
            &raw_error,
            raw_stack,
            debug_scope,
        ))
    }
}

fn format_js_error(raw: &str) -> String {
    let trimmed = raw.trim();
    if trimmed.is_empty() {
        return crate::tr!("execution-failed").to_string();
    }

    if js_error_stack_enabled() {
        return trimmed.to_string();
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

fn format_js_error_with_stack(raw_error: &str, raw_stack: &str, debug_scope: &str) -> String {
    let message = format_js_error(raw_error);
    if !js_error_stack_enabled() {
        return message;
    }

    let scope = debug_scope.trim();
    let scoped_message = if scope.is_empty() {
        message.clone()
    } else {
        format!("[{scope}] {message}")
    };

    let stack = raw_stack.trim();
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

/// 求值一段通用脚本（`AsyncHostRuntime::spawn` 路径）。
fn eval_script<'js>(ctx: &Ctx<'js>, script: &str) -> Result<JsValue<'js>, String> {
    let value: JsValue<'js> = ctx
        .eval(script)
        .map_err(|e| crate::tr!("eval-failed", e = e))?;
    Ok(value)
}

/// 调用 `BUNDLE_DISPATCHER_JS` 预装的分发函数。
///
/// 参数以 JS 值传入，不经源码字符串；抛出的异常在这里取走，避免挂起的异常
/// 污染同一上下文里的后续任务。
fn call_bundle_dispatcher<'js, A>(
    ctx: &Ctx<'js>,
    name: &str,
    args: A,
) -> Result<JsValue<'js>, String>
where
    A: rquickjs::function::IntoArgs<'js>,
{
    let dispatcher: Function<'js> = ctx.globals().get(name).map_err(|_| {
        crate::tr!("bundle-dispatcher-function-is-missing", name = name).to_string()
    })?;
    dispatcher.call::<A, JsValue>(args).map_err(|err| {
        if matches!(err, rquickjs::Error::Exception) {
            crate::bytecode::take_exception_text(ctx)
        } else {
            crate::tr!("failed-to-call-bundle-dispatcher", name = name, e = err).to_string()
        }
    })
}

/// 在上下文里执行一次结构化工作，返回 `{"ok":...}` 形式的 JSON 文本。
///
/// 除通用脚本外都不调用 `ctx.eval`：加载 / 卸载 / 列表 / 调用走
/// `BUNDLE_DISPATCHER_JS` 预装的分发函数，1~2MB 的插件源码和调用参数以 JS
/// 值传入，不再转义进源码。
async fn run_js_task<'js>(ctx: Ctx<'js>, task: JsTask) -> Result<String, String> {
    match task {
        JsTask::Script(script) => {
            let value = eval_script(&ctx, script.as_str())?;
            resolve_js_output(&ctx, value).await
        }
        JsTask::ScriptWithBytecode { script, bytecode } => {
            let wrapper = read_bytecode_wrapper(&ctx, &bytecode)?;
            ctx.globals()
                .set(BYTECODE_WRAPPER_GLOBAL, wrapper)
                .map_err(|e| crate::tr!("failed-to-install-bytecode-wrapper", e = e))?;
            let evaluated = eval_script(&ctx, script.as_str());
            let _ = ctx.globals().remove(BYTECODE_WRAPPER_GLOBAL);
            resolve_js_output(&ctx, evaluated?).await
        }
        JsTask::BundleLoad { name, source } => {
            let value = call_bundle_dispatcher::<(String, String)>(
                &ctx,
                "__host_bundle_load_source",
                (name, source),
            )?;
            resolve_js_output(&ctx, value).await
        }
        JsTask::BundleLoadBytecode { name, bytecode } => {
            let wrapper = read_bytecode_wrapper(&ctx, &bytecode)?;
            let value = call_bundle_dispatcher::<(String, Function<'js>)>(
                &ctx,
                "__host_bundle_load_bytecode",
                (name, wrapper),
            )?;
            resolve_js_output(&ctx, value).await
        }
        JsTask::BundleUnload { name } => {
            let value = call_bundle_dispatcher::<(String,)>(&ctx, "__host_bundle_unload", (name,))?;
            resolve_js_output(&ctx, value).await
        }
        JsTask::BundleList => {
            let value = call_bundle_dispatcher(&ctx, "__host_bundle_list", ())?;
            resolve_js_output(&ctx, value).await
        }
        JsTask::BundleCall {
            name,
            fn_path,
            args_json,
        } => {
            let value = call_bundle_dispatcher::<(String, String, String)>(
                &ctx,
                "__host_bundle_call",
                (name, fn_path, args_json),
            )?;
            resolve_js_output(&ctx, value).await
        }
        JsTask::BundleCallOnce {
            name,
            fn_path,
            args_json,
            source,
        } => {
            let value =
                call_bundle_dispatcher::<(String, String, String, Option<String>, String, String)>(
                    &ctx,
                    "__host_bundle_call_once",
                    (
                        name,
                        fn_path,
                        args_json,
                        source,
                        ONCE_DEBUG_NAME.to_string(),
                        ONCE_SOURCE_NAME.to_string(),
                    ),
                )?;
            resolve_js_output(&ctx, value).await
        }
    }
}

/// 把 JS 返回值转成任务输出文本：Promise 先等待，其余按字符串/JSON 序列化。
async fn resolve_js_output<'js>(ctx: &Ctx<'js>, value: JsValue<'js>) -> Result<String, String> {
    if let Some(promise) = value.as_promise() {
        let resolved = promise
            .clone()
            .into_future::<JsValue>()
            .await
            .map_err(|e| format!("Promise rejected: {e}"))?;
        return serialize_js_value(ctx, resolved);
    }
    serialize_js_value(ctx, value)
}

/// 调用参数序列化成 JSON 文本，交给 JS 侧 `JSON.parse`。
fn serialize_args(args: &Value) -> Result<String, String> {
    serde_json::to_string(args).map_err(|e| crate::tr!("failed-to-serialize-call-arguments", e = e))
}

/// Rust 侧失败（求值失败、上下文已释放等）的任务输出。
///
/// JS 侧失败由 `BUNDLE_DISPATCHER_JS` 的 `serializeError` 负责；这里用
/// `serde_json` 拼装，错误文本里的引号与换行不会再破坏 JSON。
fn task_error_output(message: &str) -> String {
    serde_json::json!({ "ok": false, "error": message }).to_string()
}

fn async_runtime_shared() -> &'static Mutex<HashMap<u64, Arc<RuntimeShared>>> {
    ASYNC_RUNTIME_SHARED.get_or_init(|| Mutex::new(HashMap::new()))
}

fn register_runtime_shared(runtime_id: u64, shared: Arc<RuntimeShared>) {
    if let Ok(mut guard) = async_runtime_shared().lock() {
        guard.insert(runtime_id, shared);
    }
}

fn unregister_runtime_shared(runtime_id: u64) {
    if let Ok(mut guard) = async_runtime_shared().lock() {
        guard.remove(&runtime_id);
    }
}

fn with_runtime_shared<F>(runtime_id: u64, f: F)
where
    F: FnOnce(&Arc<RuntimeShared>),
{
    let Some(shared) = async_runtime_shared()
        .lock()
        .ok()
        .and_then(|guard| guard.get(&runtime_id).cloned())
    else {
        return;
    };

    f(&shared);
}

async fn install_async_runtime_bindings(
    host: &HostRuntime,
    _signal_tx: tokio_mpsc::UnboundedSender<WorkerSignal>,
) -> Result<(), String> {
    host.ensure_async_runtime_bindings_on_context(&host.context)
        .await
        .map_err(|e| crate::tr!("failed-to-install-asynchostruntime-bindings", e = e))
}

fn install_evented_host_bindings_worker(
    ctx: &rquickjs::Ctx<'_>,
    signal_tx: tokio_mpsc::UnboundedSender<WorkerSignal>,
    route: ContextRoute,
) -> Result<(), rquickjs::Error> {
    let globals = ctx.globals();

    let timer_tx = signal_tx.clone();
    globals.set(
        "__timer_start_evented",
        Function::new(ctx.clone(), move |delay_ms: i64, repeat: Option<bool>| {
            let tx = timer_tx.clone();
            timer_start_kind_evented(delay_ms, repeat.unwrap_or(false), move |id, payload| {
                let _ = tx.send(WorkerSignal::HostEvent(HostEvent::TimerCompleted {
                    route,
                    id,
                    payload,
                }));
            })
        })?,
    )?;
    globals.set("__timer_drop_evented", Func::from(timer_drop_evented))?;

    Ok(())
}

async fn handle_worker_signal(
    signal: WorkerSignal,
    host: &mut HostRuntime,
    runtime_id: u64,
    states: &Arc<Mutex<HashMap<u64, TaskState>>>,
    waiters: &Arc<Mutex<HashMap<u64, oneshot::Sender<Result<String, String>>>>>,
) -> bool {
    match signal {
        WorkerSignal::Command(cmd) => {
            handle_worker_command(cmd, host, runtime_id, states, waiters).await
        }
        WorkerSignal::HostEvent(event) => {
            handle_host_event(host, event).await;
            true
        }
        WorkerSignal::TaskCompleted { id } => {
            handle_task_completed(host, runtime_id, states, waiters, id).await;
            true
        }
    }
}

async fn handle_worker_command(
    cmd: AsyncCommand,
    host: &mut HostRuntime,
    runtime_id: u64,
    states: &Arc<Mutex<HashMap<u64, TaskState>>>,
    waiters: &Arc<Mutex<HashMap<u64, oneshot::Sender<Result<String, String>>>>>,
) -> bool {
    match cmd {
        AsyncCommand::Run { id, task } => {
            if !mark_running_if_available(states, id) {
                return true;
            }
            if let Err(err) = host.spawn_js_task(ContextRoute::Primary, runtime_id, id, task) {
                finalize_task_with_waiter(states, waiters, id, Err(err));
            }
            true
        }
        AsyncCommand::RunOnce { id, submission } => {
            if !mark_running_if_available(states, id) {
                return true;
            }

            match host
                .acquire_once_slot_for_task(id, MAX_BUNDLE_CALL_ONCE_CONTEXTS)
                .await
            {
                Ok(Some(slot_index)) => {
                    if let Err(err) = host
                        .submit_once_task_on_slot(runtime_id, id, slot_index, submission)
                        .await
                    {
                        let _ = host.release_once_slot(id);
                        finalize_task_with_waiter(states, waiters, id, Err(err));
                    }
                }
                Ok(None) => {
                    host.queue_pending_once_submission(id, submission);
                }
                Err(err) => {
                    finalize_task_with_waiter(states, waiters, id, Err(err));
                }
            }
            true
        }
        AsyncCommand::Drop { id } => {
            if host.remove_pending_once_submission(id) {
                clear_task_state(states, id);
                remove_waiter(waiters, id);
                return true;
            }
            mark_dropped_and_notify(states, waiters, id);
            let _ = host.release_once_slot(id);
            host.try_schedule_pending_once_submissions(runtime_id, states, waiters)
                .await;
            true
        }
        AsyncCommand::DropMany { ids } => {
            for id in ids {
                if host.remove_pending_once_submission(id) {
                    clear_task_state(states, id);
                    remove_waiter(waiters, id);
                } else {
                    mark_dropped_and_notify(states, waiters, id);
                    let _ = host.release_once_slot(id);
                }
            }
            host.try_schedule_pending_once_submissions(runtime_id, states, waiters)
                .await;
            true
        }
        AsyncCommand::RunGc { tx } => {
            let rt = host.runtime.clone();
            tokio::spawn(async move {
                rt.run_gc().await;
                let _ = tx.send(Ok(()));
            });
            true
        }
        AsyncCommand::Shutdown => false,
    }
}

async fn handle_host_event(host: &HostRuntime, event: HostEvent) {
    let route = match &event {
        HostEvent::TimerCompleted { route, .. } => *route,
    };
    let result = host
        .with_context_route(route, |ctx| handle_host_event_in_ctx(ctx, event))
        .await;

    let _ = result;
}

fn handle_host_event_in_ctx(
    ctx: rquickjs::Ctx<'_>,
    event: HostEvent,
) -> Result<(), rquickjs::Error> {
    let globals = ctx.globals();
    match event {
        HostEvent::TimerCompleted { id, payload, .. } => {
            let func: Function = globals.get("__host_runtime_timer_complete")?;
            func.call::<_, ()>((id, payload))
        }
    }
}

async fn handle_task_completed(
    host: &mut HostRuntime,
    runtime_id: u64,
    states: &Arc<Mutex<HashMap<u64, TaskState>>>,
    waiters: &Arc<Mutex<HashMap<u64, oneshot::Sender<Result<String, String>>>>>,
    id: u64,
) {
    let _ = host.release_once_slot(id);
    host.try_schedule_pending_once_submissions(runtime_id, states, waiters)
        .await;
}

fn fail_all_active_tasks(
    states: &Arc<Mutex<HashMap<u64, TaskState>>>,
    waiters: &Arc<Mutex<HashMap<u64, oneshot::Sender<Result<String, String>>>>>,
    message: String,
) {
    let Ok(mut guard) = states.lock() else {
        return;
    };

    let mut failed_ids = Vec::new();
    for (id, state) in guard.iter_mut() {
        match state {
            TaskState::Pending | TaskState::Running => {
                *state = TaskState::Done(Err(message.clone()));
                failed_ids.push(*id);
            }
            TaskState::Done(_) | TaskState::Dropped => {}
        }
    }

    drop(guard);
    for id in failed_ids {
        let notified = notify_waiter(waiters, id, Err(message.clone()));
        if !notified {
            clear_task_state(states, id);
        }
    }
}

fn mark_dropped_and_notify(
    states: &Arc<Mutex<HashMap<u64, TaskState>>>,
    waiters: &Arc<Mutex<HashMap<u64, oneshot::Sender<Result<String, String>>>>>,
    id: u64,
) {
    let Ok(mut guard) = states.lock() else {
        return;
    };

    let Some(state) = guard.get(&id) else {
        return;
    };

    if !matches!(state, TaskState::Pending | TaskState::Running) {
        return;
    }

    guard.insert(id, TaskState::Dropped);
    drop(guard);
    let notified = notify_waiter(waiters, id, Err("task dropped".to_string()));
    if !notified {
        clear_task_state(states, id);
    }
}

fn finalize_task_with_waiter(
    states: &Arc<Mutex<HashMap<u64, TaskState>>>,
    waiters: &Arc<Mutex<HashMap<u64, oneshot::Sender<Result<String, String>>>>>,
    id: u64,
    outcome: Result<String, String>,
) {
    if finalize_task(states, id, outcome) {
        let notified = notify_waiter(waiters, id, read_done_outcome(states, id));
        if !notified {
            clear_task_state(states, id);
        }
    }
}

fn finalize_task_and_notify(shared: &RuntimeShared, id: u64, outcome: Result<String, String>) {
    finalize_task_with_waiter(&shared.states, &shared.waiters, id, outcome);
}

fn notify_waiter(
    waiters: &Arc<Mutex<HashMap<u64, oneshot::Sender<Result<String, String>>>>>,
    id: u64,
    outcome: Result<String, String>,
) -> bool {
    let sender = waiters.lock().ok().and_then(|mut guard| guard.remove(&id));
    if let Some(tx) = sender {
        let _ = tx.send(outcome);
        true
    } else {
        false
    }
}

fn read_done_outcome(
    states: &Arc<Mutex<HashMap<u64, TaskState>>>,
    id: u64,
) -> Result<String, String> {
    let Ok(guard) = states.lock() else {
        return Err(crate::tr!("failed-to-read-task-result-state-lock-is-poisoned").to_string());
    };

    match guard.get(&id) {
        Some(TaskState::Done(Ok(value))) => Ok(value.clone()),
        Some(TaskState::Done(Err(err))) => Err(err.clone()),
        Some(TaskState::Dropped) => Err("task dropped".to_string()),
        Some(TaskState::Pending) | Some(TaskState::Running) => {
            Err(crate::tr!("failed-to-read-task-result-task-not-yet-completed").to_string())
        }
        None => Err(crate::tr!("failed-to-read-task-result-task-does-not-exist").to_string()),
    }
}

fn clear_task_state(states: &Arc<Mutex<HashMap<u64, TaskState>>>, id: u64) {
    if let Ok(mut guard) = states.lock() {
        guard.remove(&id);
    }
}

fn remove_waiter(
    waiters: &Arc<Mutex<HashMap<u64, oneshot::Sender<Result<String, String>>>>>,
    id: u64,
) {
    if let Ok(mut guard) = waiters.lock() {
        guard.remove(&id);
    }
}

fn is_task_active(states: &Arc<Mutex<HashMap<u64, TaskState>>>, id: u64) -> bool {
    let Ok(guard) = states.lock() else {
        return false;
    };

    matches!(
        guard.get(&id),
        Some(TaskState::Pending | TaskState::Running)
    )
}

fn mark_running_if_available(states: &Arc<Mutex<HashMap<u64, TaskState>>>, id: u64) -> bool {
    let Ok(mut guard) = states.lock() else {
        return false;
    };

    match guard.get(&id) {
        Some(TaskState::Dropped) | None => false,
        _ => {
            guard.insert(id, TaskState::Running);
            true
        }
    }
}

fn finalize_task(
    states: &Arc<Mutex<HashMap<u64, TaskState>>>,
    id: u64,
    outcome: Result<String, String>,
) -> bool {
    let Ok(mut guard) = states.lock() else {
        return false;
    };

    match guard.get(&id) {
        Some(TaskState::Dropped) | None => {
            let _ = guard.remove(&id);
            false
        }
        _ => {
            guard.insert(id, TaskState::Done(outcome));
            true
        }
    }
}
