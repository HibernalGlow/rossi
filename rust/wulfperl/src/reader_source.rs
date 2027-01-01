//! Session-local page access. Keep the central directory only while reading
//! a ZIP. LocalSource keeps its existing handle-free contract for other users.
use crate::{
    LocalSource, Locator,
    entry_name::{dedup_entry_name, normalize_entry_name},
    page_order::{decode_support_in, is_video_name_in, should_ignore_name, sort_natural},
    zip_source::{MAX_ENTRY_BYTES, is_zip_path},
};
use anyhow::{Context, Result, ensure};
use std::{
    collections::HashSet,
    fs::File,
    io::{self, BufReader, Read, Seek, SeekFrom},
    path::{Path, PathBuf},
    sync::{Arc, Mutex},
};
use zip::ZipArchive;

pub struct ReaderSource(Storage);

enum Storage {
    Local(LocalSource),
    Zip {
        members: Vec<(String, usize)>,
        archive: ZipArchive<Cursor>,
    },
}

impl ReaderSource {
    pub fn open(path: impl AsRef<Path>) -> Result<Self> {
        let path = path.as_ref();
        if !is_zip_path(path) || path.is_dir() {
            return Ok(Self(Storage::Local(LocalSource::open(path)?)));
        }
        let archive = ZipArchive::new(Cursor::new(File::open(path)?)?)?;
        let tables = crate::media_formats::current();
        let mut members = Vec::with_capacity(archive.len());
        let mut seen = HashSet::new();
        // by_index seeks to the local header. On a multi-GB book this must
        // only happen for requested pages, never for the entire directory.
        for (index, raw) in archive.file_names().enumerate() {
            if raw.ends_with(['/', '\\']) {
                continue;
            }
            let Some(name) = normalize_entry_name(raw) else {
                continue;
            };
            if !should_ignore_name(&name)
                && (decode_support_in(&tables, &name).is_some() || is_video_name_in(&tables, &name))
            {
                members.push((dedup_entry_name(name, &mut seen), index));
            }
        }
        drop(seen);
        sort_natural(&mut members, |(name, _)| name);
        Ok(Self(Storage::Zip { members, archive }))
    }
    pub fn len(&self) -> usize {
        match &self.0 {
            Storage::Local(book) => book.len(),
            Storage::Zip { members, .. } => members.len(),
        }
    }
    pub fn is_empty(&self) -> bool {
        self.len() == 0
    }
    pub fn name(&self, page: usize) -> Option<&str> {
        match &self.0 {
            Storage::Local(book) => book.pages().get(page).map(|p| p.name.as_str()),
            Storage::Zip { members, .. } => members.get(page).map(|p| p.0.as_str()),
        }
    }
    pub fn names(&self) -> impl ExactSizeIterator<Item = &str> {
        (0..self.len()).map(|n| self.name(n).unwrap())
    }
    pub fn direct_path(&self, page: usize) -> Option<PathBuf> {
        let Storage::Local(book) = &self.0 else {
            return None;
        };
        match &book.pages().get(page)?.locator {
            Locator::MediaFile => Some(book.root().to_owned()),
            Locator::FolderPath(path) => Some(book.root().join(path)),
            _ => None,
        }
    }
    pub fn size_hint(&self, page: usize) -> Option<u64> {
        match &self.0 {
            Storage::Local(book) => Some(book.pages().get(page)?.size),
            Storage::Zip { members, archive } => {
                let mut reader = archive.clone();
                let entry = reader.by_index_raw(members.get(page)?.1).ok()?;
                Some(entry.size())
            }
        }
    }
    pub fn page_bytes(&self, page: usize) -> Result<Vec<u8>> {
        self.read_bounded(page, MAX_ENTRY_BYTES)?
            .context("oversized page")
    }
    pub fn read_bounded(&self, page: usize, limit: u64) -> Result<Option<Vec<u8>>> {
        match &self.0 {
            Storage::Local(book) => {
                if self.size_hint(page).is_some_and(|n| n > limit) {
                    return Ok(None);
                }
                Ok(Some(book.page_bytes(page)?))
            }
            Storage::Zip { members, archive } => {
                let index = members.get(page).context("invalid page")?.1;
                let mut archive = archive.clone();
                let entry = archive.by_index(index)?;
                let size = entry.size();
                ensure!(size <= MAX_ENTRY_BYTES, "oversized ZIP entry");
                if size > limit {
                    return Ok(None);
                }
                let mut data = Vec::with_capacity((size + 1).min(16 << 20) as usize);
                entry.take(size + 1).read_to_end(&mut data)?;
                ensure!(data.len() as u64 == size, "invalid ZIP entry size");
                Ok(Some(data))
            }
        }
    }
}

// ZipArchive clones share immutable directory metadata. Give each an independent
// logical position so a thumbnail cannot hold a lock throughout decompression.
// Reuse the opened file even if the pathname is replaced during a session.
#[derive(Clone)]
struct Cursor {
    file: Arc<Mutex<(BufReader<File>, u64)>>,
    position: u64,
    length: u64,
}
impl Cursor {
    fn new(file: File) -> io::Result<Self> {
        Ok(Self {
            length: file.metadata()?.len(),
            position: 0,
            file: Arc::new(Mutex::new((BufReader::with_capacity(64 << 10, file), 0))),
        })
    }
}
impl Seek for Cursor {
    fn seek(&mut self, from: SeekFrom) -> io::Result<u64> {
        self.position = match from {
            SeekFrom::Start(n) => Some(n),
            SeekFrom::Current(n) => self.position.checked_add_signed(n),
            SeekFrom::End(n) => self.length.checked_add_signed(n),
        }
        .ok_or(io::ErrorKind::InvalidInput)?;
        Ok(self.position)
    }
}
impl Read for Cursor {
    fn read(&mut self, buf: &mut [u8]) -> io::Result<usize> {
        let mut guard = self.file.lock().unwrap_or_else(|e| e.into_inner());
        let (reader, offset) = &mut *guard;
        if *offset != self.position {
            *offset = reader.seek(SeekFrom::Start(self.position))?;
        }
        let limit = buf.len().min(256 << 10);
        let n = reader.read(&mut buf[..limit])?;
        self.position += n as u64;
        *offset = self.position;
        Ok(n)
    }
}
