//! 解码：把「一页的字节」变成可上屏的像素。
//!
//! 这一层刻意很薄。v0.1 的目标是**归档直读 → 解码 → GPU 上屏**，
//! 而解码本身交给 `image` crate（与 windcore 同一版本）。
//! 大图 tile 化、GPU 驻留、预取等都在后面，不在这里。

use std::fmt;

use anyhow::{Context, Result, anyhow, bail};
use image::DynamicImage;

/// 核心没有这个格式的解码器，但**外壳（Flutter / Skia）有**。
///
/// 用类型而不是字符串，理由与 `UnsupportedSource` 相同：调用方需要按类别决定动作——
/// 「这本是 avif，走 Dart 兜底能看」和「这个文件坏了」该给用户完全不同的下一步。
/// 见 `page_order::SHELL_DECODABLE_EXTENSIONS` 的模块注释。
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct ShellOnlyFormat {
    /// 小写扩展名（不含点）。
    pub extension: String,
}

impl fmt::Display for ShellOnlyFormat {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        write!(
            f,
            "`.{}` 需要外壳（Flutter/Skia）解码，`wulfperl` 的内置解码器不支持；\
             这一页可走 Dart 兜底显示路径，但暂不进 Rust → GPU 上屏路径",
            self.extension
        )
    }
}

impl std::error::Error for ShellOnlyFormat {}

/// 单页解码后的 RGBA8 缓冲（未预乘，行主序）。
///
/// 这是交给渲染层的交换格式：显式带尺寸，避免下游再去问一遍图片头。
#[derive(Clone, Debug)]
pub struct PagePixels {
    pub width: u32,
    pub height: u32,
    /// 解码器输出的**原始**尺寸（降采样之前）。
    ///
    /// 与 `width`/`height` 分开是为了让「降采样到底生没生效」在 UI 上可见 ——
    /// 只报解出尺寸的话，`900×1349` 既可能是降采样的结果，也可能是原图本来就小。
    pub source_width: u32,
    pub source_height: u32,
    /// `width * height * 4` 字节。
    pub rgba: Vec<u8>,
}

impl PagePixels {
    pub fn byte_len(&self) -> usize {
        self.rgba.len()
    }

    /// 判断像素缓冲是否为 1 通道无损灰阶（Luma8 / R8Unorm）。
    /// 4 通道 RGBA8 为 `w * h * 4` 字节，1 通道 Luma8 为 `w * h` 字节，对任意有效尺寸互不冲突。
    pub fn is_luma8(&self) -> bool {
        self.width > 0
            && self.height > 0
            && self.rgba.len() == (self.width as usize) * (self.height as usize)
    }

    /// 每像素字节数（Luma8 = 1，RGBA8 = 4）。
    pub fn bytes_per_pixel(&self) -> u32 {
        if self.is_luma8() { 1 } else { 4 }
    }

    /// 相对原始像素量省下的比例（0.0 = 没省，0.97 = 只剩 3%）。
    pub fn pixel_saving(&self) -> f64 {
        let source = self.source_width as f64 * self.source_height as f64;
        if source <= 0.0 {
            return 0.0;
        }
        let current = self.width as f64 * self.height as f64;
        (1.0 - current / source).clamp(0.0, 1.0)
    }
}

/// 从内存字节解码。
///
/// 格式由内容（魔数）决定，不看扩展名——漫画包里的扩展名经常是错的，
/// 而 `image` 的猜测足够可靠。
///
/// JXL 单独分流：`image` 0.25 没有 jxl 解码器，魔数命中的走
/// [`crate::jxl_backend`]（后端由编译期 feature 选择，默认 `jxl-rs-mt`）。
pub fn decode(bytes: &[u8]) -> Result<DynamicImage> {
    if bytes.is_empty() {
        bail!("页面字节为空，无法解码");
    }
    #[cfg(any(feature = "jxl-rs-mt", feature = "jxl-rs-1t", feature = "jxl-oxide"))]
    if crate::jxl_backend::sniff_jxl(bytes) {
        return crate::jxl_backend::decode_dispatch(bytes)
            .map(|image| crate::exif_orientation::orient_still(image, bytes));
    }
    #[cfg(feature = "avif")]
    if bytes.get(4..12) == Some(b"ftypavif")
        && let Some(image) = crate::avif_native::decode(bytes)?
    {
        return Ok(crate::exif_orientation::orient_still(image, bytes));
    }
    image::load_from_memory(bytes)
        .map(|image| crate::exif_orientation::orient_still(image, bytes))
        .with_context(|| {
            format!(
                "解码失败（{} 字节，头部 {:02X?}）",
                bytes.len(),
                &bytes[..bytes.len().min(8)]
            )
        })
}

