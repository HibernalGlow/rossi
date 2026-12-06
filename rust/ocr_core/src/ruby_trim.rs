//! 跨轴墨迹投影去振假名（ADR-0025 Phase 1）。
//!
//! 解决漫画竖排/横排 CTC 识别中的两类典型注音干扰：
//! 1. 注音紧贴正文、被行检测器并入同一行框时，[`trim_ruby_bands`] 沿跨轴统计墨迹带，
//!    从两侧剥离比正文带更细且墨迹量更少的注音带；
//! 2. 注音被单独检出为细行框时，[`drop_ruby_lines_by_ink`] 用像素级墨迹字宽与贴靠空隙
//!    复核几何候选，避免误删字号正常但框偏短的正文列。

use crate::types::Quad;
use image::RgbImage;

/// 注音带相对正文带的宽度上限。
pub const RUBY_BAND_WIDTH_RATIO: f32 = 0.65;
/// 注音带相对正文带的墨迹量上限。
pub const RUBY_BAND_MASS_RATIO: f32 = 0.50;
/// 墨迹复核：注音字宽相对相邻正文的上限。
pub const RUBY_INK_WIDTH_RATIO: f32 = 0.70;
/// 墨迹复核：注音与正文之间空隙相对正文字宽的上限。
pub const RUBY_HUG_GAP_RATIO: f32 = 0.25;
/// 墨迹复核：极细杂点/注音无需检查贴靠距离的字宽上限。
pub const RUBY_TINY_INK_RATIO: f32 = 0.45;
/// 同一列正文内允许的最大笔画空隙（如「い」「り」「川」）。
const GLYPH_INNER_GAP_RATIO: f32 = 0.20;
/// 最低明暗对比度；低于此值认为无清晰文字，保持原框不动。
const MIN_CONTRAST: u8 = 48;

/// 矩形坐标 `(left, top, right, bottom)`，原图像素坐标系。
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Rect {
    pub left: f32,
    pub top: f32,
    pub right: f32,
    pub bottom: f32,
}

impl Rect {
    pub fn from_quad(quad: &Quad) -> Self {
        let (left, top, right, bottom) = quad.aabb();
        Self {
            left,
            top,
            right,
            bottom,
        }
    }

    pub fn to_quad(self) -> Quad {
        Quad([
            [self.left, self.top],
            [self.right, self.top],
            [self.right, self.bottom],
            [self.left, self.bottom],
        ])
    }

    pub fn width(self) -> f32 {
        (self.right - self.left).max(0.0)
    }

    pub fn height(self) -> f32 {
        (self.bottom - self.top).max(0.0)
    }

    pub fn clamp(self, max_w: f32, max_h: f32) -> Self {
        Self {
            left: self.left.clamp(0.0, max_w),
            top: self.top.clamp(0.0, max_h),
            right: self.right.clamp(0.0, max_w),
            bottom: self.bottom.clamp(0.0, max_h),
        }
    }
}

#[derive(Clone, Copy, Debug)]
struct InkBand {
    start: usize,
    end: usize,
    mass: usize,
}

struct InkProfile {
    x0: usize,
    y0: usize,
    cross: usize,
    bands: Vec<InkBand>,
}

/// 裁掉行框跨轴两侧紧贴的振假名带，返回裁剪后的矩形。
///
/// 对比度不足、仅有一条墨迹带或框过细时原样返回，保证不劣于未裁剪结果。
pub fn trim_ruby_bands(page: &RgbImage, line: Rect, vertical: bool) -> Rect {
    let Some(profile) = extract_ink_bands(page, line, vertical) else {
        return line;
    };
    if profile.bands.len() < 2 {
        return line;
    }

    let mut main_idx = 0usize;
    for i in 1..profile.bands.len() {
        if profile.bands[i].mass > profile.bands[main_idx].mass {
            main_idx = i;
        }
    }
    let main = profile.bands[main_idx];
    let main_w = (main.end - main.start) as f32;
    let is_ruby = |b: InkBand| -> bool {
        ((b.end - b.start) as f32) < RUBY_BAND_WIDTH_RATIO * main_w
            && (b.mass as f32) < RUBY_BAND_MASS_RATIO * (main.mass as f32)
    };

    let mut first = 0usize;
    while first < main_idx && is_ruby(profile.bands[first]) {
        first += 1;
    }
    let mut last = profile.bands.len() - 1;
    while last > main_idx && is_ruby(profile.bands[last]) {
        last -= 1;
    }
    if first == 0 && last == profile.bands.len() - 1 {
        return line;
    }

    let keep_start = if first == 0 {
        0
    } else {
        (profile.bands[first - 1].end + profile.bands[first].start) / 2
    };
    let keep_end = if last == profile.bands.len() - 1 {
        profile.cross
    } else {
        (profile.bands[last].end + profile.bands[last + 1].start + 1) / 2
    };
    if keep_end <= keep_start {
        return line;
    }

    if vertical {
        Rect {
            left: (profile.x0 + keep_start) as f32,
            top: line.top,
            right: (profile.x0 + keep_end) as f32,
            bottom: line.bottom,
        }
    } else {
        Rect {
            left: line.left,
            top: (profile.y0 + keep_start) as f32,
            right: line.right,
            bottom: (profile.y0 + keep_end) as f32,
        }
    }
}

