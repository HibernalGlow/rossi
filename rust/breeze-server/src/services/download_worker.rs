//! 下载队列与后台 worker。
//!
//! 队列是**内存**队列（服务端进程内的 Tokio 任务 + 有界状态表），职责：
//! 1. 调插件 `getComicDetail` / `getChapter` 拿元数据与分页；
//! 2. 逐页调 `fetchImageBytes` 下载（必要时做禁漫反混淆）；
//! 3. 用 [`breeze_core::paths`] 的 canonical 布局原子落盘；
//! 4. 把结果提交到 `UnifiedComicDownload`，并通过 WebSocket 播报进度。
//!
//! worker 串行执行任务：图源对并发比较敏感，串行更稳，也不需要额外的限流器。

use std::collections::HashMap;
use std::path::{Path, PathBuf};
use std::sync::Arc;
use std::sync::atomic::{AtomicBool, Ordering};

use anyhow::{Context, Result, bail};
use breeze_core::paths;
use serde::{Deserialize, Serialize};
use serde_json::{Map, Value, json};
use tokio::sync::{Mutex, mpsc};

use crate::db::Db;
use crate::db::downloads::{self, ChapterRecord, ComicRecord, PageRecord};
use crate::db::plugins::{self, now_millis};
use crate::events::EventBus;
use crate::services::plugin_runtime::PluginService;

/// 单张图片下载超时。
pub const DEFAULT_IMAGE_TIMEOUT_MS: u64 = 30_000;

/// 任务状态。
#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize)]
#[serde(rename_all = "camelCase")]
pub enum TaskStatus {
    Queued,
    Running,
    Completed,
    Failed,
    Cancelled,
}

impl TaskStatus {
    pub fn is_active(self) -> bool {
        matches!(self, Self::Queued | Self::Running)
    }
}

/// 对外的任务视图。
#[derive(Clone, Debug, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct TaskView {
    pub key: String,
    pub source: String,
    pub comic_id: String,
    pub title: String,
    /// 只下载这些章节（空表示全部）。
    pub chapters: Vec<String>,
    pub status: TaskStatus,
    pub done_chapters: usize,
    pub total_chapters: usize,
    pub pages_done: usize,
    pub error: Option<String>,
    pub created_at: i64,
    pub started_at: Option<i64>,
    pub finished_at: Option<i64>,
}

/// 入队请求。
#[derive(Clone, Debug, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct EnqueueRequest {
    /// 插件 uuid，同时也是 QJS runtime 名与 `source`。
    #[serde(alias = "uuid", alias = "from", alias = "pluginId")]
    pub source: String,
    #[serde(alias = "comic_id", alias = "id")]
    pub comic_id: String,
    #[serde(default)]
    pub title: Option<String>,
    /// 只下载这些章节 key；空表示全部。
    #[serde(default)]
    pub chapters: Vec<String>,
    /// 强制启用 / 关闭禁漫反混淆（默认按插件身份判断）。
    #[serde(default)]
    pub deobfuscate: Option<bool>,
    #[serde(default)]
    pub image_timeout_ms: Option<u64>,
}

struct TaskState {
    view: TaskView,
    cancel: Arc<AtomicBool>,
    deobfuscate: Option<bool>,
    image_timeout_ms: u64,
}

struct Inner {
    db: Db,
    plugins: Arc<PluginService>,
    events: Arc<EventBus>,
    root: PathBuf,
    tasks: Mutex<HashMap<String, TaskState>>,
    queue: mpsc::UnboundedSender<String>,
}

/// 下载服务句柄（clone 廉价）。
#[derive(Clone)]
pub struct DownloadService {
    inner: Arc<Inner>,
}

impl DownloadService {
    /// 创建服务并启动 worker。
    pub fn new(
        db: Db,
        plugins: Arc<PluginService>,
        events: Arc<EventBus>,
        downloads_root: impl Into<PathBuf>,
    ) -> Self {
        let (queue, receiver) = mpsc::unbounded_channel();
        let inner = Arc::new(Inner {
            db,
            plugins,
            events,
            root: downloads_root.into(),
            tasks: Mutex::new(HashMap::new()),
            queue,
        });
        tokio::spawn(worker_loop(Arc::clone(&inner), receiver));
        Self { inner }
    }

