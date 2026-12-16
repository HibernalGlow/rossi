//! 共享 WebDAV 客户端。
//!
//! App（`windcore` 经 FRB 暴露）与 `breeze-server` 都走这一份实现：
//! - 客户端复用进程级 HTTP 配置（代理 / DoH / TLS 校验 / 内网放行），
//!   因此服务端的网络设置同样作用于服务端云同步；
//! - 目录探测与创建、递归列目录、带重试的下载、删除都在这里，
//!   上层只按语义调用，不重复写 WebDAV 细节。

use anyhow::{Result, anyhow};
use reqwest::header::CONTENT_TYPE;
use reqwest::{Method, Response};
use reqwest_dav::Depth;
use reqwest_dav::types::list_cmd::{ListMultiStatus, ListResponse};
use reqwest_middleware::{ClientWithMiddleware, RequestBuilder};
use rquickjs_playground::{
    BuildHttpClientOptions, build_http_client_ex, current_http_client_config,
};
use std::collections::{HashSet, VecDeque};
use std::fmt::{Display, Formatter};
use std::time::Duration;

/// WebDAV 返回了非 2xx 状态码。
#[derive(Debug)]
pub struct WebDavStatusError(pub u16);

impl Display for WebDavStatusError {
    fn fmt(&self, formatter: &mut Formatter<'_>) -> std::fmt::Result {
        write!(formatter, "WebDAV returned HTTP status {}", self.0)
    }
}

impl std::error::Error for WebDavStatusError {}

/// 一个已配置好的 WebDAV 客户端。
#[derive(Clone)]
pub struct WebDavClient {
    agent: ClientWithMiddleware,
    host: String,
    username: String,
    password: String,
}

impl WebDavClient {
    /// 按主机名 / 凭据构造客户端；参数不完整时直接报错。
    pub fn new(host: &str, username: &str, password: &str) -> Result<Self> {
        if host.trim().is_empty() || username.trim().is_empty() || password.is_empty() {
            return Err(anyhow!(rquickjs_playground::tr!(
                "webdav-configuration-incomplete"
            )));
        }

        // 复用全局 HTTP 配置：代理（HTTP / SOCKS5）、TLS 校验开关与超时统一生效。
        let agent = build_http_client_ex(
            &current_http_client_config(),
            BuildHttpClientOptions {
                no_proxy: false,
                timeout: Some(Duration::from_secs(120)),
                connect_timeout: Some(Duration::from_secs(10)),
                follow_redirects: Some(true),
                user_agent: None,
                http1_only: false,
            },
        )
        .map_err(|e| {
            anyhow!(rquickjs_playground::tr!(
                "failed-to-build-http-client",
                e = e
            ))
        })?;

        Ok(Self {
            agent,
            host: host.trim().to_string(),
            username: username.trim().to_string(),
            password: password.to_string(),
        })
    }

    fn start_request(&self, method: Method, path: &str) -> RequestBuilder {
        let url = format!(
            "{}/{}",
            self.host.trim_end_matches('/'),
            path.trim_start_matches('/')
        );
        self.agent
            .request(method, url)
            .basic_auth(&self.username, Some(&self.password))
    }

    async fn get_raw(&self, path: &str) -> Result<Response> {
        self.start_request(Method::GET, path)
            .send()
            .await
            .map_err(|e| anyhow!(e))
    }

    async fn delete_raw(&self, path: &str) -> Result<Response> {
        self.start_request(Method::DELETE, path)
            .send()
            .await
            .map_err(|e| anyhow!(e))
    }

    async fn mkcol_raw(&self, path: &str) -> Result<Response> {
        self.start_request(
            Method::from_bytes(b"MKCOL").expect("MKCOL is a valid method"),
            path,
        )
        .send()
        .await
        .map_err(|e| anyhow!(e))
    }

    async fn list_raw(&self, path: &str, depth: Depth) -> Result<Response> {
        let depth = match depth {
            Depth::Number(value) => value.to_string(),
            Depth::Infinity => "infinity".to_string(),
        };
        let body = r#"<?xml version="1.0" encoding="utf-8" ?>
            <D:propfind xmlns:D="DAV:">
                <D:allprop/>
            </D:propfind>
        "#;
        let response = self
            .start_request(
                Method::from_bytes(b"PROPFIND").expect("PROPFIND is a valid method"),
                path,
            )
            .header("depth", depth)
            .header(CONTENT_TYPE, "text/xml; charset=\"utf-8\"")
            .body(body)
            .send()
            .await
            .map_err(|e| anyhow!(e))?;
        Ok(response)
    }

