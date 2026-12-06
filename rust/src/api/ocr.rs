//! OCR 链路的桥接入口（ADR-0018）。
//!
//! **分工**（ADR-0018 §决定 3 与 §决定 7）：Rust 只管像素与几何 —— 检测 / 识别 / 聚块 / 擦字；
//! 翻译走 Dart 侧的 `WindHttp`（不把 LLM 或 NMT 塞进 Rust），译文绘制也留在 Dart
//! （复用 Flutter 的 CJK 整形）。所以这里暴露的是「给我这一页的块与原文 + 一张擦干净的底图」，
//! 而不是「给我译文」。
//!
//! 模型路径由调用方给：权重**不随包**（§决定 5），首下与目录管理在 Dart 侧。

use crate::api::ocr_sessions;
use anyhow::{Context, Result, anyhow};
use flutter_rust_bridge::frb;
use rossi_ocr_core::{
    Ep, GroupParams, Rect, drop_container_blocks, group_boxes, mask_from_blocks, stage_ep_plan,
    suppress_contained_horizontal_blocks, trim_ruby_bands,
};
use std::time::Instant;

/// 四个模型文件的路径。检测件与识别件分别来自各自的模型仓库，见 `REFERENCE_RESEARCH.md` §8.6.1。
pub struct OcrModelPaths {
    pub det: String,
    pub encoder: String,
    pub decoder: String,
    pub vocab: String,
}

/// 一个文本块。`quad` 是 8 个数（左上 / 右上 / 右下 / 左下，原图像素坐标）。
pub struct OcrBlock {
    pub quad: Vec<f32>,
    /// 按**列优先读序**拼好的原文（右→左、列内上→下）。
    pub text: String,
    /// 组成该块的检测框数量，用来判断这一块是否由多列拼成。
    pub boxes: u32,
    /// 识别是否因达到上限被截断 —— 截断的文本应在上层标为可疑。
    pub truncated: bool,
}

/// 三段各自**实际生效**的 EP（Rust 侧 `resolve` 之后的值，不是请求值）。
///
/// 为什么要它：`ep = auto` 时三段本来就该各走各的（Windows 上检测 CPU、
/// 识别与擦字 DirectML），只回报请求值等于什么都没说；而「选了 GPU 就不许偷偷用 CPU」
/// 这条纪律要成立，界面必须能核对**跑起来的那条**。
pub struct OcrStageEps {
    pub detect: String,
    pub recognize: String,
    /// 没跑擦字（掩膜为空、或没给擦字模型）时是 `None` —— 界面显示「未跑」，
    /// 别让它看着像「跑了但用了 cpu」。
    pub inpaint: Option<String>,
}

/// 一页的分析结果。耗时字段的单位是毫秒。
pub struct OcrPageResult {
    pub blocks: Vec<OcrBlock>,
    pub page_width: u32,
    pub page_height: u32,
    pub detect_ms: u64,
    pub recognize_ms: u64,
    pub inpaint_ms: u64,
    /// 擦干净的底图（仅在给了 `erased_output` 时写出）。译文要画在这张图上。
    pub erased_path: Option<String>,
    /// 这三段各自动用了哪条 EP。从各组件身上读回来（它们存的是 resolve 之后的值）。
    pub stage_eps: OcrStageEps,
}

/// 设置页要显示的「本机三段落点」。每段 `None` = 本平台构建里没注册这条 EP，
/// 真跑会在建会话时报错（不静默退回 CPU）。
pub struct OcrStageEpPlan {
    pub detect: Option<String>,
    pub recognize: Option<String>,
    pub inpaint: Option<String>,
}

/// 把「请求的 EP」翻译成「本机三段各自会用哪条」。纯函数：不读模型、不建会话。
///
/// 与 [`ocr_analyze_page`] 回报实际值用的是**同一把尺子**（`ocr_core::stage_ep_plan`），
/// 所以设置页说「将用 directml」与冒烟页说「实际用了 directml」不会各说各话。
#[frb(sync)]
pub fn ocr_stage_ep_plan(ep: String) -> Result<OcrStageEpPlan> {
    let plan = stage_ep_plan(Ep::parse(&ep)?);
    Ok(OcrStageEpPlan {
        detect: plan.detect.map(|e| e.label().to_string()),
        recognize: plan.recognize.map(|e| e.label().to_string()),
        inpaint: plan.inpaint.map(|e| e.label().to_string()),
    })
}

