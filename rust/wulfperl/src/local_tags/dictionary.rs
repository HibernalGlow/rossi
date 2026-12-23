//! Skwir v0.11.0 的 tags::labels::parse 是私有函数。这里只适配文件格式，
//! 键的规范化、优先级、层级查询和显示冲突处理都交给 skwir_core::tag_labels。
use anyhow::{Context, Result, ensure};
use skwir_core::tag_labels::{self, Dictionaries, Labels, Showing};
use std::collections::{BTreeMap, HashMap, HashSet};
use std::path::{Path, PathBuf};
use std::sync::{Arc, LazyLock, Mutex};
use std::time::SystemTime;

const LIMIT: u64 = 32 * 1024 * 1024;
type Pairs = Vec<(String, String)>;

#[derive(serde::Deserialize)]
struct Row {
    tag: Option<String>,
    name: Option<String>,
    translation: Option<String>,
    label: Option<String>,
    description: Option<String>,
}

fn parse(text: &str) -> Result<Pairs> {
    let text = text.strip_prefix('\u{feff}').unwrap_or(text);
    match text.trim_start().as_bytes().first() {
        Some(b'{') => {
            let map: BTreeMap<String, Option<String>> = serde_json::from_str(text)?;
            Ok(map.into_iter().filter_map(|(k, v)| Some((k, v?))).collect())
        }
        Some(b'[') => {
            let rows: Vec<Row> = serde_json::from_str(text)?;
            let empty = rows.is_empty();
            let pairs: Pairs = rows
                .into_iter()
                .filter_map(|row| {
                    Some((
                        row.tag.or(row.name)?,
                        row.translation.or(row.label).or(row.description)?,
                    ))
                })
                .collect();
            ensure!(
                empty || !pairs.is_empty(),
                "missing tag and translation fields"
            );
            Ok(pairs)
        }
        _ => {
            let mut csv = csv::ReaderBuilder::new()
                .has_headers(false)
                .flexible(true)
                .trim(csv::Trim::All)
                .from_reader(text.as_bytes());
            let mut columns = None;
            let mut pairs = Vec::new();
            for (index, row) in csv.records().enumerate() {
                let row = row?;
                if index == 0 {
                    let find = |keys: &[&str]| {
                        keys.iter()
                            .find_map(|key| row.iter().position(|s| s.eq_ignore_ascii_case(key)))
                    };
                    columns =
                        find(&["tag", "name"]).zip(find(&["translation", "label", "description"]));
                    if columns.is_some() {
                        continue;
                    }
                }
                ensure!(
                    columns.is_some() || row.len() == 2,
                    "line {}: expected two columns or named headers",
                    row.position().map_or(index as u64 + 1, csv::Position::line)
                );
                let (a, b) = columns.unwrap_or((0, 1));
                if let (Some(k), Some(v)) = (row.get(a), row.get(b)) {
                    pairs.push((k.to_owned(), v.to_owned()));
                }
            }
            Ok(pairs)
        }
    }
}

type Stamp = (SystemTime, u64);

struct File {
    stamp: Stamp,
    bytes: u64,
    labels: Arc<Labels>,
    names: Vec<String>,
}

impl File {
    fn read(path: &Path, stamp: Stamp, remaining: u64) -> Result<Self> {
        ensure!(stamp.1 <= LIMIT, "dictionary exceeds 32 MiB");
        ensure!(stamp.1 <= remaining, "dictionaries exceed 64 MiB");
        let text = skwir_core::fs::file::read_regular_text(path, LIMIT.min(remaining))?;
        let pairs = parse(&text)?;
        let names = pairs
            .iter()
            .filter(|(_, v)| !v.trim().is_empty())
            .map(|(tag, _)| tag.trim().to_owned())
            .collect();
        Ok(Self {
            stamp,
            bytes: text.len() as u64,
            labels: Arc::new(Labels::new(pairs)),
            names,
        })
    }
}

#[derive(Default)]
struct Catalog {
    files: HashMap<PathBuf, File>,
    order: Vec<PathBuf>,
    protected: HashSet<PathBuf>,
    mode: Showing,
    // Labels 的键折叠了空格、下划线和大小写。反查保留原词典拼写。
    reverse: HashMap<String, Vec<String>>,
    raw: HashMap<String, String>,
}

static CATALOG: LazyLock<Mutex<Catalog>> = LazyLock::new(Default::default);

