//! Framework-independent ambient edge color sampler and palette math.
//!
//! Ported 1:1 from:
//! - `vendor/rossi/rust/gpu_present/src/ambient.rs` (`rossi-70`)
//! - `vendor/rossi/lib/reader/ambient_palette.dart` (`rossi-71`)

use crate::PagePixels;

pub const AMBIENT_STOPS: usize = 6;
pub const AMBIENT_DEPTH: u32 = 1;
const WINDOW: u32 = 3;
const INSET: f32 = 0.02;
const MAX_SKIP: u32 = 16;

#[derive(Debug, Clone, PartialEq, Eq, Default)]
pub struct AmbientPalette {
    pub average: [u8; 3],
    pub top: Vec<[u8; 3]>,
    pub right: Vec<[u8; 3]>,
    pub bottom: Vec<[u8; 3]>,
    pub left: Vec<[u8; 3]>,
}

impl AmbientPalette {
    pub fn flat(color: [u8; 3]) -> Self {
        Self {
            average: color,
            top: vec![color; AMBIENT_STOPS],
            right: vec![color; AMBIENT_STOPS],
            bottom: vec![color; AMBIENT_STOPS],
            left: vec![color; AMBIENT_STOPS],
        }
    }

    pub fn lerp_to(&self, other: &Self, t: f32) -> Self {
        if !t.is_finite() || t <= 0.0 {
            return self.clone();
        }
        if t >= 1.0 {
            return other.clone();
        }
        Self {
            average: lerp_rgb(self.average, other.average, t),
            top: lerp_stops(&self.top, &other.top, t),
            right: lerp_stops(&self.right, &other.right, t),
            bottom: lerp_stops(&self.bottom, &other.bottom, t),
            left: lerp_stops(&self.left, &other.left, t),
        }
    }

    /// Dims the entire palette by `dim_percent` (`0` = unchanged, `100` = black).
    pub fn dimmed(&self, dim_percent: u8) -> Self {
        let scale = 1.0 - (dim_percent.min(100) as f32 / 100.0);
        if scale >= 1.0 {
            return self.clone();
        }
        Self {
            average: scale_rgb(self.average, scale),
            top: self.top.iter().map(|&c| scale_rgb(c, scale)).collect(),
            right: self.right.iter().map(|&c| scale_rgb(c, scale)).collect(),
            bottom: self.bottom.iter().map(|&c| scale_rgb(c, scale)).collect(),
            left: self.left.iter().map(|&c| scale_rgb(c, scale)).collect(),
        }
    }

    pub fn to_probe_json(&self) -> String {
        format!(
            "{{\"average\":\"{}\",\"top\":{},\"right\":{},\"bottom\":{},\"left\":{}}}",
            hex(self.average),
            json_colors(&self.top),
            json_colors(&self.right),
            json_colors(&self.bottom),
            json_colors(&self.left),
        )
    }
}

/// Parses `#rrggbb` or `#aarrggbb` (with or without leading `#`) into RGB.
pub fn parse_hex_color(raw: &str) -> Option<[u8; 3]> {
    let value = raw.strip_prefix('#').unwrap_or(raw);
    if value.len() != 6 && value.len() != 8 {
        return None;
    }
    let parsed = u32::from_str_radix(value, 16).ok()?;
    Some([
        ((parsed >> 16) & 0xff) as u8,
        ((parsed >> 8) & 0xff) as u8,
        (parsed & 0xff) as u8,
    ])
}

/// Samples edge colors directly from decoded `PagePixels` (RGBA8 or Luma8).
pub fn sample_edge_palette(pixels: &PagePixels) -> AmbientPalette {
    if pixels.is_luma8() {
        sample_luma8(&pixels.rgba, pixels.width, pixels.height)
    } else {
        sample_rgba(&pixels.rgba, pixels.width, pixels.height)
    }
}

