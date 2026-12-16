//! FRB 侧的打包 DTO。
//!
//! 与 [`breeze_core::compressed::PackInfo`] 同构；`flutter_rust_bridge` 需要在
//! `windcore` 本地实现 `IntoDart`，所以这里单独定义一份并做转换。

use breeze_core::compressed as core_compressed;

/// 目录打包参数。
#[derive(Debug)]
pub struct PackInfo {
    pub comic_info_string: String,
    pub processed_comic_info_string: String,
    pub original_image_paths: Vec<String>,
    pub pack_image_paths: Vec<String>,
}

impl From<PackInfo> for core_compressed::PackInfo {
    fn from(value: PackInfo) -> Self {
        Self {
            comic_info_string: value.comic_info_string,
            processed_comic_info_string: value.processed_comic_info_string,
            original_image_paths: value.original_image_paths,
            pack_image_paths: value.pack_image_paths,
        }
    }
}
