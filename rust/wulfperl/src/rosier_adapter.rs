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

#[cfg(test)]
mod tests {
    use super::*;
    use std::io::Write;

    #[test]
    fn provenance_and_video_unsupported_work_through_wulfperl() {
        assert_eq!(ROSIER_UPSTREAM_TAG, "v0.23.0");
        assert_eq!(
            ROSIER_UPSTREAM_COMMIT,
            "8ff696f9ab24761576d13aa001ff5197d699ebb1"
        );

        let dir = tempfile::tempdir().unwrap();
        let video = dir.path().join("clip.mp4");
        std::fs::write(&video, b"not-a-real-mp4").unwrap();
        let source = MediaSource::from_path(&video);
        let backend = RosierMediaBackend::new();

        let err = generate_thumbnail_routed(&backend, &source, None, ThumbnailSpec::default())
            .expect_err("video must return Unsupported");
        assert!(matches!(
            err,
            MediaBackendError::Unsupported {
                reason: UnsupportedReason::VideoNotSupported,
                ..
            }
        ));
    }

    #[test]
    fn cbz_page_decodes_and_thumbnails_through_wulfperl() {
        let dir = tempfile::tempdir().unwrap();
        let cbz_path = dir.path().join("chapter.cbz");

        let mut png_bytes = Vec::new();
        {
            let img = image::RgbaImage::from_pixel(16, 12, image::Rgba([20, 120, 220, 255]));
            image::DynamicImage::ImageRgba8(img)
                .write_to(
                    &mut std::io::Cursor::new(&mut png_bytes),
                    image::ImageFormat::Png,
                )
                .unwrap();
        }
        {
            let file = std::fs::File::create(&cbz_path).unwrap();
            let mut zip = zip::ZipWriter::new(file);
            zip.start_file("001.png", zip::write::SimpleFileOptions::default())
                .unwrap();
            zip.write_all(&png_bytes).unwrap();
            zip.finish().unwrap();
        }

        let source = MediaSource::from_path(&cbz_path);
        let backend = RosierMediaBackend::new();
        let pages = backend.list_pages(&source).unwrap();
        assert_eq!(pages.len(), 1);

        let pixels = decode_page_pixels(&backend, &source, &pages[0], None).unwrap();
        assert_eq!((pixels.width, pixels.height), (16, 12));
        assert_eq!(pixels.rgba.len(), 16 * 12 * 4);

        let thumb = generate_thumbnail_routed(
            &backend,
            &source,
            Some(&pages[0]),
            ThumbnailSpec {
                max_long_side: 8,
                ..ThumbnailSpec::default()
            },
        )
        .unwrap();
        assert_eq!(thumb.width, 8);
        assert_eq!(thumb.height, 6);
    }
}
