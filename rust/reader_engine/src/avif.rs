//! Static 8-bit AVIF viewport path. Same dav1d settings and Q13 coefficients
//! as wulfperl/src/avif_native.rs. Downsample before expanding to RGBA.
use crate::{BasePixels, PagePixels, Timings, ViewState, raster::Plan};
use anyhow::{Result, ensure};
use dav1d::{
    Decoder, PixelLayout,
    PlanarImageComponent::{U, V, Y},
    Settings,
    pixel::{MatrixCoefficients as M, YUVRange},
};
use fast_image_resize::{
    FilterType, PixelType, ResizeAlg, ResizeOptions, Resizer,
    images::{Image, ImageRef},
};
use rayon::prelude::*;
use std::{
    sync::atomic::{AtomicBool, Ordering},
    time::Instant,
};

/// Retain decoder-native planes, never an expanded second RGBA original.
pub(crate) struct Planes(pub dav1d::Picture);

impl Planes {
    pub fn bytes(&self) -> usize {
        [Y, U, V]
            .into_iter()
            .map(|c| self.0.plane(c).as_ref().len())
            .sum()
    }
}

pub(crate) fn decode(
    mut bytes: &[u8],
    max_pixels: u32,
    stop: &AtomicBool,
) -> Result<Option<Planes>> {
    if bytes.get(4..12) != Some(b"ftypavif")
        || wulfperl::exif_orientation::read_exif_orientation_from_bytes(bytes) != 1
        || bytes
            .windows(4)
            .take(4096)
            .any(|v| matches!(v, b"Exif" | b"irot" | b"imir"))
    {
        return Ok(None);
    }
    let ctx = mp4parse::read_avif(&mut bytes, mp4parse::ParseStrictness::Normal)?;
    if ctx.sequence.is_some()
        || ctx.alpha_item_is_present()
        || !matches!(ctx.primary_item_bits_per_channel(), Some(Ok([8, 8, 8])))
    {
        return Ok(None);
    }
    let Some(data) = ctx.primary_item_coded_data().filter(|d| !d.is_empty()) else {
        return Ok(None);
    };
    let mut settings = Settings::default();
    settings
        .set_n_threads(std::thread::available_parallelism().map_or(2, |n| n.get().min(16) as u32));
    settings.set_max_frame_delay(1);
    settings.set_frame_size_limit(max_pixels);
    let mut decoder = Decoder::with_settings(&settings)?;
    match decoder.send_data(data.to_vec(), None, None, None) {
        Ok(()) | Err(dav1d::Error::Again) => (),
        Err(e) => return Err(e.into()),
    }
    let pic = match decoder.get_picture() {
        Err(dav1d::Error::Again) => {
            match decoder.send_pending_data() {
                Ok(()) | Err(dav1d::Error::Again) => (),
                Err(e) => return Err(e.into()),
            }
            decoder.get_picture()?
        }
        r => r?,
    };
    drop(decoder);
    drop(ctx);
    ensure!(!stop.load(Ordering::Relaxed), "cancelled");
    if pic.bit_depth() != 8 || pic.pixel_layout() == PixelLayout::I400 {
        return Ok(None);
    }
    Ok(Some(Planes(pic)))
}

