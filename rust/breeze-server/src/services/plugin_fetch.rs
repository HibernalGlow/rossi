//! 插件远端资源抓取：云插件列表、更新清单与任意插件资源 URL。
//!
//! 所有出站请求都通过 `build_http_client_ex(&current_http_client_config(), ...)`
//! 建立，因此服务端的 HTTP / SOCKS5 代理、DoH、TLS 校验与内网放行策略对插件
//! 抓取同样生效：Web 瘦客户端只与本服务通信，第三方 CDN 的 CORS 与 DNS 问题
//! 全部在服务端消解。
//!
//! 请求候选与镜像链（云列表 / npm / GitHub 加速）与 Dart 侧
//! `plugin_cloud_download_utils.dart`、`plugin_update_channel_utils.dart`
//! 保持同一顺序，两条路径的降级行为才不会出现差异。

use std::io::Read;
use std::net::IpAddr;
use std::time::Duration;

use anyhow::{Context, Result, anyhow, bail};
use reqwest::Url;
use rquickjs_playground::{
    BuildHttpClientOptions, build_http_client_ex, current_http_client_config,
};
use serde_json::Value;

/// 单次抓取的默认超时。
pub const DEFAULT_TIMEOUT_MS: u64 = 30_000;
/// 单次抓取允许的最大响应体；插件 bundle 通常小于 2 MB，留足余量同时防止内存被拉爆。
const MAX_BODY_BYTES: usize = 16 * 1024 * 1024;
/// 建立连接的超时（与 Dart 侧 `WindHttp(connectTimeout: ...)` 同量级）。
const CONNECT_TIMEOUT: Duration = Duration::from_secs(10);

/// 云插件列表的自建接口。
const CLOUD_LIST_API: &str = "https://api.windy-78.site/plugin-list";
/// 云插件列表直链（GitHub raw）。
const CLOUD_LIST_DIRECT: &str = "https://raw.githubusercontent.com/breeze-project-org/Breeze-plugin-list/main/plugins_data.json";
/// 云插件列表的版本指针。
const CLOUD_LIST_VERSION: &str = "https://breeze-version.s3.bitiful.net/plugin-list-version.json";
/// GitHub CDN 镜像（版本化路径，拼 `gh/<repo>@<version>/<file>`）。
const GH_CDN_MIRRORS: [&str; 4] = [
    "https://cdn.jsdmirror.com/",
    "https://cdn.jsdmirror.cn/",
    "https://jsd.onmicrosoft.cn/",
    "https://cdn.jsdelivr.net/",
];
/// GitHub 加速代理（前缀式）。
const GH_PROXY_MIRRORS: [&str; 4] = [
    "https://v4.gh-proxy.org/",
    "https://gh-proxy.org/",
    "https://v6.gh-proxy.org/",
    "https://cdn.gh-proxy.org/",
];
/// Breeze 最新 release 的自建接口。
const BREEZE_LATEST_RELEASE_API: &str = "https://api.windy-78.site/breeze";
/// Breeze release 的 GitHub API 地址（判断是否走加速链）。
const BREEZE_LATEST_RELEASE_URL: &str =
    "https://api.github.com/repos/breeze-project-org/Breeze/releases/latest";

/// npm latest 查询通道。
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
enum NpmChannel {
    /// `registry.*`：读 `dist-tags.latest`。
    DistTags,
    /// `data.jsdelivr.com`：读 `tags.latest`。
    Jsdelivr,
}

/// npm registry 链（与 Dart `fetchNpmLatestVersion` 顺序一致）。
const NPM_REGISTRIES: [(&str, NpmChannel); 3] = [
    ("https://registry.npmmirror.com", NpmChannel::DistTags),
    (
        "https://data.jsdelivr.com/v1/package/npm",
        NpmChannel::Jsdelivr,
    ),
    ("https://registry.npmjs.org", NpmChannel::DistTags),
];

/// 一次远端抓取的结果。
#[derive(Clone, Debug)]
pub struct FetchOutcome {
    /// 实际发起请求的 URL（重定向后的最终地址不追踪，与 Dart `FetchResponse.url` 一致）。
    pub url: String,
    pub status: u16,
    /// `content-type`（小写原值，可能为空）。
    pub content_type: String,
    /// `content-encoding`（reqwest 已自动解压时该头会被移除，因此多为空）。
    pub content_encoding: String,
    pub bytes: Vec<u8>,
    /// 限流判定需要的少量响应头。
    pub headers: Vec<(String, String)>,
}

