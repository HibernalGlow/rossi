//! 编译期内置插件 bundle 下载。
//!
//! 内置插件（Bika / 禁漫）的 JS bundle 从 CDN 拉取后打包进二进制，因此
//! `breeze-core` 自己必须先有 `assets/`。这些资源不随仓库提交（见
//! `rust/.gitignore`），所以：
//! - 优先刷新下载；
//! - 下载失败时回退到本地已有缓存；
//! - 本地没有缓存时，回退到仓库里 `rust/assets/` 的历史缓存（如果有）；
//! - 全部失败才 panic。
//!
//! 平台链接指令（Android `--pack-dyn-relocs=android`、Windows `advapi32`）
//! 留在 `windcore` 的 build.rs：它们只对最终 cdylib 有意义。

use std::env;
use std::fs;
use std::io;
use std::path::{Path, PathBuf};

const PLUGIN_ASSETS: [(&str, &str); 2] = [
    (
        "https://cdn.jsdelivr.net/npm/breeze-plugin-jm-comic@latest/dist/breeze-plugin-jm-comic.bundle.cjs",
        "jm-comic.bundle.cjs",
    ),
    (
        "https://cdn.jsdelivr.net/npm/breeze-plugin-bika-comic@latest/dist/breeze-plugin-bika-comic.bundle.cjs",
        "bika-comic.bundle.cjs",
    ),
];
const USER_AGENT: &str = "Breeze-build-script";

fn main() {
    println!("cargo:rerun-if-changed=build.rs");
    if env::var_os("CARGO_FEATURE_BUILTIN_PLUGINS").is_none() {
        return;
    }

    let manifest_dir = PathBuf::from(
        env::var("CARGO_MANIFEST_DIR").expect("CARGO_MANIFEST_DIR must be available"),
    );
    let assets_dir = manifest_dir.join("assets");
    // windcore 时期的历史缓存目录，只在下载失败时作为兜底。
    let legacy_assets_dir = manifest_dir
        .parent()
        .map(|parent| parent.join("assets"))
        .unwrap_or_default();

    fs::create_dir_all(&assets_dir)
        .unwrap_or_else(|err| panic!("failed to create assets dir {:?}: {err}", assets_dir));

    for (url, file_name) in PLUGIN_ASSETS {
        let destination = assets_dir.join(file_name);
        if let Err(err) = download_to(url, &destination) {
            if destination.exists() {
                println!(
                    "cargo:warning=failed to refresh {file_name} ({err}), fallback to cached file"
                );
            } else if copy_fallback(&legacy_assets_dir.join(file_name), &destination) {
                println!(
                    "cargo:warning=failed to download {file_name} ({err}), fallback to {}",
                    legacy_assets_dir.join(file_name).display()
                );
            } else {
                panic!("{err}");
            }
        }
    }
}

fn copy_fallback(source: &Path, destination: &Path) -> bool {
    if source == destination || !source.is_file() {
        return false;
    }
    fs::copy(source, destination).is_ok()
}

fn download_to(url: &str, destination: &Path) -> Result<(), String> {
    let response = ureq::get(url)
        .header("User-Agent", USER_AGENT)
        .call()
        .map_err(|err| format!("failed to download {url}: {err}"))?;

    let mut body = response.into_body();
    let mut reader = body.as_reader();
    let mut bytes = Vec::new();
    io::copy(&mut reader, &mut bytes)
        .map_err(|err| format!("failed to read response body from {url}: {err}"))?;

    fs::write(destination, bytes)
        .map_err(|err| format!("failed to write {:?}: {err}", destination))?;

    Ok(())
}
