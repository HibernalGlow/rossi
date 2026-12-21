//! 不透明 8 位静态 AVIF。沿用 image 的容器和 AV1 解码器，按行并行转为 RGBA。
//! 特殊布局交回 image。保持色度采样、取整和范围一致，不跳过任何 AV1 滤镜。
use crate::decode_pool::pool;
use anyhow::{Result, ensure};
use dav1d::{
    Decoder, PixelLayout,
    PlanarImageComponent::{U, V, Y},
    Settings,
    pixel::{MatrixCoefficients, YUVRange},
};
use image::{DynamicImage, RgbaImage};
use rayon::prelude::*;

pub(super) fn decode(mut bytes: &[u8]) -> Result<Option<DynamicImage>> {
    let ctx = mp4parse::read_avif(&mut bytes, mp4parse::ParseStrictness::Normal)?;
    if ctx.sequence.is_some()
        || ctx.alpha_item_is_present()
        || !matches!(ctx.primary_item_bits_per_channel(), Some(Ok([8, 8, 8])))
    {
        return Ok(None);
    }
    let Some(data) = ctx.primary_item_coded_data().filter(|s| !s.is_empty()) else {
        return Ok(None);
    };
    let mut settings = Settings::default();
    // 单帧不等待后续帧。AV1 和转色分阶段执行，macOS 上与 JXL 使用同一线程上限。
    settings.set_max_frame_delay(1);
    #[cfg(target_os = "macos")]
    settings.set_n_threads(pool().current_num_threads() as u32);
    let mut decoder = Decoder::with_settings(&settings)?;
    match decoder.send_data(data.to_vec(), None, None, None) {
        Ok(()) | Err(dav1d::Error::Again) => {}
        Err(e) => return Err(e.into()),
    }
    // 一次完整的静图输入，允许排空缓存，截断时不能无限重试。
    let picture = match decoder.get_picture() {
        Err(dav1d::Error::Again) => {
            match decoder.send_pending_data() {
                Ok(()) | Err(dav1d::Error::Again) => {}
                Err(e) => return Err(e.into()),
            }
            decoder.get_picture()?
        }
        result => result?,
    };
    drop(decoder);
    drop(ctx);
    let (w, h) = (picture.width(), picture.height());
    let pixels = u64::from(w) * u64::from(h);
    ensure!(pixels > 0, "invalid AVIF dimensions");
    if picture.bit_depth() != 8 {
        return Ok(None);
    }
    image::Limits::default().reserve_buffer(w, h, image::ColorType::Rgba8)?;
    let Some(coeff) = Transform::new(picture.matrix_coefficients(), picture.color_range()) else {
        return Ok(None);
    };
    let (sx, sy) = match picture.pixel_layout() {
        PixelLayout::I444 => (1, 1),
        PixelLayout::I422 => (2, 1),
        PixelLayout::I420 => (2, 2),
        PixelLayout::I400 => return Ok(None),
    };
    let (width, height) = (w as usize, h as usize);
    let (cw, ch) = (width.div_ceil(sx), height.div_ceil(sy));
    let [y, u, v] = [Y, U, V].map(|c| picture.plane(c));
    let [ys, us, vs] = [Y, U, V].map(|c| picture.stride(c) as usize);
    let (y, u, v) = (y.as_ref(), u.as_ref(), v.as_ref());
    for (plane, stride, cols, rows) in [(y, ys, width, height), (u, us, cw, ch), (v, vs, cw, ch)] {
        ensure!(
            stride >= cols && plane.len() / stride >= rows,
            "invalid AVIF plane"
        );
    }
    let mut output = RgbaImage::new(w, h);
    let pitch = width * 4;
    let write_row = |(row, dst): (usize, &mut [u8])| {
        let uv_row = row / sy;
        let luma = &y[row * ys..][..width];
        let cb = &u[uv_row * us..][..cw];
        let cr = &v[uv_row * vs..][..cw];
        let rgba = dst.as_chunks_mut::<4>().0;
        if sx == 1 {
            for (((pixel, &l), &b), &r) in rgba.iter_mut().zip(luma).zip(cb).zip(cr) {
                *pixel = coeff.convert(l, b, r);
            }
        } else {
            for (x, (pixel, &l)) in rgba.iter_mut().zip(luma).enumerate() {
                *pixel = coeff.convert(l, cb[x / 2], cr[x / 2]);
            }
        }
    };
    if pixels < 512 * 1024 {
        output
            .as_mut()
            .chunks_exact_mut(pitch)
            .enumerate()
            .for_each(write_row);
    } else {
        pool().install(|| {
            output
                .as_mut()
                .par_chunks_exact_mut(pitch)
                .enumerate()
                .for_each(write_row)
        });
    }
    Ok(Some(DynamicImage::ImageRgba8(output)))
}