/// 按目标宽度算出解出尺寸。不放大。
///
/// `None` / `0` / 不小于原宽都表示「保持原尺寸」——**放大不做**：
/// 放大是渲染层（`BoxFit`）的事，在这里放大只会多占内存。
///
/// 高度按比例取整，下限 1（极端长条图不会被算成 0 行）。
fn fit_width(width: u32, height: u32, target_width: Option<u32>) -> (u32, u32) {
    let Some(target) = target_width.filter(|value| *value > 0) else {
        return (width, height);
    };
    if target >= width || width == 0 {
        return (width, height);
    }
    let scaled = (height as u64 * target as u64 / width as u64).max(1) as u32;
    (target, scaled)
}

/// 解码 + 按目标宽度降采样 + 转 RGBA8。
///
/// # 为什么要有 `target_width`
///
/// 这一条不是「优化」，是**这条显示路径（Rust 解码 → 过桥 → `decodeImageFromPixels`）
/// 能不能用**的问题。实测（`bin/scale_probe.rs`，5464×8192 的 AVIF）：
///
/// | 档位 | dav1d 解码 | 装箱 | 缩放 | Rust 侧合计 | 位图 |
/// |---|---|---|---|---|---|
/// | 全尺寸 | 248.9 ms | 18.0 ms | 0 | **266.9 ms** | 170.8 MB |
/// | thumbnail → 1440 | 248.9 ms | 1.3 ms | 76.6 ms | **326.7 ms** | 11.9 MB |
/// | thumbnail → 768 | 248.9 ms | 0.4 ms | 55.6 ms | **304.8 ms** | 3.4 MB |
///
/// 两个反直觉的结论，都别再重新发现一遍：
///
/// 1. **dav1d 只占 17%。** Rust 侧全尺寸只要 267 ms，而 App 里同一页量到
///    1526 ms —— 差的 1260 ms 全部花在「170 MB 过桥 + 交给
///    `ui.decodeImageFromPixels`」，与解码无关。所以**砍像素量砍的是那 1260 ms**，
///    位图从 170.8 MB 落到 3.4 MB 时，那一段跟着落到约 1/50。
/// 2. **降采样本身比「多搬那点像素」便宜得多。** 缩到 768 只多花 55.6 ms，
///    却省掉约 1200 ms 的搬运。方向是明确的。
///
/// # 但 dav1d 那一段缩不掉
///
/// AVIF 没有可直接使用的 DCT 缩放档（与 JPEG 的 1/8–1/1 不同），
/// 要缩放就必须先解出全尺寸。这 249 ms 是这条路径的**固定成本**，
/// 只能靠预取（提前解）或 Phase 1 的 GPU 侧接管来藏起来。
///
/// ## 为什么是 `DynamicImage::thumbnail_exact` 而不是 `imageops::thumbnail`
///
/// 后者是**泛型**函数，实例化发生在调用方 crate 里 —— 也就是本 crate，
/// 于是它吃 `[profile.dev] opt-level = 1`（见 `rust/Cargo.toml`）。
/// `DynamicImage::thumbnail_exact` 按具体像素类型在 `image` crate 内部展开，
/// 可以靠 `[profile.dev.package.image]` 单独提优化 —— 热重载构建是日常，
/// 而这条路径就在翻页关键路径上。release 构建下两者本来就是 opt-level 3，无差别。
///
/// 滤波器选 box 平均（`thumbnail` 家族）而不是 `FilterType::Triangle`：
/// release 实测同一档位 76.6 vs 180.0 ms，3× 以上降采样倍数下两者肉眼无差。
pub fn is_jpeg(bytes: &[u8]) -> bool {
    bytes.len() >= 3 && bytes[0] == 0xFF && bytes[1] == 0xD8 && bytes[2] == 0xFF
}

