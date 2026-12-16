//! Breeze 后端服务（单用户、无鉴权）。
//!
//! **开发状态**：因精力问题，后端服务（`breeze-server`）与 Web / C/S 模式目前暂停推进，
//! 现有实现保留在仓库中暂不继续迭代。
//!
//! 复用 `breeze-core` 的 SQLite 存储层与 QuickJS 插件运行时，对外提供：
//! - HTTP JSON API（插件安装 / 调用 / 图片代理 / 下载库 / 用户数据）；
//! - SSE 实时事件（下载进度与表变更）；
//! - 流式 ZIP / CBZ 导出。
//!
//! 二进制入口见 `src/main.rs`。

pub mod config;
pub mod db;
pub mod error;
pub mod events;
pub mod routes;
pub mod services;
pub mod state;

#[cfg(test)]
pub mod test_support;

pub use config::Config;
pub use state::AppState;

/// 按给定状态构造 axum 路由（测试与 `main` 共用）。
pub fn app(state: AppState) -> axum::Router {
    routes::router(state)
}
