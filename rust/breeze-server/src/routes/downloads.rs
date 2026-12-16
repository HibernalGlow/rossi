//! 服务端下载库、资产服务与流式导出。

use axum::Json;
use axum::body::Body;
use axum::extract::{Path, Query, State};
use axum::http::{HeaderValue, StatusCode, header};
use axum::response::{IntoResponse, Response};
use breeze_core::paths;
use serde::Deserialize;
use serde_json::{Value, json};

use crate::db::downloads::{self, ChapterRecord};
use crate::error::{ApiError, ApiResult};
use crate::services::download_worker::{EnqueueRequest, TaskView};
use crate::services::export::{
    ExportEntry, ExportSource, entry_extension, safe_entry_name, stream_zip,
};
use crate::services::image;
use crate::state::AppState;

const DEFAULT_LIST_LIMIT: usize = 100;
const MAX_LIST_LIMIT: usize = 500;
/// 资产响应缓存一年：文件内容由 hash 路径决定，重新下载会换路径。
const IMMUTABLE_CACHE: &str = "public, max-age=31536000, immutable";

/// `GET /api/v1/downloads/comics`
#[derive(Debug, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct ListQuery {
    #[serde(default)]
    pub limit: Option<usize>,
    #[serde(default)]
    pub offset: Option<usize>,
}

pub async fn list_comics(
    State(state): State<AppState>,
    Query(query): Query<ListQuery>,
) -> ApiResult<Json<Value>> {
    let limit = query
        .limit
        .unwrap_or(DEFAULT_LIST_LIMIT)
        .min(MAX_LIST_LIMIT);
    let offset = query.offset.unwrap_or_default();
    let items = downloads::list_light(&state.db, limit, offset)?;
    Ok(Json(json!({
        "items": items,
        "count": items.len(),
        "limit": limit,
        "offset": offset,
    })))
}

/// `GET /api/v1/downloads/comics/{source}/{comicId}`
pub async fn get_comic(
    State(state): State<AppState>,
    Path((source, comic_id)): Path<(String, String)>,
) -> ApiResult<Json<Value>> {
    let record = downloads::get(&state.db, &source, &comic_id)?.ok_or_else(|| {
        ApiError::not_found(format!("downloaded comic {source}:{comic_id} not found"))
    })?;
    let chapters: Vec<Value> = record
        .chapters
        .iter()
        .map(|chapter| {
            json!({
                "key": chapter.key,
                "title": chapter.title,
                "order": chapter.order,
                "pageCount": chapter.page_count(),
            })
        })
        .collect();
    Ok(Json(json!({
        "comic": {
            "source": record.source,
            "comicId": record.comic_id,
            "title": record.title,
            "description": record.description,
            "cover": record.cover,
            "creator": record.creator,
            "titleMeta": record.title_meta,
            "metadata": record.metadata,
            "totalViews": record.total_views,
            "totalLikes": record.total_likes,
            "totalComments": record.total_comments,
            "isFavourite": record.is_favourite,
            "isLiked": record.is_liked,
            "allowComment": record.allow_comment,
            "allowLike": record.allow_like,
            "allowFavorite": record.allow_favorite,
            "allowDownload": record.allow_download,
            "storageRoot": record.storage_root,
            "createdAt": record.created_at,
            "updatedAt": record.updated_at,
            "downloadedAt": record.downloaded_at,
            "chapterCount": record.chapters.len(),
            "pageCount": record.total_pages(),
            "chapters": chapters,
        }
    })))
}

/// `GET /api/v1/downloads/comics/{source}/{comicId}/chapters/{chapterKey}`
pub async fn get_chapter(
    State(state): State<AppState>,
    Path((source, comic_id, chapter_key)): Path<(String, String, String)>,
) -> ApiResult<Json<Value>> {
    let (record, chapter) = downloads::get_chapter(&state.db, &source, &comic_id, &chapter_key)?
        .ok_or_else(|| {
            ApiError::not_found(format!(
                "chapter {chapter_key} of {source}:{comic_id} not found"
            ))
        })?;
    Ok(Json(json!({
        "source": record.source,
        "comicId": record.comic_id,
        "comicTitle": record.title,
        "chapter": {
            "key": chapter.key,
            "title": chapter.title,
            "order": chapter.order,
            "pageCount": chapter.page_count(),
            "pages": chapter.pages.iter().map(|page| json!({
                "index": page.index,
                "url": page.url,
                "path": page.path,
                "assetUrl": asset_url(&record.source, &record.comic_id, &chapter.key, page.resolved_asset_key()),
            })).collect::<Vec<_>>(),
        }
    })))
}