    /// 列目录；非 2xx 状态码会带上状态码返回错误，便于调用方区分 404 / 409。
    pub async fn list(&self, path: &str, depth: Depth) -> Result<Vec<ListResponse>> {
        let response = self.list_raw(path, depth).await?;
        let status = response.status();
        if !status.is_success() {
            return Err(WebDavStatusError(status.as_u16()).into());
        }
        let body = response.text().await?;
        Ok(serde_xml_rs::from_str::<ListMultiStatus>(&strip_xml_ns(&body))?.responses)
    }

    /// 探活：能列出根目录即视为可用。
    pub async fn test_connection(&self) -> Result<()> {
        self.list("/", Depth::Number(0)).await.map_err(|e| {
            anyhow!(rquickjs_playground::tr!(
                "webdav-connection-test-failed",
                e = e
            ))
        })?;
        Ok(())
    }

    /// 确保目录存在（PROPFIND 探测 + MKCOL 兜底）。
    pub async fn ensure_directory(&self, dir_path: &str) -> Result<()> {
        match self.list_raw(dir_path, Depth::Number(0)).await {
            Ok(response) => {
                let code = response.status().as_u16();
                if matches!(code, 200 | 207 | 301 | 302 | 403 | 405) {
                    return Ok(());
                }
            }
            _ => {}
        }

        match self.mkcol_raw(dir_path).await {
            Ok(response) => {
                let code = response.status().as_u16();
                if matches!(code, 201 | 204 | 405 | 301 | 302) {
                    Ok(())
                } else {
                    Err(anyhow!(rquickjs_playground::tr!(
                        "directory-creation-failed-status-code",
                        code = code
                    )))
                }
            }
            Err(e) => Err(anyhow!(rquickjs_playground::tr!(
                "directory-creation-failed",
                e = e
            ))),
        }
    }

    /// GET 一个文件；404 返回 `Ok(None)`，其余非 200/206 视为错误。
    pub async fn get_optional(&self, path: &str) -> Result<Option<Vec<u8>>> {
        let response = self.get_raw(path).await?;
        if response.status().as_u16() == 404 {
            return Ok(None);
        }
        let bytes = download_file_with_retry(self, path).await?;
        Ok(Some(bytes))
    }

    /// PUT 一个文件。
    pub async fn put(&self, path: &str, data: Vec<u8>, content_type: &str) -> Result<()> {
        let request = self
            .start_request(Method::PUT, path)
            .header(CONTENT_TYPE, content_type)
            .body(data);
        let response = request
            .send()
            .await
            .map_err(|e| anyhow!(rquickjs_playground::tr!("file-upload-failed", e = e)))?;
        let code = response.status().as_u16();
        if code == 201 || code == 204 || code == 200 {
            Ok(())
        } else {
            Err(anyhow!(rquickjs_playground::tr!(
                "file-upload-failed-status-code",
                code = code
            )))
        }
    }

    /// 删除一组路径（自动按深度倒序、去重，404 忽略）。
    pub async fn delete_paths(&self, paths: &[String]) -> Result<()> {
        let mut normalized: Vec<String> = paths
            .iter()
            .filter_map(|path| normalize_remote_path(path).ok())
            .collect();
        normalized.sort_by(|a, b| {
            let a_depth = path_depth(a);
            let b_depth = path_depth(b);
            if a_depth == b_depth {
                b.cmp(a)
            } else {
                b_depth.cmp(&a_depth)
            }
        });
        normalized.dedup();

        for path in normalized {
            let response = self
                .delete_raw(&path)
                .await
                .map_err(|e| anyhow!(rquickjs_playground::tr!("file-deletion-failed", e = e)))?;
            let code = response.status().as_u16();
            if code == 404 {
                continue;
            }
            if !(code == 200 || code == 202 || code == 204) {
                return Err(anyhow!(rquickjs_playground::tr!(
                    "file-deletion-failed-status-code",
                    code = code
                )));
            }
        }
        Ok(())
    }

