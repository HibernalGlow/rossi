/// 应用主窗口句柄。
///
/// 原生平台走 `desktop_window_io.dart`（`dart:ffi` 的 `FindWindowW` 兜底）；
/// Web 没有原生窗口，`desktop_window_stub.dart` 恒返回 null。
library;

export 'package:zephyr/platform/desktop/desktop_window_io.dart'
    if (dart.library.js_interop) 'package:zephyr/platform/desktop/desktop_window_stub.dart';
