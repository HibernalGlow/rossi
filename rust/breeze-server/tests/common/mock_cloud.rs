//! 云同步集成测试用的本地 mock：一个最小 WebDAV 服务 + 一个最小 S3 服务。
//!
//! 都跑在 `127.0.0.1:0`（随机端口）上，仅实现同步真正用到的那几个动词，
//! 因此可以在完全离线的环境里端到端验证「上传 → 下载 → 合并」与 SigV4 请求。

#![allow(dead_code)]

use std::collections::BTreeMap;
use std::net::SocketAddr;
use std::sync::{Arc, Mutex};

use axum::Router;
use axum::body::Bytes;
use axum::extract::{Request, State};
use axum::http::{Method, StatusCode, header};
use axum::response::{IntoResponse, Response};
use axum::routing::any;

/// 内存文件表：`/Breeze_v1/comic_1.bin` → 字节。
pub type Files = Arc<Mutex<BTreeMap<String, Vec<u8>>>>;

/// 一个已启动的 mock 服务。
pub struct MockCloud {
    pub base_url: String,
    pub files: Files,
}

impl MockCloud {
    /// 已写入的文件键（排序后，便于断言）。
    pub fn keys(&self) -> Vec<String> {
        self.files
            .lock()
            .map(|files| files.keys().cloned().collect())
            .unwrap_or_default()
    }

    /// 某个键的内容。
    pub fn get(&self, key: &str) -> Option<Vec<u8>> {
        self.files
            .lock()
            .ok()
            .and_then(|files| files.get(key).cloned())
    }

    /// 直接塞入一个文件（模拟「别的设备已经上传过」）。
    pub fn put(&self, key: &str, bytes: Vec<u8>) {
        if let Ok(mut files) = self.files.lock() {
            files.insert(normalize(key), bytes);
        }
    }

    pub fn remove(&self, key: &str) {
        if let Ok(mut files) = self.files.lock() {
            files.remove(&normalize(key));
        }
    }
}

fn normalize(path: &str) -> String {
    let mut value = path.replace('\\', "/");
    while value.contains("//") {
        value = value.replace("//", "/");
    }
    if !value.starts_with('/') {
        value.insert(0, '/');
    }
    if value.len() > 1 && value.ends_with('/') {
        value.pop();
    }
    value
}

/// 绑定一个随机端口，返回 `(listener, address)`。
async fn bind() -> (tokio::net::TcpListener, SocketAddr) {
    let listener = tokio::net::TcpListener::bind("127.0.0.1:0")
        .await
        .expect("bind mock listener");
    let address = listener.local_addr().expect("mock address");
    (listener, address)
}

// ---------------------------------------------------------------------------
// WebDAV
// ---------------------------------------------------------------------------

/// 启动一个最小 WebDAV 服务。
pub async fn spawn_webdav() -> MockCloud {
    let files: Files = Arc::new(Mutex::new(BTreeMap::new()));
    let app = Router::new()
        .fallback(any(webdav_handler))
        .with_state(files.clone());
    let (listener, address) = bind().await;
    tokio::spawn(async move {
        let _ = axum::serve(listener, app).await;
    });
    MockCloud {
        base_url: format!("http://{address}"),
        files,
    }
}

async fn webdav_handler(State(files): State<Files>, request: Request) -> Response {
    let method = request.method().clone();
    let path = normalize(request.uri().path());
    let depth = request
        .headers()
        .get("depth")
        .and_then(|value| value.to_str().ok())
        .unwrap_or("0")
        .to_string();

    // 基本认证必须有（客户端一定会带）。
    let authorized = request
        .headers()
        .get(header::AUTHORIZATION)
        .and_then(|value| value.to_str().ok())
        .map(|value| value.starts_with("Basic "))
        .unwrap_or(false);
    if !authorized {
        return (StatusCode::UNAUTHORIZED, "missing basic auth").into_response();
    }

    let body = axum::body::to_bytes(request.into_body(), usize::MAX)
        .await
        .unwrap_or_default();

    if method == Method::from_bytes(b"PROPFIND").unwrap() {
        return propfind(&files, &path, &depth);
    }
    if method == Method::from_bytes(b"MKCOL").unwrap() {
        return StatusCode::CREATED.into_response();
    }

    match method {
        Method::GET => match files.lock().ok().and_then(|f| f.get(&path).cloned()) {
            Some(bytes) => (StatusCode::OK, bytes).into_response(),
            None => (StatusCode::NOT_FOUND, "missing").into_response(),
        },
        Method::PUT => {
            if let Ok(mut map) = files.lock() {
                map.insert(path, body.to_vec());
            }
            StatusCode::CREATED.into_response()
        }
        Method::DELETE => {
            if let Ok(mut map) = files.lock() {
                let prefix = format!("{path}/");
                let stale: Vec<String> = map
                    .keys()
                    .filter(|key| **key == path || key.starts_with(&prefix))
                    .cloned()
                    .collect();
                if stale.is_empty() {
                    return StatusCode::NOT_FOUND.into_response();
                }
                for key in stale {
                    map.remove(&key);
                }
            }
            StatusCode::NO_CONTENT.into_response()
        }
        _ => StatusCode::METHOD_NOT_ALLOWED.into_response(),
    }
}

