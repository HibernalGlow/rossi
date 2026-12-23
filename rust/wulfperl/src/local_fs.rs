//! 本地文件管理器的流式枚举边界。只在要显示的条目上读取大小和修改时间。
//! 目录句柄由一次扫描持有，既不进会话缓存，也不穿过 FRB。

use crate::fs_entry::{self, DirEntryKind};
use std::ffi::OsStr;
use std::io;
use std::path::{Path, PathBuf};
use std::time::{SystemTime, UNIX_EPOCH};

pub(crate) use platform::{Entry, read_dir};

/// 导航和恢复页签前探测枚举权限。仅检查 is_dir 会接受无法列出的目录。
pub(crate) fn check_directory(path: &Path) -> io::Result<()> {
    read_dir(path).map(drop)
}

#[derive(Default)]
pub(crate) struct Metadata {
    pub size: u64,
    pub modified: Option<SystemTime>,
}

impl Metadata {
    pub(crate) fn from_std(metadata: io::Result<std::fs::Metadata>) -> Self {
        metadata
            .map(|m| Self {
                size: m.len(),
                modified: m.modified().ok(),
            })
            .unwrap_or_default()
    }

    pub fn modified_secs(&self) -> Option<i64> {
        Some(self.modified?.duration_since(UNIX_EPOCH).ok()?.as_secs() as i64)
    }
}

impl Entry<'_> {
    pub fn hidden(&self, show_hidden: bool) -> bool {
        fs_entry::is_internal_app_entry_name(self.name()) || self.filtered(show_hidden)
    }
}

#[cfg(any(
    target_os = "macos",
    all(target_os = "linux", not(target_env = "ohos")),
    windows
))]
mod platform {
    use super::*;
    use skwir_core::entry::EntryKind;
    use skwir_core::fs::{Dir, dir::Listed, stat};
    use std::rc::Rc;

    pub(crate) struct Entry<'a> {
        parent: &'a Path,
        dir: Rc<Dir>,
        listed: Listed,
    }

    pub(crate) fn read_dir(
        parent: &Path,
    ) -> io::Result<impl Iterator<Item = io::Result<Entry<'_>>>> {
        let dir = Rc::new(Dir::open(parent)?);
        Ok(dir.read()?.map(move |result| {
            result.map(|listed| Entry {
                parent,
                dir: dir.clone(),
                listed,
            })
        }))
    }

    impl Entry<'_> {
        pub fn name(&self) -> &OsStr {
            &self.listed.name
        }

        pub fn path(&self) -> PathBuf {
            self.parent.join(self.name())
        }

        #[cfg(not(windows))]
        pub(super) fn filtered(&self, show_hidden: bool) -> bool {
            !show_hidden && self.name().as_encoded_bytes().starts_with(b".")
        }

        #[cfg(windows)]
        pub(super) fn filtered(&self, show_hidden: bool) -> bool {
            use std::os::windows::fs::MetadataExt;
            // Listed 只携带 Hidden。仅显示隐藏项时，额外区分受保护的系统文件。
            self.listed.hidden
                && (!show_hidden
                    || std::fs::symlink_metadata(self.path())
                        .is_ok_and(|m| fs_entry::should_hide_dir_entry(m.file_attributes(), true)))
        }

        pub fn may_be_directory(&self) -> bool {
            matches!(
                self.listed.kind,
                EntryKind::Directory | EntryKind::Symlink | EntryKind::Unknown
            )
        }

        pub fn kind(&self) -> Option<DirEntryKind> {
            let kind = match self.listed.kind {
                EntryKind::Unknown => stat::own(&self.dir, self.name())?.kind,
                kind => kind,
            };
            Some(match kind {
                EntryKind::Directory => DirEntryKind::Directory,
                EntryKind::File => DirEntryKind::File,
                EntryKind::Symlink => self.link_kind(),
                _ => DirEntryKind::Other,
            })
        }

        #[cfg(not(windows))]
        fn link_kind(&self) -> DirEntryKind {
            match stat::follow(&self.dir, self.name()).map(|t| t.kind) {
                Some(EntryKind::Directory) => DirEntryKind::ReparseDirectory,
                Some(EntryKind::File) | None => DirEntryKind::File,
                _ => DirEntryKind::Other,
            }
        }

        #[cfg(windows)]
        fn link_kind(&self) -> DirEntryKind {
            use std::os::windows::fs::MetadataExt;
            // Junction 和失效的目录链接本身仍有 DIRECTORY 属性，避免跟随到离线卷。
            const FILE_ATTRIBUTE_DIRECTORY: u32 = 0x10;
            if std::fs::symlink_metadata(self.path())
                .is_ok_and(|m| m.file_attributes() & FILE_ATTRIBUTE_DIRECTORY != 0)
            {
                DirEntryKind::ReparseDirectory
            } else {
                DirEntryKind::File
            }
        }

        pub fn metadata(&self) -> Metadata {
            stat::own(&self.dir, self.name())
                .map(|m| Metadata {
                    size: m.size,
                    modified: m.modified,
                })
                .unwrap_or_default()
        }
    }
}

#[cfg(not(any(
    target_os = "macos",
    all(target_os = "linux", not(target_env = "ohos")),
    windows
)))]
mod platform {
    use super::*;
    use std::fs;

    pub(crate) struct Entry<'a> {
        parent: &'a Path,
        name: std::ffi::OsString,
        file_type: fs::FileType,
        entry: fs::DirEntry,
    }

    pub(crate) fn read_dir(
        parent: &Path,
    ) -> io::Result<impl Iterator<Item = io::Result<Entry<'_>>>> {
        Ok(fs::read_dir(parent)?.map(move |result| {
            let entry = result?;
            Ok(Entry {
                parent,
                name: entry.file_name(),
                file_type: entry.file_type()?,
                entry,
            })
        }))
    }

    impl Entry<'_> {
        pub fn name(&self) -> &OsStr {
            &self.name
        }

        pub fn path(&self) -> PathBuf {
            self.parent.join(self.name())
        }

        pub(super) fn filtered(&self, show_hidden: bool) -> bool {
            fs_entry::should_hide_fs_entry(&self.entry, show_hidden)
        }

        pub fn may_be_directory(&self) -> bool {
            self.file_type.is_dir() || self.file_type.is_symlink()
        }

        pub fn kind(&self) -> Option<DirEntryKind> {
            Some(fs_entry::classify_dir_entry(&self.entry, &self.file_type))
        }

        pub fn metadata(&self) -> Metadata {
            Metadata::from_std(self.entry.metadata())
        }
    }
}