impl FetchOutcome {
    pub fn is_success(&self) -> bool {
        (200..300).contains(&self.status)
    }

    /// 响应体按 UTF-8（容错）解码。
    pub fn text(&self) -> String {
        String::from_utf8_lossy(&self.bytes).to_string()
    }

    /// 按名字取响应头（大小写不敏感）。
    pub fn header(&self, name: &str) -> Option<&str> {
        let wanted = name.to_ascii_lowercase();
        self.headers
            .iter()
            .find(|(key, _)| key.eq_ignore_ascii_case(&wanted))
            .map(|(_, value)| value.as_str())
    }

    /// 正文是否按 brotli 压缩存储（`.br` 后缀资源常见）。
    fn looks_brotli(&self) -> bool {
        self.content_encoding.to_ascii_lowercase().contains("br")
            || self.url.to_ascii_lowercase().ends_with(".br")
    }
}

/// 抓取到的正文：优先给出解压后的 UTF-8 文本。
#[derive(Clone, Debug)]
pub struct FetchedText {
    pub outcome: FetchOutcome,
    /// 解压后的文本。
    pub text: String,
    /// 是否由服务端完成 brotli 解压（客户端不要重复解压）。
    pub brotli_decoded: bool,
}

/// 云插件列表抓取结果。
#[derive(Clone, Debug)]
pub struct CloudPluginList {
    /// 命中的 URL。
    pub url: String,
    /// 列表 JSON 原文（保持 Dart 侧 `jsonDecode` 的输入格式）。
    pub payload: String,
}

/// 插件更新通道的远端版本。
#[derive(Clone, Debug)]
pub struct PluginUpdateCheck {
    pub version: String,
    /// `npm` / `updateUrl`。
    pub channel: &'static str,
    /// 命中的 URL。
    pub url: String,
}

/// 校验并解析远端地址：只允许 `http` / `https`。
pub fn parse_remote_url(raw: &str) -> Result<Url> {
    let trimmed = raw.trim();
    if trimmed.is_empty() {
        bail!("URL 不能为空");
    }
    let url = Url::parse(trimmed).with_context(|| format!("URL 无效: {trimmed}"))?;
    match url.scheme() {
        "http" | "https" => Ok(url),
        other => bail!("不支持的协议 {other}: {trimmed}"),
    }
}

/// 出站目标校验：`allow_private_network` 关闭时拒绝内网 / 保留地址。
///
/// 与插件 `fetch` 路径的拦截语义一致（域名同样做一次解析，避免 DNS 指向内网）。
pub async fn ensure_target_allowed(url: &Url) -> Result<()> {
    if current_http_client_config().allow_private_network {
        return Ok(());
    }

    let host = url
        .host_str()
        .ok_or_else(|| anyhow!("URL 缺少主机名: {url}"))?;
    let lowered = host.to_ascii_lowercase();
    if lowered == "localhost" || lowered.ends_with(".localhost") {
        bail!("已拦截内网地址请求: {host}");
    }
    if let Ok(ip) = host.parse::<IpAddr>() {
        if is_private_or_local(ip) {
            bail!("已拦截内网地址请求: {host}");
        }
        return Ok(());
    }
    let port = url.port_or_known_default().unwrap_or(80);
    let resolved = tokio::net::lookup_host((host, port))
        .await
        .with_context(|| format!("域名解析失败: {host}"))?;
    for socket in resolved {
        if is_private_or_local(socket.ip()) {
            bail!("已拦截内网地址请求: {host}");
        }
    }
    Ok(())
}

fn is_private_or_local(ip: IpAddr) -> bool {
    match ip {
        IpAddr::V4(ipv4) => {
            let [a, b, ..] = ipv4.octets();
            ipv4.is_loopback()
                || ipv4.is_private()
                || ipv4.is_link_local()
                || ipv4.is_unspecified()
                || (a == 100 && (64..=127).contains(&b))
        }
        IpAddr::V6(ipv6) => {
            ipv6.is_loopback()
                || ipv6.is_unspecified()
                || (ipv6.segments()[0] & 0xfe00) == 0xfc00
                || (ipv6.segments()[0] & 0xffc0) == 0xfe80
                || ipv6
                    .to_ipv4_mapped()
                    .is_some_and(|mapped| is_private_or_local(IpAddr::V4(mapped)))
        }
    }
}

