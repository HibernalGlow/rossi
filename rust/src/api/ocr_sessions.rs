//! OCR 三个模型会话的**跨页复用**与低内存生命周期管理。
//!
//! - 正常内存环境：复用 det + rec + inpaint，省去每页 1.8–2.5 s 建会话开销；
//! - 低内存预算环境（如 16 GB Mac）：
//!   1. 启用 60 秒空闲自动清扫，停止翻页后自动释放 460–670 MB 权重；
//!   2. 与超分会话通过 `compute_budget` 互斥，超分运行时先释放 OCR 会话；
//!   3. 206 MB 的 LaMa 擦字会话按需加载、用完即丢，不再长期常驻。

use crate::api::ocr::OcrModelPaths;
use anyhow::{Context, Result};
use rossi_local_core::compute_budget::{self, AiWorkload};
use rossi_ocr_core::{CtcRecognizer, Detector, Ep, Inpainter, Recognition, Recognizer};
use std::fs;
use std::path::Path;
use std::sync::{Mutex, OnceLock};
use std::time::{Duration, Instant};

/// 空闲多久后自动回收 OCR 会话。
#[cfg(any(target_os = "macos", target_os = "ios"))]
const OCR_SESSION_IDLE_TTL: Duration = Duration::from_secs(60);
#[cfg(not(any(target_os = "macos", target_os = "ios")))]
const OCR_SESSION_IDLE_TTL: Duration = Duration::from_secs(5 * 60);

/// 识别器会话抽象（ADR-0025 Phase 1）：
/// - `models.decoder` 为空时走轻量 CTC（~21 MB，如 `Kellenok/PP-OCRv6_manga v0.3`）；
/// - 否则走既有自回归 `manga-ocr`（~441 MB，完全向后兼容）。
pub(crate) enum RecognizerSession {
    Seq2Seq(Recognizer),
    Ctc(CtcRecognizer),
}

impl RecognizerSession {
    pub(crate) fn ep(&self) -> Ep {
        match self {
            Self::Seq2Seq(r) => r.ep(),
            Self::Ctc(r) => r.ep(),
        }
    }

    pub(crate) fn is_ctc(&self) -> bool {
        matches!(self, Self::Ctc(_))
    }

    pub(crate) fn set_max_new_tokens(&mut self, n: usize) {
        if let Self::Seq2Seq(r) = self {
            r.set_max_new_tokens(n);
        }
    }

    pub(crate) fn recognize(&mut self, crop: &image::RgbImage) -> Result<Recognition> {
        match self {
            Self::Seq2Seq(r) => r.recognize(crop),
            Self::Ctc(r) => r.recognize(crop),
        }
    }
}

pub(crate) struct Sessions {
    key: String,
    last_used: Instant,
    pub(crate) detector: Detector,
    pub(crate) recognizer: RecognizerSession,
    /// `(键, 会话)`。低内存模式下在擦字结束后会立即置 `None` 释放 206 MB+ 内存。
    pub(crate) inpaint: Option<(String, Inpainter)>,
}

impl Sessions {
    fn new(models: &OcrModelPaths, ep: Ep, key: String, inpaint: Option<&str>) -> Result<Self> {
        let defer_inpaint = compute_budget::is_low_memory_budget();
        let recognizer = if models.decoder.trim().is_empty() {
            RecognizerSession::Ctc(
                CtcRecognizer::from_files(Path::new(&models.encoder), Path::new(&models.vocab), ep)
                    .with_context(|| format!("建 CTC 识别会话失败：{}", models.encoder))?,
            )
        } else {
            RecognizerSession::Seq2Seq(
                Recognizer::from_files(
                    Path::new(&models.encoder),
                    Path::new(&models.decoder),
                    Path::new(&models.vocab),
                    ep,
                )
                .with_context(|| format!("建识别会话失败：{}", models.encoder))?,
            )
        };
        Ok(Self {
            detector: Detector::from_file(Path::new(&models.det), ep)
                .with_context(|| format!("建检测会话失败：{}", models.det))?,
            recognizer,
            inpaint: if defer_inpaint {
                None
            } else {
                match inpaint {
                    Some(p) => Some((
                        p.to_string(),
                        Inpainter::from_file(Path::new(p), ep)
                            .with_context(|| format!("建擦字会话失败：{p}"))?,
                    )),
                    None => None,
                }
            },
            key,
            last_used: Instant::now(),
        })
    }
}