    /// 递归列出若干根目录下的全部条目（目录以 `/` 结尾，与 Dart 适配器一致）。
    pub async fn list_managed_files(&self, roots: &[String]) -> Result<Vec<String>> {
        let mut pending_dirs: VecDeque<String> = roots.iter().cloned().collect();
        let mut visited_dirs = HashSet::new();
        let mut paths = HashSet::new();

        while let Some(current_dir) = pending_dirs.pop_front() {
            let current_dir = normalize_remote_path(&current_dir)?;
            if current_dir.is_empty() || !visited_dirs.insert(current_dir.clone()) {
                continue;
            }

            let entries = match self
                .list(&directory_request_path(&current_dir), Depth::Number(1))
                .await
            {
                Ok(entries) => entries,
                Err(error)
                    if matches!(
                        error.downcast_ref::<WebDavStatusError>(),
                        Some(status) if status.0 == 404 || status.0 == 409
                    ) =>
                {
                    Vec::new()
                }
                Err(e) => {
                    return Err(anyhow!(rquickjs_playground::tr!(
                        "webdav-service-request-failed",
                        e = e
                    )));
                }
            };
            for entry in entries {
                let normalized = normalize_managed_href(&entry.href, roots)?;
                if roots.iter().any(|root| *root == normalized) {
                    continue;
                }

                let is_directory = is_directory_entry(&entry, &normalized);
                paths.insert(normalized.clone());
                if is_directory {
                    pending_dirs.push_back(normalized);
                }
            }
        }

        let mut result: Vec<String> = paths.into_iter().collect();
        result.sort();
        Ok(result)
    }
}

/// 去掉 XML 里的命名空间前缀，`serde-xml-rs` 才能解析带 `D:` 的 DAV 响应。
pub fn strip_xml_ns(xml: &str) -> String {
    let bytes = xml.as_bytes();
    let mut out = String::with_capacity(xml.len());
    let mut i = 0;
    while i < bytes.len() {
        if bytes[i] != b'<' {
            let next = xml[i..]
                .find('<')
                .map(|offset| i + offset)
                .unwrap_or(xml.len());
            out.push_str(&xml[i..next]);
            i = next;
            continue;
        }
        let mut j = i + 1;
        let mut closing = false;
        if j < bytes.len() && bytes[j] == b'/' {
            closing = true;
            j += 1;
        }
        let name_start = j;
        while j < bytes.len() {
            let c = bytes[j];
            if c.is_ascii_alphanumeric() || c == b'_' || c == b'-' || c == b'.' || c == b':' {
                j += 1;
            } else {
                break;
            }
        }
        let name = &xml[name_start..j];
        if name.is_empty() {
            let end = xml[i..]
                .find('>')
                .map(|offset| i + offset + 1)
                .unwrap_or(xml.len());
            out.push_str(&xml[i..end]);
            i = end;
            continue;
        }
        out.push('<');
        if closing {
            out.push('/');
        }
        if let Some(pos) = name.find(':') {
            out.push_str(&name[pos + 1..]);
        } else {
            out.push_str(name);
        }
        i = j;
    }
    out
}

/// 归一化成以 `/` 开头、无重复斜杠、无尾斜杠的绝对路径。
pub fn normalize_remote_path(remote_path: &str) -> Result<String> {
    let trimmed = remote_path.trim();
    if trimmed.is_empty() {
        return Err(anyhow!(rquickjs_playground::tr!(
            "remote-path-cannot-be-empty"
        )));
    }

    let raw_path = if let Ok(url) = url::Url::parse(trimmed) {
        url.path().to_string()
    } else {
        trimmed.to_string()
    };
    let mut normalized = raw_path.replace('\\', "/");
    while normalized.contains("//") {
        normalized = normalized.replace("//", "/");
    }
    if !normalized.starts_with('/') {
        normalized = format!("/{normalized}");
    }
    if normalized.len() > 1 && normalized.ends_with('/') {
        normalized.pop();
    }
    Ok(normalized)
}

/// 把任意路径收敛到同步根目录之下（已在受管根目录内则原样返回）。
pub fn normalize_any_managed_path(remote_path: &str, roots: &[String]) -> Result<String> {
    let normalized = normalize_remote_path(remote_path)?;
    for root in roots {
        if normalized == format!("/{root}") || normalized.starts_with(&format!("/{root}/")) {
            return Ok(normalized);
        }
    }
    let primary = roots.first().cloned().unwrap_or_default();
    Ok(format!("/{primary}/{}", normalized.trim_start_matches('/')))
}

/// 把服务器返回的 href 裁剪到某个受管根目录的相对位置。
pub fn normalize_managed_href(href: &str, roots: &[String]) -> Result<String> {
    let normalized = normalize_remote_path(href)?;
    for root in roots {
        if let Some(stripped) = strip_to_managed_root(&normalized, root) {
            return Ok(stripped);
        }
    }
    Ok(normalized)
}

