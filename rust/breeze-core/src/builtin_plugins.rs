//! 内置插件（Bika / 禁漫）的 bundle 与身份。
//!
//! bundle 在 `build.rs` 里从 CDN 下载到 `assets/` 并 `include_str!` 进二进制，
//! 因此这里同时是 App 与 Server 的唯一来源。

/// Bika 插件 uuid。
pub const BIKA_PLUGIN_UUID: &str = "0a0e5858-a467-4702-994a-79e608a4589d";
/// 禁漫插件 uuid。
pub const JM_PLUGIN_UUID: &str = "bf99008d-010b-4f17-ac7c-61a9b57dc3d9";

pub const BIKA_JS_BUNDLE: &str = include_str!("../assets/bika-comic.bundle.cjs");
pub const JM_JS_BUNDLE: &str = include_str!("../assets/jm-comic.bundle.cjs");

/// 一个内置插件：uuid、展示名与打包进二进制的 JS 源码。
#[derive(Clone, Copy, Debug)]
pub struct BuiltinPlugin {
    pub uuid: &'static str,
    pub name: &'static str,
    pub bundle_js: &'static str,
}

/// 全部内置插件（顺序即默认排序）。
pub const BUILTIN_PLUGINS: [BuiltinPlugin; 2] = [
    BuiltinPlugin {
        uuid: BIKA_PLUGIN_UUID,
        name: "Bika",
        bundle_js: BIKA_JS_BUNDLE,
    },
    BuiltinPlugin {
        uuid: JM_PLUGIN_UUID,
        name: "禁漫",
        bundle_js: JM_JS_BUNDLE,
    },
];

/// 按 uuid 取内置 bundle 源码；不是内置插件时返回 `None`。
pub fn builtin_bundle(uuid: &str) -> Option<&'static str> {
    BUILTIN_PLUGINS
        .iter()
        .find(|plugin| plugin.uuid == uuid)
        .map(|plugin| plugin.bundle_js)
}

/// 是否是内置插件 uuid。
pub fn is_builtin(uuid: &str) -> bool {
    builtin_bundle(uuid).is_some()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn builtin_bundles_are_embedded() {
        for plugin in BUILTIN_PLUGINS {
            assert!(!plugin.bundle_js.trim().is_empty(), "{}", plugin.uuid);
            assert!(
                plugin.bundle_js.contains("exports") || plugin.bundle_js.contains("module"),
                "{} 不像是 CJS bundle",
                plugin.uuid
            );
            assert!(is_builtin(plugin.uuid));
        }
        assert!(!is_builtin("nope"));
    }
}