/// 抓单个 URL（不判断状态码，调用方决定如何降级）。
pub async fn fetch_once(
    raw_url: &str,
    headers: &[(String, String)],
    timeout_ms: u64,
) -> Result<FetchOutcome> {
    let url = parse_remote_url(raw_url)?;
    ensure_target_allowed(&url).await?;

    let config = current_http_client_config();
    let client = build_http_client_ex(
        &config,
        BuildHttpClientOptions {
            no_proxy: false,
            timeout: Some(Duration::from_millis(timeout_ms.max(1_000))),
            connect_timeout: Some(CONNECT_TIMEOUT),
            follow_redirects: Some(true),
            // 不覆盖 UA：与插件 `fetch` 一致，需要 UA 的调用方在 headers 里自带。
            user_agent: None,
            http1_only: false,
        },
    )
    .map_err(|error| anyhow!("failed to build http client: {error}"))?;

    let mut request = client.get(url.clone());
    for (name, value) in headers {
        request = request.header(name.as_str(), value.as_str());
    }
    let response = request
        .send()
        .await
        .with_context(|| format!("远端请求失败: {raw_url}"))?;

    let status = response.status().as_u16();
    let content_type = header_text(response.headers(), reqwest::header::CONTENT_TYPE);
    let content_encoding = header_text(response.headers(), reqwest::header::CONTENT_ENCODING);
    let headers = collect_response_headers(response.headers());

    if let Some(length) = response.content_length() {
        if length as usize > MAX_BODY_BYTES {
            bail!("远端响应过大（{length} 字节，上限 {MAX_BODY_BYTES}）: {raw_url}");
        }
    }
    let bytes = response
        .bytes()
        .await
        .with_context(|| format!("读取远端响应失败: {raw_url}"))?
        .to_vec();
    if bytes.len() > MAX_BODY_BYTES {
        bail!(
            "远端响应过大（{} 字节，上限 {MAX_BODY_BYTES}）: {raw_url}",
            bytes.len()
        );
    }

    Ok(FetchOutcome {
        url: url.to_string(),
        status,
        content_type,
        content_encoding,
        bytes,
        headers,
    })
}

/// 按顺序尝试候选 URL，返回第一个 2xx 且非空的结果。
///
/// `accept_error_status = true` 时，非 2xx 也直接返回（调用方按状态码降级，
/// 用于 GitHub Release 这类需要读错误正文的场景）。
pub async fn fetch_candidates(
    urls: &[String],
    headers: &[(String, String)],
    timeout_ms: u64,
    accept_error_status: bool,
) -> Result<FetchOutcome> {
    let candidates = dedup_urls(urls);
    if candidates.is_empty() {
        bail!("URL 不能为空");
    }

    let mut last_error = String::from("没有可用的候选地址");
    for candidate in &candidates {
        match fetch_once(candidate, headers, timeout_ms).await {
            Ok(outcome) => {
                if accept_error_status || (outcome.is_success() && !outcome.bytes.is_empty()) {
                    return Ok(outcome);
                }
                last_error = if outcome.is_success() {
                    format!("空响应: {candidate}")
                } else {
                    format!("HTTP {}: {candidate}", outcome.status)
                };
                tracing::warn!("插件远端通道失败: {last_error}");
            }
            Err(error) => {
                tracing::warn!("插件远端通道失败: {candidate}: {error:#}");
                last_error = format!("{error:#}");
            }
        }
    }

    bail!("所有远端通道都不可用: {last_error}")
}

/// 抓取并解压正文（`.br` / `content-encoding: br` 由服务端解好）。
pub async fn fetch_text(
    url: &str,
    headers: &[(String, String)],
    timeout_ms: u64,
) -> Result<FetchedText> {
    let outcome = fetch_candidates(&[url.to_string()], headers, timeout_ms, false).await?;
    decode_outcome(outcome).await
}

/// 抓取插件资源：多个候选 + 解压。
pub async fn fetch_plugin_resource(
    urls: &[String],
    headers: &[(String, String)],
    timeout_ms: u64,
    accept_error_status: bool,
) -> Result<FetchedText> {
    let outcome = fetch_candidates(urls, headers, timeout_ms, accept_error_status).await?;
    decode_outcome(outcome).await
}

