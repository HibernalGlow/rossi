//! Framework-agnostic media backend contract for Rossi, Wulfperl, and future GPUI/NSH hosts.
//!
//! Design invariants:
//! - Rossi's file manager owns all file operations (copy/move/rename/delete/trash) and source
//!   identity (`source_id` / `uri`). This layer is strictly read/index/decode/thumbnail only.
//! - Zero UI framework types (no GPUI, Flutter, FRB, or window handles).
//! - Video files return `MediaBackendError::Unsupported { reason: UnsupportedReason::VideoNotSupported, .. }`.
//! - AVIF and JXL pages route to `wulfperl`'s existing `dav1d` + `jxl-rs-mt` pipeline.

use std::cmp::Ordering;
use std::fmt;
use std::path::{Path, PathBuf};

use serde::{Deserialize, Serialize};

use crate::archive::{PageSize, Picture};
use crate::book;
use crate::comic_info::ComicInfo;
use crate::media::{self, Kind};
use crate::mpv;
use crate::query::{Query, key as query_key};

/// High-level source category owned by Rossi and passed to the backend.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash, Serialize, Deserialize)]
pub enum MediaSourceKind {
    Folder,
    Archive,
    Pdf,
    Epub,
    ImageFile,
    VideoFile,
}

/// Stable Rossi-owned source identity (local path or platform URI).
#[derive(Clone, Debug, PartialEq, Eq, Hash, Serialize, Deserialize)]
pub struct MediaSource {
    /// Rossi-owned canonical identity used for cache keys, reading progress, and invalidation.
    pub source_id: String,
    /// Platform URI (`file://...`, Android `content://...`, iOS bookmark URI, etc.).
    pub uri: String,
    /// Resolved local filesystem path when directly readable by Rust.
    pub local_path: Option<PathBuf>,
    pub kind: MediaSourceKind,
}

impl MediaSource {
    /// Constructs a `MediaSource` from a local filesystem path, preserving canonical identity
    /// when resolvable and deriving a `file://` URI.
    pub fn from_path(path: impl AsRef<Path>) -> Self {
        let raw = path.as_ref();
        let canonical = media::canonical_or_original(raw);
        let source_id = canonical.to_string_lossy().into_owned();
        let uri = path_to_file_uri(&canonical);
        let kind = classify_source_kind(&canonical);
        Self {
            source_id,
            uri,
            local_path: Some(canonical),
            kind,
        }
    }

    /// Constructs a `MediaSource` from an explicit Rossi `source_id` and platform URI.
    /// If `uri` is a `file://` URI and `local_path` is `None`, extracts the local path.
    pub fn from_uri(
        source_id: impl Into<String>,
        uri: impl Into<String>,
        local_path: Option<PathBuf>,
    ) -> Self {
        let source_id = source_id.into();
        let uri = uri.into();
        let resolved = local_path.or_else(|| file_uri_to_path(&uri));
        let kind = resolved
            .as_deref()
            .map(classify_source_kind)
            .unwrap_or_else(|| classify_uri_kind(&uri));
        Self {
            source_id,
            uri,
            local_path: resolved,
            kind,
        }
    }

    /// Resolves the readable local path or returns a classified `Unsupported` error for
    /// opaque URIs that have not been materialized by the host bridge.
    pub fn require_local_path(&self) -> Result<&Path, MediaBackendError> {
        self.local_path
            .as_deref()
            .ok_or_else(|| MediaBackendError::Unsupported {
                target: self.uri.clone(),
                reason: UnsupportedReason::OpaqueUriWithoutLocalPath,
                detail: format!(
                    "source '{}' uses opaque URI '{}' without a local filesystem bridge path",
                    self.source_id, self.uri
                ),
            })
    }
}

/// Entry kind returned by directory indexing.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash, Serialize, Deserialize)]
pub enum MediaEntryKind {
    Image,
    Book,
    Video,
}

/// One indexed media entry inside a directory.
#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct MediaEntry {
    pub source_id: String,
    pub uri: String,
    pub path: PathBuf,
    pub name: String,
    pub kind: MediaEntryKind,
    pub size: u64,
    pub mtime_secs: u64,
    pub mtime_nanos: u32,
    /// Stable metadata fingerprint (`<size>:<mtime_secs>:<mtime_nanos>`) for cache keys.
    pub metadata_fingerprint: String,
}

/// Parallel directory scan result.
#[derive(Clone, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
pub struct DirectoryIndex {
    pub source_id: String,
    pub entries: Vec<MediaEntry>,
    pub unreadable: Vec<PathBuf>,
}

/// Which decoder pipeline owns a given page.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash, Serialize, Deserialize)]
pub enum PageDecodeRoute {
    /// Decodable directly by pure-Rust `image` crate (`jpeg`, `png`, `webp`, `gif`, `bmp`, `tiff`, `pnm`).
    Core,
    /// Routed to `wulfperl`'s existing `dav1d` AVIF pipeline (never `libmpv`).
    WulfperlAvif,
    /// Routed to `wulfperl`'s existing `jxl-rs-mt` pipeline.
    WulfperlJxl,
    /// Rendered directly from PDF via pure-Rust `hayro`.
    RenderedPdf,
    /// Requires host shell decoder (e.g. `heic` / `heif`).
    ShellOnly,
    /// Video is not decoded by this backend; delegated to host video player.
    UnsupportedVideo,
}