    /// 入队（同一本漫画已在队列 / 运行中时直接返回现有任务）。
    pub async fn submit(&self, request: EnqueueRequest) -> Result<TaskView> {
        let source = request.source.trim().to_string();
        let comic_id = request.comic_id.trim().to_string();
        if source.is_empty() || comic_id.is_empty() {
            bail!("source and comicId are required");
        }
        let info = plugins::get(&self.inner.db, &source)?
            .with_context(|| format!("unknown plugin {source}"))?;
        if info.is_deleted {
            bail!("plugin {source} is deleted");
        }
        if !info.is_enabled {
            bail!("plugin {source} is disabled");
        }

        let key = task_key(&source, &comic_id);
        let mut tasks = self.inner.tasks.lock().await;
        if let Some(existing) = tasks.get_mut(&key) {
            if existing.view.status.is_active() {
                // 仍在排队时 worker 还没读 `view.chapters`，可以把新章节并进去；
                // 已经在跑就不能再改集合（worker 已按旧集合开始执行）。
                let merged = existing.view.status == TaskStatus::Queued
                    && merge_requested_chapters(&mut existing.view, &request.chapters);
                let view = existing.view.clone();
                drop(tasks);
                if merged {
                    self.inner.events.publish("download.task", json!(view));
                }
                return Ok(view);
            }
        }
        let view = TaskView {
            key: key.clone(),
            source: source.clone(),
            comic_id: comic_id.clone(),
            title: request
                .title
                .clone()
                .unwrap_or_else(|| comic_id.clone())
                .trim()
                .to_string(),
            chapters: request.chapters.clone(),
            status: TaskStatus::Queued,
            done_chapters: 0,
            total_chapters: 0,
            pages_done: 0,
            error: None,
            created_at: now_millis(),
            started_at: None,
            finished_at: None,
        };
        tasks.insert(
            key.clone(),
            TaskState {
                view: view.clone(),
                cancel: Arc::new(AtomicBool::new(false)),
                deobfuscate: request.deobfuscate,
                image_timeout_ms: request.image_timeout_ms.unwrap_or(DEFAULT_IMAGE_TIMEOUT_MS),
            },
        );
        drop(tasks);

        self.inner.events.publish("download.task", json!(view));
        let _ = self.inner.queue.send(key);
        Ok(view)
    }

    pub async fn list(&self) -> Vec<TaskView> {
        let tasks = self.inner.tasks.lock().await;
        let mut views: Vec<TaskView> = tasks.values().map(|state| state.view.clone()).collect();
        views.sort_by_key(|view| view.created_at);
        views
    }

    pub async fn get(&self, key: &str) -> Option<TaskView> {
        self.inner
            .tasks
            .lock()
            .await
            .get(key)
            .map(|state| state.view.clone())
    }

    /// 请求取消；运行中的任务会在下一处分页检查点退出。
    pub async fn cancel(&self, key: &str) -> Result<TaskView> {
        let mut tasks = self.inner.tasks.lock().await;
        let state = tasks
            .get_mut(key)
            .with_context(|| format!("unknown download task {key}"))?;
        state.cancel.store(true, Ordering::SeqCst);
        if state.view.status == TaskStatus::Queued {
            state.view.status = TaskStatus::Cancelled;
            state.view.finished_at = Some(now_millis());
        }
        let view = state.view.clone();
        drop(tasks);
        self.inner.events.publish("download.task", json!(view));
        Ok(view)
    }

    /// 重跑一个已结束的任务。
    pub async fn retry(&self, key: &str) -> Result<TaskView> {
        let mut tasks = self.inner.tasks.lock().await;
        let state = tasks
            .get_mut(key)
            .with_context(|| format!("unknown download task {key}"))?;
        if state.view.status.is_active() {
            bail!("download task {key} is still active");
        }
        state.view.status = TaskStatus::Queued;
        state.view.error = None;
        state.view.done_chapters = 0;
        state.view.pages_done = 0;
        state.view.started_at = None;
        state.view.finished_at = None;
        state.cancel = Arc::new(AtomicBool::new(false));
        let view = state.view.clone();
        drop(tasks);
        self.inner.events.publish("download.task", json!(view));
        let _ = self.inner.queue.send(key.to_string());
        Ok(view)
    }

    /// 从状态表里移除（不影响磁盘文件）。
    pub async fn remove(&self, key: &str) -> Result<bool> {
        let mut tasks = self.inner.tasks.lock().await;
        let Some(state) = tasks.get(key) else {
            return Ok(false);
        };
        if state.view.status.is_active() {
            bail!("download task {key} is still active; cancel it first");
        }
        tasks.remove(key);
        Ok(true)
    }
}

