//! Rossi 本地文件标签。展示名只进快照，写入只接受明确选中的规范名。

#[derive(Debug)]
pub struct DisplayTag {
    pub raw: String,
    pub text: String,
    pub short: String,
    pub in_sidecar: bool,
}

#[derive(Debug, Clone)]
pub struct TagFacet {
    pub raw: String,
    pub text: String,
    pub short: String,
    pub count: u32,
}

#[derive(Debug, Clone)]
pub struct TagIndexSummary {
    pub root: String,
    pub indexed_entries: usize,
    pub total_files: usize,
    pub unique_tags: usize,
    pub revision: u64,
    /// `"tsi"` 表示直接命中 TagSpaces `.ts/tsi.json`，`"scan"` 表示实时扫描目录树。
    pub source: String,
    /// 是否同时加载了 TagSpaces `.ts/tsft.jsonl` 全文索引。
    pub has_fulltext: bool,
    pub facets: Vec<TagFacet>,
}

#[cfg(any(
    target_os = "macos",
    all(target_os = "linux", not(target_env = "ohos")),
    windows
))]
mod desktop;
#[cfg(any(
    target_os = "macos",
    all(target_os = "linux", not(target_env = "ohos")),
    windows
))]
mod dictionary;
#[cfg(any(
    target_os = "macos",
    all(target_os = "linux", not(target_env = "ohos")),
    windows
))]
mod index;
#[cfg(any(
    target_os = "macos",
    all(target_os = "linux", not(target_env = "ohos")),
    windows
))]
pub use {
    desktop::*,
    dictionary::{configure, resolve},
    index::{build_tag_index, query_tag_index},
};

#[cfg(not(any(
    target_os = "macos",
    all(target_os = "linux", not(target_env = "ohos")),
    windows
)))]
mod mobile {
    use super::*;
    use std::path::Path;
    pub fn configure(_: Vec<String>, _: &str) -> (u64, Vec<String>) {
        (0, Vec::new())
    }
    pub fn resolve(_: &str) -> Vec<String> {
        Vec::new()
    }
    pub fn edit(_: &Path, _: &str, _: bool) -> anyhow::Result<()> {
        anyhow::bail!("unsupported platform")
    }
    pub fn display(_: &Path, _: bool) -> Vec<DisplayTag> {
        Vec::new()
    }
    pub fn project(_: &Path, _: bool) -> Option<Vec<DisplayTag>> {
        None
    }
    pub fn enabled() -> bool {
        false
    }
    pub fn revision() -> u64 {
        0
    }
    pub fn append_search(_: &mut String, _: &Path, _: bool) {}
    pub fn build_tag_index(_: &Path, _: usize, _: bool) -> anyhow::Result<TagIndexSummary> {
        Ok(TagIndexSummary {
            root: String::new(),
            indexed_entries: 0,
            total_files: 0,
            unique_tags: 0,
            revision: 0,
            source: String::new(),
            has_fulltext: false,
            facets: Vec::new(),
        })
    }
    pub fn query_tag_index(_: &Path, _: &str, _: usize) -> TagIndexSummary {
        TagIndexSummary {
            root: String::new(),
            indexed_entries: 0,
            total_files: 0,
            unique_tags: 0,
            revision: 0,
            source: String::new(),
            has_fulltext: false,
            facets: Vec::new(),
        }
    }
}
#[cfg(not(any(
    target_os = "macos",
    all(target_os = "linux", not(target_env = "ohos")),
    windows
)))]
pub use mobile::*;