/// 测量行框内正文墨迹的跨轴厚度（像素）。
pub fn line_ink_thickness(page: &RgbImage, line: Rect, vertical: bool) -> Option<f32> {
    let profile = extract_ink_bands(page, line, vertical)?;
    if profile.bands.is_empty() {
        return None;
    }
    let max_gap = GLYPH_INNER_GAP_RATIO * (profile.cross as f32);
    let mut best_mass = 0usize;
    let mut best_span = 0usize;
    let mut g_start = profile.bands[0].start;
    let mut g_end = profile.bands[0].end;
    let mut g_mass = profile.bands[0].mass;

    for band in profile.bands.iter().skip(1) {
        if (band.start.saturating_sub(g_end) as f32) <= max_gap {
            g_end = band.end;
            g_mass += band.mass;
        } else {
            if g_mass > best_mass {
                best_mass = g_mass;
                best_span = g_end - g_start;
            }
            g_start = band.start;
            g_end = band.end;
            g_mass = band.mass;
        }
    }
    if g_mass > best_mass {
        best_span = g_end - g_start;
    }
    Some(best_span as f32)
}

/// 结合几何候选与像素级墨迹复核，过滤块内独立的注音行框。
///
/// `suspect_indices` 为几何层初筛认为可能是注音的下标集合；本函数仅在墨迹宽度足够小
/// 且贴靠正文（或极细）时才确认删除，否则保留为正文列。
pub fn drop_ruby_lines_by_ink(
    page: &RgbImage,
    lines: &[Rect],
    suspect_indices: &[usize],
    vertical: bool,
) -> Vec<usize> {
    if lines.is_empty() || suspect_indices.is_empty() {
        return (0..lines.len()).collect();
    }
    let kept_indices: Vec<usize> = (0..lines.len())
        .filter(|i| !suspect_indices.contains(i))
        .collect();
    if kept_indices.is_empty() {
        return (0..lines.len()).collect();
    }

    let kept_rects: Vec<Rect> = kept_indices.iter().map(|&i| lines[i]).collect();
    let mut result = Vec::with_capacity(lines.len());
    for (idx, &rect) in lines.iter().enumerate() {
        if !suspect_indices.contains(&idx)
            || !is_ink_confirmed_ruby(page, rect, &kept_rects, vertical)
        {
            result.push(idx);
        }
    }
    result
}

fn is_ink_confirmed_ruby(page: &RgbImage, candidate: Rect, kept: &[Rect], vertical: bool) -> bool {
    let cross_start = |r: Rect| if vertical { r.left } else { r.top };
    let cross_end = |r: Rect| if vertical { r.right } else { r.bottom };
    let along_start = |r: Rect| if vertical { r.top } else { r.left };
    let along_end = |r: Rect| if vertical { r.bottom } else { r.right };

    let mut lo = cross_start(candidate);
    let mut hi = cross_end(candidate);
    let thickness = hi - lo;
    for &line in kept {
        if along_end(line).min(along_end(candidate)) <= along_start(line).max(along_start(candidate))
        {
            continue;
        }
        let overlap = cross_end(line).min(cross_end(candidate))
            - cross_start(line).max(cross_start(candidate));
        if overlap <= 0.0 || overlap * 2.0 >= thickness {
            continue;
        }
        if cross_start(line) + cross_end(line) < cross_start(candidate) + cross_end(candidate) {
            lo = lo.max(cross_end(line));
        } else {
            hi = hi.min(cross_start(line));
        }
    }
    if hi - lo < 1.0 {
        return true;
    }

    let exclusive = if vertical {
        Rect {
            left: lo,
            top: candidate.top,
            right: hi,
            bottom: candidate.bottom,
        }
    } else {
        Rect {
            left: candidate.left,
            top: lo,
            right: candidate.right,
            bottom: hi,
        }
    };
    let Some(own_em) = line_ink_thickness(page, exclusive, vertical) else {
        return true;
    };

    let mut nearest_base: Option<Rect> = None;
    let mut best_score = f32::INFINITY;
    for &line in kept {
        let along = along_end(line).min(along_end(candidate))
            - along_start(line).max(along_start(candidate));
        if along <= 0.0 {
            continue;
        }
        let dist = (cross_start(line).max(cross_start(candidate))
            - cross_end(line).min(cross_end(candidate)))
        .max(0.0);
        let center_diff =
            ((cross_start(line) + cross_end(line)) - (cross_start(candidate) + cross_end(candidate)))
                .abs();
        let score = dist * 1e6 + center_diff;
        if score < best_score {
            best_score = score;
            nearest_base = Some(line);
        }
    }

    let Some(base) = nearest_base else {
        let mut body: Vec<f32> = kept
            .iter()
            .filter_map(|&l| line_ink_thickness(page, l, vertical))
            .collect();
        if body.is_empty() {
            return true;
        }
        body.sort_by(|a, b| a.partial_cmp(b).unwrap_or(std::cmp::Ordering::Equal));
        return own_em < RUBY_INK_WIDTH_RATIO * body[body.len() / 2];
    };

    let Some(base_em) = line_ink_thickness(page, base, vertical) else {
        return true;
    };
    if own_em >= RUBY_INK_WIDTH_RATIO * base_em {
        return false;
    }
    if own_em < RUBY_TINY_INK_RATIO * base_em {
        return true;
    }
    let Some(gap) = ink_gap_between(page, candidate, base, vertical) else {
        return true;
    };
    gap < RUBY_HUG_GAP_RATIO * base_em
}

