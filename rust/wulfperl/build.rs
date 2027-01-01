//! 补上 `unrar_sys` 在 Windows 上少声明的系统库。
//!
//! `unrar_sys` 会把整个 UnRAR C++ 源一起编译进来，其中
//! `pathfn.cpp` / `system.cpp` / `extinfo.cpp` / `crypt.cpp` 直接调用注册表
//! (`RegOpenKeyExW` / `RegQueryValueExW` / `RegCloseKey`)、进程令牌
//! (`OpenProcessToken` / `AdjustTokenPrivileges` / `AllocateAndInitializeSid` …)、
//! 文件 ACL (`SetFileSecurityW`) 与 CryptoAPI (`CryptGenRandom` …)，
//! 这些符号全部住在 **advapi32**。
//!
//! 上游 `unrar_sys` 的 build script 没有声明它（它假设调用方自己会带），
//! 于是当 `unrar` 只是被一个「没有依赖 `windows` crate 的调用方」链接时，
//! 会在链接期炸出 13 个 `__imp_*` 未解析符号：
//!
//! ```text
//! error LNK2019: 无法解析的外部符号 __imp_RegCloseKey …
//! error LNK1120: 13 个无法解析的外部命令
//! ```
//!
//! mImageViewer 没暴露这个问题，是因为它自己依赖了 `windows` crate 的
//! `Win32_Security` / `Win32_System_Registry` 模块，间接把 advapi32 带了进来。
//! Rossi 的本地核心刻意不依赖 `windows` crate，所以在这里显式补上。
//!
//! 注意 `cargo:rustc-link-lib` 是会被记录进 crate 元数据并**向上传播**的，
//! 所以这一条同时修好了本 crate 的 test/bin 目标与将来 windcore 的 cdylib。

fn main() {
    if std::env::var("CARGO_CFG_WINDOWS").is_ok()
        && std::env::var_os("CARGO_FEATURE_UNRAR").is_some()
    {
        println!("cargo:rustc-link-lib=advapi32");
    }
    println!("cargo:rerun-if-changed=build.rs");
    let out = std::path::PathBuf::from(std::env::var_os("OUT_DIR").unwrap());
    rossi_source_extract::copy_baseline_sources(&out)
        .unwrap_or_else(|error| panic!("failed to export pinned Wulfperl sources: {error}"));
    // `include!` inserts the snapshot into a module body. Convert crate-level
    // inner documentation from the upstream file into ordinary comments so
    // rustc does not interpret it as an inner attribute of the include macro.
    for name in ["auto_aspect.rs", "filename_sort.rs"] {
        let path = out.join(name);
        let source = std::fs::read_to_string(&path)
            .unwrap_or_else(|error| panic!("failed to read exported {name}: {error}"));
        let normalized = source
            .lines()
            .map(|line| match line.strip_prefix("//!") {
                Some(rest) if rest.is_empty() => "//".to_owned(),
                Some(rest) => format!("//{rest}"),
                None => line.to_owned(),
            })
            .collect::<Vec<_>>()
            .join("\n");
        std::fs::write(&path, format!("{normalized}\n"))
            .unwrap_or_else(|error| panic!("failed to normalize exported {name}: {error}"));
    }
    // `archive_metadata.rs` calls `unrar::Archive::new` in `looks_like_non_first_rar_part`.
    // Gate that lookup behind `feature = "unrar"` so slim builds compile cleanly.
    let archive_meta_path = out.join("archive_metadata.rs");
    let archive_meta = std::fs::read_to_string(&archive_meta_path)
        .unwrap_or_else(|error| panic!("failed to read exported archive_metadata.rs: {error}"));
    let patched = archive_meta.replace(
        "let archive = unrar::Archive::new(path);\n    archive.is_multipart() && !path_eq(path, &archive.first_part())",
        "#[cfg(feature = \"unrar\")]\n    {\n        let archive = unrar::Archive::new(path);\n        archive.is_multipart() && !path_eq(path, &archive.first_part())\n    }\n    #[cfg(not(feature = \"unrar\"))]\n    {\n        let _ = path;\n        false\n    }",
    );
    assert_ne!(
        patched, archive_meta,
        "failed to gate unrar usage in exported archive_metadata.rs"
    );
    std::fs::write(&archive_meta_path, patched)
        .unwrap_or_else(|error| panic!("failed to patch exported archive_metadata.rs: {error}"));
}
