//! mImageViewer-compatible ONNX upscaling and MangaJaNai overlay pipeline.
//!
//! The model determines its own scale (bundled mImage upscalers are 4x;
//! MangaJaNai V1 models are 2x or 4x fp16; RealPLKSR denoise is 1x).
//! On Apple platforms ONNX Runtime is initialized with CoreML first, which
//! allows Apple Silicon to use the Neural Engine/GPU; ORT falls back to CPU
//! for unsupported operators.

use anyhow::{Context, Result, anyhow};
use flutter_rust_bridge::frb;
use image::{ImageBuffer, Rgb};
use ort::{
    ep,
    session::Session,
    value::{Tensor, TensorElementType, TensorRef, ValueType},
};
use rayon::prelude::*;
use std::collections::HashMap;
use std::path::{Path, PathBuf};
use std::sync::{Mutex, OnceLock, mpsc};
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
    is_mangajanai: bool,
}

/// 非低内存环境下 MangaJaNai 会话的 LRU 上限（与 mImageViewer v5.10.1 `model_sessions.rs` 对齐）：
/// 防止按页面高度切换 14 个 MangaJaNai 模型时持续堆积显存/内存。
const MANGAJANAI_SESSION_LIMIT: usize = 2;

/// 会话空闲多久后释放：macOS/iOS 内存预算偏紧，90 秒空闲即释放（CoreML 编译产物
/// 落在 `.coreml_cache`，重载无需重编译）；其他平台保留 10 分钟。
#[cfg(any(target_os = "macos", target_os = "ios"))]
const SESSION_IDLE_TTL: Duration = Duration::from_secs(90);
#[cfg(not(any(target_os = "macos", target_os = "ios")))]
const SESSION_IDLE_TTL: Duration = Duration::from_secs(10 * 60);

static EVICTION_HOOK_REGISTERED: OnceLock<()> = OnceLock::new();
static SWEEPER_RUNNING: Mutex<bool> = Mutex::new(false);

/// 独立 AI CPU 后处理线程池（与 mImageViewer v5.10.0 `§1.926` 对齐）：
/// 避免超分/OCR 后处理抢占 `rossi_local_core` 的 JXL 解码与缩略图线程；
/// 创建失败时回退串行，保证稳定性。
static AI_CPU_POOL: OnceLock<Option<rayon::ThreadPool>> = OnceLock::new();

const TILE_OVERLAP: u32 = 32;
const RAW_BUFFER_LIMIT: usize = 4;
const BLENDER_CHANNEL_CAPACITY: usize = 4;
const ROWS_PER_BAND: usize = 16;
const MONO_SAMPLE_LIMIT: usize = 16_384;
const MONO_INLIER_RATIO: f32 = 0.95;

// tile 布局直接编译 mImageViewer 源码；保持 Rossi 的 overlap=32。
use rossi_local_core::ai_tiles::{TileRect, compute_tiles, extract_tile};

fn ai_cpu_threads(logical_cores: usize) -> usize {
    (logical_cores / 2).clamp(1, 4)
}

fn ai_cpu_pool() -> Option<&'static rayon::ThreadPool> {
    AI_CPU_POOL
        .get_or_init(|| {
            let logical_cores = std::thread::available_parallelism().map_or(1, |n| n.get());
            match rayon::ThreadPoolBuilder::new()
                .num_threads(ai_cpu_threads(logical_cores))
                .thread_name(|idx| format!("rossi-ai-cpu-{idx}"))
                .build()
            {
                Ok(pool) => Some(pool),
                Err(err) => {
                    log::warn!(
                        "mImage ONNX: failed to build AI CPU pool, falling back to serial: {err}"
                    );
                    None
                }
            }
        })
        .as_ref()
}