/// 把新请求的章节并进**排队中**的任务。
///
/// 只在双方都给出具体章节时合并：任一侧为空表示「整本」，整本天然覆盖
/// 新请求，既不需要裁剪也不会被裁剪。返回是否真的改动了集合。
fn merge_requested_chapters(view: &mut TaskView, requested: &[String]) -> bool {
    if requested.is_empty() || view.chapters.is_empty() {
        return false;
    }
    let mut changed = false;
    for chapter in requested {
        let chapter = chapter.trim();
        if chapter.is_empty() {
            continue;
        }
        if !view.chapters.iter().any(|existing| existing == chapter) {
            view.chapters.push(chapter.to_string());
            changed = true;
        }
    }
    changed
}

/// 任务 key：`{source}:{comicId}`，只保留路径安全字符。
pub fn task_key(source: &str, comic_id: &str) -> String {
    let raw = format!("{}:{}", source.trim(), comic_id.trim());
    raw.chars()
        .map(|ch| {
            if ch.is_ascii_alphanumeric() || matches!(ch, '_' | '-' | '.' | ':') {
                ch
            } else {
                '_'
            }
        })
        .collect()
}

async fn worker_loop(inner: Arc<Inner>, mut receiver: mpsc::UnboundedReceiver<String>) {
    while let Some(key) = receiver.recv().await {
        let Some((view, cancel)) = ({
            let mut tasks = inner.tasks.lock().await;
            let Some(state) = tasks.get_mut(&key) else {
                continue;
            };
            if state.view.status != TaskStatus::Queued {
                continue;
            }
            state.view.status = TaskStatus::Running;
            state.view.started_at = Some(now_millis());
            Some((state.view.clone(), Arc::clone(&state.cancel)))
        }) else {
            continue;
        };
        inner.events.publish("download.task", json!(view));

        let outcome = inner.run_task(&key, &cancel).await;
        let mut tasks = inner.tasks.lock().await;
        let Some(state) = tasks.get_mut(&key) else {
            continue;
        };
        state.view.finished_at = Some(now_millis());
        match outcome {
            Ok(()) if cancel.load(Ordering::SeqCst) => {
                state.view.status = TaskStatus::Cancelled;
            }
            Ok(()) => {
                state.view.status = TaskStatus::Completed;
                state.view.error = None;
            }
            Err(error) if cancel.load(Ordering::SeqCst) => {
                state.view.status = TaskStatus::Cancelled;
                state.view.error = None;
                tracing::debug!("download task {key} cancelled: {error:#}");
            }
            Err(error) => {
                state.view.status = TaskStatus::Failed;
                state.view.error = Some(format!("{error:#}"));
                tracing::warn!("download task {key} failed: {error:#}");
            }
        }
        let view = state.view.clone();
        drop(tasks);
        inner.events.publish("download.task", json!(view));
    }
}

