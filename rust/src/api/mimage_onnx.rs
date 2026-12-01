//! mImageViewer-compatible ONNX upscaling.
//!
//! The model determines its own scale (all bundled mImage upscalers are 4x).
//! On Apple platforms ONNX Runtime is initialized with CoreML first, which
//! allows Apple Silicon to use the Neural Engine/GPU; ORT falls back to CPU
//! for unsupported operators.

use anyhow::{Context, Result, anyhow};
use flutter_rust_bridge::frb;
use image::{ImageBuffer, Rgb};
use ort::{ep, session::Session, value::TensorRef};
use std::collections::HashMap;
use std::path::{Path, PathBuf};
use std::sync::{Mutex, OnceLock};
use std::time::{Duration, Instant};

static ORT_READY: OnceLock<Result<(), String>> = OnceLock::new();
/// A CoreML session is expensive to compile. Keep one session per model so
/// turning pages does not rebuild the graph for every image.
///
/// 值不是裸 `Session`：释放/驱逐时要向日志报「放掉了多少」（模型字节数），
/// 空闲驱逐需要「最近一次使用时刻」。会话空闲超过 [`SESSION_IDLE_TTL`]
/// 会被清掉（每次推理进锁时顺路清 + [`session_sweeper`] 周期兜底），
/// 用户换书后旧模型不再无限常驻。
static SESSIONS: OnceLock<Mutex<HashMap<String, CachedSession>>> = OnceLock::new();

struct CachedSession {
    session: Session,
    model_bytes: u64,
    last_used: Instant,
}

/// 会话空闲多久后释放：macOS/iOS 内存预算偏紧，90 秒空闲即释放（CoreML 编译产物
/// 落在 `.coreml_cache`，重载无需重编译）；其他平台保留 10 分钟。
#[cfg(any(target_os = "macos", target_os = "ios"))]
const SESSION_IDLE_TTL: Duration = Duration::from_secs(90);
#[cfg(not(any(target_os = "macos", target_os = "ios")))]
const SESSION_IDLE_TTL: Duration = Duration::from_secs(10 * 60);

static EVICTION_HOOK_REGISTERED: OnceLock<()> = OnceLock::new();
static SWEEPER_RUNNING: Mutex<bool> = Mutex::new(false);

fn evict_all_sessions_sync() {
    let Some(sessions) = SESSIONS.get() else {
        return;
    };
    if let Ok(mut guard) = sessions.lock() {
        if !guard.is_empty() {
            let freed: u64 = guard.values().map(|c| c.model_bytes).sum();
            log::info!(
                "mImage ONNX: evicted {} session(s) ({freed} bytes) for memory budget",
                guard.len()
            );
            guard.clear();
        }
    }
}

fn ensure_eviction_hook() {
    EVICTION_HOOK_REGISTERED.get_or_init(|| {
        rossi_local_core::compute_budget::register_eviction_hook(
            rossi_local_core::compute_budget::AiWorkload::SuperResolution,
            evict_all_sessions_sync,
        );
    });
}

/// 周期清扫线程：把空闲超时的会话从表里摘掉，表空时退出并在下次建会话时重新拉起。
fn ensure_session_sweeper() {
    let mut running = SWEEPER_RUNNING.lock().unwrap_or_else(|e| e.into_inner());
    if *running {
        return;
    }
    *running = true;
    drop(running);
    let _ = std::thread::Builder::new()
        .name("mimage-onnx-session-sweeper".to_string())
        .spawn(|| loop {
            std::thread::sleep(Duration::from_secs(30));
            let Some(sessions) = SESSIONS.get() else {
                continue;
            };
            let mut guard = match sessions.lock() {
                Ok(guard) => guard,
                Err(_) => continue,
            };
            let before = guard.len();
            guard.retain(|_, cached| cached.last_used.elapsed() <= SESSION_IDLE_TTL);
            if guard.is_empty() {
                if before > 0 {
                    log::info!(
                        "mImage ONNX: released {before} idle session(s) after {:?}",
                        SESSION_IDLE_TTL
                    );
                }
                let mut running = SWEEPER_RUNNING.lock().unwrap_or_else(|e| e.into_inner());
                *running = false;
                break;
            }
        });
}
const TILE_OVERLAP: u32 = 32;

