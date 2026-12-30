//! Breeze 的纯 Rust 内核。
//!
//! 这一层**不依赖 `flutter_rust_bridge`**，因此可以同时被：
//! - `windcore`（Flutter / FRB / OHOS FFI 外壳）；
//! - `breeze-server`（单用户、无鉴权的 Rust 后端服务）；
//!
//! 复用。它包含：
//! - [`db`]：SQLite 通用执行层、schema 初始化与迁移、插件配置、旧 ObjectBox 导入；
//! - [`qjs`]：QuickJS 插件运行时（bundle 安装 / 调用 / 宿主 bridge 路由）；
//! - [`decode`]：禁漫图片反混淆与分块裁剪；
//! - [`compressed`]：图片压缩与目录打包；
//! - [`comic_archive`]：漫画压缩包解压；
//! - [`paths`]：下载资产路径编码与越界校验；
//! - [`memory`]：Rust 侧内存统计；
//! - [`webdav`]：共享 WebDAV 客户端（App 与服务端云同步共用）；
//! - [`sync`]：云同步协议（加解密、漫画/设置/插件合并、WebDAV 与 S3 适配器）。

#[cfg(feature = "builtin-plugins")]
pub mod builtin_plugins;
#[cfg(feature = "archive-pack")]
pub mod comic_archive;
#[cfg(any(feature = "qjs-runtime", feature = "archive-pack"))]
pub mod compressed;
#[cfg(feature = "db-core")]
pub mod db;

/// 全局 HTTP 客户端配置是进程级共享状态。
///
/// 读写它的测试必须串行，否则会出现「A 用例临时设了个死代理，B 用例正巧
/// 在这期间建客户端」这种随机失败。相关用例统一先拿这把锁。
#[cfg(test)]
pub(crate) static HTTP_CONFIG_TEST_LOCK: std::sync::Mutex<()> = std::sync::Mutex::new(());
#[cfg(feature = "decode")]
pub mod decode;
pub mod memory;
#[cfg(any(feature = "db-core", feature = "qjs-runtime"))]
pub mod paths;
#[cfg(feature = "qjs-runtime")]
pub mod qjs;
#[cfg(feature = "breeze-sync")]
pub mod sync;
#[cfg(feature = "breeze-sync")]
pub mod webdav;