/// 抓取插件调试 bundle（`debugUrl`）的脚本正文。
pub async fn fetch_plugin_bundle(url: &str) -> Result<String> {
    let text = fetch_text(url, &[], DEFAULT_TIMEOUT_MS).await?;
    if text.text.trim().is_empty() {
        bail!("远端插件脚本为空: {url}");
    }
    Ok(text.text)
}

async fn decode_outcome(outcome: FetchOutcome) -> Result<FetchedText> {
    if !outcome.looks_brotli() || outcome.bytes.is_empty() {
        return Ok(FetchedText {
            text: outcome.text(),
            outcome,
            brotli_decoded: false,
        });
    }

    let raw = outcome.bytes.clone();
    let decoded = tokio::task::spawn_blocking(move || brotli_decode(&raw))
        .await
        .context("brotli 解压任务失败")?;
    match decoded
        .and_then(|bytes| String::from_utf8(bytes).context("插件文件不是有效的 UTF-8 文本"))
    {
        Ok(text) => Ok(FetchedText {
            outcome,
            text,
            brotli_decoded: true,
        }),
        Err(error) => {
            // 解压失败时退回原文：调用方还能按错误提示排查，而不是拿到空串。
            tracing::warn!("插件文件 brotli 解压失败: {}: {error:#}", outcome.url);
            Ok(FetchedText {
                text: outcome.text(),
                outcome,
                brotli_decoded: false,
            })
        }
    }
}

fn brotli_decode(bytes: &[u8]) -> Result<Vec<u8>> {
    let mut reader = brotli::reader::Decompressor::new(bytes, 4096);
    let mut out = Vec::new();
    reader
        .read_to_end(&mut out)
        .context("brotli-decompression-failed-data-may-be-corrupted")?;
    Ok(out)
}

/// 云插件列表：与服务端在 Dart 侧 `fetchCloudPluginListWithCdnFallback` 的链路一致。
///
/// - 未指定 `source_url`：自建接口 → 版本指针 + GitHub CDN 镜像 → 直链候选；
/// - 指定 `source_url`：按该地址生成候选（GitHub 地址自动套加速前缀）。
pub async fn fetch_cloud_plugin_list(source_url: &str) -> Result<CloudPluginList> {
    let source = source_url.trim();
    if source.is_empty() {
        return fetch_cloud_plugin_list_default().await;
    }
    let candidates = build_cloud_request_candidates(source);
    fetch_cloud_payload(&candidates, source).await
}

async fn fetch_cloud_plugin_list_default() -> Result<CloudPluginList> {
    let accept = json_accept_header();

    // 1) 自建接口：通常最快，失败不致命。
    if let Ok(outcome) = fetch_once(CLOUD_LIST_API, &accept, DEFAULT_TIMEOUT_MS).await {
        if outcome.is_success() {
            let text = decode_outcome(outcome).await?.text.trim().to_string();
            if !text.is_empty() {
                return Ok(CloudPluginList {
                    url: CLOUD_LIST_API.to_string(),
                    payload: text,
                });
            }
        }
    }

    // 2) 版本指针 + GitHub CDN 镜像：拿不到版本就退回直链候选。
    let version = match fetch_once(CLOUD_LIST_VERSION, &accept, DEFAULT_TIMEOUT_MS).await {
        Ok(outcome) if outcome.is_success() => {
            let parsed: Value = serde_json::from_str(&outcome.text()).unwrap_or(Value::Null);
            parsed
                .get("version")
                .and_then(Value::as_str)
                .map(str::trim)
                .filter(|value| !value.is_empty())
                .unwrap_or("latest")
                .to_string()
        }
        _ => "latest".to_string(),
    };

    for mirror in GH_CDN_MIRRORS {
        let url =
            format!("{mirror}gh/breeze-project-org/Breeze-plugin-list@{version}/plugins_data.json");
        match fetch_once(&url, &accept, DEFAULT_TIMEOUT_MS).await {
            Ok(outcome) if outcome.is_success() => {
                let text = decode_outcome(outcome).await?.text.trim().to_string();
                if !text.is_empty() {
                    return Ok(CloudPluginList { url, payload: text });
                }
            }
            Ok(outcome) => {
                tracing::warn!("云插件列表 CDN 镜像返回 {}: {url}", outcome.status);
            }
            Err(error) => {
                tracing::warn!("云插件列表 CDN 镜像失败: {url}: {error:#}");
            }
        }
    }

    // 3) 直链候选（含 gh-proxy 加速）。
    let candidates = build_cloud_request_candidates(CLOUD_LIST_DIRECT);
    fetch_cloud_payload(&candidates, CLOUD_LIST_DIRECT).await
}

