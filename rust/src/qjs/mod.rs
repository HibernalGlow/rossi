//! QuickJS 插件运行时：实现在 `breeze_core::qjs`。
//!
//! 这一层只保留 FRB 专属部分：
//! - FRB 传输类型（`frb_types`，孤儿规则要求类型必须定义在本地 crate）；
//! - `register_function`：把 Dart 的 `DartFnFuture` 闭包包成普通异步回调。

// 生成的 `frb_generated.rs` 直接按模块路径构造这些类型，模块必须是公开的。
pub mod frb_types;

use std::future::Future;
use std::pin::Pin;

use anyhow::Result;
use flutter_rust_bridge::DartFnFuture;

pub use self::frb_types::{
    QjsBundleInstallResult, QjsCancelTasksByGroupResult, QjsRuntimeBuildRequest,
    QjsRuntimeBundleBuild,
};
pub use breeze_core::qjs::*;

/// 注册 Dart 侧回调（插件通过同名全局函数调用）。
///
/// 使用这个办法注册的都应当返回 `String`。
pub fn register_function(
    function_name: String,
    dart_callback: impl Fn(String) -> DartFnFuture<String> + Send + Sync + 'static,
) -> Result<()> {
    breeze_core::qjs::register_async_function(function_name, move |input| {
        let awaited = dart_callback(input);
        let boxed: Pin<Box<dyn Future<Output = Result<String>> + Send>> =
            Box::pin(async move { Ok(awaited.await) });
        boxed
    })
}
