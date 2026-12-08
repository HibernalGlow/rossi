use std::path::Path;
use std::sync::Arc;

use async_trait::async_trait;
use serde_json::{Value, json};
use venire_cli_core::{
    ArgKind, ArgSpec, CapabilityRegistry, CliError, CliModule, CliResult, CommandDescriptor,
    CommandHandler, LibraryScanProvider, LibraryScanReport, MediaSearchHit, OutputSink,
    Permissions, RuntimeContext, StreamEvent, UnifiedSearchProvider,
};

const ARCHIVE_EXTENSIONS: &[&str] = &["cbz", "cbr", "cb7", "zip", "rar", "7z", "pdf", "epub"];

fn scan_directory_sync(root: &Path) -> CliResult<LibraryScanReport> {
    if !root.exists() {
        return Err(CliError::NotFound(format!(
            "漫画目录不存在: {}",
            root.display()
        )));
    }
    let mut scanned_entries = 0usize;
    let mut archives_detected = 0usize;
    let mut folders_detected = 0usize;

    for entry in std::fs::read_dir(root)? {
        let entry = entry?;
        let path = entry.path();
        scanned_entries += 1;
        if path.is_dir() {
            folders_detected += 1;
        } else if let Some(ext) = path.extension().and_then(|e| e.to_str()) {
            let lower = ext.to_ascii_lowercase();
            if ARCHIVE_EXTENSIONS.contains(&lower.as_str()) {
                archives_detected += 1;
            }
        }
    }

    Ok(LibraryScanReport {
        source: "rossi".to_string(),
        root_path: root.display().to_string(),
        scanned_entries,
        archives_detected,
        folders_detected,
    })
}

/// Rossi 跨项目搜索适配器（M2 阶段直连 Rossi SQLite 书架索引）。
pub struct RossiSearchAdapter;

#[async_trait]
impl UnifiedSearchProvider for RossiSearchAdapter {
    fn source_id(&self) -> &'static str {
        "rossi"
    }

    async fn search(&self, query: &str, limit: usize) -> CliResult<Vec<MediaSearchHit>> {
        let _ = (query, limit);
        Ok(Vec::new())
    }
}

/// Rossi 本地漫画库扫描适配器。
pub struct RossiLibraryAdapter;

#[async_trait]
impl LibraryScanProvider for RossiLibraryAdapter {
    fn source_id(&self) -> &'static str {
        "rossi"
    }

    async fn scan(&self, root: &Path) -> CliResult<LibraryScanReport> {
        scan_directory_sync(root)
    }
}

struct RossiSearchHandler;

const SEARCH_ARGS: &[ArgSpec] = &[
    ArgSpec::positional("query", "搜索关键词或标签", ArgKind::String),
    ArgSpec::option("limit", "limit", "最大返回条数", ArgKind::Integer)
        .with_short('n')
        .with_default("20"),
];

#[async_trait]
impl CommandHandler for RossiSearchHandler {
    fn descriptor(&self) -> CommandDescriptor {
        CommandDescriptor {
            id: "rossi.search",
            namespace: "rossi",
            path: &["search"],
            summary: "在 Rossi 本地漫画库与已启用漫画源中搜索",
            args: SEARCH_ARGS,
            permissions: Permissions::ReadOnly,
            streaming: false,
            output_schema: json!({
                "type": "object",
                "properties": {
                    "source": {"type": "string"},
                    "query": {"type": "string"},
                    "hits": {"type": "array"}
                }
            }),
        }
    }

    async fn execute(
        &self,
        _ctx: &RuntimeContext,
        input: Value,
        _sink: &dyn OutputSink,
    ) -> CliResult<Value> {
        let query = input["query"].as_str().unwrap_or_default();
        let limit = input["limit"].as_u64().unwrap_or(20) as usize;
        let hits = RossiSearchAdapter.search(query, limit).await?;
        Ok(json!({
            "source": "rossi",
            "query": query,
            "limit": limit,
            "hits": hits,
            "stage": "M0-skeleton",
        }))
    }
}

struct RossiLibraryScanHandler;

const SCAN_ARGS: &[ArgSpec] = &[ArgSpec::positional(
    "path",
    "要扫描的本地漫画目录路径",
    ArgKind::Path,
)];