// image 0.25.10 的 Q13 定点语义。系数截断，输出通道四舍五入后饱和。
struct Transform {
    offset: i32,
    luma: i32,
    red: i32,
    blue: i32,
    green_cr: i32,
    green_cb: i32,
}

impl Transform {
    fn new(matrix: MatrixCoefficients, range: YUVRange) -> Option<Self> {
        use MatrixCoefficients::*;
        let (kr, kb): (f32, f32) = match matrix {
            BT709 | Unspecified => (0.2126, 0.0722),
            BT470BG => (0.299, 0.114),
            BT2020NonConstantLuminance => (0.2627, 0.0593),
            BT470M => (0.222, 0.0713),
            ST170M | ST240M => (0.087, 0.212),
            _ => return None,
        };
        let (offset, y, uv) = match range {
            YUVRange::Full => (0, 1.0_f32, 1.0_f32),
            YUVRange::Limited => (16, 255.0 / 219.0, 255.0 / 224.0),
        };
        let kg = 1.0 - kr - kb;
        let scale = |v: f32| (v * uv * 8192.0) as i32;
        Some(Self {
            offset,
            luma: (y * 8192.0) as i32,
            red: scale(2.0 * (1.0 - kr)),
            blue: scale(2.0 * (1.0 - kb)),
            green_cr: scale(2.0 * ((1.0 - kr) * kr / kg)),
            green_cb: scale(2.0 * ((1.0 - kb) * kb / kg)),
        })
    }

    #[inline(always)]
    fn convert(&self, l: u8, b: u8, r: u8) -> [u8; 4] {
        let y = (i32::from(l) - self.offset) * self.luma + 4096;
        let cb = i32::from(b) - 128;
        let cr = i32::from(r) - 128;
        let channel = |v: i32| (v >> 13).clamp(0, 255) as u8;
        [
            channel(y + self.red * cr),
            channel(y - self.green_cr * cr - self.green_cb * cb),
            channel(y + self.blue * cb),
            255,
        ]
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    // 19×35 合成渐变，奇数边长同时覆盖末行、末列和 dav1d 的行填充。
    const YUV420: &[u8] = include_bytes!("../tests/data/avif/420-limited-1.avif");
    const YUV422: &[u8] = include_bytes!("../tests/data/avif/422-full-5.avif");
    const YUV444: &[u8] = include_bytes!("../tests/data/avif/444-full-1.avif");

    #[test]
    fn odd_sizes_match_reference_decoder_byte_for_byte() {
        for bytes in [YUV420, YUV422, YUV444] {
            let expected = image::load_from_memory(bytes).unwrap().into_rgba8();
            let actual = decode(bytes).unwrap().expect("fast path").into_rgba8();
            assert_eq!(actual.dimensions(), (19, 35));
            assert_eq!(actual, expected);
            let native = crate::decode::decode_native(bytes).unwrap();
            assert_eq!(native.rgba, *expected.as_raw());
        }
    }

    #[test]
    fn alpha_and_high_depth_stay_on_reference_decoder() {
        let alpha: &[u8] = include_bytes!("../tests/data/avif/alpha.avif");
        let high: &[u8] = include_bytes!("../tests/data/avif/depth10.avif");
        for bytes in [alpha, high] {
            assert!(decode(bytes).unwrap().is_none());
            let expected = image::load_from_memory(bytes).unwrap().into_rgba8();
            assert_eq!(
                crate::decode::decode_native(bytes).unwrap().rgba,
                *expected.as_raw()
            );
        }
    }

    #[test]
    fn truncated_or_empty_obu_does_not_spin() {
        assert!(decode(&YUV444[..48]).is_err());
        let mut damaged = YUV444.to_vec();
        let offset = damaged.windows(4).position(|s| s == b"mdat").unwrap() + 4;
        damaged[offset..].fill(0);
        assert!(decode(&damaged).is_err());
    }
}