fn evict_all_sessions_sync() {
    let Some(sessions) = SESSIONS.get() else {
        return;
    };
    if let Ok(mut guard) = sessions.lock()
        && !guard.is_empty()
    {
        let freed: u64 = guard.values().map(|c| c.model_bytes).sum();
        log::info!(
            "mImage ONNX: evicted {} session(s) ({freed} bytes) for memory budget",
            guard.len()
        );
        guard.clear();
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
        .spawn(|| {
            loop {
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
            }
        });
}

/// 日志里报的后端名，必须与 `init_ort` 实际注册的 EP 一致。
///
/// Windows 分支带了 `error_on_failure()`，所以这行能打出来就说明 DirectML 注册成功
/// （个别算子仍可能被 ORT 放回 CPU 跑，与 Apple 那侧同样的口径）。
#[cfg(any(target_os = "macos", target_os = "ios"))]
const ONNX_BACKEND: &str = "ONNXRuntime(CoreML+CPU)";
#[cfg(target_os = "windows")]
const ONNX_BACKEND: &str = "ONNXRuntime(DirectML+CPU)";
#[cfg(not(any(target_os = "macos", target_os = "ios", target_os = "windows")))]
const ONNX_BACKEND: &str = "ONNXRuntime(CPU)";

/// CoreML EP 的编译产物目录：落在模型旁边的 `.coreml_cache`。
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
            // 报错，不允许静默退回 CPU。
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
        "mangajanai_2x_1200p" => Ok("2x_MangaJaNai_1200p_V1_ESRGAN_70k_fp16.onnx"),
        "mangajanai_2x_1300p" => Ok("2x_MangaJaNai_1300p_V1_ESRGAN_75k_fp16.onnx"),
        "mangajanai_2x_1400p" => Ok("2x_MangaJaNai_1400p_V1_ESRGAN_70k_fp16.onnx"),
        "mangajanai_2x_1500p" => Ok("2x_MangaJaNai_1500p_V1_ESRGAN_90k_fp16.onnx"),
        "mangajanai_2x_1600p" => Ok("2x_MangaJaNai_1600p_V1_ESRGAN_90k_fp16.onnx"),
        "mangajanai_2x_1920p" => Ok("2x_MangaJaNai_1920p_V1_ESRGAN_70k_fp16.onnx"),
        "mangajanai_2x_2048p" => Ok("2x_MangaJaNai_2048p_V1_ESRGAN_95k_fp16.onnx"),
        "mangajanai_4x_1200p" => Ok("4x_MangaJaNai_1200p_V1_ESRGAN_70k_fp16.onnx"),
        "mangajanai_4x_1300p" => Ok("4x_MangaJaNai_1300p_V1_ESRGAN_75k_fp16.onnx"),
        "mangajanai_4x_1400p" => Ok("4x_MangaJaNai_1400p_V1_ESRGAN_105k_fp16.onnx"),
        "mangajanai_4x_1500p" => Ok("4x_MangaJaNai_1500p_V1_ESRGAN_105k_fp16.onnx"),
        "mangajanai_4x_1600p" => Ok("4x_MangaJaNai_1600p_V1_ESRGAN_70k_fp16.onnx"),
        "mangajanai_4x_1920p" => Ok("4x_MangaJaNai_1920p_V1_ESRGAN_105k_fp16.onnx"),
        "mangajanai_4x_2048p" => Ok("4x_MangaJaNai_2048p_V1_ESRGAN_70k_fp16.onnx"),
        _ => Err(anyhow!("unknown mImage ONNX model: {model_id}")),
    }
}

fn is_mangajanai_model_id(model_id: &str) -> bool {
    model_id.starts_with("mangajanai_")
}

fn model_output_scale(model_id: &str) -> u32 {
    if model_id == "denoise_realplksr" {
        1
    } else if model_id.starts_with("mangajanai_2x_") {
        2
    } else {
        4
    }
}

/// 模型瓦片尺寸解析（与 mImageViewer v5.11.0 `§1.948` `model_tile_size` 对齐）：
/// - MangaJaNai 在 192 瓦片下会导致网点出现灰色斑驳，全后端固定 2x=512、4x=256（重叠加宽保持 32）；
/// - RealPLKSR 为 256 固定输入；RealESR-General-v3 默认 512；其余常规模型默认 192。
fn resolve_tile_size(model_id: &str, fixed_tile: Option<usize>, requested_tile_size: u32) -> usize {
    if let Some(tile) = fixed_tile {
        return tile;
    }
    if model_id.starts_with("mangajanai_2x_") {
        return 512;
    }
    if model_id.starts_with("mangajanai_4x_") {
        return 256;
    }
    if requested_tile_size > 0 {
        return requested_tile_size.clamp(64, 512) as usize;
    }
    match model_id {
        "realesr_general_v3" => 512,
        "denoise_realplksr" => 256,
        _ => 192,
    }
}