/// 快速探测 JPEG 的颜色分量数（SOF0/SOF1/SOF2 标记），用于识别原生 1 通道灰阶漫画页。
fn jpeg_is_grayscale(bytes: &[u8]) -> bool {
    if !is_jpeg(bytes) {
        return false;
    }
    let mut i = 2usize;
    while i + 4 <= bytes.len() {
        if bytes[i] != 0xFF {
            break;
        }
        while i < bytes.len() && bytes[i] == 0xFF {
            i += 1;
        }
        if i >= bytes.len() {
            break;
        }
        let marker = bytes[i];
        i += 1;
        // SOS / EOI 之后进入熵编码数据，停止扫描
        if marker == 0xDA || marker == 0xD9 {
            break;
        }
        // 独立无长度标记（RST0..7, TEM）
        if (0xD0..=0xD7).contains(&marker) || marker == 0x01 {
            continue;
        }
        if i + 2 > bytes.len() {
            break;
        }
        let seg_len = u16::from_be_bytes([bytes[i], bytes[i + 1]]) as usize;
        if seg_len < 2 || i + seg_len > bytes.len() {
            break;
        }
        // SOF0(C0), SOF1(C1), SOF2(C2), SOF3(C3), SOF5..7, SOF9..11, SOF13..15
        if matches!(marker, 0xC0..=0xC3 | 0xC5..=0xC7 | 0xC9..=0xCB | 0xCD..=0xCF) {
            // seg_len(2) + precision(1) + height(2) + width(2) + components(1) -> index i + 7
            return seg_len >= 8 && bytes[i + 7] == 1;
        }
        i += seg_len;
    }
    false
}

fn try_decode_jpeg_luma8(bytes: &[u8]) -> Result<PagePixels> {
    use std::io::Cursor;
    use zune_core::colorspace::ColorSpace;
    use zune_core::options::DecoderOptions;
    use zune_jpeg::JpegDecoder;

    let options = DecoderOptions::default().jpeg_set_out_colorspace(ColorSpace::Luma);
    let mut decoder = JpegDecoder::new_with_options(Cursor::new(bytes), options);
    let luma = decoder
        .decode()
        .map_err(|e| anyhow!("zune-jpeg 灰阶解码失败: {e:?}"))?;
    let (width, height) = decoder
        .dimensions()
        .ok_or_else(|| anyhow!("无法获取 JPEG 尺寸信息"))?;
    let (width, height, luma) = if crate::exif_orientation::read_exif_orientation_from_bytes(bytes)
        == 1
    {
        (width as u32, height as u32, luma)
    } else {
        let image = image::GrayImage::from_raw(width as u32, height as u32, luma)
            .ok_or_else(|| anyhow!("JPEG Luma8 缓冲尺寸不一致"))?;
        let image = crate::exif_orientation::orient_still(DynamicImage::ImageLuma8(image), bytes)
            .into_luma8();
        (image.width(), image.height(), image.into_raw())
    };
    Ok(PagePixels {
        width,
        height,
        source_width: width,
        source_height: height,
        rgba: luma,
    })
}

fn try_decode_jpeg_rgba(bytes: &[u8]) -> Result<PagePixels> {
    use std::io::Cursor;
    use zune_core::colorspace::ColorSpace;
    use zune_core::options::DecoderOptions;
    use zune_jpeg::JpegDecoder;

    let options = DecoderOptions::default().jpeg_set_out_colorspace(ColorSpace::RGBA);
    let mut decoder = JpegDecoder::new_with_options(Cursor::new(bytes), options);
    let rgba = decoder
        .decode()
        .map_err(|e| anyhow!("zune-jpeg 解码失败: {e:?}"))?;
    let (width, height) = decoder
        .dimensions()
        .ok_or_else(|| anyhow!("无法获取 JPEG 尺寸信息"))?;
    let (width, height, rgba) = if crate::exif_orientation::read_exif_orientation_from_bytes(bytes)
        == 1
    {
        (width as u32, height as u32, rgba)
    } else {
        let image = image::RgbaImage::from_raw(width as u32, height as u32, rgba)
            .ok_or_else(|| anyhow!("JPEG RGBA 缓冲尺寸不一致"))?;
        let image = crate::exif_orientation::orient_still(DynamicImage::ImageRgba8(image), bytes)
            .to_rgba8();
        (image.width(), image.height(), image.into_raw())
    };
    Ok(PagePixels {
        width,
        height,
        source_width: width,
        source_height: height,
        rgba,
    })
}