// tile 布局直接编译 mImageViewer 源码；保持 Rossi 的 overlap=32。
use rossi_local_core::ai_tiles::{compute_tiles, extract_tile};

/// 日志里报的后端名，必须与 `init_ort` 实际注册的 EP 一致。
///
/// 原来这里写死 `ONNXRuntime(CoreML+CPU)`，于是 Windows 上那行日志说自己在用
/// CoreML —— 而这行日志是用户判断「GPU 到底用上没有」的唯一依据，说错比不说更糟。
/// Windows 分支带了 `error_on_failure()`，所以这行能打出来就说明 DirectML 注册成功
/// （个别算子仍可能被 ORT 放回 CPU 跑，与 Apple 那侧同样的口径）。
#[cfg(any(target_os = "macos", target_os = "ios"))]
const ONNX_BACKEND: &str = "ONNXRuntime(CoreML+CPU)";
#[cfg(target_os = "windows")]
const ONNX_BACKEND: &str = "ONNXRuntime(DirectML+CPU)";
#[cfg(not(any(target_os = "macos", target_os = "ios", target_os = "windows")))]
const ONNX_BACKEND: &str = "ONNXRuntime(CPU)";

/// CoreML EP 的编译产物目录：落在模型旁边的 `.coreml_cache`。
///
/// 不设 `ModelCacheDirectory` 时，ORT **每次建 session 都重编译一遍** `.onnx`，产物还丢在
/// 系统临时目录里（macOS 每天清一次）。目录从 Dart 传进来的模型路径派生 —— Rust 不另猜
/// 一套目录策略（口径见 `lib/util/get_path.dart` 的注释）。所有 mImage 模型都在同一个
/// `super_resolution/mimage_onnx/` 下，所以进程内第一次算出来的就是大家共用的那一份。
#[cfg(any(target_os = "macos", target_os = "ios"))]
fn coreml_cache_dir(model: &Path) -> PathBuf {
    let dir = model.parent().unwrap_or(model).join(".coreml_cache");
    let _ = std::fs::create_dir_all(&dir);
    dir
}

fn init_ort(model_path: &str) -> Result<()> {
    ORT_READY
        .get_or_init(|| {
            #[cfg(not(any(target_os = "macos", target_os = "ios")))]
            let _ = model_path;
            #[cfg(any(target_os = "macos", target_os = "ios"))]
            let result = ort::init()
                .with_name("rossi-mimage-onnx")
                .with_execution_providers([ep::CoreML::default()
                    .with_compute_units(ep::coreml::ComputeUnits::All)
                    .with_model_cache_dir(
                        coreml_cache_dir(Path::new(model_path))
                            .display()
                            .to_string(),
                    )
                    .build()
                    .error_on_failure()])
                .commit();
            #[cfg(target_os = "windows")]
            // DirectML 是唯一被允许的 EP：`error_on_failure()` 让注册失败在**建 session 时**
            // 报错（`init().commit()` 本身只把配置塞进全局 OnceLock，不会因 EP 不可用而失败），
            // 错误经 `mimage_onnx_upscale` 透到 Dart 侧弹 toast —— 不允许静默退回 CPU。
            let result = ort::init()
                .with_name("rossi-mimage-onnx")
                .with_execution_providers([ep::DirectML::default().build().error_on_failure()])
                .commit();
            #[cfg(not(any(target_os = "macos", target_os = "ios", target_os = "windows")))]
            let result = ort::init().with_name("rossi-mimage-onnx").commit();
            if result {
                Ok(())
            } else {
                Err("ONNX Runtime environment commit failed".to_string())
            }
        })
        .clone()
        .map_err(|e| anyhow!(e))
}

fn model_kind_file(model_id: &str) -> Result<&'static str> {
    match model_id {
        "realcugan_4x" => Ok("realcugan_4x_conservative.onnx"),
        "realesrgan_anime6b" => Ok("realesrgan_x4plus_anime_6b.onnx"),
        "realesrgan_x4plus" => Ok("realesrgan_x4plus.onnx"),
        "realesr_general_v3" => Ok("realesr_general_x4v3.onnx"),
        "nmkd_siax_4x" => Ok("4x_NMKD-Siax_200k.onnx"),
        "denoise_realplksr" => Ok("dejpg_realplksr_otf.onnx"),
        _ => Err(anyhow!("unknown mImage ONNX model: {model_id}")),
    }
}

