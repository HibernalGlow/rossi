//! 标签的显示投影及外部词典。读盘与构建索引在 FRB 工作线程执行。
use anyhow::Result;
use std::path::Path;
use wulfperl::local_tags;

#[derive(Clone, Debug)]
pub struct FileManagerTag {
    pub raw: String,
    pub text: String,
    pub short: String,
    pub in_sidecar: bool,
}

#[derive(Clone, Debug)]
pub struct FileManagerDictionaryStatus {
    pub revision: u64,
    pub errors: Vec<String>,
}

pub(super) fn project(path: &str, dir: bool) -> Option<Vec<FileManagerTag>> {
    let tags = local_tags::project(Path::new(path), dir)?;
    Some(
        tags.into_iter()
            .map(|t| FileManagerTag {
                raw: t.raw,
                text: t.text,
                short: t.short,
                in_sidecar: t.in_sidecar,
            })
            .collect(),
    )
}

pub fn file_manager_tag_dictionaries(
    paths: Vec<String>,
    mode: String,
) -> FileManagerDictionaryStatus {
    let (revision, errors) = local_tags::configure(paths, &mode);
    FileManagerDictionaryStatus { revision, errors }
}

pub fn file_manager_resolve_tag(input: String) -> Vec<String> {
    local_tags::resolve(&input)
}

#[derive(Clone, Debug)]
pub struct FileManagerTagFacet {
    pub raw: String,
    pub text: String,
    pub short: String,
    pub count: u32,
}

#[derive(Clone, Debug)]
pub struct FileManagerTagIndexSummary {
    pub root: String,
    pub indexed_entries: u64,
    pub total_files: u64,
    pub unique_tags: u64,
    pub revision: u64,
    pub source: String,
    pub has_fulltext: bool,
    pub facets: Vec<FileManagerTagFacet>,
}

fn map_index_summary(summary: local_tags::TagIndexSummary) -> FileManagerTagIndexSummary {
    FileManagerTagIndexSummary {
        root: summary.root,
        indexed_entries: summary.indexed_entries as u64,
        total_files: summary.total_files as u64,
        unique_tags: summary.unique_tags as u64,
        revision: summary.revision,
        source: summary.source,
        has_fulltext: summary.has_fulltext,
        facets: summary
            .facets
            .into_iter()
            .map(|f| FileManagerTagFacet {
                raw: f.raw,
                text: f.text,
                short: f.short,
                count: f.count,
            })
            .collect(),
    }
}

pub fn file_manager_edit_tag(path: String, raw: String, add: bool) -> Result<()> {
    local_tags::edit(Path::new(&path), &raw, add)
}

pub fn file_manager_build_tag_index(
    root: String,
    max_depth: u32,
    force: bool,
) -> Result<FileManagerTagIndexSummary> {
    let summary = local_tags::build_tag_index(Path::new(&root), max_depth as usize, force)?;
    Ok(map_index_summary(summary))
}

pub fn file_manager_query_tag_index(
    root: String,
    query: String,
    limit: u32,
) -> FileManagerTagIndexSummary {
    let summary = local_tags::query_tag_index(Path::new(&root), &query, limit as usize);
    map_index_summary(summary)
}