fn propfind(files: &Files, path: &str, depth: &str) -> Response {
    let entries: Vec<(String, bool)> = {
        let Ok(map) = files.lock() else {
            return StatusCode::INTERNAL_SERVER_ERROR.into_response();
        };
        // 任一键以 `path/` 开头，就说明这个目录存在（即使它下面只有文件）。
        let mut exists = path == "/";
        let mut result: Vec<(String, bool)> = Vec::new();
        for key in map.keys() {
            if key == path {
                exists = true;
            }
            if let Some(rest) = key.strip_prefix(&format!("{path}/")) {
                exists = true;
                match rest.split_once('/') {
                    Some((dir, _)) => {
                        let child = format!("{path}/{dir}");
                        if !result.iter().any(|(name, _)| *name == child) {
                            result.push((child, true));
                        }
                    }
                    None => result.push((key.clone(), false)),
                }
            }
        }
        if !exists {
            return (StatusCode::NOT_FOUND, "missing dir").into_response();
        }
        if path == "/" {
            // 根目录：把顶层目录也报出来。
            let top: Vec<String> = map
                .keys()
                .filter_map(|key| {
                    let trimmed = key.trim_start_matches('/');
                    trimmed.split('/').next().map(|name| format!("/{name}"))
                })
                .collect();
            for dir in top {
                if !path.eq(&dir) && !result.iter().any(|(name, _)| *name == dir) {
                    result.push((dir, true));
                }
            }
        }
        result
    };

    let mut xml = String::from(
        "<?xml version=\"1.0\" encoding=\"utf-8\"?>\n<D:multistatus xmlns:D=\"DAV:\">",
    );
    let mut push_entry = |href: &str, is_dir: bool| {
        xml.push_str("<D:response><D:href>");
        xml.push_str(href);
        if is_dir && !href.ends_with('/') {
            xml.push('/');
        }
        xml.push_str("</D:href><D:propstat><D:prop><D:resourcetype>");
        if is_dir {
            xml.push_str("<D:collection/>");
        }
        xml.push_str("</D:resourcetype></D:prop>");
        xml.push_str("<D:status>HTTP/1.1 200 OK</D:status></D:propstat></D:response>");
    };

    push_entry(path, true);
    if depth != "0" {
        for (child, is_dir) in entries {
            push_entry(&child, is_dir);
        }
    }
    xml.push_str("</D:multistatus>");

    (
        StatusCode::MULTI_STATUS,
        [(header::CONTENT_TYPE, "application/xml; charset=utf-8")],
        xml,
    )
        .into_response()
}

// ---------------------------------------------------------------------------
// S3
// ---------------------------------------------------------------------------

/// 启动一个最小 S3 服务（path-style）。
pub async fn spawn_s3(bucket: &str) -> MockCloud {
    let files: Files = Arc::new(Mutex::new(BTreeMap::new()));
    let app = Router::new()
        .fallback(any(s3_handler))
        .with_state((files.clone(), bucket.to_string()));
    let (listener, address) = bind().await;
    tokio::spawn(async move {
        let _ = axum::serve(listener, app).await;
    });
    MockCloud {
        base_url: format!("http://{address}"),
        files,
    }
}

