//! Rosier book::Layout, viewer/{pages,column,loupe}, pane::visible_part.
//! Positions and dimensions are physical pixels. Normalized coordinates use xyxy.
use crate::ViewState;
pub use rosier_backend::book::Layout;
use std::ops::Range;

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Fit {
    Contain,
    Cover,
    Width,
    Height,
    Original,
    Stretch,
}

/// Page indices in screen order, including the cover and wide-page exceptions.
pub fn spread(
    layout: Layout,
    page: usize,
    len: usize,
    alone: impl Fn(usize) -> bool,
) -> Vec<usize> {
    if page >= len {
        return vec![];
    }
    let start = layout.view_start_in(page, &alone);
    let mut pages = layout.view_in(start, len, &alone);
    if layout.rtl {
        pages.reverse()
    }
    pages
}

#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Rect {
    pub x: f32,
    pub y: f32,
    pub width: f32,
    pub height: f32,
}

impl Rect {
    pub fn visible_in(self, viewport: Self) -> Option<[f32; 4]> {
        if self.width <= 0. || self.height <= 0. {
            return None;
        }
        let x = |p: f32| ((p - self.x) / self.width).clamp(0., 1.);
        let y = |p: f32| ((p - self.y) / self.height).clamp(0., 1.);
        let n = [
            x(viewport.x),
            y(viewport.y),
            x(viewport.x + viewport.width),
            y(viewport.y + viewport.height),
        ];
        (n[0] < n[2] && n[1] < n[3]).then_some(n)
    }

    pub fn subrect(self, [x, y, r, b]: [f32; 4]) -> Self {
        Self {
            x: self.x + x * self.width,
            y: self.y + y * self.height,
            width: (r - x) * self.width,
            height: (b - y) * self.height,
        }
    }
}

impl ViewState {
    pub fn viewport(&self) -> Rect {
        Rect {
            x: 0.,
            y: 0.,
            width: self.width as f32,
            height: self.height as f32,
        }
    }
    pub fn placement(&self, source: (u32, u32), pan: (f32, f32)) -> Rect {
        let (w, h) = (source.0.max(1) as f32, source.1.max(1) as f32);
        let (vw, vh) = (self.width as f32, self.height as f32);
        let (sx, sy) = (vw / w, vh / h);
        let s = match self.fit {
            Fit::Contain => sx.min(sy),
            Fit::Cover => sx.max(sy),
            Fit::Width => sx,
            Fit::Height => sy,
            Fit::Original => 1.,
            Fit::Stretch => sx,
        };
        let width = w * s * self.zoom;
        let height = h * (if self.fit == Fit::Stretch { sy } else { s }) * self.zoom;
        let align = |p: f32| if self.is_original() { p.round() } else { p };
        Rect {
            x: align((vw - width) / 2. + pan.0),
            y: align((vh - height) / 2. + pan.1),
            width,
            height,
        }
    }
}

pub fn anti_bleed_pad(shown: f32, texels: u32) -> f32 {
    if texels <= 1 {
        1.
    } else {
        (shown / (2. * (texels - 1) as f32)).ceil().max(1.)
    }
}

pub fn rotated_size((w, h): (u32, u32), quarters: u8) -> (u32, u32) {
    if quarters % 2 == 1 { (h, w) } else { (w, h) }
}

/// viewer/loupe.rs::{place,area}. The pointer stays fixed even near an edge.
pub fn loupe((w, h): (f32, f32), at: (f32, f32), scale: f32, zoom: f32) -> (Rect, Rect) {
    let wide = ((w * 0.32).clamp(360., 900.) * scale).round();
    let width = wide.min(w - 24.).max(1.);
    let height = (wide * 2. / 3.).round().min(h - 24.).max(1.);
    let along = |a: f32, b: f32, l: f32| (a - b / 2.).min(l - 12. - b).max(12f32.min((l - b) / 2.));
    let (x, y) = (along(at.0, width, w), along(at.1, height, h));
    let z = zoom.clamp(1.25, 8.);
    (
        Rect {
            x,
            y,
            width,
            height,
        },
        Rect {
            x: at.0 - (at.0 - x) / z,
            y: at.1 - (at.1 - y) / z,
            width: width / z,
            height: height / z,
        },
    )
}

/// Build on size changes, then use two binary searches per scroll frame.
#[derive(Debug)]
pub struct Column {
    pub pages: Vec<Rect>,
    pub height: f32,
}
impl Column {
    pub fn new(sizes: &[(u32, u32)], width: f32, gap: f32) -> Self {
        let gap = gap.max(0.);
        let width = width.max(1.);
        let mut y = 0.;
        let pages = sizes
            .iter()
            .map(|&(w, h)| {
                let height = if w == 0 || h == 0 {
                    720.
                } else {
                    width * h as f32 / w as f32
                };
                let rect = Rect {
                    x: 0.,
                    y,
                    width,
                    height,
                };
                y += height + gap;
                rect
            })
            .collect();
        Self {
            pages,
            height: (y - gap).max(0.),
        }
    }
    pub fn visible(&self, scroll: f32, height: f32, overscan: f32) -> Range<usize> {
        if height <= 0. {
            return 0..0;
        }
        let extra = overscan.max(0.);
        let start = self
            .pages
            .partition_point(|p| p.y + p.height <= scroll - extra);
        let end = self
            .pages
            .partition_point(|p| p.y < scroll + height + extra);
        start..end.max(start)
    }
}
