//! 本地存储层：实现在 `breeze_core::db`。
//!
//! 保留模块名是为了让 `crate::db::sql` / `crate::db::plugin_config` 这些既有
//! 调用点（含 FRB 导出）完全不用改。

pub use breeze_core::db::*;
