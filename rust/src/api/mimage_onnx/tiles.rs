//! ONNX 输出缓冲区、张量校验与 RGB 分块融合。
use std::sync::mpsc;

use anyhow::{Result, anyhow};
use image::{ImageBuffer, Rgb};
use ort::{
    session::Session,
    value::{TensorElementType, ValueType},
};
use rayon::prelude::*;
use wulfperl::ai_tiles::TileRect;

use super::TILE_OVERLAP;

const ROWS_PER_BAND: usize = 16;

/// 每次超分请求维护最多 4 个可复用原始输出缓冲区，消除每块 Tile 反复 `Vec` 分配与释放。
pub(super) struct RawBufferPool {
    return_rx: mpsc::Receiver<Vec<f32>>,
    pub(super) minted: usize,
    limit: usize,
}

impl RawBufferPool {
    pub(super) fn new(return_rx: mpsc::Receiver<Vec<f32>>, limit: usize) -> Self {
        Self {
            return_rx,
            minted: 0,
            limit: limit.max(1),
        }
    }

    pub(super) fn acquire(&mut self, required_len: usize) -> Vec<f32> {
        let mut buf = if let Ok(reused) = self.return_rx.try_recv() {
            reused
        } else if self.minted < self.limit {
            self.minted += 1;
            Vec::with_capacity(required_len)
        } else {
            self.return_rx
                .recv()
                .unwrap_or_else(|_| Vec::with_capacity(required_len))
        };
        buf.clear();
        if buf.capacity() < required_len {
            buf.reserve(required_len - buf.capacity());
        }
        buf
    }
}

pub(super) struct TileWork {
    pub(super) tile_rect: TileRect,
    pub(super) raw_buf: Vec<f32>,
    pub(super) sw: usize,
    pub(super) sh: usize,
    pub(super) scale: u32,
}

pub(super) fn input_tensor_is_fp16(session: &Session) -> bool {
    session.inputs().first().is_some_and(|input| {
        matches!(
            input.dtype(),
            ValueType::Tensor {
                ty: TensorElementType::Float16,
                ..
            }
        )
    })
}

pub(super) fn extract_output_into_pooled_buffer(
    value: &ort::value::DynValue,
    tile: usize,
    expected_scale: u32,
    pool: &mut RawBufferPool,
) -> Result<(Vec<f32>, usize, usize, u32)> {
    let is_fp16 = matches!(
        value.dtype(),
        ValueType::Tensor {
            ty: TensorElementType::Float16,
            ..
        }
    );
    let (dims, required_values, sh, sw, s, mut raw_buf) = if is_fp16 {
        let (shape, raw) = value
            .try_extract_tensor::<half::f16>()
            .map_err(|e| anyhow!("output fp16: {e:?}"))?;
        let dims: Vec<i64> = shape.iter().copied().collect();
        let (sh, sw, s, required_values) =
            validate_output_shape(&dims, raw.len(), tile, expected_scale)?;
        let mut buf = pool.acquire(required_values);
        buf.extend(raw[..required_values].iter().map(|v| v.to_f32()));
        (dims, required_values, sh, sw, s, buf)
    } else {
        let (shape, raw) = value
            .try_extract_tensor::<f32>()
            .map_err(|e| anyhow!("output: {e:?}"))?;
        let dims: Vec<i64> = shape.iter().copied().collect();
        let (sh, sw, s, required_values) =
            validate_output_shape(&dims, raw.len(), tile, expected_scale)?;
        let mut buf = pool.acquire(required_values);
        buf.extend_from_slice(&raw[..required_values]);
        (dims, required_values, sh, sw, s, buf)
    };
    let _ = (dims, required_values);
    let _ = &mut raw_buf;
    Ok((raw_buf, sw, sh, s))
}

fn validate_output_shape(
    shape: &[i64],
    raw_len: usize,
    tile: usize,
    expected_scale: u32,
) -> Result<(usize, usize, u32, usize)> {
    if shape.len() < 4 || shape[1] < 3 || shape[2] <= 0 || shape[3] <= 0 {
        return Err(anyhow!("mImage output shape is not RGB NCHW: {shape:?}"));
    }
    let sh = shape[2] as usize;
    let sw = shape[3] as usize;
    let required_values = 3usize
        .checked_mul(sh)
        .and_then(|value| value.checked_mul(sw))
        .ok_or_else(|| anyhow!("mImage output shape is too large: {shape:?}"))?;
    if raw_len < required_values {
        return Err(anyhow!(
            "mImage output tensor is truncated: {raw_len} values, expected at least {required_values}"
        ));
    }
    let s = (sh / tile).max(1) as u32;
    if s != expected_scale {
        return Err(anyhow!(
            "mImage model returned {s}x, expected {expected_scale}x output"
        ));
    }
    Ok((sh, sw, s, required_values))
}

