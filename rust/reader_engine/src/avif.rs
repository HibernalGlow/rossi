//! Static 8-bit AVIF viewport path. Same dav1d settings and Q13 coefficients
//! as wulfperl/src/avif_native.rs. Downsample before expanding to RGBA.
use crate::{PagePixels, Timings, ViewState, raster::Plan};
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

pub(crate) fn preview(
    mut bytes: &[u8],
    view: ViewState,
    limit: u32,
    stop: &AtomicBool,
    t: &mut Timings,
) -> Result<Option<PagePixels>> {
    if view.is_original()
        || bytes.get(4..12) != Some(b"ftypavif")
        || bytes
            .windows(4)
            .take(4096)
            .any(|v| matches!(v, b"Exif" | b"irot" | b"imir"))
    {
        return Ok(None);
    }
    let start = Instant::now();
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
    settings.set_frame_size_limit(128_000_000);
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
    if pic.bit_depth() != 8 {
        return Ok(None);
    }
    let plan = Plan::new(view, (w, h), limit);
    let (width, height) = if plan.detail.is_some() {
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
    let plane = |component, subx, suby, tx, ty| -> Result<Option<Vec<u8>>> {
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
        Resizer::new().resize(&src, &mut dst, &opts)?;
        Ok(Some(dst.into_vec()))
    };
    let (y, (u, v)) = rayon::join(
        || plane(Y, 1, 1, 1, 1),
        || rayon::join(|| plane(U, sx, sy, dx, dy), || plane(V, sx, sy, dx, dy)),
    );
    let (y, u, v) = (y?, u?, v?);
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
    let mut rgba = vec![0; width as usize * height as usize * 4];
    rgba.par_chunks_exact_mut(width as usize * 4)
        .enumerate()
        .try_for_each(|(j, row)| -> Result<()> {
            ensure!(!stop.load(Ordering::Relaxed), "cancelled");
            for (x, p) in row.chunks_exact_mut(4).enumerate() {
                let l = (y[j * ys + x] as i32 - offset) * luma + 4096;
                let cb = u[j / dy as usize * us + x / dx as usize] as i32 - 128;
                let cr = v[j / dy as usize * vs + x / dx as usize] as i32 - 128;
                let channel = |v: i32| (v >> 13).clamp(0, 255) as u8;
                p.copy_from_slice(&[
                    channel(l + red * cr),
                    channel(l - gr * cr - gb * cb),
                    channel(l + blue * cb),
                    255,
                ]);
            }
            Ok(())
        })?;
    t.resize_us = resize.elapsed().as_micros() as u64;
    Ok(Some(PagePixels {
        width,
        height,
        source_width: w,
        source_height: h,
        rgba,
    }))
}
