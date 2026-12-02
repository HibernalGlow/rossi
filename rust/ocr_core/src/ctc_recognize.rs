//! 轻量漫画 CTC 文字识别器（适配 PP-OCRv6 Manga ONNX，Apache-2.0）。
//!
//! 相比 ViT+BERT 自回归的 `manga-ocr`（~461 MB 裸权重、逐 token O(n²) 解码），
//! PP-OCRv6 Manga CTC 识别器仅约 10.7 MB（FP16）/ 21 MB（Small），单次前向即可输出整行文字，
//! 在 16 GB Mac 低内存预算下可将 OCR 常驻内存压低一个数量级，为超分与预翻译腾出充足余量。

use crate::recognize::Recognition;
use crate::session::{Ep, Stage, build_session};
use anyhow::{Context, Result, anyhow};
use image::{RgbImage, imageops::FilterType};
use ort::session::Session;
use ort::value::TensorRef;
use std::path::Path;
use std::time::Instant;

/// PP-OCRv6 / PP-OCRv4 标准识别输入高度。
pub const DEFAULT_IMG_HEIGHT: u32 = 48;
/// 单行最大缩放宽度，防止极端长条框撑爆单次激活内存。
pub const DEFAULT_MAX_WIDTH: u32 = 1024;
const IMAGE_MEAN: f32 = 0.5;
const IMAGE_STD: f32 = 0.5;

#[derive(Clone, Copy, Debug)]
pub struct CtcConfig {
    pub img_height: u32,
    pub max_width: u32,
    /// 当 `crop.height > crop.width * vertical_aspect_ratio` 时视为日漫竖排文本，
    /// 推理前自动逆时针旋转 90° 为横排。
    pub vertical_aspect_ratio: f32,
}

impl Default for CtcConfig {
    fn default() -> Self {
        Self {
            img_height: DEFAULT_IMG_HEIGHT,
            max_width: DEFAULT_MAX_WIDTH,
            vertical_aspect_ratio: 1.5,
        }
    }
}

pub struct CtcRecognizer {
    session: Session,
    /// 下标 0 保留给 CTC blank，字典第 i 行对应类别 `i + 1`。
    charset: Vec<String>,
    config: CtcConfig,
    ep: Ep,
}

impl CtcRecognizer {
    pub fn from_files(model: &Path, dict: &Path, ep: Ep) -> Result<Self> {
        Self::from_files_with_config(model, dict, ep, 4, CtcConfig::default())
    }

    pub fn from_files_with_config(
        model: &Path,
        dict: &Path,
        ep: Ep,
        intra_threads: usize,
        config: CtcConfig,
    ) -> Result<Self> {
        let charset = load_ctc_dict(dict)?;
        Ok(Self {
            session: build_session(model, ep, Stage::Recognize, intra_threads)?,
            charset,
            config,
            ep: ep.resolve(Stage::Recognize),
        })
    }

    pub fn ep(&self) -> Ep {
        self.ep
    }

    pub fn charset_len(&self) -> usize {
        self.charset.len()
    }

    pub fn recognize(&mut self, crop: &RgbImage) -> Result<Recognition> {
        if crop.width() == 0 || crop.height() == 0 {
            return Err(anyhow!("空裁剪块"));
        }
        let started = Instant::now();
        let (pixels, h, w) = preprocess_ctc(crop, &self.config);
        let tensor =
            TensorRef::from_array_view(([1usize, 3, h as usize, w as usize], pixels.as_slice()))
                .context("构造 CTC 识别输入张量")?;
        let outputs = self
            .session
            .run(ort::inputs![tensor])
            .map_err(|e| anyhow!("CTC 识别推理失败：{e:?}"))?;
        let (shape, logits) = outputs[0]
            .try_extract_tensor::<f32>()
            .context("读取 CTC 识别输出")?;
        let time_steps = shape
            .get(1)
            .copied()
            .ok_or_else(|| anyhow!("CTC 输出缺少时间步维：{shape:?}"))?
            as usize;
        let num_classes = shape
            .get(2)
            .copied()
            .ok_or_else(|| anyhow!("CTC 输出缺少类别维：{shape:?}"))?
            as usize;
        let (text, tokens) = decode_ctc_greedy(logits, time_steps, num_classes, &self.charset);
        let elapsed = started.elapsed().as_millis();
        Ok(Recognition {
            text,
            tokens,
            truncated: false,
            encoder_ms: elapsed,
            decoder_ms: 0,
        })
    }
}

/// 加载 PaddleOCR / PP-OCRv6 字典文件（每行一个字符，自动在下标 0 插入 CTC blank，
/// 末尾追加空格占位以兼容 `use_space_char=true` 导出的模型）。
pub fn load_ctc_dict(path: &Path) -> Result<Vec<String>> {
    let raw = std::fs::read_to_string(path)
        .with_context(|| format!("读 CTC 字典失败：{}", path.display()))?;
    let mut charset = Vec::new();
    charset.push(String::new()); // index 0 = CTC blank
    for line in raw.lines() {
        let ch = line.trim_end_matches('\r');
        charset.push(ch.to_string());
    }
    charset.push(" ".to_string());
    if charset.len() < 16 {
        return Err(anyhow!(
            "CTC 字典行数可疑：{} 行（{}）",
            charset.len(),
            path.display()
        ));
    }
    Ok(charset)
}

