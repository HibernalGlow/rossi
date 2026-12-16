/// 数据库版本与兼容性异常（不依赖 FRB / `dart:io`）。
///
/// 原生实现（`app_database.dart`）与 Web 瘦客户端（`RemoteDatabase`）共用
/// 这里的常量与异常类型，避免 `main.dart` 为了一个异常类把整个 SQLite 栈
/// 拉进 Web 编译图。
library;

/// 当前 schema 版本，与 `rust/breeze-core/src/db/schema.rs` 的
/// `CURRENT_SCHEMA_VERSION` 保持一致。
const int currentSchemaVersion = 5;

/// 库版本比应用新：需要升级客户端，而不是继续读写。
class DatabaseIncompatibleException implements Exception {
  const DatabaseIncompatibleException(this.message);

  final String message;

  @override
  String toString() => 'DatabaseIncompatibleException: $message';
}
