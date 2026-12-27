//! Wulfperl adapter over `rosier_backend`.
//!
//! Routes AVIF (`dav1d`) and JXL (`jxl-rs-mt`) page decoding back to `wulfperl`'s existing
//! pure-Rust/BSD decoder pipeline while keeping `rosier_backend` free of GPUI, `libmpv`, and
//! Flutter types.

pub use rosier_backend::{
    BACKEND_VERSION as ROSIER_BACKEND_VERSION, DirectoryIndex, MediaBackendError, MediaEntry,
    MediaEntryKind, MediaPage, MediaSource, MediaSourceKind, PageDecodeRoute, ReaderPosition,
    RosierMediaBackend, ThumbnailResult, ThumbnailSpec, UPSTREAM_COMMIT as ROSIER_UPSTREAM_COMMIT,
    UPSTREAM_TAG as ROSIER_UPSTREAM_TAG, UnsupportedReason,
};

/// Generates a thumbnail using `rosier_backend`, automatically routing `WulfperlAvif` and
/// `WulfperlJxl` pages to `wulfperl`'s existing `decode::decode_rgba_scaled` pipeline.
pub fn generate_thumbnail_routed(
    backend: &RosierMediaBackend,
    source: &MediaSource,
    page: Option<&MediaPage>,
    spec: ThumbnailSpec,
) -> Result<ThumbnailResult, MediaBackendError> {
    backend.generate_thumbnail_with_decoder(source, page, spec, |route, bytes, max_long| {
        match route {
            PageDecodeRoute::WulfperlAvif | PageDecodeRoute::WulfperlJxl => {
                let pixels = crate::decode::decode_rgba_scaled(bytes, Some(max_long)).map_err(
                    |err| MediaBackendError::CorruptArchive {
                        target: source.source_id.clone(),
                        detail: format!("wulfperl {route:?} decode failed: {err:#}"),
                    },
                )?;
                Ok((pixels.width, pixels.height, pixels.rgba))
            }
            other => Err(MediaBackendError::Unsupported {
                target: source.source_id.clone(),
                reason: UnsupportedReason::ShellOnlyFormat,
                detail: format!("unexpected external decode route {other:?}"),
            }),
        }
    })
}

/// Decodes full or width-scaled RGBA8 pixels for any `MediaPage` via `rosier_backend` bytes +
/// `wulfperl`'s unified decoder (covering CB7/CBR/CBZ/EPUB/PDF + AVIF/JXL).
pub fn decode_page_pixels(
    backend: &RosierMediaBackend,
    source: &MediaSource,
    page: &MediaPage,
    target_width: Option<u32>,
) -> Result<crate::PagePixels, MediaBackendError> {
    if page.decode_route == PageDecodeRoute::ShellOnly {
        return Err(MediaBackendError::Unsupported {
            target: page.member_name.clone(),
            reason: UnsupportedReason::ShellOnlyFormat,
            detail: format!("page '{}' requires host shell decoder", page.member_name),
        });
    }
    let bytes = backend.read_page_bytes(source, page)?;
    crate::decode::decode_rgba_scaled(&bytes, target_width).map_err(|err| {
        MediaBackendError::CorruptArchive {
            target: page.member_name.clone(),
            detail: format!("wulfperl decode failed: {err:#}"),
        }
    })
}