/// `DELETE /api/v1/downloads/comics/{source}/{comicId}`
pub async fn delete_comic(
    State(state): State<AppState>,
    Path((source, comic_id)): Path<(String, String)>,
) -> ApiResult<Json<Value>> {
    let removed = downloads::soft_delete(&state.db, &source, &comic_id)?;
    let directory = paths::comic_dir(&state.config.downloads_root(), &source, &comic_id);
    let files_removed = remove_dir(&directory)?;
    if !removed && !files_removed {
        return Err(ApiError::not_found(format!(
            "downloaded comic {source}:{comic_id} not found"
        )));
    }
    Ok(Json(json!({
        "deleted": true,
        "source": source,
        "comicId": comic_id,
        "filesRemoved": files_removed,
    })))
}

/// `DELETE /api/v1/downloads/comics/{source}/{comicId}/chapters/{chapterKey}`
pub async fn delete_chapter(
    State(state): State<AppState>,
    Path((source, comic_id, chapter_key)): Path<(String, String, String)>,
) -> ApiResult<Json<Value>> {
    let record = downloads::get(&state.db, &source, &comic_id)?.ok_or_else(|| {
        ApiError::not_found(format!("downloaded comic {source}:{comic_id} not found"))
    })?;
    let remaining: Vec<ChapterRecord> = record
        .chapters
        .iter()
        .filter(|chapter| chapter.key != chapter_key)
        .cloned()
        .collect();
    if remaining.len() == record.chapters.len() {
        return Err(ApiError::not_found(format!(
            "chapter {chapter_key} of {source}:{comic_id} not found"
        )));
    }
    downloads::update_chapters(&state.db, &source, &comic_id, &remaining)?;
    let directory = paths::chapter_dir(
        &state.config.downloads_root(),
        &source,
        &comic_id,
        &chapter_key,
    );
    let files_removed = remove_dir(&directory)?;
    Ok(Json(json!({
        "deleted": true,
        "source": source,
        "comicId": comic_id,
        "chapterKey": chapter_key,
        "filesRemoved": files_removed,
    })))
}

/// `GET /api/v1/downloads/assets?source=&comicId=&chapterId=&path=`
#[derive(Debug, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct AssetQuery {
    pub source: String,
    pub comic_id: String,
    pub chapter_id: String,
    pub path: String,
    /// 请求方已缓存过的 ETag。
    #[serde(default)]
    pub etag: Option<String>,
}

