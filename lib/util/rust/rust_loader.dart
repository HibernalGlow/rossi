/// FRB 初始化入口（按平台选择实现）。
///
/// - 原生：`rust_loader_io.dart`，真正 `RustLib.init()` 加载动态库；
/// - Web：`rust_loader_web.dart`，浏览器没有本地 Rust 动态库，退化成 no-op，
///   同时避免把 `dart:ffi` 与 `flutter_rust_bridge_for_generated_web.dart`
///   拉进 WASM 编译图（Web 端所有能力都在 `breeze-server` 上执行）。
library;

export 'package:zephyr/util/rust/rust_loader_io.dart'
    if (dart.library.js_interop) 'package:zephyr/util/rust/rust_loader_web.dart';
