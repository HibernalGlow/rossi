/// Web：`dart:ffi` 不可用，WASM 线性内存按 32 位指针描述。
///
/// 注：因精力问题，Web 瘦客户端与服务端（`breeze-server`）C/S 模式目前暂停推进，
/// 现有代码暂作保留。
library;

/// 浏览器里 `dart2wasm` 的线性内存是 32 位寻址。
bool get is64BitProcess => false;