pub async fn asset(
    State(state): State<AppState>,
    Query(query): Query<AssetQuery>,
    request_headers: axum::http::HeaderMap,
) -> ApiResult<Response> {
    if query.source.trim().is_empty()
        || query.comic_id.trim().is_empty()
        || query.chapter_id.trim().is_empty()
        || query.path.trim().is_empty()
    {
        return Err(ApiError::bad_request(
            "source, comicId, chapterId and path are required",
        ));
    }
    // canonical 布局 + 严格越界校验：任何 `..` / 绝对路径都会在这里被拒绝。
    let file_path = paths::download_asset_path(
        &state.config.downloads_root(),
        &query.source,
        &query.comic_id,
        &query.chapter_id,
        &query.path,
    )
    .map_err(|error| ApiError::bad_request(error.to_string()))?;
    paths::ensure_within_root(&state.config.downloads_root(), &file_path)
        .map_err(|error| ApiError::bad_request(error.to_string()))?;

    let metadata = match std::fs::metadata(&file_path) {
        Ok(metadata) if metadata.is_file() => metadata,
        _ => return Err(ApiError::not_found("asset not found")),
    };
    let bytes = std::fs::read(&file_path)?;
    let etag = build_etag(metadata.len(), &bytes);

    let client_etag = query
        .etag
        .clone()
        .or_else(|| {
            request_headers
                .get(header::IF_NONE_MATCH)
                .and_then(|value| value.to_str().ok())
                .map(str::to_string)
        })
        .unwrap_or_default();
    if client_etag.trim_matches('"') == etag.trim_matches('"') {
        let mut response = StatusCode::NOT_MODIFIED.into_response();
        response.headers_mut().insert(
            header::ETAG,
            HeaderValue::from_str(&etag).unwrap_or_else(|_| HeaderValue::from_static("\"\"")),
        );
        return Ok(response);
    }

    let content_type = image::detect_content_type(&bytes);
    let mut response = Response::new(Body::from(bytes));
    let headers = response.headers_mut();
    headers.insert(header::CONTENT_TYPE, HeaderValue::from_static(content_type));
    headers.insert(
        header::CACHE_CONTROL,
        HeaderValue::from_static(IMMUTABLE_CACHE),
    );
    headers.insert(
        header::ETAG,
        HeaderValue::from_str(&etag).unwrap_or_else(|_| HeaderValue::from_static("\"\"")),
    );
    Ok(response)
}

/// `GET /api/v1/downloads/comics/{source}/{comicId}/export?format=zip|cbz&chapters=a,b`
#[derive(Debug, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct ExportQuery {
    #[serde(default)]
    pub format: Option<String>,
    #[serde(default)]
    pub chapters: Option<String>,
}

pub async fn export_comic(
    State(state): State<AppState>,
    Path((source, comic_id)): Path<(String, String)>,
    Query(query): Query<ExportQuery>,
) -> ApiResult<Response> {
    let record = downloads::get(&state.db, &source, &comic_id)?.ok_or_else(|| {
        ApiError::not_found(format!("downloaded comic {source}:{comic_id} not found"))
    })?;
    let format = query.format.unwrap_or_else(|| "zip".to_string());
    let extension = match format.trim().to_ascii_lowercase().as_str() {
        "zip" => "zip".to_string(),
        "cbz" => "cbz".to_string(),
        other => {
            return Err(ApiError::bad_request(format!(
                "unsupported format: {other}"
            )));
        }
    };
    let selected: Vec<&ChapterRecord> = match query.chapters.as_deref() {
        Some(raw) if !raw.trim().is_empty() => {
            let wanted: Vec<&str> = raw
                .split(',')
                .map(str::trim)
                .filter(|s| !s.is_empty())
                .collect();
            record
                .chapters
                .iter()
                .filter(|chapter| wanted.contains(&chapter.key.as_str()))
                .collect()
        }
        _ => record.chapters.iter().collect(),
    };
    if selected.is_empty() {
        return Err(ApiError::not_found("no chapters selected for export"));
    }

    let mut entries = Vec::new();
    entries.push(ExportEntry {
        name: "metadata.json".to_string(),
        source: ExportSource::Bytes(record.detail.to_string().into_bytes()),
    });
    entries.push(ExportEntry {
        name: "chapters.json".to_string(),
        source: ExportSource::Bytes(serde_json::to_vec_pretty(&selected).unwrap_or_default()),
    });

    let root = state.config.downloads_root();
    for (chapter_index, chapter) in selected.iter().enumerate() {
        let folder = format!(
            "{:03} - {}",
            chapter_index + 1,
            safe_entry_name(&chapter.title, &chapter.key)
        );
        for page in &chapter.pages {
            if page.asset.trim().is_empty() {
                continue;
            }
            let path = root.join(page.asset.replace('/', std::path::MAIN_SEPARATOR_STR));
            if !paths::is_within_root(&root, &path) {
                continue;
            }
            if !path.is_file() {
                continue;
            }
            let extension = entry_extension(page.resolved_asset_key(), &path);
            entries.push(ExportEntry {
                name: format!("{folder}/{:03}.{extension}", page.index.saturating_add(1)),
                source: ExportSource::File(path),
            });
        }
    }

    let file_name = format!(
        "{}.{extension}",
        safe_entry_name(&record.title, &record.comic_id)
    );
    let body = Body::from_stream(stream_zip(entries));
    let mut response = Response::new(body);
    response.headers_mut().insert(
        header::CONTENT_TYPE,
        HeaderValue::from_static("application/zip"),
    );
    response
        .headers_mut()
        .insert(header::CONTENT_DISPOSITION, content_disposition(&file_name));
    Ok(response)
}

