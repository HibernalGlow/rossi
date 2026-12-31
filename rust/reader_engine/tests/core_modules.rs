//! Comprehensive unit/integration tests for framework-independent core modules
//! ported from Rosier (`pane.rs`, `ui.rs`, `ui_browse.rs`, `resize.rs`, `viewer.rs`)
//! and Rossi (`reader-feature-ledger.json`: rossi-70, 71, 75, 76, 78, 79, 96, 98, 100).

use rossi_reader_engine::{
    PagePixels,
    ambient::{self, AMBIENT_STOPS, AmbientPalette, parse_hex_color},
    enhance::{
        MAX_UPSCALE_OUTPUT_PIXELS, PageDisplayFacts, PageDisplaySource,
        TranslatedPageDisplayChoice, UpscaleGateDecision, evaluate_upscale_gate,
        resolve_page_display_source, super_resolution_targets,
    },
    layout::{Fit, Rect},
    tile_plan::{
        self, CrispAlg, CropResizeAlg, DetailEligibilityInput, DetailLayerSnapshot, PlatformTier,
        PlatformTierBudget, TileCropScheduleAction, TileCropScheduler, ViewportCropRequest,
    },
    trim::{AutoTrimOptions, MarginFitCache, PageTrimLayout, TrimRect, detect_surface_trim},
};

fn make_rgba(w: u32, h: u32, f: impl Fn(u32, u32) -> [u8; 4]) -> Vec<u8> {
    let mut out = Vec::with_capacity((w * h * 4) as usize);
    for y in 0..h {
        for x in 0..w {
            out.extend_from_slice(&f(x, y));
        }
    }
    out
}

// ── tile_plan.rs (Rosier pane.rs / ui.rs / ui_browse.rs / resize.rs / viewer.rs) ──

#[test]
fn tile_plan_budgets_hysteresis_and_anti_bleed_defenses() {
    let desktop = PlatformTierBudget::for_tier(PlatformTier::Desktop, None);
    assert_eq!(desktop.whole_max, 8192);
    assert_eq!(desktop.early_long, 1920);
    let clamped = PlatformTierBudget::for_tier(PlatformTier::Desktop, Some(4096));
    assert_eq!(clamped.whole_max, 4096);
    let mobile = PlatformTierBudget::for_tier(PlatformTier::Mobile, None);
    assert_eq!(mobile.whole_max, 4096);

    // pane::full_res_long
    assert_eq!(tile_plan::full_res_long(9504, 6336, 250_000_000), 9504);
    assert!(tile_plan::full_res_long(30_000, 20_000, 250_000_000) < 30_000);

    // viewer::view_long & page_long
    assert_eq!(tile_plan::view_long(1920, 1080), 1920);
    assert_eq!(tile_plan::view_long(100, 120), 256);
    assert_eq!(tile_plan::page_long(2000, 900, 2), 1000);

    // Pane::request_sharper (>25% hysteresis) & sharper_arrived (generation gate)
    assert!(!tile_plan::should_request_sharper(1000, 1250));
    assert!(tile_plan::should_request_sharper(1000, 1251));
    assert!(tile_plan::should_accept_sharper_arrival(1000, 1200, 5, 5));
    assert!(!tile_plan::should_accept_sharper_arrival(1000, 1200, 5, 4));
    assert!(!tile_plan::should_accept_sharper_arrival(1200, 1000, 5, 5));

    // Crisp upscale eligibility & algorithm selection
    assert!(tile_plan::is_crisp_upscale_eligible(1100.0, 1000, false, true));
    assert!(!tile_plan::is_crisp_upscale_eligible(1040.0, 1000, false, true));
    assert!(!tile_plan::is_crisp_upscale_eligible(2500.0, 1000, true, true));
    assert_eq!(
        tile_plan::select_crisp_algorithm(2000, 2000, desktop),
        CrispAlg::ArtCnn2x
    );
    assert_eq!(
        tile_plan::select_crisp_algorithm(3000, 2000, desktop),
        CrispAlg::Lanczos3
    );

    // 3 Anti-Bleed defenses
    let ab = tile_plan::anti_bleed_frame_layout(
        Rect {
            x: 10.0,
            y: 20.0,
            width: 800.0,
            height: 600.0,
        },
        101,
        101,
    );
    assert_eq!(ab.pad_x, 4.0);
    assert_eq!(ab.inner_rect.x, -4.0);
    assert_eq!(ab.inner_rect.width, 808.0);
    assert!((tile_plan::thumbnail_overscan_scale(200.0, 100.0, 100, 100, 2.0) - 2.04).abs() < 1e-5);
    assert_eq!(tile_plan::roomy_scale_factor(128, 128, 128, 128, 1024), 4);
    assert_eq!(tile_plan::roomy_scale_factor(512, 512, 512, 512, 1024), 1);
}