/// One page inside a folder, comic archive, EPUB, PDF, or single-image source.
#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct MediaPage {
    pub source_id: String,
    pub page_index: usize,
    /// Member path inside archive/folder (e.g. `ch1/001.jpg`, `0001.bmp`, `v1.cbz/p1.jpg`).
    pub member_name: String,
    pub display_name: String,
    pub size_hint: Option<u64>,
    pub decode_route: PageDecodeRoute,
}

/// Parameters for thumbnail generation.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash, Serialize, Deserialize)]
pub struct ThumbnailSpec {
    pub max_long_side: u32,
    pub quality: u8,
}

impl Default for ThumbnailSpec {
    fn default() -> Self {
        Self {
            max_long_side: 384,
            quality: 82,
        }
    }
}

/// Decoded RGBA8 thumbnail output.
#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct ThumbnailResult {
    pub width: u32,
    pub height: u32,
    pub rgba: Vec<u8>,
    pub source_id: String,
    pub member_name: Option<String>,
    pub backend_version: String,
}

/// Framework-agnostic reading position state owned by Rossi and persisted/restored across shells.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct ReaderPosition {
    pub source_id: String,
    pub page_index: usize,
    pub member_name: Option<String>,
    pub scroll_offset: f64,
    pub rtl: Option<bool>,
    pub spread: bool,
}

/// Structured sub-reason for `MediaBackendError::Unsupported`.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash, Serialize, Deserialize)]
pub enum UnsupportedReason {
    VideoNotSupported,
    TextOnlyEpub,
    OpaqueUriWithoutLocalPath,
    ShellOnlyFormat,
    UnknownFormat,
}

/// Classified error contract shared across Rust, FRB/Flutter, and future GPUI/NSH hosts.
#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub enum MediaBackendError {
    PermissionDenied {
        target: String,
        detail: String,
    },
    NotFound {
        target: String,
        detail: String,
    },
    Unsupported {
        target: String,
        reason: UnsupportedReason,
        detail: String,
    },
    CorruptArchive {
        target: String,
        detail: String,
    },
    Cancelled {
        operation: String,
    },
    ResourceExhausted {
        target: String,
        detail: String,
    },
    Io {
        target: String,
        detail: String,
    },
}

impl fmt::Display for MediaBackendError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::PermissionDenied { target, detail } => {
                write!(f, "permission denied for {target}: {detail}")
            }
            Self::NotFound { target, detail } => write!(f, "not found: {target}: {detail}"),
            Self::Unsupported {
                target,
                reason,
                detail,
            } => write!(f, "unsupported ({reason:?}) for {target}: {detail}"),
            Self::CorruptArchive { target, detail } => {
                write!(f, "corrupt archive {target}: {detail}")
            }
            Self::Cancelled { operation } => write!(f, "cancelled operation: {operation}"),
            Self::ResourceExhausted { target, detail } => {
                write!(f, "resource exhausted for {target}: {detail}")
            }
            Self::Io { target, detail } => write!(f, "I/O error for {target}: {detail}"),
        }
    }
}

impl std::error::Error for MediaBackendError {}

/// Framework-agnostic facade over declaratively extracted ROSIER backend modules.
#[derive(Clone, Copy, Debug, Default)]
pub struct RosierMediaBackend;

impl RosierMediaBackend {
    pub fn new() -> Self {
        Self
    }