/// 若 `path` 落在 `root` 下，返回 `path` 从 root 起点开始的部分。
pub fn strip_to_managed_root(path: &str, root: &str) -> Option<String> {
    if root.is_empty() {
        return None;
    }

    let root = if root.starts_with('/') {
        root.to_string()
    } else {
        format!("/{root}")
    };
    let root = root.trim_end_matches('/').to_string();

    if path == root {
        return Some(root);
    }

    let needle = format!("{root}/");
    path.find(&needle)
        .map(|index| path[index..].to_string())
        .or_else(|| path.rfind(&needle).map(|index| path[index..].to_string()))
}

pub fn path_depth(remote_path: &str) -> usize {
    remote_path
        .split('/')
        .filter(|part| !part.is_empty())
        .count()
}

/// 目录 PROPFIND 目标路径：带尾斜杠。
pub fn directory_request_path(path: &str) -> String {
    let normalized = path.trim_end_matches('/');
    if normalized.is_empty() {
        "/".to_string()
    } else {
        format!("{normalized}/")
    }
}

fn is_directory_entry(entry: &ListResponse, normalized_href: &str) -> bool {
    if normalized_href.ends_with('/') {
        return true;
    }

    entry.prop_stat.iter().any(|prop_stat| {
        prop_stat.status.starts_with("HTTP/1.1 2")
            && prop_stat.prop.resource_type.collection.is_some()
    })
}

async fn download_file_with_retry(client: &WebDavClient, request_path: &str) -> Result<Vec<u8>> {
    const MAX_RETRIES: usize = 3;

    for _ in 0..MAX_RETRIES {
        let response = client
            .get_raw(request_path)
            .await
            .map_err(|e| anyhow!(rquickjs_playground::tr!("file-download-failed", e = e)))?;
        let code = response.status().as_u16();
        if code == 200 || code == 206 {
            let bytes = response
                .bytes()
                .await
                .map_err(|e| anyhow!(rquickjs_playground::tr!("file-download-failed", e = e)))?;
            return Ok(bytes.to_vec());
        }
        if code == 404 {
            return Err(anyhow!(rquickjs_playground::tr!(
                "file-does-not-exist-status-code",
                code = code
            )));
        }
        if code == 409 || code == 423 || code == 429 || code >= 500 {
            tokio::time::sleep(Duration::from_secs(2)).await;
            continue;
        }
        return Err(anyhow!(rquickjs_playground::tr!(
            "file-download-failed-status-code",
            code = code
        )));
    }

    Err(anyhow!(rquickjs_playground::tr!(
        "file-download-failed-retry-attempts-exhausted"
    )))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn normalizes_paths_to_absolute_form() {
        assert_eq!(normalize_remote_path("a//b/").unwrap(), "/a/b");
        assert_eq!(
            normalize_remote_path("https://x.dev/sync/root/file.bin").unwrap(),
            "/sync/root/file.bin"
        );
        assert!(normalize_remote_path("   ").is_err());
    }

    #[test]
    fn managed_paths_stay_under_the_sync_root() {
        let roots = vec!["Breeze_v1".to_string(), "Breeze".to_string()];
        assert_eq!(
            normalize_any_managed_path("comic.md5", &roots).unwrap(),
            "/Breeze_v1/comic.md5"
        );
        assert_eq!(
            normalize_any_managed_path("/Breeze/legacy.bin", &roots).unwrap(),
            "/Breeze/legacy.bin"
        );
    }

    #[test]
    fn hrefs_are_trimmed_to_the_managed_root() {
        let roots = vec!["Breeze_v1".to_string()];
        assert_eq!(
            normalize_managed_href("/dav/Breeze_v1/comic.md5", &roots).unwrap(),
            "/Breeze_v1/comic.md5"
        );
        assert_eq!(
            normalize_managed_href("/dav/other/x.bin", &roots).unwrap(),
            "/dav/other/x.bin"
        );
    }

    #[test]
    fn xml_namespace_prefixes_are_stripped() {
        let xml =
            r#"<?xml version="1.0"?><D:multistatus xmlns:D="DAV:"><D:response/></D:multistatus>"#;
        let stripped = strip_xml_ns(xml);
        assert!(stripped.contains("<multistatus"));
        assert!(stripped.contains("<response"));
        assert!(!stripped.contains("D:"));
    }

    #[test]
    fn directory_paths_keep_a_trailing_slash() {
        assert_eq!(directory_request_path("/a/b"), "/a/b/");
        assert_eq!(directory_request_path(""), "/");
    }
}
