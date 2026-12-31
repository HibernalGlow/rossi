//! Framework-independent auto-trim margin detection, safety protection,
//! bounded LRU cache, and per-page trim layout state.
//!
//! Ported 1:1 from:
//! - `vendor/rossi/lib/reader/auto_trim_settings.dart` (`rossi-75`)
//! - `vendor/rossi/lib/reader/page_trim_layout.dart` (`rossi-76`)
//! - `vendor/rossi/lib/reader/surface_trim_detection.dart` (`rossi-78`)
//! - `vendor/rossi/lib/reader/margin_fit_cache.dart` (`rossi-79`)
//! Reuses `wulfperl::margin_fit::detect_content_bbox` without FRB or UI deps.

use crate::PagePixels;
use std::collections::{HashMap, VecDeque};
use wulfperl::margin_fit::{DEFAULT_TOLERANCE, detect_content_bbox, egui_compat::ColorImage};

pub const MARGIN_FIT_CACHE_MAX_ENTRIES: usize = 512;

/// Normalized `[0, 1]` content bounding box (`left < right`, `top < bottom`).
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct TrimRect {
    pub left: f32,
    pub top: f32,
    pub right: f32,
    pub bottom: f32,
}

impl TrimRect {
    pub fn is_valid(self) -> bool {
        self.left.is_finite()
            && self.top.is_finite()
            && self.right.is_finite()
            && self.bottom.is_finite()
            && self.left >= 0.0
            && self.top >= 0.0
            && self.right <= 1.0
            && self.bottom <= 1.0
            && self.left < self.right
            && self.top < self.bottom
    }

    pub fn is_full_page(self) -> bool {
        self.left == 0.0 && self.top == 0.0 && self.right == 1.0 && self.bottom == 1.0
    }
}

/// Mirrors Rossi `AutoTrimOptions` (`auto_trim_settings.dart`, `rossi-75`).
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct AutoTrimOptions {
    pub tolerance: u8,
    pub max_crop_percent: u8,
    pub safety_margin_permille: u8,
}

impl Default for AutoTrimOptions {
    fn default() -> Self {
        Self {
            tolerance: DEFAULT_TOLERANCE,
            max_crop_percent: 20,
            safety_margin_permille: 6,
        }
    }
}

impl AutoTrimOptions {
    pub fn clamped(self) -> Self {
        Self {
            tolerance: self.tolerance.min(64),
            max_crop_percent: self.max_crop_percent.min(20),
            safety_margin_permille: self.safety_margin_permille.clamp(6, 40),
        }
    }

    pub fn cache_key(self) -> String {
        let s = self.clamped();
        format!(
            "{}:{}:{}",
            s.tolerance, s.max_crop_percent, s.safety_margin_permille
        )
    }

    /// Expands a detected content rect outward with extra safety margin and
    /// clamps each edge so trimming never cuts deeper than `max_crop_percent`.
    pub fn protect(self, detected: Option<TrimRect>) -> Option<TrimRect> {
        let safe = self.clamped();
        if safe.max_crop_percent == 0 {
            return None;
        }
        let d = detected?;
        if !d.is_valid() {
            return None;
        }
        let extra = (safe.safety_margin_permille - 6) as f32 / 1000.0;
        let limit = safe.max_crop_percent as f32 / 100.0;
        let rect = TrimRect {
            left: (d.left - extra).clamp(0.0, limit),
            top: (d.top - extra).clamp(0.0, limit),
            right: (d.right + extra).clamp(1.0 - limit, 1.0),
            bottom: (d.bottom + extra).clamp(1.0 - limit, 1.0),
        };
        if rect.is_full_page() || !rect.is_valid() {
            None
        } else {
            Some(rect)
        }
    }
}

/// Pure RGBA margin detection delegating to `wulfperl::margin_fit` (`rossi-78`).
/// Returns `None` when the page should not be trimmed (full-bleed, midtone, or unreliable).
pub fn detect_raw_trim(rgba: &[u8], width: u32, height: u32, tolerance: u8) -> Option<TrimRect> {
    let image = ColorImage::from_rgba(rgba, width as usize, height as usize)?;
    let rect = detect_content_bbox(&image, tolerance)?;
    let trim = TrimRect {
        left: rect.min.x,
        top: rect.min.y,
        right: rect.max.x,
        bottom: rect.max.y,
    };
    trim.is_valid().then_some(trim)
}

/// Detects and protects the content rect for raw RGBA8 pixels (`rossi-78`).
pub fn detect_surface_trim(
    rgba: &[u8],
    width: u32,
    height: u32,
    options: AutoTrimOptions,
) -> Option<TrimRect> {
    let safe = options.clamped();
    let raw = detect_raw_trim(rgba, width, height, safe.tolerance);
    safe.protect(raw)
}

/// Detects and protects the content rect from decoded `PagePixels`.
pub fn detect_pixels_trim(pixels: &PagePixels, options: AutoTrimOptions) -> Option<TrimRect> {
    if pixels.is_luma8() {
        let mut rgba = Vec::with_capacity(pixels.rgba.len() * 4);
        for &v in &pixels.rgba {
            rgba.extend_from_slice(&[v, v, v, 255]);
        }
        detect_surface_trim(&rgba, pixels.width, pixels.height, options)
    } else {
        detect_surface_trim(&pixels.rgba, pixels.width, pixels.height, options)
    }
}

