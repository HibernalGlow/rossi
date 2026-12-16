//! 服务端存储统计与缓存清理。
//!
//! C/S 模式下用户看不到服务端磁盘：概览与实际占用都由这里给出。
//! 统计与删除都在阻塞线程池里跑（`tokio::task::spawn_blocking`），
//! 不会卡住 HTTP 事件循环。
//!
//! 清理范围严格限定为缓存类目录（`<data-dir>/cache`、`<data-dir>/temp`）：
//! 下载资产（`<data-dir>/downloads`）与 SQLite 数据库文件一律不动。

use std::path::{Path, PathBuf};

use anyhow::{Context, Result};

use crate::config::Config;

/// 服务端存储占用。
#[derive(Clone, Debug, Default, PartialEq, Eq)]
pub struct StorageStats {
    /// 缓存 / 临时文件占用。
    pub cache_bytes: u64,
    /// 下载资产占用。
    pub downloads_bytes: u64,
    /// SQLite 数据库（含 `-wal` / `-shm`）占用。
    pub database_bytes: u64,
    /// 上述三项之和。
    pub total_bytes: u64,
}

/// 缓存清理结果。
#[derive(Clone, Debug, Default, PartialEq, Eq)]
pub struct CacheClearResult {
    /// 本次删掉的字节数。
    pub cleared_bytes: u64,
    /// 清理后缓存目录的剩余占用（被占用的文件删不掉时会大于 0）。
    pub remaining_cache_bytes: u64,
}

/// 统计服务端存储占用。
pub async fn stats(config: Config) -> Result<StorageStats> {
    tokio::task::spawn_blocking(move || stats_blocking(&config))
        .await
        .context("存储统计任务失败")?
}

/// 清理服务端缓存目录（不动下载资产与数据库）。
pub async fn clear_cache(config: Config) -> Result<CacheClearResult> {
    tokio::task::spawn_blocking(move || clear_cache_blocking(&config))
        .await
        .context("缓存清理任务失败")?
}

fn stats_blocking(config: &Config) -> Result<StorageStats> {
    let cache_bytes = dir_size(&config.cache_root())? + dir_size(&config.temp_root())?;
    let downloads_bytes = dir_size(&config.downloads_root())?;
    let database_bytes = database_size(config);
    Ok(StorageStats {
        cache_bytes,
        downloads_bytes,
        database_bytes,
        total_bytes: cache_bytes + downloads_bytes + database_bytes,
    })
}

fn clear_cache_blocking(config: &Config) -> Result<CacheClearResult> {
    let roots = [config.cache_root(), config.temp_root()];
    let before = roots
        .iter()
        .map(|root| dir_size(root))
        .collect::<Result<Vec<_>>>()?
        .into_iter()
        .sum::<u64>();

    for root in &roots {
        clear_dir_entries(root)?;
    }

    let remaining = roots
        .iter()
        .map(|root| dir_size(root))
        .collect::<Result<Vec<_>>>()?
        .into_iter()
        .sum::<u64>();

    Ok(CacheClearResult {
        cleared_bytes: before.saturating_sub(remaining),
        remaining_cache_bytes: remaining,
    })
}

/// 递归统计目录占用；目录不存在算 0。
fn dir_size(root: &Path) -> Result<u64> {
    let metadata = match std::fs::symlink_metadata(root) {
        Ok(metadata) => metadata,
        Err(error) if error.kind() == std::io::ErrorKind::NotFound => return Ok(0),
        Err(error) => {
            return Err(error).with_context(|| format!("读取目录信息失败: {}", root.display()));
        }
    };
    if !metadata.is_dir() {
        return Ok(metadata.len());
    }

    let mut total = 0u64;
    let entries =
        std::fs::read_dir(root).with_context(|| format!("读取目录失败: {}", root.display()))?;
    for entry in entries.flatten() {
        let path = entry.path();
        // 符号链接不追进去：避免环形链接与统计到数据目录之外。
        match entry.file_type() {
            Ok(file_type) if file_type.is_symlink() => continue,
            Ok(file_type) if file_type.is_dir() => total += dir_size(&path)?,
            Ok(file_type) if file_type.is_file() => {
                total += entry.metadata().map(|meta| meta.len()).unwrap_or(0);
            }
            _ => {}
        }
    }
    Ok(total)
}

