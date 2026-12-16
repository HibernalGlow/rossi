//! S3 适配器：AWS SigV4 签名 + 最小对象操作集。
//!
//! 只实现同步真正需要的五类调用：`HeadBucket` / `ListObjectsV2` /
//! `GetObject` / `PutObject` / `DeleteObjects`。签名用 `hmac` + `sha2` 自己算，
//! HTTP 走 `reqwest`，并且**复用进程级 HTTP 配置**（`build_http_client_ex`），
//! 所以服务端的代理 / DoH / TLS 开关同样作用于服务端 S3 同步。
//!
//! 对象键与 Dart `S3SyncService` 一致：`{syncRoot}/{file}`，与 WebDAV 的
//! 路径一一对应，同一份云端数据两种服务都能读。

use anyhow::{Context, Result, anyhow};
use chrono::Utc;
use hmac::{Hmac, Mac};
use reqwest::Method;
use reqwest::header::{CONTENT_TYPE, HOST};
use reqwest_middleware::ClientWithMiddleware;
use rquickjs_playground::{
    BuildHttpClientOptions, build_http_client_ex, current_http_client_config,
};
use serde_json::Value;
use sha2::{Digest, Sha256};
use std::time::Duration;

use crate::sync::paths::SyncLayout;

type HmacSha256 = Hmac<Sha256>;

/// SigV4 固定算法标识。
const ALGORITHM: &str = "AWS4-HMAC-SHA256";
/// SigV4 服务名。
const SERVICE: &str = "s3";
/// 未显式配置 region 时的兜底值（与 AWS 默认一致）。
const DEFAULT_REGION: &str = "us-east-1";

/// S3 同步配置（对应 Dart `S3SettingState`）。
#[derive(Clone, Debug, Default)]
pub struct S3Config {
    /// Endpoint，可带 `http://` / `https://`，也可只写主机名。
    pub endpoint: String,
    pub access_key: String,
    pub secret_key: String,
    pub bucket: String,
    pub region: String,
    /// 未写协议时是否用 https（`S3SettingState.useSSL`，默认 true）。
    pub use_ssl: bool,
    /// 显式端口，0 表示用 endpoint / 协议默认端口。
    pub port: u16,
    /// 是否强制 path-style（`S3SettingState.pathStyle`）。
    pub path_style: bool,
}

impl S3Config {
    pub fn is_complete(&self) -> bool {
        !self.endpoint.trim().is_empty()
            && !self.access_key.trim().is_empty()
            && !self.secret_key.is_empty()
            && !self.bucket.trim().is_empty()
    }

    /// 生效的 region。
    fn effective_region(&self) -> String {
        let region = self.region.trim();
        if region.is_empty() {
            DEFAULT_REGION.to_string()
        } else {
            region.to_string()
        }
    }

    /// 解析出 `(scheme, host[:port], bucket_host)`。
    ///
    /// `bucket_host` 只在 virtual-host 风格下非空（`bucket.endpoint`）。
    fn resolve_endpoint(&self) -> Result<(String, String, Option<String>)> {
        let trimmed = self.endpoint.trim();
        if trimmed.is_empty() {
            return Err(anyhow!("S3 Endpoint 不能为空"));
        }
        let with_scheme = if trimmed.starts_with("http://") || trimmed.starts_with("https://") {
            trimmed.to_string()
        } else if self.use_ssl {
            format!("https://{trimmed}")
        } else {
            format!("http://{trimmed}")
        };
        let url = url::Url::parse(&with_scheme)
            .with_context(|| format!("S3 Endpoint 格式错误: {trimmed}"))?;
        let host = url
            .host_str()
            .ok_or_else(|| anyhow!("S3 Endpoint 缺少主机名: {trimmed}"))?
            .to_string();
        let scheme = url.scheme().to_string();
        let port = if self.port > 0 {
            self.port
        } else {
            url.port_or_known_default().unwrap_or(443)
        };
        // 默认端口不写进 Host，否则签名里的 host 与真实请求不一致。
        let default_port = (scheme == "https" && port == 443) || (scheme == "http" && port == 80);
        let authority = if default_port {
            host.clone()
        } else {
            format!("{host}:{port}")
        };
        let bucket_host = if self.path_style {
            None
        } else if default_port {
            Some(format!("{}.{host}", self.bucket.trim()))
        } else {
            Some(format!("{}.{host}:{port}", self.bucket.trim()))
        };
        Ok((scheme, authority, bucket_host))
    }

