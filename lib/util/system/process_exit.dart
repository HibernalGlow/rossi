/// 强杀当前进程的唯一入口。
///
/// 原生平台走 `process_exit_io.dart`（`dart:ffi` + `dart:io`）；Web 没有进程，
/// `process_exit_stub.dart` 退化成 no-op，保证 `dart2wasm` 不把 `dart:ffi`
/// 拉进编译图。
library;

export 'package:zephyr/util/system/process_exit_io.dart'
    if (dart.library.js_interop) 'package:zephyr/util/system/process_exit_stub.dart';