    pub fn backend_version(&self) -> &'static str {
        crate::BACKEND_VERSION
    }

    /// Always returns `false`: video playback is intentionally excluded and stays with host players.
    pub fn supports_video(&self) -> bool {
        mpv::VIDEO_SUPPORTED
    }

    /// Naturally compares two paths (supporting CJK full-width digits and folder-first ordering).
    pub fn natural_compare_paths(a: &Path, b: &Path) -> Ordering {
        media::natural_cmp(a, b)
    }

    /// Evaluates a ROSIER folded search query (full-width, kana, NFC, `-exclude`) against a path.
    pub fn match_query(query_text: &str, path_text: &str) -> bool {
        let q = Query::new(query_text);
        if q.is_empty() {
            return true;
        }
        q.matches(&query_key(path_text))
    }

    /// Parallel directory scan (`jwalk` + `rayon`) returning naturally sorted media entries.
    pub fn scan_directory(
        &self,
        source: &MediaSource,
    ) -> Result<DirectoryIndex, MediaBackendError> {
        let root = source.require_local_path()?;
        let md = std::fs::metadata(root).map_err(|err| classify_io_error(root, err))?;
        if !md.is_dir() {
            return Err(MediaBackendError::Unsupported {
                target: root.display().to_string(),
                reason: UnsupportedReason::UnknownFormat,
                detail: "scan_directory expects a directory path".to_owned(),
            });
        }

        let scan = media::scan_skipping(root, &[]);
        let entries = scan
            .entries
            .into_iter()
            .map(|entry| {
                let name = entry
                    .path
                    .file_name()
                    .map(|n| n.to_string_lossy().into_owned())
                    .unwrap_or_default();
                let entry_source_id = entry.path.to_string_lossy().into_owned();
                let uri = path_to_file_uri(&entry.path);
                let kind = match entry.kind {
                    Kind::Image => MediaEntryKind::Image,
                    Kind::Book => MediaEntryKind::Book,
                    Kind::Video => MediaEntryKind::Video,
                };
                let metadata_fingerprint =
                    format!("{}:{}:{}", entry.size, entry.mtime, entry.mtime_ns);
                MediaEntry {
                    source_id: entry_source_id,
                    uri,
                    path: entry.path,
                    name,
                    kind,
                    size: entry.size,
                    mtime_secs: entry.mtime,
                    mtime_nanos: entry.mtime_ns,
                    metadata_fingerprint,
                }
            })
            .collect();

        Ok(DirectoryIndex {
            source_id: source.source_id.clone(),
            entries,
            unreadable: scan.unreadable,
        })
    }

    /// Lists ordered pages for a folder, archive (CBZ/CBR/CB7/CBT incl. solid 7z and multi-volume
    /// RAR sets), EPUB (spine order), PDF (`hayro`), or single image file.
    /// Rejects video files with `UnsupportedReason::VideoNotSupported`.
    pub fn list_pages(&self, source: &MediaSource) -> Result<Vec<MediaPage>, MediaBackendError> {
        let path = source.require_local_path()?;
        let md = std::fs::metadata(path).map_err(|err| classify_io_error(path, err))?;

        if md.is_dir() {
            let scan = media::scan_folder(path);
            let mut pages = Vec::new();
            for entry in scan.entries {
                if entry.kind == Kind::Image {
                    let rel = entry
                        .path
                        .strip_prefix(path)
                        .unwrap_or(&entry.path)
                        .to_string_lossy()
                        .replace('\\', "/");
                    let display_name = entry
                        .path
                        .file_name()
                        .map(|n| n.to_string_lossy().into_owned())
                        .unwrap_or_else(|| rel.clone());
                    let decode_route = classify_page_route(&rel, false);
                    pages.push(MediaPage {
                        source_id: source.source_id.clone(),
                        page_index: pages.len(),
                        member_name: rel,
                        display_name,
                        size_hint: Some(entry.size),
                        decode_route,
                    });
                }
            }
            return Ok(pages);
        }

        match media::kind_of(path) {
            Some(Kind::Video) => Err(MediaBackendError::Unsupported {
                target: path.display().to_string(),
                reason: UnsupportedReason::VideoNotSupported,
                detail: mpv::unsupported_video_reason(path),
            }),
            Some(Kind::Image) => {
                let name = path
                    .file_name()
                    .map(|n| n.to_string_lossy().into_owned())
                    .unwrap_or_default();
                let decode_route = classify_page_route(&name, false);
                Ok(vec![MediaPage {
                    source_id: source.source_id.clone(),
                    page_index: 0,
                    member_name: name.clone(),
                    display_name: name,
                    size_hint: Some(md.len()),
                    decode_route,
                }])
            }
            Some(Kind::Book) => {
                let is_pdf = crate::exts::ext_lower(path).as_deref() == Some("pdf");
                let page_names = book::pages(path).map_err(|err| classify_book_error(path, err))?;
                Ok(page_names
                    .into_iter()
                    .enumerate()
                    .map(|(idx, member)| {
                        let display_name = member
                            .rsplit('/')
                            .next()
                            .unwrap_or(&member)
                            .to_owned();
                        let decode_route = classify_page_route(&member, is_pdf);
                        MediaPage {
                            source_id: source.source_id.clone(),
                            page_index: idx,
                            member_name: member,
                            display_name,
                            size_hint: None,
                            decode_route,
                        }
                    })
                    .collect())
            }
            None => Err(MediaBackendError::Unsupported {
                target: path.display().to_string(),
                reason: UnsupportedReason::UnknownFormat,
                detail: format!("unrecognized media extension for {}", path.display()),
            }),
        }
    }

    /// Reads raw encoded bytes for a page (or BMP bytes for rendered PDF pages) without extracting
    /// archives to disk.
    pub fn read_page_bytes(
        &self,
        source: &MediaSource,
        page: &MediaPage,
    ) -> Result<Vec<u8>, MediaBackendError> {
        let path = source.require_local_path()?;
        if page.decode_route == PageDecodeRoute::UnsupportedVideo
            || media::kind_of(path) == Some(Kind::Video)
        {
            return Err(MediaBackendError::Unsupported {
                target: path.display().to_string(),
                reason: UnsupportedReason::VideoNotSupported,
                detail: mpv::unsupported_video_reason(path),
            });
        }
        let md = std::fs::metadata(path).map_err(|err| classify_io_error(path, err))?;
        if md.is_dir() {
            let file_path = path.join(&page.member_name);
            return std::fs::read(&file_path).map_err(|err| classify_io_error(&file_path, err));
        }
        if media::kind_of(path) == Some(Kind::Image) {
            return std::fs::read(path).map_err(|err| classify_io_error(path, err));
        }

        let virtual_path = path.join(&page.member_name);
        book::read_picture_at(&virtual_path, PageSize::Viewer)
            .map(Picture::into_bytes)
            .map_err(|err| classify_io_or_archive_error(&virtual_path, err))
    }

    /// Reads `ComicInfo.xml` metadata from a book archive if present.
    pub fn read_comic_info(&self, source: &MediaSource) -> Option<ComicInfo> {
        let path = source.local_path.as_deref()?;
        book::comic_info(path, None)
    }

    /// Generates an RGBA8 thumbnail for a source (image, archive cover, PDF page, or explicit
    /// `page`).
    ///
    /// - Video sources return `UnsupportedReason::VideoNotSupported`.
    /// - AVIF/JXL pages should be decoded by `wulfperl`'s `dav1d`/`jxl-rs-mt` pipeline via
    ///   `generate_thumbnail_with_fallback`.
    pub fn generate_thumbnail(
        &self,
        source: &MediaSource,
        page: Option<&MediaPage>,
        spec: ThumbnailSpec,
    ) -> Result<ThumbnailResult, MediaBackendError> {
        self.generate_thumbnail_with_decoder(source, page, spec, |route, _bytes, _max_long| {
            Err(MediaBackendError::Unsupported {
                target: source.source_id.clone(),
                reason: UnsupportedReason::ShellOnlyFormat,
                detail: format!(
                    "page requires external decoder route {route:?} (route through wulfperl adapter)"
                ),
            })
        })
    }

    /// Generates an RGBA8 thumbnail, delegating `WulfperlAvif` / `WulfperlJxl` pages to a
    /// caller-supplied decoder hook (`wulfperl`'s `dav1d` + `jxl-rs-mt` pipeline).
    pub fn generate_thumbnail_with_decoder<F>(
        &self,
        source: &MediaSource,
        page: Option<&MediaPage>,
        spec: ThumbnailSpec,
        external_decode: F,
    ) -> Result<ThumbnailResult, MediaBackendError>
    where
        F: FnOnce(PageDecodeRoute, &[u8], u32) -> Result<(u32, u32, Vec<u8>), MediaBackendError>,
    {
        let path = source.require_local_path()?;
        if media::kind_of(path) == Some(Kind::Video) {
            return Err(MediaBackendError::Unsupported {
                target: path.display().to_string(),
                reason: UnsupportedReason::VideoNotSupported,
                detail: mpv::unsupported_video_reason(path),
            });
        }

        let max_long = spec.max_long_side.max(1);
        let owned_page;
        let target_page = match page {
            Some(p) => p,
            None => {
                let pages = self.list_pages(source)?;
                owned_page = pages.into_iter().next().ok_or_else(|| {
                    MediaBackendError::NotFound {
                        target: source.source_id.clone(),
                        detail: "no image pages found for thumbnail".to_owned(),
                    }
                })?;
                &owned_page
            }
        };

        let md = std::fs::metadata(path).map_err(|err| classify_io_error(path, err))?;
        let picture = if md.is_dir() {
            let file_path = path.join(&target_page.member_name);
            let bytes = std::fs::read(&file_path).map_err(|err| classify_io_error(&file_path, err))?;
            Picture::Encoded(bytes)
        } else if media::kind_of(path) == Some(Kind::Image) {
            let bytes = std::fs::read(path).map_err(|err| classify_io_error(path, err))?;
            Picture::Encoded(bytes)
        } else {
            let virtual_path = path.join(&target_page.member_name);
            book::read_picture_at(&virtual_path, PageSize::Short(max_long))
                .map_err(|err| classify_io_or_archive_error(&virtual_path, err))?
        };

        match picture {
            Picture::Rendered(pixmap) => {
                let (w, h) = (u32::from(pixmap.width()), u32::from(pixmap.height()));
                let rgba = pixmap.data_as_u8_slice().to_vec();
                let (rw, rh, scaled) = scale_rgba_to_fit(w, h, rgba, max_long)?;
                Ok(ThumbnailResult {
                    width: rw,
                    height: rh,
                    rgba: scaled,
                    source_id: source.source_id.clone(),
                    member_name: Some(target_page.member_name.clone()),
                    backend_version: crate::BACKEND_VERSION.to_owned(),
                })
            }
            Picture::Encoded(bytes) => {
                let (w, h, rgba) = match target_page.decode_route {
                    PageDecodeRoute::WulfperlAvif | PageDecodeRoute::WulfperlJxl => {
                        external_decode(target_page.decode_route, &bytes, max_long)?
                    }
                    PageDecodeRoute::ShellOnly => {
                        return Err(MediaBackendError::Unsupported {
                            target: target_page.member_name.clone(),
                            reason: UnsupportedReason::ShellOnlyFormat,
                            detail: format!(
                                "format '{}' requires shell decoder",
                                target_page.member_name
                            ),
                        });
                    }
                    PageDecodeRoute::UnsupportedVideo => {
                        return Err(MediaBackendError::Unsupported {
                            target: target_page.member_name.clone(),
                            reason: UnsupportedReason::VideoNotSupported,
                            detail: mpv::unsupported_video_reason(path),
                        });
                    }
                    PageDecodeRoute::Core | PageDecodeRoute::RenderedPdf => {
                        let img = image::load_from_memory(&bytes).map_err(|err| {
                            MediaBackendError::CorruptArchive {
                                target: target_page.member_name.clone(),
                                detail: format!("image decode failed: {err}"),
                            }
                        })?;
                        let rgba_img = img.to_rgba8();
                        let (iw, ih) = rgba_img.dimensions();
                        scale_rgba_to_fit(iw, ih, rgba_img.into_raw(), max_long)?
                    }
                };
                Ok(ThumbnailResult {
                    width: w,
                    height: h,
                    rgba,
                    source_id: source.source_id.clone(),
                    member_name: Some(target_page.member_name.clone()),
                    backend_version: crate::BACKEND_VERSION.to_owned(),
                })
            }
        }
    }
}