/// 按行区间并行就地融合单块 Tile 到目标 `RgbImage`：
/// 保持 Tile 累加顺序不变，不分配全图 float 权重缓冲，且不抢占 `wulfperl` 解码池。
pub(super) fn blend_tile_into_rgb(
    pool: Option<&rayon::ThreadPool>,
    out: &mut ImageBuffer<Rgb<u8>, Vec<u8>>,
    out_w: u32,
    work: &TileWork,
) -> Result<()> {
    let x = work.tile_rect.x;
    let y = work.tile_rect.y;
    let tw = work.tile_rect.w as usize;
    let th = work.tile_rect.h as usize;
    let s = work.scale;
    let sw = work.sw;
    let sh = work.sh;
    let crop_w = tw * s as usize;
    let crop_h = th * s as usize;
    if crop_w > sw || crop_h > sh {
        return Err(anyhow!(
            "mImage output {sw}x{sh} is smaller than tile crop {crop_w}x{crop_h}"
        ));
    }

    let overlap_s = (TILE_OVERLAP * s).max(1) as usize;
    let ramp = overlap_s as f32;
    let has_left = x > 0;
    let has_top = y > 0;
    let horizontal: Vec<f32> = (0..crop_w)
        .map(|dx| {
            if has_left && dx < overlap_s {
                ((dx as f32 + 0.5) / ramp).clamp(0.0, 1.0)
            } else {
                1.0
            }
        })
        .collect();

    let out_w_usize = out_w as usize;
    let x_offset = x as usize * s as usize;
    let y_offset = y as usize * s as usize;
    let row_bytes = out_w_usize * 3;
    let output_data: &mut [u8] = out.as_mut();
    let out_slice = &mut output_data[y_offset * row_bytes..(y_offset + crop_h) * row_bytes];
    let plane = sh * sw;
    let raw = &work.raw_buf;

    let blend_band = |first_dy: usize, band_slice: &mut [u8]| {
        for (local_y, out_row_full) in band_slice.chunks_exact_mut(row_bytes).enumerate() {
            let dy = first_dy + local_y;
            let wy = if has_top && dy < overlap_s {
                ((dy as f32 + 0.5) / ramp).clamp(0.0, 1.0)
            } else {
                1.0
            };
            let output_row = &mut out_row_full[x_offset * 3..(x_offset + crop_w) * 3];
            let offset = dy * sw;
            let red = &raw[offset..offset + crop_w];
            let green = &raw[plane + offset..plane + offset + crop_w];
            let blue = &raw[2 * plane + offset..2 * plane + offset + crop_w];
            for (dx, pixel) in output_row.chunks_exact_mut(3).enumerate() {
                let alpha = wy * horizontal[dx];
                let r = red[dx].clamp(0.0, 1.0) * 255.0;
                let g = green[dx].clamp(0.0, 1.0) * 255.0;
                let b = blue[dx].clamp(0.0, 1.0) * 255.0;
                if alpha >= 0.9999 {
                    pixel[0] = r.round() as u8;
                    pixel[1] = g.round() as u8;
                    pixel[2] = b.round() as u8;
                } else {
                    let inv = 1.0 - alpha;
                    pixel[0] = (pixel[0] as f32 * inv + r * alpha)
                        .round()
                        .clamp(0.0, 255.0) as u8;
                    pixel[1] = (pixel[1] as f32 * inv + g * alpha)
                        .round()
                        .clamp(0.0, 255.0) as u8;
                    pixel[2] = (pixel[2] as f32 * inv + b * alpha)
                        .round()
                        .clamp(0.0, 255.0) as u8;
                }
            }
        }
    };

    if let Some(pool) = pool {
        let band_bytes = row_bytes * ROWS_PER_BAND;
        pool.install(|| {
            out_slice
                .par_chunks_mut(band_bytes)
                .enumerate()
                .for_each(|(band_idx, band_slice)| {
                    blend_band(band_idx * ROWS_PER_BAND, band_slice);
                });
        });
    } else {
        blend_band(0, out_slice);
    }

    Ok(())
}