pub fn decode_rgba_scaled(bytes: &[u8], target_width: Option<u32>) -> Result<PagePixels> {
    // 快速直通：全尺寸原图原解时若为 JPEG，直接通过 zune-jpeg 解出 RGBA，
    // 避免 DynamicImage RGB -> to_rgba8 的二次堆内存分配和逐像素复制
    if target_width.is_none() && is_jpeg(bytes) {
        if let Ok(pixels) = try_decode_jpeg_rgba(bytes) {
            return Ok(pixels);
        }
    }

    let image = decode(bytes)?;
    let (source_width, source_height) = (image.width(), image.height());
    let (target_w, target_h) = fit_width(source_width, source_height, target_width);
    let image = if (target_w, target_h) != (source_width, source_height) {
        image.thumbnail_exact(target_w, target_h)
    } else {
        image
    };

    // Consume a native RGBA decode without copying the whole page.
    let rgba = image.into_rgba8();
    let (width, height) = rgba.dimensions();
    Ok(PagePixels {
        width,
        height,
        source_width,
        source_height,
        rgba: rgba.into_raw(),
    })
}

/// 解码并保留原生通道布局（全尺寸无损）：
/// - 原生 8-bit 灰阶漫画页保留为 1 通道 Luma8（`R8Unorm`，RAM/VRAM/上传带宽直降 75%）；
/// - 彩色或带透明通道页输出 4 通道 RGBA8。
pub fn decode_native(bytes: &[u8]) -> Result<PagePixels> {
    native_with_preview(bytes, None)
}

pub(crate) fn native_with_preview(
    bytes: &[u8],
    _preview: Option<&mut dyn FnMut(&PagePixels)>,
) -> Result<PagePixels> {
    if is_jpeg(bytes) {
        if jpeg_is_grayscale(bytes) {
            if let Ok(pixels) = try_decode_jpeg_luma8(bytes) {
                return Ok(pixels);
            }
        } else if let Ok(pixels) = try_decode_jpeg_rgba(bytes) {
            return Ok(pixels);
        }
    }

    #[cfg(feature = "jxl-rs-mt")]
    let image = if crate::jxl_backend::sniff_jxl(bytes) {
        let decoded = crate::jxl_backend::decode_threaded(bytes, true, _preview)?;
        crate::exif_orientation::orient_still(decoded, bytes)
    } else {
        decode(bytes)?
    };
    #[cfg(not(feature = "jxl-rs-mt"))]
    let image = decode(bytes)?;
    let (source_width, source_height) = (image.width(), image.height());
    if let DynamicImage::ImageLuma8(gray) = image {
        let (width, height) = gray.dimensions();
        return Ok(PagePixels {
            width,
            height,
            source_width,
            source_height,
            rgba: gray.into_raw(),
        });
    }
    let rgba = image.into_rgba8();
    let (width, height) = rgba.dimensions();
    Ok(PagePixels {
        width,
        height,
        source_width,
        source_height,
        rgba: rgba.into_raw(),
    })
}

/// 解码并转成 RGBA8（原尺寸）。
///
/// 需要控制像素量时用 [`decode_rgba_scaled`] —— 理由见那里的说明，
/// 「先解全尺寸再交给上层缩」在这条显示路径上是不可接受的。
pub fn decode_rgba(bytes: &[u8]) -> Result<PagePixels> {
    decode_rgba_scaled(bytes, None)
}