    /// 组装请求基址与桶路径。
    ///
    /// path-style：`{scheme}://{host}[:port]/{bucket}`
    /// virtual-host：`{scheme}://{bucket}.{host}[:port]`
    fn base_url(&self) -> Result<(String, String)> {
        let (scheme, authority, bucket_host) = self.resolve_endpoint()?;
        let bucket = self.bucket.trim().to_string();
        match bucket_host {
            Some(host) => Ok((format!("{scheme}://{host}"), String::new())),
            None => Ok((format!("{scheme}://{authority}"), bucket)),
        }
    }
}

/// S3 适配器。
pub struct S3Adapter {
    config: S3Config,
    layout: SyncLayout,
    client: ClientWithMiddleware,
    base_url: String,
    /// path-style 下的桶名前缀（形如 `/bucket`，virtual-host 下为空串）。
    bucket_prefix: String,
    host: String,
    region: String,
}

impl S3Adapter {
    pub fn new(config: &S3Config, layout: SyncLayout) -> Result<Self> {
        if !config.is_complete() {
            return Err(anyhow!("S3 配置不完整"));
        }
        let (base_url, bucket_prefix) = config.base_url()?;
        let (_, authority, bucket_host) = config.resolve_endpoint()?;
        let host = bucket_host.unwrap_or(authority);
        let client = build_http_client_ex(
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
        .map_err(|e| anyhow!("failed to build http client: {e}"))?;
        Ok(Self {
            config: config.clone(),
            layout,
            client,
            base_url,
            bucket_prefix,
            host,
            region: config.effective_region(),
        })
    }

    fn sync_root_prefix(&self) -> String {
        format!("{}/", self.layout.sync_root_name())
    }

    fn managed_prefixes(&self) -> Vec<String> {
        self.layout
            .managed_root_names()
            .into_iter()
            .map(|root| format!("{root}/"))
            .collect()
    }

    /// 把任意键收敛到受管路径（与 Dart `_toManagedObjectKey` 一致）。
    fn managed_key(&self, key: &str) -> String {
        let normalized = key.trim().replace('\\', "/");
        let normalized = normalized.trim_start_matches('/').to_string();
        if normalized.is_empty() {
            return self.sync_root_prefix();
        }
        if self
            .managed_prefixes()
            .iter()
            .any(|prefix| normalized.starts_with(prefix))
        {
            return normalized;
        }
        format!("{}{}", self.sync_root_prefix(), normalized)
    }

    async fn send_signed(
        &self,
        method: Method,
        key_path: Option<&str>,
        query: &[(&str, String)],
        body: Option<(Vec<u8>, &str)>,
    ) -> Result<(u16, Vec<u8>)> {
        let canonical_uri = match key_path {
            Some(path) => format!("{}/{}", self.bucket_prefix, path),
            None => format!("{}/", self.bucket_prefix),
        };
        let canonical_uri = if canonical_uri.starts_with('/') {
            canonical_uri
        } else {
            format!("/{canonical_uri}")
        };

        let mut sorted_query: Vec<(String, String)> = query
            .iter()
            .map(|(name, value)| (name.to_string(), value.clone()))
            .collect();
        sorted_query.sort();
        let canonical_query = sorted_query
            .iter()
            .map(|(name, value)| format!("{}={}", encode_component(name), encode_component(value)))
            .collect::<Vec<_>>()
            .join("&");

        let payload = body
            .as_ref()
            .map(|(data, _)| data.clone())
            .unwrap_or_default();
        let payload_hash = hex(&Sha256::digest(&payload));

        let now = Utc::now();
        let amz_date = now.format("%Y%m%dT%H%M%SZ").to_string();
        let date_stamp = now.format("%Y%m%d").to_string();

        // 参与签名的头必须排序，且值做 trim + 连续空白折叠。
        let mut headers: Vec<(String, String)> = vec![
            ("host".to_string(), self.host.clone()),
            ("x-amz-content-sha256".to_string(), payload_hash.clone()),
            ("x-amz-date".to_string(), amz_date.clone()),
        ];
        if body.is_some() {
            headers.push((
                "content-type".to_string(),
                body.as_ref().unwrap().1.to_string(),
            ));
        }
        headers.sort();
        let canonical_headers: String = headers
            .iter()
            .map(|(name, value)| format!("{}:{}\n", name, collapse_spaces(value)))
            .collect();
        let signed_headers = headers
            .iter()
            .map(|(name, _)| name.as_str())
            .collect::<Vec<_>>()
            .join(";");

        let canonical_request = format!(
            "{}\n{}\n{}\n{}\n{}\n{}",
            method.as_str(),
            canonical_uri,
            canonical_query,
            canonical_headers,
            signed_headers,
            payload_hash
        );
        let string_to_sign = format!(
            "{}\n{}\n{}\n{}/{}/{}/aws4_request\n{}",
            ALGORITHM,
            amz_date,
            date_stamp,
            date_stamp,
            self.region,
            SERVICE,
            hex(&Sha256::digest(canonical_request.as_bytes()))
        );
        let signing_key = signing_key(&self.config.secret_key, &date_stamp, &self.region);
        let signature = hex(&hmac(&signing_key, string_to_sign.as_bytes()));
        let authorization = format!(
            "{ALGORITHM} Credential={}/{}/{}/{}/aws4_request, \
             SignedHeaders={}, Signature={}",
            self.config.access_key.trim(),
            date_stamp,
            self.region,
            SERVICE,
            signed_headers,
            signature
        );

        let mut url = format!("{}{}", self.base_url, canonical_uri);
        if !canonical_query.is_empty() {
            url.push('?');
            url.push_str(&canonical_query);
        }

        let mut request = self
            .client
            .request(method, &url)
            .header(HOST, &self.host)
            .header("x-amz-date", &amz_date)
            .header("x-amz-content-sha256", &payload_hash)
            .header("authorization", authorization);
        if let Some((data, content_type)) = body {
            request = request.header(CONTENT_TYPE, content_type).body(data);
        }
        let response = request
            .send()
            .await
            .map_err(|e| anyhow!("S3 请求失败: {e}"))?;
        let status = response.status().as_u16();
        let bytes = response
            .bytes()
            .await
            .map_err(|e| anyhow!("S3 响应读取失败: {e}"))?
            .to_vec();
        Ok((status, bytes))
    }

    pub async fn test_connection(&self) -> Result<()> {
        let (status, _) = self.send_signed(Method::HEAD, None, &[], None).await?;
        if status == 200 || status == 204 || status == 206 {
            return Ok(());
        }
        Err(anyhow!(
            "S3 Bucket 不存在或没有访问权限: {}",
            self.config.bucket.trim()
        ))
    }

    pub async fn ensure_remote_ready(&self) -> Result<()> {
        // S3 没有目录概念，桶存在即可（连接测试已经覆盖）。
        Ok(())
    }

    pub async fn download_text(&self, path: &str) -> Result<String> {
        match self.get_object(&self.managed_key(path)).await? {
            Some(bytes) => Ok(String::from_utf8_lossy(&bytes).trim().to_string()),
            None => Ok(String::new()),
        }
    }

    pub async fn upload_text(&self, path: &str, value: &str) -> Result<()> {
        self.put_object(
            &self.managed_key(path),
            value.as_bytes(),
            "text/plain; charset=utf-8",
        )
        .await
    }

    pub async fn list_files(&self) -> Result<Vec<String>> {
        let mut seen = std::collections::HashSet::new();
        let mut files: Vec<String> = Vec::new();
        for prefix in self.managed_prefixes() {
            for key in self.list_objects(&prefix).await? {
                if key.is_empty() {
                    continue;
                }
                let normalized = key.trim_start_matches('/').to_string();
                if seen.insert(normalized.clone()) {
                    files.push(normalized);
                }
            }
        }
        Ok(files)
    }

    pub async fn download_file(&self, path: &str) -> Result<Vec<u8>> {
        let key = self.managed_key(path);
        self.get_object(&key)
            .await?
            .ok_or_else(|| anyhow!("NoSuchKey: {key}"))
    }

    pub async fn upload_file(&self, path: &str, data: &[u8], content_type: &str) -> Result<()> {
        self.put_object(&self.managed_key(path), data, content_type)
            .await
    }

    pub async fn delete_files(&self, paths: &[String]) -> Result<()> {
        let mut keys: Vec<String> = Vec::new();
        for path in paths {
            let key = self.managed_key(path);
            if self.managed_prefixes().contains(&key) {
                continue;
            }
            if !keys.contains(&key) {
                keys.push(key);
            }
        }
        if keys.is_empty() {
            return Ok(());
        }
        self.delete_objects(&keys).await
    }

    // ---------------- 具体对象操作 ----------------

    pub async fn get_object(&self, key: &str) -> Result<Option<Vec<u8>>> {
        let (status, bytes) = self
            .send_signed(Method::GET, Some(&encode_path(key)), &[], None)
            .await?;
        match status {
            200 | 206 => Ok(Some(bytes)),
            404 => Ok(None),
            other => Err(anyhow!(
                "S3 读取失败（{other}）: {}",
                String::from_utf8_lossy(&bytes)
            )),
        }
    }

    pub async fn put_object(&self, key: &str, data: &[u8], content_type: &str) -> Result<()> {
        let (status, bytes) = self
            .send_signed(
                Method::PUT,
                Some(&encode_path(key)),
                &[],
                Some((data.to_vec(), content_type)),
            )
            .await?;
        if (200..300).contains(&status) {
            return Ok(());
        }
        Err(anyhow!(
            "S3 上传失败（{status}）: {}",
            String::from_utf8_lossy(&bytes)
        ))
    }

    pub async fn delete_objects(&self, keys: &[String]) -> Result<()> {
        let mut body = String::from("<Delete><Quiet>true</Quiet>");
        for key in keys {
            body.push_str(&format!("<Object><Key>{}</Key></Object>", escape_xml(key)));
        }
        body.push_str("</Delete>");
        // SigV4 需要 `?delete=` 形式（空值的查询参数也必须出现在规范请求里）。
        let (status, bytes) = self
            .send_signed(
                Method::POST,
                None,
                &[("delete", String::new())],
                Some((body.into_bytes(), "application/xml")),
            )
            .await?;
        if (200..300).contains(&status) {
            return Ok(());
        }
        // 404 / NoSuchKey 视为幂等成功，与 Dart 行为一致。
        if status == 404 {
            return Ok(());
        }
        Err(anyhow!(
            "S3 删除失败（{status}）: {}",
            String::from_utf8_lossy(&bytes)
        ))
    }

    pub async fn list_objects(&self, prefix: &str) -> Result<Vec<String>> {
        let mut keys = Vec::new();
        let mut continuation: Option<String> = None;
        loop {
            let mut query: Vec<(&str, String)> = vec![
                ("list-type", "2".to_string()),
                ("max-keys", "1000".to_string()),
                ("prefix", prefix.to_string()),
            ];
            if let Some(token) = &continuation {
                query.push(("continuation-token", token.clone()));
            }
            let (status, bytes) = self.send_signed(Method::GET, None, &query, None).await?;
            if !(200..300).contains(&status) {
                if status == 404 {
                    return Ok(keys);
                }
                return Err(anyhow!(
                    "S3 列目录失败（{status}）: {}",
                    String::from_utf8_lossy(&bytes)
                ));
            }
            let body = String::from_utf8_lossy(&bytes).to_string();
            keys.extend(extract_xml_values(&body, "Key"));
            let truncated = extract_xml_values(&body, "IsTruncated")
                .first()
                .map(|value| value.eq_ignore_ascii_case("true"))
                .unwrap_or(false);
            if !truncated {
                break;
            }
            match extract_xml_values(&body, "NextContinuationToken")
                .into_iter()
                .next()
            {
                Some(token) if !token.is_empty() => continuation = Some(token),
                _ => break,
            }
        }
        Ok(keys)
    }
}

// ---------------- SigV4 工具 ----------------

fn signing_key(secret_key: &str, date_stamp: &str, region: &str) -> Vec<u8> {
    let k_date = hmac(
        format!("AWS4{secret_key}").as_bytes(),
        date_stamp.as_bytes(),
    );
    let k_region = hmac(&k_date, region.as_bytes());
    let k_service = hmac(&k_region, SERVICE.as_bytes());
    hmac(&k_service, b"aws4_request")
}

fn hmac(key: &[u8], data: &[u8]) -> Vec<u8> {
    let mut mac =
        <HmacSha256 as Mac>::new_from_slice(key).expect("HMAC accepts keys of any length");
    mac.update(data);
    mac.finalize().into_bytes().to_vec()
}

fn hex(bytes: &[u8]) -> String {
    let mut out = String::with_capacity(bytes.len() * 2);
    for byte in bytes {
        out.push_str(&format!("{byte:02x}"));
    }
    out
}

/// RFC 3986：除 `A-Za-z0-9-_.~` 外全部百分号编码。
fn encode_component(value: &str) -> String {
    let mut out = String::with_capacity(value.len());
    for byte in value.bytes() {
        let ch = byte as char;
        if ch.is_ascii_alphanumeric() || matches!(ch, '-' | '_' | '.' | '~') {
            out.push(ch);
        } else {
            out.push_str(&format!("%{byte:02X}"));
        }
    }
    out
}

/// 路径编码：逐段编码，保留 `/` 分隔符。
fn encode_path(path: &str) -> String {
    path.split('/')
        .map(encode_component)
        .collect::<Vec<_>>()
        .join("/")
}

fn collapse_spaces(value: &str) -> String {
    value.split_whitespace().collect::<Vec<_>>().join(" ")
}

fn escape_xml(value: &str) -> String {
    value
        .replace('&', "&amp;")
        .replace('<', "&lt;")
        .replace('>', "&gt;")
        .replace('"', "&quot;")
        .replace('\'', "&apos;")
}

fn unescape_xml(value: &str) -> String {
    value
        .replace("&lt;", "<")
        .replace("&gt;", ">")
        .replace("&quot;", "\"")
        .replace("&apos;", "'")
        .replace("&amp;", "&")
}

/// 逐个取出 `<tag>text</tag>` 里的文本（S3 响应结构简单，够用且无额外依赖）。
fn extract_xml_values(xml: &str, tag: &str) -> Vec<String> {
    let open = format!("<{tag}>");
    let close = format!("</{tag}>");
    let mut values = Vec::new();
    let mut cursor = 0usize;
    while let Some(start) = xml[cursor..].find(&open) {
        let value_start = cursor + start + open.len();
        let Some(end) = xml[value_start..].find(&close) else {
            break;
        };
        values.push(unescape_xml(&xml[value_start..value_start + end]));
        cursor = value_start + end + close.len();
    }
    values
}

/// 供上层判断 `DeleteObjects` 响应是否含有错误（保留给测试与诊断）。
pub fn delete_response_has_errors(body: &str) -> bool {
    body.contains("<Error>")
}

/// 把 `serde_json::Value` 形式的 S3 配置（服务端 `user_setting` 里的 `s3Setting`）
/// 解析成 [`S3Config`]。
pub fn s3_config_from_json(value: &Value) -> S3Config {
    let text = |key: &str| -> String {
        value
            .get(key)
            .and_then(Value::as_str)
            .unwrap_or_default()
            .to_string()
    };
    S3Config {
        endpoint: text("endpoint"),
        access_key: text("accessKey"),
        secret_key: text("secretKey"),
        bucket: text("bucket"),
        region: text("region"),
        use_ssl: value.get("useSSL").and_then(Value::as_bool).unwrap_or(true),
        port: value
            .get("port")
            .and_then(Value::as_u64)
            .unwrap_or(0)
            .min(u16::MAX as u64) as u16,
        path_style: value
            .get("pathStyle")
            .and_then(Value::as_bool)
            .unwrap_or(false),
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn config() -> S3Config {
        S3Config {
            endpoint: "minio.example.com".to_string(),
            access_key: "ak".to_string(),
            secret_key: "sk".to_string(),
            bucket: "breeze".to_string(),
            region: String::new(),
            use_ssl: true,
            port: 9000,
            path_style: true,
        }
    }

    #[test]
    fn completes_only_with_all_credentials() {
        let mut value = config();
        assert!(value.is_complete());
        value.bucket.clear();
        assert!(!value.is_complete());
    }

    #[test]
    fn endpoint_resolution_honours_ssl_port_and_path_style() {
        let value = config();
        let (scheme, authority, bucket_host) = value.resolve_endpoint().unwrap();
        assert_eq!(scheme, "https");
        assert_eq!(authority, "minio.example.com:9000");
        assert_eq!(bucket_host, None);

        let mut virtual_host = config();
        virtual_host.path_style = false;
        let (_, _, bucket_host) = virtual_host.resolve_endpoint().unwrap();
        assert_eq!(
            bucket_host.as_deref(),
            Some("breeze.minio.example.com:9000")
        );
    }

    #[test]
    fn endpoint_with_explicit_scheme_is_kept() {
        let mut value = config();
        value.endpoint = "http://127.0.0.1".to_string();
        value.port = 0;
        let (scheme, authority, _) = value.resolve_endpoint().unwrap();
        assert_eq!(scheme, "http");
        // 默认端口不写进 Host。
        assert_eq!(authority, "127.0.0.1");
    }

    #[test]
    fn region_defaults_to_us_east_1() {
        assert_eq!(config().effective_region(), "us-east-1");
    }

    #[test]
    fn signing_key_derivation_is_deterministic_and_region_sensitive() {
        let base = signing_key("secret", "20150830", "us-east-1");
        assert_eq!(base, signing_key("secret", "20150830", "us-east-1"));
        assert_ne!(base, signing_key("secret", "20150830", "cn-east-1"));
        assert_ne!(base, signing_key("secret", "20150831", "us-east-1"));
        assert_eq!(base.len(), 32);
    }

    #[test]
    fn hmac_matches_the_standard_test_vector() {
        // RFC 4231 之外最常用的 HMAC-SHA256 向量。
        assert_eq!(
            hex(&hmac(
                b"key",
                b"The quick brown fox jumps over the lazy dog"
            )),
            "f7bc83f430538424b13298e6aa6fb143ef4d59a14946175997479dbc2d1a3cd8"
        );
    }

    #[test]
    fn path_encoding_keeps_slashes() {
        assert_eq!(
            encode_path("Breeze_v1/comic_1.bin"),
            "Breeze_v1/comic_1.bin"
        );
        assert_eq!(encode_path("a b/c+d"), "a%20b/c%2Bd");
    }

    #[test]
    fn xml_values_are_extracted_and_unescaped() {
        let xml = "<ListBucketResult><Contents><Key>Breeze_v1/a.bin</Key></Contents>\
                   <Contents><Key>Breeze_v1/b&amp;c.bin</Key></Contents></ListBucketResult>";
        assert_eq!(
            extract_xml_values(xml, "Key"),
            vec!["Breeze_v1/a.bin", "Breeze_v1/b&c.bin"]
        );
        assert!(extract_xml_values(xml, "NextContinuationToken").is_empty());
    }

    #[test]
    fn managed_keys_are_prefixed_with_the_sync_root() {
        let adapter = S3Adapter::new(&config(), SyncLayout::default()).unwrap();
        assert_eq!(adapter.managed_key("comic.md5"), "Breeze_v1/comic.md5");
        assert_eq!(adapter.managed_key("/Breeze/comic.md5"), "Breeze/comic.md5");
        assert_eq!(adapter.managed_key(""), "Breeze_v1/");
    }

    #[test]
    fn json_config_is_parsed_with_dart_field_names() {
        let json = serde_json::json!({
            "endpoint": "minio.local",
            "accessKey": "ak",
            "secretKey": "sk",
            "bucket": "breeze",
            "region": "cn-east-1",
            "useSSL": false,
            "port": 9000,
            "pathStyle": true
        });
        let parsed = s3_config_from_json(&json);
        assert_eq!(parsed.endpoint, "minio.local");
        assert_eq!(parsed.access_key, "ak");
        assert_eq!(parsed.region, "cn-east-1");
        assert!(!parsed.use_ssl);
        assert_eq!(parsed.port, 9000);
        assert!(parsed.path_style);
    }
}