pub(crate) fn preview(
    bytes: &[u8],
    view: ViewState,
    limit: u32,
    tile_edge: Option<u32>,
    stop: &AtomicBool,
    t: &mut Timings,
    prepared: Option<Planes>,
) -> Result<Option<BasePixels>> {
    if view.is_original() && tile_edge.is_none() {
        return Ok(None);
    }
    let start = Instant::now();
    let pic = match prepared {
        Some(planes) => planes.0,
        None => match decode(bytes, 128_000_000, stop)? {
            Some(planes) => planes.0,
            None => return Ok(None),
        },
    };
    let (w, h) = (pic.width(), pic.height());
    let (sx, sy) = match pic.pixel_layout() {
        PixelLayout::I444 => (1, 1),
        PixelLayout::I420 => (2, 2),
        PixelLayout::I422 => (2, 1),
        _ => return Ok(None),
    };
    let (kr, kb): (f32, f32) = match pic.matrix_coefficients() {
        M::BT709 | M::Unspecified => (0.2126, 0.0722),
        M::BT470BG => (0.299, 0.114),
        M::BT2020NonConstantLuminance => (0.2627, 0.0593),
        M::BT470M => (0.222, 0.0713),
        M::ST170M | M::ST240M => (0.087, 0.212),
        _ => return Ok(None),
    };
    let plan = Plan::new(view, (w, h), limit);
    let (width, height) = if tile_edge.is_none() && plan.detail.is_some() {
        (w, h)
    } else {
        plan.base
    };
    let (offset, luma, uv) = match pic.color_range() {
        YUVRange::Full => (0, 8192, 1f32),
        YUVRange::Limited => (16, (8192. * 255. / 219.) as i32, 255. / 224.),
    };
    let scale = |x: f32| (x * uv * 8192.) as i32;
    let kg = 1. - kr - kb;
    let (red, blue, gr, gb) = (
        scale(2. * (1. - kr)),
        scale(2. * (1. - kb)),
        scale(2. * (1. - kr) * kr / kg),
        scale(2. * (1. - kb) * kb / kg),
    );
    t.decode_us = start.elapsed().as_micros() as u64;
    let resize = Instant::now();
    // Keep native planes borrowed at full size, including odd 4:2:0 edges.
    let (dx, dy) = if (width, height) == (w, h) {
        (sx, sy)
    } else {
        (1, 1)
    };
    // A full-size convolution scratch buffer per plane can dwarf the
    // displayed image. Reuse one across all three passes.
    let mut resizer = Resizer::new();
    let mut plane = |component, subx, suby, tx, ty| -> Result<Option<Vec<u8>>> {
        if (width, height) == (w, h) {
            return Ok(None);
        }
        let p = pic.plane(component);
        let (stride, rows) = pic.plane_data_geometry(component);
        let src = ImageRef::new(stride, rows, p.as_ref(), PixelType::U8)?;
        let mut dst = Image::new(width.div_ceil(tx), height.div_ceil(ty), PixelType::U8);
        let opts = ResizeOptions::new()
            .crop(0., 0., w.div_ceil(subx) as f64, h.div_ceil(suby) as f64)
            .resize_alg(ResizeAlg::Convolution(FilterType::Bilinear));
        ensure!(!stop.load(Ordering::Relaxed), "cancelled");
        resizer.resize(&src, &mut dst, &opts)?;
        Ok(Some(dst.into_vec()))
    };
    let (y, u, v) = (
        plane(Y, 1, 1, 1, 1)?,
        plane(U, sx, sy, dx, dy)?,
        plane(V, sx, sy, dx, dy)?,
    );
    drop(resizer);
    let [py, pu, pv] = [Y, U, V].map(|c| pic.plane(c));
    let (y, u, v) = (
        y.as_deref().unwrap_or(py.as_ref()),
        u.as_deref().unwrap_or(pu.as_ref()),
        v.as_deref().unwrap_or(pv.as_ref()),
    );
    let [ys, us, vs] = [Y, U, V].map(|c| {
        if (width, height) == (w, h) {
            pic.stride(c) as usize
        } else {
            width as usize
        }
    });
    let fill = |j: usize, left: usize, row: &mut [u8], bgra: bool| -> Result<()> {
        ensure!(!stop.load(Ordering::Relaxed), "cancelled");
        let pixels = row.as_chunks_mut::<4>().0;
        let cols = pixels.len();
        let luma_row = &y[j * ys + left..][..cols];
        let uv_row = j / dy as usize;
        let cb_row = &u[uv_row * us..];
        let cr_row = &v[uv_row * vs..];
        let convert = |value: u8, b: u8, r: u8| {
            let l = (value as i32 - offset) * luma + 4096;
            let (cb, cr) = (b as i32 - 128, r as i32 - 128);
            let channel = |v: i32| (v >> 13).clamp(0, 255) as u8;
            let r = channel(l + red * cr);
            let g = channel(l - gr * cr - gb * cb);
            let b = channel(l + blue * cb);
            if bgra { [b, g, r, 255] } else { [r, g, b, 255] }
        };
        // 4:4:4 and fitted planes are contiguous. Keep stride arithmetic
        // and chroma subsampling out of the common inner loop.
        if dx == 1 {
            let cb = &cb_row[left..][..cols];
            let cr = &cr_row[left..][..cols];
            for i in 0..cols {
                pixels[i] = convert(luma_row[i], cb[i], cr[i]);
            }
        } else {
            for (i, p) in pixels.iter_mut().enumerate() {
                let c = (left + i) / 2;
                *p = convert(luma_row[i], cb_row[c], cr_row[c]);
            }
        }
        Ok(())
    };
    if let Some(edge) = tile_edge.filter(|_| view.is_original()) {
        // Write directly from the borrowed planes. No contiguous RGBA
        // allocation coexists with the caller's full set of BGRA tiles.
        let cols = w.div_ceil(edge);
        let tiles = (0..cols * h.div_ceil(edge))
            .into_par_iter()
            .map(|index| -> Result<Vec<u8>> {
                let (x, y) = (index % cols * edge, index / cols * edge);
                let pitch = (w - x).min(edge) as usize * 4;
                let mut tile = vec![0; pitch * (h - y).min(edge) as usize];
                for (line, row) in tile.chunks_exact_mut(pitch).enumerate() {
                    fill(y as usize + line, x as usize, row, true)?;
                }
                Ok(tile)
            })
            .collect::<Result<Vec<_>>>()?;
        t.decode_us = start.elapsed().as_micros() as u64;
        return Ok(Some(BasePixels::BgraTiles {
            width: w,
            height: h,
            edge,
            tiles,
        }));
    }
    let mut rgba = vec![0; width as usize * height as usize * 4];
    rgba.par_chunks_exact_mut(width as usize * 4)
        .enumerate()
        .try_for_each(|(j, row)| fill(j, 0, row, false))?;
    t.resize_us = resize.elapsed().as_micros() as u64;
    Ok(Some(BasePixels::Rgba(PagePixels {
        width,
        height,
        source_width: w,
        source_height: h,
        rgba,
    })))
}