/// 交还 OCR 会话占的内存。三个会话常驻约 670 MB（encoder 343.5 + decoder 117.5 +
/// 擦字 206.3 + 检测 4.7，`ls -l` 现读），不是可以随手占着的东西。
///
/// 调用时机由 Dart 侧的 `OcrService.releaseSessions()` 决定：**退出阅读器**时交还，
/// 换章不交（人还在读，下一张多半还要译，那 2 s 省得下来）。
/// 代价是离开后第一次建页要重新加载权重 —— 那笔本来就该付。
#[frb(sync)]
pub fn ocr_release_sessions() {
    ocr_sessions::release_sessions();
}

fn analyze_rgb_page(
    page: &image::RgbImage,
    models: &OcrModelPaths,
    ep: Ep,
    inpaint_model: Option<&str>,
    erased_output: Option<String>,
    max_new_tokens: Option<u32>,
) -> Result<OcrPageResult> {
    let (page_w, page_h) = page.dimensions();
    let key = ocr_sessions::session_key(models, ep, inpaint_model);
    ocr_sessions::with_sessions(&key, models, ep, inpaint_model, |sessions| {
        let detector = &mut sessions.detector;
        let ep_detect = detector.ep().label().to_string();
        let detection = detector.detect(page)?;
        let detect_ms =
            (detection.preprocess_ms + detection.infer_ms + detection.postprocess_ms) as u64;

        let recognizer = &mut sessions.recognizer;
        if let Some(n) = max_new_tokens {
            recognizer.set_max_new_tokens(n as usize);
        }
        let ep_recognize = recognizer.ep().label().to_string();

        let is_ctc = recognizer.is_ctc();
        let recognize_start = Instant::now();
        let mut texts: Vec<(String, bool)> = Vec::with_capacity(detection.boxes.len());
        for b in &detection.boxes {
            // 框间协作让步：前台交互式翻页解码活跃时短暂让出算力，不阻塞翻页。
            rossi_local_core::compute_budget::yield_if_interactive_busy(
                std::time::Duration::from_millis(80),
            );
            let mut rect = Rect::from_quad(&b.quad);
            if is_ctc {
                // ADR-0025 Phase 1：CTC 逐列识别前用跨轴墨迹投影剥离贴边振假名带。
                let is_vertical = rect.height() > rect.width() * 1.25;
                rect = trim_ruby_bands(page, rect, is_vertical);
            }
            let crop = crop_with_pad(page, rect.left, rect.top, rect.right, rect.bottom, CROP_PAD);
            if crop.width() == 0 || crop.height() == 0 {
                texts.push((String::new(), false));
                continue;
            }
            let r = recognizer.recognize(&crop)?;
            texts.push((r.text, r.truncated));
        }
        let recognize_ms = recognize_start.elapsed().as_millis() as u64;

        let blocks_raw = group_boxes(&detection.boxes, &GroupParams::default());
        let raw_texts: Vec<String> = blocks_raw
            .iter()
            .map(|blk| {
                blk.order_reading(&detection.boxes)
                    .iter()
                    .filter_map(|m| texts.get(*m))
                    .map(|(t, _)| t.as_str())
                    .collect()
            })
            .collect();
        let raw_scores: Vec<f32> = blocks_raw
            .iter()
            .map(|blk| {
                blk.members
                    .iter()
                    .filter_map(|m| detection.boxes.get(*m))
                    .map(|b| b.score)
                    .fold(0.0f32, f32::max)
            })
            .collect();

        // ADR-0025 Phase 1：先剔除包含 ≥2 个叶子块的容器父块，再做横排文本包含去重，
        // 让译文块与擦字掩膜共享净化后的块集，避免叠框重影。
        let stage1_idx = drop_container_blocks(&blocks_raw, &detection.boxes, &raw_texts);
        let stage1_blocks: Vec<_> = stage1_idx.iter().map(|&i| blocks_raw[i].clone()).collect();
        let stage1_scores: Vec<f32> = stage1_idx.iter().map(|&i| raw_scores[i]).collect();
        let stage1_texts: Vec<String> = stage1_idx.iter().map(|&i| raw_texts[i].clone()).collect();
        let stage2_idx =
            suppress_contained_horizontal_blocks(&stage1_blocks, &stage1_scores, &stage1_texts);

        let final_blocks_raw: Vec<_> = stage2_idx
            .iter()
            .map(|&i| stage1_blocks[i].clone())
            .collect();
        let blocks: Vec<OcrBlock> = stage2_idx
            .iter()
            .map(|&i| {
                let blk = &stage1_blocks[i];
                let ordered = blk.order_reading(&detection.boxes);
                let truncated = ordered
                    .iter()
                    .filter_map(|m| texts.get(*m))
                    .any(|(_, trunc)| *trunc);
                OcrBlock {
                    quad: blk.quad.0.iter().flat_map(|p| [p[0], p[1]]).collect(),
                    text: stage1_texts[i].clone(),
                    boxes: blk.members.len() as u32,
                    truncated,
                }
            })
            .collect();

        let mut inpaint_ms = 0u64;
        let mut erased_path = None;
        let mut ep_inpaint = None;
        if let Some(inpaint_path) = inpaint_model {
            let out = erased_output
                .clone()
                .ok_or_else(|| anyhow!("给了擦字模型就必须给输出路径"))?;
            let mask = mask_from_blocks(&final_blocks_raw, page_w, page_h, ERASE_MASK_DILATE_PX);
            if mask.iter().any(|v| *v > 0) {
                rossi_local_core::compute_budget::yield_if_interactive_busy(
                    std::time::Duration::from_millis(80),
                );
                // 低内存模式下擦字会话未预加载，此处按需加载；回调结束后由 with_sessions 立即释放。
                if sessions.inpaint.is_none() {
                    let loaded = rossi_ocr_core::Inpainter::from_file(
                        std::path::Path::new(inpaint_path),
                        ep,
                    )
                    .with_context(|| format!("按需建擦字会话失败：{inpaint_path}"))?;
                    sessions.inpaint = Some((inpaint_path.to_string(), loaded));
                }
                let (_, inpainter) = sessions
                    .inpaint
                    .as_mut()
                    .ok_or_else(|| anyhow!("会话缓存里没有擦字会话（内部逻辑错了）"))?;
                ep_inpaint = Some(inpainter.ep().label().to_string());
                let erased = inpainter.inpaint(page, &mask)?;
                inpaint_ms = (erased.preprocess_ms + erased.infer_ms + erased.composite_ms) as u64;
                erased
                    .image
                    .save(&out)
                    .with_context(|| format!("写擦字结果失败：{out}"))?;
                erased_path = Some(out);
            }
        }

        Ok(OcrPageResult {
            blocks,
            page_width: page_w,
            page_height: page_h,
            detect_ms,
            recognize_ms,
            inpaint_ms,
            erased_path,
            stage_eps: OcrStageEps {
                detect: ep_detect,
                recognize: ep_recognize,
                inpaint: ep_inpaint,
            },
        })
    })
}

