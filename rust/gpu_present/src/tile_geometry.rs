//! Task 4.9 · Pure-CPU tile & mip geometry planner (zero GPU / UI dependencies).
//!
//! Provides deterministic, testable tile planning for:
//! - Odd dimensions (`1025x769`, `16385x1000`) comparing Rossi's floor-shift mip grid
//!   against Lumia's ceil-div mip grid (`iFence/Lumia@7940a919`, MIT).
//! - Non-integer scales, 90°/270° rotation, dual-page spreads, tall webtoons (`4000x20000`),
//!   and 80 MP landscapes (`10000x8000`).
//! - Lanczos3 filter halo sizing (as opposed to Lumia's 1px bilinear gutter).
//! - Exact half-open scissor partition invariants (no missing last row/col, no shared-edge overlap).

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum MipRoundingPolicy {
    /// Rossi / WebGPU standard floor right-shift: `(dim >> shift).max(1)`.
    RossiFloorShift,
    /// Lumia ceil-div: `dim.div_ceil(1 << shift).max(1)`.
    LumiaCeilDiv,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum QuarterTurn {
    Deg0,
    Deg90,
    Deg180,
    Deg270,
}

/// Half-open integer rectangle `[x0, x1) x [y0, y1)`.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct PixelRect {
    pub x0: u32,
    pub y0: u32,
    pub x1: u32,
    pub y1: u32,
}

impl PixelRect {
    #[inline]
    pub fn width(self) -> u32 {
        self.x1.saturating_sub(self.x0)
    }

    #[inline]
    pub fn height(self) -> u32 {
        self.y1.saturating_sub(self.y0)
    }

    #[inline]
    pub fn area(self) -> u64 {
        self.width() as u64 * self.height() as u64
    }

