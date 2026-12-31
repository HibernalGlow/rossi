//! mImageViewer-compatible ONNX upscaling and MangaJaNai overlay pipeline.
//!
//! The model determines its own scale (bundled mImage upscalers are 4x;
//! MangaJaNai V1 models are 2x or 4x fp16; RealPLKSR denoise is 1x).
//! On Apple platforms each SR session registers CoreML, which can use the
//! Neural Engine/GPU; ORT falls back to CPU for unsupported operators.

use flutter_rust_bridge::frb;
mod tiles;
include!("mimage_onnx/inference.rs");

const MONO_SAMPLE_LIMIT: usize = 16_384;
const MONO_INLIER_RATIO: f32 = 0.95;

fn run_model_on_rgb(
    rgb: &image::RgbImage,
    model_path: &str,
    model_id: &str,
    tile_size: u32,
) -> Result<(image::RgbImage, String)> {
    infer_rgb(rgb, model_path, model_id, tile_size, &|| true)
}

#[frb]
pub async fn manga_colorize_file(
    input_path: String,
    output_path: String,
    model_path: String,
    chroma_weight: f32,
    model_luminance_weight: f32,
    monochrome_only: bool,
) -> Result<Option<String>> {
    tokio::task::spawn_blocking(move || {
        if Path::new(&output_path).try_exists()? || std::fs::symlink_metadata(&output_path).is_ok()
        {
            return Err(anyhow!("colorizer requires a new output file"));
        }
        let started = Instant::now();
        let source = decode_input(&input_path)?.into_rgb8();
        if monochrome_only && !colorizer::is_monochrome(&source) {
            return Ok(None);
        }
        let (output, summary) =
            colorizer::colorize_rgb(&source, &model_path, chroma_weight, model_luminance_weight)?;
        write_rgb_fast_png(
            &output,
            std::fs::File::create_new(&output_path)?,
            &output_path,
        )?;
        Ok(Some(format!(
            "{summary} output={}x{} total_ms={}",
            output.width(),
            output.height(),
            started.elapsed().as_millis()
        )))
    })
    .await
    .map_err(|e| anyhow!(e.to_string()))?
}

/// Reconcile preloaded and newly downloaded ONNX files with Freya's registry.
#[frb]
pub async fn manga_colorizer_registry(
    models_dir: String,
    model_id: String,
    file_name: String,
    sha256: String,
    remove: bool,
) -> Result<()> {
    tokio::task::spawn_blocking(move || {
        use venire_model_runtime::{Engine, ModelStore};
        let store = ModelStore::open(models_dir)?;
        if remove {
            store.remove(&model_id)?;
        } else {
            store.register_existing(
                &model_id,
                Engine::Onnx,
                &file_name,
                &sha256,
                vec!["manga-colorization".into()],
                Some("rossi".into()),
            )?;
        }
        Ok(())
    })
    .await
    .map_err(|e| anyhow!(e.to_string()))?
}

mod colorizer;

fn required_mono_inliers(sample_count: usize) -> usize {
    let count = sample_count as f32;
    ((count * MONO_INLIER_RATIO).ceil() as usize).clamp(1, sample_count)
}

