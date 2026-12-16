/// 打开应用数据层的唯一入口（按平台 + 运行模式选择实现）。
///
/// - 原生 · 纯本地模式：`database_opener_io.dart` → `SqliteDatabase`（SQLite + FRB）；
/// - 原生 · 完整 C/S 模式：`database_opener_io.dart` → `RemoteDatabase`；
/// - Web（`dart2wasm`）：`database_opener_web.dart` → `RemoteDatabase`
///   （连 `breeze-server`，全部数据与插件执行都在服务端）。
///
/// 模式来自 `AppClientModeStore`（`SharedPreferences`，先于本函数读取）。
/// `Database.open` 只转发到这里，业务代码不需要知道当前是哪种实现。
library;

export 'package:zephyr/database/database_opener_io.dart'
    if (dart.library.js_interop) 'package:zephyr/database/database_opener_web.dart';