#[test]
fn tile_plan_detail_eligibility_visible_crop_and_coalescing_scheduler() {
    let input = DetailEligibilityInput {
        has_frame: true,
        frame_texel_width: 2000,
        frame_texel_height: 1500,
        full_width: 9504,
        full_height: 6336,
        viewport_width: 1200.0,
        viewport_height: 800.0,
        px_scale: 2.0,
        zoom: 3.0,
        fit: Fit::Contain,
        is_video: false,
        is_sphere: false,
        is_shown: true,
        frame_count: 1,
    };
    assert!(tile_plan::wants_detail_crop(input));
    assert!(!tile_plan::is_enlarged_for_nearest(input));

    let placement = Rect {
        x: -600.0,
        y: -400.0,
        width: 2400.0,
        height: 1600.0,
    };
    let crop1 = tile_plan::visible_part(9504, 6336, placement, 1200.0, 800.0, 2.0, false).unwrap();
    assert_eq!(crop1.normalized, [0.25, 0.25, 0.75, 0.75]);
    assert_eq!(crop1.resize_alg, CropResizeAlg::Bilinear);
    assert_eq!((crop1.crop_width_px, crop1.crop_height_px), (2400, 1600));

    let crop2 = tile_plan::visible_part(
        9504,
        6336,
        Rect {
            x: 0.0,
            y: 0.0,
            width: 2400.0,
            height: 1600.0,
        },
        1200.0,
        800.0,
        2.0,
        true,
    )
    .unwrap();
    assert_eq!(crop2.resize_alg, CropResizeAlg::Nearest);

    // detail_busy / detail_again coalescing + generation discard
    let mut sched = TileCropScheduler::new(1);
    let (act, disp) = sched.schedule_viewport_crop(ViewportCropRequest {
        generation: 1,
        wants_detail: true,
        enlarged: false,
        crop: Some(crop1),
    });
    assert_eq!(act, TileCropScheduleAction::LoadFullRes);
    assert!(disp.is_none());

    let (act, _) = sched.schedule_viewport_crop(ViewportCropRequest {
        generation: 1,
        wants_detail: true,
        enlarged: false,
        crop: Some(crop2),
    });
    assert_eq!(act, TileCropScheduleAction::Coalesce);

    // Stale full-res arrival rejected
    assert_eq!(sched.complete_full_res_load(99), (false, None));
    // Valid full-res arrival dispatches latest coalesced crop2
    let (accepted, disp) = sched.complete_full_res_load(1);
    assert!(accepted);
    assert_eq!(disp, Some(crop2));
    assert!(sched.detail_busy);

    // Another viewport pan while detail_busy sets detail_again
    let (act, _) = sched.schedule_viewport_crop(ViewportCropRequest {
        generation: 1,
        wants_detail: true,
        enlarged: false,
        crop: Some(crop1),
    });
    assert_eq!(act, TileCropScheduleAction::Coalesce);
    assert!(sched.detail_again);

    // Completing crop2 triggers immediate rerun of crop1
    let snap = DetailLayerSnapshot {
        generation: 1,
        normalized: crop2.normalized,
        texel_width: crop2.crop_width_px,
        texel_height: crop2.crop_height_px,
        nearest: true,
    };
    let (accepted, rerun) = sched.complete_detail_crop(snap.clone());
    assert!(accepted);
    assert_eq!(rerun, Some(crop1));

    // Page turn bumps generation and rejects stale crop completion
    let g2 = sched.begin_page_generation(None);
    assert_eq!(g2, 2);
    assert_eq!(sched.complete_detail_crop(snap), (false, None));
}

// ── trim.rs (rossi-75, rossi-76, rossi-78, rossi-79) ──

