//! 测试辅助：临时数据库与服务端状态。

use std::path::PathBuf;
use std::sync::atomic::{AtomicU64, Ordering};

use crate::config::Config;
use crate::db::Db;
use crate::state::AppState;

static TEST_SEQ: AtomicU64 = AtomicU64::new(0);

/// 进程内唯一的临时目录。
pub fn temp_dir(prefix: &str) -> PathBuf {
    let sequence = TEST_SEQ.fetch_add(1, Ordering::SeqCst);
    let dir = std::env::temp_dir().join(format!(
        "breeze_server_{prefix}_{}_{}",
        std::process::id(),
        sequence
    ));
    let _ = std::fs::remove_dir_all(&dir);
    std::fs::create_dir_all(&dir).expect("create temp dir");
    dir
}

/// 打开一个临时数据库（已跑完 schema 迁移）。
pub fn temp_db(prefix: &str) -> (Db, PathBuf) {
    let dir = temp_dir(prefix);
    let path = dir.join("breeze.sqlite3");
    let db = Db::open(&path).expect("open temp db");
    (db, path)
}

/// 完整的临时服务状态（含数据目录、内置插件、下载根目录）。
pub fn temp_state(prefix: &str) -> AppState {
    let dir = temp_dir(prefix);
    let config = Config::new("127.0.0.1", 0, dir);
    AppState::new(config).expect("build app state")
}
