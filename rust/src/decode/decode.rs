//! FRB 侧的图片 DTO。
//!
//! 与 [`breeze_core::decode::ImageInfo`] 同构；`flutter_rust_bridge` 需要在
//! `windcore` 本地实现 `IntoDart`，所以这里单独定义一份并做双向转换。

use breeze_core::decode as core_decode;

/// 待反混淆的图片信息。
#[derive(Clone, Debug)]
pub struct ImageInfo {
    pub img_data: Vec<u8>,
    pub chapter_id: i32,
    pub url: String,
    pub file_name: String,
}

impl From<ImageInfo> for core_decode::ImageInfo {
    fn from(value: ImageInfo) -> Self {
        Self {
            img_data: value.img_data,
            chapter_id: value.chapter_id,
            url: value.url,
            file_name: value.file_name,
        }
    }
}