pub fn sample_luma8(luma: &[u8], width: u32, height: u32) -> AmbientPalette {
    if width == 0 || height == 0 || luma.is_empty() {
        return AmbientPalette::default();
    }
    let depth = AMBIENT_DEPTH.min(width).min(height).max(1);
    let xs = axis_positions(width, AMBIENT_STOPS);
    let ys = axis_positions(height, AMBIENT_STOPS);

    let block_luma = |cx: u32, cy: u32, bw: u32, bh: u32| -> [u8; 3] {
        let x0 = cx.saturating_sub(bw / 2);
        let y0 = cy.saturating_sub(bh / 2);
        let x1 = (x0 + bw).min(width);
        let y1 = (y0 + bh).min(height);
        let mut sum = 0u64;
        let mut count = 0u64;
        for y in y0..y1 {
            for x in x0..x1 {
                if let Some(&v) = luma.get((y as usize) * (width as usize) + (x as usize)) {
                    sum += v as u64;
                    count += 1;
                }
            }
        }
        let avg = if count == 0 { 0 } else { (sum / count) as u8 };
        [avg, avg, avg]
    };

    let top: Vec<_> = xs.iter().map(|&x| block_luma(x, 0, WINDOW, depth)).collect();
    let bottom: Vec<_> = xs
        .iter()
        .map(|&x| block_luma(x, height - depth, WINDOW, depth))
        .collect();
    let left: Vec<_> = ys.iter().map(|&y| block_luma(0, y, depth, WINDOW)).collect();
    let right: Vec<_> = ys
        .iter()
        .map(|&y| block_luma(width - depth, y, depth, WINDOW))
        .collect();
    let average = mean_of_edges(&top, &right, &bottom, &left);
    AmbientPalette {
        average,
        top,
        right,
        bottom,
        left,
    }
}

pub fn sample_rgba(rgba: &[u8], width: u32, height: u32) -> AmbientPalette {
    if width == 0 || height == 0 || rgba.is_empty() {
        return AmbientPalette::default();
    }
    let depth = AMBIENT_DEPTH.min(width).min(height).max(1);
    let xs = axis_positions(width, AMBIENT_STOPS);
    let ys = axis_positions(height, AMBIENT_STOPS);

    let top: Vec<_> = xs
        .iter()
        .map(|&x| first_opaque_block(rgba, width, height, |offset| (x, offset, WINDOW, depth)))
        .collect();
    let bottom: Vec<_> = xs
        .iter()
        .map(|&x| {
            first_opaque_block(rgba, width, height, |offset| {
                (x, (height - depth).saturating_sub(offset), WINDOW, depth)
            })
        })
        .collect();
    let left: Vec<_> = ys
        .iter()
        .map(|&y| first_opaque_block(rgba, width, height, |offset| (offset, y, depth, WINDOW)))
        .collect();
    let right: Vec<_> = ys
        .iter()
        .map(|&y| {
            first_opaque_block(rgba, width, height, |offset| {
                ((width - depth).saturating_sub(offset), y, depth, WINDOW)
            })
        })
        .collect();
    let average = mean_of_edges(&top, &right, &bottom, &left);
    AmbientPalette {
        average,
        top,
        right,
        bottom,
        left,
    }
}

fn axis_positions(len: u32, stops: usize) -> Vec<u32> {
    let stops = stops.clamp(1, AMBIENT_STOPS);
    if len <= 1 {
        return vec![0];
    }
    let last = (len - 1) as f32;
    let inset = last * INSET;
    let span = (last - inset * 2.0).max(0.0);
    (0..stops)
        .map(|index| {
            let t = if stops <= 1 {
                0.0
            } else {
                index as f32 / (stops - 1) as f32
            };
            (inset + span * t).round().clamp(0.0, last) as u32
        })
        .collect()
}

