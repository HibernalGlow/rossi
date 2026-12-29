//! Framework-agnostic Rust media backend declaratively extracted from read-only
//! upstream `nao1215/rosier` (`vendor/rossi/vendor/rosier`).
//!
//! - Zero GPUI, zero Flutter/FRB, zero `libmpv`, zero desktop-only windowing crates.
//! - Rossi's file manager remains the sole owner of file operations and source identity.
//! - Video returns classified `MediaBackendError::Unsupported`; AVIF and JXL decode
//!   routes back to `wulfperl`'s existing `dav1d` + `jxl-rs-mt` pipeline.

#![allow(dead_code)]

include!(concat!(env!("OUT_DIR"), "/rosier_provenance.rs"));

mod stubs;
pub(crate) use stubs::{dirs, formats, heif, jxl, layered, motion, mpv, orient, prefs, resize};

pub mod by_path {
    include!(concat!(env!("OUT_DIR"), "/by_path.rs"));
}

pub mod query {
    include!(concat!(env!("OUT_DIR"), "/query.rs"));
}

pub mod queue {
    include!(concat!(env!("OUT_DIR"), "/queue.rs"));
}

pub mod xml {
    include!(concat!(env!("OUT_DIR"), "/xml.rs"));
}

pub mod comic_info {
    include!(concat!(env!("OUT_DIR"), "/comic_info.rs"));
}

pub(crate) mod exts {
    include!(concat!(env!("OUT_DIR"), "/exts.rs"));
}

pub mod pixels {
    include!(concat!(env!("OUT_DIR"), "/pixels.rs"));
}

pub mod decoder {
    include!(concat!(env!("OUT_DIR"), "/decoder.rs"));
}

pub(crate) mod solid {
    pub(crate) mod window {
        include!(concat!(env!("OUT_DIR"), "/solid_window.rs"));
    }

    pub(crate) mod sevenz {
        include!(concat!(env!("OUT_DIR"), "/solid_sevenz.rs"));
    }

    include!(concat!(env!("OUT_DIR"), "/solid.rs"));
}

pub(crate) mod rarset {
    include!(concat!(env!("OUT_DIR"), "/rarset.rs"));
}

pub(crate) mod archive {
    include!(concat!(env!("OUT_DIR"), "/archive.rs"));
}

pub mod media {
    include!(concat!(env!("OUT_DIR"), "/media.rs"));
}

#[allow(unused_imports)]
pub mod book {
    include!(concat!(env!("OUT_DIR"), "/book.rs"));
}

pub mod contract;

pub use contract::{
    DirectoryIndex, MediaBackendError, MediaEntry, MediaEntryKind, MediaPage, MediaSource,
    MediaSourceKind, PageDecodeRoute, ReaderPosition, RosierMediaBackend, ThumbnailResult,
    ThumbnailSpec, UnsupportedReason,
};