fn scale_rgba_to_fit(
    w: u32,
    h: u32,
    rgba: Vec<u8>,
    max_long: u32,
) -> Result<(u32, u32, Vec<u8>), MediaBackendError> {
    let (tw, th) = crate::pixels::fit_size(w, h, max_long);
    if (tw, th) == (w, h) {
        return Ok((w, h, rgba));
    }
    let img = image::RgbaImage::from_raw(w, h, rgba).ok_or_else(|| {
        MediaBackendError::CorruptArchive {
            target: "rgba_buffer".to_owned(),
            detail: "decoded RGBA buffer size mismatch".to_owned(),
        }
    })?;
    let resized = image::imageops::resize(&img, tw, th, image::imageops::FilterType::Triangle);
    Ok((resized.width(), resized.height(), resized.into_raw()))
}

fn classify_source_kind(path: &Path) -> MediaSourceKind {
    if path.is_dir() {
        return MediaSourceKind::Folder;
    }
    match crate::exts::ext_lower(path).as_deref() {
        Some("pdf") => MediaSourceKind::Pdf,
        Some("epub") => MediaSourceKind::Epub,
        _ => match media::kind_of(path) {
            Some(Kind::Book) => MediaSourceKind::Archive,
            Some(Kind::Video) => MediaSourceKind::VideoFile,
            _ => MediaSourceKind::ImageFile,
        },
    }
}