#[test]
fn odd_tiles_match_native_rgba_with_subsampled_chroma() {
    for name in [
        "420-limited-1.avif",
        "422-full-5.avif",
        "444-full-1.avif",
        "alpha.avif",
        "depth10.avif",
    ] {
        let path = std::path::Path::new(env!("CARGO_MANIFEST_DIR"))
            .join("../wulfperl/tests/data/avif")
            .join(name);
        let bytes = std::fs::read(path).unwrap();
        let page = preview(
            &bytes,
            ViewState::new(0, 8, 10),
            8192,
            Some(7),
            &AtomicBool::new(false),
            &mut Timings::default(),
            None,
        )
        .unwrap();
        if matches!(name, "alpha.avif" | "depth10.avif") {
            assert!(page.is_none());
            continue;
        }
        let Some(BasePixels::BgraTiles {
            width,
            height,
            edge,
            tiles,
        }) = page
        else {
            panic!("{name}")
        };
        let expected = wulfperl::decode_rgba(&bytes).unwrap();
        assert_eq!((width, height), (expected.width, expected.height));
        let cols = width.div_ceil(edge);
        assert_eq!(tiles.len(), (cols * height.div_ceil(edge)) as usize);
        for (i, bytes) in tiles.iter().enumerate() {
            let (x, y) = (i as u32 % cols * edge, i as u32 / cols * edge);
            let pitch = (width - x).min(edge);
            assert_eq!(bytes.len(), (pitch * (height - y).min(edge) * 4) as usize);
            for (offset, pixel) in bytes.chunks_exact(4).enumerate() {
                let offset = offset as u32;
                let start = (((y + offset / pitch) * width + x + offset % pitch) * 4) as usize;
                let src = &expected.rgba[start..start + 4];
                assert_eq!(pixel, [src[2], src[1], src[0], src[3]], "{name}");
            }
        }
    }
}
