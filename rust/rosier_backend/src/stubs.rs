//! Minimal pure-Rust stubs for non-extracted upstream ROSIER modules.
//!
//! - `mpv`: thin stub with zero `libmpv` dependency; video playback stays with host players
//!   and returns `Unsupported` from the media backend.
//! - `jxl` / `heif`: minimal header probes; actual AVIF/JXL pixel decoding routes to
//!   `wulfperl`'s existing pure-Rust/BSD `dav1d` + `jxl-rs-mt` pipeline.
//! - `dirs` / `layered` / `formats` / `motion` / `prefs` / `resize` / `orient`: zero-GUI,
//!   desktop+mobile compatible shims keeping extracted upstream files unmodified.

use std::path::{Path, PathBuf};

pub(crate) mod mpv {
    /// Video decoding/playback via `libmpv` is intentionally excluded from this backend.
    pub const VIDEO_SUPPORTED: bool = false;

    /// Returns a classified reason explaining why video is not handled by this backend.
    pub fn unsupported_video_reason(path: &super::Path) -> String {
        format!(
            "video decoding via libmpv is intentionally disabled in rosier_backend; delegate {} to host player",
            path.display()
        )
    }
}

pub(crate) mod dirs {
    use super::PathBuf;

    pub fn rosier_data() -> PathBuf {
        PathBuf::new()
    }

    pub fn rosier_cache() -> PathBuf {
        PathBuf::new()
    }
}

pub(crate) mod layered {
    pub(crate) const LAYERED: [&str; 3] = ["kra", "ora", "clip"];
}

pub(crate) mod formats {
    pub const RAW: [&str; 11] = [
        "cr2", "cr3", "nef", "nrw", "arw", "dng", "orf", "rw2", "raf", "pef", "srw",
    ];
}

pub(crate) mod motion {
    use super::Path;

    /// Live Photo companion `.mov` filtering is deferred to host/video layer.
    pub fn is_live_video(_path: &Path) -> bool {
        false
    }
}

pub(crate) mod prefs {
    #[derive(Clone, Copy, Debug, PartialEq, Eq)]
    pub enum FirstView {
        Single,
        Spread,
        Vertical,
    }

    #[derive(Clone, Copy, Debug, PartialEq, Eq)]
    pub struct FirstBook {
        pub view: FirstView,
        pub rtl: bool,
    }

    impl Default for FirstBook {
        fn default() -> Self {
            Self {
                view: FirstView::Single,
                rtl: true,
            }
        }
    }
}

pub(crate) mod jxl {
    /// Actual JXL decoding and dimension probing is routed to `wulfperl::jxl_backend`.
    pub fn upright_size(_data: &[u8]) -> Option<(u32, u32)> {
        None
    }
}

pub(crate) mod heif {
    pub struct HeifProbe;

    impl HeifProbe {
        pub fn upright_size(self) -> Option<(u32, u32)> {
            None
        }
    }

    /// Actual AVIF decoding is routed to `wulfperl`'s `dav1d` pipeline; HEIC stays ShellOnly.
    pub fn read_from<R>(_reader: &mut R) -> Option<HeifProbe> {
        None
    }
}

pub(crate) mod orient {
    pub fn jpeg_orientation(_data: &[u8]) -> u8 {
        1
    }

    pub fn webp_orientation(_data: &[u8]) -> u8 {
        1
    }

    pub fn upright_size<T>((w, h): (T, T), orientation: u8) -> (T, T) {
        if orientation >= 5 { (h, w) } else { (w, h) }
    }
}

pub(crate) mod resize {
    use anyhow::Result;

    use crate::pixels::Bgra;

    /// Pure-Rust BGRA resize shim used by `book::join_pages`.
    pub fn cut(
        src: &Bgra,
        _crop: [f32; 4],
        (dst_w, dst_h): (u32, u32),
        _sharp: bool,
    ) -> Result<Bgra> {
        let mut rgba = src.pixels.clone();
        crate::pixels::swap_red_blue(&mut rgba);
        let img = image::RgbaImage::from_raw(src.width, src.height, rgba)
            .ok_or_else(|| anyhow::anyhow!("invalid BGRA buffer dimensions"))?;
        let resized = image::imageops::resize(
            &img,
            dst_w.max(1),
            dst_h.max(1),
            image::imageops::FilterType::Triangle,
        );
        Ok(Bgra::from_rgba(
            resized.width(),
            resized.height(),
            resized.into_raw(),
        ))
    }
}