/// 判断页面是否为近黑白漫画页（对齐 mImageViewer `v5.10.0` `src/colorize.rs` 主成分轴法）。
///
/// 采样最多 16,384 个像素，计算 RGB 样本主成分轴上的正交残差 p95；
/// 允许发黄/偏蓝等一维纸色偏移，同时有效排除彩色插页与彩漫。
pub(crate) fn is_near_monochrome_rgb(rgb: &image::RgbImage, tolerance: u8) -> bool {
    let raw = rgb.as_raw();
    let total = raw.len() / 3;
    if total == 0 {
        return true;
    }
    let stride = total.div_ceil(MONO_SAMPLE_LIMIT).max(1);
    let mut samples: Vec<[f32; 3]> = Vec::with_capacity(MONO_SAMPLE_LIMIT.min(total));
    for px in raw.chunks_exact(3).step_by(stride).take(MONO_SAMPLE_LIMIT) {
        samples.push([px[0] as f32, px[1] as f32, px[2] as f32]);
    }
    if samples.len() < 8 {
        return true;
    }

    let inv_n = 1.0 / samples.len() as f32;
    let mut mean = [0.0_f32; 3];
    for s in &samples {
        mean[0] += s[0] * inv_n;
        mean[1] += s[1] * inv_n;
        mean[2] += s[2] * inv_n;
    }

    let mut covariance = [[0.0_f32; 3]; 3];
    for s in &samples {
        let d = [s[0] - mean[0], s[1] - mean[1], s[2] - mean[2]];
        for r in 0..3 {
            for c in 0..3 {
                covariance[r][c] += d[r] * d[c] * inv_n;
            }
        }
    }

    let total_variance = covariance[0][0] + covariance[1][1] + covariance[2][2];
    if total_variance <= 1.0 {
        return true;
    }

    let mut axis = [0.577_350_26_f32; 3];
    for _ in 0..12 {
        let next = [
            covariance[0][0] * axis[0] + covariance[0][1] * axis[1] + covariance[0][2] * axis[2],
            covariance[1][0] * axis[0] + covariance[1][1] * axis[1] + covariance[1][2] * axis[2],
            covariance[2][0] * axis[0] + covariance[2][1] * axis[1] + covariance[2][2] * axis[2],
        ];
        let length = (next[0] * next[0] + next[1] * next[1] + next[2] * next[2]).sqrt();
        if length <= 1e-5 {
            return true;
        }
        axis = [next[0] / length, next[1] / length, next[2] / length];
    }

    let mut residuals: Vec<f32> = samples
        .iter()
        .map(|s| {
            let d = [s[0] - mean[0], s[1] - mean[1], s[2] - mean[2]];
            let proj = d[0] * axis[0] + d[1] * axis[1] + d[2] * axis[2];
            (d[0] * d[0] + d[1] * d[1] + d[2] * d[2] - proj * proj)
                .max(0.0)
                .sqrt()
        })
        .collect();

    let percentile_index = required_mono_inliers(residuals.len()) - 1;
    let (_, p95, _) = residuals.select_nth_unstable_by(percentile_index, |a, b| a.total_cmp(b));
    *p95 <= f32::from(tolerance.clamp(1, 64))
}

fn resolve_upscale_with_manga_overlay(
    rgb: &image::RgbImage,
    base_model_path: Option<&str>,
    base_model_id: Option<&str>,
    manga_overlay_mode: Option<&str>,
    manga_mono_tolerance: Option<u8>,
    manga_scale_mode: Option<&str>,
    manga_models_dir: Option<&str>,
) -> Option<(String, String)> {
    let mode = manga_overlay_mode.unwrap_or("off");
    let applies = match mode {
        "allPages" => true,
        "monochromeOnly" => is_near_monochrome_rgb(rgb, manga_mono_tolerance.unwrap_or(12)),
        _ => false,
    };
    if applies && let Some(dir) = manga_models_dir {
        let candidate_id =
            select_mangajanai_model_id(rgb.height(), manga_scale_mode.unwrap_or("auto"));
        if let Ok(file_name) = model_kind_file(candidate_id) {
            let candidate_path = Path::new(dir).join(file_name);
            if let Ok(meta) = std::fs::metadata(&candidate_path)
                && meta.len() >= 1024
            {
                return Some((
                    candidate_path.to_string_lossy().into_owned(),
                    candidate_id.to_string(),
                ));
            }
            log::warn!(
                "MangaJaNai model missing ({}), falling back to base upscaler",
                candidate_path.display()
            );
        }
    }
    match (base_model_path, base_model_id) {
        (Some(p), Some(id)) => Some((p.to_string(), id.to_string())),
        _ => None,
    }
}

fn save_rgb_fast_png(img: &image::RgbImage, output_path: &str) -> Result<()> {
    let file = std::fs::File::create(output_path)
        .with_context(|| format!("create output: {output_path}"))?;
    write_rgb_fast_png(img, file, output_path)
}

fn write_rgb_fast_png(img: &image::RgbImage, file: std::fs::File, output_path: &str) -> Result<()> {
    use image::ImageEncoder;
    let writer = std::io::BufWriter::new(file);
    let encoder = image::codecs::png::PngEncoder::new_with_quality(
        writer,
        image::codecs::png::CompressionType::Fast,
        image::codecs::png::FilterType::Sub,
    );
    encoder
        .write_image(
            img.as_raw(),
            img.width(),
            img.height(),
            image::ExtendedColorType::Rgb8,
        )
        .with_context(|| format!("write output: {output_path}"))
}

fn rgba_pixels_to_rgb(pixels: wulfperl::PagePixels) -> Result<image::RgbImage> {
    let mut rgb = Vec::with_capacity((pixels.width as usize) * (pixels.height as usize) * 3);
    for px in pixels.rgba.chunks_exact(4) {
        rgb.extend_from_slice(&px[..3]);
    }
    image::RgbImage::from_raw(pixels.width, pixels.height, rgb).ok_or_else(|| {
        anyhow!(
            "RGBA→RGB 转换尺寸不匹配: {}x{}",
            pixels.width,
            pixels.height
        )
    })
}

