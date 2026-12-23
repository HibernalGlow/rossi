use super::DisplayTag;
use anyhow::{Context, Result, ensure};
use skwir_core::{
    fs::file,
    metadata::same_tag,
    notes::{Tag, raw},
    tag_labels,
};
use skwir_plugin_name_tags::Convention;
use skwir_plugin_tagspaces::{FOLDER, notes_of};
use std::io::{ErrorKind, Read};
use std::path::{Path, PathBuf};
use std::sync::{LazyLock, Mutex, atomic::Ordering};

pub fn enabled() -> bool {
    true
}
static EDITS: std::sync::atomic::AtomicU64 = std::sync::atomic::AtomicU64::new(0);
static SIDECARS: LazyLock<skwir_core::companions::FolderNames> =
    LazyLock::new(|| skwir_core::companions::FolderNames::new(|n| Some(n.to_owned())));

pub fn revision() -> u64 {
    tag_labels::revision().wrapping_add(EDITS.load(Ordering::Acquire))
}

fn sidecar(path: &Path, dir: bool) -> Option<PathBuf> {
    if dir {
        return Some(path.join(FOLDER).join("tsm.json"));
    }
    let mut name = path.file_name()?.to_os_string();
    name.push(".json");
    Some(path.parent()?.join(FOLDER).join(name))
}

fn read(path: &Path) -> Result<Option<serde_json::Value>> {
    let file = match file::open_regular_unfollowed(path) {
        Err(e) if e.kind() == ErrorKind::NotFound => return Ok(None),
        other => other?,
    };
    let mut bytes = Vec::new();
    file.take(file::SIDE_FILE_LIMIT + 1)
        .read_to_end(&mut bytes)?;
    ensure!(
        bytes.len() as u64 <= file::SIDE_FILE_LIMIT,
        "sidecar too large"
    );
    Ok(Some(serde_json::from_slice(&bytes)?))
}

pub(super) fn names_and_description(path: &Path, dir: bool) -> (Vec<(String, bool)>, Option<String>) {
    if !enabled() || path.file_name().is_none_or(|n| n == FOLDER) {
        return (vec![], None);
    }
    static MARKERS: LazyLock<skwir_core::companions::MarkedAbove> =
        LazyLock::new(|| skwir_core::companions::MarkedAbove::new(FOLDER));
    let notes = sidecar(path, dir)
        .filter(|p| {
            dir || p
                .parent()
                .zip(p.file_name())
                .is_some_and(|(folder, name)| SIDECARS.of(folder).contains(name))
        })
        .and_then(|p| read(&p).ok().flatten())
        .and_then(|v| notes_of(&v));
    let description = notes
        .as_ref()
        .and_then(|n| n.comment.as_deref())
        .map(str::trim)
        .filter(|s| !s.is_empty())
        .map(str::to_owned);
    let mut tags: Vec<_> = notes
        .into_iter()
        .flat_map(|n| n.tags)
        .map(|t| (t.name, true))
        .collect();
    if let Some(name) = path.file_name().and_then(|n| n.to_str())
        && name.contains('[')
        && (!tags.is_empty() || path.parent().is_some_and(|d| MARKERS.covers(d)))
    {
        for raw in Convention::Tagspaces.split(name).1 {
            if !tags.iter().any(|(t, _)| same_tag(t, &raw)) {
                tags.push((raw, false));
            }
        }
    }
    tags.sort_unstable_by(|l, r| l.0.cmp(&r.0));
    (tags, description)
}

pub(super) fn names(path: &Path, dir: bool) -> Vec<(String, bool)> {
    names_and_description(path, dir).0
}

/// None 表示未启用或词典保留路径，Some([]) 表示可添加第一枚标签。
pub fn project(path: &Path, dir: bool) -> Option<Vec<DisplayTag>> {
    if !enabled() || path.file_name().is_none_or(|name| name == FOLDER) {
        return None;
    }
    let target = sidecar(path, dir)?;
    (!super::dictionary::protected(path, &target, false)).then(|| display(path, dir))
}

pub(super) fn namespace_priority(raw: &str) -> u8 {
    let lower = raw.to_ascii_lowercase();
    if lower.starts_with("artist:")
        || lower.starts_with("eh:artist:")
        || lower.starts_with("group:")
        || lower.starts_with("eh:group:")
        || lower.starts_with("ai-artist:")
    {
        return 0;
    }
    if lower.starts_with("copyright:")
        || lower.starts_with("eh:parody:")
        || lower.starts_with("parody:")
    {
        return 1;
    }
    if lower.starts_with("character:") || lower.starts_with("eh:character:") {
        return 2;
    }
    if lower.starts_with("ed:lang:")
        || lower.starts_with("eh:language:")
        || lower.starts_with("eh:reclass:")
        || lower.starts_with("eh:event:")
    {
        return 3;
    }
    if lower.starts_with("eh:female:")
        || lower.starts_with("eh:male:")
        || lower.starts_with("eh:mixed:")
        || lower.starts_with("eh:other:")
    {
        return 4;
    }
    if !lower.contains(':') {
        return 5;
    }
    if lower.starts_with("general:") {
        return 6;
    }
    7
}

pub(super) fn namespaced_body(raw: &str) -> Option<&str> {
    let (_, body) = raw.rsplit_once(':')?;
    (!body.is_empty()).then_some(body)
}

