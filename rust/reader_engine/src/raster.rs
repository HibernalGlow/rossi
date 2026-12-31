//! Rosier resize::{fit,cut,to}, viewer::update_detail and viewer/crisp::enlarge.
use crate::{PagePixels, ViewState};
use anyhow::{Result, ensure};
use fast_image_resize::{
    FilterType, PixelType, ResizeAlg, ResizeOptions, Resizer,
    images::{Image, ImageRef},
};
use std::sync::atomic::{AtomicBool, Ordering};

pub const WHOLE_MAX: u32 = 8192;
pub const MOST: u64 = 64_000_000;
pub const ALL: [f32; 4] = [0., 0., 1., 1.];
type Size = (u32, u32);
pub(crate) struct Plan {
    pub base: Size,
    pub detail: Option<Size>,
    pub crisp: Option<Size>,
}

impl Plan {
    pub fn new(view: ViewState, source: Size, limit: u32) -> Self {
        // The active native image can span many GPU textures. Never bake
        // viewport clipping, a texture limit or sharpening into its pixels.
        if view.is_original() {
            return Self {
                base: source,
                detail: None,
                crisp: None,
            };
        }
        let drawn = view.placement(source, (0., 0.));
        let shown = drawn.width.max(drawn.height);
        let base = if shown <= limit as f32 {
            (
                (drawn.width.ceil() as u32).clamp(1, source.0),
                (drawn.height.ceil() as u32).clamp(1, source.1),
            )
        } else {
            rosier_backend::pixels::fit_size(source.0, source.1, limit)
        };
        let full = source.0.max(source.1);
        let enlarged = shown > full as f32 * 1.05;
        let detail = if (shown > limit as f32 && full > limit) || (view.nearest && enlarged) {
            let [x, y, r, b] = view.visible;
            let dim = |n: f32, src: u32, screen: f32, cap: u32| {
                let len = if view.nearest {
                    screen
                } else {
                    screen.min(src as f32)
                };
                ((len * n).ceil() as u32).clamp(1, cap)
            };
            Some((
                dim(r - x, source.0, drawn.width, view.width),
                dim(b - y, source.1, drawn.height, view.height),
            ))
        } else {
            None
        };
        let size = (
            drawn.width.round().max(1.) as u32,
            drawn.height.round().max(1.) as u32,
        );
        let crisp = (view.crisp
            && enlarged
            && !view.nearest
            && full <= limit
            && size.0 as u64 * size.1 as u64 <= MOST)
            .then_some(size);
        Self {
            base,
            detail,
            crisp,
        }
    }
}

pub(crate) fn valid([x, y, r, b]: [f32; 4]) -> bool {
    0. <= x && x < r && r <= 1. && 0. <= y && y < b && b <= 1.
}

pub fn cut(src: &PagePixels, n: [f32; 4], size: Size, nearest: bool) -> Result<PagePixels> {
    cut_with_stop(src, n, size, nearest, &AtomicBool::new(false))
}

pub(crate) fn cut_with_stop(
    src: &PagePixels,
    n: [f32; 4],
    size: Size,
    nearest: bool,
    stop: &AtomicBool,
) -> Result<PagePixels> {
    let alg = if nearest {
        ResizeAlg::Nearest
    } else {
        ResizeAlg::Convolution(FilterType::Bilinear)
    };
    resize(src, n, size, alg, stop)
}

fn resize(
    src: &PagePixels,
    n: [f32; 4],
    (width, height): Size,
    alg: ResizeAlg,
    stop: &AtomicBool,
) -> Result<PagePixels> {
    ensure!(
        valid(n)
            && width > 0
            && height > 0
            && width as u64 * height as u64 <= WHOLE_MAX as u64 * WHOLE_MAX as u64,
        "bad crop or size"
    );
    let (w, h) = (src.width as f64, src.height as f64);
    let [x, y, r, b] = n.map(f64::from);
    ensure!(!stop.load(Ordering::Relaxed), "cancelled");
    let opts = ResizeOptions::new().resize_alg(alg).use_alpha(false);
    let pixels = ImageRef::new(src.width, src.height, &src.rgba, PixelType::U8x4)?;
    let pitch = width as usize * 4;
    let mut rgba = vec![0; pitch * height as usize];
    let mut resizer = Resizer::new();
    // Keep the source intact across bands so the filter can see both sides
    // of a boundary. Only the destination and temporary buffers are split.
    let rows = if width as u64 * height as u64 > 4_000_000 {
        256
    } else {
        height as usize
    };
    for (index, band) in rgba.chunks_mut(rows * pitch).enumerate() {
        ensure!(!stop.load(Ordering::Relaxed), "cancelled");
        let count = band.len() / pitch;
        let top = index * rows;
        let y0 = (y + (b - y) * top as f64 / height as f64) * h;
        let y1 = ((y + (b - y) * (top + count) as f64 / height as f64) * h).min(h);
        let crop = opts.crop(x * w, y0, (r - x) * w, y1 - y0);
        let mut dst = Image::from_slice_u8(width, count as u32, band, PixelType::U8x4)?;
        resizer.resize(&pixels, &mut dst, &crop)?;
    }
    Ok(PagePixels {
        width,
        height,
        source_width: src.source_width,
        source_height: src.source_height,
        rgba,
    })
}

pub(crate) fn crisp(src: &PagePixels, size: Size, stop: &AtomicBool) -> Result<PagePixels> {
    ensure!(
        !stop.load(Ordering::Relaxed) && size.0 as u64 * size.1 as u64 <= MOST,
        "crisp cancelled or over budget"
    );
    let dst = resize(
        src,
        ALL,
        size,
        ResizeAlg::Convolution(FilterType::Lanczos3),
        stop,
    )?;
    ensure!(!stop.load(Ordering::Relaxed), "crisp cancelled");
    Ok(dst)
}
