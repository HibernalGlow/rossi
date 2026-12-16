use anyhow::{Context, Result};
use flutter_rust_bridge::frb;

/// 把外部漫画压缩包解压到目标目录。
///
/// 支持 CBZ/ZIP、CBR/RAR、CB7/7Z、CBT/TAR。解压实现与路径穿越防护在
/// `breeze_core::comic_archive`，与 breeze-server 共用。
#[frb]
pub async fn extract_comic_archive(archive_path: String, extract_dir: String) -> Result<()> {
    rquickjs_playground::global_handle()
        .spawn_blocking(move || {
            breeze_core::comic_archive::extract_comic_archive_blocking(&archive_path, &extract_dir)
        })
        .await
        .context("comic archive extraction task failed")?
}