fn classify_uri_kind(uri: &str) -> MediaSourceKind {
    let lower = uri.to_ascii_lowercase();
    if lower.ends_with(".pdf") {
        MediaSourceKind::Pdf
    } else if lower.ends_with(".epub") {
        MediaSourceKind::Epub
    } else if [".cbz", ".zip", ".cbr", ".rar", ".cb7", ".7z", ".cbt", ".tar"]
        .iter()
        .any(|ext| lower.ends_with(ext))
    {
        MediaSourceKind::Archive
    } else if [".mp4", ".mkv", ".mov", ".webm", ".avi"]
        .iter()
        .any(|ext| lower.ends_with(ext))
    {
        MediaSourceKind::VideoFile
    } else {
        MediaSourceKind::Folder
    }
}

fn classify_page_route(member_name: &str, is_pdf: bool) -> PageDecodeRoute {
    if is_pdf {
        return PageDecodeRoute::RenderedPdf;
    }
    let ext = member_name
        .rsplit_once('.')
        .map(|(_, e)| e.to_ascii_lowercase())
        .unwrap_or_default();
    match ext.as_str() {
        "avif" => PageDecodeRoute::WulfperlAvif,
        "jxl" => PageDecodeRoute::WulfperlJxl,
        "heic" | "heif" => PageDecodeRoute::ShellOnly,
        "mp4" | "mkv" | "avi" | "mov" | "webm" | "m4v" | "ts" | "wmv" | "flv" | "m2ts"
        | "mts" | "mpg" | "mpeg" | "3gp" | "ogv" => PageDecodeRoute::UnsupportedVideo,
        _ => PageDecodeRoute::Core,
    }
}

fn path_to_file_uri(path: &Path) -> String {
    let raw = path.to_string_lossy().replace('\\', "/");
    let mut encoded = String::with_capacity(raw.len() + 8);
    encoded.push_str("file://");
    if !raw.starts_with('/') {
        encoded.push('/');
    }
    for byte in raw.as_bytes() {
        match byte {
            b'A'..=b'Z' | b'a'..=b'z' | b'0'..=b'9' | b'-' | b'_' | b'.' | b'~' | b'/' | b':' => {
                encoded.push(*byte as char);
            }
            other => {
                encoded.push_str(&format!("%{other:02X}"));
            }
        }
    }
    encoded
}

fn file_uri_to_path(uri: &str) -> Option<PathBuf> {
    let rest = uri.strip_prefix("file://")?;
    let path_str = rest.strip_prefix("localhost").unwrap_or(rest);
    let mut bytes = Vec::with_capacity(path_str.len());
    let raw = path_str.as_bytes();
    let mut i = 0;
    while i < raw.len() {
        if raw[i] == b'%'
            && i + 2 < raw.len()
            && let (Some(hi), Some(lo)) = (
                (raw[i + 1] as char).to_digit(16),
                (raw[i + 2] as char).to_digit(16),
            )
        {
            bytes.push(((hi << 4) | lo) as u8);
            i += 3;
            continue;
        }
        bytes.push(raw[i]);
        i += 1;
    }
    let decoded = String::from_utf8(bytes).ok()?;
    Some(PathBuf::from(decoded))
}

