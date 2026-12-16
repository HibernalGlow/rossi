/// Web 上的仓库实现占位。
///
/// 注：因精力问题，Web 瘦客户端与服务端（`breeze-server`）C/S 模式目前暂停推进，
/// 现有代码暂作保留。
///
/// `xxx_repository.dart` 里的 SQLite 实现全部依赖 `dart:ffi`（FRB）。Web 客户端
/// 通过 `RemoteDatabase` 走 `breeze-server`，不需要这些实现，因此条件导出到这
/// 个空文件，避免 `dart2wasm` 把 FFI 与 64 位整数（`BigInt`）映射拉进编译图。
library;