impl Inner {
    async fn run_task(&self, key: &str, cancel: &AtomicBool) -> Result<()> {
        let (source, comic_id, requested_chapters, deobfuscate, timeout_ms) = {
            let tasks = self.tasks.lock().await;
            let state = tasks
                .get(key)
                .with_context(|| format!("unknown download task {key}"))?;
            (
                state.view.source.clone(),
                state.view.comic_id.clone(),
                state.view.chapters.clone(),
                state.deobfuscate,
                state.image_timeout_ms,
            )
        };
        let deobfuscate =
            deobfuscate.unwrap_or_else(|| plugin_wants_deobfuscation(&self.plugins, &source));

        // 1) 详情
        let detail = self
            .plugins
            .call_json(
                &source,
                &source,
                "getComicDetail",
                &json!({ "comicId": comic_id, "extern": {} }),
                "",
            )
            .await
            .context("getComicDetail failed")?;
        let detail_data = detail
            .get("data")
            .cloned()
            .unwrap_or_else(|| detail.clone());

        let mut record = downloads::get(&self.db, &source, &comic_id)?
            .unwrap_or_else(|| ComicRecord::new(&source, &comic_id, &comic_id));
        apply_detail(&mut record, &detail_data);
        record.detail = detail.clone();
        record.storage_root = paths::comic_dir(&self.root, &source, &comic_id)
            .to_string_lossy()
            .to_string();

        // 2) 章节选择
        let available = extract_chapters(&detail_data);
        if available.is_empty() {
            bail!("plugin {source} returned no chapters for {comic_id}");
        }
        let targets: Vec<ChapterRecord> = if requested_chapters.is_empty() {
            available
        } else {
            requested_chapters
                .iter()
                .filter_map(|wanted| {
                    available
                        .iter()
                        .find(|chapter| &chapter.key == wanted)
                        .cloned()
                        .or_else(|| {
                            // 允许按 order 选择
                            wanted
                                .parse::<i64>()
                                .ok()
                                .and_then(|order| {
                                    available.iter().find(|chapter| chapter.order == order)
                                })
                                .cloned()
                        })
                })
                .collect()
        };
        if targets.is_empty() {
            bail!("none of the requested chapters exist in {comic_id}");
        }

        self.set_total(key, targets.len()).await;

        // 3) 逐章下载
        for (index, chapter) in targets.iter().enumerate() {
            if cancel.load(Ordering::SeqCst) {
                return Ok(());
            }
            let pages = self
                .fetch_chapter_pages(&source, &comic_id, &chapter.key)
                .await
                .with_context(|| format!("chapter {} failed", chapter.key))?;
            let mut stored = ChapterRecord {
                key: chapter.key.clone(),
                title: chapter.title.clone(),
                order: chapter.order,
                pages: Vec::with_capacity(pages.len()),
            };
            let mut asset_keys: Vec<String> = Vec::with_capacity(pages.len());
            for (page_index, page) in pages.iter().enumerate() {
                if cancel.load(Ordering::SeqCst) {
                    return Ok(());
                }
                let url = page.url.trim();
                if url.is_empty() {
                    continue;
                }
                let image = self
                    .plugins
                    .fetch_image(&source, &source, url, timeout_ms, deobfuscate, "")
                    .await?;
                if image.status_code.is_some_and(|code| code >= 400) || image.bytes.is_empty() {
                    bail!(
                        "image {url} failed (status={:?}, bytes={})",
                        image.status_code,
                        image.bytes.len()
                    );
                }
                // 与 App 相同的存储 key：插件 path 优先，url 兜底；
                // 同一章里重复时加页序号前缀，避免互相覆盖。
                let base_key = page.resolved_asset_key().trim();
                let base_key = if base_key.is_empty() { url } else { base_key };
                let asset_key = if asset_keys.iter().any(|used| used == base_key) {
                    format!("{page_index}-{base_key}")
                } else {
                    base_key.to_string()
                };
                asset_keys.push(asset_key.clone());
                let target = paths::download_asset_path(
                    &self.root,
                    &source,
                    &comic_id,
                    &chapter.key,
                    &asset_key,
                )?;
                paths::write_bytes_atomically(&target, &image.bytes)?;
                let asset = relative_asset_path(&self.root, &target);
                stored.pages.push(PageRecord {
                    index: page_index as u32,
                    url: url.to_string(),
                    path: page.path.clone(),
                    asset,
                    asset_key,
                });
                self.add_page(key).await;
            }
            merge_chapter(&mut record.chapters, stored);
            downloads::upsert(&self.db, &record)?;
            self.add_chapter(key).await;
            tracing::info!(
                "download {key}: chapter {}/{} done ({})",
                index + 1,
                targets.len(),
                chapter.key
            );
        }

        // 4) 收尾提交
        record.downloaded_at = now_millis();
        record.updated_at = now_millis();
        downloads::upsert(&self.db, &record)?;
        Ok(())
    }

    async fn fetch_chapter_pages(
        &self,
        source: &str,
        comic_id: &str,
        chapter_id: &str,
    ) -> Result<Vec<PageRecord>> {
        let response = self
            .plugins
            .call_json(
                source,
                source,
                "getChapter",
                &json!({ "comicId": comic_id, "chapterId": chapter_id, "extern": {} }),
                "",
            )
            .await?;
        Ok(extract_pages(&response))
    }

    async fn set_total(&self, key: &str, total: usize) {
        let view = {
            let mut tasks = self.tasks.lock().await;
            let Some(state) = tasks.get_mut(key) else {
                return;
            };
            state.view.total_chapters = total;
            state.view.clone()
        };
        self.events.publish("download.progress", json!(view));
    }

    async fn add_page(&self, key: &str) {
        let view = {
            let mut tasks = self.tasks.lock().await;
            let Some(state) = tasks.get_mut(key) else {
                return;
            };
            state.view.pages_done += 1;
            state.view.clone()
        };
        self.events.publish("download.progress", json!(view));
    }

