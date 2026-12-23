//! 目录树本地标签倒排索引、TagSpaces `.ts/tsi.json` / `.ts/tsft.jsonl` 兼容读写与高频分面聚合。
//!
//! - 优先复用目录或其祖先目录（最多向上 6 层）的 TagSpaces 原生 `.ts/tsi.json` 元数据索引与
//!   `.ts/tsft.jsonl` 全文索引，大目录毫秒级冷启动，无需遍历数万个 `.ts/*.json` sidecar。
//! - 当 `.ts/tsi.json` 不存在、外部 mtime 变化或用户主动重建（`force = true`）时，
//!   扫描目录树 `.ts/*.json` / `.ts/tsm.json` 与文件名标签，并在存在 `.ts` 目录或标签时
//!   以 TagSpaces 兼容格式原子写回 `.ts/tsi.json`（永不覆盖或删除 `.ts/tsft.jsonl`）。
//! - 为 `desktop::append_search` 提供 O(1) 路径查表（标签 + 文件描述 + 全文内容）。
use super::{TagFacet, TagIndexSummary, desktop, dictionary};
use crate::file_manager::MAX_SEARCH_DEPTH;
use anyhow::{Result, ensure};
use serde_json::{Value, json};
use skwir_core::notes::raw;
use skwir_core::tag_labels;
use skwir_plugin_tagspaces::FOLDER;
use std::collections::{HashMap, HashSet, VecDeque};
use std::fs::{self, File};
use std::io::{BufRead, BufReader, Read};
use std::path::{Path, PathBuf};
use std::sync::{Arc, LazyLock, RwLock};
use std::time::{Instant, UNIX_EPOCH};

const MAX_CACHED_ROOTS: usize = 8;
const MAX_INDEXED_ENTRIES: usize = 50_000;
const MAX_ANCESTOR_TSI_HOPS: usize = 6;
const MAX_TSI_BYTES: u64 = 64 * 1024 * 1024;
const MAX_TSFT_BYTES: u64 = 64 * 1024 * 1024;
const MAX_FULLTEXT_PER_ENTRY: usize = 16 * 1024;
const TSI_FILENAME: &str = "tsi.json";
const TSFT_FILENAME: &str = "tsft.jsonl";