/// 便宜地读尺寸而不做完整解码（列表/布局阶段用）。
///
/// JXL 魔数命中时走 [`crate::jxl_backend`] 的探尺寸（`jxl-rs-mt` 下只读头，
/// 不解像素）；`image` 的 `with_guessed_format` 不认识 JXL，不分流必报
/// 「无法从内容判断图片格式」。
pub fn probe_size(bytes: &[u8]) -> Result<(u32, u32)> {
    #[cfg(any(feature = "jxl-rs-mt", feature = "jxl-rs-1t", feature = "jxl-oxide"))]
    if crate::jxl_backend::sniff_jxl(bytes) {
        return crate::jxl_backend::probe_size_dispatch(bytes)
            .map(|(w, h)| crate::exif_orientation::oriented_dimensions(w, h, bytes));
    }
    let reader = image::ImageReader::new(std::io::Cursor::new(bytes))
        .with_guessed_format()
        .context("无法从内容判断图片格式")?;
    reader
        .into_dimensions()
        .map(|(w, h)| crate::exif_orientation::oriented_dimensions(w, h, bytes))
        .context("读取图片尺寸失败")
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn oriented_jpeg_fast_path_scaled_path_and_probe_agree() {
        for orientation in 1..=8 {
            let bytes = crate::exif_orientation::jpeg_with_orientation(orientation);
            let expected = if orientation >= 5 { (2, 3) } else { (3, 2) };
            let full = decode_rgba(&bytes).unwrap();
            let normal = decode_rgba_scaled(&bytes, Some(0)).unwrap();
            assert_eq!((full.width, full.height), expected);
            assert_eq!((normal.width, normal.height), expected);
            assert_eq!(
                full.rgba, normal.rgba,
                "JPEG fast path orientation={orientation}"
            );
            assert_eq!(probe_size(&bytes).unwrap(), expected);
            let scaled = decode_rgba_scaled(&bytes, Some(1)).unwrap();
            assert_eq!((scaled.source_width, scaled.source_height), expected);
            assert_eq!(scaled.width, 1);
        }
    }

    /// 现造一张 PNG，避免依赖仓库里的二进制样本。
    fn png_bytes(width: u32, height: u32, rgba: [u8; 4]) -> Vec<u8> {
        let mut buffer = image::RgbaImage::new(width, height);
        for pixel in buffer.pixels_mut() {
            *pixel = image::Rgba(rgba);
        }
        let mut out = std::io::Cursor::new(Vec::new());
        image::DynamicImage::ImageRgba8(buffer)
            .write_to(&mut out, image::ImageFormat::Png)
            .expect("encode png");
        out.into_inner()
    }

    #[test]
    fn decodes_to_rgba_with_expected_dimensions() {
        let bytes = png_bytes(7, 3, [10, 20, 30, 255]);
        let page = decode_rgba(&bytes).unwrap();
        assert_eq!((page.width, page.height), (7, 3));
        // 原尺寸与解出尺寸分开报：不降采样时两者相等、省下的比例为 0。
        assert_eq!((page.source_width, page.source_height), (7, 3));
        assert_eq!(page.pixel_saving(), 0.0);
        assert_eq!(page.byte_len(), 7 * 3 * 4);
        assert_eq!(&page.rgba[..4], &[10, 20, 30, 255]);
    }

    #[test]
    fn probe_size_agrees_with_full_decode() {
        let bytes = png_bytes(5, 9, [0, 0, 0, 255]);
        assert_eq!(probe_size(&bytes).unwrap(), (5, 9));
    }

    /// 降采样的四件必须成立的事：按宽度缩、高度按比例、**不放大**、`None`/`0` 视为原尺寸。
    ///
    /// 「不放大」单独断言，是因为它很容易被写成 `target >= width` 时也走缩放路径 ——
    /// 那会在 `BoxFit` 已经负责放大的前提下白花内存。
    #[test]
    fn target_width_scales_down_and_never_upscales() {
        let bytes = png_bytes(64, 32, [1, 2, 3, 255]);

        let half = decode_rgba_scaled(&bytes, Some(32)).unwrap();
        assert_eq!((half.width, half.height), (32, 16));
        assert_eq!(half.byte_len(), 32 * 16 * 4);
        // 原始尺寸始终是解码器的输出，不因为降采样而改变。
        assert_eq!((half.source_width, half.source_height), (64, 32));
        assert!((half.pixel_saving() - 0.75).abs() < 1e-9);

        // 非整除也要给出确定结果（不是四舍五入，是向下取整，下限 1）。
        let odd = decode_rgba_scaled(&bytes, Some(20)).unwrap();
        assert_eq!((odd.width, odd.height), (20, 10));

        let bigger = decode_rgba_scaled(&bytes, Some(1024)).unwrap();
        assert_eq!((bigger.width, bigger.height), (64, 32));

        assert_eq!(decode_rgba_scaled(&bytes, None).unwrap().width, 64);
        assert_eq!(decode_rgba_scaled(&bytes, Some(0)).unwrap().width, 64);
    }

    #[test]
    fn empty_and_garbage_input_report_clear_errors() {
        assert!(decode(&[]).is_err());
        assert!(decode(b"not an image at all").is_err());
    }

    #[test]
    fn decode_native_preserves_luma8_for_grayscale_png_and_jpeg() {
        let mut gray = image::GrayImage::new(16, 12);
        for (x, y, pixel) in gray.enumerate_pixels_mut() {
            *pixel = image::Luma([((x * 13 + y * 29) % 256) as u8]);
        }
        let dyn_gray = image::DynamicImage::ImageLuma8(gray);

        // 灰阶 PNG
        let mut png_out = std::io::Cursor::new(Vec::new());
        dyn_gray
            .write_to(&mut png_out, image::ImageFormat::Png)
            .expect("encode gray png");
        let png_bytes = png_out.into_inner();
        let native_png = decode_native(&png_bytes).unwrap();
        let rgba_png = decode_rgba(&png_bytes).unwrap();
        assert!(native_png.is_luma8());
        assert_eq!(native_png.bytes_per_pixel(), 1);
        assert_eq!(native_png.byte_len(), 16 * 12);
        for (i, &luma) in native_png.rgba.iter().enumerate() {
            assert_eq!(&rgba_png.rgba[i * 4..i * 4 + 4], &[luma, luma, luma, 255]);
        }

        // 灰阶 JPEG（走 SOF 探测 + zune-jpeg Luma 直通）
        let mut jpg_out = std::io::Cursor::new(Vec::new());
        dyn_gray
            .write_to(&mut jpg_out, image::ImageFormat::Jpeg)
            .expect("encode gray jpeg");
        let jpg_bytes = jpg_out.into_inner();
        assert!(jpeg_is_grayscale(&jpg_bytes));
        let native_jpg = decode_native(&jpg_bytes).unwrap();
        let rgba_jpg = decode_rgba(&jpg_bytes).unwrap();
        assert!(native_jpg.is_luma8());
        assert_eq!(native_jpg.bytes_per_pixel(), 1);
        assert_eq!(native_jpg.byte_len(), 16 * 12);
        for (i, &luma) in native_jpg.rgba.iter().enumerate() {
            assert_eq!(rgba_jpg.rgba[i * 4], luma);
            assert_eq!(rgba_jpg.rgba[i * 4 + 1], luma);
            assert_eq!(rgba_jpg.rgba[i * 4 + 2], luma);
            assert_eq!(rgba_jpg.rgba[i * 4 + 3], 255);
        }
    }

    #[test]
    fn decode_native_returns_rgba_for_color_png_and_jpeg() {
        let bytes = png_bytes(10, 8, [12, 134, 245, 255]);
        let native_png = decode_native(&bytes).unwrap();
        assert!(!native_png.is_luma8());
        assert_eq!(native_png.bytes_per_pixel(), 4);
        assert_eq!(native_png.byte_len(), 10 * 8 * 4);

        let mut rgb = image::RgbImage::new(16, 12);
        for (x, y, pixel) in rgb.enumerate_pixels_mut() {
            *pixel = image::Rgb([(x * 15) as u8, (y * 20) as u8, 200]);
        }
        let mut jpg_out = std::io::Cursor::new(Vec::new());
        image::DynamicImage::ImageRgb8(rgb)
            .write_to(&mut jpg_out, image::ImageFormat::Jpeg)
            .expect("encode color jpeg");
        let jpg_bytes = jpg_out.into_inner();
        assert!(!jpeg_is_grayscale(&jpg_bytes));
        let native_jpg = decode_native(&jpg_bytes).unwrap();
        assert!(!native_jpg.is_luma8());
        assert_eq!(native_jpg.bytes_per_pixel(), 4);
        assert_eq!(native_jpg.byte_len(), 16 * 12 * 4);
    }
}