    async fn add_chapter(&self, key: &str) {
        let view = {
            let mut tasks = self.tasks.lock().await;
            let Some(state) = tasks.get_mut(key) else {
                return;
            };
            state.view.done_chapters += 1;
            state.view.clone()
        };
        self.events.publish("download.progress", json!(view));
    }
}

fn plugin_wants_deobfuscation(plugins: &PluginService, source: &str) -> bool {
    if source == breeze_core::builtin_plugins::JM_PLUGIN_UUID {
        return true;
    }
    let Ok(info) = plugins.plugin_info(source) else {
        return false;
    };
    ["isJm", "isJM", "deobfuscate"]
        .iter()
        .any(|key| info.get(*key).and_then(Value::as_bool).unwrap_or(false))
}

/// 把插件详情里的 `normal.comicInfo` 搬到记录上。
fn apply_detail(record: &mut ComicRecord, detail: &Value) {
    let normal = detail.get("normal").unwrap_or(detail);
    let Some(info) = normal.get("comicInfo").and_then(Value::as_object) else {
        return;
    };
    if let Some(title) = info.get("title").and_then(Value::as_str) {
        if !title.trim().is_empty() {
            record.title = title.trim().to_string();
        }
    }
    if let Some(description) = info.get("description").and_then(Value::as_str) {
        record.description = description.to_string();
    }
    if let Some(cover) = info.get("cover").or_else(|| info.get("image")) {
        record.cover = cover.clone();
    }
    if let Some(creator) = info.get("creator") {
        record.creator = creator.clone();
    }
    if let Some(title_meta) = info.get("titleMeta") {
        record.title_meta = title_meta.clone();
    }
    if let Some(metadata) = info.get("metadata") {
        record.metadata = metadata.clone();
    }
    record.total_views = int_field(normal, "totalViews");
    record.total_likes = int_field(normal, "totalLikes");
    record.total_comments = int_field(normal, "totalComments");
    record.is_favourite = bool_field(normal, "isFavourite");
    record.is_liked = bool_field(normal, "isLiked");
    record.allow_comment = bool_field(normal, "allowComments");
    record.allow_like = bool_field(normal, "allowLike");
    record.allow_favorite = bool_field(normal, "allowCollected");
    record.allow_download = bool_field(normal, "allowDownload");
}

/// 从详情里取章节列表：兼容 `normal.eps` / `eps` / `chapters`。
fn extract_chapters(detail: &Value) -> Vec<ChapterRecord> {
    let normal = detail.get("normal").unwrap_or(detail);
    let candidates = [
        normal.get("eps"),
        normal.get("chapters"),
        detail.get("eps"),
        detail.get("chapters"),
    ];
    for candidate in candidates.into_iter().flatten() {
        let Some(items) = candidate.as_array() else {
            continue;
        };
        let chapters: Vec<ChapterRecord> = items
            .iter()
            .filter_map(|item| {
                let map = item.as_object()?;
                let key = string_of(map, &["id", "epId", "chapterId", "logicalKey"])?;
                if key.is_empty() {
                    return None;
                }
                Some(ChapterRecord {
                    key,
                    title: string_of(map, &["name", "title", "epName"]).unwrap_or_default(),
                    order: map.get("order").and_then(Value::as_i64).unwrap_or_default(),
                    pages: Vec::new(),
                })
            })
            .collect();
        if !chapters.is_empty() {
            return chapters;
        }
    }
    Vec::new()
}

/// 从 `getChapter` 响应里取分页。
fn extract_pages(response: &Value) -> Vec<PageRecord> {
    let data = response.get("data").unwrap_or(response);
    let chapter = data
        .get("chapter")
        .or_else(|| response.get("chapter"))
        .unwrap_or(data);
    let pages = chapter
        .get("pages")
        .or_else(|| chapter.get("docs"))
        .and_then(Value::as_array)
        .cloned()
        .unwrap_or_default();
    pages
        .into_iter()
        .enumerate()
        .filter_map(|(index, page)| {
            let map = page.as_object()?;
            let url = string_of(map, &["url", "fileServer", "src"]).unwrap_or_default();
            let path = string_of(map, &["path", "name", "id"]).unwrap_or_default();
            Some(PageRecord {
                index: index as u32,
                url,
                path,
                asset: String::new(),
                asset_key: String::new(),
            })
        })
        .collect()
}

