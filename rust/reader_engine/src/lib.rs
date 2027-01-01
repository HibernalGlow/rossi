//! Framework-independent Rossi Reader. All dimensions are physical pixels.
use std::sync::Arc;
pub use wulfperl::decode::PagePixels;
pub mod ambient;
mod avif;
mod engine;
pub mod enhance;
pub mod layout;
mod raster;
pub mod scheduler;
pub mod sorting;
#[cfg(feature = "super-resolution")]
pub mod super_resolution;
pub mod tile_plan;
pub mod trim;
pub use engine::{BookHandle, Budget, CacheStats};
pub use raster::{WHOLE_MAX, cut};

#[derive(Clone, Copy, Debug, Default)]
pub struct Timings {
    pub read_us: u64,
    pub decode_us: u64,
    pub resize_us: u64,
}

#[derive(Clone, Debug)]
pub struct Detail {
    pub rect: [f32; 4],
    pub pixels: Arc<PagePixels>,
}

#[derive(Clone, Debug)]
pub struct FrameSet {
    pub epoch: u64,
    pub page: usize,
    pub source_size: (u32, u32),
    pub base: Arc<PagePixels>,
    pub detail: Option<Detail>,
    pub timings: Timings,
}

#[derive(Clone, Copy, Debug, PartialEq)]
pub struct ViewState {
    pub page: usize,
    pub width: u32,
    pub height: u32,
    pub zoom: f32,
    pub visible: [f32; 4],
    pub crisp: bool,
    pub nearest: bool,
    pub fit: layout::Fit,
}

impl ViewState {
    pub fn new(page: usize, width: u32, height: u32) -> Self {
        Self {
            page,
            width,
            height,
            zoom: 1.,
            visible: [0., 0., 1., 1.],
            crisp: false,
            nearest: false,
            fit: layout::Fit::Original,
        }
    }

    pub fn is_original(&self) -> bool {
        self.fit == layout::Fit::Original && self.zoom == 1.0
    }
}

/// Pixels transferred to a caller that owns its own presentation cache.
pub enum BasePixels {
    Rgba(PagePixels),
    /// Full resolution, top-left first in row-major tile order. The last
    /// column and row are tightly packed at their actual dimensions.
    BgraTiles {
        width: u32,
        height: u32,
        edge: u32,
        tiles: Vec<Vec<u8>>,
    },
}