#[test]
fn trim_options_detect_lru_cache_and_page_layout() {
    let opts = AutoTrimOptions {
        tolerance: 100,
        max_crop_percent: 35,
        safety_margin_permille: 2,
    }
    .clamped();
    assert_eq!(opts.tolerance, 64);
    assert_eq!(opts.max_crop_percent, 20);
    assert_eq!(opts.safety_margin_permille, 6);
    assert_eq!(opts.cache_key(), "64:20:6");

    // Protect caps crop depth at max_crop_percent and adds safety margin
    let protected = AutoTrimOptions {
        tolerance: 24,
        max_crop_percent: 10,
        safety_margin_permille: 16, // +1% extra margin
    }
    .protect(Some(TrimRect {
        left: 0.25,
        top: 0.05,
        right: 0.75,
        bottom: 0.95,
    }))
    .unwrap();
    assert!((protected.left - 0.10).abs() < 1e-5);
    assert!((protected.top - 0.04).abs() < 1e-5);
    assert!((protected.right - 0.90).abs() < 1e-5);
    assert!((protected.bottom - 0.96).abs() < 1e-5);

    // max_crop_percent == 0 disables trimming
    assert!(
        AutoTrimOptions {
            max_crop_percent: 0,
            ..Default::default()
        }
        .protect(Some(protected))
        .is_none()
    );

    // White border around dark manga panel -> detected and trimmed
    let bordered = make_rgba(120, 120, |x, y| {
        if (20..100).contains(&x) && (20..100).contains(&y) {
            [20, 20, 20, 255]
        } else {
            [255, 255, 255, 255]
        }
    });
    let trimmed = detect_surface_trim(&bordered, 120, 120, AutoTrimOptions::default()).unwrap();
    assert!(trimmed.left > 0.05 && trimmed.right < 0.95);
    assert!(trimmed.top > 0.05 && trimmed.bottom < 0.95);

    // Full-bleed dark page -> no trim
    let full_bleed = make_rgba(80, 80, |x, y| {
        [((x * 3) % 255) as u8, ((y * 5) % 255) as u8, 80, 255]
    });
    assert!(detect_surface_trim(&full_bleed, 80, 80, AutoTrimOptions::default()).is_none());

    // MarginFitCache bounded LRU eviction
    let mut cache = MarginFitCache::with_capacity(2);
    let r1 = cache.bbox_for_page(1, 0, &bordered, 120, 120, AutoTrimOptions::default());
    assert_eq!(r1, Some(trimmed));
    let _ = cache.bbox_for_page(1, 1, &full_bleed, 80, 80, AutoTrimOptions::default());
    assert_eq!(cache.len(), 2);
    let _ = cache.bbox_for_file(
        "/tmp/p.png",
        1,
        1024,
        12345,
        &bordered,
        120,
        120,
        AutoTrimOptions::default(),
    );
    assert_eq!(cache.len(), 2);
    cache.clear();
    assert!(cache.is_empty());

    // PageTrimLayout
    let mut layout = PageTrimLayout::default();
    let key = AutoTrimOptions::default().cache_key();
    assert!(!layout.has_result_for(0, &key));
    assert!(layout.report(0, key.clone(), Some(trimmed)));
    assert!(!layout.report(0, key.clone(), Some(trimmed)));
    assert!(layout.has_result_for(0, &key));
    assert_eq!(layout.rect_for(0, &key), Some(trimmed));
    assert_eq!(layout.rect_for(0, "other:key"), None);
    assert!(layout.invalidate(0));
    assert!(!layout.has_result_for(0, &key));
}

// ── ambient.rs (rossi-70, rossi-71) ──

#[test]
fn ambient_sampler_palette_lerp_dim_and_hex() {
    let solid = make_rgba(64, 48, |_, _| [200, 30, 40, 255]);
    let p = ambient::sample_rgba(&solid, 64, 48);
    assert_eq!(p.average, [200, 30, 40]);
    assert_eq!(p.top.len(), AMBIENT_STOPS);

    // Left red / right blue directional check
    let lr = make_rgba(80, 60, |x, _| {
        if x < 40 {
            [255, 0, 0, 255]
        } else {
            [0, 0, 255, 255]
        }
    });
    let lr_pal = ambient::sample_rgba(&lr, 80, 60);
    assert!(lr_pal.left.iter().all(|c| c[0] > 200 && c[2] < 40));
    assert!(lr_pal.right.iter().all(|c| c[2] > 200 && c[0] < 40));

    // Transparent border skipped
    let transp_border = make_rgba(40, 40, |x, y| {
        if x == 0 || y == 0 || x == 39 || y == 39 {
            [0, 0, 0, 0]
        } else {
            [0, 220, 220, 255]
        }
    });
    let tb_pal = ambient::sample_rgba(&transp_border, 40, 40);
    assert!(tb_pal.average[1] > 100 && tb_pal.average[2] > 100);

    // Luma8 PagePixels support
    let luma_pixels = PagePixels {
        width: 32,
        height: 32,
        source_width: 32,
        source_height: 32,
        rgba: vec![120; 32 * 32],
    };
    let luma_pal = ambient::sample_edge_palette(&luma_pixels);
    assert_eq!(luma_pal.average, [120, 120, 120]);

    // Palette flat, lerp, dim, hex, probe JSON
    let a = AmbientPalette::flat([0, 0, 0]);
    let b = AmbientPalette::flat([200, 100, 50]);
    let mid = a.lerp_to(&b, 0.5);
    assert_eq!(mid.average, [100, 50, 25]);
    let dimmed = b.dimmed(50);
    assert_eq!(dimmed.average, [100, 50, 25]);
    assert_eq!(b.dimmed(100).average, [0, 0, 0]);
    assert_eq!(parse_hex_color("#123456"), Some([0x12, 0x34, 0x56]));
    assert_eq!(parse_hex_color("ffabcdef"), Some([0xab, 0xcd, 0xef]));
    assert_eq!(parse_hex_color("bad"), None);
    let json = AmbientPalette::flat([0x12, 0x34, 0x56]).to_probe_json();
    assert!(json.contains("\"#123456\"") && !json.contains('\n'));
}

