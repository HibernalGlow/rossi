//! 插件运行时服务：按需安装 bundle、跑 `init`、转发调用与图片拉取。
//!
//! 每次调用前都确认「runtime 里装的 bundle 与库里的 script revision 一致」，
//! 插件升级 / 重新安装后旧 runtime 会被自动替换，不会出现「脚本换了但还在跑
//! 旧代码」的情况。
//!
//! 调试模式（`debug = true` 且填了 `debugUrl`）走远端 bundle：脚本由服务端
//! 通过全局 HTTP 配置（代理 / DoH / TLS）抓取，拉取失败时回退数据库里的脚本，
//! 与 Dart 侧 `_resolveBundleJs` 的降级顺序一致。

use std::collections::HashMap;
use std::time::{Duration, Instant};

use anyhow::{Context, Result, bail};
use breeze_core::qjs::{self, QjsRuntimeBuilder};
use serde_json::Value;
use serde_json::json;
use tokio::sync::Mutex;

use crate::db::Db;
use crate::db::plugins;
use crate::services::plugin_fetch;

/// 调试 bundle 的缓存时长。
///
/// 调试期脚本会被频繁改动，缓存只用来吸收同一批调用里的重复请求，
/// 因此保持一个很短的窗口。
const DEBUG_BUNDLE_TTL: Duration = Duration::from_secs(5);

/// `getInfo` 一次性解析使用的 runtime 名（与 Dart `callGetInfoByGlobalQjs` 同源语义）。
const INSPECT_RUNTIME: &str = "plugin_inspect";

/// 一次图片拉取的结果。
#[derive(Clone, Debug)]
pub struct FetchedImage {
    pub bytes: Vec<u8>,
    pub status_code: Option<u16>,
    pub response_headers: std::collections::HashMap<String, String>,
}

/// 已安装 runtime 的状态。
#[derive(Clone, Debug)]
struct RuntimeState {
    revision: String,
    init_done: bool,
}

/// 调试 bundle 的短期缓存。
#[derive(Clone, Debug)]
struct DebugBundle {
    script: String,
    fetched_at: Instant,
}

/// 插件运行时服务。
#[derive(Debug)]
pub struct PluginService {
    db: Db,
    runtimes: Mutex<HashMap<String, RuntimeState>>,
    debug_bundles: Mutex<HashMap<String, DebugBundle>>,
}

impl PluginService {
    pub fn new(db: Db) -> Self {
        Self {
            db,
            runtimes: Mutex::new(HashMap::new()),
            debug_bundles: Mutex::new(HashMap::new()),
        }
    }

    pub fn db(&self) -> &Db {
        &self.db
    }

    /// 确认 runtime 已加载当前脚本并跑过 `init`。
    ///
    /// 返回本次使用的 script revision，便于调用方在日志里对齐。
    pub async fn ensure_ready(&self, uuid: &str, runtime_name: &str) -> Result<String> {
        let info =
            plugins::get(&self.db, uuid)?.with_context(|| format!("unknown plugin {uuid}"))?;
        if info.is_deleted {
            bail!("plugin {uuid} is deleted");
        }
        let (script, revision) = self.resolve_bundle(&info, uuid).await?;
        if script.trim().is_empty() {
            bail!("plugin {uuid} has no script");
        }

        // 快路径：已有 runtime 且 revision 一致。
        if self
            .runtimes
            .lock()
            .await
            .get(runtime_name)
            .is_some_and(|state| state.revision == revision && state.init_done)
        {
            return Ok(revision);
        }

        // 安装（同一把锁串行化，避免并发首调重复编译同一份 bundle）。
        let mut runtimes = self.runtimes.lock().await;
        if runtimes
            .get(runtime_name)
            .is_some_and(|state| state.revision == revision && state.init_done)
        {
            return Ok(revision);
        }
        QjsRuntimeBuilder::new(runtime_name)
            .filesystem(false)
            .bundle(uuid, script)
            .build()
            .await
            .with_context(|| format!("failed to install bundle for plugin {uuid}"))?;
        runtimes.insert(
            runtime_name.to_string(),
            RuntimeState {
                revision: revision.clone(),
                init_done: false,
            },
        );
        drop(runtimes);

        // `init` 只等跑完：插件没导出 init 视为成功（与 Dart 侧语义一致）。
        match qjs::qjs_task_call(
            runtime_name.to_string(),
            String::new(),
            false,
            None,
            None,
            "init".to_string(),
            "{}".to_string(),
        )
        .await
        {
            Ok(_) => {}
            Err(error) if is_missing_function(&error) => {
                tracing::debug!("plugin {uuid} has no init(): {error}");
            }
            Err(error) => {
                return Err(error).context("plugin init failed");
            }
        }

        if let Some(state) = self.runtimes.lock().await.get_mut(runtime_name) {
            state.init_done = true;
        }
        Ok(revision)
    }