async fn fetch_cloud_payload(candidates: &[String], source: &str) -> Result<CloudPluginList> {
    let accept = json_accept_header();
    let mut last_error = String::from("没有可用的候选地址");
    for candidate in dedup_urls(candidates) {
        match fetch_once(&candidate, &accept, DEFAULT_TIMEOUT_MS).await {
            Ok(outcome) if outcome.is_success() => {
                let text = decode_outcome(outcome).await?.text.trim().to_string();
                if !text.is_empty() {
                    return Ok(CloudPluginList {
                        url: candidate,
                        payload: text,
                    });
                }
                last_error = format!("空响应: {candidate}");
            }
            Ok(outcome) => {
                last_error = format!("HTTP {}: {candidate}", outcome.status);
            }
            Err(error) => {
                last_error = format!("{error:#}");
            }
        }
        tracing::warn!("云插件列表通道失败: {last_error}");
    }
    bail!("所有云端插件列表通道都不可用（{source}）: {last_error}")
}

/// 任意远端地址的候选列表：GitHub 地址自动套 gh-proxy 加速，其它地址只保留原值。
pub fn build_cloud_request_candidates(source_url: &str) -> Vec<String> {
    let source = source_url.trim();
    let mut result = Vec::new();
    if source == CLOUD_LIST_DIRECT {
        result.push(CLOUD_LIST_API.to_string());
    }
    if let Ok(uri) = Url::parse(source) {
        let is_github = matches!(
            uri.host_str().unwrap_or_default(),
            "raw.githubusercontent.com" | "github.com" | "www.github.com"
        );
        if is_github {
            for base in GH_PROXY_MIRRORS {
                result.push(format!("{base}{source}"));
            }
        }
    }
    result.push(source.to_string());
    dedup_urls(&result)
}

/// 插件更新通道的远端版本：npmName 优先，其次 updateUrl（GitHub Release 类）。
pub async fn fetch_latest_version(npm_name: &str, update_url: &str) -> Result<PluginUpdateCheck> {
    let npm = npm_name.trim();
    if !npm.is_empty() {
        return fetch_npm_latest_version(npm).await;
    }
    let url = update_url.trim();
    if url.is_empty() {
        bail!("插件未提供 npmName 或 updateUrl，无法检查更新");
    }
    let (resolved, release) = fetch_release(url).await?;
    let version = release
        .get("tag_name")
        .and_then(Value::as_str)
        .map(str::trim)
        .filter(|value| !value.is_empty())
        .or_else(|| {
            release
                .get("name")
                .and_then(Value::as_str)
                .map(str::trim)
                .filter(|value| !value.is_empty())
        })
        .ok_or_else(|| anyhow!("release 响应缺少 tag_name/name: {url}"))?;
    Ok(PluginUpdateCheck {
        version: version.to_string(),
        channel: "updateUrl",
        url: resolved,
    })
}

/// 按 npmmirror → jsdelivr → npm 官方 的顺序查 latest 版本。
pub async fn fetch_npm_latest_version(npm_name: &str) -> Result<PluginUpdateCheck> {
    let name = npm_name.trim();
    if name.is_empty() {
        bail!("npmName 不能为空");
    }
    let encoded = percent_encode(name);
    let accept = vec![("Accept".to_string(), "application/json".to_string())];

    let mut last_error = String::from("没有可用的候选地址");
    for (base, channel) in NPM_REGISTRIES {
        let url = format!("{base}/{encoded}");
        match fetch_once(&url, &accept, DEFAULT_TIMEOUT_MS).await {
            Ok(outcome) if outcome.is_success() => {
                let parsed: Value = match serde_json::from_str(&outcome.text()) {
                    Ok(value) => value,
                    Err(error) => {
                        last_error = format!("npm 响应不是 JSON: {url}: {error}");
                        continue;
                    }
                };
                let latest = match channel {
                    NpmChannel::DistTags => read_nested_str(&parsed, "dist-tags", "latest"),
                    NpmChannel::Jsdelivr => read_nested_str(&parsed, "tags", "latest"),
                };
                if latest.is_empty() {
                    last_error = format!("未返回 latest 版本: {url}");
                    continue;
                }
                return Ok(PluginUpdateCheck {
                    version: latest,
                    channel: "npm",
                    url,
                });
            }
            Ok(outcome) => {
                last_error = format!("HTTP {}: {url}", outcome.status);
            }
            Err(error) => {
                last_error = format!("{error:#}");
            }
        }
        tracing::warn!("npm latest 查询失败: {last_error}");
    }

    bail!("无法获取 npm latest 版本: {name}, error: {last_error}")
}