pub fn display(path: &Path, dir: bool) -> Vec<DisplayTag> {
    let mut tags = names(path, dir);
    if tags.is_empty() {
        return Vec::new();
    }
    tags.sort_by(|l, r| {
        namespace_priority(&l.0)
            .cmp(&namespace_priority(&r.0))
            .then_with(|| l.0.cmp(&r.0))
    });
    let raw: Vec<_> = tags.iter().map(|(name, _)| name.as_str()).collect();
    let drawn = tag_labels::drawn_among(&raw);
    let short = tag_labels::drawn_shorter(&raw);
    let mode = super::dictionary::showing();
    tags.into_iter()
        .zip(drawn)
        .enumerate()
        .map(|(i, ((raw, in_sidecar), draw))| {
            let mut text = draw.in_line();
            let mut short_text = short
                .as_ref()
                .and_then(|v| v.get(i))
                .map_or_else(|| text.clone(), |d| d.in_line());
            // Skwir 的 tag_labels 不按 `:` 切分命名空间；当完整标签未命中词典时，
            // 回退按最后一段本体查词典（如 `general:blue_hair` -> `blue_hair` -> `蓝发`），
            // 保留原始 canonical `raw` 不变。
            if mode != tag_labels::Showing::Tag
                && tag_labels::label(&raw).is_none()
                && let Some(body) = namespaced_body(&raw)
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
            DisplayTag {
                raw,
                text,
                short: short_text,
                in_sidecar,
            }
        })
        .collect()
}

pub fn append_search(hay: &mut String, path: &Path, dir: bool) {
    let (raw_names, description, fulltext) = if let Some(entry) = super::index::cached_entry(path) {
        (entry.tags, entry.description, entry.fulltext)
    } else {
        let (tags, desc) = names_and_description(path, dir);
        (tags.into_iter().map(|(n, _)| n).collect(), desc, None)
    };
    for name in raw_names {
        hay.push_str("\n#");
        hay.push_str(&name);
        if let Some(label) = tag_labels::label(&name) {
            hay.push_str("\n#");
            hay.push_str(&label);
        } else if let Some(body) = namespaced_body(&name) {
            hay.push_str("\n#");
            hay.push_str(body);
            if let Some(label) = tag_labels::label(body) {
                hay.push_str("\n#");
                hay.push_str(&label);
            }
        }
    }
    if let Some(desc) = description {
        hay.push('\n');
        hay.push_str(&desc);
    }
    if let Some(ft) = fulltext {
        hay.push('\n');
        hay.push_str(&ft);
    }
}

/// 一次只增删一个 sidecar 标签。保留未知字段、颜色及原始 description，
/// 遇到格式异常的文件拒绝改写。文件名标签只读，不触发重命名。
pub fn edit(path: &Path, raw_tag: &str, add: bool) -> Result<()> {
    static WRITER: Mutex<()> = Mutex::new(());
    let _guard = WRITER.lock().unwrap_or_else(|e| e.into_inner());
    ensure!(enabled(), "tag dictionaries are disabled");
    let meta = path.symlink_metadata()?;
    ensure!(meta.is_file() || meta.is_dir(), "unsupported file type");
    ensure!(
        path.file_name().is_some_and(|n| n != FOLDER),
        "invalid entry"
    );
    let target = sidecar(path, meta.is_dir()).context("invalid path")?;
    let folder = target.parent().context("invalid parent")?;
    if let Ok(meta) = folder.symlink_metadata() {
        ensure!(meta.is_dir(), "invalid .ts directory");
    }
    ensure!(
        !super::dictionary::protected(path, &target, true),
        "dictionary is read-only"
    );
    let mut value = read(&target)?.unwrap_or_else(|| serde_json::json!({}));
    let mut notes = notes_of(&value).context("invalid TagSpaces metadata")?;
    if let Some(tags) = value.get("tags") {
        ensure!(
            tags.as_array().is_some_and(|a| a.len() == notes.tags.len()),
            "invalid or duplicate tags"
        );
    }
    if add {
        let tag = skwir_core::metadata::clean_tag(raw_tag);
        ensure!(
            !tag.is_empty()
                && tag == raw_tag
                && tag.len() <= 1024
                && !tag.chars().any(char::is_control),
            "invalid tag"
        );
        ensure!(
            super::resolve(&tag).contains(&tag),
            "select a canonical tag"
        );
        if notes.tag(&tag).is_some() {
            return Ok(());
        }
        notes.tags.push(Tag::named(tag));
    } else {
        ensure!(notes.tag(raw_tag).is_some(), "tag is no longer present");
        notes.tags.retain(|t| !same_tag(&t.name, raw_tag));
    }
    let mut after =
        skwir_plugin_tagspaces::edit(&value, &notes).context("invalid TagSpaces metadata")?;
    value["tags"] = after["tags"].take();
    let bytes = serde_json::to_vec_pretty(&value)?;
    ensure!(
        bytes.len() as u64 <= file::SIDE_FILE_LIMIT,
        "sidecar too large"
    );
    raw::replace(&target, &bytes)?;
    if let Some(name) = target.file_name() {
        SIDECARS.wrote(folder, name);
    }
    EDITS.fetch_add(1, Ordering::Release);
    Ok(())
}