/// 计算插入新会话前需要按 LRU 驱逐的 MangaJaNai 会话键列表。
/// 仅在插入新的 MangaJaNai 会话时触发，普通模型会话不受该上限影响。
fn mangajanai_eviction_keys<T, F>(
    entries: &HashMap<String, T>,
    incoming_is_mangajanai: bool,
    limit: usize,
    meta_of: F,
) -> Vec<String>
where
    F: Fn(&T) -> (bool, Instant),
{
    if !incoming_is_mangajanai {
        return Vec::new();
    }
    let keep = limit.saturating_sub(1);
    let mut manga_entries: Vec<(&String, Instant)> = entries
        .iter()
        .filter_map(|(k, v)| {
            let (is_manga, last_used) = meta_of(v);
            is_manga.then_some((k, last_used))
        })
        .collect();
    if manga_entries.len() <= keep {
        return Vec::new();
    }
    manga_entries.sort_by_key(|(_, last_used)| *last_used);
    let drop_count = manga_entries.len() - keep;
    manga_entries
        .into_iter()
        .take(drop_count)
        .map(|(k, _)| k.clone())
        .collect()
}

/// 每次超分请求维护最多 4 个可复用原始输出缓冲区，消除每块 Tile 反复 `Vec` 分配与释放。
struct RawBufferPool {
    return_rx: mpsc::Receiver<Vec<f32>>,
    minted: usize,
    limit: usize,
}

impl RawBufferPool {
    fn new(return_rx: mpsc::Receiver<Vec<f32>>, limit: usize) -> Self {
        Self {
            return_rx,
            minted: 0,
            limit: limit.max(1),
        }
    }

    fn acquire(&mut self, required_len: usize) -> Vec<f32> {
        let mut buf = if let Ok(reused) = self.return_rx.try_recv() {
            reused
        } else if self.minted < self.limit {
            self.minted += 1;
            Vec::with_capacity(required_len)
        } else {
            self.return_rx
                .recv()
                .unwrap_or_else(|_| Vec::with_capacity(required_len))
        };
        buf.clear();
        if buf.capacity() < required_len {
            buf.reserve(required_len - buf.capacity());
        }
        buf
    }
}

struct TileWork {
    tile_rect: TileRect,
    raw_buf: Vec<f32>,
    sw: usize,
    sh: usize,
    scale: u32,
}

fn input_tensor_is_fp16(session: &Session) -> bool {
    session.inputs().first().is_some_and(|input| {
        matches!(
            input.dtype(),
            ValueType::Tensor {
                ty: TensorElementType::Float16,
                ..
            }
        )
    })
}

fn extract_output_into_pooled_buffer(
    value: &ort::value::DynValue,
    tile: usize,
    expected_scale: u32,
    pool: &mut RawBufferPool,
) -> Result<(Vec<f32>, usize, usize, u32)> {
    let is_fp16 = matches!(
        value.dtype(),
        ValueType::Tensor {
            ty: TensorElementType::Float16,
            ..
        }
    );
    let (dims, required_values, sh, sw, s, mut raw_buf) = if is_fp16 {
        let (shape, raw) = value
            .try_extract_tensor::<half::f16>()
            .map_err(|e| anyhow!("output fp16: {e:?}"))?;
        let dims: Vec<i64> = shape.iter().copied().collect();
        let (sh, sw, s, required_values) =
            validate_output_shape(&dims, raw.len(), tile, expected_scale)?;
        let mut buf = pool.acquire(required_values);
        buf.extend(raw[..required_values].iter().map(|v| v.to_f32()));
        (dims, required_values, sh, sw, s, buf)
    } else {
        let (shape, raw) = value
            .try_extract_tensor::<f32>()
            .map_err(|e| anyhow!("output: {e:?}"))?;
        let dims: Vec<i64> = shape.iter().copied().collect();
        let (sh, sw, s, required_values) =
            validate_output_shape(&dims, raw.len(), tile, expected_scale)?;
        let mut buf = pool.acquire(required_values);
        buf.extend_from_slice(&raw[..required_values]);
        (dims, required_values, sh, sw, s, buf)
    };
    let _ = (dims, required_values);
    let _ = &mut raw_buf;
    Ok((raw_buf, sw, sh, s))
}