async fn s3_handler(State((files, bucket)): State<(Files, String)>, request: Request) -> Response {
    let method = request.method().clone();
    let path = normalize(request.uri().path());
    let query = request.uri().query().unwrap_or_default().to_string();

    // SigV4 头必须存在且格式正确。
    let authorized = request
        .headers()
        .get(header::AUTHORIZATION)
        .and_then(|value| value.to_str().ok())
        .map(|value| value.starts_with("AWS4-HMAC-SHA256 Credential="))
        .unwrap_or(false);
    if !authorized {
        return (
            StatusCode::FORBIDDEN,
            "<Error><Code>AccessDenied</Code></Error>",
        )
            .into_response();
    }
    if !request
        .headers()
        .get("x-amz-content-sha256")
        .and_then(|value| value.to_str().ok())
        .is_some_and(|value| !value.is_empty())
    {
        return (
            StatusCode::BAD_REQUEST,
            "<Error><Code>InvalidRequest</Code></Error>",
        )
            .into_response();
    }

    let bucket_path = format!("/{bucket}");
    let body = axum::body::to_bytes(request.into_body(), usize::MAX)
        .await
        .unwrap_or_default();

    if method == Method::HEAD {
        return if path == bucket_path || path == "/" {
            StatusCode::OK.into_response()
        } else {
            StatusCode::NOT_FOUND.into_response()
        };
    }

    if path == bucket_path || path == "/" {
        if method == Method::POST && query.contains("delete") {
            let mut removed = 0usize;
            if let Ok(mut map) = files.lock() {
                for key in extract_xml(&String::from_utf8_lossy(&body), "Key") {
                    if map.remove(&format!("/{key}")).is_some() {
                        removed += 1;
                    }
                }
            }
            let _ = removed;
            return (StatusCode::OK, "<DeleteResult/>").into_response();
        }
        if method == Method::GET && query.contains("list-type=2") {
            let prefix = query_value(&query, "prefix").unwrap_or_default();
            let keys: Vec<String> = files
                .lock()
                .map(|map| {
                    map.keys()
                        .filter(|key| key.trim_start_matches('/').starts_with(&prefix))
                        .map(|key| key.trim_start_matches('/').to_string())
                        .collect()
                })
                .unwrap_or_default();
            let mut xml = String::from("<ListBucketResult><IsTruncated>false</IsTruncated>");
            for key in keys {
                xml.push_str(&format!("<Contents><Key>{key}</Key></Contents>"));
            }
            xml.push_str("</ListBucketResult>");
            return (StatusCode::OK, xml).into_response();
        }
        return StatusCode::METHOD_NOT_ALLOWED.into_response();
    }

    let Some(key) = path.strip_prefix(&format!("{bucket_path}/")) else {
        return (
            StatusCode::BAD_REQUEST,
            "<Error><Code>InvalidPath</Code></Error>",
        )
            .into_response();
    };

    match method {
        Method::GET => match files.lock().ok().and_then(|f| f.get(&path).cloned()) {
            Some(bytes) => (StatusCode::OK, bytes).into_response(),
            None => (
                StatusCode::NOT_FOUND,
                "<Error><Code>NoSuchKey</Code></Error>",
            )
                .into_response(),
        },
        Method::PUT => {
            if let Ok(mut map) = files.lock() {
                map.insert(path.clone(), body.to_vec());
            }
            let _ = key;
            (
                StatusCode::OK,
                [(header::ETAG, "\"mock-etag\"")],
                Bytes::new(),
            )
                .into_response()
        }
        _ => StatusCode::METHOD_NOT_ALLOWED.into_response(),
    }
}

fn query_value(query: &str, name: &str) -> Option<String> {
    for pair in query.split('&') {
        let (key, value) = pair.split_once('=')?;
        if key == name {
            return Some(percent_decode(value));
        }
    }
    None
}

fn percent_decode(raw: &str) -> String {
    let bytes = raw.as_bytes();
    let mut out = Vec::with_capacity(bytes.len());
    let mut index = 0;
    while index < bytes.len() {
        if bytes[index] == b'%' && index + 2 < bytes.len() {
            let hex = std::str::from_utf8(&bytes[index + 1..index + 3]).unwrap_or("");
            if let Ok(byte) = u8::from_str_radix(hex, 16) {
                out.push(byte);
                index += 3;
                continue;
            }
        }
        out.push(bytes[index]);
        index += 1;
    }
    String::from_utf8_lossy(&out).to_string()
}

fn extract_xml(xml: &str, tag: &str) -> Vec<String> {
    let open = format!("<{tag}>");
    let close = format!("</{tag}>");
    let mut values = Vec::new();
    let mut cursor = 0usize;
    while let Some(start) = xml[cursor..].find(&open) {
        let value_start = cursor + start + open.len();
        let Some(end) = xml[value_start..].find(&close) else {
            break;
        };
        values.push(xml[value_start..value_start + end].to_string());
        cursor = value_start + end + close.len();
    }
    values
}
