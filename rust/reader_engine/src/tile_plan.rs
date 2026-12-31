//! Pure, framework-agnostic 8K viewport partial-crop, coalesced detail
//! scheduling, GPU texture-atlas anti-bleed, and crisp-upscale planning.
//!
//! Ported 1:1 from:
//! - `vendor/rossi/vendor/rosier/src/{pane.rs,ui.rs,ui_browse.rs,resize.rs,viewer.rs}`
//! - `nsh/packages/reader-kit/src/rossi/rossi_tile_crop_planner.ts`

use crate::layout::{Fit, Rect};

pub const WHOLE_MAX_DESKTOP: u32 = 8192;
pub const WHOLE_MAX_MOBILE: u32 = 4096;
pub const EARLY_LONG_DESKTOP: u32 = 1920;
pub const EARLY_LONG_MOBILE: u32 = 1440;
pub const FULL_RES_MAX_PIXELS_DESKTOP: u64 = 250_000_000;
pub const FULL_RES_MAX_PIXELS_MOBILE: u64 = 64_000_000;
pub const SHARPER_HYSTERESIS_DIVISOR: u32 = 4;
pub const DETAIL_TRIGGER_RATIO: f32 = 1.05;
pub const NEAREST_FROM: f32 = 2.0;
pub const ROOM_ENOUGH: u32 = 512;
pub const THUMB_OVERSCAN_PX: f32 = 2.0;
pub const CRISP_FROM: f32 = 1.05;
pub const CRISP_MOST_DESKTOP: u64 = 64_000_000;
pub const CRISP_MOST_MOBILE: u64 = 16_000_000;
pub const CRISP_MOST_LINES_DESKTOP: u64 = 4_000_000;
pub const CRISP_MOST_LINES_MOBILE: u64 = 2_000_000;
pub const MIN_VIEW_LONG: u32 = 256;

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum PlatformTier {
    Desktop,
    Mobile,
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum CropResizeAlg {
    Bilinear,
    Nearest,
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum CrispAlg {
    ArtCnn2x,
    Lanczos3,
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct PlatformTierBudget {
    pub tier: PlatformTier,
    pub early_long: u32,
    pub whole_max: u32,
    pub full_res_max_pixels: u64,
    pub crisp_max_global_pixels: u64,
    pub crisp_max_line_pixels: u64,
}

impl PlatformTierBudget {
    pub fn for_tier(tier: PlatformTier, gpu_max_texture_dim: Option<u32>) -> Self {
        let base_whole = match tier {
            PlatformTier::Desktop => WHOLE_MAX_DESKTOP,
            PlatformTier::Mobile => WHOLE_MAX_MOBILE,
        };
        let whole_max = match gpu_max_texture_dim {
            Some(dim) if dim >= MIN_VIEW_LONG => base_whole.min(dim),
            _ => base_whole,
        };
        match tier {
            PlatformTier::Desktop => Self {
                tier,
                early_long: EARLY_LONG_DESKTOP,
                whole_max,
                full_res_max_pixels: FULL_RES_MAX_PIXELS_DESKTOP,
                crisp_max_global_pixels: CRISP_MOST_DESKTOP,
                crisp_max_line_pixels: CRISP_MOST_LINES_DESKTOP,
            },
            PlatformTier::Mobile => Self {
                tier,
                early_long: EARLY_LONG_MOBILE,
                whole_max,
                full_res_max_pixels: FULL_RES_MAX_PIXELS_MOBILE,
                crisp_max_global_pixels: CRISP_MOST_MOBILE,
                crisp_max_line_pixels: CRISP_MOST_LINES_MOBILE,
            },
        }
    }
}

/// Exact port of Rosier `pane::full_res_long` (`src/pane.rs`).
pub fn full_res_long(full_width: u32, full_height: u32, max_pixels: u64) -> u32 {
    let w = full_width.max(1) as u64;
    let h = full_height.max(1) as u64;
    let cap = if max_pixels == 0 {
        FULL_RES_MAX_PIXELS_DESKTOP
    } else {
        max_pixels
    };
    let long_side = w.max(h);
    let total = w.saturating_mul(h);
    if total <= cap {
        return long_side as u32;
    }
    ((long_side as f64) * (cap as f64 / total as f64).sqrt())
        .floor()
        .max(1.0) as u32
}

/// Exact port of Rosier `viewer::view_long` (`src/viewer.rs`).
pub fn view_long(viewport_px_width: u32, viewport_px_height: u32) -> u32 {
    viewport_px_width.max(viewport_px_height).max(MIN_VIEW_LONG)
}

/// Exact port of Rosier `viewer::page_long` (`src/viewer.rs`).
pub fn page_long(viewport_px_width: u32, viewport_px_height: u32, spread_pages: u32) -> u32 {
    let pages = spread_pages.max(1);
    viewport_px_height
        .max(viewport_px_width / pages)
        .max(MIN_VIEW_LONG)
}

pub fn sharper_need(drawn_long_px: f32, full_long: u32, whole_max: u32) -> u32 {
    let drawn = if drawn_long_px.is_finite() && drawn_long_px > 0.0 {
        drawn_long_px.floor() as u32
    } else {
        0
    };
    let cap = whole_max.max(MIN_VIEW_LONG);
    let upper = full_long.min(cap).max(1);
    let lower = MIN_VIEW_LONG.min(upper);
    drawn.clamp(lower, upper)
}

/// Exact port of Rosier `Pane::request_sharper` (>25% hysteresis).
pub fn should_request_sharper(decoded_long: u32, need: u32) -> bool {
    need > decoded_long.saturating_add(decoded_long / SHARPER_HYSTERESIS_DIVISOR)
}

/// Exact port of Rosier `Pane::sharper_arrived` with generation gating.
pub fn should_accept_sharper_arrival(
    current_decoded_long: u32,
    arrived_need: u32,
    current_generation: u64,
    arrived_generation: u64,
) -> bool {
    arrived_generation == current_generation && arrived_need >= current_decoded_long
}

pub fn fit_rect(image_w: f32, image_h: f32, viewport_w: f32, viewport_h: f32) -> Rect {
    let iw = if image_w.is_finite() && image_w > 0.0 {
        image_w
    } else {
        1.0
    };
    let ih = if image_h.is_finite() && image_h > 0.0 {
        image_h
    } else {
        1.0
    };
    let vw = if viewport_w.is_finite() && viewport_w > 0.0 {
        viewport_w
    } else {
        0.0
    };
    let vh = if viewport_h.is_finite() && viewport_h > 0.0 {
        viewport_h
    } else {
        0.0
    };
    let scale = (vw / iw).min(vh / ih);
    let dw = iw * scale;
    let dh = ih * scale;
    Rect {
        x: (vw - dw) / 2.0,
        y: (vh - dh) / 2.0,
        width: dw,
        height: dh,
    }
}

pub fn base_rect(
    fit: Fit,
    image_w: f32,
    image_h: f32,
    viewport_w: f32,
    viewport_h: f32,
    full_w: f32,
    full_h: f32,
    px_scale: f32,
) -> Rect {
    let iw = if image_w.is_finite() && image_w > 0.0 {
        image_w
    } else {
        1.0
    };
    let ih = if image_h.is_finite() && image_h > 0.0 {
        image_h
    } else {
        1.0
    };
    let vw = if viewport_w.is_finite() && viewport_w > 0.0 {
        viewport_w
    } else {
        0.0
    };
    let vh = if viewport_h.is_finite() && viewport_h > 0.0 {
        viewport_h
    } else {
        0.0
    };
    match fit {
        Fit::Contain => fit_rect(iw, ih, vw, vh),
        Fit::Cover => {
            let s = (vw / iw).max(vh / ih);
            let dw = iw * s;
            let dh = ih * s;
            Rect {
                x: (vw - dw) / 2.0,
                y: (vh - dh) / 2.0,
                width: dw,
                height: dh,
            }
        }
        Fit::Stretch => Rect {
            x: 0.0,
            y: 0.0,
            width: vw,
            height: vh,
        },
        Fit::Width => {
            let s = vw / iw;
            let dh = ih * s;
            Rect {
                x: 0.0,
                y: (vh - dh) / 2.0,
                width: vw,
                height: dh,
            }
        }
        Fit::Height => {
            let s = vh / ih;
            let dw = iw * s;
            Rect {
                x: (vw - dw) / 2.0,
                y: 0.0,
                width: dw,
                height: vh,
            }
        }
        Fit::Original => {
            if full_w > 0.0 && full_h > 0.0 && px_scale > 0.0 {
                let dw = full_w / px_scale;
                let dh = full_h / px_scale;
                Rect {
                    x: (vw - dw) / 2.0,
                    y: (vh - dh) / 2.0,
                    width: dw,
                    height: dh,
                }
            } else {
                fit_rect(iw, ih, vw, vh)
            }
        }
    }
}

pub fn drawn_long_px(base: Rect, zoom: f32, px_scale: f32) -> f32 {
    let z = if zoom.is_finite() && zoom > 0.0 {
        zoom
    } else {
        1.0
    };
    let s = if px_scale.is_finite() && px_scale > 0.0 {
        px_scale
    } else {
        1.0
    };
    base.width.max(base.height) * z * s
}

#[derive(Clone, Copy, Debug, PartialEq)]
pub struct DetailEligibilityInput {
    pub has_frame: bool,
    pub frame_texel_width: u32,
    pub frame_texel_height: u32,
    pub full_width: u32,
    pub full_height: u32,
    pub viewport_width: f32,
    pub viewport_height: f32,
    pub px_scale: f32,
    pub zoom: f32,
    pub fit: Fit,
    pub is_video: bool,
    pub is_sphere: bool,
    pub is_shown: bool,
    pub frame_count: u32,
}

/// Exact port of Rosier `Pane::enlarged` (`src/pane.rs`).
pub fn is_enlarged_for_nearest(input: DetailEligibilityInput) -> bool {
    if !input.has_frame
        || input.is_video
        || input.is_sphere
        || input.frame_count > 1
        || input.zoom <= 1.0
        || input.viewport_width <= 0.0
        || input.viewport_height <= 0.0
        || input.full_width == 0
        || input.full_height == 0
    {
        return false;
    }
    let scale = if input.px_scale.is_finite() && input.px_scale > 0.0 {
        input.px_scale
    } else {
        1.0
    };
    let base = base_rect(
        input.fit,
        input.full_width as f32,
        input.full_height as f32,
        input.viewport_width,
        input.viewport_height,
        input.full_width as f32,
        input.full_height as f32,
        scale,
    );
    let full_long = input.full_width.max(input.full_height) as f32;
    drawn_long_px(base, input.zoom, scale) / full_long >= NEAREST_FROM
}

/// Exact port of Rosier `Pane::wants_detail` (`src/pane.rs`).
pub fn wants_detail_crop(input: DetailEligibilityInput) -> bool {
    if !input.has_frame
        || input.is_video
        || input.is_sphere
        || !input.is_shown
        || input.frame_count > 1
        || input.viewport_width <= 0.0
        || input.viewport_height <= 0.0
        || input.full_width == 0
        || input.full_height == 0
    {
        return false;
    }
    let have = input.frame_texel_width.max(input.frame_texel_height).max(1) as f32;
    let full = input.full_width.max(input.full_height) as f32;
    let scale = if input.px_scale.is_finite() && input.px_scale > 0.0 {
        input.px_scale
    } else {
        1.0
    };
    let base = base_rect(
        input.fit,
        input.full_width as f32,
        input.full_height as f32,
        input.viewport_width,
        input.viewport_height,
        input.full_width as f32,
        input.full_height as f32,
        scale,
    );
    let shown = drawn_long_px(base, input.zoom, scale);
    (full > have * DETAIL_TRIGGER_RATIO && shown > have * DETAIL_TRIGGER_RATIO)
        || is_enlarged_for_nearest(input)
}

#[derive(Clone, Copy, Debug, PartialEq)]
pub struct VisibleCropPlan {
    pub normalized: [f32; 4],
    pub crop_width_px: u32,
    pub crop_height_px: u32,
    pub source_crop_rect: Rect,
    pub resize_alg: CropResizeAlg,
}

/// Exact port of Rosier `pane::visible_part` (`src/pane.rs`).
pub fn visible_part(
    full_width: u32,
    full_height: u32,
    placement: Rect,
    viewport_width: f32,
    viewport_height: f32,
    px_scale: f32,
    upscale: bool,
) -> Option<VisibleCropPlan> {
    if full_width == 0
        || full_height == 0
        || placement.width <= 0.0
        || placement.height <= 0.0
        || viewport_width <= 0.0
        || viewport_height <= 0.0
    {
        return None;
    }
    let clamp01 = |v: f32| if v.is_finite() { v.clamp(0.0, 1.0) } else { 0.0 };
    let n0 = clamp01(-placement.x / placement.width);
    let n1 = clamp01(-placement.y / placement.height);
    let n2 = clamp01((viewport_width - placement.x) / placement.width);
    let n3 = clamp01((viewport_height - placement.y) / placement.height);
    if n2 <= n0 || n3 <= n1 {
        return None;
    }
    let scale = if px_scale.is_finite() && px_scale > 0.0 {
        px_scale
    } else {
        1.0
    };
    let calc_dim = |a: f32, b: f32, src: u32, shown: f32| -> u32 {
        let source = (b - a) * src as f32;
        let screen = (b - a) * shown * scale;
        let val = if upscale { screen } else { source.min(screen) };
        (val.round() as u32).max(1)
    };
    let fw = full_width as f32;
    let fh = full_height as f32;
    Some(VisibleCropPlan {
        normalized: [n0, n1, n2, n3],
        crop_width_px: calc_dim(n0, n2, full_width, placement.width),
        crop_height_px: calc_dim(n1, n3, full_height, placement.height),
        source_crop_rect: Rect {
            x: n0 * fw,
            y: n1 * fh,
            width: (n2 - n0) * fw,
            height: (n3 - n1) * fh,
        },
        resize_alg: if upscale {
            CropResizeAlg::Nearest
        } else {
            CropResizeAlg::Bilinear
        },
    })
}

pub fn is_crisp_upscale_eligible(
    drawn_long_px: f32,
    full_long: u32,
    enlarged: bool,
    crisp_enabled: bool,
) -> bool {
    if !crisp_enabled || enlarged || full_long == 0 || !drawn_long_px.is_finite() || drawn_long_px <= 0.0 {
        return false;
    }
    drawn_long_px > (full_long as f32) * CRISP_FROM
}

pub fn select_crisp_algorithm(
    full_width: u32,
    full_height: u32,
    budget: PlatformTierBudget,
) -> CrispAlg {
    if (full_width as u64).saturating_mul(full_height as u64) <= budget.crisp_max_line_pixels {
        CrispAlg::ArtCnn2x
    } else {
        CrispAlg::Lanczos3
    }
}

#[derive(Clone, Debug, PartialEq)]
pub struct DetailLayerSnapshot {
    pub generation: u64,
    pub normalized: [f32; 4],
    pub texel_width: u32,
    pub texel_height: u32,
    pub nearest: bool,
}

#[derive(Clone, Copy, Debug, PartialEq)]
pub struct ViewportCropRequest {
    pub generation: u64,
    pub wants_detail: bool,
    pub enlarged: bool,
    pub crop: Option<VisibleCropPlan>,
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum TileCropScheduleAction {
    Clear,
    LoadFullRes,
    DispatchCrop,
    Coalesce,
    Noop,
}

/// Pure `detail_busy` / `detail_again` coalescing & generation state machine
/// mirroring Rosier `viewer::update_detail`.
#[derive(Clone, Debug, PartialEq)]
pub struct TileCropScheduler {
    pub generation: u64,
    pub decoded_long: u32,
    pub full_res_ready: bool,
    pub full_res_loading: bool,
    pub detail_busy: bool,
    pub detail_again: bool,
    pub pending_crop: Option<VisibleCropPlan>,
    pub active_detail: Option<DetailLayerSnapshot>,
}

impl TileCropScheduler {
    pub fn new(generation: u64) -> Self {
        Self {
            generation: generation.max(1),
            decoded_long: 0,
            full_res_ready: false,
            full_res_loading: false,
            detail_busy: false,
            detail_again: false,
            pending_crop: None,
            active_detail: None,
        }
    }

    pub fn begin_page_generation(&mut self, next_generation: Option<u64>) -> u64 {
        let next_gen = match next_generation {
            Some(g) if g > self.generation => g,
            _ => self.generation + 1,
        };
        *self = Self::new(next_gen);
        next_gen
    }

    pub fn schedule_viewport_crop(
        &mut self,
        request: ViewportCropRequest,
    ) -> (TileCropScheduleAction, Option<VisibleCropPlan>) {
        if request.generation != self.generation {
            return (TileCropScheduleAction::Noop, None);
        }
        if !request.wants_detail || request.crop.is_none() {
            let had_state =
                self.active_detail.is_some() || self.detail_again || self.pending_crop.is_some();
            self.detail_again = false;
            self.pending_crop = None;
            self.active_detail = None;
            return (
                if had_state {
                    TileCropScheduleAction::Clear
                } else {
                    TileCropScheduleAction::Noop
                },
                None,
            );
        }
        let crop = request.crop.unwrap();
        if !self.full_res_ready {
            self.pending_crop = Some(crop);
            if !self.full_res_loading {
                self.full_res_loading = true;
                return (TileCropScheduleAction::LoadFullRes, None);
            }
            return (TileCropScheduleAction::Coalesce, None);
        }
        if self.detail_busy {
            self.detail_again = true;
            self.pending_crop = Some(crop);
            return (TileCropScheduleAction::Coalesce, None);
        }
        self.detail_busy = true;
        self.detail_again = false;
        self.pending_crop = None;
        (TileCropScheduleAction::DispatchCrop, Some(crop))
    }

    pub fn complete_full_res_load(
        &mut self,
        arrived_generation: u64,
    ) -> (bool, Option<VisibleCropPlan>) {
        if arrived_generation != self.generation {
            return (false, None);
        }
        self.full_res_ready = true;
        self.full_res_loading = false;
        if let Some(crop) = self.pending_crop.take()
            && !self.detail_busy
        {
            self.detail_busy = true;
            self.detail_again = false;
            return (true, Some(crop));
        }
        (true, None)
    }

    pub fn complete_detail_crop(
        &mut self,
        result: DetailLayerSnapshot,
    ) -> (bool, Option<VisibleCropPlan>) {
        if result.generation != self.generation {
            return (false, None);
        }
        self.active_detail = Some(result);
        if self.detail_again
            && let Some(next_crop) = self.pending_crop.take()
        {
            self.detail_busy = true;
            self.detail_again = false;
            return (true, Some(next_crop));
        }
        self.detail_busy = false;
        self.detail_again = false;
        self.pending_crop = None;
        (true, None)
    }
}

#[derive(Clone, Copy, Debug, PartialEq)]
pub struct AntiBleedFrameLayout {
    pub outer_rect: Rect,
    pub inner_rect: Rect,
    pub pad_x: f32,
    pub pad_y: f32,
}

/// Defense 1 — Reader main image `pad` (`ui.rs`).
pub fn anti_bleed_frame_layout(
    rect: Rect,
    texel_width: u32,
    texel_height: u32,
) -> AntiBleedFrameLayout {
    let pad_x = crate::layout::anti_bleed_pad(rect.width, texel_width);
    let pad_y = crate::layout::anti_bleed_pad(rect.height, texel_height);
    AntiBleedFrameLayout {
        outer_rect: rect,
        inner_rect: Rect {
            x: -pad_x,
            y: -pad_y,
            width: rect.width + 2.0 * pad_x,
            height: rect.height + 2.0 * pad_y,
        },
        pad_x,
        pad_y,
    }
}

/// Defense 2 — Browse thumbnail 2 px per-side overscan (`ui_browse.rs`).
pub fn thumbnail_overscan_scale(
    tile_width: f32,
    tile_height: f32,
    image_width: u32,
    image_height: u32,
    overscan_per_side_px: f32,
) -> f32 {
    let iw = image_width.max(1) as f32;
    let ih = image_height.max(1) as f32;
    let pad = if overscan_per_side_px.is_finite() {
        overscan_per_side_px.max(0.0)
    } else {
        THUMB_OVERSCAN_PX
    };
    let tw = if tile_width.is_finite() && tile_width > 0.0 {
        tile_width
    } else {
        0.0
    };
    let th = if tile_height.is_finite() && tile_height > 0.0 {
        tile_height
    } else {
        0.0
    };
    ((tw + pad * 2.0) / iw).max((th + pad * 2.0) / ih)
}

/// Defense 3 — Small-image integer pre-upscale factor (`resize.rs::room`).
pub fn roomy_scale_factor(
    decoded_width: u32,
    decoded_height: u32,
    full_width: u32,
    full_height: u32,
    target_long: u32,
) -> u32 {
    let side = decoded_width.max(decoded_height).max(1);
    let full_long = full_width.max(full_height);
    if side >= ROOM_ENOUGH || side < full_long {
        return 1;
    }
    let denom = side.saturating_mul(2).max(1);
    target_long.div_ceil(denom).max(1)
}