fn model_output_scale(model_id: &str) -> u32 {
    if model_id == "denoise_realplksr" {
        1
    } else {
        4
    }
}

fn run_model_on_rgb(
    rgb: &image::RgbImage,
    model_path: &str,
    model_id: &str,
    tile_size: u32,
) -> Result<(image::RgbImage, String)> {
    use rayon::prelude::*;

    let started = Instant::now();
    init_ort(model_path)?;
    let meta = std::fs::metadata(model_path)
        .with_context(|| format!("mImage ONNX model missing: {model_path}"))?;
    if meta.len() < 1024 {
        return Err(anyhow!(
            "invalid mImage ONNX model (Git-LFS pointer or empty): {model_path}"
        ));
    }
    let expected = model_kind_file(model_id)?;
    let expected_scale = model_output_scale(model_id);
    if !Path::new(model_path)
        .file_name()
        .map(|v| v == expected)
        .unwrap_or(false)
    {
        return Err(anyhow!(
            "model id/path mismatch: {model_id} != {model_path}"
        ));
    }
    let (iw, ih) = rgb.dimensions();
    ensure_eviction_hook();
    // 低内存预算环境下先驱逐常驻 OCR 会话，避免超分与 OCR 同时驻留。
    rossi_local_core::compute_budget::claim_ai_workload(
        rossi_local_core::compute_budget::AiWorkload::SuperResolution,
    );
    let session_start = Instant::now();
    let session_key = format!("{model_path}:{}:{:?}", meta.len(), meta.modified()?);
    let sessions = SESSIONS.get_or_init(|| Mutex::new(HashMap::new()));
    let mut sessions = sessions
        .lock()
        .map_err(|_| anyhow!("mImage ONNX session cache poisoned"))?;
    sessions.retain(|_, cached| cached.last_used.elapsed() <= SESSION_IDLE_TTL);
    let session_created = if !sessions.contains_key(&session_key) {
        if rossi_local_core::compute_budget::is_low_memory_budget() {
            // 单槽 LRU：低内存 Mac 上降噪与超分不同时常驻，先清旧会话再建新的。
            sessions.clear();
        } else {
            let prefix = format!("{model_path}:");
            sessions.retain(|key, _| !key.starts_with(&prefix));
        }
        let builder = Session::builder()
            .map_err(|e| anyhow!("session builder: {e:?}"))?
            .with_optimization_level(ort::session::builder::GraphOptimizationLevel::Level3)
            .map_err(|e| anyhow!("session optimization: {e:?}"))?
            .with_intra_threads(1)
            .map_err(|e| anyhow!("session threads: {e:?}"))?;
        #[cfg(target_os = "macos")]
        let mut builder = builder
            .with_config_entry("session.memory.enable_memory_arena_shrinkage", "cpu:0")
            .map_err(|e| anyhow!("session arena shrinkage: {e:?}"))?;
        #[cfg(not(target_os = "macos"))]
        let mut builder = builder;
        let session = builder
            .commit_from_file(model_path)
            .map_err(|e| anyhow!("load model with ONNX Runtime: {e:?}"))?;
        ensure_session_sweeper();
        sessions.insert(
            session_key.clone(),
            CachedSession {
                session,
                model_bytes: meta.len(),
                last_used: Instant::now(),
            },
        );
        true
    } else {
        false
    };
    let cached = sessions
        .get_mut(&session_key)
        .ok_or_else(|| anyhow!("mImage ONNX session cache insert failed"))?;
    cached.last_used = Instant::now();
    let session = &mut cached.session;
    let fixed_tile = session
        .inputs()
        .first()
        .and_then(|input| input.dtype().tensor_shape())
        .and_then(|shape| shape.get(2).copied())
        .filter(|size| *size >= 64 && *size <= 512)
        .map(|size| size as usize);
    let recommended_tile = if model_id == "realesr_general_v3" {
        512
    } else {
        192
    };
    let tile = fixed_tile.unwrap_or_else(|| {
        if tile_size == 0 {
            recommended_tile
        } else {
            tile_size.clamp(64, 512) as usize
        }
    });
    let session_ms = session_start.elapsed().as_millis();
    let mut prepare_time = Duration::ZERO;
    let mut inference_time = Duration::ZERO;
    let mut merge_time = Duration::ZERO;
    let mut yield_count = 0u32;
    let mut scale = None;
    let out_w = iw.saturating_mul(expected_scale);
    let out_h = ih.saturating_mul(expected_scale);
    // 去掉全图 `Vec<f32>` 权重缓冲（1600×2400 4x 图可立省 ~246 MB 峰值堆内存），
    // 改为按行序 tile 左/上重叠带就地线性融合。
    let mut out = ImageBuffer::<Rgb<u8>, Vec<u8>>::new(out_w, out_h);
    let tiles = compute_tiles(iw, ih, tile as u32, TILE_OVERLAP);
    let tile_count = tiles.len();

    for tile_rect in tiles {
        // tile 间协作让步：若前台交互式翻页解码正在进行，短暂让出 CPU/ANE 带宽。
        if rossi_local_core::compute_budget::yield_if_interactive_busy(Duration::from_millis(80)) {
            yield_count += 1;
        }
        let prepare_start = Instant::now();
        let x = tile_rect.x;
        let y = tile_rect.y;
        let tw = tile_rect.w as usize;
        let th = tile_rect.h as usize;
        let input = extract_tile(rgb, &tile_rect, tile as u32);
        let data = input
            .as_slice()
            .expect("upstream tile tensor is contiguous NCHW");
        let tensor = TensorRef::from_array_view(([1usize, 3, tile, tile], data))
            .map_err(|e| anyhow!("tensor: {e:?}"))?;
        prepare_time += prepare_start.elapsed();
        let inference_start = Instant::now();
        let outputs = session
            .run(ort::inputs![tensor])
            .map_err(|e| anyhow!("inference: {e:?}"))?;
        inference_time += inference_start.elapsed();
        let merge_start = Instant::now();
        let (shape, raw) = outputs[0]
            .try_extract_tensor::<f32>()
            .map_err(|e| anyhow!("output: {e:?}"))?;
        if shape.len() < 4 || shape[1] < 3 || shape[2] <= 0 || shape[3] <= 0 {
            return Err(anyhow!("mImage output shape is not RGB NCHW: {shape:?}"));
        }
        let sh = shape[2] as usize;
        let sw = shape[3] as usize;
        let required_values = 3usize
            .checked_mul(sh)
            .and_then(|value| value.checked_mul(sw))
            .ok_or_else(|| anyhow!("mImage output shape is too large: {shape:?}"))?;
        if raw.len() < required_values {
            return Err(anyhow!(
                "mImage output tensor is truncated: {} values, expected at least {}",
                raw.len(),
                required_values
            ));
        }
        let s = (sh / tile).max(1) as u32;
        if let Some(prev) = scale {
            if prev != s {
                return Err(anyhow!("model output scale changed"));
            }
        } else {
            scale = Some(s);
        }
        if s != expected_scale {
            return Err(anyhow!(
                "mImage model {model_id} returned {s}x, expected {expected_scale}x output"
            ));
        }
        let crop_w = tw * s as usize;
        let crop_h = th * s as usize;
        if crop_w > sw || crop_h > sh {
            return Err(anyhow!(
                "mImage output {}x{} is smaller than tile crop {}x{}",
                sw,
                sh,
                crop_w,
                crop_h
            ));
        }
        let overlap_s = (TILE_OVERLAP * s).max(1) as usize;
        let ramp = overlap_s as f32;
        let has_left = x > 0;
        let has_top = y > 0;
        let horizontal: Vec<f32> = (0..crop_w)
            .map(|dx| {
                if has_left && dx < overlap_s {
                    ((dx as f32 + 0.5) / ramp).clamp(0.0, 1.0)
                } else {
                    1.0
                }
            })
            .collect();
        let out_w_usize = out_w as usize;
        let x_offset = x as usize * s as usize;
        let y_offset = y as usize * s as usize;
        let output_data = out.as_mut();
        let row_bytes = out_w_usize * 3;
        let out_slice = &mut output_data[y_offset * row_bytes..(y_offset + crop_h) * row_bytes];
        let plane = sh * sw;

        // 按行并行就地融合：非重叠区直接写入，左/上重叠带按距离线性过渡，零全图 weights 缓冲。
        out_slice
            .par_chunks_exact_mut(row_bytes)
            .enumerate()
            .for_each(|(dy, out_row_full)| {
                let wy = if has_top && dy < overlap_s {
                    ((dy as f32 + 0.5) / ramp).clamp(0.0, 1.0)
                } else {
                    1.0
                };
                let output_row = &mut out_row_full[x_offset * 3..(x_offset + crop_w) * 3];
                let offset = dy * sw;
                let red = &raw[offset..offset + crop_w];
                let green = &raw[plane + offset..plane + offset + crop_w];
                let blue = &raw[2 * plane + offset..2 * plane + crop_w];
                for (dx, pixel) in output_row.chunks_exact_mut(3).enumerate() {
                    let alpha = wy * horizontal[dx];
                    let r = red[dx].clamp(0.0, 1.0) * 255.0;
                    let g = green[dx].clamp(0.0, 1.0) * 255.0;
                    let b = blue[dx].clamp(0.0, 1.0) * 255.0;
                    if alpha >= 0.9999 {
                        pixel[0] = r.round() as u8;
                        pixel[1] = g.round() as u8;
                        pixel[2] = b.round() as u8;
                    } else {
                        let inv = 1.0 - alpha;
                        pixel[0] = (pixel[0] as f32 * inv + r * alpha)
                            .round()
                            .clamp(0.0, 255.0) as u8;
                        pixel[1] = (pixel[1] as f32 * inv + g * alpha)
                            .round()
                            .clamp(0.0, 255.0) as u8;
                        pixel[2] = (pixel[2] as f32 * inv + b * alpha)
                            .round()
                            .clamp(0.0, 255.0) as u8;
                    }
                }
            });
        merge_time += merge_start.elapsed();
    }
    let final_scale = scale.unwrap_or(expected_scale);
    let summary = format!(
        "model={model_id} backend={ONNX_BACKEND} scale={final_scale}x input={iw}x{ih} output={}x{} model_bytes={} tile={} (requested_tile={tile_size}) session={} tiles={tile_count} yields={yield_count} session_ms={session_ms} prepare_ms={} inference_ms={} merge_ms={} run_ms={}",
        out.width(),
        out.height(),
        meta.len(),
        tile,
        if session_created { "created" } else { "cached" },
        prepare_time.as_millis(),
        inference_time.as_millis(),
        merge_time.as_millis(),
        started.elapsed().as_millis(),
    );
    Ok((out, summary))
}