// ── enhance.rs (rossi-96, rossi-98, rossi-100) ──

#[test]
fn enhance_sr_gate_targets_and_display_source_arbitration() {
    // Invalid dimensions
    assert_eq!(
        evaluate_upscale_gate(0, 1000, 2000, 2000, 2, false).decision,
        UpscaleGateDecision::SkipInvalidDimensions
    );
    // Insufficient gain (< 1.1x)
    let low_gain = evaluate_upscale_gate(1000, 1000, 1090, 1090, 2, false);
    assert_eq!(
        low_gain.decision,
        UpscaleGateDecision::SkipInsufficientDisplayGain
    );
    assert!(!low_gain.should_run());

    // Exact 1.1x boundary passes
    let ok = evaluate_upscale_gate(1000, 1000, 1100, 1100, 2, false);
    assert_eq!(ok.decision, UpscaleGateDecision::Run);
    assert!(ok.should_run());
    assert_eq!(ok.output_pixels, 4_000_000);

    // Output exceeds 48 MP cap
    let capped = evaluate_upscale_gate(4000, 4000, 8000, 8000, 2, false);
    assert!(capped.output_pixels > MAX_UPSCALE_OUTPUT_PIXELS);
    assert_eq!(
        capped.decision,
        UpscaleGateDecision::SkipOutputExceedsPixelCap
    );

    // Force bypasses gain & pixel cap
    let forced = evaluate_upscale_gate(4000, 4000, 0, 0, 2, true);
    assert_eq!(forced.decision, UpscaleGateDecision::Run);

    // super_resolution_targets interleaved ordering
    assert_eq!(super_resolution_targets(2, 6, 3, 2), vec![2, 3, 1, 4, 0, 5]);
    assert_eq!(super_resolution_targets(0, 3, 2, 2), vec![0, 1, 2]);
    assert!(super_resolution_targets(5, 5, 2, 2).is_empty());

    // resolve_page_display_source precedence matrix
    let base = PageDisplayFacts {
        has_baked_page: true,
        has_translation_layer: true,
        has_overlay_base: true,
        has_super_resolution: true,
        translation_choice: TranslatedPageDisplayChoice::Overlay,
        bypasses_enhanced_track: true,
        upscale_enabled: true,
    };
    assert_eq!(
        resolve_page_display_source(base),
        PageDisplaySource::BlockedByOriginalPreview
    );
    assert_eq!(
        resolve_page_display_source(PageDisplayFacts {
            bypasses_enhanced_track: false,
            ..base
        }),
        PageDisplaySource::BakedPage
    );
    assert_eq!(
        resolve_page_display_source(PageDisplayFacts {
            bypasses_enhanced_track: false,
            has_baked_page: false,
            ..base
        }),
        PageDisplaySource::OverlayOnBase
    );
    // Missing overlay base falls back to SR
    assert_eq!(
        resolve_page_display_source(PageDisplayFacts {
            bypasses_enhanced_track: false,
            has_baked_page: false,
            has_overlay_base: false,
            ..base
        }),
        PageDisplaySource::SuperResolved
    );
    // SR disabled falls back to Original
    assert_eq!(
        resolve_page_display_source(PageDisplayFacts {
            bypasses_enhanced_track: false,
            has_baked_page: false,
            has_overlay_base: false,
            upscale_enabled: false,
            ..base
        }),
        PageDisplaySource::Original
    );
}