fn validate_output_shape(
    shape: &[i64],
    raw_len: usize,
    tile: usize,
    expected_scale: u32,
) -> Result<(usize, usize, u32, usize)> {
    if shape.len() < 4 || shape[1] < 3 || shape[2] <= 0 || shape[3] <= 0 {
        return Err(anyhow!("mImage output shape is not RGB NCHW: {shape:?}"));
    }
    let sh = shape[2] as usize;
    let sw = shape[3] as usize;
    let required_values = 3usize
        .checked_mul(sh)
        .and_then(|value| value.checked_mul(sw))
        .ok_or_else(|| anyhow!("mImage output shape is too large: {shape:?}"))?;
    if raw_len < required_values {
        return Err(anyhow!(
            "mImage output tensor is truncated: {raw_len} values, expected at least {required_values}"
        ));
    }
    let s = (sh / tile).max(1) as u32;
    if s != expected_scale {
        return Err(anyhow!(
            "mImage model returned {s}x, expected {expected_scale}x output"
        ));
    }
    Ok((sh, sw, s, required_values))
}

/// 按行区间并行就地融合单块 Tile 到目标 `RgbImage`：
/// 保持 Tile 累加顺序不变，不分配全图 float 权重缓冲，且不抢占 `local_core` 解码池。
fn blend_tile_into_rgb(
    pool: Option<&rayon::ThreadPool>,
    out: &mut ImageBuffer<Rgb<u8>, Vec<u8>>,
    out_w: u32,
    work: &TileWork,
) -> Result<()> {
    let x = work.tile_rect.x;
    let y = work.tile_rect.y;
    let tw = work.tile_rect.w as usize;
    let th = work.tile_rect.h as usize;
    let s = work.scale;
    let sw = work.sw;
    let sh = work.sh;
    let crop_w = tw * s as usize;
    let crop_h = th * s as usize;
    if crop_w > sw || crop_h > sh {
        return Err(anyhow!(
            "mImage output {sw}x{sh} is smaller than tile crop {crop_w}x{crop_h}"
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
    let row_bytes = out_w_usize * 3;
    let output_data = out.as_mut();
    let out_slice = &mut output_data[y_offset * row_bytes..(y_offset + crop_h) * row_bytes];
    let plane = sh * sw;
    let raw = &work.raw_buf;

    let blend_band = |first_dy: usize, band_slice: &mut [u8]| {
        for (local_y, out_row_full) in band_slice.chunks_exact_mut(row_bytes).enumerate() {
            let dy = first_dy + local_y;
            let wy = if has_top && dy < overlap_s {
                ((dy as f32 + 0.5) / ramp).clamp(0.0, 1.0)
            } else {
                1.0
            };
            let output_row = &mut out_row_full[x_offset * 3..(x_offset + crop_w) * 3];
            let offset = dy * sw;
            let red = &raw[offset..offset + crop_w];
            let green = &raw[plane + offset..plane + offset + crop_w];
            let blue = &raw[2 * plane + offset..2 * plane + offset + crop_w];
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
        }
    };

    if let Some(pool) = pool {
        let band_bytes = row_bytes * ROWS_PER_BAND;
        pool.install(|| {
            out_slice
                .par_chunks_mut(band_bytes)
                .enumerate()
                .for_each(|(band_idx, band_slice)| {
                    blend_band(band_idx * ROWS_PER_BAND, band_slice);
                });
        });
    } else {
        blend_band(0, out_slice);
    }

    Ok(())
}

fn run_model_on_rgb(
    rgb: &image::RgbImage,
    model_path: &str,
    model_id: &str,
    tile_size: u32,
) -> Result<(image::RgbImage, String)> {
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
    let incoming_is_mangajanai = is_mangajanai_model_id(model_id);
    let session_created = if !sessions.contains_key(&session_key) {
        if rossi_local_core::compute_budget::is_low_memory_budget() {
            // 单槽 LRU：低内存 Mac 上降噪与超分不同时常驻，先清旧会话再建新的。
            sessions.clear();
        } else {
            let prefix = format!("{model_path}:");
            sessions.retain(|key, _| !key.starts_with(&prefix));
            // 与 mImageViewer v5.10.1 对齐：MangaJaNai 会话最多保留 2 个（按 LRU 驱逐最旧）。
            let evict_keys = mangajanai_eviction_keys(
                &sessions,
                incoming_is_mangajanai,
                MANGAJANAI_SESSION_LIMIT,
                |cached| (cached.is_mangajanai, cached.last_used),
            );
            for key in evict_keys {
                sessions.remove(&key);
            }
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
                is_mangajanai: incoming_is_mangajanai,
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
    let is_fp16 = input_tensor_is_fp16(session);
    let fixed_tile = session
        .inputs()
        .first()
        .and_then(|input| input.dtype().tensor_shape())
        .and_then(|shape| shape.get(2).copied())
        .filter(|size| *size >= 64 && *size <= 512)
        .map(|size| size as usize);
    let tile = resolve_tile_size(model_id, fixed_tile, tile_size);
    let session_ms = session_start.elapsed().as_millis();
    let mut prepare_time = Duration::ZERO;
    let mut inference_time = Duration::ZERO;
    let mut yield_count = 0u32;
    let out_w = iw.saturating_mul(expected_scale);
    let out_h = ih.saturating_mul(expected_scale);
    let mut out = ImageBuffer::<Rgb<u8>, Vec<u8>>::new(out_w, out_h);
    let tiles = compute_tiles(iw, ih, tile as u32, TILE_OVERLAP);
    let tile_count = tiles.len();
    let cpu_pool = ai_cpu_pool();

    let (return_tx, return_rx) = mpsc::sync_channel::<Vec<f32>>(RAW_BUFFER_LIMIT);
    let mut buffer_pool = RawBufferPool::new(return_rx, RAW_BUFFER_LIMIT);

    let (merge_ms, blend_wait_ms) = std::thread::scope(|scope| -> Result<(u128, u128)> {
        let (tx, rx) = mpsc::sync_channel::<TileWork>(BLENDER_CHANNEL_CAPACITY);
        let out_ref = &mut out;
        let blender = scope.spawn(move || -> Result<Duration> {
            let mut merge_total = Duration::ZERO;
            while let Ok(work) = rx.recv() {
                let merge_start = Instant::now();
                blend_tile_into_rgb(cpu_pool, out_ref, out_w, &work)?;
                merge_total += merge_start.elapsed();
                // 最多只会有 4 个缓冲区，归还通道容量为 4，永不阻塞。
                let _ = return_tx.try_send(work.raw_buf);
            }
            Ok(merge_total)
        });

        let infer_result: Result<()> = (|| {
            for tile_rect in tiles {
                // tile 间协作让步：若前台交互式翻页解码正在进行，短暂让出 CPU/ANE 带宽。
                if rossi_local_core::compute_budget::yield_if_interactive_busy(
                    Duration::from_millis(80),
                ) {
                    yield_count += 1;
                }
                let prepare_start = Instant::now();
                let input = extract_tile(rgb, &tile_rect, tile as u32);
                let data = input
                    .as_slice()
                    .expect("upstream tile tensor is contiguous NCHW");
                let (raw_buf, sw, sh, s) = if is_fp16 {
                    let fp16: Vec<half::f16> =
                        data.iter().map(|v| half::f16::from_f32(*v)).collect();
                    let tensor = Tensor::from_array(([1usize, 3, tile, tile], fp16))
                        .map_err(|e| anyhow!("tensor fp16: {e:?}"))?;
                    prepare_time += prepare_start.elapsed();
                    let inference_start = Instant::now();
                    let outputs = session
                        .run(ort::inputs![tensor])
                        .map_err(|e| anyhow!("inference: {e:?}"))?;
                    let extracted = extract_output_into_pooled_buffer(
                        &outputs[0],
                        tile,
                        expected_scale,
                        &mut buffer_pool,
                    )?;
                    drop(outputs);
                    inference_time += inference_start.elapsed();
                    extracted
                } else {
                    let tensor = TensorRef::from_array_view(([1usize, 3, tile, tile], data))
                        .map_err(|e| anyhow!("tensor: {e:?}"))?;
                    prepare_time += prepare_start.elapsed();
                    let inference_start = Instant::now();
                    let outputs = session
                        .run(ort::inputs![tensor])
                        .map_err(|e| anyhow!("inference: {e:?}"))?;
                    let extracted = extract_output_into_pooled_buffer(
                        &outputs[0],
                        tile,
                        expected_scale,
                        &mut buffer_pool,
                    )?;
                    drop(outputs);
                    inference_time += inference_start.elapsed();
                    extracted
                };

                tx.send(TileWork {
                    tile_rect,
                    raw_buf,
                    sw,
                    sh,
                    scale: s,
                })
                .map_err(|_| anyhow!("mImage ONNX blender thread stopped unexpectedly"))?;
            }
            Ok(())
        })();

        let wait_start = Instant::now();
        drop(tx);
        let blender_result = blender
            .join()
            .map_err(|_| anyhow!("mImage ONNX blender thread panicked"))
            .and_then(|r| r);
        let wait_ms = wait_start.elapsed().as_millis();

        infer_result?;
        let merge_duration = blender_result?;
        Ok((merge_duration.as_millis(), wait_ms))
    })?;

    let summary = format!(
        "model={model_id} backend={ONNX_BACKEND} scale={expected_scale}x input={iw}x{ih} output={}x{} model_bytes={} tile={} (requested_tile={tile_size}) session={} tiles={tile_count} yields={yield_count} session_ms={session_ms} prepare_ms={} inference_ms={} merge_ms={merge_ms} blend_wait_ms={blend_wait_ms} run_ms={}",
        out.width(),
        out.height(),
        meta.len(),
        tile,
        if session_created { "created" } else { "cached" },
        prepare_time.as_millis(),
        inference_time.as_millis(),
        started.elapsed().as_millis(),
    );
    Ok((out, summary))
}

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

/// 按输入高度与倍率偏好选择 MangaJaNai V1 模型 ID（对齐 mImageViewer `v5.10.0`）。
pub(crate) fn select_mangajanai_model_id(image_height: u32, scale_mode: &str) -> &'static str {
    const IDS_2X: [&str; 7] = [
        "mangajanai_2x_1200p",
        "mangajanai_2x_1300p",
        "mangajanai_2x_1400p",
        "mangajanai_2x_1500p",
        "mangajanai_2x_1600p",
        "mangajanai_2x_1920p",
        "mangajanai_2x_2048p",
    ];
    const IDS_4X: [&str; 7] = [
        "mangajanai_4x_1200p",
        "mangajanai_4x_1300p",
        "mangajanai_4x_1400p",
        "mangajanai_4x_1500p",
        "mangajanai_4x_1600p",
        "mangajanai_4x_1920p",
        "mangajanai_4x_2048p",
    ];
    const HEIGHTS: [u32; 7] = [1200, 1300, 1400, 1500, 1600, 1920, 2048];
    let band = HEIGHTS
        .iter()
        .enumerate()
        .min_by_key(|(_, h)| h.abs_diff(image_height))
        .map(|(i, _)| i)
        .unwrap_or(0);
    let use_2x = match scale_mode {
        "x2" | "2x" => true,
        "x4" | "4x" => false,
        _ => image_height >= 1080,
    };
    if use_2x { IDS_2X[band] } else { IDS_4X[band] }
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
mod tests {
    use std::path::PathBuf;
    use std::sync::mpsc;

    use image::{ImageBuffer, Rgb};
    use rossi_local_core::ai_tiles::compute_tiles;

    use super::{
        RawBufferPool, TILE_OVERLAP, TileWork, blend_tile_into_rgb, decode_input,
        is_near_monochrome_rgb, model_kind_file, model_output_scale, select_mangajanai_model_id,
    };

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
    fn upscalers_remain_four_x_and_mangajanai_matches_scale() {
        for id in [
            "realcugan_4x",
            "realesrgan_anime6b",
            "realesrgan_x4plus",
            "realesr_general_v3",
            "nmkd_siax_4x",
            "mangajanai_4x_1200p",
            "mangajanai_4x_2048p",
        ] {
            assert!(model_kind_file(id).is_ok());
            assert_eq!(model_output_scale(id), 4);
        }
        for id in ["mangajanai_2x_1200p", "mangajanai_2x_2048p"] {
            assert!(model_kind_file(id).is_ok());
            assert_eq!(model_output_scale(id), 2);
        }
    }

    #[test]
    fn parallel_row_band_blend_matches_serial_exactly() {
        let pool = rayon::ThreadPoolBuilder::new()
            .num_threads(3)
            .build()
            .unwrap();
        let (iw, ih, tile, scale) = (260u32, 240u32, 192u32, 4u32);
        let out_w = iw * scale;
        let out_h = ih * scale;
        let tiles = compute_tiles(iw, ih, tile, TILE_OVERLAP);
        assert!(tiles.len() >= 4);

        let mut serial_out = ImageBuffer::<Rgb<u8>, Vec<u8>>::new(out_w, out_h);
        let mut parallel_out = ImageBuffer::<Rgb<u8>, Vec<u8>>::new(out_w, out_h);
        let sw = (tile * scale) as usize;
        let sh = sw;
        let plane = sw * sh;

        for (idx, rect) in tiles.into_iter().enumerate() {
            let raw_buf: Vec<f32> = (0..3 * plane)
                .map(|i| (((i * 17 + idx * 53) % 256) as f32) / 255.0)
                .collect();
            let work = TileWork {
                tile_rect: rect,
                raw_buf,
                sw,
                sh,
                scale,
            };
            blend_tile_into_rgb(None, &mut serial_out, out_w, &work).unwrap();
            blend_tile_into_rgb(Some(&pool), &mut parallel_out, out_w, &work).unwrap();
        }
        assert_eq!(serial_out.as_raw(), parallel_out.as_raw());
    }

    #[test]
    fn raw_buffer_pool_caps_at_four_and_reuses_buffers() {
        let (tx, rx) = mpsc::sync_channel::<Vec<f32>>(4);
        let mut pool = RawBufferPool::new(rx, 4);
        let mut held = Vec::new();
        for i in 0..4 {
            let mut b = pool.acquire(128);
            b.push(i as f32);
            held.push(b);
        }
        assert_eq!(pool.minted, 4);
        for b in held {
            tx.try_send(b).unwrap();
        }
        for _ in 0..10 {
            let b = pool.acquire(128);
            assert_eq!(pool.minted, 4);
            tx.try_send(b).unwrap();
        }
    }

    #[test]
    fn near_monochrome_detection_distinguishes_tinted_bw_from_color() {
        let tinted_bw = image::RgbImage::from_fn(64, 64, |x, _| {
            let v = (x * 4).min(240) as u8;
            // Warm yellowed manga paper tint along one axis
            image::Rgb([v, (v as f32 * 0.96) as u8, (v as f32 * 0.88) as u8])
        });
        assert!(is_near_monochrome_rgb(&tinted_bw, 12));

        let colored = image::RgbImage::from_fn(64, 64, |x, y| {
            if x < 32 {
                image::Rgb([220, 30, 30])
            } else if y < 32 {
                image::Rgb([30, 210, 40])
            } else {
                image::Rgb([40, 60, 230])
            }
        });
        assert!(!is_near_monochrome_rgb(&colored, 12));
    }

    #[test]
    fn mangajanai_model_selection_follows_height_and_scale() {
        assert_eq!(
            select_mangajanai_model_id(900, "auto"),
            "mangajanai_4x_1200p"
        );
        assert_eq!(
            select_mangajanai_model_id(1520, "auto"),
            "mangajanai_2x_1500p"
        );
        assert_eq!(
            select_mangajanai_model_id(1520, "4x"),
            "mangajanai_4x_1500p"
        );
        assert_eq!(
            select_mangajanai_model_id(1980, "2x"),
            "mangajanai_2x_1920p"
        );
    }

    #[test]
    fn mangajanai_tile_size_is_fixed_for_halftone_quality_and_other_models_unchanged() {
        for id in [
            "mangajanai_2x_1200p",
            "mangajanai_2x_1300p",
            "mangajanai_2x_1400p",
            "mangajanai_2x_1500p",
            "mangajanai_2x_1600p",
            "mangajanai_2x_1920p",
            "mangajanai_2x_2048p",
        ] {
            assert_eq!(super::resolve_tile_size(id, None, 0), 512);
            assert_eq!(super::resolve_tile_size(id, None, 192), 512);
        }
        for id in [
            "mangajanai_4x_1200p",
            "mangajanai_4x_1300p",
            "mangajanai_4x_1400p",
            "mangajanai_4x_1500p",
            "mangajanai_4x_1600p",
            "mangajanai_4x_1920p",
            "mangajanai_4x_2048p",
        ] {
            assert_eq!(super::resolve_tile_size(id, None, 0), 256);
            assert_eq!(super::resolve_tile_size(id, None, 192), 256);
        }
        assert_eq!(super::resolve_tile_size("realesr_general_v3", None, 0), 512);
        assert_eq!(super::resolve_tile_size("denoise_realplksr", None, 0), 256);
        assert_eq!(super::resolve_tile_size("realcugan_4x", None, 0), 192);
        assert_eq!(super::resolve_tile_size("realcugan_4x", None, 320), 320);
        assert_eq!(
            super::resolve_tile_size("mangajanai_2x_1200p", Some(384), 0),
            384
        );
    }

    #[test]
    fn mangajanai_session_lru_caps_at_two_without_evicting_ordinary_sessions() {
        let t0 = std::time::Instant::now();
        let t1 = t0 + std::time::Duration::from_secs(1);
        let t2 = t0 + std::time::Duration::from_secs(2);
        let mut entries = std::collections::HashMap::new();
        entries.insert("ordinary".to_string(), (false, t0));
        entries.insert("manga_old".to_string(), (true, t1));
        entries.insert("manga_new".to_string(), (true, t2));

        // 插入第 3 个 MangaJaNai 模型时，只驱逐最旧的 MangaJaNai 会话，不碰普通模型。
        let evict =
            super::mangajanai_eviction_keys(&entries, true, super::MANGAJANAI_SESSION_LIMIT, |v| {
                *v
            });
        assert_eq!(evict, vec!["manga_old".to_string()]);

        // 插入普通模型时，不驱逐任何 MangaJaNai 会话。
        let evict_ordinary = super::mangajanai_eviction_keys(
            &entries,
            false,
            super::MANGAJANAI_SESSION_LIMIT,
            |v| *v,
        );
        assert!(evict_ordinary.is_empty());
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

    #[test]
    #[ignore = "benchmarks single-page ONNX upscale timing"]
    fn onnx_pipeline_bench() {
        let dir = tempfile::tempdir().unwrap();
        let model_src = PathBuf::from(env!("CARGO_MANIFEST_DIR"))
            .join("../vendor/mimageviewer/models/realcugan_4x_conservative.onnx");
        let model_dst = dir.path().join("realcugan_4x_conservative.onnx");
        std::fs::copy(&model_src, &model_dst).unwrap();

        let img = image::RgbImage::from_fn(1024, 1536, |x, y| {
            image::Rgb([
                ((x * 3 + y) % 256) as u8,
                ((x + y * 5) % 256) as u8,
                ((x ^ y) % 256) as u8,
            ])
        });
        let model_path = model_dst.to_str().unwrap();
        let (_, warm) = super::run_model_on_rgb(&img, model_path, "realcugan_4x", 0).unwrap();
        eprintln!("WARMUP: {warm}");
        let (_, run1) = super::run_model_on_rgb(&img, model_path, "realcugan_4x", 0).unwrap();
        eprintln!("CACHED: {run1}");
    }
}