fn ink_gap_between(page: &RgbImage, candidate: Rect, base: Rect, vertical: bool) -> Option<f32> {
    let region = if vertical {
        Rect {
            left: candidate.left.min(base.left),
            top: candidate.top.max(base.top),
            right: candidate.right.max(base.right),
            bottom: candidate.bottom.min(base.bottom),
        }
    } else {
        Rect {
            left: candidate.left.max(base.left),
            top: candidate.top.min(base.top),
            right: candidate.right.min(base.right),
            bottom: candidate.bottom.max(base.bottom),
        }
    };
    let profile = extract_ink_bands(page, region, vertical)?;
    if profile.bands.is_empty() {
        return None;
    }
    let origin = if vertical { profile.x0 } else { profile.y0 } as f32;
    let nearest_band = |r: Rect| -> usize {
        let center = if vertical {
            (r.left + r.right) * 0.5 - origin
        } else {
            (r.top + r.bottom) * 0.5 - origin
        };
        let mut best_i = 0usize;
        let mut best_d = f32::INFINITY;
        for (i, b) in profile.bands.iter().enumerate() {
            let d = if center < b.start as f32 {
                b.start as f32 - center
            } else if center > b.end as f32 {
                center - b.end as f32
            } else {
                0.0
            };
            if d < best_d {
                best_d = d;
                best_i = i;
            }
        }
        best_i
    };

    let a = nearest_band(candidate);
    let b = nearest_band(base);
    let (lo, hi) = if a <= b { (a, b) } else { (b, a) };
    let mut widest = 0usize;
    for i in lo..hi {
        widest = widest.max(profile.bands[i + 1].start.saturating_sub(profile.bands[i].end));
    }
    Some(widest as f32)
}

fn extract_ink_bands(page: &RgbImage, line: Rect, vertical: bool) -> Option<InkProfile> {
    let clamped = line.clamp(page.width() as f32, page.height() as f32);
    let x0 = clamped.left.floor() as usize;
    let y0 = clamped.top.floor() as usize;
    let x1 = (clamped.right.ceil() as usize).min(page.width() as usize);
    let y1 = (clamped.bottom.ceil() as usize).min(page.height() as usize);
    if x1 <= x0 || y1 <= y0 {
        return None;
    }
    let w = x1 - x0;
    let h = y1 - y0;
    let (cross, along) = if vertical { (w, h) } else { (h, w) };
    if cross < 6 || along < 4 {
        return None;
    }

    let mut lum = Vec::with_capacity(w * h);
    let mut lo = 255u8;
    let mut hi = 0u8;
    for y in y0..y1 {
        for x in x0..x1 {
            let px = page.get_pixel(x as u32, y as u32).0;
            let l = (0.299 * px[0] as f32 + 0.587 * px[1] as f32 + 0.114 * px[2] as f32)
                .round()
                .clamp(0.0, 255.0) as u8;
            lum.push(l);
            lo = lo.min(l);
            hi = hi.max(l);
        }
    }
    if hi.saturating_sub(lo) < MIN_CONTRAST {
        return None;
    }

    let threshold = ((lo as u16 + hi as u16) / 2) as u8;
    let dark_count = lum.iter().filter(|&&l| l < threshold).count();
    let ink_is_dark = dark_count * 2 <= lum.len();
    let is_ink = |l: u8| if ink_is_dark { l < threshold } else { l >= threshold };

    let mut profile = vec![0usize; cross];
    for y in 0..h {
        for x in 0..w {
            if is_ink(lum[y * w + x]) {
                profile[if vertical { x } else { y }] += 1;
            }
        }
    }

    let min_ink = ((along as f32 * 0.01).round() as usize).max(1);
    let mut bands = Vec::new();
    let mut start: Option<usize> = None;
    let mut mass = 0usize;
    for c in 0..=cross {
        let inked = c < cross && profile[c] >= min_ink;
        if inked {
            if start.is_none() {
                start = Some(c);
            }
            mass += profile[c];
        } else if let Some(s) = start.take() {
            bands.push(InkBand {
                start: s,
                end: c,
                mass,
            });
            mass = 0;
        }
    }

    Some(InkProfile {
        x0,
        y0,
        cross,
        bands,
    })
}