/// `Content-Disposition` 头：浏览器下载直接用这里的文件名。
///
/// 漫画标题常是中文，而 `filename=` 只能是 ASCII（`HeaderValue::from_str` 遇到
/// 非 ASCII 会失败，旧实现会退化成裸 `attachment`，浏览器只能拿 URL 最后一段
/// 当文件名）。因此同时给两种写法：ASCII 兜底 + RFC 5987 的 `filename*=UTF-8''`，
/// 支持后者的浏览器优先用后者。
pub(crate) fn content_disposition(file_name: &str) -> HeaderValue {
    let fallback: String = file_name
        .chars()
        .map(|ch| {
            if ch.is_ascii_alphanumeric() || matches!(ch, ' ' | '.' | '_' | '-' | '(' | ')') {
                ch
            } else {
                '_'
            }
        })
        .collect();
    // 整名都是非 ASCII 时（例如「测试漫画」）兜底成 `download`，别给一串下划线。
    let fallback = if fallback.chars().any(|ch| ch.is_ascii_alphanumeric()) {
        fallback
    } else {
        "download".to_string()
    };
    let value = format!(
        "attachment; filename=\"{fallback}\"; filename*=UTF-8''{}",
        encode_component(file_name)
    );
    HeaderValue::from_str(&value).unwrap_or_else(|_| HeaderValue::from_static("attachment"))
}

/// `GET /api/v1/downloads/tasks`
pub async fn list_tasks(State(state): State<AppState>) -> ApiResult<Json<Value>> {
    let tasks = state.downloads.list().await;
    Ok(Json(json!({ "items": tasks, "count": tasks.len() })))
}

/// `POST /api/v1/downloads/tasks`
pub async fn create_task(
    State(state): State<AppState>,
    Json(request): Json<EnqueueRequest>,
) -> ApiResult<(StatusCode, Json<Value>)> {
    let task = state
        .downloads
        .submit(request)
        .await
        .map_err(|error| ApiError::bad_request(error.to_string()))?;
    Ok((StatusCode::ACCEPTED, Json(task_json(&task))))
}

/// `POST /api/v1/downloads/tasks/{taskKey}/cancel`
pub async fn cancel_task(
    State(state): State<AppState>,
    Path(task_key): Path<String>,
) -> ApiResult<Json<Value>> {
    let task = state
        .downloads
        .cancel(&task_key)
        .await
        .map_err(|error| ApiError::not_found(error.to_string()))?;
    Ok(Json(task_json(&task)))
}

/// `POST /api/v1/downloads/tasks/{taskKey}/retry`
pub async fn retry_task(
    State(state): State<AppState>,
    Path(task_key): Path<String>,
) -> ApiResult<Json<Value>> {
    let task = state
        .downloads
        .retry(&task_key)
        .await
        .map_err(|error| ApiError::conflict(error.to_string()))?;
    Ok(Json(task_json(&task)))
}

/// `DELETE /api/v1/downloads/tasks/{taskKey}`
pub async fn delete_task(
    State(state): State<AppState>,
    Path(task_key): Path<String>,
) -> ApiResult<Json<Value>> {
    let removed = state
        .downloads
        .remove(&task_key)
        .await
        .map_err(|error| ApiError::conflict(error.to_string()))?;
    if !removed {
        return Err(ApiError::not_found(format!(
            "unknown download task {task_key}"
        )));
    }
    Ok(Json(json!({ "deleted": true, "taskKey": task_key })))
}

fn task_json(task: &TaskView) -> Value {
    json!({ "task": task })
}

