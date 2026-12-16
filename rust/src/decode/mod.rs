//! 禁漫图片反混淆：实现在 `breeze_core::decode`。
//!
//! `decode` 子模块只放 FRB 侧的同构 DTO（见 `frb_types` 的说明）。

pub mod decode;

pub use self::decode::ImageInfo;
pub use breeze_core::decode::{
    ImageCropRegion, crop_image_by_regions, deobfuscate_image_bytes, segmentation_picture_to_disk,
};
