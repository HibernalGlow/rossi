//! 下载资产的路径编码与越界校验。
//!
//! canonical 布局与 Dart 侧 `DownloadAssetStore` / `encodePath` 完全一致：
//!
//! ```text
//! <root>/f_<hash(from)>/f_<hash(comicId)>/f_<hash(chapterId)>/f_<hash(fileName)>
//! ```
//!
//! 每个路径片段都是 `xxh3_128` 的十进制字符串，因此插件返回的任何外部值
//! （URL、漫画 id、章节 id）都不会直接进入文件系统路径。文件名取
//! [`normalize_stored_asset_path`] 处理后的 basename，保证仍然带扩展名。

use std::path::{Component, Path, PathBuf};

use anyhow::{Result, bail};
use xxhash_rust::xxh3::xxh3_128;

/// 编码片段前缀，与 Dart 侧 `encodePath` 保持一致。
const ENCODED_PREFIX: &str = "f_";

/// 把任意字符串编码成安全的路径片段（`f_<xxh3_128 十进制>`）。
pub fn encode_path(path: &str) -> String {
    format!("{ENCODED_PREFIX}{}", xxh3_128(path.as_bytes()))
}

/// 只保留安全字符的文件名：去目录、去非法字符。
///
/// 与 Dart 侧 `normalizeStoredAssetPath` 同义：绝对路径取 basename，
/// 非 `[A-Za-z0-9_\-.]` 一律替换成 `_`；结果为空时报错。
pub fn normalize_stored_asset_path(raw_path: &str) -> Result<String> {
    let raw = raw_path.trim();
    if raw.is_empty() {
        bail!("asset path must not be empty");
    }
    let candidate = Path::new(raw)
        .file_name()
        .and_then(|name| name.to_str())
        .unwrap_or(raw);
    let sanitized: String = candidate
        .chars()
        .map(|ch| {
            if ch.is_ascii_alphanumeric() || matches!(ch, '_' | '-' | '.') {
                ch
            } else {
                '_'
            }
        })
        .collect();
    if sanitized.is_empty() {
        bail!("asset path is not usable: {raw_path}");
    }
    Ok(sanitized)
}

/// 词法归一化：展开 `.` / `..`，不触碰文件系统。
///
/// 路径可能还不存在（写入前校验），所以不能用 `canonicalize`。
pub fn normalize_lexical(path: &Path) -> PathBuf {
    let mut out = PathBuf::new();
    for component in path.components() {
        match component {
            Component::ParentDir => {
                // 已经到根（或前缀）时忽略多余的 `..`。
                if out
                    .components()
                    .next_back()
                    .is_some_and(|last| matches!(last, Component::Normal(_)))
                {
                    out.pop();
                }
            }
            Component::CurDir => {}
            other => out.push(other.as_os_str()),
        }
    }
    out
}

/// `candidate` 是否落在 `root` 之内（含等于 root）。
///
/// Windows 上按不区分大小写比较，与 Dart 侧 `isWithinRoot` 一致。
pub fn is_within_root(root: &Path, candidate: &Path) -> bool {
    let root = normalize_lexical(&absolute(root));
    let candidate = normalize_lexical(&absolute(candidate));
    let (root, candidate) = if cfg!(windows) {
        (
            root.to_string_lossy().to_lowercase(),
            candidate.to_string_lossy().to_lowercase(),
        )
    } else {
        (
            root.to_string_lossy().into_owned(),
            candidate.to_string_lossy().into_owned(),
        )
    };
    candidate == root || candidate.starts_with(&format!("{root}{}", std::path::MAIN_SEPARATOR))
}

fn absolute(path: &Path) -> PathBuf {
    std::path::absolute(path).unwrap_or_else(|_| path.to_path_buf())
}

/// 一本已下载漫画的目录：`<root>/f_<hash(source)>/f_<hash(comicId)>`。
pub fn comic_dir(root: &Path, source: &str, comic_id: &str) -> PathBuf {
    root.join(encode_path(source.trim()))
        .join(encode_path(comic_id.trim()))
}

/// 一章的资产目录：`<root>/f_<hash(source)>/f_<hash(comicId)>/f_<hash(chapterId)>`。
pub fn chapter_dir(root: &Path, source: &str, comic_id: &str, chapter_id: &str) -> PathBuf {
    comic_dir(root, source, comic_id).join(encode_path(chapter_id.trim()))
}

/// 单个图片文件的 canonical 路径。
///
/// `asset_path` 是插件返回的图片 URL / 相对路径，只用来算 hash 与取文件名。
pub fn download_asset_path(
    root: &Path,
    source: &str,
    comic_id: &str,
    chapter_id: &str,
    asset_path: &str,
) -> Result<PathBuf> {
    let file_name = encode_path(&normalize_stored_asset_path(asset_path)?);
    let path = chapter_dir(root, source, comic_id, chapter_id).join(file_name);
    ensure_within_root(root, &path)?;
    Ok(path)
}