    #[inline]
    pub fn intersect(self, other: Self) -> Option<Self> {
        let x0 = self.x0.max(other.x0);
        let y0 = self.y0.max(other.y0);
        let x1 = self.x1.min(other.x1);
        let y1 = self.y1.min(other.y1);
        if x0 < x1 && y0 < y1 {
            Some(Self { x0, y0, x1, y1 })
        } else {
            None
        }
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct PlannedTile {
    /// Destination scissor rect in render coordinates `[0, render_w) x [0, render_h)`.
    pub dst: PixelRect,
    /// Source sample rect (including Lanczos3 halo, aligned to `2^mip_shift` on origin).
    pub src: PixelRect,
    /// Mip-level dimensions of `src` under the selected [`MipRoundingPolicy`].
    pub mip_w: u32,
    pub mip_h: u32,
    /// Remainder source pixels `(src.width() & align_mask, src.height() & align_mask)`.
    pub unaligned_tail_px: (u32, u32),
}

#[derive(Debug, Clone, PartialEq)]
pub struct TilePlan {
    pub src_w: u32,
    pub src_h: u32,
    pub render_w: u32,
    pub render_h: u32,
    pub scale: f32,
    pub mip_shift: u32,
    pub residual_scale: f32,
    pub halo_mip: u32,
    pub halo_src: u32,
    pub dst_step: u32,
    pub tiles: Vec<PlannedTile>,
}

#[inline]
pub fn full_mip_levels(width: u32, height: u32) -> u32 {
    let max_dim = width.max(height);
    if max_dim == 0 {
        1
    } else {
        (u32::BITS - 1 - max_dim.leading_zeros()) + 1
    }
}

#[inline]
pub fn mip_dim(dim: u32, shift: u32, policy: MipRoundingPolicy) -> u32 {
    match policy {
        MipRoundingPolicy::RossiFloorShift => (dim >> shift).max(1),
        MipRoundingPolicy::LumiaCeilDiv => {
            if shift >= u32::BITS {
                1
            } else {
                dim.div_ceil(1u32 << shift).max(1)
            }
        }
    }
}

#[inline]
pub fn rotated_dimensions(width: u32, height: u32, turn: QuarterTurn) -> (u32, u32) {
    match turn {
        QuarterTurn::Deg0 | QuarterTurn::Deg180 => (width, height),
        QuarterTurn::Deg90 | QuarterTurn::Deg270 => (height, width),
    }
}

/// Computes Lanczos3 halo in mip texels and source pixels, matching `wgpu_resampler/render.rs`.
#[inline]
pub fn lanczos3_halo(residual_scale: f32, mip_shift: u32, tile_limit: u32) -> (u32, u32) {
    let clamped_residual = residual_scale.clamp(1e-4, 1.0);
    let halo_mip = ((3.0 / clamped_residual).ceil() as u32 + 2).min(12);
    let halo_src = (halo_mip << mip_shift.min(10)).min(tile_limit / 4);
    (halo_mip, halo_src)
}

/// Plans tiled coverage over the full rendered image (optionally culled to a visible `viewport`
/// in render coordinates `[0, render_w) x [0, render_h)` for webtoon / zoomed-in panning).
pub fn plan_tiles(
    src_w: u32,
    src_h: u32,
    target_w: u32,
    target_h: u32,
    max_device_dim: u32,
    policy: MipRoundingPolicy,
    visible_viewport: Option<PixelRect>,
) -> TilePlan {
    if src_w == 0 || src_h == 0 || target_w == 0 || target_h == 0 {
        return TilePlan {
            src_w,
            src_h,
            render_w: 0,
            render_h: 0,
            scale: 0.0,
            mip_shift: 0,
            residual_scale: 1.0,
            halo_mip: 0,
            halo_src: 0,
            dst_step: 1,
            tiles: Vec::new(),
        };
    }

    let scale = (target_w as f32 / src_w as f32).min(target_h as f32 / src_h as f32);
    let render_w = ((src_w as f32 * scale).round() as u32).clamp(1, target_w);
    let render_h = ((src_h as f32 * scale).round() as u32).clamp(1, target_h);

    let mip_lod = if scale < 1.0 {
        (1.0 / scale).log2().floor().max(0.0)
    } else {
        0.0
    };
    let tile_limit = max_device_dim.min(4096).max(512);
    let max_tile_lod = full_mip_levels(tile_limit, tile_limit).saturating_sub(1) as f32;
    let sample_lod = mip_lod.min(max_tile_lod);
    let residual_scale = (scale * (2.0f32).powf(sample_lod)).min(1.0);
    let mip_shift = sample_lod.max(0.0) as u32;

    let align = 1u32 << mip_shift.min(10);
    let align_mask = align - 1;
    let (halo_mip, halo_src) = lanczos3_halo(residual_scale, mip_shift, tile_limit);
    let max_inner_src = tile_limit.saturating_sub(halo_src * 2).max(256);
    let dst_step = ((max_inner_src as f32 * scale).floor() as u32).max(1);

    let full_rect = PixelRect {
        x0: 0,
        y0: 0,
        x1: render_w,
        y1: render_h,
    };
    let cull_rect = visible_viewport.and_then(|vp| vp.intersect(full_rect));

    let mut tiles = Vec::new();
    let mut dy0 = 0u32;
    while dy0 < render_h {
        let dh = (render_h - dy0).min(dst_step);
        let mut dx0 = 0u32;
        while dx0 < render_w {
            let dw = (render_w - dx0).min(dst_step);
            let dst = PixelRect {
                x0: dx0,
                y0: dy0,
                x1: dx0 + dw,
                y1: dy0 + dh,
            };
            if visible_viewport.is_none() || cull_rect.and_then(|vp| dst.intersect(vp)).is_some() {
                let raw_sx0 = ((dx0 as f32 / scale).floor() as u32).saturating_sub(halo_src);
                let raw_sy0 = ((dy0 as f32 / scale).floor() as u32).saturating_sub(halo_src);
                let sx0 = raw_sx0 & !align_mask;
                let sy0 = raw_sy0 & !align_mask;
                let want_sx1 = (((dx0 + dw) as f32 / scale).ceil() as u32) + halo_src;
                let want_sy1 = (((dy0 + dh) as f32 / scale).ceil() as u32) + halo_src;
                let sx1 = ((want_sx1 + align_mask) & !align_mask)
                    .min(src_w)
                    .min(sx0 + tile_limit);
                let sy1 = ((want_sy1 + align_mask) & !align_mask)
                    .min(src_h)
                    .min(sy0 + tile_limit);
                let tile_sw = sx1.saturating_sub(sx0).max(1);
                let tile_sh = sy1.saturating_sub(sy0).max(1);
                tiles.push(PlannedTile {
                    dst,
                    src: PixelRect {
                        x0: sx0,
                        y0: sy0,
                        x1: sx1,
                        y1: sy1,
                    },
                    mip_w: mip_dim(tile_sw, mip_shift, policy),
                    mip_h: mip_dim(tile_sh, mip_shift, policy),
                    unaligned_tail_px: (tile_sw & align_mask, tile_sh & align_mask),
                });
            }
            dx0 += dst_step;
        }
        dy0 += dst_step;
    }

    TilePlan {
        src_w,
        src_h,
        render_w,
        render_h,
        scale,
        mip_shift,
        residual_scale,
        halo_mip,
        halo_src,
        dst_step,
        tiles,
    }
}

/// Verifies that `plan.tiles` form an exact disjoint partition of `[0, render_w) x [0, render_h)`
/// with zero missing pixels on the last row/col and zero double-painted overlap on shared edges.
pub fn verify_exact_scissor_partition(plan: &TilePlan) -> bool {
    let expected_area = plan.render_w as u64 * plan.render_h as u64;
    let sum_area: u64 = plan.tiles.iter().map(|t| t.dst.area()).sum();
    if sum_area != expected_area {
        return false;
    }
    for (i, a) in plan.tiles.iter().enumerate() {
        if a.dst.x1 > plan.render_w || a.dst.y1 > plan.render_h {
            return false;
        }
        for b in &plan.tiles[i + 1..] {
            if a.dst.intersect(b.dst).is_some() {
                return false;
            }
        }
    }
    true
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn odd_1025x769_mip_ladder_diverges_by_one_texel_between_rossi_and_lumia() {
        let expected = [
            (0, (1025, 769), (1025, 769)),
            (1, (512, 384), (513, 385)),
            (2, (256, 192), (257, 193)),
            (3, (128, 96), (129, 97)),
            (4, (64, 48), (65, 49)),
        ];
        for (shift, rossi_exp, lumia_exp) in expected {
            assert_eq!(
                (
                    mip_dim(1025, shift, MipRoundingPolicy::RossiFloorShift),
                    mip_dim(769, shift, MipRoundingPolicy::RossiFloorShift),
                ),
                rossi_exp
            );
            assert_eq!(
                (
                    mip_dim(1025, shift, MipRoundingPolicy::LumiaCeilDiv),
                    mip_dim(769, shift, MipRoundingPolicy::LumiaCeilDiv),
                ),
                lumia_exp
            );
        }
    }

    #[test]
    fn odd_1025x769_non_integer_scale_and_rotation_preserve_partition() {
        // Non-integer scale (~0.333x) on 1025x769
        let plan = plan_tiles(
            1025,
            769,
            342,
            256,
            16384,
            MipRoundingPolicy::RossiFloorShift,
            None,
        );
        assert_eq!((plan.render_w, plan.render_h), (341, 256));
        assert_eq!(plan.mip_shift, 1);
        assert_eq!((plan.halo_mip, plan.halo_src), (7, 14));
        assert!(verify_exact_scissor_partition(&plan));
        assert_eq!(plan.tiles[0].unaligned_tail_px, (1, 1));

        // 90-degree rotation swaps dimensions to 769x1025
        let (rw, rh) = rotated_dimensions(1025, 769, QuarterTurn::Deg90);
        assert_eq!((rw, rh), (769, 1025));
        let rot_plan = plan_tiles(
            rw,
            rh,
            256,
            342,
            16384,
            MipRoundingPolicy::LumiaCeilDiv,
            None,
        );
        assert!(verify_exact_scissor_partition(&rot_plan));
        assert_eq!(
            (rot_plan.tiles[0].mip_w, rot_plan.tiles[0].mip_h),
            (385, 513)
        );
    }

    #[test]
    fn poc1_80mp_landscape_and_webtoon_culling_cover_without_overlap() {
        let landscape = plan_tiles(
            10000,
            8000,
            2560,
            1440,
            16384,
            MipRoundingPolicy::RossiFloorShift,
            None,
        );
        assert_eq!(landscape.tiles.len(), 6);
        assert_eq!(
            (landscape.mip_shift, landscape.halo_mip, landscape.halo_src),
            (2, 7, 28)
        );
        assert!(verify_exact_scissor_partition(&landscape));

        let webtoon_full = plan_tiles(
            4000,
            20000,
            1440,
            2560,
            16384,
            MipRoundingPolicy::RossiFloorShift,
            None,
        );
        assert_eq!(webtoon_full.tiles.len(), 5);
        assert_eq!(
            (
                webtoon_full.mip_shift,
                webtoon_full.halo_mip,
                webtoon_full.halo_src
            ),
            (2, 8, 32)
        );
        assert!(verify_exact_scissor_partition(&webtoon_full));

        // Visible viewport culling on tall webtoon (only middle band visible)
        let webtoon_culled = plan_tiles(
            4000,
            20000,
            1440,
            2560,
            16384,
            MipRoundingPolicy::RossiFloorShift,
            Some(PixelRect {
                x0: 0,
                y0: 600,
                x1: 512,
                y1: 1200,
            }),
        );
        assert!(webtoon_culled.tiles.len() < webtoon_full.tiles.len());
        assert_eq!(webtoon_culled.tiles.len(), 2);
    }

    #[test]
    fn single_edge_limit_16384_vs_16385_flags_tail_pixel_on_overflow() {
        let exact = plan_tiles(
            16384,
            1000,
            2560,
            1440,
            16384,
            MipRoundingPolicy::RossiFloorShift,
            None,
        );
        let over = plan_tiles(
            16385,
            1000,
            2560,
            1440,
            16384,
            MipRoundingPolicy::RossiFloorShift,
            None,
        );
        assert_eq!(exact.tiles.len(), 5);
        assert_eq!(over.tiles.len(), 5);
        assert!(verify_exact_scissor_partition(&exact));
        assert!(verify_exact_scissor_partition(&over));
        assert_eq!(exact.tiles.last().unwrap().unaligned_tail_px, (0, 0));
        assert_eq!(over.tiles.last().unwrap().unaligned_tail_px, (1, 0));
    }
}