/// 检测 → 识别 → 聚块（→ 可选擦字）。**不做翻译**，也不画字。
///
/// `ep` 取 `auto` / `cpu` / `coreml` / `directml`。**默认 `auto` = 按「平台 + 哪一段模型」选**
/// （Windows 上识别与擦字走 DirectML、检测走 CPU；其余平台走 CPU —— 数字见
/// `docs/REFERENCE_RESEARCH.md` §8.6.3）。显式选了不支持的不静默退回 CPU
/// （ADR-0018 §决定 3.1 的实测结论）。
#[frb]
pub async fn ocr_analyze_page(
    image_path: String,
    models: OcrModelPaths,
    ep: String,
    inpaint_model: Option<String>,
    erased_output: Option<String>,
    max_new_tokens: Option<u32>,
) -> Result<OcrPageResult> {
    tokio::task::spawn_blocking(move || {
        let ep = Ep::parse(&ep)?;
        let raw_bytes =
            std::fs::read(&image_path).with_context(|| format!("读图失败：{image_path}"))?;
        let pixels = rossi_local_core::decode::decode_rgba(&raw_bytes)
            .with_context(|| format!("解码失败：{image_path}"))?;
        let mut rgb = Vec::with_capacity((pixels.width as usize) * (pixels.height as usize) * 3);
        for px in pixels.rgba.chunks_exact(4) {
            rgb.extend_from_slice(&px[..3]);
        }
        let page = image::RgbImage::from_raw(pixels.width, pixels.height, rgb)
            .ok_or_else(|| anyhow!("OCR 像素尺寸不匹配: {}x{}", pixels.width, pixels.height))?;
        analyze_rgb_page(
            &page,
            &models,
            ep,
            inpaint_model.as_deref(),
            erased_output,
            max_new_tokens,
        )
    })
    .await
    .context("OCR 分析任务 panic")?
}

