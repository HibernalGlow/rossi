/// 浏览器文件下载门面（WASM 安全）。
///
/// 注：因精力问题，Web 瘦客户端与服务端（`breeze-server`）C/S 模式目前暂停推进，
/// 现有代码暂作保留。
///
/// Web 走 `package:web` + `dart:js_interop` 生成 Blob 并触发下载，原生平台
/// 直接返回 false，由调用方走 `file_selector` / 文件系统写入。
library;

export 'web_file_download_stub.dart'
    if (dart.library.js_interop) 'web_file_download_web.dart';