/// Run one mImage ONNX model and write a PNG. Upscalers output 4x (or 2x for
/// MangaJaNai 2x models); RealPLKSR removes JPEG noise at 1x.
#[frb]
pub async fn mimage_onnx_upscale(
    input_path: String,
    output_path: String,
    model_path: String,
    model_id: String,
    tile_size: u32,
) -> Result<String> {
    tokio::task::spawn_blocking(move || {
        let started = Instant::now();
        let input = decode_input(&input_path)?;
        let rgb = input.to_rgb8();
        let decode_ms = started.elapsed().as_millis();
        let (out, summary) = run_model_on_rgb(&rgb, &model_path, &model_id, tile_size)?;
        let encode_start = Instant::now();
        save_rgb_fast_png(&out, &output_path)?;
        Ok(format!(
            "{summary} decode_ms={decode_ms} encode_ms={} total_ms={}",
            encode_start.elapsed().as_millis(),
            started.elapsed().as_millis(),
        ))
    })
    .await
    .map_err(|e| anyhow!(e.to_string()))?
}

/// 解析文件图片是否应触发 MangaJaNai 覆盖层；触发且模型在位时返回 `model_id`。
#[frb]
pub async fn mimage_resolve_manga_model_for_file(
    input_path: String,
    overlay_mode: String,
    mono_tolerance: u8,
    scale_mode: String,
    manga_models_dir: String,
) -> Result<Option<String>> {
    tokio::task::spawn_blocking(move || {
        let input = decode_input(&input_path)?;
        let rgb = input.to_rgb8();
        Ok(resolve_upscale_with_manga_overlay(
            &rgb,
            None,
            None,
            Some(&overlay_mode),
            Some(mono_tolerance),
            Some(&scale_mode),
            Some(&manga_models_dir),
        )
        .map(|(_, id)| id))
    })
    .await
    .map_err(|e| anyhow!(e.to_string()))?
}

/// 统一内存直通增强管线（本地会话直读版）：
/// `LocalSource` 偏移直读 → 原生解码（含 JXL/AVIF/CBZ/CBR）→ 内存内可选降噪 → 内存内可选超分（支持 MangaJaNai 覆盖层）→ 快速 PNG 落盘。
#[frb]
#[allow(clippy::too_many_arguments)]
pub async fn mimage_onnx_enhance_local_page(
    session_id: u64,
    page_index: u32,
    output_path: String,
    denoise_model_path: Option<String>,
    denoise_tile_size: u32,
    denoise_jpeg_only: bool,
    upscale_model_path: Option<String>,
    upscale_model_id: Option<String>,
    upscale_tile_size: u32,
    manga_overlay_mode: Option<String>,
    manga_mono_tolerance: Option<u8>,
    manga_scale_mode: Option<String>,
    manga_models_dir: Option<String>,
) -> Result<String> {
    let source = crate::api::local::session(session_id)?;
    tokio::task::spawn_blocking(move || {
        let started = Instant::now();
        let raw_bytes = source.page_bytes(page_index as usize)?;
        let is_jpeg = raw_bytes.starts_with(&[0xFF, 0xD8]);
        let pixels = wulfperl::decode::decode_rgba(&raw_bytes)?;
        let mut current = rgba_pixels_to_rgb(pixels)?;
        let decode_ms = started.elapsed().as_millis();

        let mut stage_logs = Vec::new();
        if let Some(d_model) = denoise_model_path.as_deref() {
            if !denoise_jpeg_only || is_jpeg {
                let (denoised, log) =
                    run_model_on_rgb(&current, d_model, "denoise_realplksr", denoise_tile_size)?;
                current = denoised;
                stage_logs.push(format!("denoise[{log}]"));
            }
        }
        if let Some((u_model, u_id)) = resolve_upscale_with_manga_overlay(
            &current,
            upscale_model_path.as_deref(),
            upscale_model_id.as_deref(),
            manga_overlay_mode.as_deref(),
            manga_mono_tolerance,
            manga_scale_mode.as_deref(),
            manga_models_dir.as_deref(),
        ) {
            let (upscaled, log) = run_model_on_rgb(&current, &u_model, &u_id, upscale_tile_size)?;
            current = upscaled;
            stage_logs.push(format!("upscale[{log}]"));
        }

        let encode_start = Instant::now();
        save_rgb_fast_png(&current, &output_path)?;
        Ok(format!(
            "pipeline=local_memory decode_ms={decode_ms} encode_ms={} total_ms={} {}",
            encode_start.elapsed().as_millis(),
            started.elapsed().as_millis(),
            stage_logs.join(" -> "),
        ))
    })
    .await
    .map_err(|e| anyhow!(e.to_string()))?
}

