//! Declarative build-time extractor for read-only upstream `nao1215/rosier`.
//!
//! Reads `../wulfperl/rosier_sources.json`, verifies that every extracted file
//! exists under `../../vendor/rosier` and does NOT match `excluded_layers`
//! (zero GPUI, zero `mpv.rs`/`video.rs`), normalizes crate-level `//!` doc
//! comments for `include!`, and writes the extracted `.rs` files into `OUT_DIR`.
//! Upstream `vendor/rossi/vendor/rosier` remains 100% read-only.

use std::fs;
use std::path::{Path, PathBuf};

use serde::Deserialize;

#[derive(Deserialize)]
struct Manifest {
    upstream: UpstreamInfo,
    excluded_layers: Vec<String>,
    active_extraction: Vec<ExtractEntry>,
}

#[derive(Deserialize)]
struct UpstreamInfo {
    submodule_path: String,
    tag: String,
    commit: String,
}

#[derive(Deserialize)]
struct ExtractEntry {
    upstream: String,
    output: String,
    #[serde(default)]
    strip_upstream_tests: bool,
}

fn main() {
    let manifest_dir = PathBuf::from(std::env::var_os("CARGO_MANIFEST_DIR").unwrap());
    let rossi_root = manifest_dir
        .parent()
        .and_then(Path::parent)
        .expect("rosier_backend must live under vendor/rossi/rust/rosier_backend");
    let sources_json_path = manifest_dir.join("../wulfperl/rosier_sources.json");

    println!("cargo:rerun-if-changed=build.rs");
    println!("cargo:rerun-if-changed={}", sources_json_path.display());

    let manifest_text = fs::read_to_string(&sources_json_path).unwrap_or_else(|err| {
        panic!(
            "failed to read declarative manifest {}: {err}",
            sources_json_path.display()
        )
    });
    let manifest: Manifest = serde_json::from_str(&manifest_text).unwrap_or_else(|err| {
        panic!(
            "failed to parse declarative manifest {}: {err}",
            sources_json_path.display()
        )
    });

    let upstream_root = rossi_root.join(&manifest.upstream.submodule_path);
    assert!(
        upstream_root.join("Cargo.toml").is_file(),
        "read-only upstream submodule missing at {}. Run `git submodule update --init vendor/rosier` inside vendor/rossi.",
        upstream_root.display()
    );

    let out_dir = PathBuf::from(std::env::var_os("OUT_DIR").unwrap());

    for entry in &manifest.active_extraction {
        assert!(
            !is_excluded(&entry.upstream, &manifest.excluded_layers),
            "refusing to extract excluded upstream file: {}",
            entry.upstream
        );
        let src_path = upstream_root.join(&entry.upstream);
        println!("cargo:rerun-if-changed={}", src_path.display());

        let raw = fs::read_to_string(&src_path).unwrap_or_else(|err| {
            panic!("failed to read upstream file {}: {err}", src_path.display())
        });

        let mut normalized = normalize_inner_doc_comments(&raw);
        if entry.upstream == "src/solid.rs" {
            // `solid.rs` declares `pub(crate) mod sevenz; pub(crate) mod window;`
            // which we wire directly via `include!` in `src/lib.rs`.
            normalized = normalized
                .replace("pub(crate) mod sevenz;", "// wired via rosier_backend/src/lib.rs")
                .replace("pub(crate) mod window;", "// wired via rosier_backend/src/lib.rs");
        }
        if entry.strip_upstream_tests {
            normalized = strip_trailing_cfg_test_module(&normalized);
        }

        let header = format!(
            "// Declaratively extracted from read-only nao1215/rosier ({} @ {})\n// Upstream file: {} (License: MIT)\n",
            manifest.upstream.tag, manifest.upstream.commit, entry.upstream
        );
        let dst_path = out_dir.join(&entry.output);
        fs::write(&dst_path, format!("{header}{normalized}\n")).unwrap_or_else(|err| {
            panic!("failed to write extracted file {}: {err}", dst_path.display())
        });
    }

    // Export upstream provenance constants for runtime cache keys & diagnostics.
    let provenance = format!(
        "pub const UPSTREAM_TAG: &str = {:?};\npub const UPSTREAM_COMMIT: &str = {:?};\npub const BACKEND_VERSION: &str = {:?};\n",
        manifest.upstream.tag,
        manifest.upstream.commit,
        format!(
            "rosier-{}-{}",
            manifest.upstream.tag,
            &manifest.upstream.commit[..8.min(manifest.upstream.commit.len())]
        ),
    );
    fs::write(out_dir.join("rosier_provenance.rs"), provenance)
        .expect("failed to write rosier_provenance.rs");
}

fn is_excluded(path: &str, patterns: &[String]) -> bool {
    patterns.iter().any(|pattern| {
        if let Some(prefix) = pattern.strip_suffix("/**") {
            path == prefix || path.starts_with(&format!("{prefix}/"))
        } else if let Some((prefix, suffix)) = pattern.split_once('*') {
            path.starts_with(prefix) && path.ends_with(suffix)
        } else {
            path == pattern
        }
    })
}

fn normalize_inner_doc_comments(source: &str) -> String {
    source
        .lines()
        .map(|line| match line.strip_prefix("//!") {
            Some(rest) if rest.is_empty() => "//".to_owned(),
            Some(rest) => format!("//{rest}"),
            None => line.to_owned(),
        })
        .collect::<Vec<_>>()
        .join("\n")
}

/// Strips a trailing `#[cfg(test)]` `mod tests { ... }` (or `pub(crate) mod tests`)
/// block from upstream files whose unit tests rely on upstream-only GUI/thumb/packaging
/// fixtures, while preserving all non-test library code verbatim.
fn strip_trailing_cfg_test_module(source: &str) -> String {
    let lines: Vec<&str> = source.lines().collect();
    for (idx, line) in lines.iter().enumerate() {
        let trimmed = line.trim();
        if trimmed == "#[cfg(test)]"
            && let Some(next) = lines.get(idx + 1).map(|l| l.trim())
            && (next.starts_with("mod tests") || next.starts_with("pub(crate) mod tests"))
        {
            return lines[..idx].join("\n");
        }
    }
    source.to_owned()
}