fn string_of(map: &Map<String, Value>, keys: &[&str]) -> Option<String> {
    keys.iter()
        .find_map(|key| map.get(*key).and_then(Value::as_str))
        .map(str::to_string)
}

fn int_field(value: &Value, key: &str) -> i64 {
    value.get(key).and_then(Value::as_i64).unwrap_or_default()
}

fn bool_field(value: &Value, key: &str) -> bool {
    value.get(key).and_then(Value::as_bool).unwrap_or_default()
}

fn merge_chapter(chapters: &mut Vec<ChapterRecord>, chapter: ChapterRecord) {
    match chapters.iter_mut().find(|item| item.key == chapter.key) {
        Some(existing) => *existing = chapter,
        None => chapters.push(chapter),
    }
}

fn relative_asset_path(root: &Path, path: &Path) -> String {
    path.strip_prefix(root)
        .unwrap_or(path)
        .components()
        .map(|component| component.as_os_str().to_string_lossy())
        .collect::<Vec<_>>()
        .join("/")
}

#[cfg(test)]
mod tests {
    use super::*;

    fn queued_view(chapters: &[&str]) -> TaskView {
        TaskView {
            key: "breeze:c1".to_string(),
            source: "breeze".to_string(),
            comic_id: "c1".to_string(),
            title: "测试漫画".to_string(),
            chapters: chapters.iter().map(|s| s.to_string()).collect(),
            status: TaskStatus::Queued,
            done_chapters: 0,
            total_chapters: 0,
            pages_done: 0,
            error: None,
            created_at: 0,
            started_at: None,
            finished_at: None,
        }
    }

    #[test]
    fn merges_new_chapters_into_queued_task() {
        let mut view = queued_view(&["ep1"]);
        assert!(merge_requested_chapters(&mut view, &["ep2".to_string()]));
        assert_eq!(view.chapters, vec!["ep1".to_string(), "ep2".to_string()]);
        // 重复请求不再改动
        assert!(!merge_requested_chapters(&mut view, &["ep2".to_string()]));
        assert_eq!(view.chapters.len(), 2);
    }

    #[test]
    fn whole_comic_requests_are_never_trimmed_or_merged() {
        // 任务是「整本」：新请求的章节被整本覆盖，不追加。
        let mut whole = queued_view(&[]);
        assert!(!merge_requested_chapters(&mut whole, &["ep1".to_string()]));
        assert!(whole.chapters.is_empty());

        // 新请求是「整本」：不能把已有集合当成更具体的集合。
        let mut explicit = queued_view(&["ep1"]);
        assert!(!merge_requested_chapters(&mut explicit, &[]));
        assert_eq!(explicit.chapters, vec!["ep1".to_string()]);
    }

    #[test]
    fn task_key_is_route_safe() {
        assert_eq!(task_key("bika", "comic-1"), "bika:comic-1");
        assert_eq!(task_key("a/b", "c d"), "a_b:c_d");
    }

    #[test]
    fn extracts_chapters_from_normal_eps() {
        let detail = json!({
            "normal": {
                "eps": [
                    {"id": "ep1", "name": "First", "order": 1},
                    {"epId": "ep2", "epName": "Second", "order": 2}
                ]
            }
        });
        let chapters = extract_chapters(&detail);
        assert_eq!(chapters.len(), 2);
        assert_eq!(chapters[0].key, "ep1");
        assert_eq!(chapters[1].title, "Second");
    }

    #[test]
    fn extracts_pages_from_chapter_envelope() {
        let response = json!({
            "data": {"chapter": {"pages": [
                {"url": "https://x/1.jpg", "path": "1.jpg"},
                {"url": "https://x/2.jpg"}
            ]}}
        });
        let pages = extract_pages(&response);
        assert_eq!(pages.len(), 2);
        assert_eq!(pages[0].url, "https://x/1.jpg");
        assert_eq!(pages[1].index, 1);
    }

    #[test]
    fn merges_chapters_by_key() {
        let mut chapters = vec![ChapterRecord {
            key: "a".to_string(),
            title: "old".to_string(),
            order: 1,
            pages: Vec::new(),
        }];
        merge_chapter(
            &mut chapters,
            ChapterRecord {
                key: "a".to_string(),
                title: "new".to_string(),
                order: 1,
                pages: Vec::new(),
            },
        );
        assert_eq!(chapters.len(), 1);
        assert_eq!(chapters[0].title, "new");
    }
}
