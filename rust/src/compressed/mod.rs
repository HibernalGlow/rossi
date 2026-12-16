//! 压缩 / 打包：实现在 `breeze_core::compressed`。
//!
//! `compressed` 子模块只放 FRB 侧的同构 DTO。

pub mod compressed;

pub use self::compressed::PackInfo;
pub use breeze_core::compressed::{
    compress_extreme, compress_image, decompress_7z, decompress_extreme, pack_folder,
    pack_folder_zip,
};