/// 校验 `candidate` 没有越出 `root`，越界时报错。
pub fn ensure_within_root(root: &Path, candidate: &Path) -> Result<()> {
    if is_within_root(root, candidate) {
        return Ok(());
    }
    bail!(
        "asset path escapes root: {} (root {})",
        candidate.display(),
        root.display()
    )
}

/// 写入前准备父目录。
pub fn ensure_parent_dir(path: &Path) -> Result<()> {
    if let Some(parent) = path.parent() {
        std::fs::create_dir_all(parent)
            .map_err(|err| anyhow::anyhow!("failed to create {}: {err}", parent.display()))?;
    }
    Ok(())
}

/// 先写临时文件再 rename，避免中断留下半张图。
///
/// 临时文件与目标同目录，保证 rename 在同一文件系统内是原子的。
pub fn write_bytes_atomically(path: &Path, bytes: &[u8]) -> Result<()> {
    ensure_parent_dir(path)?;
    let temporary = temporary_path_for(path);
    std::fs::write(&temporary, bytes)
        .map_err(|err| anyhow::anyhow!("failed to write {}: {err}", temporary.display()))?;
    if let Err(err) = std::fs::rename(&temporary, path) {
        let _ = std::fs::remove_file(&temporary);
        return Err(anyhow::anyhow!(
            "failed to commit {}: {err}",
            path.display()
        ));
    }
    Ok(())
}

/// 目标文件对应的临时文件名（同目录、带 pid 后缀）。
pub fn temporary_path_for(path: &Path) -> PathBuf {
    let mut name = path.file_name().unwrap_or_default().to_os_string();
    name.push(format!(".{}.part", std::process::id()));
    path.with_file_name(name)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn encode_path_matches_stable_hash_format() {
        let encoded = encode_path("https://example.com/a.jpg");
        assert!(encoded.starts_with("f_"));
        assert!(encoded[2..].chars().all(|ch| ch.is_ascii_digit()));
        // 同样的输入必须得到同样的片段，否则重启后旧文件就找不到了。
        assert_eq!(encoded, encode_path("https://example.com/a.jpg"));
        assert_ne!(encoded, encode_path("https://example.com/b.jpg"));
    }

    #[test]
    fn normalize_keeps_extension_and_drops_directories() {
        assert_eq!(
            normalize_stored_asset_path("https://cdn/a/b/00001.webp").unwrap(),
            "00001.webp"
        );
        assert_eq!(
            normalize_stored_asset_path("/tmp/dir/page 1.png").unwrap(),
            "page_1.png"
        );
        assert!(normalize_stored_asset_path("   ").is_err());
    }

    #[test]
    fn rejects_paths_outside_root() {
        let root = std::env::temp_dir().join("breeze_paths_root");
        let inside = root.join("f_1").join("f_2").join("a.webp");
        assert!(is_within_root(&root, &inside));
        assert!(is_within_root(&root, &root));
        assert!(!is_within_root(&root, &root.join("..").join("escape.webp")));
        assert!(!is_within_root(&root, Path::new("D:/elsewhere/a.webp")));
        assert!(ensure_within_root(&root, &inside).is_ok());
        assert!(ensure_within_root(&root, &root.join("../x")).is_err());
    }

    #[test]
    fn download_asset_path_is_fully_hashed() {
        let root = Path::new("downloads");
        let path = download_asset_path(
            root,
            "bika",
            "../../etc",
            "chapter/../1",
            "https://example.com/x/1.jpg",
        )
        .unwrap();
        let relative: Vec<String> = path
            .strip_prefix(root)
            .unwrap()
            .components()
            .map(|c| c.as_os_str().to_string_lossy().into_owned())
            .collect();
        assert_eq!(relative.len(), 4);
        assert!(relative.iter().all(|segment| segment.starts_with("f_")));
        assert!(!path.to_string_lossy().contains(".."));
        assert!(!path.to_string_lossy().contains("etc"));
    }

    #[test]
    fn atomic_write_replaces_file() {
        let dir = std::env::temp_dir().join("breeze_paths_atomic");
        let path = dir.join("page.bin");
        write_bytes_atomically(&path, b"first").unwrap();
        write_bytes_atomically(&path, b"second").unwrap();
        assert_eq!(std::fs::read(&path).unwrap(), b"second");
        assert!(!temporary_path_for(&path).exists());
        let _ = std::fs::remove_dir_all(&dir);
    }
}