/// 抓取 GitHub Release 类 API，自动套 gh-proxy 加速并回退直连。
///
/// 错误文案与 Dart `fetchReleaseData` 保持一致（`HTTP <code> <message>`、
/// `GitHub API 限流`），客户端的中文错误归一逻辑因此不需要改动。
pub async fn fetch_release(update_url: &str) -> Result<(String, Value)> {
    let resolved = update_url.trim();
    if resolved.is_empty() {
        bail!("release URL 不能为空");
    }

    let candidates = if is_github_api_url(resolved) {
        build_release_candidates(resolved)
    } else {
        vec![resolved.to_string()]
    };

    let headers = release_headers();
    let mut first_definitive: Option<String> = None;
    let mut first_not_found: Option<String> = None;
    let mut first_rate_limited: Option<String> = None;
    let mut last_error = String::from("没有可用的候选地址");

    for candidate in candidates {
        let outcome = match fetch_once(&candidate, &headers, DEFAULT_TIMEOUT_MS).await {
            Ok(outcome) => outcome,
            Err(error) => {
                last_error = format!("{error:#}");
                tracing::warn!("release 通道失败: {candidate}: {last_error}");
                continue;
            }
        };
        if outcome.is_success() {
            match serde_json::from_str::<Value>(&outcome.text()) {
                Ok(value) if value.is_object() => return Ok((candidate, value)),
                _ => {
                    last_error = format!("release 响应格式错误: {candidate}");
                }
            }
            continue;
        }

        let body = outcome.text();
        let status = outcome.status;
        match extract_github_api_message(&body) {
            Some(message) => {
                let rate_limited = is_github_rate_limit_response(&outcome, &message);
                let hint = format_rate_limit_reset_hint(&outcome);
                let marker = if rate_limited {
                    "GitHub API 限流"
                } else {
                    message.as_str()
                };
                let separator = if hint.is_empty() { "" } else { " " };
                last_error = format!("HTTP {status} {marker}{separator}{hint}: {candidate}");
                if is_definitive_github_status(status) {
                    first_definitive.get_or_insert_with(|| last_error.clone());
                    if status == 404 && message.to_lowercase().contains("not found") {
                        first_not_found.get_or_insert_with(|| last_error.clone());
                    } else if rate_limited {
                        first_rate_limited.get_or_insert_with(|| last_error.clone());
                    }
                }
            }
            None => last_error = format!("HTTP {status}: {candidate}"),
        }
        tracing::warn!("release 通道 HTTP 异常: {candidate} status={status}");
    }

    let detail = first_not_found
        .or(first_rate_limited)
        .or(first_definitive)
        .unwrap_or(last_error);
    bail!("所有加速通道均失效。末次错误: {detail}")
}

fn build_release_candidates(resolved: &str) -> Vec<String> {
    let repo_path = match resolved.split_once("api.github.com/") {
        Some((_, rest)) => format!("/{rest}"),
        None => resolved.to_string(),
    };
    let is_breeze_latest = resolved == BREEZE_LATEST_RELEASE_URL
        || repo_path == "/repos/breeze-project-org/Breeze/releases/latest";

    let mut candidates = Vec::new();
    if is_breeze_latest {
        candidates.push(BREEZE_LATEST_RELEASE_API.to_string());
    }
    for base in GH_PROXY_MIRRORS {
        candidates.push(format!("{base}https://api.github.com{repo_path}"));
    }
    candidates.push(format!("https://api.github.com{repo_path}"));
    dedup_urls(&candidates)
}

