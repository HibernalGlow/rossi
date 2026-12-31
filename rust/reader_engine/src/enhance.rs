//! Framework-independent super-resolution gate, prefetch target ordering,
//! and page display-source arbitration (original vs SR vs baked/overlay translation).
//!
//! Ported 1:1 from:
//! - `vendor/rossi/lib/reader/page_display_source.dart` (`rossi-96`)
//! - `vendor/rossi/lib/reader/super_resolution_gate.dart` (`rossi-98`)
//! - `vendor/rossi/lib/reader/super_resolution_queue.dart` (`rossi-100`)

pub const MIN_UPSCALE_RATIO: f64 = 1.1;
pub const MAX_UPSCALE_OUTPUT_PIXELS: u64 = 48_000_000;
pub const SWIN_UNET_TILE_SIZE: u32 = 384;
pub const SWIN_UNET_CONTEXT_OVERLAP: u32 = 64;

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum UpscaleGateDecision {
    Run,
    SkipInvalidDimensions,
    SkipInsufficientDisplayGain,
    SkipOutputExceedsPixelCap,
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct UpscaleGateResult {
    pub decision: UpscaleGateDecision,
    pub fitted_display_width: u32,
    pub fitted_display_height: u32,
    pub output_pixels: u64,
}

impl UpscaleGateResult {
    pub fn should_run(self) -> bool {
        self.decision == UpscaleGateDecision::Run
    }
}

/// Evaluates whether a page should trigger super-resolution inference (`rossi-98`).
/// Uses exact integer arithmetic (`display * 10 < source * 11`) matching Rossi Dart/Rust.
pub fn evaluate_upscale_gate(
    source_width: u32,
    source_height: u32,
    target_width: u32,
    target_height: u32,
    scale_factor: u32,
    force: bool,
) -> UpscaleGateResult {
    if source_width == 0 || source_height == 0 || scale_factor < 1 {
        return UpscaleGateResult {
            decision: UpscaleGateDecision::SkipInvalidDimensions,
            fitted_display_width: 0,
            fitted_display_height: 0,
            output_pixels: 0,
        };
    }
    if !force && (target_width == 0 || target_height == 0) {
        return UpscaleGateResult {
            decision: UpscaleGateDecision::SkipInvalidDimensions,
            fitted_display_width: 0,
            fitted_display_height: 0,
            output_pixels: 0,
        };
    }
    let out_w = (source_width as u64).saturating_mul(scale_factor as u64);
    let out_h = (source_height as u64).saturating_mul(scale_factor as u64);
    let output_pixels = out_w.saturating_mul(out_h);
    let (display_w, display_h) = if target_width > 0 && target_height > 0 {
        let fit_scale = (target_width as f64 / source_width as f64)
            .min(target_height as f64 / source_height as f64);
        (
            ((source_width as f64) * fit_scale).round().max(1.0) as u32,
            ((source_height as f64) * fit_scale).round().max(1.0) as u32,
        )
    } else {
        (source_width, source_height)
    };
    if force {
        return UpscaleGateResult {
            decision: UpscaleGateDecision::Run,
            fitted_display_width: display_w,
            fitted_display_height: display_h,
            output_pixels,
        };
    }
    if (display_w as u64) * 10 < (source_width as u64) * 11
        && (display_h as u64) * 10 < (source_height as u64) * 11
    {
        return UpscaleGateResult {
            decision: UpscaleGateDecision::SkipInsufficientDisplayGain,
            fitted_display_width: display_w,
            fitted_display_height: display_h,
            output_pixels,
        };
    }
    if output_pixels > MAX_UPSCALE_OUTPUT_PIXELS {
        return UpscaleGateResult {
            decision: UpscaleGateDecision::SkipOutputExceedsPixelCap,
            fitted_display_width: display_w,
            fitted_display_height: display_h,
            output_pixels,
        };
    }
    UpscaleGateResult {
        decision: UpscaleGateDecision::Run,
        fitted_display_width: display_w,
        fitted_display_height: display_h,
        output_pixels,
    }
}

/// Interleaved super-resolution target order: current, +1, -1, +2, -2, ... (`rossi-100`).
pub fn super_resolution_targets(
    current: usize,
    count: usize,
    forward: usize,
    back: usize,
) -> Vec<usize> {
    if count == 0 || current >= count {
        return Vec::new();
    }
    let mut result = vec![current];
    let max_d = forward.max(back);
    for distance in 1..=max_d {
        if distance <= forward
            && let Some(next) = current.checked_add(distance)
            && next < count
        {
            result.push(next);
        }
        if distance <= back
            && let Some(prev) = current.checked_sub(distance)
        {
            result.push(prev);
        }
    }
    result
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum PageDisplaySource {
    Original,
    SuperResolved,
    BakedPage,
    OverlayOnBase,
    BlockedByOriginalPreview,
}

#[derive(Clone, Copy, Debug, PartialEq, Eq, Default)]
pub enum TranslatedPageDisplayChoice {
    #[default]
    Baked,
    Overlay,
}

#[derive(Clone, Copy, Debug, Default, PartialEq, Eq)]
pub struct PageDisplayFacts {
    pub has_baked_page: bool,
    pub has_translation_layer: bool,
    pub has_overlay_base: bool,
    pub has_super_resolution: bool,
    pub translation_choice: TranslatedPageDisplayChoice,
    pub bypasses_enhanced_track: bool,
    pub upscale_enabled: bool,
}

/// Resolves the single authoritative display source for a page (`rossi-96`).
pub fn resolve_page_display_source(f: PageDisplayFacts) -> PageDisplaySource {
    if f.bypasses_enhanced_track {
        return PageDisplaySource::BlockedByOriginalPreview;
    }
    if f.has_baked_page {
        return PageDisplaySource::BakedPage;
    }
    if f.translation_choice == TranslatedPageDisplayChoice::Overlay
        && f.has_translation_layer
        && f.has_overlay_base
    {
        return PageDisplaySource::OverlayOnBase;
    }
    if f.upscale_enabled && f.has_super_resolution {
        return PageDisplaySource::SuperResolved;
    }
    PageDisplaySource::Original
}
