//! Rossi WebDAV FRB 适配层：传输逻辑在 `venire_sync_core`，这里只做
//! HTTP 客户端注入（全局代理/TLS/超时）与 i18n 错误翻译。

use anyhow::{Result, anyhow};
use flutter_rust_bridge::frb;
use rquickjs_playground::{BuildHttpClientOptions, build_http_client_ex, current_http_client_config};
use std::time::Duration;
use venire_sync_core::{ManagedRoots, SyncError, WebDavClient};

fn tr_err(key: &'static str, e: SyncError) -> anyhow::Error {
    match e {
        SyncError::ConfigIncomplete => anyhow!(rquickjs_playground::tr!("webdav-configuration-incomplete")),
        SyncError::EmptyPath => anyhow!(rquickjs_playground::tr!("remote-path-cannot-be-empty")),
        SyncError::RetriesExhausted => {
            anyhow!(rquickjs_playground::tr!("file-download-failed-retry-attempts-exhausted"))
        }
        other => anyhow!(rquickjs_playground::tr!(key, e = other)),
    }
}

fn build_client(host: &str, username: &str, password: &str) -> Result<WebDavClient> {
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
    .map_err(|e| anyhow!(rquickjs_playground::tr!("failed-to-build-http-client", e = e)))?;
    WebDavClient::new(agent, host, username, password)
        .map_err(|e| tr_err("webdav-configuration-incomplete", e))
}

fn roots(sync_root: &str, legacy_data: &str, legacy_settings: &str) -> ManagedRoots {
    ManagedRoots {
        sync_root: sync_root.to_string(),
        legacy_roots: vec![legacy_data.to_string(), legacy_settings.to_string()],
    }
}

#[frb]
pub async fn webdav_test_connection(host: String, username: String, password: String) -> Result<()> {
    build_client(&host, &username, &password)?
        .test_connection()
        .await
        .map_err(|e| tr_err("webdav-connection-test-failed", e))
}

#[frb]
pub async fn webdav_ensure_remote_ready(
    host: String,
    username: String,
    password: String,
    sync_root_name: String,
) -> Result<()> {
    build_client(&host, &username, &password)?
        .ensure_directory(&format!("/{sync_root_name}/"))
        .await
        .map_err(|e| tr_err("directory-creation-failed", e))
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
    let client = build_client(&host, &username, &password)?;
    let r = roots(&sync_root_name, &legacy_data_root_name, &legacy_settings_root_name);
    let path = r.resolve(&remote_path).map_err(|e| tr_err("md5-download-failed", e))?;
    let bytes = client.download(&path).await.map_err(|e| tr_err("md5-download-failed", e))?;
    Ok(bytes.map(|b| String::from_utf8_lossy(&b).trim().to_string()).unwrap_or_default())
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
    build_client(&host, &username, &password)?
        .list_managed(&roots(&sync_root_name, &legacy_data_root_name, &legacy_settings_root_name))
        .await
        .map_err(|e| tr_err("webdav-service-request-failed", e))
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
    let client = build_client(&host, &username, &password)?;
    let r = roots(&sync_root_name, &legacy_data_root_name, &legacy_settings_root_name);
    let path = r.resolve(&remote_path).map_err(|e| tr_err("file-download-failed", e))?;
    match client.download(&path).await.map_err(|e| tr_err("file-download-failed", e))? {
        Some(bytes) => Ok(bytes),
        None => Err(anyhow!(rquickjs_playground::tr!("file-does-not-exist-status-code", code = 404))),
    }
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
    let client = build_client(&host, &username, &password)?;
    let r = roots(&sync_root_name, &legacy_data_root_name, &legacy_settings_root_name);
    let path = r.resolve(&remote_path).map_err(|e| tr_err("file-upload-failed", e))?;
    client
        .upload(&path, data, &content_type)
        .await
        .map_err(|e| tr_err("file-upload-failed", e))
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
    build_client(&host, &username, &password)?
        .delete_many(
            &roots(&sync_root_name, &legacy_data_root_name, &legacy_settings_root_name),
            remote_paths,
        )
        .await
        .map_err(|e| tr_err("file-deletion-failed", e))
}
