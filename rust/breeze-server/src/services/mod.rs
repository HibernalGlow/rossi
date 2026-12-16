//! 服务层：插件运行时、插件资源抓取、下载 worker、导出、存储统计与图片工具。
//!
//! 注：因精力问题，`breeze-server` 与 Web / C/S 模式目前暂停推进，现有代码暂作保留。

pub mod download_worker;
pub mod export;
pub mod image;
pub mod plugin_fetch;
pub mod plugin_runtime;
pub mod storage;
pub mod sync_service;
