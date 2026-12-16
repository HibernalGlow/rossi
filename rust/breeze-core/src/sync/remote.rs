//! 云端适配器：把 WebDAV / S3 收敛成同一组语义操作。
//!
//! 这里用 enum 而不是 `async_trait`：只有两个实现，`match` 展开比引入 trait
//! 对象 + 异步 trait 更轻，也不需要额外依赖。
//!
//! 语义与 Dart 的 `ComicSyncRemoteAdapter` 一致：
//! - `download_text` / `upload_text` 读写 `comic.md5` 这类小文本；
//! - `list_files` 返回受管根目录下的全部条目（可带前导 `/`）；
//! - `upload_file` 的路径可以只是文件名，适配器会自行补成受管路径。

use anyhow::{Result, anyhow};

use crate::sync::paths::SyncLayout;
use crate::sync::s3::{S3Adapter, S3Config};
use crate::webdav::{self, WebDavClient};

/// WebDAV 同步配置。
#[derive(Clone, Debug, Default)]
pub struct WebDavConfig {
    pub host: String,
    pub username: String,
    pub password: String,
}

impl WebDavConfig {
    pub fn is_complete(&self) -> bool {
        !self.host.trim().is_empty()
            && !self.username.trim().is_empty()
            && !self.password.is_empty()
    }
}

/// WebDAV 适配器。
pub struct WebDavAdapter {
    client: WebDavClient,
    layout: SyncLayout,
}

impl WebDavAdapter {
    pub fn new(config: &WebDavConfig, layout: SyncLayout) -> Result<Self> {
        if !config.is_complete() {
            return Err(anyhow!("WebDAV 配置不完整"));
        }
        Ok(Self {
            client: WebDavClient::new(&config.host, &config.username, &config.password)?,
            layout,
        })
    }

    fn managed_roots(&self) -> Vec<String> {
        self.layout.managed_root_names()
    }

    fn managed_path(&self, path: &str) -> Result<String> {
        webdav::normalize_any_managed_path(path, &self.managed_roots())
    }

    async fn test_connection(&self) -> Result<()> {
        self.client.test_connection().await
    }

    async fn ensure_remote_ready(&self) -> Result<()> {
        self.client
            .ensure_directory(&format!("/{}/", self.layout.sync_root_name()))
            .await
    }

    async fn download_text(&self, path: &str) -> Result<String> {
        let managed = self.managed_path(path)?;
        let bytes = self.client.get_optional(&managed).await?;
        Ok(bytes
            .map(|data| String::from_utf8_lossy(&data).trim().to_string())
            .unwrap_or_default())
    }

    async fn upload_text(&self, path: &str, value: &str) -> Result<()> {
        let managed = self.managed_path(path)?;
        self.client
            .put(
                &managed,
                value.as_bytes().to_vec(),
                "text/plain; charset=utf-8",
            )
            .await
    }

    async fn list_files(&self) -> Result<Vec<String>> {
        let roots: Vec<String> = self
            .managed_roots()
            .iter()
            .map(|root| format!("/{root}"))
            .collect();
        self.client.list_managed_files(&roots).await
    }

    async fn download_file(&self, path: &str) -> Result<Vec<u8>> {
        let managed = self.managed_path(path)?;
        self.client
            .get_optional(&managed)
            .await?
            .ok_or_else(|| anyhow!("remote file not found: 404 {managed}"))
    }

    async fn upload_file(&self, path: &str, data: &[u8], content_type: &str) -> Result<()> {
        let managed = self.managed_path(path)?;
        self.client.put(&managed, data.to_vec(), content_type).await
    }

    async fn delete_files(&self, paths: &[String]) -> Result<()> {
        let root_paths: Vec<String> = self
            .managed_roots()
            .iter()
            .map(|root| format!("/{root}"))
            .collect();
        let mut normalized: Vec<String> = Vec::with_capacity(paths.len());
        for path in paths {
            let managed = self.managed_path(path)?;
            if root_paths.contains(&managed) {
                continue;
            }
            normalized.push(managed);
        }
        if normalized.is_empty() {
            return Ok(());
        }
        self.client.delete_paths(&normalized).await
    }
}

/// 同步目标服务。
#[derive(Clone, Debug)]
pub enum SyncService {
    None,
    WebDav(WebDavConfig),
    S3(S3Config),
}

impl Default for SyncService {
    fn default() -> Self {
        Self::None
    }
}

impl SyncService {
    /// 配置是否足以发起一次同步。
    pub fn is_configured(&self) -> bool {
        match self {
            Self::None => false,
            Self::WebDav(config) => config.is_complete(),
            Self::S3(config) => config.is_complete(),
        }
    }

    /// 服务名（日志与 API 回显用）。
    pub fn name(&self) -> &'static str {
        match self {
            Self::None => "none",
            Self::WebDav(_) => "webdav",
            Self::S3(_) => "s3",
        }
    }
}

/// 统一的远端适配器。
pub enum RemoteAdapter {
    WebDav(Box<WebDavAdapter>),
    S3(Box<S3Adapter>),
}

impl RemoteAdapter {
    /// 按服务配置构造适配器；未配置时返回 `None`。
    pub fn build(service: &SyncService, layout: SyncLayout) -> Result<Option<Self>> {
        if !service.is_configured() {
            return Ok(None);
        }
        Ok(match service {
            SyncService::None => None,
            SyncService::WebDav(config) => {
                Some(Self::WebDav(Box::new(WebDavAdapter::new(config, layout)?)))
            }
            SyncService::S3(config) => Some(Self::S3(Box::new(S3Adapter::new(config, layout)?))),
        })
    }

    pub async fn test_connection(&self) -> Result<()> {
        match self {
            Self::WebDav(adapter) => adapter.test_connection().await,
            Self::S3(adapter) => adapter.test_connection().await,
        }
    }

    pub async fn ensure_remote_ready(&self) -> Result<()> {
        match self {
            Self::WebDav(adapter) => adapter.ensure_remote_ready().await,
            Self::S3(adapter) => adapter.ensure_remote_ready().await,
        }
    }

    pub async fn download_text(&self, path: &str) -> Result<String> {
        match self {
            Self::WebDav(adapter) => adapter.download_text(path).await,
            Self::S3(adapter) => adapter.download_text(path).await,
        }
    }

    pub async fn upload_text(&self, path: &str, value: &str) -> Result<()> {
        match self {
            Self::WebDav(adapter) => adapter.upload_text(path, value).await,
            Self::S3(adapter) => adapter.upload_text(path, value).await,
        }
    }

    pub async fn list_files(&self) -> Result<Vec<String>> {
        match self {
            Self::WebDav(adapter) => adapter.list_files().await,
            Self::S3(adapter) => adapter.list_files().await,
        }
    }

    pub async fn download_file(&self, path: &str) -> Result<Vec<u8>> {
        match self {
            Self::WebDav(adapter) => adapter.download_file(path).await,
            Self::S3(adapter) => adapter.download_file(path).await,
        }
    }

    pub async fn upload_file(&self, path: &str, data: &[u8], content_type: &str) -> Result<()> {
        match self {
            Self::WebDav(adapter) => adapter.upload_file(path, data, content_type).await,
            Self::S3(adapter) => adapter.upload_file(path, data, content_type).await,
        }
    }

    pub async fn delete_files(&self, paths: &[String]) -> Result<()> {
        match self {
            Self::WebDav(adapter) => adapter.delete_files(paths).await,
            Self::S3(adapter) => adapter.delete_files(paths).await,
        }
    }
}