fn save_rgb_fast_png(img: &image::RgbImage, output_path: &str) -> Result<()> {
    use image::ImageEncoder;
    let file = std::fs::File::create(output_path)
        .with_context(|| format!("create output: {output_path}"))?;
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

fn rgba_pixels_to_rgb(pixels: rossi_local_core::PagePixels) -> Result<image::RgbImage> {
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

/// Run one mImage ONNX model and write a PNG. Upscalers output 4x; RealPLKSR
/// removes JPEG noise at 1x. Git-LFS pointer files are rejected before inference.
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

/// 统一内存直通增强管线（本地会话直读版）：
/// `LocalSource` 偏移直读 → 原生解码（含 JXL/AVIF/CBZ/CBR）→ 内存内可选降噪 → 内存内可选超分 → 快速 PNG 落盘。
///
/// 彻底消除：
/// 1. JXL/AVIF 页跨 FRB 拷贝 RGBA 到 Dart Heap 再纯 Dart `package:image` 编码 PNG；
/// 2. 降噪 + 超分两段链之间的 `denoised_*.png` 中间落盘与重读解码。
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
) -> Result<String> {
    let source = crate::api::local::session(session_id)?;
    tokio::task::spawn_blocking(move || {
        let started = Instant::now();
        let raw_bytes = source.page_bytes(page_index as usize)?;
        let is_jpeg = raw_bytes.starts_with(&[0xFF, 0xD8]);
        let pixels = rossi_local_core::decode::decode_rgba(&raw_bytes)?;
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
        if let (Some(u_model), Some(u_id)) =
            (upscale_model_path.as_deref(), upscale_model_id.as_deref())
        {
            let (upscaled, log) = run_model_on_rgb(&current, u_model, u_id, upscale_tile_size)?;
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
) -> Result<String> {
    tokio::task::spawn_blocking(move || {
        let started = Instant::now();
        let raw_bytes = std::fs::read(&input_path)
            .with_context(|| format!("read enhance input: {input_path}"))?;
        let is_jpeg = raw_bytes.starts_with(&[0xFF, 0xD8]);
        let pixels = rossi_local_core::decode::decode_rgba(&raw_bytes)?;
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
        if let (Some(u_model), Some(u_id)) =
            (upscale_model_path.as_deref(), upscale_model_id.as_deref())
        {
            let (upscaled, log) = run_model_on_rgb(&current, u_model, u_id, upscale_tile_size)?;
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
/// Dart 侧据此打日志。CoreML 的编译产物落在磁盘 `.coreml_cache`，
/// 这里放掉的只是内存里的模型，重载不需要重新编译。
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
mod tests {
    use std::path::PathBuf;

    use super::{decode_input, model_kind_file, model_output_scale};

    #[test]
    fn decodes_by_content_when_the_path_has_no_extension() {
        let dir = std::env::temp_dir().join(format!(
            "rossi_decode_input_{}_{}",
            std::process::id(),
            std::time::SystemTime::now()
                .duration_since(std::time::UNIX_EPOCH)
                .unwrap()
                .as_nanos()
        ));
        std::fs::create_dir_all(&dir).unwrap();
        let path = dir.join("f_10648151397049399612908539236423182778");
        image::RgbImage::from_pixel(8, 6, image::Rgb([200, 30, 30]))
            .save_with_format(&path, image::ImageFormat::Jpeg)
            .unwrap();
        let decoded = decode_input(path.to_str().unwrap()).unwrap();
        assert_eq!((decoded.width(), decoded.height()), (8, 6));
        std::fs::remove_dir_all(&dir).ok();
    }

    #[test]
    fn rejects_non_image_content_with_the_path_in_the_error() {
        let dir = std::env::temp_dir().join(format!("rossi_decode_bad_{}", std::process::id()));
        std::fs::create_dir_all(&dir).unwrap();
        let path = dir.join("not_an_image");
        std::fs::write(&path, b"hello").unwrap();
        let err = decode_input(path.to_str().unwrap()).unwrap_err();
        assert!(format!("{err:#}").contains("decode input:"));
        std::fs::remove_dir_all(&dir).ok();
    }

    #[test]
    fn denoise_uses_its_fixed_one_x_model() {
        assert_eq!(
            model_kind_file("denoise_realplksr").unwrap(),
            "dejpg_realplksr_otf.onnx"
        );
        assert_eq!(model_output_scale("denoise_realplksr"), 1);
    }

    #[test]
    fn upscalers_remain_four_x() {
        for id in [
            "realcugan_4x",
            "realesrgan_anime6b",
            "realesrgan_x4plus",
            "realesr_general_v3",
            "nmkd_siax_4x",
        ] {
            assert!(model_kind_file(id).is_ok());
            assert_eq!(model_output_scale(id), 4);
        }
    }

    #[tokio::test]
    #[ignore = "runs a 28 MB ONNX model; use for local backend verification"]
    async fn realplksr_preserves_image_size() {
        let model = PathBuf::from(env!("CARGO_MANIFEST_DIR"))
            .join("../vendor/mimageviewer/models/dejpg_realplksr_otf.onnx");
        let dir = tempfile::tempdir().unwrap();
        let input = dir.path().join("input.png");
        let output = dir.path().join("output.png");
        image::RgbImage::from_pixel(16, 16, image::Rgb([80, 110, 140]))
            .save(&input)
            .unwrap();
        super::mimage_onnx_upscale(
            input.display().to_string(),
            output.display().to_string(),
            model.display().to_string(),
            "denoise_realplksr".to_string(),
            0,
        )
        .await
        .unwrap();
        assert_eq!(image::image_dimensions(output).unwrap(), (16, 16));
    }
}