/// CTC 识别图像预处理：竖排自动逆时针转 90° → 等比缩放到固定高度 `img_height` → NCHW [-1, 1]。
pub fn preprocess_ctc(crop: &RgbImage, cfg: &CtcConfig) -> (Vec<f32>, u32, u32) {
    let oriented = if (crop.height() as f32) > (crop.width() as f32) * cfg.vertical_aspect_ratio {
        image::imageops::rotate270(crop)
    } else {
        crop.clone()
    };
    let target_h = cfg.img_height.max(16);
    let ratio = oriented.width() as f32 / oriented.height().max(1) as f32;
    let raw_w = ((target_h as f32) * ratio).ceil() as u32;
    let clamped_w = raw_w.clamp(target_h, cfg.max_width.max(target_h));
    // 宽度向上对齐到 8 的倍数，兼顾 CNN 下采样与内存局部性。
    let aligned_w = clamped_w.div_ceil(8) * 8;
    let resized = image::imageops::resize(&oriented, aligned_w, target_h, FilterType::Triangle);

    let plane = (target_h * aligned_w) as usize;
    let mut out = vec![0.0f32; 3 * plane];
    for (x, y, px) in resized.enumerate_pixels() {
        let idx = (y * aligned_w + x) as usize;
        for c in 0..3 {
            out[c * plane + idx] = (px.0[c] as f32 / 255.0 - IMAGE_MEAN) / IMAGE_STD;
        }
    }
    (out, target_h, aligned_w)
}

/// 标准 CTC 贪心解码：每时间步取 argmax，合并连续重复索引并丢弃 blank（id=0）。
pub fn decode_ctc_greedy(
    logits: &[f32],
    time_steps: usize,
    num_classes: usize,
    charset: &[String],
) -> (String, usize) {
    let mut out = String::new();
    let mut tokens = 0usize;
    let mut prev_id: usize = 0;

    for t in 0..time_steps {
        let row_start = t.saturating_mul(num_classes);
        let row_end = row_start.saturating_add(num_classes);
        if row_end > logits.len() {
            break;
        }
        let row = &logits[row_start..row_end];
        let mut best_id = 0usize;
        let mut best_val = f32::NEG_INFINITY;
        for (id, &v) in row.iter().enumerate() {
            if v > best_val {
                best_val = v;
                best_id = id;
            }
        }
        if best_id != 0 && best_id != prev_id {
            if let Some(ch) = charset.get(best_id) {
                out.push_str(ch);
                tokens += 1;
            }
        }
        prev_id = best_id;
    }
    (out.trim().to_string(), tokens)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn ctc_greedy_collapses_repeats_and_skips_blank() {
        // charset: 0=blank, 1="危", 2="機", 3="契", 4="約"
        let charset: Vec<String> = ["", "危", "機", "契", "約"]
            .into_iter()
            .map(String::from)
            .collect();
        let seq = [0, 1, 1, 0, 2, 3, 3, 0, 4];
        let num_classes = charset.len();
        let mut logits = vec![-1.0f32; seq.len() * num_classes];
        for (t, &cls) in seq.iter().enumerate() {
            logits[t * num_classes + cls] = 5.0;
        }
        let (text, tokens) = decode_ctc_greedy(&logits, seq.len(), num_classes, &charset);
        assert_eq!(text, "危機契約");
        assert_eq!(tokens, 4);
    }

    #[test]
    fn vertical_manga_crop_auto_rotates_to_horizontal() {
        // 竖排漫画气泡：宽 24、高 120 -> 旋转后应变为横排（宽 > 高）
        let img = RgbImage::from_pixel(24, 120, image::Rgb([255, 0, 128]));
        let (data, h, w) = preprocess_ctc(&img, &CtcConfig::default());
        assert_eq!(h, DEFAULT_IMG_HEIGHT);
        assert!(w > h, "竖排裁剪块旋转后宽度应大于高度，实际 {w}x{h}");
        assert_eq!(w % 8, 0);
        assert_eq!(data.len(), 3 * (h as usize) * (w as usize));
    }

    #[test]
    fn ctc_dict_prepends_blank_and_appends_space() {
        let dir = tempfile::tempdir().unwrap();
        let dict_path = dir.path().join("dict.txt");
        let content = (0..20).map(|i| format!("c{i}\r\n")).collect::<String>();
        std::fs::write(&dict_path, content).unwrap();
        let charset = load_ctc_dict(&dict_path).unwrap();
        assert_eq!(charset[0], "");
        assert_eq!(charset[1], "c0");
        assert_eq!(charset.last().unwrap(), " ");
    }
}