/// 本地会话直读版 OCR：直接从已打开的 `LocalSource` 偏移读取并原生解码（支持 CBZ/CBR/JXL/AVIF），
/// 无需先由 Dart 侧落盘临时 PNG。
#[frb]
pub async fn ocr_analyze_local_page(
    session_id: u64,
    page_index: u32,
    models: OcrModelPaths,
    ep: String,
    inpaint_model: Option<String>,
    erased_output: Option<String>,
    max_new_tokens: Option<u32>,
) -> Result<OcrPageResult> {
    let source = crate::api::local::session(session_id)?;
    tokio::task::spawn_blocking(move || {
        let ep = Ep::parse(&ep)?;
        let pixels = source.page_pixels(page_index as usize)?;
        let mut rgb = Vec::with_capacity((pixels.width as usize) * (pixels.height as usize) * 3);
        for px in pixels.rgba.chunks_exact(4) {
            rgb.extend_from_slice(&px[..3]);
        }
        let page = image::RgbImage::from_raw(pixels.width, pixels.height, rgb)
            .ok_or_else(|| anyhow!("OCR 像素尺寸不匹配: {}x{}", pixels.width, pixels.height))?;
        analyze_rgb_page(
            &page,
            &models,
            ep,
            inpaint_model.as_deref(),
            erased_output,
            max_new_tokens,
        )
    })
    .await
    .context("OCR 本地会话分析任务 panic")?
}

/// 识别时的裁剪外扩：实测 6 px 才能把竖排末字（「出てきなさい」）补全，见 §8.6.6。
const CROP_PAD: i32 = 6;

/// 擦字掩膜的外扩。分析这一条入口用它，气泡填色的 Dart 侧也按同一个值外扩：
/// 同一个 `dilate_px` 才能保证「叠层补擦出来的底」与「烘焙那一路擦出来的底」是同一张，
/// 分两处写字面量就会在调这个旋钮时悄悄擦得不一样。
const ERASE_MASK_DILATE_PX: i32 = 3;

fn crop_with_pad(
    img: &image::RgbImage,
    x0: f32,
    y0: f32,
    x1: f32,
    y1: f32,
    pad: i32,
) -> image::RgbImage {
    let (w, h) = (img.width() as i32, img.height() as i32);
    let xs = (x0 as i32 - pad).clamp(0, w);
    let ys = (y0 as i32 - pad).clamp(0, h);
    let xe = (x1 as i32 + pad).clamp(0, w);
    let ye = (y1 as i32 + pad).clamp(0, h);
    if xe <= xs || ye <= ys {
        return image::RgbImage::new(0, 0);
    }
    image::imageops::crop_imm(
        img,
        xs as u32,
        ys as u32,
        (xe - xs) as u32,
        (ye - ys) as u32,
    )
    .to_image()
}