    /// 解析本次要加载的脚本与 revision。
    ///
    /// - 调试模式且填了 `debugUrl`：先用服务端抓到的远端 bundle；
    /// - 抓取失败 / 内容为空：退回数据库里的脚本（与 Dart 侧一致）；
    /// - `revision` 为 `debug:<hash>` 时不会与库里的 revision 撞车。
    async fn resolve_bundle(
        &self,
        info: &plugins::PluginInfo,
        uuid: &str,
    ) -> Result<(String, String)> {
        if info.debug
            && let Some(url) = info
                .debug_url
                .as_deref()
                .map(str::trim)
                .filter(|url| !url.is_empty())
        {
            match self.debug_bundle(url).await {
                Ok(script) if !script.trim().is_empty() => {
                    let revision = format!("debug:{}", plugins::script_revision(&script));
                    tracing::debug!("plugin {uuid} 使用调试 bundle: {url}");
                    return Ok((script, revision));
                }
                Ok(_) => tracing::warn!("plugin {uuid} 的调试 bundle 为空，回退数据库: {url}"),
                Err(error) => {
                    tracing::warn!("plugin {uuid} 拉取调试 bundle 失败，回退数据库: {error:#}");
                }
            }
        }

        let script = plugins::script_source(&self.db, uuid)?.unwrap_or_default();
        let revision = if info.script_revision.is_empty() {
            plugins::script_revision(&script)
        } else {
            info.script_revision.clone()
        };
        Ok((script, revision))
    }

    /// 取调试 bundle（按 URL 短缓存，失败不写入缓存）。
    async fn debug_bundle(&self, url: &str) -> Result<String> {
        if let Some(cached) = self.debug_bundles.lock().await.get(url) {
            if cached.fetched_at.elapsed() < DEBUG_BUNDLE_TTL {
                return Ok(cached.script.clone());
            }
        }

        let script = plugin_fetch::fetch_plugin_bundle(url).await?;
        self.debug_bundles.lock().await.insert(
            url.to_string(),
            DebugBundle {
                script: script.clone(),
                fetched_at: Instant::now(),
            },
        );
        Ok(script)
    }

    /// 用一次性的 runtime 跑插件 `getInfo`，返回解析后的 JSON。
    ///
    /// 客户端安装 / 更新插件时需要先知道 uuid 与版本；Web 瘦客户端没有本地
    /// QJS，这一步同样由服务端代跑（不落库、不常驻）。
    pub async fn inspect_script(&self, script: &str) -> Result<Value> {
        let trimmed = script.trim();
        if trimmed.is_empty() {
            bail!("script is required");
        }
        let raw = qjs::qjs_task_call(
            INSPECT_RUNTIME.to_string(),
            String::new(),
            true,
            Some(trimmed.to_string()),
            None,
            "getInfo".to_string(),
            "{}".to_string(),
        )
        .await
        .with_context(|| "插件 getInfo 执行失败")?;

        let text = String::from_utf8_lossy(&raw).to_string();
        serde_json::from_str::<Value>(&text)
            .with_context(|| format!("插件 getInfo 返回的不是 JSON: {text}"))
    }