/// 统一内存直通增强管线（文件路径版）：用于散图或在线缓存文件，降噪 + 超分全程内存串联不落中间 PNG。
#[frb]
#[allow(clippy::too_many_arguments)]
pub async fn mimage_onnx_enhance_file(
    input_path: String,
    output_path: String,
    denoise_model_path: Option<String>,
    denoise_tile_size: u32,
    denoise_jpeg_only: bool,
    upscale_model_path: Option<String>,
    upscale_model_id: Option<String>,
    upscale_tile_size: u32,
    manga_overlay_mode: Option<String>,
    manga_mono_tolerance: Option<u8>,
    manga_scale_mode: Option<String>,
    manga_models_dir: Option<String>,
) -> Result<String> {
    tokio::task::spawn_blocking(move || {
        let started = Instant::now();
        let raw_bytes = std::fs::read(&input_path)
            .with_context(|| format!("read enhance input: {input_path}"))?;
        let is_jpeg = raw_bytes.starts_with(&[0xFF, 0xD8]);
        let pixels = wulfperl::decode::decode_rgba(&raw_bytes)?;
        let mut current = rgba_pixels_to_rgb(pixels)?;
        let decode_ms = started.elapsed().as_millis();

        let mut stage_logs = Vec::new();
        if let Some(d_model) = denoise_model_path.as_deref() {
            if !denoise_jpeg_only || is_jpeg {
                let (denoised, log) =
                    run_model_on_rgb(&current, d_model, "denoise_realplksr", denoise_tile_size)?;
                current = denoised;
                stage_logs.push(format!("denoise[{log}]"));
            }
        }
        if let Some((u_model, u_id)) = resolve_upscale_with_manga_overlay(
            &current,
            upscale_model_path.as_deref(),
            upscale_model_id.as_deref(),
            manga_overlay_mode.as_deref(),
            manga_mono_tolerance,
            manga_scale_mode.as_deref(),
            manga_models_dir.as_deref(),
        ) {
            let (upscaled, log) = run_model_on_rgb(&current, &u_model, &u_id, upscale_tile_size)?;
            current = upscaled;
            stage_logs.push(format!("upscale[{log}]"));
        }

        let encode_start = Instant::now();
        save_rgb_fast_png(&current, &output_path)?;
        Ok(format!(
            "pipeline=file_memory decode_ms={decode_ms} encode_ms={} total_ms={} {}",
            encode_start.elapsed().as_millis(),
            started.elapsed().as_millis(),
            stage_logs.join(" -> "),
        ))
    })
    .await
    .map_err(|e| anyhow!(e.to_string()))?
}

/// 主动交还全部 mImage ONNX 会话（含正在被后台清扫线程盯着的那份表）。
///
/// 调用时机 = **离开阅读器**（Dart 侧 `LocalReadSession.dispose`，与
/// `ocr_release_sessions` 同点）：换章不调，人还在读，下一页省下的模型
/// 加载才是应得的。返回释放的模型字节数合计（0 = 本进程没建过会话），
/// Dart 侧据此打日志。
#[frb]
pub async fn mimage_onnx_release_sessions() -> Result<u64> {
    tokio::task::spawn_blocking(move || {
        let Some(sessions) = SESSIONS.get() else {
            return Ok(0);
        };
        let mut guard = sessions
            .lock()
            .map_err(|_| anyhow!("mImage ONNX session cache poisoned"))?;
        let freed: u64 = guard.values().map(|cached| cached.model_bytes).sum();
        if freed > 0 {
            log::info!(
                "mImage ONNX: released {} session(s), {} bytes of models",
                guard.len(),
                freed
            );
        }
        guard.clear();
        Ok(freed)
    })
    .await
    .map_err(|e| anyhow!(e.to_string()))?
}

/// 按**文件内容**猜格式再解码。
///
/// `image::open` 只看扩展名：在线漫画的下载文件是 `f_数字` 这种无扩展名路径，
/// 即使内容是合法 JPEG 也会报「The image format could not be determined」。
fn decode_input(input_path: &str) -> Result<image::DynamicImage> {
    let context = || format!("decode input: {input_path}");
    image::ImageReader::open(input_path)
        .with_context(context)?
        .with_guessed_format()
        .with_context(context)?
        .decode()
        .with_context(context)
}

#[cfg(test)]
mod tests;