fn first_opaque_block(
    rgba: &[u8],
    width: u32,
    height: u32,
    block_at: impl Fn(u32) -> (u32, u32, u32, u32),
) -> [u8; 3] {
    let limit = MAX_SKIP
        .min(height.saturating_sub(1))
        .min(width.saturating_sub(1));
    for offset in 0..=limit {
        let (cx, cy, bw, bh) = block_at(offset);
        let (color, count) = block_average(rgba, width, height, cx, cy, bw, bh);
        if count > 0 {
            return color;
        }
    }
    [0, 0, 0]
}

fn block_average(
    rgba: &[u8],
    width: u32,
    height: u32,
    center_x: u32,
    center_y: u32,
    block_w: u32,
    block_h: u32,
) -> ([u8; 3], u64) {
    let x0 = center_x.saturating_sub(block_w / 2);
    let y0 = center_y.saturating_sub(block_h / 2);
    let x1 = (x0 + block_w).min(width);
    let y1 = (y0 + block_h).min(height);
    let mut sum = [0u64; 3];
    let mut count = 0u64;
    for y in y0..y1 {
        for x in x0..x1 {
            let offset = ((y as usize) * (width as usize) + (x as usize)) * 4;
            let Some(pixel) = rgba.get(offset..offset + 4) else {
                continue;
            };
            if pixel[3] == 0 {
                continue;
            }
            sum[0] += pixel[0] as u64;
            sum[1] += pixel[1] as u64;
            sum[2] += pixel[2] as u64;
            count += 1;
        }
    }
    if count == 0 {
        return ([0, 0, 0], 0);
    }
    (
        [
            (sum[0] / count) as u8,
            (sum[1] / count) as u8,
            (sum[2] / count) as u8,
        ],
        count,
    )
}

fn mean_of_edges(
    top: &[[u8; 3]],
    right: &[[u8; 3]],
    bottom: &[[u8; 3]],
    left: &[[u8; 3]],
) -> [u8; 3] {
    let mut sum = [0u64; 3];
    let mut count = 0u64;
    for color in top.iter().chain(right).chain(bottom).chain(left) {
        sum[0] += color[0] as u64;
        sum[1] += color[1] as u64;
        sum[2] += color[2] as u64;
        count += 1;
    }
    if count == 0 {
        return [0, 0, 0];
    }
    [
        (sum[0] / count) as u8,
        (sum[1] / count) as u8,
        (sum[2] / count) as u8,
    ]
}

fn lerp_rgb(a: [u8; 3], b: [u8; 3], t: f32) -> [u8; 3] {
    let ch = |x: u8, y: u8| (x as f32 + (y as f32 - x as f32) * t).round().clamp(0.0, 255.0) as u8;
    [ch(a[0], b[0]), ch(a[1], b[1]), ch(a[2], b[2])]
}

fn lerp_stops(from: &[[u8; 3]], to: &[[u8; 3]], t: f32) -> Vec<[u8; 3]> {
    let count = from.len().max(to.len());
    if count == 0 {
        return Vec::new();
    }
    (0..count)
        .map(|i| {
            let a = from.get(i).or_else(|| from.last()).copied().unwrap_or([0, 0, 0]);
            let b = to.get(i).or_else(|| to.last()).copied().unwrap_or([0, 0, 0]);
            lerp_rgb(a, b, t)
        })
        .collect()
}

fn scale_rgb(c: [u8; 3], scale: f32) -> [u8; 3] {
    let ch = |x: u8| (x as f32 * scale).round().clamp(0.0, 255.0) as u8;
    [ch(c[0]), ch(c[1]), ch(c[2])]
}

fn json_colors(colors: &[[u8; 3]]) -> String {
    let body: Vec<String> = colors.iter().map(|c| format!("\"{}\"", hex(*c))).collect();
    format!("[{}]", body.join(","))
}

fn hex(c: [u8; 3]) -> String {
    format!("#{:02x}{:02x}{:02x}", c[0], c[1], c[2])
}