    /// 调用插件函数，返回原始字节（JSON 或二进制）。
    pub async fn call(
        &self,
        uuid: &str,
        runtime_name: &str,
        fn_path: &str,
        args: &Value,
        task_group: &str,
    ) -> Result<Vec<u8>> {
        self.ensure_ready(uuid, runtime_name).await?;
        qjs::qjs_task_call(
            runtime_name.to_string(),
            task_group.to_string(),
            false,
            None,
            None,
            fn_path.to_string(),
            args.to_string(),
        )
        .await
        .with_context(|| format!("plugin {uuid} call {fn_path} failed"))
    }

    /// 调用插件函数并把返回值当 JSON 解析。
    pub async fn call_json(
        &self,
        uuid: &str,
        runtime_name: &str,
        fn_path: &str,
        args: &Value,
        task_group: &str,
    ) -> Result<Value> {
        let bytes = self
            .call(uuid, runtime_name, fn_path, args, task_group)
            .await?;
        let text = String::from_utf8_lossy(&bytes);
        let value: Value = serde_json::from_str(&text)
            .with_context(|| format!("plugin {uuid} {fn_path} did not return JSON: {text}"))?;
        Ok(value)
    }

    /// 通过插件拉取一张图片。
    ///
    /// `deobfuscate = true` 时结果会先过禁漫反混淆再返回。
    pub async fn fetch_image(
        &self,
        uuid: &str,
        runtime_name: &str,
        url: &str,
        timeout_ms: u64,
        deobfuscate: bool,
        task_group: &str,
    ) -> Result<FetchedImage> {
        self.ensure_ready(uuid, runtime_name).await?;
        let args = json!({
            "url": url,
            "timeoutMs": timeout_ms,
            "extern": {},
        });
        let raw = qjs::qjs_fetch_image(
            runtime_name.to_string(),
            task_group.to_string(),
            false,
            None,
            None,
            "fetchImageBytes".to_string(),
            args.to_string(),
        )
        .await
        .with_context(|| format!("plugin {uuid} fetchImageBytes failed for {url}"))?;

        let result = qjs::decode_fetch_image_result(&raw)
            .with_context(|| format!("failed to decode fetchImageBytes result for {url}"))?;
        if let Some(error) = result.error.as_deref()
            && !result
                .status_code
                .is_some_and(|status| (100..=599).contains(&status))
        {
            bail!("fetchImageBytes error for {url}: {error}");
        }
        let bytes = if deobfuscate && !result.bytes.is_empty() {
            breeze_core::decode::deobfuscate_image_bytes(result.bytes, 0, url)
                .with_context(|| format!("failed to deobfuscate image {url}"))?
        } else {
            result.bytes
        };
        Ok(FetchedImage {
            bytes,
            status_code: result.status_code,
            response_headers: result.response_headers,
        })
    }

    /// 释放 runtime（插件被删除 / 升级时使用）。
    pub async fn drop_runtime(&self, runtime_name: &str) {
        self.runtimes.lock().await.remove(runtime_name);
        if let Err(error) = qjs::qjs_drop_runtime(runtime_name.to_string()).await {
            tracing::debug!("drop qjs runtime {runtime_name} failed: {error}");
        }
    }

    /// 插件的 `getInfo` 内容（`getInfoJson` 解析结果）。
    pub fn plugin_info(&self, uuid: &str) -> Result<Value> {
        Ok(plugins::get(&self.db, uuid)?
            .map(|info| info.info)
            .unwrap_or(Value::Null))
    }
}

fn is_missing_function(error: &anyhow::Error) -> bool {
    let text = error.to_string().to_lowercase();
    text.contains("is not a function") || text.contains("not a function")
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn missing_function_detection() {
        let error = anyhow::anyhow!("TypeError: init is not a function");
        assert!(is_missing_function(&error));
        assert!(!is_missing_function(&anyhow::anyhow!("network down")));
    }
}