static CACHE: Mutex<Option<Sessions>> = Mutex::new(None);
static HOOK_REGISTERED: OnceLock<()> = OnceLock::new();
static SWEEPER_RUNNING: Mutex<bool> = Mutex::new(false);

fn ensure_eviction_hook() {
    HOOK_REGISTERED.get_or_init(|| {
        compute_budget::register_eviction_hook(AiWorkload::Ocr, release_sessions);
    });
}

fn ensure_idle_sweeper() {
    let mut running = SWEEPER_RUNNING.lock().unwrap_or_else(|e| e.into_inner());
    if *running {
        return;
    }
    *running = true;
    drop(running);

    let _ = std::thread::Builder::new()
        .name("rossi-ocr-session-sweeper".to_string())
        .spawn(|| {
            loop {
                std::thread::sleep(Duration::from_secs(20));
                let mut guard = CACHE.lock().unwrap_or_else(|e| e.into_inner());
                let should_evict = guard
                    .as_ref()
                    .map(|s| s.last_used.elapsed() > OCR_SESSION_IDLE_TTL)
                    .unwrap_or(false);
                if should_evict {
                    *guard = None;
                    log::info!("OCR sessions evicted after idle {:?}", OCR_SESSION_IDLE_TTL);
                }
                if guard.is_none() {
                    let mut running = SWEEPER_RUNNING.lock().unwrap_or_else(|e| e.into_inner());
                    *running = false;
                    break;
                }
            }
        });
}

/// 一个文件的可辨识指纹：路径 + 字节数 + mtime。
fn stamp(path: &str) -> String {
    match fs::metadata(path) {
        Ok(m) => {
            let mt = m
                .modified()
                .map(|t| {
                    t.duration_since(std::time::UNIX_EPOCH)
                        .map(|d| d.as_secs())
                        .unwrap_or(0)
                })
                .unwrap_or(0);
            format!("{path}:{}:{mt}", m.len())
        }
        Err(_) => format!("{path}:unreadable"),
    }
}

pub(crate) fn session_key(models: &OcrModelPaths, ep: Ep, inpaint: Option<&str>) -> String {
    format!(
        "ep={}|det={}|enc={}|dec={}|vocab={}|inpaint={}",
        ep.label(),
        stamp(&models.det),
        stamp(&models.encoder),
        stamp(&models.decoder),
        stamp(&models.vocab),
        inpaint.map(stamp).unwrap_or_else(|| "-".to_string()),
    )
}

/// 取（必要时重建）会话，并在**持锁期间**跑完这一次建页。
///
/// 在低内存预算环境下会先通知超分释放常驻会话，并在回调结束后按需释放 206 MB 的擦字会话。
pub(crate) fn with_sessions<T>(
    key: &str,
    models: &OcrModelPaths,
    ep: Ep,
    inpaint: Option<&str>,
    f: impl FnOnce(&mut Sessions) -> Result<T>,
) -> Result<T> {
    ensure_eviction_hook();
    // 先释放超分常驻会话，避免 16 GB Mac 上超分与 OCR 同时驻留。
    compute_budget::claim_ai_workload(AiWorkload::Ocr);

    let mut guard = CACHE.lock().unwrap_or_else(|e| e.into_inner());
    if guard.as_ref().map(|s| s.key != key).unwrap_or(true) {
        *guard = None;
        *guard = Some(Sessions::new(models, ep, key.to_string(), inpaint)?);
        ensure_idle_sweeper();
    }
    let sessions = guard
        .as_mut()
        .ok_or_else(|| anyhow::anyhow!("会话缓存为空（内部逻辑错了）"))?;
    sessions.last_used = Instant::now();
    let res = f(sessions);
    sessions.last_used = Instant::now();
    // 低内存预算模式下不常驻 206 MB 的 LaMa 擦字模型，用完即还。
    if compute_budget::is_low_memory_budget() {
        sessions.inpaint = None;
    }
    res
}

/// 主动交还 OCR 会话占用的内存。
pub(crate) fn release_sessions() {
    let mut guard = CACHE.lock().unwrap_or_else(|e| e.into_inner());
    *guard = None;
}
