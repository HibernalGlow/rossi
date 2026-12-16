/// Web：FRB 初始化的空实现。
///
/// 注：因精力问题，Web 瘦客户端与服务端（`breeze-server`）C/S 模式目前暂停推进，
/// 现有代码暂作保留。
///
/// 浏览器里没有本地 Rust 动态库，Web 瘦客户端的全部能力（数据库、插件执行、
/// 图片、下载、导出）都在 `breeze-server` 上，因此这里不需要 `RustLib.init()`。
///
/// 保持与原生实现相同的签名，让 `main.dart`、`SqliteDatabase`（原生专用）等
/// 调用方不需要分平台写两套逻辑；同时本文件不 import `frb_generated.dart`，
/// 保证 WASM 编译图里没有 `dart:ffi` 或 web 版 FRB 运行时。
library;

/// 空实现：Web 上不需要初始化 FRB。
Future<void> initRustLib({bool silent = false}) async {}
