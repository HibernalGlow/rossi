//! Native in-memory adapter for the exact same tiled ONNX pipeline as windcore.
//! No Flutter dependency, intermediate PNG, or second decode of the current page.
use crate::{PagePixels, enhance::MAX_UPSCALE_OUTPUT_PIXELS};
#[path = "../../src/api/mimage_onnx/tiles.rs"]
mod tiles;
include!("../../src/api/mimage_onnx/inference.rs");

pub fn release_sessions() {
    evict_all_sessions_sync();
}

/// Resolve the height-specific model before checking the local installation.
pub fn model(root: &Path, id: &str, height: u32) -> Result<(PathBuf, String)> {
    let (root, id) = match id {
        "mangajanai_2x" | "mangajanai_4x" => (
            root.join("mangajanai"),
            select_mangajanai_model_id(height, &id["mangajanai_".len()..]),
        ),
        _ => (root.to_owned(), id),
    };
    Ok((root.join(model_kind_file(id)?), id.to_owned()))
}

pub fn enhance(
    pixels: &PagePixels,
    models: &Path,
    upscale: Option<&str>,
    denoise: bool,
    current: &dyn Fn() -> bool,
) -> Result<PagePixels> {
    let (w, h) = (pixels.width, pixels.height);
    anyhow::ensure!(
        current() && (denoise || upscale.is_some()),
        "inactive request"
    );
    anyhow::ensure!(
        (w, h) == (pixels.source_width, pixels.source_height),
        "preview"
    );
    let scale = upscale.map_or(1, |id| {
        if id == "mangajanai_2x" {
            2
        } else {
            model_output_scale(id)
        }
    });
    let count = u64::from(w) * u64::from(h);
    anyhow::ensure!(
        count > 0 && count <= MAX_UPSCALE_OUTPUT_PIXELS / u64::from(scale * scale),
        "pixel budget"
    );
    anyhow::ensure!(pixels.rgba.len() == count as usize * 4, "invalid RGBA");
    let mut rgb = image::RgbImage::from_fn(w, h, |x, y| {
        let i = ((y * w + x) * 4) as usize;
        Rgb([pixels.rgba[i], pixels.rgba[i + 1], pixels.rgba[i + 2]])
    });
    for id in denoise
        .then_some("denoise_realplksr")
        .into_iter()
        .chain(upscale)
    {
        anyhow::ensure!(current(), "superseded");
        let (path, resolved) = model(models, id, h)?;
        let (output, stats) = infer_rgb(
            &rgb,
            path.to_str().context("invalid model path")?,
            &resolved,
            0,
            current,
        )?;
        log::debug!("{stats}");
        rgb = output;
    }
    anyhow::ensure!(current(), "superseded");
    let (width, height) = rgb.dimensions();
    anyhow::ensure!(
        (width, height) == (w * scale, h * scale),
        "model output mismatch"
    );
    let mut rgba = Vec::with_capacity((width * height * 4) as usize);
    for (y, row) in rgb.rows().enumerate() {
        let offset = y / scale as usize * w as usize;
        for (x, px) in row.enumerate() {
            rgba.extend_from_slice(&px.0);
            rgba.push(pixels.rgba[(offset + x / scale as usize) * 4 + 3]);
        }
    }
    Ok(PagePixels {
        width,
        height,
        source_width: w,
        source_height: h,
        rgba,
    })
}

pub enum Input {
    Pixels(std::sync::Arc<PagePixels>),
    Encoded(Vec<u8>),
}
impl Input {
    pub fn size(&self) -> Result<(u32, u32)> {
        match self {
            Self::Pixels(p) => Ok((p.width, p.height)),
            Self::Encoded(bytes) => wulfperl::decode::probe_size(bytes),
        }
    }
    pub fn decode(self) -> Result<std::sync::Arc<PagePixels>> {
        match self {
            Self::Pixels(p) => Ok(p),
            Self::Encoded(bytes) => Ok(std::sync::Arc::new(wulfperl::decode_rgba(&bytes)?)),
        }
    }
}