fn release_headers() -> Vec<(String, String)> {
    vec![
        (
            "Accept".to_string(),
            "application/vnd.github+json".to_string(),
        ),
        ("X-GitHub-Api-Version".to_string(), "2022-11-28".to_string()),
        ("User-Agent".to_string(), "Breeze".to_string()),
    ]
}

fn is_github_api_url(raw: &str) -> bool {
    Url::parse(raw.trim())
        .ok()
        .and_then(|url| url.host_str().map(|host| host.to_ascii_lowercase()))
        .is_some_and(|host| host == "api.github.com" || host == "www.api.github.com")
}

/// 从 GitHub Release 类 API 的错误正文提取 `message`。
fn extract_github_api_message(body: &str) -> Option<String> {
    let value: Value = serde_json::from_str(body.trim()).ok()?;
    let message = value.get("message")?.as_str()?.trim().to_string();
    (!message.is_empty()).then_some(message)
}

fn is_definitive_github_status(status: u16) -> bool {
    matches!(status, 401 | 403 | 404 | 422 | 429)
}

fn is_github_rate_limit_response(outcome: &FetchOutcome, message: &str) -> bool {
    if outcome.status == 429 {
        return true;
    }
    if outcome
        .header("retry-after")
        .is_some_and(|value| !value.trim().is_empty())
    {
        return true;
    }
    if let Some(remaining) = outcome.header("x-ratelimit-remaining") {
        if remaining
            .trim()
            .parse::<i64>()
            .is_ok_and(|value| value <= 0)
        {
            return true;
        }
    }
    if outcome.status != 403 {
        return false;
    }
    let lower = message.to_lowercase();
    [
        "rate limit",
        "rate-limit",
        "ratelimit",
        "abuse",
        "too many requests",
    ]
    .iter()
    .any(|marker| lower.contains(marker))
        || (lower.contains("exceeded") && lower.contains("limit"))
}

/// `n 分钟后重试` 提示（`x-ratelimit-reset` 秒时间戳或 `retry-after` 秒数）。
fn format_rate_limit_reset_hint(outcome: &FetchOutcome) -> String {
    if let Some(seconds) = outcome
        .header("retry-after")
        .and_then(|value| value.trim().parse::<i64>().ok())
        .filter(|value| *value > 0)
    {
        return format!("约 {} 分钟后可重试", (seconds + 59) / 60);
    }
    let Some(reset) = outcome
        .header("x-ratelimit-reset")
        .and_then(|value| value.trim().parse::<i64>().ok())
        .filter(|value| *value > 0)
    else {
        return String::new();
    };
    let now = std::time::SystemTime::now()
        .duration_since(std::time::UNIX_EPOCH)
        .map(|duration| duration.as_secs() as i64)
        .unwrap_or(0);
    let wait = reset - now;
    if wait <= 0 {
        return String::new();
    }
    format!("约 {} 分钟后可重试", (wait + 59) / 60)
}

fn read_nested_str(value: &Value, group: &str, key: &str) -> String {
    value
        .get(group)
        .and_then(|node| node.get(key))
        .and_then(Value::as_str)
        .map(str::trim)
        .unwrap_or_default()
        .to_string()
}

fn json_accept_header() -> Vec<(String, String)> {
    vec![(
        "Accept".to_string(),
        "application/json, text/plain, */*".to_string(),
    )]
}

fn header_text(headers: &reqwest::header::HeaderMap, name: reqwest::header::HeaderName) -> String {
    headers
        .get(name)
        .and_then(|value| value.to_str().ok())
        .unwrap_or_default()
        .to_string()
}

/// 只保留限流判定会用到的响应头，避免把整张头表回传给客户端。
fn collect_response_headers(headers: &reqwest::header::HeaderMap) -> Vec<(String, String)> {
    const KEEP: [&str; 3] = ["x-ratelimit-remaining", "x-ratelimit-reset", "retry-after"];
    let mut collected = Vec::new();
    for (name, value) in headers {
        let key = name.as_str().to_ascii_lowercase();
        if KEEP.contains(&key.as_str()) {
            if let Ok(text) = value.to_str() {
                collected.push((key, text.to_string()));
            }
        }
    }
    collected
}

