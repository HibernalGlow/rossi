//! WebDAV 相关的 FRB 桥接层。
//!
//! 真正的实现（客户端构造、目录探测、列目录、下载重试、删除）都在
//! [`breeze_core::webdav`]，与 `breeze-server` 的服务端云同步共用一份代码；
//! 这里只负责「Dart 友好的入参 → core 调用 → `anyhow::Result`」的转换。

use anyhow::{Result, anyhow};
use breeze_core::webdav::{self, WebDavClient};
use flutter_rust_bridge::frb;

/// 受管根目录：同步根 + 两个旧版根。
fn managed_roots(
    sync_root_name: &str,
    legacy_data_root_name: &str,
    legacy_settings_root_name: &str,
) -> Vec<String> {
    vec![
        sync_root_name.to_string(),
        legacy_data_root_name.to_string(),
        legacy_settings_root_name.to_string(),
    ]
}

#[frb]
pub async fn webdav_test_connection(
    host: String,
    username: String,
    password: String,
) -> Result<()> {
    WebDavClient::new(&host, &username, &password)?
        .test_connection()
        .await
}

#[frb]
pub async fn webdav_ensure_remote_ready(
    host: String,
    username: String,
    password: String,
    sync_root_name: String,
) -> Result<()> {
    WebDavClient::new(&host, &username, &password)?
        .ensure_directory(&format!("/{sync_root_name}/"))
        .await
}

#[frb]
pub async fn webdav_download_text(
    host: String,
    username: String,
    password: String,
    sync_root_name: String,
    legacy_data_root_name: String,
    legacy_settings_root_name: String,
    remote_path: String,
) -> Result<String> {
    let client = WebDavClient::new(&host, &username, &password)?;
    let path = webdav::normalize_any_managed_path(
        &remote_path,
        &managed_roots(
            &sync_root_name,
            &legacy_data_root_name,
            &legacy_settings_root_name,
        ),
    )?;
    let Some(bytes) = client
        .get_optional(&path)
        .await
        .map_err(|e| anyhow!(rquickjs_playground::tr!("md5-download-failed", e = e)))?
    else {
        return Ok(String::new());
    };
    Ok(String::from_utf8_lossy(&bytes).trim().to_string())
}

#[frb]
pub async fn webdav_upload_text(
    host: String,
    username: String,
    password: String,
    sync_root_name: String,
    legacy_data_root_name: String,
    legacy_settings_root_name: String,
    remote_path: String,
    value: String,
) -> Result<()> {
    webdav_upload_bytes(
        host,
        username,
        password,
        sync_root_name,
        legacy_data_root_name,
        legacy_settings_root_name,
        remote_path,
        value.into_bytes(),
        "text/plain; charset=utf-8".to_string(),
    )
    .await
}

#[frb]
pub async fn webdav_list_remote_data_files(
    host: String,
    username: String,
    password: String,
    sync_root_name: String,
    legacy_data_root_name: String,
    legacy_settings_root_name: String,
) -> Result<Vec<String>> {
    let client = WebDavClient::new(&host, &username, &password)?;
    let roots: Vec<String> = managed_roots(
        &sync_root_name,
        &legacy_data_root_name,
        &legacy_settings_root_name,
    )
    .iter()
    .map(|root| format!("/{root}"))
    .collect();
    client.list_managed_files(&roots).await
}

#[frb]
pub async fn webdav_download_file(
    host: String,
    username: String,
    password: String,
    sync_root_name: String,
    legacy_data_root_name: String,
    legacy_settings_root_name: String,
    remote_path: String,
) -> Result<Vec<u8>> {
    let client = WebDavClient::new(&host, &username, &password)?;
    let request_path = webdav::normalize_any_managed_path(
        &remote_path,
        &managed_roots(
            &sync_root_name,
            &legacy_data_root_name,
            &legacy_settings_root_name,
        ),
    )?;
    client.get_optional(&request_path).await?.ok_or_else(|| {
        anyhow!(rquickjs_playground::tr!(
            "file-does-not-exist-status-code",
            code = 404
        ))
    })
}

#[frb]
pub async fn webdav_upload_bytes(
    host: String,
    username: String,
    password: String,
    sync_root_name: String,
    legacy_data_root_name: String,
    legacy_settings_root_name: String,
    remote_path: String,
    data: Vec<u8>,
    content_type: String,
) -> Result<()> {
    let client = WebDavClient::new(&host, &username, &password)?;
    let path = webdav::normalize_any_managed_path(
        &remote_path,
        &managed_roots(
            &sync_root_name,
            &legacy_data_root_name,
            &legacy_settings_root_name,
        ),
    )?;
    client.put(&path, data, &content_type).await
}

#[frb]
pub async fn webdav_delete_remote_files(
    host: String,
    username: String,
    password: String,
    remote_paths: Vec<String>,
    sync_root_name: String,
    legacy_data_root_name: String,
    legacy_settings_root_name: String,
) -> Result<()> {
    let client = WebDavClient::new(&host, &username, &password)?;
    let roots = managed_roots(
        &sync_root_name,
        &legacy_data_root_name,
        &legacy_settings_root_name,
    );
    // 三个受管根目录本身永远不删，只删它们下面的条目。
    let root_paths: Vec<String> = roots.iter().map(|root| format!("/{root}")).collect();
    let normalized: Vec<String> = remote_paths
        .into_iter()
        .filter_map(|path| webdav::normalize_any_managed_path(&path, &roots).ok())
        .filter(|path| !root_paths.contains(path))
        .collect();
    client.delete_paths(&normalized).await
}