#[cfg(test)]
mod tests {
    use super::*;
    use image::Rgb;

    fn fill_rect(img: &mut RgbImage, x0: u32, y0: u32, x1: u32, y1: u32, color: Rgb<u8>) {
        for y in y0..y1.min(img.height()) {
            for x in x0..x1.min(img.width()) {
                img.put_pixel(x, y, color);
            }
        }
    }

    #[test]
    fn trims_right_side_vertical_ruby_band() {
        let mut page = RgbImage::from_pixel(80, 120, Rgb([255, 255, 255]));
        // 主正文列: x=10..34, y=10..110（宽 24 px）
        fill_rect(&mut page, 10, 10, 34, 110, Rgb([10, 10, 10]));
        // 右侧贴边振假名: x=38..46, y=20..70（宽 8 px，墨迹明显更少）
        fill_rect(&mut page, 38, 20, 46, 70, Rgb([20, 20, 20]));

        let raw = Rect {
            left: 8.0,
            top: 8.0,
            right: 48.0,
            bottom: 112.0,
        };
        let trimmed = trim_ruby_bands(&page, raw, true);
        assert!(trimmed.right < 38.0, "应裁掉右侧注音带，实际 right={}", trimmed.right);
        assert!(trimmed.right >= 34.0, "不应切伤正文右边界，实际 right={}", trimmed.right);
        assert_eq!(trimmed.left, raw.left);
    }

    #[test]
    fn trims_inverted_white_on_black_ruby_band() {
        let mut page = RgbImage::from_pixel(80, 120, Rgb([12, 12, 12]));
        fill_rect(&mut page, 10, 10, 34, 110, Rgb([245, 245, 245]));
        fill_rect(&mut page, 38, 20, 46, 65, Rgb([240, 240, 240]));

        let raw = Rect {
            left: 8.0,
            top: 8.0,
            right: 48.0,
            bottom: 112.0,
        };
        let trimmed = trim_ruby_bands(&page, raw, true);
        assert!(trimmed.right < 38.0 && trimmed.right >= 34.0);
    }

    #[test]
    fn low_contrast_region_is_unchanged() {
        let page = RgbImage::from_pixel(60, 80, Rgb([200, 200, 200]));
        let raw = Rect {
            left: 5.0,
            top: 5.0,
            right: 50.0,
            bottom: 70.0,
        };
        assert_eq!(trim_ruby_bands(&page, raw, true), raw);
    }

    #[test]
    fn ink_check_drops_hugging_ruby_but_keeps_normal_body_column() {
        let mut page = RgbImage::from_pixel(120, 120, Rgb([255, 255, 255]));
        // 正文主列: x=40..64 (宽 24)
        fill_rect(&mut page, 40, 10, 64, 110, Rgb([0, 0, 0]));
        // 贴靠注音列: x=66..76 (宽 10 < 0.7*24, 间距 2 < 0.25*24)
        fill_rect(&mut page, 66, 20, 76, 80, Rgb([0, 0, 0]));
        // 正常较短正文列: x=10..30 (宽 20 >= 0.7*24)
        fill_rect(&mut page, 10, 20, 30, 60, Rgb([0, 0, 0]));

        let lines = vec![
            Rect { left: 39.0, top: 8.0, right: 65.0, bottom: 112.0 },
            Rect { left: 65.0, top: 18.0, right: 77.0, bottom: 82.0 },
            Rect { left: 9.0, top: 18.0, right: 31.0, bottom: 62.0 },
        ];
        // 假设几何层把 1 和 2 都标成了疑似注音
        let kept = drop_ruby_lines_by_ink(&page, &lines, &[1, 2], true);
        assert_eq!(kept, vec![0, 2], "注音列 1 应被删，短正文列 2 应被保留");
    }
}