fn classify_io_error(path: &Path, err: std::io::Error) -> MediaBackendError {
    let target = path.display().to_string();
    let detail = err.to_string();
    match err.kind() {
        std::io::ErrorKind::NotFound => MediaBackendError::NotFound { target, detail },
        std::io::ErrorKind::PermissionDenied => {
            MediaBackendError::PermissionDenied { target, detail }
        }
        std::io::ErrorKind::OutOfMemory => MediaBackendError::ResourceExhausted { target, detail },
        _ => MediaBackendError::Io { target, detail },
    }
}

fn classify_io_or_archive_error(path: &Path, err: std::io::Error) -> MediaBackendError {
    match err.kind() {
        std::io::ErrorKind::NotFound | std::io::ErrorKind::PermissionDenied => {
            classify_io_error(path, err)
        }
        _ => MediaBackendError::CorruptArchive {
            target: path.display().to_string(),
            detail: err.to_string(),
        },
    }
}

fn classify_book_error(path: &Path, err: anyhow::Error) -> MediaBackendError {
    let detail = format!("{err:#}");
    let target = path.display().to_string();
    if detail.contains("EPUB without pictures") {
        return MediaBackendError::Unsupported {
            target,
            reason: UnsupportedReason::TextOnlyEpub,
            detail,
        };
    }
    if let Some(io_err) = err.downcast_ref::<std::io::Error>() {
        match io_err.kind() {
            std::io::ErrorKind::NotFound => return MediaBackendError::NotFound { target, detail },
            std::io::ErrorKind::PermissionDenied => {
                return MediaBackendError::PermissionDenied { target, detail };
            }
            _ => {}
        }
    }
    MediaBackendError::CorruptArchive { target, detail }
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::io::Write;

    fn tiny_png(w: u32, h: u32, rgb: [u8; 3]) -> Vec<u8> {
        let mut out = Vec::new();
        image::RgbImage::from_pixel(w, h, image::Rgb(rgb))
            .write_to(&mut std::io::Cursor::new(&mut out), image::ImageFormat::Png)
            .unwrap();
        out
    }

    fn write_zip(path: &Path, files: &[(&str, &[u8])]) {
        let file = std::fs::File::create(path).unwrap();
        let mut writer = zip::ZipWriter::new(file);
        let opts = zip::write::SimpleFileOptions::default()
            .compression_method(zip::CompressionMethod::Stored);
        for (name, data) in files {
            writer.start_file(*name, opts).unwrap();
            writer.write_all(data).unwrap();
        }
        writer.finish().unwrap();
    }

    fn write_minimal_pdf(path: &Path, pages: usize) {
        let (w, h) = (100u32, 60u32);
        let mut objs: Vec<String> = vec![
            "<< /Type /Catalog /Pages 2 0 R >>".to_owned(),
            format!(
                "<< /Type /Pages /Kids [{}] /Count {pages} >>",
                (0..pages)
                    .map(|k| format!("{} 0 R", 4 + k))
                    .collect::<Vec<_>>()
                    .join(" ")
            ),
            {
                let body = format!("1 0 0 rg 0 0 {w} {h} re f");
                format!("<< /Length {} >>\nstream\n{body}\nendstream", body.len())
            },
        ];
        for _ in 0..pages {
            objs.push(format!(
                "<< /Type /Page /Parent 2 0 R /MediaBox [0 0 {w} {h}] /Contents 3 0 R >>"
            ));
        }
        let mut out = String::from("%PDF-1.4\n");
        let mut offsets = Vec::new();
        for (k, o) in objs.iter().enumerate() {
            offsets.push(out.len());
            out += &format!("{} 0 obj\n{o}\nendobj\n", k + 1);
        }
        let xref = out.len();
        out += &format!("xref\n0 {}\n0000000000 65535 f \n", objs.len() + 1);
        for o in offsets {
            out += &format!("{o:010} 00000 n \n");
        }
        out += &format!(
            "trailer\n<< /Size {} /Root 1 0 R >>\nstartxref\n{xref}\n%%EOF\n",
            objs.len() + 1
        );
        std::fs::write(path, out).unwrap();
    }

    #[test]
    fn source_uri_roundtrip_and_opaque_uri_rejection() {
        let dir = tempfile::tempdir().unwrap();
        let file = dir.path().join("第1話 cover.png");
        std::fs::write(&file, tiny_png(4, 4, [10, 20, 30])).unwrap();

        let src = MediaSource::from_path(&file);
        assert!(src.uri.starts_with("file://"));
        assert_eq!(src.kind, MediaSourceKind::ImageFile);

        let via_uri = MediaSource::from_uri(&src.source_id, &src.uri, None);
        assert_eq!(via_uri.local_path.as_deref(), src.local_path.as_deref());

        let opaque = MediaSource::from_uri(
            "saf:doc-1",
            "content://com.android.externalstorage.documents/document/primary%3Acomic.cbz",
            None,
        );
        let backend = RosierMediaBackend::new();
        let err = backend.list_pages(&opaque).unwrap_err();
        assert!(matches!(
            err,
            MediaBackendError::Unsupported {
                reason: UnsupportedReason::OpaqueUriWithoutLocalPath,
                ..
            }
        ));
    }

    #[test]
    fn natural_sorting_and_folded_query_matching() {
        let mut paths = vec![
            PathBuf::from("第１０話.cbz"),
            PathBuf::from("第2話.cbz"),
            PathBuf::from("第１話.cbz"),
            PathBuf::from("Chapter 1.5/01.jpg"),
            PathBuf::from("Chapter 1/01.jpg"),
        ];
        paths.sort_by(|a, b| RosierMediaBackend::natural_compare_paths(a, b));
        let names: Vec<String> = paths
            .iter()
            .map(|p| p.to_string_lossy().into_owned())
            .collect();
        assert_eq!(
            names,
            vec![
                "Chapter 1/01.jpg",
                "Chapter 1.5/01.jpg",
                "第１話.cbz",
                "第2話.cbz",
                "第１０話.cbz",
            ]
        );

        assert!(RosierMediaBackend::match_query(
            "わんぴーす -2023",
            "library/ワンピース Vol.1.cbz"
        ));
        assert!(!RosierMediaBackend::match_query(
            "わんぴーす -vol1",
            "library/ワンピース Vol.1.cbz"
        ));
    }

    #[test]
    fn video_is_classified_as_unsupported_via_mpv_stub() {
        let dir = tempfile::tempdir().unwrap();
        let mp4 = dir.path().join("clip.mp4");
        std::fs::write(&mp4, b"\x00\x00\x00\x18ftypmp42").unwrap();

        let backend = RosierMediaBackend::new();
        assert!(!backend.supports_video());

        let source = MediaSource::from_path(&mp4);
        assert_eq!(source.kind, MediaSourceKind::VideoFile);
        let err = backend.list_pages(&source).unwrap_err();
        assert!(matches!(
            err,
            MediaBackendError::Unsupported {
                reason: UnsupportedReason::VideoNotSupported,
                ..
            }
        ));
        let thumb_err = backend
            .generate_thumbnail(&source, None, ThumbnailSpec::default())
            .unwrap_err();
        assert!(matches!(
            thumb_err,
            MediaBackendError::Unsupported {
                reason: UnsupportedReason::VideoNotSupported,
                ..
            }
        ));
    }

    #[test]
    fn solid_7z_archive_lists_and_reads_pages() {
        let dir = tempfile::tempdir().unwrap();
        let cb7 = dir.path().join("solid.cb7");
        let p0 = tiny_png(16, 12, [255, 0, 0]);
        let p1 = tiny_png(16, 12, [0, 255, 0]);
        let p2 = tiny_png(16, 12, [0, 0, 255]);

        let mut writer = sevenz_rust2::ArchiveWriter::create(&cb7).unwrap();
        let entries = vec![
            sevenz_rust2::ArchiveEntry::new_file("p10.png"),
            sevenz_rust2::ArchiveEntry::new_file("p2.png"),
            sevenz_rust2::ArchiveEntry::new_file("p1.png"),
        ];
        let readers = vec![
            sevenz_rust2::SourceReader::new(p2.as_slice()),
            sevenz_rust2::SourceReader::new(p1.as_slice()),
            sevenz_rust2::SourceReader::new(p0.as_slice()),
        ];
        writer.push_archive_entries(entries, readers).unwrap();
        writer.finish().unwrap();

        let backend = RosierMediaBackend::new();
        let source = MediaSource::from_path(&cb7);
        let pages = backend.list_pages(&source).unwrap();
        let names: Vec<&str> = pages.iter().map(|p| p.member_name.as_str()).collect();
        assert_eq!(names, vec!["p1.png", "p2.png", "p10.png"]);
        assert_eq!(backend.read_page_bytes(&source, &pages[0]).unwrap(), p0);
        assert_eq!(backend.read_page_bytes(&source, &pages[2]).unwrap(), p2);
    }

    #[test]
    fn multivolume_rar5_set_reads_as_single_book() {
        let dir = tempfile::tempdir().unwrap();
        let mut builder = rars::Builder::new(rars::ArchiveVersion::Rar50)
            .store(true)
            .volume_size(Some(50_000));
        for k in 0..4usize {
            let payload: Vec<u8> = (0..35_000).map(|i| ((i * 7 + k) % 251) as u8).collect();
            builder
                .add_bytes(format!("{k:02}.jpg").into_bytes(), payload, None, None)
                .unwrap();
        }
        let volumes = builder.build_volumes(None).unwrap();
        assert!(volumes.len() > 1, "fixture should span multiple volumes");
        for (idx, bytes) in volumes.iter().enumerate() {
            std::fs::write(dir.path().join(format!("manga.part{}.rar", idx + 1)), bytes).unwrap();
        }

        let backend = RosierMediaBackend::new();
        // Directory scan merges later volumes into the first volume entry.
        let dir_index = backend
            .scan_directory(&MediaSource::from_path(dir.path()))
            .unwrap();
        assert_eq!(dir_index.entries.len(), 1);
        assert_eq!(dir_index.entries[0].name, "manga.part1.rar");

        let first = MediaSource::from_path(dir.path().join("manga.part1.rar"));
        let pages = backend.list_pages(&first).unwrap();
        assert_eq!(pages.len(), 4);
        let last = backend.read_page_bytes(&first, &pages[3]).unwrap();
        assert_eq!(last.len(), 35_000);
        assert_eq!(last[0], 3);
    }

    #[test]
    fn epub_spine_order_and_pdf_rendering_and_thumbnails() {
        let dir = tempfile::tempdir().unwrap();
        let backend = RosierMediaBackend::new();

        // EPUB spine reverses lexical order: b.png before a.png.
        let epub = dir.path().join("manga.epub");
        let a_png = tiny_png(20, 30, [10, 20, 30]);
        let b_png = tiny_png(20, 30, [200, 100, 50]);
        let opf = r#"<package><manifest>
            <item id="a" href="img/a.png" media-type="image/png"/>
            <item id="b" href="img/b.png" media-type="image/png"/>
            </manifest><spine page-progression-direction="rtl">
            <itemref idref="b"/><itemref idref="a"/>
            </spine></package>"#;
        write_zip(
            &epub,
            &[
                ("mimetype", b"application/epub+zip"),
                (
                    "META-INF/container.xml",
                    br#"<container><rootfiles><rootfile full-path="OEBPS/content.opf"/></rootfiles></container>"#,
                ),
                ("OEBPS/content.opf", opf.as_bytes()),
                ("OEBPS/img/a.png", &a_png),
                ("OEBPS/img/b.png", &b_png),
            ],
        );

        let epub_src = MediaSource::from_path(&epub);
        let epub_pages = backend.list_pages(&epub_src).unwrap();
        let epub_names: Vec<&str> = epub_pages.iter().map(|p| p.member_name.as_str()).collect();
        assert_eq!(epub_names, vec!["OEBPS/img/b.png", "OEBPS/img/a.png"]);
        let thumb = backend
            .generate_thumbnail(
                &epub_src,
                Some(&epub_pages[0]),
                ThumbnailSpec {
                    max_long_side: 15,
                    quality: 80,
                },
            )
            .unwrap();
        assert_eq!(thumb.width.max(thumb.height), 15);
        assert_eq!(thumb.backend_version, crate::BACKEND_VERSION);

        // Pure-Rust PDF via hayro.
        let pdf = dir.path().join("slides.pdf");
        write_minimal_pdf(&pdf, 2);
        let pdf_src = MediaSource::from_path(&pdf);
        let pdf_pages = backend.list_pages(&pdf_src).unwrap();
        assert_eq!(pdf_pages.len(), 2);
        assert_eq!(pdf_pages[0].decode_route, PageDecodeRoute::RenderedPdf);
        let pdf_thumb = backend
            .generate_thumbnail(
                &pdf_src,
                Some(&pdf_pages[0]),
                ThumbnailSpec {
                    max_long_side: 64,
                    quality: 80,
                },
            )
            .unwrap();
        assert!(pdf_thumb.width > 0 && pdf_thumb.height > 0);
        assert!(pdf_thumb.width.max(pdf_thumb.height) <= 64);
    }

    #[test]
    fn avif_and_jxl_pages_route_to_wulfperl_and_comic_info_parses() {
        let dir = tempfile::tempdir().unwrap();
        let cbz = dir.path().join("mixed.cbz");
        let comic_xml = br#"<ComicInfo><Series>Test Series</Series><Number>7</Number><Manga>YesAndRightToLeft</Manga></ComicInfo>"#;
        write_zip(
            &cbz,
            &[
                ("01.avif", b"fake-avif"),
                ("02.jxl", b"fake-jxl"),
                ("03.png", &tiny_png(8, 8, [1, 2, 3])),
                ("ComicInfo.xml", comic_xml),
            ],
        );

        let backend = RosierMediaBackend::new();
        let src = MediaSource::from_path(&cbz);
        let pages = backend.list_pages(&src).unwrap();
        assert_eq!(pages.len(), 3);
        assert_eq!(pages[0].decode_route, PageDecodeRoute::WulfperlAvif);
        assert_eq!(pages[1].decode_route, PageDecodeRoute::WulfperlJxl);
        assert_eq!(pages[2].decode_route, PageDecodeRoute::Core);

        let info = backend.read_comic_info(&src).unwrap();
        assert_eq!(info.series.as_deref(), Some("Test Series"));
        assert_eq!(info.rtl, Some(true));
    }

    #[test]
    fn missing_and_corrupt_archives_return_classified_errors() {
        let dir = tempfile::tempdir().unwrap();
        let backend = RosierMediaBackend::new();

        let missing = MediaSource::from_path(dir.path().join("does-not-exist.cbz"));
        assert!(matches!(
            backend.list_pages(&missing).unwrap_err(),
            MediaBackendError::NotFound { .. }
        ));

        let corrupt = dir.path().join("broken.cbz");
        std::fs::write(&corrupt, b"not-a-valid-zip-archive").unwrap();
        assert!(matches!(
            backend.list_pages(&MediaSource::from_path(&corrupt)).unwrap_err(),
            MediaBackendError::CorruptArchive { .. }
        ));
    }
}