/// 删掉目录里的所有条目，但保留目录本身（后续写入无需重新建目录）。
fn clear_dir_entries(root: &Path) -> Result<()> {
    let entries = match std::fs::read_dir(root) {
        Ok(entries) => entries,
        Err(error) if error.kind() == std::io::ErrorKind::NotFound => return Ok(()),
        Err(error) => {
            return Err(error).with_context(|| format!("读取目录失败: {}", root.display()));
        }
    };

    for entry in entries.flatten() {
        let path = entry.path();
        let result = match entry.file_type() {
            Ok(file_type) if file_type.is_dir() => std::fs::remove_dir_all(&path),
            Ok(file_type) if file_type.is_symlink() => remove_symlink(&path),
            _ => std::fs::remove_file(&path),
        };
        if let Err(error) = result {
            // 单个文件删不掉（被占用）不应该让整次清理失败。
            tracing::warn!("清理缓存条目失败 {}: {error}", path.display());
        }
    }
    Ok(())
}

fn remove_symlink(path: &Path) -> std::io::Result<()> {
    #[cfg(windows)]
    {
        std::fs::remove_dir(path).or_else(|_| std::fs::remove_file(path))
    }
    #[cfg(not(windows))]
    {
        std::fs::remove_file(path)
    }
}

/// 数据库主文件 + WAL / SHM 的大小。
fn database_size(config: &Config) -> u64 {
    let base = config.database_path();
    let mut total = file_size(&base);
    for suffix in ["-wal", "-shm"] {
        let mut path = base.clone().into_os_string();
        path.push(suffix);
        total += file_size(&PathBuf::from(path));
    }
    total
}

fn file_size(path: &Path) -> u64 {
    std::fs::metadata(path)
        .map(|metadata| metadata.len())
        .unwrap_or(0)
}

#[cfg(test)]
mod tests {
    use super::*;

    fn temp_config(name: &str) -> Config {
        let dir = std::env::temp_dir().join(format!(
            "breeze_server_storage_{name}_{}",
            std::process::id()
        ));
        let _ = std::fs::remove_dir_all(&dir);
        std::fs::create_dir_all(&dir).unwrap();
        Config::new("127.0.0.1", 0, dir)
    }

    #[tokio::test]
    async fn stats_split_cache_downloads_and_database() {
        let config = temp_config("stats");
        config.ensure_data_dirs().unwrap();
        std::fs::write(config.cache_root().join("a.bin"), vec![0u8; 100]).unwrap();
        std::fs::write(config.temp_root().join("b.bin"), vec![0u8; 50]).unwrap();
        std::fs::write(config.downloads_root().join("c.bin"), vec![0u8; 10]).unwrap();
        std::fs::write(config.database_path(), vec![0u8; 20]).unwrap();

        let stats = stats(config.clone()).await.unwrap();
        assert_eq!(stats.cache_bytes, 150);
        assert_eq!(stats.downloads_bytes, 10);
        assert_eq!(stats.database_bytes, 20);
        assert_eq!(stats.total_bytes, 180);
    }

    #[tokio::test]
    async fn clear_cache_keeps_downloads_and_database() {
        let config = temp_config("clear");
        config.ensure_data_dirs().unwrap();
        std::fs::create_dir_all(config.cache_root().join("images")).unwrap();
        std::fs::write(config.cache_root().join("images/x.bin"), vec![0u8; 80]).unwrap();
        std::fs::write(config.temp_root().join("y.bin"), vec![0u8; 20]).unwrap();
        std::fs::write(config.downloads_root().join("keep.bin"), vec![0u8; 30]).unwrap();
        std::fs::write(config.database_path(), vec![0u8; 40]).unwrap();

        let result = clear_cache(config.clone()).await.unwrap();
        assert_eq!(result.cleared_bytes, 100);
        assert_eq!(result.remaining_cache_bytes, 0);
        assert!(config.cache_root().is_dir());
        assert!(config.temp_root().is_dir());
        assert!(config.downloads_root().join("keep.bin").exists());
        assert!(config.database_path().exists());
    }

    #[tokio::test]
    async fn clear_cache_on_missing_dirs_is_a_noop() {
        let config = temp_config("empty");
        let result = clear_cache(config).await.unwrap();
        assert_eq!(result, CacheClearResult::default());
    }
}