/// 资产 URL（供 Web 客户端直接 `<img src>`）。
fn asset_url(source: &str, comic_id: &str, chapter_id: &str, path: &str) -> String {
    format!(
        "/api/v1/downloads/assets?source={}&comicId={}&chapterId={}&path={}",
        encode_component(source),
        encode_component(comic_id),
        encode_component(chapter_id),
        encode_component(path),
    )
}

/// RFC 3986 的 query 组件转义（只保留 unreserved 字符）。
pub(crate) fn encode_component(raw: &str) -> String {
    let mut out = String::with_capacity(raw.len());
    for byte in raw.as_bytes() {
        match byte {
            b'A'..=b'Z' | b'a'..=b'z' | b'0'..=b'9' | b'-' | b'.' | b'_' | b'~' => {
                out.push(*byte as char)
            }
            other => out.push_str(&format!("%{other:02X}")),
        }
    }
    out
}

fn build_etag(len: u64, bytes: &[u8]) -> String {
    // 长度 + 首尾各 64 字节的简单校验和足够区分「同一路径内容变了」。
    let mut hash: u64 = len;
    for byte in bytes.iter().take(64).chain(bytes.iter().rev().take(64)) {
        hash = hash.wrapping_mul(1099511628211).wrapping_add(*byte as u64);
    }
    format!("\"{len:x}-{hash:x}\"")
}

fn remove_dir(directory: &std::path::Path) -> ApiResult<bool> {
    if !directory.exists() {
        return Ok(false);
    }
    std::fs::remove_dir_all(directory).map_err(|error| {
        ApiError::internal(anyhow::anyhow!(
            "failed to remove {}: {error}",
            directory.display()
        ))
    })?;
    Ok(true)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn encodes_query_components() {
        assert_eq!(encode_component("a b/c"), "a%20b%2Fc");
        assert_eq!(encode_component("hé"), "h%C3%A9");
        assert_eq!(encode_component("ok-._~"), "ok-._~");
    }

    #[test]
    fn etag_is_stable_and_changes_with_content() {
        let first = build_etag(3, b"abc");
        assert_eq!(first, build_etag(3, b"abc"));
        assert_ne!(first, build_etag(3, b"abd"));
        assert_ne!(first, build_etag(4, b"abca"));
        assert!(first.starts_with('"') && first.ends_with('"'));
    }

    #[test]
    fn asset_url_is_escaped() {
        let url = asset_url("bika", "c 1", "ch/1", "https://x/a.webp");
        assert!(url.contains("c%201"));
        assert!(url.contains("ch%2F1"));
        assert!(url.contains("https%3A%2F%2Fx%2Fa.webp"));
    }

    #[test]
    fn content_disposition_keeps_ascii_and_encodes_utf8() {
        // 纯 ASCII 标题：两种写法都保持原样。
        let value = content_disposition("Test Comic.zip");
        assert_eq!(
            value.to_str().unwrap(),
            "attachment; filename=\"Test Comic.zip\"; filename*=UTF-8''Test%20Comic.zip"
        );

        // 中文标题：ASCII 兜底名字仍然合法，UTF-8 名字走 RFC 5987。
        let value = content_disposition("测试漫画 01.zip");
        let text = value.to_str().expect("header stays ascii");
        assert!(
            text.contains("filename=\"____ 01.zip\""),
            "unexpected ascii fallback: {text}"
        );
        assert!(
            text.contains("filename*=UTF-8''%E6%B5%8B%E8%AF%95%E6%BC%AB%E7%94%BB%2001.zip"),
            "unexpected utf-8 fallback: {text}"
        );

        // 完全没有 ASCII 字母数字时兜底成 `download`，而不是一串下划线。
        let value = content_disposition("漫画");
        assert_eq!(
            value.to_str().unwrap(),
            r#"attachment; filename="download"; filename*=UTF-8''%E6%BC%AB%E7%94%BB"#
        );

        // 引号 / 反斜杠不能破坏 header 结构。
        let value = content_disposition("a\"b\\c.zip");
        let text = value.to_str().unwrap();
        assert!(text.contains("filename=\"a_b_c.zip\""), "{text}");
    }
}
