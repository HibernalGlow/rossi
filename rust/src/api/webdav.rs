//! WebDAV 相关的 FRB 桥接层。
//!
//! 真正的实现（客户端构造、目录探测、列目录、下载重试、删除）都在
//! [`breeze_core::webdav`]，与 `breeze-server` 的服务端云同步共用一份代码；
//! 这里只负责「Dart 友好的入参 → core 调用 → `anyhow::Result`」的转换。

use anyhow::{Result, anyhow};
use breeze_core::webdav::{self, WebDavClient};
use flutter_rust_bridge::frb;
use reqwest::Method;
use rquickjs_playground::{
    BuildHttpClientOptions, build_http_client_ex, current_http_client_config,
};
use std::time::Duration;

/// 受管根目录：同步根 + 两个旧版根。
///
/// Empty legacy roots are ignored, matching the former `ManagedRoots` adapter.
fn managed_roots(
    sync_root_name: &str,
    legacy_data_root_name: &str,
    legacy_settings_root_name: &str,
) -> Vec<String> {
    [
        sync_root_name,
        legacy_data_root_name,
        legacy_settings_root_name,
    ]
    .into_iter()
    .map(|root| root.trim_matches('/'))
    .filter(|root| !root.is_empty())
    .map(str::to_string)
    .collect()
}

fn resolve_managed_path(remote_path: &str, roots: &[String]) -> Result<String> {
    webdav::normalize_any_managed_path(remote_path, roots)
}

fn download_error(key: &'static str, error: anyhow::Error) -> anyhow::Error {
    // The shared implementation already localizes exhausted retries. Keep the
    // Rossi-specific terminal message instead of wrapping it as a generic
    // download failure, as the previous SyncError adapter did.
    let exhausted = rquickjs_playground::tr!("file-download-failed-retry-attempts-exhausted");
    if error.to_string() == exhausted {
        error
    } else {
        anyhow!(rquickjs_playground::tr!(key, e = error))
    }
}

fn deletable_paths(remote_paths: Vec<String>, roots: &[String]) -> Vec<String> {
    let root_paths: Vec<String> = roots.iter().map(|root| format!("/{root}")).collect();
    remote_paths
        .into_iter()
        .filter_map(|path| resolve_managed_path(&path, roots).ok())
        .filter(|path| !root_paths.contains(path))
        .collect()
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
enum DownloadStatusAction {
    Missing,
    Retry,
    Fail,
}

fn download_status_action(status: u16) -> DownloadStatusAction {
    match status {
        404 => DownloadStatusAction::Missing,
        409 | 423 | 429 | 500.. => DownloadStatusAction::Retry,
        _ => DownloadStatusAction::Fail,
    }
}

/// Download once per retry attempt. `WebDavClient::get_optional` currently
/// performs a separate GET before entering its retry loop, so using it here
/// duplicates every successful or retriable request. Keep its shared retry
/// policy and HTTP configuration while avoiding that preflight request.
async fn download_optional(
    host: &str,
    username: &str,
    password: &str,
    path: &str,
) -> Result<Option<Vec<u8>>> {
    if host.trim().is_empty() || username.trim().is_empty() || password.is_empty() {
        return Err(anyhow!(rquickjs_playground::tr!(
            "webdav-configuration-incomplete"
        )));
    }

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
    .map_err(|error| {
        anyhow!(rquickjs_playground::tr!(
            "failed-to-build-http-client",
            e = error
        ))
    })?;

    let url = format!(
        "{}/{}",
        host.trim().trim_end_matches('/'),
        path.trim_start_matches('/')
    );
    for _ in 0..3 {
        let response = agent
            .request(Method::GET, &url)
            .basic_auth(username.trim(), Some(password))
            .send()
            .await
            .map_err(|error| {
                anyhow!(rquickjs_playground::tr!("file-download-failed", e = error))
            })?;
        let status = response.status().as_u16();
        if status == 200 || status == 206 {
            return response
                .bytes()
                .await
                .map(|bytes| Some(bytes.to_vec()))
                .map_err(|error| {
                    anyhow!(rquickjs_playground::tr!("file-download-failed", e = error))
                });
        }

        match download_status_action(status) {
            DownloadStatusAction::Missing => return Ok(None),
            DownloadStatusAction::Retry => tokio::time::sleep(Duration::from_secs(2)).await,
            DownloadStatusAction::Fail => {
                return Err(anyhow!(rquickjs_playground::tr!(
                    "file-download-failed-status-code",
                    code = status
                )));
            }
        }
    }

    Err(anyhow!(rquickjs_playground::tr!(
        "file-download-failed-retry-attempts-exhausted"
    )))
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
    let roots = managed_roots(
        &sync_root_name,
        &legacy_data_root_name,
        &legacy_settings_root_name,
    );
    let path = resolve_managed_path(&remote_path, &roots)?;
    let Some(bytes) = download_optional(&host, &username, &password, &path)
        .await
        .map_err(|e| download_error("md5-download-failed", e))?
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
    let roots = managed_roots(
        &sync_root_name,
        &legacy_data_root_name,
        &legacy_settings_root_name,
    );
    let roots: Vec<String> = roots.iter().map(|root| format!("/{root}")).collect();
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
    let roots = managed_roots(
        &sync_root_name,
        &legacy_data_root_name,
        &legacy_settings_root_name,
    );
    let request_path = resolve_managed_path(&remote_path, &roots)?;
    download_optional(&host, &username, &password, &request_path)
        .await
        .map_err(|e| download_error("file-download-failed", e))?
        .ok_or_else(|| {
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
    let roots = managed_roots(
        &sync_root_name,
        &legacy_data_root_name,
        &legacy_settings_root_name,
    );
    let path = resolve_managed_path(&remote_path, &roots)?;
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
    client
        .delete_paths(&deletable_paths(remote_paths, &roots))
        .await
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn managed_roots_keep_legacy_roots_and_skip_empty_values() {
        assert_eq!(
            managed_roots("/Breeze/", "/LegacyData/", ""),
            vec!["Breeze", "LegacyData"]
        );
    }

    #[test]
    fn managed_path_preserves_legacy_root_and_places_relative_paths_under_sync_root() {
        let roots = managed_roots("Breeze", "LegacyData", "LegacySettings");
        assert_eq!(
            resolve_managed_path("/LegacyData/data.json", &roots).unwrap(),
            "/LegacyData/data.json"
        );
        assert_eq!(
            resolve_managed_path("data.json", &roots).unwrap(),
            "/Breeze/data.json"
        );
    }

    #[test]
    fn deletion_never_includes_managed_roots() {
        let roots = managed_roots("Breeze", "LegacyData", "LegacySettings");
        assert_eq!(
            deletable_paths(
                vec!["Breeze".into(), "LegacyData".into(), "Breeze/a".into()],
                &roots,
            ),
            vec!["/Breeze/a"]
        );
    }

    #[test]
    fn download_statuses_match_shared_retry_policy() {
        assert_eq!(download_status_action(404), DownloadStatusAction::Missing);
        for status in [409, 423, 429, 500, 599, 600, u16::MAX] {
            assert_eq!(download_status_action(status), DownloadStatusAction::Retry);
        }
        for status in [200, 206, 400, 401, 499] {
            assert_eq!(download_status_action(status), DownloadStatusAction::Fail);
        }
    }
}