#[async_trait]
impl CommandHandler for RossiLibraryScanHandler {
    fn descriptor(&self) -> CommandDescriptor {
        CommandDescriptor {
            id: "rossi.library.scan",
            namespace: "rossi",
            path: &["library", "scan"],
            summary: "扫描本地漫画目录中的散图文件夹与 CBZ/CBR/PDF/EPUB 归档",
            args: SCAN_ARGS,
            permissions: Permissions::ReadOnly,
            streaming: true,
            output_schema: json!({
                "type": "object",
                "properties": {
                    "source": {"type": "string"},
                    "root_path": {"type": "string"},
                    "scanned_entries": {"type": "integer"},
                    "archives_detected": {"type": "integer"},
                    "folders_detected": {"type": "integer"}
                }
            }),
        }
    }

    async fn execute(
        &self,
        _ctx: &RuntimeContext,
        input: Value,
        sink: &dyn OutputSink,
    ) -> CliResult<Value> {
        let raw_path = input["path"]
            .as_str()
            .ok_or_else(|| CliError::InvalidArgument("缺少 path 参数".to_string()))?;
        let path = Path::new(raw_path);
        sink.emit_event(&StreamEvent::progress(
            "rossi.library.scan",
            format!("正在扫描 {}", path.display()),
            0.2,
        ));
        let report = RossiLibraryAdapter.scan(path).await?;
        sink.emit_event(&StreamEvent::progress(
            "rossi.library.scan",
            format!(
                "扫描完成：{} 项（{} 归档 / {} 目录）",
                report.scanned_entries, report.archives_detected, report.folders_detected
            ),
            1.0,
        ));
        Ok(serde_json::to_value(report)?)
    }
}

struct RossiTranslateHandler;

const TRANSLATE_ARGS: &[ArgSpec] = &[
    ArgSpec::positional("path", "漫画图片或章节路径", ArgKind::Path),
    ArgSpec::option("target", "target", "目标语言代码（如 zh-Hans / en）", ArgKind::String)
        .with_default("zh-Hans"),
];

#[async_trait]
impl CommandHandler for RossiTranslateHandler {
    fn descriptor(&self) -> CommandDescriptor {
        CommandDescriptor {
            id: "rossi.translate",
            namespace: "rossi",
            path: &["translate"],
            summary: "对漫画页面执行 OCR 检测、文字擦除与翻译（M2 接入 rossi_ocr_core）",
            args: TRANSLATE_ARGS,
            permissions: Permissions::LocalFsWrite,
            streaming: true,
            output_schema: json!({"type": "object"}),
        }
    }

    async fn execute(
        &self,
        _ctx: &RuntimeContext,
        input: Value,
        _sink: &dyn OutputSink,
    ) -> CliResult<Value> {
        Ok(json!({
            "source": "rossi",
            "status": "pending_m2_ocr_wiring",
            "path": input["path"],
            "target": input["target"],
        }))
    }
}

struct RossiStorageStatusHandler;

#[async_trait]
impl CommandHandler for RossiStorageStatusHandler {
    fn descriptor(&self) -> CommandDescriptor {
        CommandDescriptor {
            id: "rossi.storage.status",
            namespace: "rossi",
            path: &["storage", "status"],
            summary: "查看 Rossi 在共享 Freya 目录下的数据库与下载路径状态",
            args: &[],
            permissions: Permissions::ReadOnly,
            streaming: false,
            output_schema: json!({"type": "object"}),
        }
    }

    async fn execute(
        &self,
        ctx: &RuntimeContext,
        _input: Value,
        _sink: &dyn OutputSink,
    ) -> CliResult<Value> {
        Ok(json!({
            "source": "rossi",
            "freyaRoot": ctx.profile.freya_root.display().to_string(),
            "rossiDbDir": ctx.profile.rossi_db_dir.display().to_string(),
            "rossiDbDirExists": ctx.profile.rossi_db_dir.is_dir(),
            "sharedDownloadsDir": ctx.profile.shared_downloads_dir.display().to_string(),
        }))
    }
}

/// Rossi 可组合 CLI 模块：可挂载至 `venire rossi ...`，亦可独立挂载至 `rossi ...`。
pub struct RossiCliModule;

impl CliModule for RossiCliModule {
    fn name(&self) -> &'static str {
        "rossi"
    }

    fn about(&self) -> &'static str {
        "Rossi 跨平台漫画阅读与本地库引擎（Rust 核心 + Freya 共享目录）"
    }

    fn handlers(&self) -> Vec<Box<dyn CommandHandler>> {
        vec![
            Box::new(RossiSearchHandler),
            Box::new(RossiLibraryScanHandler),
            Box::new(RossiTranslateHandler),
            Box::new(RossiStorageStatusHandler),
        ]
    }

    fn register_capabilities(&self, registry: &mut CapabilityRegistry) {
        registry.register_search(Arc::new(RossiSearchAdapter));
        registry.register_library(Arc::new(RossiLibraryAdapter));
    }
}