fn dedup_urls(urls: &[String]) -> Vec<String> {
    let mut result: Vec<String> = Vec::new();
    for url in urls {
        let trimmed = url.trim();
        if trimmed.is_empty() || result.iter().any(|item| item == trimmed) {
            continue;
        }
        result.push(trimmed.to_string());
    }
    result
}

/// 只对 URL 的一段做百分号编码（npm 包名可能带 `/` 与 `@`）。
fn percent_encode(raw: &str) -> String {
    let mut out = String::with_capacity(raw.len());
    for byte in raw.bytes() {
        match byte {
            b'A'..=b'Z' | b'a'..=b'z' | b'0'..=b'9' | b'-' | b'.' | b'_' | b'~' => {
                out.push(byte as char);
            }
            other => out.push_str(&format!("%{other:02X}")),
        }
    }
    out
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn scheme_is_restricted_to_http_and_https() {
        assert!(parse_remote_url("https://example.com/a.js").is_ok());
        assert!(parse_remote_url("http://example.com/a.js").is_ok());
        assert!(parse_remote_url("file:///etc/passwd").is_err());
        assert!(parse_remote_url("  ").is_err());
        assert!(parse_remote_url("not-a-url").is_err());
    }

    #[test]
    fn candidates_add_github_proxy_and_keep_direct_url() {
        let candidates =
            build_cloud_request_candidates("https://raw.githubusercontent.com/a/b/main/c.json");
        assert_eq!(candidates.len(), GH_PROXY_MIRRORS.len() + 1);
        assert!(candidates[0].starts_with(GH_PROXY_MIRRORS[0]));
        assert_eq!(
            candidates.last().unwrap(),
            "https://raw.githubusercontent.com/a/b/main/c.json"
        );
    }

    #[test]
    fn cloud_list_direct_url_prefers_self_hosted_api() {
        let candidates = build_cloud_request_candidates(CLOUD_LIST_DIRECT);
        assert_eq!(candidates[0], CLOUD_LIST_API);
        assert_eq!(candidates.last().unwrap(), CLOUD_LIST_DIRECT);
    }

    #[test]
    fn release_candidates_use_proxy_chain_for_github_api() {
        let candidates = build_release_candidates(BREEZE_LATEST_RELEASE_URL);
        assert_eq!(candidates[0], BREEZE_LATEST_RELEASE_API);
        assert!(
            candidates.iter().any(|url| url
                == "https://api.github.com/repos/breeze-project-org/Breeze/releases/latest")
        );
    }

    #[test]
    fn rate_limit_detection_matches_dart_semantics() {
        let outcome = FetchOutcome {
            url: "https://api.github.com/x".to_string(),
            status: 403,
            content_type: String::new(),
            content_encoding: String::new(),
            bytes: Vec::new(),
            headers: vec![("x-ratelimit-remaining".to_string(), "0".to_string())],
        };
        assert!(is_github_rate_limit_response(&outcome, "Forbidden"));
        assert!(is_github_rate_limit_response(
            &FetchOutcome {
                status: 403,
                headers: vec![],
                ..outcome.clone()
            },
            "API rate limit exceeded"
        ));
        assert!(!is_github_rate_limit_response(
            &FetchOutcome {
                status: 404,
                headers: vec![],
                ..outcome
            },
            "Not Found"
        ));
    }

    #[test]
    fn percent_encoding_escapes_slashes_and_scopes() {
        assert_eq!(percent_encode("@scope/pkg"), "%40scope%2Fpkg");
        assert_eq!(percent_encode("breeze-plugin"), "breeze-plugin");
    }

    #[test]
    fn nested_version_lookup_handles_both_channels() {
        let value: Value = serde_json::json!({
            "dist-tags": {"latest": "1.2.3"},
            "tags": {"latest": "4.5.6"},
        });
        assert_eq!(read_nested_str(&value, "dist-tags", "latest"), "1.2.3");
        assert_eq!(read_nested_str(&value, "tags", "latest"), "4.5.6");
        assert_eq!(read_nested_str(&value, "nope", "latest"), "");
    }

    #[test]
    fn github_error_message_is_extracted() {
        assert_eq!(
            extract_github_api_message(r#"{"message":"Not Found"}"#),
            Some("Not Found".to_string())
        );
        assert_eq!(extract_github_api_message("<html>404</html>"), None);
    }
}
