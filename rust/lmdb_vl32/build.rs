use std::env;

fn main() {
    let mut build = cc::Build::new();
    build
        .file("vendor/mdb.c")
        .file("vendor/midl.c")
        .include("vendor")
        .warnings(false);

    // ObjectBox writes 64-bit page numbers even from 32-bit Android builds.
    // MDB_VL32 is LMDB's official mode for a 32-bit process to read such a DB.
    let pointer_width = env::var("CARGO_CFG_TARGET_POINTER_WIDTH").unwrap_or_default();
    if pointer_width == "32" {
        build.define("MDB_VL32", None);
    }
    if env::var("CARGO_CFG_TARGET_FAMILY").as_deref() == Ok("unix") {
        build.flag_if_supported("-pthread");
    }
    build.compile("breeze_lmdb");

    let target_os = env::var("CARGO_CFG_TARGET_OS").unwrap_or_default();
    let target_env = env::var("CARGO_CFG_TARGET_ENV").unwrap_or_default();
    if target_os == "windows" {
        // LMDB's Windows lock setup uses InitializeSecurityDescriptor.
        println!("cargo:rustc-link-lib=advapi32");
    }
    if target_os == "linux" && target_env != "ohos" && target_env != "android" {
        println!("cargo:rustc-link-lib=pthread");
    }

    println!("cargo:rerun-if-changed=vendor/mdb.c");
    println!("cargo:rerun-if-changed=vendor/midl.c");
    println!("cargo:rerun-if-changed=vendor/lmdb.h");
    println!("cargo:rerun-if-changed=vendor/midl.h");
}
