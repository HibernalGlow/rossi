//! FRB 侧的传输类型（DTO）。
//!
//! `flutter_rust_bridge` 生成代码必须为 Dart 桥接的类型实现 `IntoDart` /
//! `SseDecode` 等外部 trait，而 trait 开在外部 crate、类型开在 `breeze-core`
//! 时会被孤儿规则挡住。因此这些跨 FFI 的类型在 `windcore` 里重新定义一份
//! 同构结构，并在这里做双向转换。
//!
//! 注意：字段名与顺序必须与 `frb_generated.rs` 里构造这些结构的代码一致，
//! 改这里等于改 FFI 契约。

use breeze_core::qjs as core_qjs;

/// bundle 安装结果。
#[derive(Clone, Debug)]
pub struct QjsBundleInstallResult {
    pub used_bytecode: bool,
    pub bytecode_error: Option<String>,
}

/// 可选的预编译字节码。
#[derive(Clone, Debug)]
pub struct QjsRuntimeBundleBuild {
    pub bundle_name: String,
    pub bundle_js: String,
    pub bytecode: Option<Vec<u8>>,
}

/// 建立 QJS 运行时的请求。
#[derive(Clone, Debug)]
pub struct QjsRuntimeBuildRequest {
    pub runtime_name: String,
    pub inject_filesystem: bool,
    pub bundle: Option<QjsRuntimeBundleBuild>,
}

/// 按任务组取消的统计结果。
#[derive(Clone, Debug)]
pub struct QjsCancelTasksByGroupResult {
    pub cancelled: i32,
    pub not_found: i32,
    pub failed_runtime_groups: Vec<String>,
}

impl From<QjsRuntimeBundleBuild> for core_qjs::QjsRuntimeBundleBuild {
    fn from(value: QjsRuntimeBundleBuild) -> Self {
        Self {
            bundle_name: value.bundle_name,
            bundle_js: value.bundle_js,
            bytecode: value.bytecode,
        }
    }
}

impl From<QjsRuntimeBuildRequest> for core_qjs::QjsRuntimeBuildRequest {
    fn from(value: QjsRuntimeBuildRequest) -> Self {
        Self {
            runtime_name: value.runtime_name,
            inject_filesystem: value.inject_filesystem,
            bundle: value.bundle.map(Into::into),
        }
    }
}

impl From<core_qjs::QjsBundleInstallResult> for QjsBundleInstallResult {
    fn from(value: core_qjs::QjsBundleInstallResult) -> Self {
        Self {
            used_bytecode: value.used_bytecode,
            bytecode_error: value.bytecode_error,
        }
    }
}

impl From<core_qjs::QjsCancelTasksByGroupResult> for QjsCancelTasksByGroupResult {
    fn from(value: core_qjs::QjsCancelTasksByGroupResult) -> Self {
        Self {
            cancelled: value.cancelled,
            not_found: value.not_found,
            failed_runtime_groups: value.failed_runtime_groups,
        }
    }
}