#[derive(Clone, Debug, Default)]
pub(super) struct CachedEntryMeta {
    pub tags: Vec<String>,
    pub description: Option<String>,
    pub fulltext: Option<String>,
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
struct FileStamp {
    mtime_secs: u64,
    mtime_nanos: u32,
    len: u64,
}

fn file_stamp(path: &Path) -> Option<FileStamp> {
    let meta = fs::metadata(path).ok()?;
    if !meta.is_file() {
        return None;
    }
    let dur = meta
        .modified()
        .ok()
        .and_then(|t| t.duration_since(UNIX_EPOCH).ok())
        .unwrap_or_default();
    Some(FileStamp {
        mtime_secs: dur.as_secs(),
        mtime_nanos: dur.subsec_nanos(),
        len: meta.len(),
    })
}

struct CachedIndex {
    root: PathBuf,
    max_depth: usize,
    revision: u64,
    source: &'static str,
    tsi_path: Option<PathBuf>,
    tsi_stamp: Option<FileStamp>,
    tsft_path: Option<PathBuf>,
    tsft_stamp: Option<FileStamp>,
    has_fulltext: bool,
    built_at: Instant,
    total_files: usize,
    tagged_entries: usize,
    /// 按规范路径缓存每个条目的标签、描述与全文内容，供 `append_search` O(1) 命中。
    by_path: HashMap<PathBuf, CachedEntryMeta>,
    /// 按命名空间优先级 + 频次排序的全树标签分面。
    facets: Vec<TagFacet>,
}

static INDEXES: LazyLock<RwLock<HashMap<PathBuf, Arc<CachedIndex>>>> =
    LazyLock::new(Default::default);

fn canonical_root(root: &Path) -> PathBuf {
    root.canonicalize().unwrap_or_else(|_| root.to_path_buf())
}

fn normalize_lookup_path(path: &Path) -> PathBuf {
    path.canonicalize().unwrap_or_else(|_| path.to_path_buf())
}

/// 若给定路径落在任一有效（revision 一致）缓存索引中，直接返回其标签/描述/全文。
pub(super) fn cached_entry(path: &Path) -> Option<CachedEntryMeta> {
    let rev = desktop::revision();
    let guard = INDEXES.read().unwrap_or_else(|e| e.into_inner());
    if guard.is_empty() {
        return None;
    }
    // 先直接查原始路径（热路径零 syscall），未命中时再 canonicalize 兜底（处理 macOS `/var` -> `/private/var`）。
    let mut canonical: Option<PathBuf> = None;
    for index in guard.values() {
        if index.revision != rev {
            continue;
        }
        if let Some(meta) = index.by_path.get(path) {
            return Some(meta.clone());
        }
        let canon = canonical.get_or_insert_with(|| normalize_lookup_path(path));
        if let Some(meta) = index.by_path.get(canon) {
            return Some(meta.clone());
        }
    }
    None
}

fn summarize(index: &CachedIndex, query: &str, limit: usize) -> TagIndexSummary {
    let q = query.trim().to_lowercase();
    let cap = if limit == 0 { 120 } else { limit.min(500) };
    let facets: Vec<TagFacet> = if q.is_empty() {
        index.facets.iter().take(cap).cloned().collect()
    } else {
        index
            .facets
            .iter()
            .filter(|f| {
                f.raw.to_lowercase().contains(&q)
                    || f.text.to_lowercase().contains(&q)
                    || f.short.to_lowercase().contains(&q)
            })
            .take(cap)
            .cloned()
            .collect()
    };
    TagIndexSummary {
        root: index.root.display().to_string(),
        indexed_entries: index.tagged_entries,
        total_files: index.total_files,
        unique_tags: index.facets.len(),
        revision: index.revision,
        source: index.source.to_string(),
        has_fulltext: index.has_fulltext,
        facets,
    }
}

fn find_tsi_location(root_key: &Path) -> Option<(PathBuf, PathBuf, FileStamp)> {
    let mut current = Some(root_key);
    for _ in 0..=MAX_ANCESTOR_TSI_HOPS {
        let dir = current?;
        let candidate = dir.join(FOLDER).join(TSI_FILENAME);
        if let Some(stamp) = file_stamp(&candidate) {
            return Some((dir.to_path_buf(), candidate, stamp));
        }
        current = dir.parent();
    }
    None
}

fn resolve_tsi_entry_path(loc_root: &Path, raw_path: &str) -> Option<PathBuf> {
    let trimmed = raw_path.trim();
    if trimmed.is_empty() {
        return None;
    }
    let candidate = Path::new(trimmed);
    // TagSpaces 落盘格式通常为相对路径（如 `sub/book.cbz` 或 `/sub/book.cbz`）；
    // 若本身就是已存在于 loc_root 下的绝对路径，则直接使用。
    if candidate.is_absolute() && candidate.starts_with(loc_root) {
        return Some(candidate.to_path_buf());
    }
    let rel = trimmed.trim_start_matches(['/', '\\']);
    if rel.is_empty() {
        return Some(loc_root.to_path_buf());
    }
    let mut joined = loc_root.to_path_buf();
    for segment in rel.split(['/', '\\']) {
        if segment.is_empty() || segment == "." {
            continue;
        }
        if segment == ".." {
            return None;
        }
        joined.push(segment);
    }
    Some(joined)
}

fn extract_tag_titles(arr: Option<&Value>, out: &mut Vec<String>, seen: &mut HashSet<String>) {
    let Some(items) = arr.and_then(Value::as_array) else {
        return;
    };
    for item in items {
        let title = match item {
            Value::String(s) => Some(s.as_str()),
            Value::Object(map) => map
                .get("title")
                .or_else(|| map.get("name"))
                .and_then(Value::as_str),
            _ => None,
        };
        if let Some(raw_tag) = title.map(str::trim).filter(|s| !s.is_empty()) {
            let key = raw_tag.to_lowercase();
            if seen.insert(key) {
                out.push(raw_tag.to_string());
            }
        }
    }
}

fn truncate_utf8(input: &str, max_bytes: usize) -> String {
    if input.len() <= max_bytes {
        return input.to_string();
    }
    let mut end = max_bytes;
    while end > 0 && !input.is_char_boundary(end) {
        end -= 1;
    }
    input[..end].to_string()
}

fn load_tsft_jsonl(
    loc_root: &Path,
    scope_root: &Path,
) -> (Option<PathBuf>, Option<FileStamp>, HashMap<PathBuf, String>) {
    let tsft_path = loc_root.join(FOLDER).join(TSFT_FILENAME);
    let Some(stamp) = file_stamp(&tsft_path) else {
        return (None, None, HashMap::new());
    };
    if stamp.len > MAX_TSFT_BYTES {
        return (Some(tsft_path), Some(stamp), HashMap::new());
    }
    let Ok(file) = File::open(&tsft_path) else {
        return (Some(tsft_path), Some(stamp), HashMap::new());
    };
    let reader = BufReader::new(file);
    let mut map = HashMap::new();
    for line in reader.lines().map_while(Result::ok) {
        let trimmed = line.trim();
        if trimmed.is_empty() {
            continue;
        }
        let Ok(val) = serde_json::from_str::<Value>(trimmed) else {
            continue;
        };
        let Some(raw_path) = val.get("path").and_then(Value::as_str) else {
            continue;
        };
        let text = val
            .get("textContent")
            .or_else(|| val.get("content"))
            .or_else(|| val.get("text"))
            .and_then(Value::as_str)
            .map(str::trim)
            .filter(|s| !s.is_empty());
        let Some(text) = text else {
            continue;
        };
        let Some(full_path) = resolve_tsi_entry_path(loc_root, raw_path) else {
            continue;
        };
        if full_path != scope_root && !full_path.starts_with(scope_root) {
            continue;
        }
        map.insert(full_path, truncate_utf8(text, MAX_FULLTEXT_PER_ENTRY));
    }
    (Some(tsft_path), Some(stamp), map)
}

fn build_facets(counts: HashMap<String, (String, u32)>) -> Vec<TagFacet> {
    let mut raw_items: Vec<(String, u32)> = counts.into_values().collect();
    raw_items.sort_by(|l, r| {
        desktop::namespace_priority(&l.0)
            .cmp(&desktop::namespace_priority(&r.0))
            .then_with(|| r.1.cmp(&l.1))
            .then_with(|| l.0.cmp(&r.0))
    });

    let raw_refs: Vec<&str> = raw_items.iter().map(|(raw, _)| raw.as_str()).collect();
    let drawn = tag_labels::drawn_among(&raw_refs);
    let short = tag_labels::drawn_shorter(&raw_refs);
    let mode = dictionary::showing();

    raw_items
        .into_iter()
        .zip(drawn)
        .enumerate()
        .map(|(i, ((raw, count), draw))| {
            let mut text = draw.in_line();
            let mut short_text = short
                .as_ref()
                .and_then(|v| v.get(i))
                .map_or_else(|| text.clone(), |d| d.in_line());
            if mode != tag_labels::Showing::Tag
                && tag_labels::label(&raw).is_none()
                && let Some(body) = desktop::namespaced_body(&raw)
                && let Some(label) = tag_labels::label(body)
            {
                match mode {
                    tag_labels::Showing::Label => {
                        text = label.clone();
                        short_text = label;
                    }
                    tag_labels::Showing::Both => {
                        text = format!("{label} · {body}");
                        short_text = label;
                    }
                    tag_labels::Showing::Tag => {}
                }
            }
            TagFacet {
                raw,
                text,
                short: short_text,
                count,
            }
        })
        .collect()
}

/// 尝试从 TagSpaces `.ts/tsi.json`（及伴随的 `.ts/tsft.jsonl`）毫秒级加载索引。
fn try_load_from_tsi(
    root_key: &Path,
    depth_limit: usize,
    rev: u64,
) -> Option<CachedIndex> {
    let (loc_root, tsi_path, tsi_stamp) = find_tsi_location(root_key)?;
    if tsi_stamp.len > MAX_TSI_BYTES {
        return None;
    }
    let mut bytes = Vec::new();
    File::open(&tsi_path)
        .ok()?
        .take(MAX_TSI_BYTES + 1)
        .read_to_end(&mut bytes)
        .ok()?;
    if bytes.len() as u64 > MAX_TSI_BYTES {
        return None;
    }
    let parsed: Value = serde_json::from_slice(&bytes).ok()?;
    let entries = parsed.as_array()?;

    let (tsft_path, tsft_stamp, mut fulltext_map) = load_tsft_jsonl(&loc_root, root_key);
    let mut has_fulltext = !fulltext_map.is_empty();

    let mut by_path: HashMap<PathBuf, CachedEntryMeta> = HashMap::new();
    let mut counts: HashMap<String, (String, u32)> = HashMap::new();
    let mut total_files = 0usize;
    let mut tagged_entries = 0usize;

    for item in entries {
        if total_files >= MAX_INDEXED_ENTRIES {
            break;
        }
        let Some(obj) = item.as_object() else {
            continue;
        };
        let raw_path = obj
            .get("path")
            .and_then(Value::as_str)
            .or_else(|| obj.get("name").and_then(Value::as_str));
        let Some(raw_path) = raw_path else {
            continue;
        };
        let Some(full_path) = resolve_tsi_entry_path(&loc_root, raw_path) else {
            continue;
        };
        if full_path != root_key && !full_path.starts_with(root_key) {
            continue;
        }
        total_files += 1;

        let mut tags = Vec::new();
        let mut seen = HashSet::new();
        extract_tag_titles(obj.get("meta").and_then(|m| m.get("tags")), &mut tags, &mut seen);
        extract_tag_titles(obj.get("tags"), &mut tags, &mut seen);

        let description = obj
            .get("meta")
            .and_then(|m| m.get("description"))
            .and_then(Value::as_str)
            .map(str::trim)
            .filter(|s| !s.is_empty())
            .map(str::to_owned);

        let inline_ft = obj
            .get("textContent")
            .and_then(Value::as_str)
            .map(str::trim)
            .filter(|s| !s.is_empty())
            .map(|s| truncate_utf8(s, MAX_FULLTEXT_PER_ENTRY));

        let fulltext = fulltext_map.remove(&full_path).or(inline_ft);
        if fulltext.is_some() {
            has_fulltext = true;
        }

        if !tags.is_empty() {
            tagged_entries += 1;
            for raw_tag in &tags {
                let key = raw_tag.to_lowercase();
                counts
                    .entry(key)
                    .and_modify(|(_, c)| *c += 1)
                    .or_insert_with(|| (raw_tag.clone(), 1));
            }
        }
        if !tags.is_empty() || description.is_some() || fulltext.is_some() {
            by_path.insert(
                full_path,
                CachedEntryMeta {
                    tags,
                    description,
                    fulltext,
                },
            );
        }
    }

    // 兜底把 tsft.jsonl 里独有的全文条目也并入查表。
    for (path, ft) in fulltext_map {
        by_path
            .entry(path)
            .and_modify(|m| {
                if m.fulltext.is_none() {
                    m.fulltext = Some(ft.clone());
                }
            })
            .or_insert_with(|| CachedEntryMeta {
                tags: Vec::new(),
                description: None,
                fulltext: Some(ft),
            });
    }

    let facets = build_facets(counts);
    Some(CachedIndex {
        root: root_key.to_path_buf(),
        max_depth: depth_limit,
        revision: rev,
        source: "tsi",
        tsi_path: Some(tsi_path),
        tsi_stamp: Some(tsi_stamp),
        tsft_path,
        tsft_stamp,
        has_fulltext,
        built_at: Instant::now(),
        total_files,
        tagged_entries,
        by_path,
        facets,
    })
}

fn persist_tsi_json(root_key: &Path, records: &[Value]) -> Option<(PathBuf, FileStamp)> {
    let tsi_path = root_key.join(FOLDER).join(TSI_FILENAME);
    let bytes = serde_json::to_vec(records).ok()?;
    if bytes.len() as u64 > MAX_TSI_BYTES {
        return None;
    }
    raw::replace(&tsi_path, &bytes).ok()?;
    let stamp = file_stamp(&tsi_path)?;
    Some((tsi_path, stamp))
}

fn make_tsi_record(
    root_key: &Path,
    path: &Path,
    is_dir: bool,
    tags: &[(String, bool)],
    description: Option<&str>,
) -> Value {
    let rel = path
        .strip_prefix(root_key)
        .unwrap_or(path)
        .components()
        .map(|c| c.as_os_str().to_string_lossy().into_owned())
        .collect::<Vec<_>>()
        .join("/");
    let name = path
        .file_name()
        .map(|n| n.to_string_lossy().into_owned())
        .unwrap_or_default();
    let meta_fs = fs::metadata(path).ok();
    let size = meta_fs.as_ref().map_or(0, |m| if is_dir { 0 } else { m.len() });
    let lmdt = meta_fs
        .and_then(|m| m.modified().ok())
        .and_then(|t| t.duration_since(UNIX_EPOCH).ok())
        .map_or(0u64, |d| d.as_millis() as u64);

    let sidecar_tags: Vec<Value> = tags
        .iter()
        .filter(|(_, in_sidecar)| *in_sidecar)
        .map(|(t, _)| json!({ "title": t, "type": "sidecar" }))
        .collect();
    let plain_tags: Vec<Value> = tags
        .iter()
        .filter(|(_, in_sidecar)| !*in_sidecar)
        .map(|(t, _)| json!({ "title": t, "type": "plain" }))
        .collect();

    let mut meta_obj = serde_json::Map::new();
    if !sidecar_tags.is_empty() {
        meta_obj.insert("tags".to_string(), Value::Array(sidecar_tags));
    }
    if let Some(desc) = description.filter(|d| !d.is_empty()) {
        meta_obj.insert("description".to_string(), Value::String(desc.to_string()));
    }

    let mut entry = serde_json::Map::new();
    entry.insert("name".to_string(), Value::String(name));
    entry.insert("path".to_string(), Value::String(rel));
    entry.insert("isFile".to_string(), Value::Bool(!is_dir));
    entry.insert("size".to_string(), json!(size));
    entry.insert("lmdt".to_string(), json!(lmdt));
    if !plain_tags.is_empty() {
        entry.insert("tags".to_string(), Value::Array(plain_tags));
    }
    if !meta_obj.is_empty() {
        entry.insert("meta".to_string(), Value::Object(meta_obj));
    }
    Value::Object(entry)
}

fn cache_still_fresh(existing: &CachedIndex, rev: u64, depth_limit: usize) -> bool {
    if existing.revision != rev || existing.max_depth < depth_limit {
        return false;
    }
    if let Some(tsi_path) = &existing.tsi_path
        && file_stamp(tsi_path) != existing.tsi_stamp
    {
        return false;
    }
    if let Some(tsft_path) = &existing.tsft_path
        && file_stamp(tsft_path) != existing.tsft_stamp
    {
        return false;
    }
    true
}

/// 构建（或复用缓存 / TagSpaces `.ts/tsi.json`）指定目录树的标签索引。
pub fn build_tag_index(root: &Path, max_depth: usize, force: bool) -> Result<TagIndexSummary> {
    ensure!(root.exists(), "index root does not exist");
    let root_key = canonical_root(root);
    let depth_limit = max_depth.min(MAX_SEARCH_DEPTH);
    let rev = desktop::revision();

    if !force {
        let guard = INDEXES.read().unwrap_or_else(|e| e.into_inner());
        if let Some(existing) = guard.get(&root_key)
            && cache_still_fresh(existing, rev, depth_limit)
        {
            return Ok(summarize(existing, "", 120));
        }
        drop(guard);

        if let Some(loaded) = try_load_from_tsi(&root_key, depth_limit, rev) {
            let built = Arc::new(loaded);
            let summary = summarize(&built, "", 120);
            store_cached_index(root_key, built);
            return Ok(summary);
        }
    }

    let (tsft_path, tsft_stamp, mut fulltext_map) = load_tsft_jsonl(&root_key, &root_key);
    let has_fulltext = !fulltext_map.is_empty();

    let mut queue = VecDeque::new();
    queue.push_back((root_key.clone(), 0usize));
    let mut visited: HashSet<String> = HashSet::new();
    let mut by_path: HashMap<PathBuf, CachedEntryMeta> = HashMap::new();
    let mut counts: HashMap<String, (String, u32)> = HashMap::new();
    let mut tsi_records: Vec<Value> = Vec::new();
    let mut total_files = 0usize;
    let mut tagged_entries = 0usize;

    let (root_tags, root_desc) = desktop::names_and_description(&root_key, true);
    let root_ft = fulltext_map.remove(&root_key);
    if !root_tags.is_empty() || root_desc.is_some() || root_ft.is_some() {
        let raw_list: Vec<String> = root_tags.iter().map(|(n, _)| n.clone()).collect();
        if !raw_list.is_empty() {
            tagged_entries += 1;
            for raw_tag in &raw_list {
                let key = raw_tag.to_lowercase();
                counts
                    .entry(key)
                    .and_modify(|(_, c)| *c += 1)
                    .or_insert_with(|| (raw_tag.clone(), 1));
            }
        }
        if force {
            tsi_records.push(make_tsi_record(
                &root_key,
                &root_key,
                true,
                &root_tags,
                root_desc.as_deref(),
            ));
        }
        by_path.insert(
            root_key.clone(),
            CachedEntryMeta {
                tags: raw_list,
                description: root_desc,
                fulltext: root_ft,
            },
        );
    }

    while let Some((dir, depth)) = queue.pop_front() {
        if total_files >= MAX_INDEXED_ENTRIES {
            break;
        }
        if !crate::fs_entry::mark_directory_visited(&dir, &mut visited) {
            continue;
        }
        let Ok(entries) = crate::local_fs::read_dir(&dir) else {
            continue;
        };
        let descend = depth < depth_limit;
        for entry in entries.flatten() {
            if total_files >= MAX_INDEXED_ENTRIES {
                break;
            }
            let Some(name) = entry.name().to_str() else {
                continue;
            };
            if name == FOLDER || name.starts_with('.') {
                continue;
            }
            let path = entry.path();
            let is_dir = entry.may_be_directory();
            total_files += 1;
            let (tags, desc) = desktop::names_and_description(&path, is_dir);
            let ft = fulltext_map.remove(&path);
            if force {
                tsi_records.push(make_tsi_record(
                    &root_key,
                    &path,
                    is_dir,
                    &tags,
                    desc.as_deref(),
                ));
            }
            if !tags.is_empty() || desc.is_some() || ft.is_some() {
                let mut seen = HashSet::new();
                let mut raw_list = Vec::with_capacity(tags.len());
                for (raw_tag, _) in tags {
                    let key = raw_tag.to_lowercase();
                    if seen.insert(key.clone()) {
                        counts
                            .entry(key)
                            .and_modify(|(_, c)| *c += 1)
                            .or_insert_with(|| (raw_tag.clone(), 1));
                    }
                    raw_list.push(raw_tag);
                }
                if !raw_list.is_empty() {
                    tagged_entries += 1;
                }
                by_path.insert(
                    path.clone(),
                    CachedEntryMeta {
                        tags: raw_list,
                        description: desc,
                        fulltext: ft,
                    },
                );
            }
            if descend && is_dir {
                queue.push_back((path, depth + 1));
            }
        }
    }

    // 显式重建时，仅在根目录已含 `.ts/` 或确有标签时写回 TagSpaces 兼容的 `.ts/tsi.json`。
    let should_persist = force
        && (root_key.join(FOLDER).is_dir() || tagged_entries > 0)
        && !tsi_records.is_empty();
    let persisted = if should_persist {
        persist_tsi_json(&root_key, &tsi_records)
    } else {
        None
    };

    let facets = build_facets(counts);
    let built = Arc::new(CachedIndex {
        root: root_key.clone(),
        max_depth: depth_limit,
        revision: rev,
        source: if persisted.is_some() { "tsi" } else { "scan" },
        tsi_path: persisted.as_ref().map(|(p, _)| p.clone()),
        tsi_stamp: persisted.as_ref().map(|(_, s)| *s),
        tsft_path,
        tsft_stamp,
        has_fulltext,
        built_at: Instant::now(),
        total_files,
        tagged_entries,
        by_path,
        facets,
    });
    let summary = summarize(&built, "", 120);
    store_cached_index(root_key, built);
    Ok(summary)
}

fn store_cached_index(root_key: PathBuf, built: Arc<CachedIndex>) {
    let mut guard = INDEXES.write().unwrap_or_else(|e| e.into_inner());
    if guard.len() >= MAX_CACHED_ROOTS && !guard.contains_key(&root_key) {
        if let Some(oldest_key) = guard
            .iter()
            .min_by_key(|(_, v)| v.built_at)
            .map(|(k, _)| k.clone())
        {
            guard.remove(&oldest_key);
        }
    }
    guard.insert(root_key, built);
}

/// 查询已构建的目录树标签索引；若尚未构建或已过期，返回空摘要。
pub fn query_tag_index(root: &Path, query: &str, limit: usize) -> TagIndexSummary {
    let root_key = canonical_root(root);
    let rev = desktop::revision();
    let guard = INDEXES.read().unwrap_or_else(|e| e.into_inner());
    if let Some(existing) = guard.get(&root_key)
        && existing.revision == rev
    {
        return summarize(existing, query, limit);
    }
    TagIndexSummary {
        root: root_key.display().to_string(),
        indexed_entries: 0,
        total_files: 0,
        unique_tags: 0,
        revision: rev,
        source: String::new(),
        has_fulltext: false,
        facets: Vec::new(),
    }
}
