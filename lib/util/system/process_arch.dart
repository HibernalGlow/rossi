/// 进程指针宽度判定。
///
/// `dart:ffi` 的 `sizeOf<Pointer>()` 只有原生平台可用，Web（`dart2wasm`）
/// 用 32 位线性内存，这里统一走 `process_arch_stub.dart`。
library;

export 'package:zephyr/util/system/process_arch_io.dart'
    if (dart.library.js_interop) 'package:zephyr/util/system/process_arch_stub.dart';