/// Bounded 512-entry LRU cache mirroring Rossi `MarginFitCache` (`rossi-79`).
#[derive(Debug)]
pub struct MarginFitCache {
    max_entries: usize,
    entries: HashMap<String, Option<TrimRect>>,
    order: VecDeque<String>,
}

impl Default for MarginFitCache {
    fn default() -> Self {
        Self::with_capacity(MARGIN_FIT_CACHE_MAX_ENTRIES)
    }
}

impl MarginFitCache {
    pub fn with_capacity(max_entries: usize) -> Self {
        Self {
            max_entries: max_entries.max(1),
            entries: HashMap::new(),
            order: VecDeque::new(),
        }
    }

    pub fn len(&self) -> usize {
        self.entries.len()
    }

    pub fn is_empty(&self) -> bool {
        self.entries.is_empty()
    }

    pub fn clear(&mut self) {
        self.entries.clear();
        self.order.clear();
    }

    pub fn key_for_page(
        source_id: u64,
        page_index: usize,
        width: u32,
        height: u32,
        tolerance: u8,
    ) -> String {
        format!("{source_id}|{page_index}|{width}x{height}|tol={tolerance}")
    }

    pub fn key_for_file(
        path: &str,
        revision: u64,
        byte_len: u64,
        modified_us: i64,
        width: u32,
        height: u32,
        options: AutoTrimOptions,
    ) -> String {
        format!(
            "file|{path}|{revision}|{byte_len}|{modified_us}|{width}x{height}|{}",
            options.cache_key()
        )
    }

    fn touch(&mut self, key: &str) {
        if let Some(pos) = self.order.iter().position(|k| k == key) {
            let k = self.order.remove(pos).unwrap();
            self.order.push_back(k);
        }
    }

    fn insert(&mut self, key: String, value: Option<TrimRect>) {
        if self.entries.contains_key(&key) {
            self.entries.insert(key.clone(), value);
            self.touch(&key);
            return;
        }
        while self.entries.len() >= self.max_entries {
            if let Some(oldest) = self.order.pop_front() {
                self.entries.remove(&oldest);
            } else {
                break;
            }
        }
        self.order.push_back(key.clone());
        self.entries.insert(key, value);
    }

    /// Returns cached or freshly detected protected trim rect for a book page.
    pub fn bbox_for_page(
        &mut self,
        source_id: u64,
        page_index: usize,
        rgba: &[u8],
        width: u32,
        height: u32,
        options: AutoTrimOptions,
    ) -> Option<TrimRect> {
        let safe = options.clamped();
        let key = Self::key_for_page(source_id, page_index, width, height, safe.tolerance);
        let raw = if let Some(&hit) = self.entries.get(&key) {
            self.touch(&key);
            hit
        } else {
            let detected = detect_raw_trim(rgba, width, height, safe.tolerance);
            self.insert(key, detected);
            detected
        };
        safe.protect(raw)
    }

    /// Returns cached or freshly detected protected trim rect for a versioned file.
    #[allow(clippy::too_many_arguments)]
    pub fn bbox_for_file(
        &mut self,
        path: &str,
        revision: u64,
        byte_len: u64,
        modified_us: i64,
        rgba: &[u8],
        width: u32,
        height: u32,
        options: AutoTrimOptions,
    ) -> Option<TrimRect> {
        let safe = options.clamped();
        let key = Self::key_for_file(
            path,
            revision,
            byte_len,
            modified_us,
            width,
            height,
            safe,
        );
        let raw = if let Some(&hit) = self.entries.get(&key) {
            self.touch(&key);
            hit
        } else {
            let detected = detect_raw_trim(rgba, width, height, safe.tolerance);
            self.insert(key, detected);
            detected
        };
        safe.protect(raw)
    }
}

/// Per-session trim layout map mirroring Rossi `PageTrimLayout` (`rossi-76`).
#[derive(Default, Debug)]
pub struct PageTrimLayout {
    rects: HashMap<usize, (String, Option<TrimRect>)>,
}

impl PageTrimLayout {
    pub fn rect_for(&self, index: usize, options_key: &str) -> Option<TrimRect> {
        let (key, rect) = self.rects.get(&index)?;
        if key == options_key { *rect } else { None }
    }

    pub fn has_result_for(&self, index: usize, options_key: &str) -> bool {
        self.rects
            .get(&index)
            .is_some_and(|(key, _)| key == options_key)
    }

    pub fn report(&mut self, index: usize, options_key: impl Into<String>, rect: Option<TrimRect>) -> bool {
        let key = options_key.into();
        if self
            .rects
            .get(&index)
            .is_some_and(|(k, r)| *k == key && *r == rect)
        {
            return false;
        }
        self.rects.insert(index, (key, rect));
        true
    }

    pub fn invalidate(&mut self, index: usize) -> bool {
        self.rects.remove(&index).is_some()
    }

    pub fn clear(&mut self) {
        self.rects.clear();
    }
}