pub fn configure(paths: Vec<String>, mode: &str) -> (u64, Vec<String>) {
    let mut catalog = CATALOG.lock().unwrap_or_else(|e| e.into_inner());
    let mode = match mode {
        "both" => Showing::Both,
        "tag" => Showing::Tag,
        _ => Showing::Label,
    };
    let mut seen = HashSet::new();
    let order: Vec<PathBuf> = paths
        .into_iter()
        .filter(|s| !s.is_empty() && seen.insert(s.clone()))
        .map(Into::into)
        .collect();
    // 缓存真实路径，避免在每个条目投影时解析所有词典的符号链接。
    let protected: HashSet<_> = order
        .iter()
        .flat_map(|path| [Some(path.clone()), path.canonicalize().ok()])
        .flatten()
        .collect();
    let mut changed =
        catalog.order != order || catalog.mode != mode || catalog.protected != protected;
    let mut errors = Vec::new();
    catalog.files.retain(|path, _| order.contains(path));
    let mut remaining = 2 * LIMIT;
    for path in &order {
        let reload = || -> Result<Option<File>> {
            let meta = path.metadata().context("dictionary metadata")?;
            let stamp = (meta.modified()?, meta.len());
            if catalog.files.get(path).is_some_and(|f| f.stamp == stamp) {
                return Ok(None);
            }
            File::read(path, stamp, remaining).map(Some)
        };
        match reload() {
            Ok(Some(file)) => {
                catalog.files.insert(path.clone(), file);
                changed = true;
            }
            Ok(None) => {}
            Err(error) => errors.push(format!("{}: {error:#}", path.display())),
        }
        if let Some(file) = catalog.files.get(path) {
            if file.bytes > remaining {
                errors.push(format!("{}: dictionaries exceed 64 MiB", path.display()));
                catalog.files.remove(path);
                changed = true;
            } else {
                remaining -= file.bytes;
            }
        }
    }
    if changed {
        let files = order.iter().filter_map(|p| catalog.files.get(p));
        let labels = Dictionaries::new(files.clone().map(|file| file.labels.clone()));
        let mut reverse = HashMap::<String, Vec<String>>::new();
        let mut raw = HashMap::new();
        for name in files.flat_map(|file| &file.names) {
            let Some(label) = labels.of(name) else {
                continue;
            };
            let key = name.to_lowercase().replace('_', " ");
            if raw.contains_key(&key) {
                continue;
            }
            raw.insert(key, name.clone());
            reverse
                .entry(label.to_lowercase())
                .or_default()
                .push(name.clone());
        }
        catalog.reverse = reverse;
        catalog.raw = raw;
        catalog.order = order;
        catalog.protected = protected;
        catalog.mode = mode;
        tag_labels::install(labels, mode);
    }
    (super::revision(), errors)
}

pub(super) fn showing() -> Showing {
    CATALOG.lock().unwrap_or_else(|e| e.into_inner()).mode
}

pub(super) fn protected(path: &Path, sidecar: &Path, writing: bool) -> bool {
    let catalog = CATALOG.lock().unwrap_or_else(|e| e.into_inner());
    [path, sidecar].iter().any(|&target| {
        if catalog.protected.contains(target) {
            return true;
        }
        // 快照只对可能经由目录别名访问的同名文件做额外 I/O。写入前始终重新核对。
        if !writing
            && !catalog.protected.iter().any(|p| {
                p.file_name()
                    .zip(target.file_name())
                    .is_some_and(|(a, b)| a.eq_ignore_ascii_case(b))
            })
        {
            return false;
        }
        target.canonicalize().is_ok_and(|actual| {
            catalog.protected.contains(&actual)
                || (writing
                    && catalog
                        .order
                        .iter()
                        .any(|p| p.canonicalize().ok().as_ref() == Some(&actual)))
        })
    })
}

/// 同名原文优先，重名译文返回全部候选，绝不擅自挑一个落盘。
pub fn resolve(input: &str) -> Vec<String> {
    let catalog = CATALOG.lock().unwrap_or_else(|e| e.into_inner());
    let input = input.trim();
    let key = input.to_lowercase();
    if let Some(raw) = catalog.raw.get(&key.replace('_', " ")) {
        return vec![raw.clone()];
    }
    catalog
        .reverse
        .get(&key)
        .cloned()
        .unwrap_or_else(|| vec![input.to_owned()])
}
